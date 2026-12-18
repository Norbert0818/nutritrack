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
import 'features/onboarding/onboarding_screen.dart';
import 'features/photo_ai/photo_ai_screen.dart';
import 'features/planner/kitchen_screen.dart';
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
      darkTheme: NutriTheme.dark,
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
    PhotoAiScreen(),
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
            icon: const Icon(Icons.camera_alt_outlined),
            selectedIcon: const Icon(Icons.camera_alt_rounded),
            label: compact
                ? short('Photo', 'AI fotó', 'Foto AI')
                : AppStrings.t(lang, 'tab_photo_ai'),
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
