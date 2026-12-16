import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/l10n/app_strings.dart';
import 'core/config/app_config.dart';
import 'data/local/auth_providers.dart';
import 'data/local/app_providers.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/photo_ai/photo_ai_screen.dart';
import 'features/planner/recipes_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/shopping/shopping_screen.dart';
import 'features/tracker/today_screen.dart';

final appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Hive.initFlutter();
  await Hive.openBox('nutritrack_cache');
  await Hive.box('nutritrack_cache').delete('gemini_api_key');

  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabasePublishableKey,
  );

  runApp(const ProviderScope(child: NutriTrackApp()));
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
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      title: 'NutriTrack',
      locale: Locale(language),
      supportedLocales: const [Locale('hu'), Locale('ro'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF22C55E),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const _AppGate(),
    );
  }
}

class _AppGate extends ConsumerWidget {
  const _AppGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(currentAccountProvider);
    final boot = ref.watch(accountBootstrapProvider);
    final ready = ref.watch(profileSetupProvider);
    if (account != null && boot.isLoading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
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

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _index = 0;

  static const _screens = [
    TodayScreen(),
    RecipesScreen(),
    ShoppingScreen(),
    PhotoAiScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;

    return Scaffold(
      body: IndexedStack(index: _index, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.today),
            label: AppStrings.t(lang, 'tab_today'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.restaurant_menu),
            label: AppStrings.t(lang, 'tab_recipes'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.shopping_cart),
            label: AppStrings.t(lang, 'tab_shopping'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.camera_alt),
            label: AppStrings.t(lang, 'tab_photo_ai'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person),
            label: AppStrings.t(lang, 'tab_profile'),
          ),
        ],
      ),
    );
  }
}
