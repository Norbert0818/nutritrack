import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/l10n/app_strings.dart';
import 'data/local/app_providers.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/photo_ai/photo_ai_screen.dart';
import 'features/planner/recipes_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/shopping/shopping_screen.dart';
import 'features/tracker/today_screen.dart';

const String supabaseUrl = 'https://fwbzqxcshskepagjxmrq.supabase.co';
const String supabaseAnonKey = 'sb_publishable_BMzw2Xg0FXY068jDfoUwZA_EYriszyL';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Hive.initFlutter();
  await Hive.openBox('nutritrack_cache');

  await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseAnonKey);

  runApp(const ProviderScope(child: NutriTrackApp()));
}

class NutriTrackApp extends ConsumerWidget {
  const NutriTrackApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(profileProvider).lang;
    return MaterialApp(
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

class _AppGate extends StatefulWidget {
  const _AppGate();

  @override
  State<_AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<_AppGate> {
  late bool _onboardingDone;

  @override
  void initState() {
    super.initState();
    _onboardingDone =
    Hive.box('nutritrack_cache').get('onboarding_done', defaultValue: false)
    as bool;
  }

  @override
  Widget build(BuildContext context) {
    if (!_onboardingDone) {
      return OnboardingScreen(
        onCompleted: () => setState(() => _onboardingDone = true),
      );
    }
    return const MainShell();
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
