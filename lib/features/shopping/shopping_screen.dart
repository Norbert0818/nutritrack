import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/l10n/app_strings.dart';
import '../../data/local/app_providers.dart';
import '../../data/local/hive_cache.dart';
import '../../data/models/models.dart';

class ShoppingScreen extends ConsumerStatefulWidget {
  const ShoppingScreen({super.key});

  @override
  ConsumerState<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends ConsumerState<ShoppingScreen> {
  int _days = 7;
  String _storeFilter = 'all';
  final Set<String> _checked = {};

  String _tr(String lang, String en, String hu, String ro) {
    if (lang == 'hu') return hu;
    if (lang == 'ro') return ro;
    return en;
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final selectedDateStr = ref.watch(selectedDateProvider);
    ref.watch(dailyLogsProvider);
    ref.watch(planVersionProvider);
    final recipesAsync = ref.watch(recipesProvider);
    final cache = ref.watch(hiveCacheProvider);
    final lang = profile.lang;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.t(lang, 'shopping_list')),
        actions: [
          IconButton(
            icon: const Icon(Icons.copy),
            onPressed: () {
              final recipes = recipesAsync.valueOrNull ?? [];
              final result = _aggregate(
                cache: cache,
                startDateStr: selectedDateStr,
                recipes: recipes,
                lang: lang,
              );
              final text = result.items
                  .map(
                    (e) =>
                '- ${e.name}: ${e.grams.round()} g [${e.store.toUpperCase()}]',
              )
                  .join('\n');
              Clipboard.setData(ClipboardData(text: text));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Shopping list copied')),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(
                  value: 1,
                  label: Text(AppStrings.t(lang, 'days_1')),
                ),
                ButtonSegment(
                  value: 3,
                  label: Text(AppStrings.t(lang, 'days_3')),
                ),
                ButtonSegment(
                  value: 7,
                  label: Text(AppStrings.t(lang, 'days_7')),
                ),
              ],
              selected: {_days},
              onSelectionChanged: (s) => setState(() => _days = s.first),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                for (final store in [
                  'all',
                  'lidl',
                  'penny',
                  'kaufland',
                  'carrefour',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        store == 'all'
                            ? AppStrings.t(lang, 'all_stores')
                            : store.toUpperCase(),
                      ),
                      selected: _storeFilter == store,
                      onSelected: (_) => setState(() => _storeFilter = store),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: recipesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (recipes) {
                final result = _aggregate(
                  cache: cache,
                  startDateStr: selectedDateStr,
                  recipes: recipes,
                  lang: lang,
                );

                if (result.items.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _tr(
                          lang,
                          'No planned meals found starting from $selectedDateStr. Generate a day or 7-day plan on the Today tab.',
                          'Nem található betervezett étkezés ettől a naptól: $selectedDateStr. Generálj napi vagy 7 napos étrendet a Ma fülön.',
                          'Nu există mese planificate începând cu $selectedDateStr. Generează un meniu pe 1 sau 7 zile în fila Azi.',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade400),
                      ),
                    ),
                  );
                }

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.event_available,
                            size: 16,
                            color: result.plannedDaysCount == _days
                                ? const Color(0xFF22C55E)
                                : Colors.amber,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _tr(
                                lang,
                                'From $selectedDateStr • ${result.plannedDaysCount}/$_days days planned',
                                '$selectedDateStr-tól • ${result.plannedDaysCount}/$_days nap betervezve',
                                'Din $selectedDateStr • ${result.plannedDaysCount}/$_days zile planificate',
                              ),
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Colors.grey.shade400,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: result.items.length,
                        itemBuilder: (_, index) {
                          final item = result.items[index];
                          final done = _checked.contains(item.key);
                          return CheckboxListTile(
                            value: done,
                            onChanged: (_) => setState(() {
                              if (done) {
                                _checked.remove(item.key);
                              } else {
                                _checked.add(item.key);
                              }
                            }),
                            title: Text(
                              item.name,
                              style: TextStyle(
                                decoration: done
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            subtitle: Text(item.store.toUpperCase()),
                            secondary: Text(
                              '${item.grams.round()} g',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  _AggregatedResult _aggregate({
    required HiveCache cache,
    required String startDateStr,
    required List<Recipe> recipes,
    required String lang,
  }) {
    final startDate = DateTime.tryParse(startDateStr) ?? DateTime.now();
    final recipeMap = {for (final r in recipes) r.id: r};
    final totals = <String, _AggregatedItem>{};
    int plannedDays = 0;

    for (int i = 0; i < _days; i++) {
      final day = DateTime(startDate.year, startDate.month, startDate.day + i);
      final dayKey = DateFormat('yyyy-MM-dd').format(day);
      final dayLogs = cache.loadDailyLogs(dayKey);

      final recipeEntries = dayLogs
          .where((e) => e.recipeId != null && e.source == 'plan')
          .toList();
      if (recipeEntries.isEmpty) continue;
      plannedDays++;

      for (final entry in recipeEntries) {
        final recipe = recipeMap[entry.recipeId];
        if (recipe == null) continue;

        for (final item in recipe.ingredients.asMap().entries) {
          final ing = item.value;
          if (_storeFilter != 'all' &&
              ing.store != _storeFilter &&
              ing.store != 'any') {
            continue;
          }
          final name = ing.displayName(lang);
          final key = '${name.toLowerCase()}_${ing.store}';
          final grams = entry.gramsForIngredient(item.key, ing.grams);

          if (totals.containsKey(key)) {
            totals[key] = totals[key]!.addGrams(grams);
          } else {
            totals[key] = _AggregatedItem(
              key: key,
              name: name,
              store: ing.store,
              grams: grams,
            );
          }
        }
      }
    }

    final list = totals.values.toList()
      ..sort((a, b) {
        final storeCmp = a.store.compareTo(b.store);
        return storeCmp != 0 ? storeCmp : a.name.compareTo(b.name);
      });

    return _AggregatedResult(items: list, plannedDaysCount: plannedDays);
  }
}

class _AggregatedResult {
  final List<_AggregatedItem> items;
  final int plannedDaysCount;

  const _AggregatedResult({
    required this.items,
    required this.plannedDaysCount,
  });
}

class _AggregatedItem {
  final String key;
  final String name;
  final String store;
  final double grams;

  const _AggregatedItem({
    required this.key,
    required this.name,
    required this.store,
    required this.grams,
  });

  _AggregatedItem addGrams(double extra) =>
      _AggregatedItem(key: key, name: name, store: store, grams: grams + extra);
}
