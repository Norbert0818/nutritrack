import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/l10n/account_strings.dart';
import '../../core/l10n/food_strings.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/food_reference.dart';

List<FoodReference> _parse(String raw) => [
  for (final item in jsonDecode(raw)['foods'] as List)
    FoodReference.fromJson(Map<String, dynamic>.from(item)),
];
final baseFoodsProvider = FutureProvider<List<FoodReference>>(
      (ref) async => compute(
    _parse,
    await rootBundle.loadString('assets/data/basic_foods_cofid_2021.json'),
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
        final words = normalizeFoodSearch(
          query,
        ).split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
        final filtered = words.isEmpty
            ? foods
            : foods.where((food) {
          final haystack = food.searchable;
          return words.every(haystack.contains);
        }).toList();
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
                      '${filtered.length} / ${foods.length} · CoFID 2021 · 100 g',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      t(
                        'Per 100 g of the described food. Choose raw or cooked to match what you weighed.',
                        '100 g a leírt ételből. A lemért állapot szerint válassz: nyers vagy főtt.',
                        'La 100 g de aliment descris. Alege crud sau gătit, în funcție de ce ai cântărit.',
                      ),
                    ),
                    TextButton(
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: Text(
                            t('Data source', 'Adatforrás', 'Sursa datelor'),
                          ),
                          content: const SingleChildScrollView(
                            child: SelectableText(
                              'Public Health England · CoFID 2021\nCrown copyright 2021.\nContains public sector information licensed under the Open Government Licence v3.0.\n\nhttps://www.gov.uk/government/publications/composition-of-foods-integrated-dataset-cofid\n\nhttps://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => launchUrl(
                                Uri.parse(
                                  'https://www.gov.uk/government/publications/composition-of-foods-integrated-dataset-cofid',
                                ),
                                mode: LaunchMode.externalApplication,
                              ),
                              child: Text(t('Source', 'Forrás', 'Sursă')),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: Text(t('Close', 'Bezárás', 'Închide')),
                            ),
                          ],
                        ),
                      ),
                      child: Text(
                        t(
                          'Source and licence',
                          'Forrás és licenc',
                          'Sursă și licență',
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
              child: ListTile(
                title: Text(food.name(lang)),
                subtitle: Text(
                  '${food.name(lang) == food.en ? '' : '${food.en}\n'}'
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
