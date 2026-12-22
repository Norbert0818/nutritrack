import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/account_strings.dart';
import '../../core/l10n/food_strings.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/food_reference.dart';
import 'food_source_info.dart';

List<FoodReference> _parse(String raw) => [
  for (final item in jsonDecode(raw)['foods'] as List)
    FoodReference.fromJson(Map<String, dynamic>.from(item)),
];
final baseFoodsProvider = FutureProvider<List<FoodReference>>(
      (ref) async => compute(
    _parse,
    await rootBundle.loadString('assets/data/basic_foods_usda_2026.json'),
  ),
);

class BaseFoodPicker extends ConsumerStatefulWidget {
  const BaseFoodPicker({super.key});
  @override
  ConsumerState<BaseFoodPicker> createState() => _BaseFoodPickerState();
}

class _BaseFoodPickerState extends ConsumerState<BaseFoodPicker> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          accountText(
            lang,
            'Basic foods',
            'Alapélelmiszerek',
            'Alimente de bază',
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: TextField(
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: FoodStrings.t(lang, 'search_food'),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            Expanded(
              child: BaseFoodBrowser(
                query: _query,
                onSelected: (food) => Navigator.pop(context, food),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BaseFoodBrowser extends ConsumerWidget {
  final String query;
  final ValueChanged<FoodReference> onSelected;
  const BaseFoodBrowser({
    super.key,
    required this.query,
    required this.onSelected,
  });
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(profileProvider).lang;
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    return ref
        .watch(baseFoodsProvider)
        .when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(
        child: TextButton(
          onPressed: () => ref.invalidate(baseFoodsProvider),
          child: Text(
            t(
              'Reload food database',
              'Élelmiszer-adatbázis újratöltése',
              'Reîncarcă baza de alimente',
            ),
          ),
        ),
      ),
      data: (foods) {
        final words = normalizeFoodSearch(query)
            .split(RegExp(r'\s+'))
            .where((s) => s.isNotEmpty)
            .toList();
        final filtered = words.isEmpty
            ? [...foods]
            : foods.where((food) {
          final haystack = food.searchable;
          return words.every(haystack.contains);
        }).toList();
        filtered.sort(
              (a, b) => a.name(lang).compareTo(b.name(lang)) != 0
              ? a.name(lang).compareTo(b.name(lang))
              : a.detail(lang).compareTo(b.detail(lang)),
        );
        return ListView.builder(
          key: const ValueKey('base-food-list'),
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          itemCount: filtered.length + 1,
          itemBuilder: (context, index) {
            if (index == 0)
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${filtered.length} / ${foods.length} · USDA 2026 · 100 g',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      t(
                        'Choose raw or cooked to match what you weighed.',
                        'A lemért állapot szerint válassz: nyers vagy főtt/sült.',
                        'Alege crud sau gătit, după ce ai cântărit.',
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => showFoodSource(context, lang),
                      icon: const Icon(Icons.info_outline, size: 18),
                      label: Text(
                        t(
                          'About these values',
                          'Az értékekről',
                          'Despre aceste valori',
                        ),
                      ),
                    ),
                    if (filtered.isEmpty)
                      Text(FoodStrings.t(lang, 'no_results')),
                  ],
                ),
              );
            final food = filtered[index - 1];
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(food.name(lang)),
                subtitle: Text(
                  '${food.detail(lang).isEmpty ? '' : '${food.detail(lang)}\n'}'
                      '${FoodStrings.nutrients(food.per100g)} / 100 g${food.trace.isEmpty ? '' : ' · ≈'}',
                ),
                isThreeLine: false,
                trailing: const Icon(Icons.add_circle_outline),
                onTap: () => onSelected(food),
              ),
            );
          },
        );
      },
    );
  }
}
