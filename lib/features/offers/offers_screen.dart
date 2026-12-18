import '../../core/ui/app_select_field.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/app_providers.dart';
import '../../data/local/offer_providers.dart';
import '../../data/models/catalogue_offer.dart';
import '../../data/models/models.dart';
import 'offer_widgets.dart';
import 'offer_forms.dart';

class OffersScreen extends ConsumerStatefulWidget {
  const OffersScreen({super.key});
  @override
  ConsumerState<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends ConsumerState<OffersScreen> {
  String _search = '';
  bool _onlyFavorites = false;
  int _limit = 40;
  final _budget = TextEditingController();
  @override
  void initState() {
    super.initState();
    final value = ref.read(offersProvider).preferences.weeklyBudget;
    _budget.text = value?.toStringAsFixed(2) ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(offersProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    _budget.dispose();
    super.dispose();
  }

  void _message(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    String t(String en, String hu, String ro) => offerText(lang, en, hu, ro);
    final state = ref.watch(offersProvider), prefs = state.preferences;
    final notifier = ref.read(offersProvider.notifier);
    final date = prefs.purchaseDay(ref.watch(selectedDateProvider));
    final recipes = ref.watch(recipesProvider).valueOrNull ?? <Recipe>[];
    final ingredients = <String, RecipeIngredient>{
      for (final recipe in recipes)
        for (final ingredient in recipe.ingredients)
          ingredientKey(ingredient): ingredient,
    };
    final offers =
    state.offers
        .where(
          (offer) =>
      offer.validOn(date) &&
          prefs.stores.contains(offer.store) &&
          (offer.scope == 'national' ||
              (prefs.city.isNotEmpty &&
                  offer.scope == 'city' &&
                  normalizedFoodName(offer.city) ==
                      normalizedFoodName(prefs.city))) &&
          (!_onlyFavorites ||
              prefs.favorites.containsKey(offer.productKey)) &&
          normalizedFoodName(
            offer.title,
          ).contains(normalizedFoodName(_search)),
    )
        .toList()
      ..sort((a, b) {
        final favorite =
            (prefs.favorites.containsKey(b.productKey) ? 1 : 0) -
                (prefs.favorites.containsKey(a.productKey) ? 1 : 0);
        return favorite != 0 ? favorite : a.title.compareTo(b.title);
      });
    final newFavorites = state.newFavoriteOffers(date);
    final currentProductKeys = offers.map((offer) => offer.productKey).toSet();
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Shop offers', 'Bolti akciók', 'Oferte magazine')),
        actions: [
          IconButton(
            tooltip: t(
              'Refresh saved catalogues',
              'Katalógusok frissítése',
              'Actualizează cataloagele',
            ),
            onPressed: state.refreshing
                ? null
                : () => notifier.refresh(force: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (state.refreshing) const LinearProgressIndicator(),
          if (state.error != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  t(
                    'Offers could not be downloaded. Saved prices remain available. Server setup is described in the update package.',
                    'Az ajánlatokat most nem sikerült letölteni. A mentett árak elérhetők. A szerver beállítását a frissítőcsomag leírja.',
                    'Ofertele nu au putut fi descărcate. Prețurile salvate rămân disponibile. Configurarea serverului este descrisă în pachet.',
                  ),
                ),
              ),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              t(
                'Use offers when planning',
                'Akciók figyelembevétele tervezéskor',
                'Folosește ofertele la planificare',
              ),
            ),
            subtitle: Text(
              t(
                'Nutrition fit comes first. Unknown prices remain unknown.',
                'A tápanyagcél az első. A hiányzó ár ismeretlen marad.',
                'Obiectivele nutritive au prioritate. Prețurile lipsă rămân necunoscute.',
              ),
            ),
            value: prefs.enabled,
            onChanged: (value) =>
                notifier.preferences(prefs.copyWith(enabled: value)),
          ),
          AppSelectField<String>(
            lang: lang,
            initialValue: prefs.city.isEmpty ? '' : 'Zalău',

            decoration: InputDecoration(
              labelText: t(
                'Offer area',
                'Ajánlatok területe',
                'Aria ofertelor',
              ),
            ),
            items: [
              DropdownMenuItem(
                value: '',
                child: Text(
                  t(
                    'Romania • national offers',
                    'Románia • országos ajánlatok',
                    'România • oferte naționale',
                  ),
                ),
              ),
              DropdownMenuItem(
                value: 'Zalău',
                child: Text(
                  t(
                    'Zalău + national offers',
                    'Zalău + országos ajánlatok',
                    'Zalău + oferte naționale',
                  ),
                ),
              ),
            ],
            onChanged: (value) =>
                notifier.preferences(prefs.copyWith(city: value ?? '')),
          ),
          const SizedBox(height: 8),
          Text(
            t(
              'Shops to compare (choose one or more)',
              'Összehasonlított boltok (egy vagy több)',
              'Magazine comparate (unul sau mai multe)',
            ),
          ),
          Wrap(
            spacing: 6,
            children: [
              for (final store in offerStores)
                FilterChip(
                  label: Text(store.toUpperCase()),
                  selected: prefs.stores.contains(store),
                  onSelected: (value) {
                    final stores = Set<String>.of(prefs.stores);
                    value ? stores.add(store) : stores.remove(store);
                    notifier.preferences(prefs.copyWith(stores: stores));
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            t(
              'My loyalty cards',
              'Meglévő hűségkártyáim',
              'Cardurile mele de fidelitate',
            ),
          ),
          Wrap(
            spacing: 6,
            children: [
              for (final store in offerStores)
                FilterChip(
                  label: Text(store.toUpperCase()),
                  selected: prefs.cards.contains(store),
                  onSelected: (value) {
                    final cards = Set<String>.of(prefs.cards);
                    value ? cards.add(store) : cards.remove(store);
                    notifier.preferences(prefs.copyWith(cards: cards));
                  },
                ),
            ],
          ),
          TextButton.icon(
            icon: const Icon(Icons.calendar_today),
            label: Text(
              t(
                'Purchase date: $date',
                'Bevásárlás napja: $date',
                'Data cumpărăturilor: $date',
              ),
            ),
            onPressed: () async {
              final now = DateTime.now(),
                  initial = DateTime.tryParse(date) ?? DateTime.now();
              final first = DateTime(now.year, now.month, now.day),
                  last = DateTime(now.year + 1, now.month, now.day);
              final chosen = await showDatePicker(
                context: context,
                initialDate: initial.isBefore(first)
                    ? first
                    : initial.isAfter(last)
                    ? last
                    : initial,
                firstDate: first,
                lastDate: last,
              );
              if (chosen != null)
                await notifier.preferences(
                  ref
                      .read(offersProvider)
                      .preferences
                      .copyWith(purchaseDate: calendarDay(chosen)),
                );
            },
          ),
          TextField(
            controller: _budget,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: t(
                'Weekly budget • lei (optional)',
                'Heti keret • lej (opcionális)',
                'Buget săptămânal • lei (opțional)',
              ),
              helperText: t(
                'A target; missing prices prevent verifying the total.',
                'Célkeret; hiányzó árak esetén a végösszeg nem ellenőrizhető.',
                'Este un obiectiv; prețurile lipsă împiedică verificarea totalului.',
              ),
              helperMaxLines: 2,
              suffixIcon: IconButton(
                tooltip: t('Save budget', 'Keret mentése', 'Salvează bugetul'),
                icon: const Icon(Icons.check),
                onPressed: () => _saveBudget(lang),
              ),
            ),
            onSubmitted: (_) => _saveBudget(lang),
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(
              t(
                'Catalogue status',
                'Katalógusok állapota',
                'Starea cataloagelor',
              ),
            ),
            subtitle: Text(
              t(
                'Checks daily; imports only on a change',
                'Napi ellenőrzés; feldolgozás csak változáskor',
                'Verificare zilnică; import doar la modificare',
              ),
            ),
            children: [
              if (state.sources.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    t(
                      'No server catalogue yet. Manual entry and JSON import work offline.',
                      'Még nincs szerverről letöltött katalógus. A kézi felvétel és a JSON-import offline is működik.',
                      'Nu există încă un catalog descărcat. Adăugarea manuală și importul JSON funcționează offline.',
                    ),
                  ),
                ),
              for (final source in state.sources)
                ListTile(
                  dense: true,
                  title: Text(
                    '${source.store.toUpperCase()}${source.id.endsWith('3200')
                        ? ' • Zalău, Mihai Viteazu 49'
                        : source.id.endsWith('3310')
                        ? ' • Zalău, Brădet'
                        : ''}',
                  ),
                  subtitle: Text(
                    '${_status(lang, source.status)}${source.checkedAt.isEmpty ? '' : '\n${t('Checked', 'Ellenőrizve', 'Verificat')}: ${source.checkedAt}'}',
                  ),
                  trailing: IconButton(
                    tooltip: t(
                      'Copy source link',
                      'Forráslink másolása',
                      'Copiază sursa',
                    ),
                    icon: const Icon(Icons.link),
                    onPressed: () => Clipboard.setData(
                      ClipboardData(text: source.sourceUrl),
                    ),
                  ),
                ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.add),
                label: Text(t('Add price', 'Ár felvétele', 'Adaugă preț')),
                onPressed: () async {
                  final offer = await showDialog<CatalogueOffer>(
                    context: context,
                    builder: (_) => ManualOfferDialog(lang: lang, date: date),
                  );
                  if (offer != null) await notifier.addManual(offer);
                },
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.paste),
                label: Text(t('Import JSON', 'JSON-import', 'Import JSON')),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => CatalogueImportDialog(lang: lang),
                ),
              ),
            ],
          ),
          if (newFavorites.isNotEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.star, color: Colors.amber),
                title: Text(
                  t(
                    '${newFavorites.length} new favorite offers',
                    '${newFavorites.length} új ajánlat a kedvenceidhez',
                    '${newFavorites.length} oferte noi la favorite',
                  ),
                ),
                subtitle: Text(
                  t(
                    'On your purchase date, in the chosen area, with your card settings.',
                    'A bevásárlás napján, a kijelölt területen, a megadott kártyákkal.',
                    'La data aleasă, în aria selectată, cu cardurile indicate.',
                  ),
                ),
                trailing: IconButton(
                  tooltip: t('Mark seen', 'Megnéztem', 'Marchează ca văzute'),
                  icon: const Icon(Icons.done),
                  onPressed: () => notifier.markFavoritesSeen(date),
                ),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: t(
                'Search products',
                'Termék keresése',
                'Caută produse',
              ),
            ),
            onChanged: (value) => setState(() {
              _search = value;
              _limit = 40;
            }),
          ),
          CheckboxListTile(
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text(t('Favorites only', 'Csak kedvencek', 'Doar favorite')),
            value: _onlyFavorites,
            onChanged: (value) =>
                setState(() => _onlyFavorites = value ?? false),
          ),
          Text(
            t(
              '${offers.length} offers for $date',
              '${offers.length} ajánlat erre a napra: $date',
              '${offers.length} oferte pentru $date',
            ),
          ),
          if (offers.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                t(
                  'No offers for these settings. Try another purchase date or Zalău, or add a verified price.',
                  'Ezekkel a beállításokkal nincs ajánlat. Válassz másik bevásárlási napot vagy Zalăut, vagy vegyél fel ellenőrzött árat.',
                  'Nu sunt oferte cu aceste setări. Alege altă dată sau Zalău ori adaugă un preț verificat.',
                ),
              ),
            ),
          for (final offer in offers.take(_limit))
            Card(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                      leading: IconButton(
                        tooltip: t(
                          'Product favorite',
                          'Termékkedvenc',
                          'Produs favorit',
                        ),
                        onPressed: () => notifier.toggleFavorite(offer),
                        icon: Icon(
                          prefs.favorites.containsKey(offer.productKey)
                              ? Icons.star
                              : Icons.star_border,
                          color: Colors.amber,
                        ),
                      ),
                      title: Text(offer.title),
                      subtitle: Text(
                        '${offer.store.toUpperCase()}${offer.branch.isEmpty ? '' : ' • ${offer.branch}'}\n'
                            '${offer.price.toStringAsFixed(2)} lei / ${offer.packageText.isEmpty ? '${offer.packQuantity} ${offer.packUnit}' : offer.packageText}\n'
                            '${offer.validFrom} – ${offer.validTo}${offer.sourceId == 'manual' ? ' • ${t('manual', 'kézi', 'manual')}' : ''}'
                            '${offer.requiresCard ? '\n${t('Loyalty card required', 'Hűségkártya szükséges', 'Necesită card de fidelitate')}' : ''}'
                            '${offer.requiresCoupon ? '\n${t('Coupon: excluded from automatic pricing', 'Kupon: automatikus árazásból kihagyva', 'Cupon: exclus din prețul automat')}' : ''}'
                            '${offer.deposit > 0 ? '\n+ ${offer.deposit.toStringAsFixed(2)} lei ${t('deposit', 'betétdíj', 'garanție')}' : ''}',
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'link')
                            Clipboard.setData(
                              ClipboardData(text: offer.sourceUrl),
                            );
                          if (action == 'delete')
                            notifier.removeManual(offer.id);
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'link',
                            child: Text(
                              t(
                                'Copy source link',
                                'Forráslink másolása',
                                'Copiază sursa',
                              ),
                            ),
                          ),
                          if (offer.sourceId == 'manual')
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(
                                t(
                                  'Delete manual price',
                                  'Kézi ár törlése',
                                  'Șterge prețul manual',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (offer.conditions.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          offer.conditions,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    for (final link in prefs.links.where(
                          (link) => link.productKey == offer.productKey,
                    ))
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            link.matches(offer)
                                ? Icons.link
                                : Icons.warning_amber,
                          ),
                          title: Text(
                            ingredients[link.ingredient]?.displayName(lang) ??
                                link.ingredient,
                          ),
                          subtitle: Text(
                            link.matches(offer)
                                ? '${link.recipeGramsPerPack.toStringAsFixed(1)} g / ${t('price unit', 'áregység', 'unitate de preț')}'
                                : t(
                              'Package changed: confirm the assignment again',
                              'Változott a kiszerelés: erősítsd meg újra a hozzárendelést',
                              'Ambalaj schimbat: confirmă din nou asocierea',
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => notifier.removeLink(link),
                          ),
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.add_link),
                        label: Text(
                          t(
                            'Assign ingredient',
                            'Alapanyaghoz rendelés',
                            'Asociază ingredient',
                          ),
                        ),
                        onPressed: ingredients.isEmpty
                            ? null
                            : () => showDialog<void>(
                          context: context,
                          builder: (_) => IngredientLinkDialog(
                            lang: lang,
                            offer: offer,
                            ingredients: ingredients,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (offers.length > _limit)
            TextButton(
              onPressed: () => setState(() => _limit += 40),
              child: Text(t('Show more', 'Továbbiak', 'Arată mai multe')),
            ),
          if (prefs.favorites.values.any(
                (item) => !currentProductKeys.contains(item.key),
          ))
            ExpansionTile(
              title: Text(
                t(
                  'Favorites without a current offer',
                  'Kedvencek aktuális ajánlat nélkül',
                  'Favorite fără ofertă curentă',
                ),
              ),
              children: [
                for (final favorite in prefs.favorites.values.where(
                      (item) => !currentProductKeys.contains(item.key),
                ))
                  ListTile(
                    title: Text(favorite.title),
                    subtitle: Text(favorite.store.toUpperCase()),
                    trailing: IconButton(
                      icon: const Icon(Icons.star, color: Colors.amber),
                      onPressed: () => notifier.removeFavorite(favorite.key),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  void _saveBudget(String lang) {
    final raw = _budget.text.trim(),
        value = double.tryParse(raw.replaceAll(',', '.'));
    if (raw.isNotEmpty && (value == null || !value.isFinite || value <= 0)) {
      _message(
        offerText(
          lang,
          'Enter a positive budget.',
          'Pozitív keretet adj meg.',
          'Introdu un buget pozitiv.',
        ),
      );
      return;
    }
    final notifier = ref.read(offersProvider.notifier),
        prefs = ref.read(offersProvider).preferences;
    notifier.preferences(
      prefs.copyWith(weeklyBudget: value, clearBudget: raw.isEmpty),
    );
    _message(offerText(lang, 'Budget saved', 'Keret mentve', 'Buget salvat'));
  }

  String _status(String lang, String value) => switch (value) {
    'ready' => offerText(
      lang,
      'Catalogue imported',
      'Katalógus feldolgozva',
      'Catalog importat',
    ),
    'unchanged' => offerText(
      lang,
      'No new catalogue',
      'Nincs új katalógus',
      'Niciun catalog nou',
    ),
    'blocked' => offerText(
      lang,
      'Download blocked • manual import available',
      'Letöltés tiltva • kézi import használható',
      'Descărcare blocată • import manual disponibil',
    ),
    'manual_required' => offerText(
      lang,
      'Verified import required',
      'Ellenőrzött import szükséges',
      'Este necesar un import verificat',
    ),
    'error' => offerText(
      lang,
      'Import failed • previous prices kept',
      'Sikertelen feldolgozás • korábbi árak megőrizve',
      'Import eșuat • prețurile anterioare păstrate',
    ),
    _ => offerText(
      lang,
      'Waiting for the first check',
      'Első ellenőrzésre vár',
      'În așteptarea primei verificări',
    ),
  };
}
