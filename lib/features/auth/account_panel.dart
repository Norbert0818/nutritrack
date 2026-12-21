import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/account_strings.dart';
import '../../core/utils/profile_targets.dart';
import '../../data/local/app_providers.dart';
import '../../data/local/auth_providers.dart';
import '../../data/models/models.dart';
import '../../data/models/custom_recipe.dart';
import '../../data/services/sync_service.dart';
import 'auth_screen.dart';
import '../photo_ai/photo_ai_usage_card.dart';

class AccountPanel extends ConsumerStatefulWidget {
  const AccountPanel({super.key});
  @override
  ConsumerState<AccountPanel> createState() => _AccountPanelState();
}

class _AccountPanelState extends ConsumerState<AccountPanel> {
  bool _loading = false;
  String? _message;
  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang,
        state = ref.watch(authControllerProvider);
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              state.account?.email ??
                  t('Guest mode', 'Vendég mód', 'Mod invitat'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (state.account == null) ...[
              Text(
                t(
                  'Sign in to use Photo AI. Your local guest profile is kept separately.',
                  'A Fotó AI használatához jelentkezz be. A helyi vendégprofil külön marad.',
                  'Autentifică-te pentru Foto AI. Profilul local de invitat rămâne separat.',
                ),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.login),
                label: Text(
                  t(
                    'Sign in / Register',
                    'Bejelentkezés / Regisztráció',
                    'Autentificare / Înregistrare',
                  ),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
                ),
              ),
            ] else ...[
              const PhotoAiUsageCard(),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.cloud_download_outlined),
                label: Text(
                  _loading
                      ? t('Loading…', 'Betöltés…', 'Se încarcă…')
                      : t(
                    'Load my cloud data',
                    'Saját felhőadataim betöltése',
                    'Încarcă datele mele din cloud',
                  ),
                ),
                onPressed: _loading || state.busy ? null : _pull,
              ),
              TextButton(
                onPressed: state.busy
                    ? null
                    : () => ref.read(authControllerProvider.notifier).signOut(),
                child: Text(t('Sign out', 'Kijelentkezés', 'Deconectare')),
              ),
            ],
            if (state.error != null) Text(accountMessage(lang, state.error!)),
            if (_message != null) Text(accountMessage(lang, _message!)),
          ],
        ),
      ),
    );
  }

  Future<void> _pull() async {
    final owner = ref.read(currentAccountProvider)?.id;
    if (owner == null) return;
    final sync = ref.read(syncServiceProvider),
        cache = ref.read(hiveCacheProvider),
        date = ref.read(selectedDateProvider);
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final values = await Future.wait<Object?>([
        sync.fetchProfile(),
        sync.fetchFoodPrefs(),
        sync.fetchDailyLogs(date),
        sync.fetchWeightLogs(),
        sync.fetchCustomFoods(),
        sync.fetchWaterLog(date),
        sync.fetchCustomRecipes(),
      ]).timeout(const Duration(seconds: 20));
      if (!mounted || ref.read(currentAccountProvider)?.id != owner) return;
      final profile = values[0] as UserProfile?,
          prefs = values[1] as CloudFoodPrefs?;
      if (profile != null)
        await cache.saveProfile(ProfileTargets.migrate(profile));
      if (prefs != null) {
        await cache.saveFavoriteIds(prefs.favorites);
        await cache.saveExcludedIds(prefs.excluded);
      }
      final logs = {
        for (final item in cache.loadDailyLogs(date)) item.id: item,
        for (final item in values[2] as List<DailyLogEntry>) item.id: item,
      };
      await cache.saveDailyLogs(date, logs.values.toList());
      final weights = {
        for (final item in cache.loadWeightLogs()) item.logDate: item,
        for (final item in values[3] as List<WeightLogEntry>)
          item.logDate: item,
      };
      await cache.saveWeightLogs(
        weights.values.toList()..sort((a, b) => a.logDate.compareTo(b.logDate)),
      );
      final foods = {
        for (final item in cache.loadCustomFoods()) item.id: item,
        for (final item in values[4] as List<CustomFoodItem>) item.id: item,
      };
      await cache.saveCustomFoods(foods.values.toList());
      await cache.saveCustomRecipes(
        {
          for (final recipe in cache.loadCustomRecipes()) recipe.id: recipe,
          for (final recipe in values[6] as List<CustomRecipe>)
            recipe.id: recipe,
        }.values.toList(),
      );
      if (values[5] != null) await cache.saveWaterMl(date, values[5] as int);
      if (!mounted || ref.read(currentAccountProvider)?.id != owner) return;
      ref.invalidate(profileProvider);
      ref.invalidate(foodPrefsProvider);
      ref.invalidate(dailyLogsProvider);
      ref.invalidate(weightLogsProvider);
      ref.invalidate(customFoodsProvider);
      ref.invalidate(customRecipesProvider);
      ref.invalidate(waterIntakeProvider);
      ref.read(planVersionProvider.notifier).state++;
      setState(() => _message = 'cloud_loaded');
    } on CloudOwnershipException {
      if (mounted) setState(() => _message = 'cloud_account_mismatch');
    } catch (_) {
      if (mounted) setState(() => _message = 'cloud_failed');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
}
