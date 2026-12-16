import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/utils/profile_targets.dart';
import '../../core/utils/portion_planner.dart';
import '../../core/utils/offer_pricing.dart';
import '../../data/local/app_providers.dart';
import '../../data/local/offer_providers.dart';
import '../../data/models/models.dart';
import 'widgets/calorie_progress_bar.dart';
import '../profile/widgets/nutrition_summary.dart';
import '../offers/offer_widgets.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  String _tr(String lang, String en, String hu, String ro) {
    if (lang == 'hu') return hu;
    if (lang == 'ro') return ro;
    return en;
  }

  String _shortWeekday(String lang, int weekday) {
    const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const hu = ['H', 'K', 'Sze', 'Cs', 'P', 'Szo', 'V'];
    const ro = ['Lun', 'Mar', 'Mie', 'Joi', 'Vin', 'Sâm', 'Dum'];
    final idx = (weekday - 1).clamp(0, 6);
    if (lang == 'hu') return hu[idx];
    if (lang == 'ro') return ro[idx];
    return en[idx];
  }

  String _formatDateTitle(String lang, DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = target.difference(today).inDays;

    final datePart = DateFormat('MM.dd').format(date);
    if (diff == 0) return '${AppStrings.t(lang, 'today_label')} • $datePart';
    if (diff == 1) return '${AppStrings.t(lang, 'tomorrow_label')} • $datePart';
    if (diff == -1)
      return '${AppStrings.t(lang, 'yesterday_label')} • $datePart';
    return '${_shortWeekday(lang, date.weekday)} • ${DateFormat('yyyy.MM.dd').format(date)}';
  }

  Future<void> _selectDate(WidgetRef ref, DateTime date) async {
    if (ref.read(planGeneratingProvider)) return;
    final key = DateFormat('yyyy-MM-dd').format(date);
    ref.read(selectedDateProvider.notifier).state = key;

    final cache = ref.read(hiveCacheProvider);
    final sync = ref.read(syncServiceProvider);

    if (cache.loadDailyLogs(key).isEmpty) {
      final cloudLogs = await sync.fetchDailyLogs(key);
      if (cloudLogs.isNotEmpty) {
        await cache.saveDailyLogs(key, cloudLogs);
        ref.invalidate(dailyLogsProvider);
      }
    }

    if (cache.loadWaterMl(key) == 0) {
      final cloudWater = await sync.fetchWaterLog(key);
      if (cloudWater != null && cloudWater > 0) {
        await cache.saveWaterMl(key, cloudWater);
        ref.invalidate(waterIntakeProvider);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final prefs = ref.watch(foodPrefsProvider);
    final selectedDateStr = ref.watch(selectedDateProvider);
    final logs = ref.watch(dailyLogsProvider);
    final waterMl = ref.watch(waterIntakeProvider);
    ref.watch(
      planVersionProvider,
    ); // Rebuild calendar dots after weekly generation
    final recipesAsync = ref.watch(recipesProvider);
    final cache = ref.watch(hiveCacheProvider);
    final offerState = ref.watch(offersProvider);
    final lang = profile.lang;

    final waterTargetMl = ProfileTargets.drinkGoalMl(profile);
    final generating = ref.watch(planGeneratingProvider);
    final plannedKcal = logs.fold<int>(0, (sum, entry) => sum + entry.calories);

    final selectedDate = DateTime.tryParse(selectedDateStr) ?? DateTime.now();
    final planNeeds =
    offerState.preferences.enabled && recipesAsync.valueOrNull != null
        ? OfferPricing.forLogs([
      for (var i = 0; i < 7; i++)
        ...cache.loadDailyLogs(
          DateFormat('yyyy-MM-dd').format(
            DateTime(
              selectedDate.year,
              selectedDate.month,
              selectedDate.day + i,
            ),
          ),
        ),
    ], recipesAsync.valueOrNull!)
        : <IngredientNeed>[];
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);

    final anchorStart =
    selectedDate.isBefore(todayDate.subtract(const Duration(days: 1)))
        ? selectedDate.subtract(const Duration(days: 2))
        : todayDate.subtract(const Duration(days: 1));
    final weekDays = List.generate(
      7,
          (i) => DateTime(anchorStart.year, anchorStart.month, anchorStart.day + i),
    );

    final consumedLogs = logs.where((e) => e.consumed).toList();
    final consumedKcal = consumedLogs.fold<int>(
      0,
          (sum, e) => sum + e.calories,
    );
    final consumedProtein = consumedLogs.fold<double>(
      0,
          (sum, e) => sum + e.protein,
    );
    final consumedCarbs = consumedLogs.fold<double>(
      0,
          (sum, e) => sum + e.carbs,
    );
    final consumedFat = consumedLogs.fold<double>(0, (sum, e) => sum + e.fat);

    return Scaffold(
      appBar: AppBar(
        title: Text(_formatDateTitle(lang, selectedDate)),
        actions: [
          IconButton(
            tooltip: _tr(lang, 'Pick date', 'Dátum választása', 'Alege data'),
            icon: const Icon(Icons.calendar_month),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: selectedDate,
                firstDate: DateTime(2025),
                lastDate: DateTime(2030),
              );
              if (picked != null) {
                await _selectDate(ref, picked);
              }
            },
          ),
          IconButton(
            tooltip: AppStrings.t(lang, 'scan_barcode'),
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () => _openBarcodeScanner(context, ref),
          ),
          IconButton(
            tooltip: AppStrings.t(lang, 'add_extra'),
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => _showFoodModal(context, ref),
          ),
        ],
      ),
      body: Column(
        children: [
          // 7-day horizontal day selector strip
          Container(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Colors.grey.withValues(alpha: 0.15)),
              ),
            ),
            child: Row(
              children: weekDays.map((day) {
                final dayKey = DateFormat('yyyy-MM-dd').format(day);
                final isSelected = dayKey == selectedDateStr;
                final isToday = day == todayDate;
                final hasMeals = cache.loadDailyLogs(dayKey).isNotEmpty;

                return Expanded(
                  child: GestureDetector(
                    onTap: () => _selectDate(ref, day),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF22C55E)
                            : Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest
                            .withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(12),
                        border: isToday && !isSelected
                            ? Border.all(
                          color: const Color(0xFF22C55E),
                          width: 1.2,
                        )
                            : null,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _shortWeekday(lang, day.weekday),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? Colors.black
                                  : Colors.grey.shade400,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${day.day}',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isSelected ? Colors.black : Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: hasMeals
                                  ? (isSelected
                                  ? Colors.black
                                  : const Color(0xFF22C55E))
                                  : Colors.transparent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                CalorieProgressBar(
                  title: _tr(
                    lang,
                    'Daily food target',
                    'Napi étrendi cél',
                    'Obiectiv caloric zilnic',
                  ),
                  consumedKcal: consumedKcal,
                  targetKcal: profile.targetKcal,
                ),
                const SizedBox(height: 8),
                NutritionSummary(profile: profile, compact: true),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _MacroMiniCard(
                        label: AppStrings.t(lang, 'protein'),
                        current: consumedProtein.round(),
                        target: profile.targetProtein,
                        color: const Color(0xFF38BDF8),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MacroMiniCard(
                        label: AppStrings.t(lang, 'carbs'),
                        current: consumedCarbs.round(),
                        target: profile.targetCarbs,
                        color: const Color(0xFFF59E0B),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MacroMiniCard(
                        label: AppStrings.t(lang, 'fat'),
                        current: consumedFat.round(),
                        target: profile.targetFat,
                        color: const Color(0xFFA855F7),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                if (logs.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      '${AppStrings.t(lang, 'planned_total')}: $plannedKcal / ${profile.targetKcal} kcal',
                      style: TextStyle(
                        color:
                        (plannedKcal - profile.targetKcal).abs() >
                            profile.targetKcal * .08
                            ? Colors.amber
                            : const Color(0xFF22C55E),
                      ),
                    ),
                  ),
                // Water Tracker Card
                _WaterTrackerCard(
                  label: AppStrings.t(lang, 'water_tracker'),
                  currentMl: waterMl,
                  targetMl: waterTargetMl,
                  onAdd: (delta) =>
                      ref.read(waterIntakeProvider.notifier).addWater(delta),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    AppStrings.t(lang, 'drink_goal_note'),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                  ),
                ),
                const SizedBox(height: 14),

                // Single-day & 7-day Plan Generators
                OffersShortcut(lang: lang),
                if (planNeeds.isNotEmpty)
                  OfferBasketSummary(
                    quote: offerState.pricing(selectedDateStr).quote(planNeeds),
                    preferences: offerState.preferences,
                    purchaseDate: offerState.preferences.purchaseDay(
                      selectedDateStr,
                    ),
                    lang: lang,
                  ),
                recipesAsync.when(
                  data: (recipes) => Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: generating
                              ? null
                              : () => _generatePlan(
                            context,
                            ref,
                            recipes,
                            profile,
                            prefs,
                            week: false,
                          ),
                          icon: const Icon(Icons.auto_awesome, size: 18),
                          label: Text(
                            AppStrings.t(lang, 'generate_plan'),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: generating
                              ? null
                              : () => _generatePlan(
                            context,
                            ref,
                            recipes,
                            profile,
                            prefs,
                            week: true,
                          ),
                          icon: const Icon(Icons.date_range, size: 18),
                          label: Text(
                            AppStrings.t(lang, 'generate_week'),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  loading: () =>
                  const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('Recipe load error: $e'),
                ),
                const SizedBox(height: 14),

                if (logs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: Text(
                        _tr(
                          lang,
                          'No meals planned for this day yet.',
                          'Erre a napra még nincs étrend generálva.',
                          'Nu există încă un meniu planificat pentru această zi.',
                        ),
                        style: TextStyle(color: Colors.grey.shade400),
                      ),
                    ),
                  )
                else
                  ...logs.map(
                        (entry) => Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: entry.recipeId == null
                            ? null
                            : () =>
                            _openRecipeDetails(context, ref, entry, lang),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(6, 10, 4, 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Checkbox(
                                value: entry.consumed,
                                onChanged: (_) => ref
                                    .read(dailyLogsProvider.notifier)
                                    .toggleConsumed(entry.id),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.title,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        decoration: entry.consumed
                                            ? TextDecoration.lineThrough
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${AppStrings.t(lang, entry.mealSlot)} • '
                                          '${entry.calories} kcal | '
                                          'P: ${entry.protein.round()}g '
                                          'C: ${entry.carbs.round()}g '
                                          'F: ${entry.fat.round()}g',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: Colors.grey.shade400,
                                      ),
                                    ),
                                    if (entry.recipeId != null) ...[
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(
                                            0xFF22C55E,
                                          ).withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.menu_book_outlined,
                                              size: 14,
                                              color: Color(0xFF22C55E),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              AppStrings.t(
                                                lang,
                                                'view_recipe_btn',
                                              ),
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF22C55E),
                                              ),
                                            ),
                                            const SizedBox(width: 2),
                                            const Icon(
                                              Icons.chevron_right,
                                              size: 15,
                                              color: Color(0xFF22C55E),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (action) {
                                  if (action == 'recipe' &&
                                      entry.recipeId != null) {
                                    _openRecipeDetails(
                                      context,
                                      ref,
                                      entry,
                                      lang,
                                    );
                                  } else if (action == 'swap') {
                                    _swapMeal(ref, entry);
                                  } else if (action == 'replace') {
                                    _showFoodModal(
                                      context,
                                      ref,
                                      replacingEntry: entry,
                                    );
                                  } else if (action == 'delete') {
                                    ref
                                        .read(dailyLogsProvider.notifier)
                                        .removeEntry(entry.id);
                                  }
                                },
                                itemBuilder: (_) => [
                                  if (entry.recipeId != null)
                                    PopupMenuItem(
                                      value: 'recipe',
                                      child: Text(
                                        AppStrings.t(lang, 'view_recipe_btn'),
                                      ),
                                    ),
                                  if (entry.mealSlot != 'extra')
                                    PopupMenuItem(
                                      value: 'swap',
                                      child: Text(AppStrings.t(lang, 'swap')),
                                    ),
                                  PopupMenuItem(
                                    value: 'replace',
                                    child: Text(
                                      AppStrings.t(lang, 'ate_something_else'),
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Delete'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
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
                color: Color(0xFF22C55E),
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
    ref.read(planGeneratingProvider.notifier).state = true;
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
      ref.read(planVersionProvider.notifier).state++;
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
      ref.read(planGeneratingProvider.notifier).state = false;
    }
  }

  Future<void> _showFoodModal(
      BuildContext context,
      WidgetRef ref, {
        DailyLogEntry? replacingEntry,
        String initialTitle = '',
        String? barcode,
        int baseKcal100 = 0,
        double baseProtein100 = 0,
        double baseCarbs100 = 0,
        double baseFat100 = 0,
        String source = 'custom',
      }) async {
    final isScanned = barcode != null && baseKcal100 > 0;
    int tabIndex = 0;

    final titleCtrl = TextEditingController(
      text: initialTitle.isNotEmpty
          ? initialTitle
          : (replacingEntry?.title ?? ''),
    );
    final gramsCtrl = TextEditingController(text: '100');
    final kcalCtrl = TextEditingController(
      text: baseKcal100 > 0
          ? '$baseKcal100'
          : (replacingEntry != null ? '${replacingEntry.calories}' : ''),
    );
    final proteinCtrl = TextEditingController(
      text: baseProtein100 > 0
          ? baseProtein100.toStringAsFixed(1)
          : (replacingEntry != null ? '${replacingEntry.protein}' : '0'),
    );
    final carbsCtrl = TextEditingController(
      text: baseCarbs100 > 0
          ? baseCarbs100.toStringAsFixed(1)
          : (replacingEntry != null ? '${replacingEntry.carbs}' : '0'),
    );
    final fatCtrl = TextEditingController(
      text: baseFat100 > 0
          ? baseFat100.toStringAsFixed(1)
          : (replacingEntry != null ? '${replacingEntry.fat}' : '0'),
    );

    bool saveToMyFoods = isScanned;
    String storeHint = 'lidl';
    final lang = ref.read(profileProvider).lang;

    void recalculateFromGrams(String val) {
      if (baseKcal100 <= 0) return;
      final g = double.tryParse(val.trim()) ?? 0;
      final factor = g / 100.0;
      kcalCtrl.text = (baseKcal100 * factor).round().toString();
      proteinCtrl.text = (baseProtein100 * factor).toStringAsFixed(1);
      carbsCtrl.text = (baseCarbs100 * factor).toStringAsFixed(1);
      fatCtrl.text = (baseFat100 * factor).toStringAsFixed(1);
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final List<CustomFoodItem> savedFoods = ref.watch(
            customFoodsProvider,
          );

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!isScanned)
                    SegmentedButton<int>(
                      segments: [
                        ButtonSegment(
                          value: 0,
                          label: Text(
                            replacingEntry != null
                                ? AppStrings.t(lang, 'ate_something_else')
                                : AppStrings.t(lang, 'add_extra'),
                          ),
                        ),
                        ButtonSegment(
                          value: 1,
                          label: Text('My Foods (${savedFoods.length})'),
                        ),
                      ],
                      selected: {tabIndex},
                      onSelectionChanged: (s) =>
                          setModalState(() => tabIndex = s.first),
                    ),
                  const SizedBox(height: 12),

                  if (tabIndex == 1 && !isScanned) ...[
                    if (savedFoods.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'No saved foods yet. Scan a barcode or save a custom food to reuse it in 1 tap.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey.shade400),
                        ),
                      )
                    else
                      ...savedFoods.map(
                            (food) => Card(
                          child: ListTile(
                            title: Text(
                              food.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              'Per ${food.servingGrams}g: ${food.calories} kcal • '
                                  'P: ${food.protein.round()}g C: ${food.carbs.round()}g F: ${food.fat.round()}g',
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20),
                              onPressed: () {
                                ref
                                    .read(customFoodsProvider.notifier)
                                    .deleteFood(food.id);
                                setModalState(() {});
                              },
                            ),
                            onTap: () {
                              Navigator.pop(ctx);
                              _promptPortionAndAddSavedFood(
                                context,
                                ref,
                                food,
                                replacingEntry: replacingEntry,
                              );
                            },
                          ),
                        ),
                      ),
                  ] else ...[
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(labelText: 'Food name'),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: gramsCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Portion (g)',
                            ),
                            onChanged: recalculateFromGrams,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: kcalCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Calories (kcal)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: proteinCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: '${AppStrings.t(lang, 'protein')} (g)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: carbsCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: '${AppStrings.t(lang, 'carbs')} (g)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: fatCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: '${AppStrings.t(lang, 'fat')} (g)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Save to My Foods'),
                      value: saveToMyFoods,
                      onChanged: (v) => setModalState(() => saveToMyFoods = v),
                    ),
                    if (saveToMyFoods)
                      DropdownButtonFormField<String>(
                        initialValue: storeHint,
                        decoration: const InputDecoration(labelText: 'Store'),
                        items: const [
                          DropdownMenuItem(value: 'lidl', child: Text('Lidl')),
                          DropdownMenuItem(
                            value: 'penny',
                            child: Text('Penny'),
                          ),
                          DropdownMenuItem(
                            value: 'kaufland',
                            child: Text('Kaufland'),
                          ),
                          DropdownMenuItem(
                            value: 'carrefour',
                            child: Text('Carrefour'),
                          ),
                          DropdownMenuItem(value: 'any', child: Text('Other')),
                        ],
                        onChanged: (v) {
                          if (v != null) setModalState(() => storeHint = v);
                        },
                      ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () {
                        final rawTitle = titleCtrl.text.trim();
                        final g = int.tryParse(gramsCtrl.text.trim()) ?? 100;
                        final kcal = int.tryParse(kcalCtrl.text.trim()) ?? 0;
                        if (rawTitle.isEmpty || kcal <= 0) return;

                        final protein =
                            double.tryParse(proteinCtrl.text.trim()) ?? 0;
                        final carbs =
                            double.tryParse(carbsCtrl.text.trim()) ?? 0;
                        final fat = double.tryParse(fatCtrl.text.trim()) ?? 0;

                        if (saveToMyFoods) {
                          final normFactor = g > 0 ? (100.0 / g) : 1.0;
                          ref
                              .read(customFoodsProvider.notifier)
                              .saveFood(
                            CustomFoodItem(
                              id: const Uuid().v4(),
                              barcode: barcode,
                              title: rawTitle,
                              calories: baseKcal100 > 0
                                  ? baseKcal100
                                  : (kcal * normFactor).round(),
                              protein: baseProtein100 > 0
                                  ? baseProtein100
                                  : double.parse(
                                (protein * normFactor)
                                    .toStringAsFixed(1),
                              ),
                              carbs: baseCarbs100 > 0
                                  ? baseCarbs100
                                  : double.parse(
                                (carbs * normFactor).toStringAsFixed(
                                  1,
                                ),
                              ),
                              fat: baseFat100 > 0
                                  ? baseFat100
                                  : double.parse(
                                (fat * normFactor).toStringAsFixed(1),
                              ),
                              servingGrams: 100,
                              storeHint: storeHint,
                            ),
                          );
                        }

                        final displayTitle = '$rawTitle (${g}g)';

                        if (replacingEntry != null) {
                          ref
                              .read(dailyLogsProvider.notifier)
                              .replaceEntry(
                            replacingEntry.id,
                            replacingEntry.copyWith(
                              title: displayTitle,
                              source: source,
                              calories: kcal,
                              protein: protein,
                              carbs: carbs,
                              fat: fat,
                              consumed: true,
                            ),
                          );
                        } else {
                          ref
                              .read(dailyLogsProvider.notifier)
                              .addEntry(
                            DailyLogEntry(
                              id: const Uuid().v4(),
                              logDate: ref.read(selectedDateProvider),
                              mealSlot: 'extra',
                              source: source,
                              title: displayTitle,
                              calories: kcal,
                              protein: protein,
                              carbs: carbs,
                              fat: fat,
                              consumed: true,
                            ),
                          );
                        }
                        Navigator.pop(ctx);
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _promptPortionAndAddSavedFood(
      BuildContext context,
      WidgetRef ref,
      CustomFoodItem food, {
        DailyLogEntry? replacingEntry,
      }) async {
    final gramsCtrl = TextEditingController(text: '${food.servingGrams}');

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final g =
              double.tryParse(gramsCtrl.text.trim()) ??
                  food.servingGrams.toDouble();
          final factor = g / food.servingGrams.clamp(1, 10000);
          final kcal = (food.calories * factor).round();
          final p = food.protein * factor;
          final c = food.carbs * factor;
          final f = food.fat * factor;

          return AlertDialog(
            title: Text(food.title),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: gramsCtrl,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Grams eaten (g)',
                  ),
                  onChanged: (_) => setDialogState(() {}),
                ),
                const SizedBox(height: 12),
                Text(
                  '$kcal kcal • P: ${p.round()}g | C: ${c.round()}g | F: ${f.round()}g',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF22C55E),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (kcal <= 0) return;
                  final displayTitle = '${food.title} (${g.round()}g)';
                  if (replacingEntry != null) {
                    ref
                        .read(dailyLogsProvider.notifier)
                        .replaceEntry(
                      replacingEntry.id,
                      replacingEntry.copyWith(
                        title: displayTitle,
                        source: 'custom',
                        calories: kcal,
                        protein: double.parse(p.toStringAsFixed(1)),
                        carbs: double.parse(c.toStringAsFixed(1)),
                        fat: double.parse(f.toStringAsFixed(1)),
                        consumed: true,
                      ),
                    );
                  } else {
                    ref
                        .read(dailyLogsProvider.notifier)
                        .addEntry(
                      DailyLogEntry(
                        id: const Uuid().v4(),
                        logDate: ref.read(selectedDateProvider),
                        mealSlot: 'extra',
                        source: 'custom',
                        title: displayTitle,
                        calories: kcal,
                        protein: double.parse(p.toStringAsFixed(1)),
                        carbs: double.parse(c.toStringAsFixed(1)),
                        fat: double.parse(f.toStringAsFixed(1)),
                        consumed: true,
                      ),
                    );
                  }
                  Navigator.pop(ctx);
                },
                child: const Text('Add'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openBarcodeScanner(BuildContext context, WidgetRef ref) async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SizedBox(
        height: 420,
        child: MobileScanner(
          onDetect: (capture) {
            final value = capture.barcodes.firstOrNull?.rawValue;
            if (value != null && value.isNotEmpty) {
              Navigator.pop(ctx, value);
            }
          },
        ),
      ),
    );

    if (code == null || !context.mounted) return;

    final product = await ref.read(barcodeServiceProvider).lookupBarcode(code);
    if (!context.mounted) return;

    if (product == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Product not found for barcode: $code')),
      );
      return;
    }

    await _showFoodModal(
      context,
      ref,
      initialTitle: product.name,
      barcode: product.barcode,
      baseKcal100: product.kcalPer100g,
      baseProtein100: product.proteinPer100g,
      baseCarbs100: product.carbsPer100g,
      baseFat100: product.fatPer100g,
      source: 'barcode',
    );
  }
}

class _WaterTrackerCard extends StatelessWidget {
  final String label;
  final int currentMl;
  final int targetMl;
  final void Function(int deltaMl) onAdd;

  const _WaterTrackerCard({
    required this.label,
    required this.currentMl,
    required this.targetMl,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = (currentMl / targetMl.clamp(1, 10000)).clamp(0.0, 1.0);
    final currentL = (currentMl / 1000).toStringAsFixed(2);
    final targetL = (targetMl / 1000).toStringAsFixed(1);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.water_drop, size: 18, color: Color(0xFF06B6D4)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$label • $currentL / $targetL L',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _WaterChipButton(
                label: '-250',
                onTap: currentMl > 0 ? () => onAdd(-250) : null,
              ),
              _WaterChipButton(
                label: '+250',
                highlight: true,
                onTap: () => onAdd(250),
              ),
              _WaterChipButton(
                label: '+500',
                highlight: true,
                onTap: () => onAdd(500),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 7,
              backgroundColor: Colors.grey.withValues(alpha: 0.2),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFF06B6D4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WaterChipButton extends StatelessWidget {
  final String label;
  final bool highlight;
  final VoidCallback? onTap;

  const _WaterChipButton({
    required this.label,
    this.highlight = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: highlight
              ? const Color(0xFF06B6D4).withValues(alpha: 0.2)
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: onTap == null
                ? Colors.grey
                : (highlight ? const Color(0xFF22D3EE) : Colors.white70),
          ),
        ),
      ),
    );
  }
}

class _MacroMiniCard extends StatelessWidget {
  final String label;
  final int current;
  final int target;
  final Color color;

  const _MacroMiniCard({
    required this.label,
    required this.current,
    required this.target,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = (current / target.clamp(1, 9999)).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            '${current}g / ${target}g',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: Colors.grey.withValues(alpha: 0.2),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}
