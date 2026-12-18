import '../../core/ui/app_select_field.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/utils/offer_pricing.dart';
import '../../data/local/app_providers.dart';
import '../../data/local/offer_providers.dart';
import '../../data/models/catalogue_offer.dart';
import '../../data/models/models.dart';
import '../offers/offer_widgets.dart';

class ShoppingScreen extends ConsumerStatefulWidget {
  const ShoppingScreen({super.key});
  @override
  ConsumerState<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends ConsumerState<ShoppingScreen> {
  int _days = 7;
  String _store = 'all';
  final _checked = <String>{};
  String? _checkScope;
  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    String t(String en, String hu, String ro) => offerText(lang, en, hu, ro);
    final date = ref.watch(selectedDateProvider),
        cache = ref.watch(hiveCacheProvider);
    final checkScope = '${cache.scope}:$date:$_days';
    if (_checkScope != checkScope) {
      _checked.clear();
      _checkScope = checkScope;
    }
    final offers = ref.watch(offersProvider);
    ref.watch(dailyLogsProvider);
    ref.watch(planVersionProvider);
    final recipes = ref.watch(recipesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t(lang, 'shopping_list'))),
      body: recipes.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Text(
            t(
              'Recipes could not be loaded.',
              'A recepteket nem sikerült betölteni.',
              'Rețetele nu au putut fi încărcate.',
            ),
          ),
        ),
        data: (data) {
          final start = DateTime.parse(date), logs = <DailyLogEntry>[];
          var plannedDays = 0;
          for (var i = 0; i < _days; i++) {
            final dayLogs = cache.loadDailyLogs(
              calendarDay(DateTime(start.year, start.month, start.day + i)),
            );
            if (dayLogs.any((e) => e.source == 'plan' && e.recipeId != null))
              plannedDays++;
            logs.addAll(dayLogs);
          }
          final needs = OfferPricing.forLogs(logs, data);
          final prefs = offers.preferences.copyWith(
            stores: _store == 'all'
                ? offers.preferences.stores
                : offers.preferences.stores.contains(_store)
                ? {_store}
                : <String>{},
          );
          final purchaseDate = prefs.purchaseDay(date);
          final quote = OfferPricing(
            offers.offers,
            prefs,
            purchaseDate,
          ).quote(needs);
          final names = {
            for (final need in needs)
              need.key: need.ingredient.displayName(lang),
          };
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              OffersShortcut(lang: lang),
              const SizedBox(height: 8),
              AppChoiceGroup<int>(
                segments: [
                  for (final days in [1, 3, 7])
                    ButtonSegment(
                      value: days,
                      label: Text(AppStrings.t(lang, 'days_$days')),
                    ),
                ],
                selected: {_days},
                onSelectionChanged: (value) =>
                    setState(() => _days = value.first),
              ),
              const SizedBox(height: 8),
              Text(
                t(
                  'Compare prices in',
                  'Árak összehasonlítása itt',
                  'Compară prețurile în',
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final store in ['all', ...offerStores])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            store == 'all'
                                ? AppStrings.t(lang, 'all_stores')
                                : store.toUpperCase(),
                          ),
                          selected: _store == store,
                          onSelected: (_) => setState(() => _store = store),
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                t(
                  'From $date • $plannedDays/$_days days planned',
                  '$date-tól • $plannedDays/$_days nap betervezve',
                  'Din $date • $plannedDays/$_days zile planificate',
                ),
              ),
              if (needs.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    t(
                      'Generate a meal plan on the Today tab first.',
                      'Előbb készíts étrendet a Ma fülön.',
                      'Generează mai întâi un meniu în fila Azi.',
                    ),
                  ),
                ),
              if (needs.isNotEmpty) ...[
                OfferBasketSummary(
                  quote: quote,
                  preferences: prefs,
                  purchaseDate: purchaseDate,
                  lang: lang,
                  fullWeek: _days == 7,
                ),
                TextButton.icon(
                  icon: const Icon(Icons.copy),
                  label: Text(
                    t(
                      'Copy shopping list',
                      'Bevásárlólista másolása',
                      'Copiază lista',
                    ),
                  ),
                  onPressed: () {
                    final text = [
                      '${t('Purchase date', 'Bevásárlás napja', 'Data cumpărăturilor')}: $purchaseDate',
                      for (final line in quote.purchases)
                        '${line.offer.store.toUpperCase()} ${line.offer.branch}: ${line.offer.title} • '
                            '${line.pricedUnits.toStringAsFixed(line.offer.soldByWeight ? 2 : 0)} × ${line.offer.packageText.isEmpty ? '${line.offer.packQuantity} ${line.offer.packUnit}' : line.offer.packageText} • ${line.cost.toStringAsFixed(2)} lei',
                      for (final need in quote.unknown)
                        '${names[need.key]}: ${need.quantityKnown ? '${need.grams.round()} g' : ''} • ${t('price unknown', 'ár ismeretlen', 'preț necunoscut')}',
                      '${t('Known subtotal', 'Ismert részösszeg', 'Subtotal cunoscut')}: ${quote.knownTotal.toStringAsFixed(2)} lei',
                    ].join('\n');
                    Clipboard.setData(ClipboardData(text: text));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          t(
                            'Shopping list copied',
                            'Bevásárlólista másolva',
                            'Lista a fost copiată',
                          ),
                        ),
                      ),
                    );
                  },
                ),
                for (final line in quote.purchases)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: CheckboxListTile(
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _checked.contains(line.offer.id),
                      onChanged: (value) => setState(() {
                        value == true
                            ? _checked.add(line.offer.id)
                            : _checked.remove(line.offer.id);
                      }),
                      title: Text(
                        '${line.offer.title} • ${line.cost.toStringAsFixed(2)} lei',
                      ),
                      subtitle: Text(
                        '${line.offer.store.toUpperCase()}${line.offer.branch.isEmpty ? '' : ' • ${line.offer.branch}'}\n'
                            '${line.pricedUnits.toStringAsFixed(line.offer.soldByWeight ? 2 : 0)} × ${line.offer.packQuantity} ${line.offer.packUnit}'
                            '${line.offer.soldByWeight ? ' • ${t('weighed estimate', 'mérlegelt becslés', 'estimare cântărită')}' : ' • ${t('whole packages', 'teljes csomag', 'ambalaje întregi')}'}\n'
                            '${line.ingredientKeys.map((key) => names[key] ?? key).join(', ')}: ${line.coveredRecipeGrams.round()} g\n'
                            '${line.offer.validFrom} – ${line.offer.validTo}',
                      ),
                    ),
                  ),
                if (quote.unknown.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      t(
                        'Ingredients without a confirmed price',
                        'Megerősített ár nélküli alapanyagok',
                        'Ingrediente fără preț confirmat',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                for (final need in quote.unknown)
                  CheckboxListTile(
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _checked.contains(need.key),
                    onChanged: (value) => setState(() {
                      value == true
                          ? _checked.add(need.key)
                          : _checked.remove(need.key);
                    }),
                    title: Text(need.ingredient.displayName(lang)),
                    subtitle: Text(
                      t(
                        'Price unknown • assign a product in Shop offers',
                        'Ár ismeretlen • rendelj hozzá terméket a Bolti akcióknál',
                        'Preț necunoscut • asociază un produs în Oferte magazine',
                      ),
                    ),
                    secondary: need.quantityKnown
                        ? Text('${need.grams.round()} g')
                        : null,
                  ),
              ],
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}
