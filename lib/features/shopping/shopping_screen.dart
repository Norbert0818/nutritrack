import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/app_strings.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/models.dart';

class ShoppingScreen extends ConsumerStatefulWidget {
  const ShoppingScreen({super.key});

  @override
  ConsumerState<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends ConsumerState<ShoppingScreen> {
  int _days = 3;
  String _storeFilter = 'all';
  final Set<String> _checked = {};

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final logs = ref.watch(dailyLogsProvider);
    final recipesAsync = ref.watch(recipesProvider);
    final lang = profile.lang;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.t(lang, 'shopping_list')),
        actions: [
          IconButton(
            icon: const Icon(Icons.copy),
            onPressed: () {
              final recipes = recipesAsync.valueOrNull ?? [];
              final items = _aggregate(logs, recipes, lang);
              final text = items
                  .map((e) => '- ${e.name}: ${e.grams.round()} g [${e.store.toUpperCase()}]')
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
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 1, label: Text(AppStrings.t(lang, 'days_1'))),
                ButtonSegment(value: 3, label: Text(AppStrings.t(lang, 'days_3'))),
                ButtonSegment(value: 7, label: Text(AppStrings.t(lang, 'days_7'))),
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
                for (final store in ['all', 'lidl', 'penny', 'kaufland', 'carrefour'])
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
          const SizedBox(height: 8),
          Expanded(
            child: recipesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (recipes) {
                final items = _aggregate(logs, recipes, lang);
                if (items.isEmpty) {
                  return Center(
                    child: Text(AppStrings.t(lang, 'generate_plan')),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: items.length,
                  itemBuilder: (_, index) {
                    final item = items[index];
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
                          decoration: done ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      subtitle: Text(item.store.toUpperCase()),
                      secondary: Text(
                        '${item.grams.round()} g',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<_AggregatedItem> _aggregate(
      List<DailyLogEntry> logs,
      List<Recipe> recipes,
      String lang,
      ) {
    final recipeMap = {for (final r in recipes) r.id: r};
    final totals = <String, _AggregatedItem>{};

    for (final entry in logs) {
      if (entry.recipeId == null) continue;
      final recipe = recipeMap[entry.recipeId];
      if (recipe == null) continue;

      for (final ing in recipe.ingredients) {
        if (_storeFilter != 'all' &&
            ing.store != _storeFilter &&
            ing.store != 'any') {
          continue;
        }
        final name = ing.name.of(lang);
        final key = '${name.toLowerCase()}_${ing.store}';
        final grams = ing.grams * entry.scaleFactor * _days;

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

    final list = totals.values.toList()
      ..sort((a, b) => a.store.compareTo(b.store));
    return list;
  }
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

  _AggregatedItem addGrams(double extra) => _AggregatedItem(
    key: key,
    name: name,
    store: store,
    grams: grams + extra,
  );
}