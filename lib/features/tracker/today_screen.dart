import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/l10n/food_strings.dart';
import '../../core/ui/app_theme.dart';
import '../../core/ui/motion.dart';
import '../../core/utils/profile_targets.dart';
import '../../core/utils/portion_planner.dart';
import '../../core/utils/offer_pricing.dart';
import '../../data/local/app_providers.dart';
import '../../data/local/offer_providers.dart';
import '../../data/models/models.dart';
import '../profile/widgets/nutrition_summary.dart';
import '../profile/daily_targets_screen.dart';
import '../activity/activity_screen.dart';
import '../photo_ai/photo_ai_screen.dart';
import 'widgets/plan_totals_card.dart';
import '../offers/offer_widgets.dart';
import '../products/products_screen.dart';
import '../products/product_forms.dart';
import '../../data/models/food_reference.dart';
import 'add_food_screen.dart';
import 'widgets/calorie_progress_bar.dart';
import 'widgets/diary_cards.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});
  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  bool _navigationBusy = false;
  String _tr(String lang, String en, String hu, String ro) => lang == 'hu'
      ? hu
      : lang == 'ro'
      ? ro
      : en;
  String _weekday(String lang, int day) => (lang == 'hu'
      ? ['H', 'K', 'Sze', 'Cs', 'P', 'Szo', 'V']
      : lang == 'ro'
      ? ['L', 'Ma', 'Mi', 'J', 'V', 'S', 'D']
      : ['M', 'T', 'W', 'T', 'F', 'S', 'S'])[day - 1];
  Future<void> _selectDate(WidgetRef ref, DateTime date) async {
    if (ref.read(planGeneratingProvider)) return;
    final key = DateFormat('yyyy-MM-dd').format(date);
    ref.read(selectedDateProvider.notifier).state = key;
    final cache = ref.read(hiveCacheProvider),
        sync = ref.read(syncServiceProvider);
    if (cache.loadDailyLogs(key).isEmpty) {
      final logs = await sync.fetchDailyLogs(key);
      if (logs.isNotEmpty) await cache.saveDailyLogs(key, logs);
    }
    if (cache.loadWaterMl(key) == 0) {
      final water = await sync.fetchWaterLog(key);
      if (water != null && water > 0) await cache.saveWaterMl(key, water);
    }
    if (!ref.context.mounted ||
        ref.read(hiveCacheProvider).scope != cache.scope ||
        ref.read(selectedDateProvider) != key)
      return;
    ref.invalidate(dailyLogsProvider);
    ref.invalidate(waterIntakeProvider);
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider),
        prefs = ref.watch(foodPrefsProvider);
    final date = ref.watch(selectedDateProvider),
        logs = ref.watch(dailyLogsProvider);
    final water = ref.watch(waterIntakeProvider),
        recipes = ref.watch(recipesProvider);
    final cache = ref.watch(hiveCacheProvider),
        offers = ref.watch(offersProvider);
    ref.watch(planVersionProvider);
    final generating = ref.watch(planGeneratingProvider), lang = profile.lang;
    String t(String key) => FoodStrings.t(lang, key);
    final selected = DateTime.parse(date),
        first = DateTime.parse(
          date,
        ).subtract(Duration(days: DateTime.parse(date).weekday - 1));
    final days = List.generate(7, (i) => first.add(Duration(days: i)));
    final eaten = logs.where((entry) => entry.consumed).toList();
    final kcal = eaten.fold<int>(0, (sum, entry) => sum + entry.calories);
    final protein = eaten.fold<double>(0, (sum, entry) => sum + entry.protein);
    final carbs = eaten.fold<double>(0, (sum, entry) => sum + entry.carbs);
    final fat = eaten.fold<double>(0, (sum, entry) => sum + entry.fat);
    final slots = <String>{
      ...MealSchedule.slots(profile.mealsPerDay).map((slot) => slot.key),
      'snack',
      ...logs.map((entry) => entry.mealSlot),
    };
    const order = [
      'breakfast',
      'morning_snack',
      'lunch',
      'snack',
      'dinner',
      'extra',
    ];
    final ordered = [...slots]
      ..sort((a, b) => order.indexOf(a).compareTo(order.indexOf(b)));
    final needs = offers.preferences.enabled && recipes.valueOrNull != null
        ? OfferPricing.forLogs([
      for (var i = 0; i < 7; i++)
        ...cache.loadDailyLogs(
          DateFormat('yyyy-MM-dd').format(
            DateTime(selected.year, selected.month, selected.day + i),
          ),
        ),
    ], recipes.valueOrNull!)
        : <IngredientNeed>[];
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t('diary')),
            Text(
              DateFormat('yyyy. MM. dd.').format(selected),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: NutriColors.muted,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Photo AI',
            icon: const Icon(Icons.add_a_photo_outlined),
            onPressed: () async {
              if (_navigationBusy) return;
              _navigationBusy = true;
              try {
                await Navigator.push(
                  context,
                  AppPageRoute(builder: (_) => PhotoAiScreen(date: date)),
                );
              } finally {
                _navigationBusy = false;
              }
            },
          ),
          IconButton(
            tooltip: _tr(lang, 'Choose date', 'Dátum választása', 'Alege data'),
            icon: const Icon(Icons.calendar_today_outlined),
            onPressed: () async {
              if (_navigationBusy) return;
              _navigationBusy = true;
              try {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: selected,
                  firstDate: DateTime(2025),
                  lastDate: DateTime(2100),
                );
                if (picked != null && context.mounted)
                  await _selectDate(ref, picked);
              } finally {
                _navigationBusy = false;
              }
            },
          ),
          IconButton(
            tooltip: t('scan'),
            icon: const Icon(Icons.qr_code_scanner_rounded),
            onPressed: () => _openBarcodeScanner(context, ref),
          ),
        ],
      ),
      body: ListView(
        key: const PageStorageKey('diary-scroll'),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        children: [
          Row(
            children: [
              for (final day in days)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Semantics(
                      selected: DateFormat('yyyy-MM-dd').format(day) == date,
                      label: DateFormat('yyyy-MM-dd').format(day),
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _selectDate(ref, day),
                        child: AnimatedContainer(
                          duration: motionDuration(context, 220),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: DateFormat('yyyy-MM-dd').format(day) == date
                                ? NutriColors.primary
                                : NutriColors.surface,
                          ),
                          child: Column(
                            children: [
                              Text(
                                _weekday(lang, day.weekday),
                                style: TextStyle(
                                  fontSize: 11,
                                  color:
                                  DateFormat('yyyy-MM-dd').format(day) ==
                                      date
                                      ? NutriColors.background
                                      : NutriColors.muted,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Text(
                                '${day.day}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color:
                                  DateFormat('yyyy-MM-dd').format(day) ==
                                      date
                                      ? NutriColors.background
                                      : Colors.white,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Container(
                                width: 4,
                                height: 4,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color:
                                  cache
                                      .loadDailyLogs(
                                    DateFormat(
                                      'yyyy-MM-dd',
                                    ).format(day),
                                  )
                                      .isEmpty
                                      ? Colors.transparent
                                      : NutriColors.secondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          AppReveal(
            child: CalorieProgressBar(
              consumedKcal: kcal,
              targetKcal: profile.targetKcal,
              lang: lang,
              title: t('day_balance'),
            ),
          ),
          const SizedBox(height: 12),
          ActivitySummaryCard(date: date),
          const SizedBox(height: 12),
          AppReveal(
            order: 1,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked =
                    constraints.maxWidth < 300 ||
                        MediaQuery.textScalerOf(context).scale(14) > 19;
                final cards = <Widget>[
                  MacroMiniCard(
                    label: AppStrings.t(lang, 'protein'),
                    current: protein,
                    target: profile.targetProtein,
                    color: NutriColors.primary,
                  ),
                  MacroMiniCard(
                    label: AppStrings.t(lang, 'carbs'),
                    current: carbs,
                    target: profile.targetCarbs,
                    color: NutriColors.secondary,
                  ),
                  MacroMiniCard(
                    label: AppStrings.t(lang, 'fat'),
                    current: fat,
                    target: profile.targetFat,
                    color: NutriColors.accent,
                  ),
                ];
                return stacked
                    ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final card in cards)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: card,
                      ),
                  ],
                )
                    : Row(
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(child: cards[i]),
                    ],
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          PressScale(
            child: FilledButton.icon(
              key: const Key('diary-add-food'),
              onPressed: () => _showFoodModal(context, ref),
              icon: const Icon(Icons.add_rounded),
              label: Text(t('add_food')),
            ),
          ),
          TextButton.icon(
            onPressed: generating
                ? null
                : () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => const DailyTargetsScreen(),
              ),
            ),
            icon: const Icon(Icons.tune),
            label: Text(
              _tr(
                lang,
                'Edit daily targets',
                'Napi célok módosítása',
                'Modifică obiectivele zilnice',
              ),
            ),
          ),
          if (logs.isNotEmpty) PlanTotalsCard(entries: logs, profile: profile),
          const SizedBox(height: 12),
          Card(
            child: ExpansionTile(
              // Keep this boolean separate from the ListView's saved offset.
              key: const PageStorageKey('daily-target-details'),
              shape: const Border(),
              collapsedShape: const Border(),
              dense: true,
              leading: const Icon(
                Icons.tune_rounded,
                size: 20,
                color: NutriColors.muted,
              ),
              title: Text(t('details'), style: const TextStyle(fontSize: 13)),
              children: [NutritionSummary(profile: profile, compact: true)],
            ),
          ),
          const SizedBox(height: 12),
          AppReveal(
            order: 2,
            child: WaterDiaryCard(
              lang: lang,
              currentMl: water,
              targetMl: ProfileTargets.drinkGoalMl(profile),
              onAdd: (amount) =>
                  ref.read(waterIntakeProvider.notifier).addWater(amount),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ExpansionTile(
              key: const PageStorageKey('diary-plan-tools'),
              shape: const Border(),
              collapsedShape: const Border(),
              leading: const Icon(
                Icons.auto_awesome_outlined,
                color: NutriColors.secondary,
              ),
              title: Text(t('plan')),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              children: [
                recipes.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => Text(t('recipe_missing')),
                  data: (items) => Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: generating
                            ? null
                            : () => _generatePlan(
                          context,
                          ref,
                          items,
                          profile,
                          prefs,
                          week: false,
                        ),
                        icon: const Icon(Icons.restaurant_menu_rounded),
                        label: Text(AppStrings.t(lang, 'generate_plan')),
                      ),
                      OutlinedButton.icon(
                        onPressed: generating
                            ? null
                            : () => _generatePlan(
                          context,
                          ref,
                          items,
                          profile,
                          prefs,
                          week: true,
                        ),
                        icon: const Icon(Icons.date_range_rounded),
                        label: Text(AppStrings.t(lang, 'generate_week')),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                OffersShortcut(lang: lang),
                if (needs.isNotEmpty)
                  OfferBasketSummary(
                    quote: offers.pricing(date).quote(needs),
                    preferences: offers.preferences,
                    purchaseDate: offers.preferences.purchaseDay(date),
                    lang: lang,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            t('diary'),
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          for (final slot in ordered)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: MealDiarySection(
                key: ValueKey('meal:$slot'),
                slot: slot,
                lang: lang,
                entries: logs.where((entry) => entry.mealSlot == slot).toList(),
                onAdd: () => _showFoodModal(context, ref, slot: slot),
                onToggle: (entry) => ref
                    .read(dailyLogsProvider.notifier)
                    .toggleConsumed(entry.id),
                onDetails: (entry) =>
                    _openRecipeDetails(context, ref, entry, lang),
                onSwap: (entry) => _swapMeal(ref, entry),
                onReplace: (entry) => _showFoodModal(
                  context,
                  ref,
                  replacingEntry: entry,
                  slot: entry.mealSlot,
                ),
                onDelete: (entry) =>
                    ref.read(dailyLogsProvider.notifier).removeEntry(entry.id),
              ),
            ),
        ],
      ),
    );
  }

  void _openRecipeDetails(
      BuildContext context,
      WidgetRef ref,
      DailyLogEntry entry,
      String lang,
      ) {
    final recipes = ref.read(recipesProvider).valueOrNull ?? [];
    final recipe = recipes.where((r) => r.id == entry.recipeId).firstOrNull;
    if (recipe == null) return;

    final scale = entry.scaleFactor;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        builder: (_, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              recipe.title.of(lang),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              '${AppStrings.t(lang, entry.mealSlot)} • ${recipe.prepMinutes} min • '
                  '${_tr(lang, 'Portion', 'Adag', 'Porție')}: ${entry.ingredientGrams == null ? '${scale.toStringAsFixed(2)}x' : AppStrings.t(lang, 'individual_ingredients')}',
              style: const TextStyle(
                color: NutriColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${entry.calories} kcal • '
                  'P: ${entry.protein.round()}g | C: ${entry.carbs.round()}g | F: ${entry.fat.round()}g',
              style: TextStyle(color: Colors.grey.shade400),
            ),
            const Divider(height: 24),
            Text(
              _tr(
                lang,
                'Ingredients (Scaled to your target)',
                'Hozzávalók (A napi célodra számolva)',
                'Ingrediente (Scalate la obiectivul tău)',
              ),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...recipe.ingredients.asMap().entries.map((item) {
              final ing = item.value;
              final scaledGrams = entry
                  .gramsForIngredient(item.key, ing.grams)
                  .round();
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text('• ${ing.displayName(lang)}')),
                    Text(
                      '$scaledGrams g  [${ing.store.toUpperCase()}]',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              );
            }),
            const Divider(height: 24),
            Text(
              _tr(
                lang,
                'Preparation Steps',
                'Elkészítés lépései',
                'Mod de preparare',
              ),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            ...recipe.steps.asMap().entries.map(
                  (e) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '${e.key + 1}. ${e.value.of(lang)}',
                  style: const TextStyle(height: 1.4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (entry.mealSlot != 'extra') ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _swapMeal(ref, entry);
                      },
                      icon: const Icon(Icons.swap_horiz),
                      label: Text(AppStrings.t(lang, 'swap')),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      ref
                          .read(dailyLogsProvider.notifier)
                          .toggleConsumed(entry.id);
                      Navigator.pop(ctx);
                    },
                    icon: Icon(
                      entry.consumed ? Icons.undo : Icons.check_circle_outline,
                    ),
                    label: Text(
                      entry.consumed
                          ? _tr(lang, 'Undo', 'Visszavonás', 'Anulează')
                          : AppStrings.t(lang, 'eaten'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _swapMeal(WidgetRef ref, DailyLogEntry entry) {
    final recipes = ref.read(recipesProvider).valueOrNull ?? [];
    final prefs = ref.read(foodPrefsProvider);
    final profile = ref.read(profileProvider);

    final candidates = recipes
        .where(
          (r) =>
      r.mealType ==
          (entry.mealSlot == 'morning_snack'
              ? 'snack'
              : entry.mealSlot) &&
          r.id != entry.recipeId &&
          !prefs.excluded.contains(r.id),
    )
        .toList();
    if (candidates.isEmpty) return;

    final next = candidates[Random().nextInt(candidates.length)];
    final portion = PortionPlanner.fit(
      next,
      NutritionValues(
        entry.calories.toDouble(),
        entry.protein,
        entry.carbs,
        entry.fat,
      ),
    );
    ref
        .read(dailyLogsProvider.notifier)
        .replaceEntry(
      entry.id,
      portion.toLog(
        id: entry.id,
        date: entry.logDate,
        slot: entry.mealSlot,
        lang: profile.lang,
      ),
    );
  }

  Future<void> _generatePlan(
      BuildContext context,
      WidgetRef ref,
      List<Recipe> recipes,
      UserProfile profile,
      FoodPrefsState prefs, {
        required bool week,
      }) async {
    if (ref.read(planGeneratingProvider)) return;
    final generatingState = ref.read(planGeneratingProvider.notifier);
    final version = ref.read(planVersionProvider.notifier);
    generatingState.state = true;
    try {
      final notifier = ref.read(dailyLogsProvider.notifier);
      final offers = ref.read(offersProvider);
      final pricing = offers.preferences.enabled
          ? offers.pricing(ref.read(selectedDateProvider))
          : null;
      final issues = week
          ? await notifier.generateWeeklyPlan(
        allRecipes: recipes,
        profile: profile,
        prefs: prefs,
        offerPricing: pricing,
      )
          : await notifier.generateDailyPlan(
        allRecipes: recipes,
        profile: profile,
        prefs: prefs,
        offerPricing: pricing,
      );
      if (version.mounted) version.state++;
      if (context.mounted) {
        final message = issues.isEmpty
            ? AppStrings.t(
          profile.lang,
          week ? 'week_generated' : 'day_generated',
        )
            : issues.contains('budget_exhausted')
            ? AppStrings.t(profile.lang, 'budget_exhausted')
            : issues.any((issue) => issue.startsWith('missing_slot:'))
            ? AppStrings.t(profile.lang, 'missing_meal_candidates')
            : issues.contains('macro_limits')
            ? _tr(
          profile.lang,
          'The available recipes do not meet every macro target. Review the diary totals.',
          'A meglévő receptekből nem teljesül minden makrócél. Ellenőrizd a napló összegét.',
          'Rețetele disponibile nu ating toate țintele. Verifică totalurile jurnalului.',
        )
            : AppStrings.t(profile.lang, 'portion_limits');
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.t(profile.lang, 'plan_failed'))),
        );
    } finally {
      if (generatingState.mounted) generatingState.state = false;
    }
  }

  Future<void> _showFoodModal(
      BuildContext context,
      WidgetRef ref, {
        DailyLogEntry? replacingEntry,
        String slot = 'snack',
      }) async {
    if (_navigationBusy) return;
    _navigationBusy = true;
    final date = ref.read(selectedDateProvider);
    try {
      final productSnapshot = replacingEntry?.foodPortion?['product'];
      if (productSnapshot is Map) {
        await showProductPortion(
          context,
          CustomFoodItem.fromJson(Map<String, dynamic>.from(productSnapshot)),
          date: date,
          slot: slot,
          replacing: replacingEntry,
        );
        return;
      }
      final snapshot = replacingEntry?.foodPortion?['food'];
      if (snapshot is Map) {
        final food = FoodReference.fromJson(
          Map<String, dynamic>.from(snapshot),
        );
        await showProductPortion(
          context,
          food.asProduct(ref.read(profileProvider).lang),
          reference: food,
          date: date,
          slot: slot,
          replacing: replacingEntry,
        );
        return;
      }
      await Navigator.push<void>(
        context,
        AppPageRoute(
          builder: (_) => AddFoodScreen(
            date: date,
            initialSlot: slot,
            replacing: replacingEntry,
          ),
        ),
      );
    } finally {
      _navigationBusy = false;
    }
  }

  Future<void> _openBarcodeScanner(BuildContext context, WidgetRef ref) async {
    if (_navigationBusy) return;
    _navigationBusy = true;
    try {
      final date = ref.read(selectedDateProvider),
          scope = ref.read(hiveCacheProvider).scope;
      final product = await scanProduct(context, ref);
      if (product != null &&
          context.mounted &&
          ref.read(hiveCacheProvider).scope == scope)
        await showProductPortion(context, product, date: date);
    } finally {
      _navigationBusy = false;
    }
  }
}
