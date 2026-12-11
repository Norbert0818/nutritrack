import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:uuid/uuid.dart';
import '../../core/l10n/app_strings.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/models.dart';
import 'widgets/calorie_progress_bar.dart';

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
    if (diff == -1) return '${AppStrings.t(lang, 'yesterday_label')} • $datePart';
    return '${_shortWeekday(lang, date.weekday)} • ${DateFormat('yyyy.MM.dd').format(date)}';
  }

  Future<void> _selectDate(WidgetRef ref, DateTime date) async {
    final key = DateFormat('yyyy-MM-dd').format(date);
    ref.read(selectedDateProvider.notifier).state = key;

    // If local cache is empty for this day and user is signed in, pull from cloud
    final cache = ref.read(hiveCacheProvider);
    if (cache.loadDailyLogs(key).isEmpty) {
      final cloudLogs = await ref.read(syncServiceProvider).fetchDailyLogs(key);
      if (cloudLogs.isNotEmpty) {
        await cache.saveDailyLogs(key, cloudLogs);
        ref.invalidate(dailyLogsProvider);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final prefs = ref.watch(foodPrefsProvider);
    final selectedDateStr = ref.watch(selectedDateProvider);
    final logs = ref.watch(dailyLogsProvider);
    final recipesAsync = ref.watch(recipesProvider);
    final cache = ref.watch(hiveCacheProvider);
    final lang = profile.lang;

    final selectedDate = DateTime.tryParse(selectedDateStr) ?? DateTime.now();
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);

    // Show 7 days centered near the selected date (or Today..+6 days)
    final anchorStart = selectedDate.isBefore(todayDate.subtract(const Duration(days: 1)))
        ? selectedDate.subtract(const Duration(days: 2))
        : todayDate.subtract(const Duration(days: 1));
    final weekDays = List.generate(
      7,
          (i) => DateTime(anchorStart.year, anchorStart.month, anchorStart.day + i),
    );

    final consumedLogs = logs.where((e) => e.consumed).toList();
    final consumedKcal =
    consumedLogs.fold<int>(0, (sum, e) => sum + e.calories);
    final consumedProtein =
    consumedLogs.fold<double>(0, (sum, e) => sum + e.protein);
    final consumedCarbs =
    consumedLogs.fold<double>(0, (sum, e) => sum + e.carbs);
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
            onPressed: () => _showCustomFoodDialog(context, ref),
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
                bottom: BorderSide(color: Colors.grey.withOpacity(0.15)),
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
                            .withOpacity(0.35),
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
                  consumedKcal: consumedKcal,
                  targetKcal: profile.targetKcal,
                ),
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
                const SizedBox(height: 14),
                recipesAsync.when(
                  data: (recipes) => FilledButton.icon(
                    onPressed: () => ref
                        .read(dailyLogsProvider.notifier)
                        .generateDailyPlan(
                      allRecipes: recipes,
                      profile: profile,
                      prefs: prefs,
                    ),
                    icon: const Icon(Icons.auto_awesome),
                    label: Text(AppStrings.t(lang, 'generate_plan')),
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
                            : () => _openRecipeDetails(
                          context,
                          ref,
                          entry,
                          lang,
                        ),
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
                                          color: const Color(0xFF22C55E)
                                              .withOpacity(0.15),
                                          borderRadius:
                                          BorderRadius.circular(8),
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
                                    _showCustomFoodDialog(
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
                  '${_tr(lang, 'Portion', 'Adag', 'Porție')}: ${scale.toStringAsFixed(2)}x',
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
            ...recipe.ingredients.map((ing) {
              final scaledGrams = (ing.grams * scale).round();
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text('• ${ing.name.of(lang)}')),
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
                      entry.consumed
                          ? Icons.undo
                          : Icons.check_circle_outline,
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
      r.mealType == entry.mealSlot &&
          r.id != entry.recipeId &&
          !prefs.excluded.contains(r.id),
    )
        .toList();
    if (candidates.isEmpty) return;

    final next = candidates[Random().nextInt(candidates.length)];
    final scale = (entry.calories / next.baseCalories.clamp(1, 9999))
        .clamp(0.55, 2.3);

    ref.read(dailyLogsProvider.notifier).replaceEntry(
      entry.id,
      entry.copyWith(
        recipeId: next.id,
        source: 'plan',
        title: next.title.of(profile.lang),
        scaleFactor: double.parse(scale.toStringAsFixed(2)),
        calories: (next.baseCalories * scale).round(),
        protein: double.parse((next.baseProtein * scale).toStringAsFixed(1)),
        carbs: double.parse((next.baseCarbs * scale).toStringAsFixed(1)),
        fat: double.parse((next.baseFat * scale).toStringAsFixed(1)),
        consumed: false,
      ),
    );
  }

  Future<void> _showCustomFoodDialog(
      BuildContext context,
      WidgetRef ref, {
        DailyLogEntry? replacingEntry,
        String initialTitle = '',
        int initialKcal = 0,
        double initialProtein = 0,
        double initialCarbs = 0,
        double initialFat = 0,
        String source = 'custom',
      }) async {
    final titleCtrl = TextEditingController(
      text: initialTitle.isNotEmpty
          ? initialTitle
          : (replacingEntry?.title ?? ''),
    );
    final kcalCtrl = TextEditingController(
      text: initialKcal > 0
          ? '$initialKcal'
          : (replacingEntry != null ? '${replacingEntry.calories}' : ''),
    );
    final proteinCtrl = TextEditingController(
      text: initialProtein > 0
          ? initialProtein.toStringAsFixed(1)
          : (replacingEntry != null ? '${replacingEntry.protein}' : '0'),
    );
    final carbsCtrl = TextEditingController(
      text: initialCarbs > 0
          ? initialCarbs.toStringAsFixed(1)
          : (replacingEntry != null ? '${replacingEntry.carbs}' : '0'),
    );
    final fatCtrl = TextEditingController(
      text: initialFat > 0
          ? initialFat.toStringAsFixed(1)
          : (replacingEntry != null ? '${replacingEntry.fat}' : '0'),
    );

    final lang = ref.read(profileProvider).lang;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          replacingEntry != null
              ? AppStrings.t(lang, 'ate_something_else')
              : AppStrings.t(lang, 'add_extra'),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Food name'),
              ),
              TextField(
                controller: kcalCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Calories (kcal)'),
              ),
              TextField(
                controller: proteinCtrl,
                keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: '${AppStrings.t(lang, 'protein')} (g)',
                ),
              ),
              TextField(
                controller: carbsCtrl,
                keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: '${AppStrings.t(lang, 'carbs')} (g)',
                ),
              ),
              TextField(
                controller: fatCtrl,
                keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: '${AppStrings.t(lang, 'fat')} (g)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final title = titleCtrl.text.trim();
              final kcal = int.tryParse(kcalCtrl.text.trim()) ?? 0;
              if (title.isEmpty || kcal <= 0) return;

              final protein = double.tryParse(proteinCtrl.text.trim()) ?? 0;
              final carbs = double.tryParse(carbsCtrl.text.trim()) ?? 0;
              final fat = double.tryParse(fatCtrl.text.trim()) ?? 0;

              if (replacingEntry != null) {
                ref.read(dailyLogsProvider.notifier).replaceEntry(
                  replacingEntry.id,
                  replacingEntry.copyWith(
                    title: title,
                    source: source,
                    calories: kcal,
                    protein: protein,
                    carbs: carbs,
                    fat: fat,
                    consumed: true,
                  ),
                );
              } else {
                ref.read(dailyLogsProvider.notifier).addEntry(
                  DailyLogEntry(
                    id: const Uuid().v4(),
                    logDate: ref.read(selectedDateProvider),
                    mealSlot: 'extra',
                    source: source,
                    title: title,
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

    await _showCustomFoodDialog(
      context,
      ref,
      initialTitle: '${product.name} (100g)',
      initialKcal: product.kcalPer100g,
      initialProtein: product.proteinPer100g,
      initialCarbs: product.carbsPer100g,
      initialFat: product.fatPer100g,
      source: 'barcode',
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
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withOpacity(0.35),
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
              backgroundColor: Colors.grey.withOpacity(0.2),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}