import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/l10n/app_strings.dart';
import 'widgets/profile_settings_form.dart';
import 'widgets/nutrition_summary.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/models.dart';
import "../tracker/widgets/weight_chart.dart";

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _syncing = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  String _tr(String lang, String en, String hu, String ro) => lang == 'hu'
      ? hu
      : lang == 'ro'
      ? ro
      : en;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final weightLogs = ref.watch(weightLogsProvider);
    final lang = profile.lang;
    final user = Supabase.instance.client.auth.currentUser;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t(lang, 'profile_goals'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'hu', label: Text('HU')),
              ButtonSegment(value: 'en', label: Text('EN')),
              ButtonSegment(value: 'ro', label: Text('RO')),
            ],
            selected: {lang},
            onSelectionChanged: (s) =>
                ref.read(profileProvider.notifier).setLanguage(s.first),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              title: Text(
                '${profile.gender == 'female' ? _tr(lang, 'Female', 'Nő', 'Femeie') : _tr(lang, 'Male', 'Férfi', 'Bărbat')} • ${profile.age} • ${profile.heightCm} cm',
              ),
              subtitle: Text(
                '${profile.weightKg.toStringAsFixed(1)} kg → ${profile.targetWeightKg.toStringAsFixed(1)} kg\n'
                    '${profile.mealsPerDay} ${_tr(lang, 'meals per day', 'étkezés naponta', 'mese pe zi')}',
              ),
              isThreeLine: true,
              trailing: IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: _tr(
                  lang,
                  'Edit profile',
                  'Profil szerkesztése',
                  'Editează profilul',
                ),
                onPressed: () => _editBodyStats(context, profile),
              ),
            ),
          ),
          NutritionSummary(profile: profile),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        _tr(
                          lang,
                          'Weight progress',
                          'Testsúly alakulása',
                          'Evoluția greutății',
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      FilledButton.icon(
                        onPressed: () => _showLogWeightDialog(context, profile),
                        icon: const Icon(Icons.monitor_weight_outlined),
                        label: Text(
                          _tr(
                            lang,
                            'Log weight',
                            'Súly rögzítése',
                            'Înregistrează greutatea',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  WeightChart(
                    entries: weightLogs,
                    targetWeightKg: profile.targetWeightKg,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Cloud Account Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: user != null
                  ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          user.email ?? 'Signed in',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          await Supabase.instance.client.auth.signOut();
                          if (mounted) setState(() {});
                        },
                        child: Text(AppStrings.t(lang, 'sign_out')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _syncing ? null : _pullFromCloud,
                    icon: const Icon(Icons.cloud_download_outlined),
                    label: Text(
                      _syncing ? 'Syncing...' : 'Sync from Cloud',
                    ),
                  ),
                ],
              )
                  : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.t(lang, 'guest_mode'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  TextField(
                    controller: _passwordCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: _syncing
                              ? null
                              : () => _auth(signUp: false),
                          child: Text(AppStrings.t(lang, 'sign_in')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _syncing
                              ? null
                              : () => _auth(signUp: true),
                          child: Text(AppStrings.t(lang, 'sign_up')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showLogWeightDialog(
      BuildContext context,
      UserProfile profile,
      ) async {
    final weightCtrl = TextEditingController(
      text: profile.weightKg.toStringAsFixed(1),
    );
    final dateKey = DateFormat('yyyy-MM-dd').format(DateTime.now());

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Log Weight ($dateKey)'),
        content: TextField(
          controller: weightCtrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Weight (kg)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final val = double.tryParse(
                weightCtrl.text.trim().replaceAll(',', '.'),
              );
              if (val == null || !val.isFinite || val < 30 || val > 350) return;

              await ref
                  .read(weightLogsProvider.notifier)
                  .logWeight(dateKey, val);
              await ref
                  .read(profileProvider.notifier)
                  .update(
                profile.copyWith(
                  weightKg: val,
                  paceKgPerWeek:
                  (profile.targetWeightKg - val) *
                      profile.paceKgPerWeek <=
                      0
                      ? 0
                      : profile.paceKgPerWeek,
                ),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _editBodyStats(BuildContext context, UserProfile profile) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: SizedBox(
          width: 560,
          height: MediaQuery.sizeOf(ctx).height * .85,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppStrings.t(profile.lang, 'profile_goals'),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ProfileSettingsForm(
                    initialProfile: profile,
                    onSave: (updated) async {
                      await ref.read(profileProvider.notifier).update(updated);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _auth({required bool signUp}) async {
    setState(() => _syncing = true);
    try {
      if (signUp) {
        await Supabase.instance.client.auth.signUp(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text.trim(),
        );
        await _pushLocalToCloud();
      } else {
        await Supabase.instance.client.auth.signInWithPassword(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text.trim(),
        );
        await _pullFromCloud();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Auth error: $e')));
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _pushLocalToCloud() async {
    final sync = ref.read(syncServiceProvider);
    final profile = ref.read(profileProvider);
    final prefs = ref.read(foodPrefsProvider);
    final logs = ref.read(dailyLogsProvider);
    final weights = ref.read(weightLogsProvider);
    final customFoods = ref.read(customFoodsProvider);

    await sync.syncProfile(profile);
    await sync.syncFoodPrefs(prefs.favorites, prefs.excluded);
    for (final entry in logs) {
      await sync.upsertDailyLog(entry);
    }
    for (final w in weights) {
      await sync.upsertWeightLog(w);
    }
    for (final cf in customFoods) {
      await sync.upsertCustomFood(cf);
    }
  }

  Future<void> _pullFromCloud() async {
    setState(() => _syncing = true);
    try {
      final sync = ref.read(syncServiceProvider);
      final cache = ref.read(hiveCacheProvider);

      final cloudProfile = await sync.fetchProfile();
      if (cloudProfile != null) {
        await ref.read(profileProvider.notifier).update(cloudProfile);
      }
      final cloudPrefs = await sync.fetchFoodPrefs();
      if (cloudPrefs != null) {
        await cache.saveFavoriteIds(cloudPrefs.favorites);
        await cache.saveExcludedIds(cloudPrefs.excluded);
        ref.invalidate(foodPrefsProvider);
      }
      final dateKey = ref.read(selectedDateProvider);
      final cloudLogs = await sync.fetchDailyLogs(dateKey);
      if (cloudLogs.isNotEmpty) {
        await cache.saveDailyLogs(dateKey, cloudLogs);
        ref.invalidate(dailyLogsProvider);
      }
      final cloudWeights = await sync.fetchWeightLogs();
      if (cloudWeights.isNotEmpty) {
        await cache.saveWeightLogs(cloudWeights);
        ref.invalidate(weightLogsProvider);
      }
      final cloudCustom = await sync.fetchCustomFoods();
      if (cloudCustom.isNotEmpty) {
        await cache.saveCustomFoods(cloudCustom);
        ref.invalidate(customFoodsProvider);
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }
}
