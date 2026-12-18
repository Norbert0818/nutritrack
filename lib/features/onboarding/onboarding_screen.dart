import '../../core/ui/app_select_field.dart';
import '../../core/ui/app_theme.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/local/app_providers.dart';
import '../profile/widgets/profile_settings_form.dart';
import '../auth/auth_screen.dart';
import '../../data/local/auth_providers.dart';
import '../../core/l10n/account_strings.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  final VoidCallback onCompleted;
  final bool cloudUnavailable;
  const OnboardingScreen({
    super.key,
    required this.onCompleted,
    this.cloudUnavailable = false,
  });
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  bool _details = false;
  late String _lang;
  @override
  void initState() {
    super.initState();
    _lang = ref.read(profileProvider).lang;
  }

  String t(String en, String hu, String ro) => _lang == 'hu'
      ? hu
      : _lang == 'ro'
      ? ro
      : en;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        t(
          'Welcome to NutriTrack',
          'Üdv a NutriTrackben',
          'Bun venit în NutriTrack',
        ),
      ),
      leading: _details
          ? IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () => setState(() => _details = false),
      )
          : null,
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: _details
                ? ProfileSettingsForm(
              blank: !ref.read(hiveCacheProvider).hasSavedProfile,
              initialProfile: ref
                  .read(profileProvider)
                  .copyWith(lang: _lang),
              submitLabel: t(
                'Start NutriTrack',
                'Indítás',
                'Începe NutriTrack',
              ),
              onSave: (profile) async {
                final scope = ref.read(hiveCacheProvider).scope;
                final profileNotifier = ref.read(
                  profileProvider.notifier,
                ),
                    weights = ref.read(weightLogsProvider.notifier),
                    setup = ref.read(profileSetupProvider.notifier);
                await profileNotifier.update(profile);
                if (!mounted ||
                    ref.read(hiveCacheProvider).scope != scope)
                  return;
                await weights.logWeight(
                  DateFormat('yyyy-MM-dd').format(DateTime.now()),
                  profile.weightKg,
                );
                if (!mounted ||
                    ref.read(hiveCacheProvider).scope != scope)
                  return;
                await setup.complete();
                if (mounted) widget.onCompleted();
              },
            )
                : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.restaurant_menu,
                  size: 56,
                  color: NutriColors.primary,
                ),
                const SizedBox(height: 24),
                Text(
                  t(
                    'Choose your language, then set up your nutrition profile.',
                    'Válassz nyelvet, majd állítsd be a táplálkozási profilodat.',
                    'Alege limba, apoi configurează profilul de nutriție.',
                  ),
                ),
                const SizedBox(height: 20),
                AppChoiceGroup<String>(
                  segments: const [
                    ButtonSegment(value: 'hu', label: Text('Magyar')),
                    ButtonSegment(value: 'en', label: Text('English')),
                    ButtonSegment(value: 'ro', label: Text('Română')),
                  ],
                  selected: {_lang},
                  onSelectionChanged: (s) {
                    setState(() => _lang = s.first);
                    ref
                        .read(profileProvider.notifier)
                        .setLanguage(s.first);
                  },
                ),
                if (widget.cloudUnavailable)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(accountMessage(_lang, 'cloud_failed')),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => setState(() => _details = true),
                  child: Text(t('Next', 'Tovább', 'Continuă')),
                ),
                if (ref.watch(currentAccountProvider) == null)
                  TextButton.icon(
                    icon: const Icon(Icons.login),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AuthScreen(),
                      ),
                    ),
                    label: Text(
                      t(
                        'Already have an account? Sign in',
                        'Van már fiókod? Jelentkezz be',
                        'Ai deja cont? Autentifică-te',
                      ),
                    ),
                  ),
                if (ref.read(currentAccountProvider) == null &&
                    ref.read(hiveCacheProvider).hasLegacyProfile &&
                    !ref.read(hiveCacheProvider).hasSavedProfile)
                  TextButton(
                    onPressed: () async {
                      await ref
                          .read(profileSetupProvider.notifier)
                          .restoreLegacy();
                      if (!mounted) return;
                      for (final provider in [
                        profileProvider,
                        foodPrefsProvider,
                        weightLogsProvider,
                        customFoodsProvider,
                        dailyLogsProvider,
                        waterIntakeProvider,
                      ]) {
                        ref.invalidate(provider);
                      }
                      widget.onCompleted();
                    },
                    child: Text(
                      t(
                        'Restore my previous local profile',
                        'Korábbi helyi profilom visszaállítása',
                        'Restaurează profilul meu local anterior',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
