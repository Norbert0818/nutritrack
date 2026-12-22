import 'package:app_links/app_links.dart';
import 'features/photo_ai/external_meal_link_bridge.dart';
import 'core/l10n/account_strings.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/l10n/app_strings.dart';
import 'core/l10n/food_strings.dart';
import 'core/ui/app_theme.dart';
import 'core/config/app_config.dart';
import 'data/local/auth_providers.dart';
import 'data/local/app_providers.dart';
import 'data/services/sync_service.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/activity/activity_screen.dart';
import 'features/planner/kitchen_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/shopping/shopping_screen.dart';
import 'features/tracker/today_screen.dart';

final appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppLinks(); // Instantiate before asynchronous app initialization.

  try {
    await AppConfig.load();
  } on AppConfigurationException catch (error) {
    runApp(_ConfigurationProblemApp(code: error.code));
    return;
  }

  await Hive.initFlutter();
  await Hive.openBox('nutritrack_cache');
  await Hive.box('nutritrack_cache').delete('gemini_api_key');

  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabasePublishableKey,
  );

  runApp(const ProviderScope(child: NutriTrackApp()));
}

/// Configuration problems get an explanation before any account request.
class _ConfigurationProblemApp extends StatelessWidget {
  final String code;
  const _ConfigurationProblemApp({required this.code});

  @override
  Widget build(BuildContext context) {
    final deviceLanguage =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    final lang = ['hu', 'ro', 'en'].contains(deviceLanguage)
        ? deviceLanguage
        : 'en';
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    final detail = switch (code) {
      'missing_supabase_url' || 'invalid_supabase_url' => t(
        'Check SUPABASE_URL: use the plain HTTPS project address.',
        'Ellenőrizd a SUPABASE_URL sort: a projekt sima HTTPS-címe szükséges.',
        'Verifică SUPABASE_URL: folosește adresa HTTPS simplă a proiectului.',
      ),
      'missing_publishable_key' || 'invalid_publishable_key' => t(
        'Check SUPABASE_PUBLISHABLE_KEY: use the project’s public app key.',
        'Ellenőrizd a SUPABASE_PUBLISHABLE_KEY sort: a projekt publikus alkalmazáskulcsa szükséges.',
        'Verifică SUPABASE_PUBLISHABLE_KEY: folosește cheia publică a proiectului.',
      ),
      _ => t(
        'The configuration asset is missing or could not be loaded. Include it under flutter → assets in pubspec.yaml.',
        'A beállításfájl hiányzik vagy nem tölthető be. A pubspec.yaml flutter → assets listájában is szerepelnie kell.',
        'Fișierul de configurare lipsește sau nu poate fi încărcat. Include-l în lista flutter → assets din pubspec.yaml.',
      ),
    };
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: NutriTheme.dark,
      locale: Locale(lang),
      supportedLocales: const [Locale('hu'), Locale('ro'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.settings_outlined, size: 44),
                    const SizedBox(height: 20),
                    Text(
                      t(
                        'App setup required',
                        'Az app beállítása hiányos',
                        'Configurarea aplicației este incompletă',
                      ),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(detail),
                    const SizedBox(height: 12),
                    const SelectableText(AppConfig.assetPath),
                    const SizedBox(height: 16),
                    Text(
                      t(
                        'After correcting the app configuration, rebuild and restart the app.',
                        'A beállítás javítása után fordítsd újra és indítsd újra az appot.',
                        'După corectarea configurării, reconstruiește și repornește aplicația.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      'AppConfig: $code',
                      style: const TextStyle(color: NutriColors.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class NutriTrackApp extends ConsumerWidget {
  const NutriTrackApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<String?>(
      currentAccountProvider.select((account) => account?.id),
          (old, next) {
        if (old != next)
          WidgetsBinding.instance.addPostFrameCallback(
                (_) => appNavigatorKey.currentState?.popUntil(
                  (route) => route.isFirst,
            ),
          );
      },
    );
    final language = ref.watch(profileProvider).lang;
    final linksReady =
        ref.watch(startupSessionProvider).asData != null &&
            ref.watch(profileSetupProvider) &&
            !ref.watch(accountBootstrapProvider).isLoading;
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      title: 'NutriTrack',
      initialRoute: '/',
      builder: (context, child) => ExternalMealLinkBridge(
        navigatorKey: appNavigatorKey,
        enabled: linksReady,
        child: child!,
      ),
      locale: Locale(language),
      supportedLocales: const [Locale('hu'), Locale('ro'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: NutriTheme.dark,
      home: const _AppGate(),
    );
  }
}

class _AppGate extends ConsumerWidget {
  const _AppGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final startup = ref.watch(startupSessionProvider);
    if (startup.isLoading) return const _StartupScreen();
    if (startup.hasError) {
      final lang = ref.watch(appLanguageProvider);
      String t(String en, String hu, String ro) =>
          accountText(lang, en, hu, ro);
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_clock_outlined, size: 44),
                    const SizedBox(height: 20),
                    Text(
                      t(
                        'Restoring your account',
                        'Fiókod visszaállítása',
                        'Restabilirea contului',
                      ),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      t(
                        'Your saved session could not be refreshed. Reconnect and retry, or sign in again.',
                        'A mentett munkamenet nem frissült. Kapcsolódj, és próbáld újra, vagy lépj be újra.',
                        'Sesiunea salvată nu a putut fi reînnoită. Reconectează-te și reîncearcă sau autentifică-te din nou.',
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: () => ref.invalidate(startupSessionProvider),
                      child: Text(t('Retry', 'Újrapróbálás', 'Reîncearcă')),
                    ),
                    TextButton(
                      onPressed: () async {
                        await ref
                            .read(authControllerProvider.notifier)
                            .signOut();
                        if (context.mounted)
                          ref.invalidate(startupSessionProvider);
                      },
                      child: Text(
                        t('Sign out', 'Kijelentkezés', 'Deconectare'),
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
    final account = ref.watch(currentAccountProvider);
    final boot = ref.watch(accountBootstrapProvider);
    final ready = ref.watch(profileSetupProvider);
    if (account != null && boot.isLoading) return const _StartupScreen();
    if (account != null &&
        boot.hasError &&
        (boot.error is CloudOwnershipException ||
            !ref.watch(hiveCacheProvider).hasSavedProfile)) {
      final lang = ref.watch(appLanguageProvider);
      String t(String en, String hu, String ro) =>
          accountText(lang, en, hu, ro);
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.account_circle_outlined, size: 48),
                  const SizedBox(height: 16),
                  Text(
                    account.email ??
                        t('Active account', 'Aktív fiók', 'Cont activ'),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    boot.error is CloudOwnershipException
                        ? accountMessage(lang, 'cloud_account_mismatch')
                        : ref.watch(hiveCacheProvider).hasUnverifiedProfile
                        ? t(
                      'Your previously saved profile could not be verified against this account. It is still stored. Connect and retry to load your own cloud profile.',
                      'A korábban mentett profil nem ellenőrizhető ehhez a fiókhoz. Továbbra is tárolva van. Kapcsolódj, és töltsd be újra a saját felhőprofilodat.',
                      'Profilul salvat anterior nu a putut fi verificat pentru acest cont. Rămâne stocat. Conectează-te și reîncearcă încărcarea profilului tău din cloud.',
                    )
                        : t(
                      'Your account profile could not be loaded. Reconnect and retry before changing your personal details.',
                      'A fiókod profilját nem sikerült betölteni. Kapcsolódj, és próbáld újra a személyes adataid módosítása előtt.',
                      'Profilul contului nu a putut fi încărcat. Reconectează-te și reîncearcă înainte de a modifica datele personale.',
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () => ref.invalidate(accountBootstrapProvider),
                    child: Text(
                      t(
                        'Retry loading my profile',
                        'Saját profil újratöltése',
                        'Reîncarcă profilul meu',
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(authControllerProvider.notifier).signOut(),
                    child: Text(t('Sign out', 'Kijelentkezés', 'Deconectare')),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (!ready) {
      return OnboardingScreen(
        key: ValueKey('setup:${account?.id ?? 'guest'}'),
        cloudUnavailable: boot.hasError,
        onCompleted: () => ref.invalidate(profileSetupProvider),
      );
    }
    return MainShell(key: ValueKey('main:${account?.id ?? 'guest'}'));
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen();
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.spa_outlined, size: 48, color: NutriColors.primary),
          SizedBox(height: 20),
          Text(
            'NutriTrack',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 24),
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ],
      ),
    ),
  );
}

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  late final AnimationController _pageMotion;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  @override
  void initState() {
    super.initState();
    _pageMotion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: 1,
    );
    _fade = CurvedAnimation(parent: _pageMotion, curve: Curves.easeOutCubic);
    _slide = Tween(
      begin: const Offset(0, .018),
      end: Offset.zero,
    ).animate(_fade);
  }

  @override
  void dispose() {
    _pageMotion.dispose();
    super.dispose();
  }

  static const _screens = [
    TodayScreen(),
    KitchenScreen(),
    ShoppingScreen(),
    ActivityScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    final compact =
        MediaQuery.sizeOf(context).width < 380 ||
            MediaQuery.textScalerOf(context).scale(11) > 14;
    String short(String en, String hu, String ro) =>
        accountText(lang, en, hu, ro);

    return Scaffold(
      body: FadeTransition(
        opacity: _fade,
        child: SlideTransition(
          position: _slide,
          child: IndexedStack(
            index: _index,
            children: [
              for (var i = 0; i < _screens.length; i++)
                TickerMode(enabled: i == _index, child: _screens[i]),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          if (i == _index) return;
          setState(() => _index = i);
          if (MediaQuery.disableAnimationsOf(context)) {
            _pageMotion.value = 1;
          } else {
            _pageMotion.forward(from: 0);
          }
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.space_dashboard_outlined),
            selectedIcon: const Icon(Icons.space_dashboard_rounded),
            label: FoodStrings.t(lang, 'diary'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.auto_stories_outlined),
            selectedIcon: const Icon(Icons.auto_stories_rounded),
            label: compact
                ? short('Kitchen', 'Konyha', 'Rețete')
                : FoodStrings.t(lang, 'kitchen'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.shopping_bag_outlined),
            selectedIcon: const Icon(Icons.shopping_bag_rounded),
            label: compact
                ? short('List', 'Lista', 'Listă')
                : AppStrings.t(lang, 'tab_shopping'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.directions_run_outlined),
            selectedIcon: const Icon(Icons.directions_run_rounded),
            label: short('Movement', 'Mozgás', 'Mișcare'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline_rounded),
            selectedIcon: const Icon(Icons.person_rounded),
            label: AppStrings.t(lang, 'tab_profile'),
          ),
        ],
      ),
    );
  }
}
