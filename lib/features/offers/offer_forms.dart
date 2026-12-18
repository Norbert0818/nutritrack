import '../../core/ui/app_select_field.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/offer_providers.dart';
import '../../data/models/catalogue_offer.dart';
import '../../data/models/models.dart';
import 'offer_widgets.dart';

class IngredientLinkDialog extends ConsumerStatefulWidget {
  final String lang;
  final CatalogueOffer offer;
  final Map<String, RecipeIngredient> ingredients;
  const IngredientLinkDialog({
    super.key,
    required this.lang,
    required this.offer,
    required this.ingredients,
  });
  @override
  ConsumerState<IngredientLinkDialog> createState() =>
      _IngredientLinkDialogState();
}

class _IngredientLinkDialogState extends ConsumerState<IngredientLinkDialog> {
  final _grams = TextEditingController();
  String _search = '', _selected = '';
  String? _error;
  @override
  void dispose() {
    _grams.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String hu, String ro) =>
        offerText(widget.lang, en, hu, ro);
    final entries =
    widget.ingredients.entries
        .where(
          (item) => normalizedFoodName(
        item.value.displayName(widget.lang),
      ).contains(normalizedFoodName(_search)),
    )
        .toList()
      ..sort(
            (a, b) => a.value
            .displayName(widget.lang)
            .compareTo(b.value.displayName(widget.lang)),
      );
    return AlertDialog(
      title: Text(
        t(
          'Confirm ingredient',
          'Alapanyag megerősítése',
          'Confirmă ingredientul',
        ),
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${widget.offer.title}\n${widget.offer.price.toStringAsFixed(2)} lei / ${widget.offer.packageText.isEmpty ? '${widget.offer.packQuantity} ${widget.offer.packUnit}' : widget.offer.packageText}',
              ),
              const SizedBox(height: 8),
              Text(
                t(
                  'Choose an equivalent ingredient, including raw/cooked state and edible yield. This associates prices; recipe nutrients stay unchanged.',
                  'Azonos alapanyagot válassz, a nyers/főtt állapotot és az ehető mennyiséget is figyelembe véve. A hozzárendelés az árazást szolgálja; a recept tápértéke megmarad.',
                  'Alege un ingredient echivalent, ținând cont de starea crud/gătit și partea comestibilă. Asocierea este pentru preț; nutrienții rețetei se păstrează.',
                ),
              ),
              TextField(
                decoration: InputDecoration(
                  labelText: t(
                    'Search ingredients',
                    'Alapanyag keresése',
                    'Caută ingrediente',
                  ),
                ),
                onChanged: (value) => setState(() => _search = value),
              ),
              SizedBox(
                height: 180,
                child: ListView(
                  children: [
                    for (final item in entries.take(80))
                      ListTile(
                        dense: true,
                        selected: _selected == item.key,
                        leading: Icon(
                          _selected == item.key
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                        ),
                        title: Text(item.value.displayName(widget.lang)),
                        onTap: () => setState(() {
                          _selected = item.key;
                          _grams.text =
                          widget.offer.packUnit == 'g' &&
                              item.value.weightState != 'cooked'
                              ? widget.offer.packQuantity.toString()
                              : '';
                        }),
                      ),
                  ],
                ),
              ),
              if (_selected.isNotEmpty)
                Text(
                  widget.ingredients[_selected]!.displayName(widget.lang),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              TextField(
                controller: _grams,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: t(
                    'Recipe grams per priced unit',
                    'Recept szerinti gramm / áregység',
                    'Grame de ingredient / unitate de preț',
                  ),
                  helperText: t(
                    'For pieces, liquids or cooked weights, enter a known conversion. No conversion is assumed.',
                    'Darab, folyadék vagy főtt tömeg esetén ismert átváltást adj meg. Az app nem becsül átváltást.',
                    'Pentru bucăți, lichide sau gramaj gătit, introdu o conversie cunoscută. Nu se presupune o conversie.',
                  ),
                  helperMaxLines: 3,
                  errorText: _error,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('Cancel', 'Mégse', 'Anulează')),
        ),
        FilledButton(
          onPressed: () async {
            final grams = double.tryParse(
              _grams.text.trim().replaceAll(',', '.'),
            );
            if (_selected.isEmpty ||
                grams == null ||
                !grams.isFinite ||
                grams <= 0) {
              setState(
                    () => _error = t(
                  'Select an ingredient and enter positive grams.',
                  'Válassz alapanyagot, és adj meg pozitív grammot.',
                  'Alege un ingredient și introdu un gramaj pozitiv.',
                ),
              );
              return;
            }
            await ref
                .read(offersProvider.notifier)
                .assign(
              ProductIngredientLink(
                productKey: widget.offer.productKey,
                ingredient: _selected,
                packSignature: widget.offer.packSignature,
                recipeGramsPerPack: grams,
              ),
            );
            if (context.mounted) Navigator.pop(context);
          },
          child: Text(
            t(
              'Confirm assignment',
              'Hozzárendelés megerősítése',
              'Confirmă asocierea',
            ),
          ),
        ),
      ],
    );
  }
}

class CatalogueImportDialog extends ConsumerStatefulWidget {
  final String lang;
  const CatalogueImportDialog({super.key, required this.lang});
  @override
  ConsumerState<CatalogueImportDialog> createState() =>
      _CatalogueImportDialogState();
}

class _CatalogueImportDialogState extends ConsumerState<CatalogueImportDialog> {
  final _text = TextEditingController();
  String? _error;
  bool _saving = false;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String hu, String ro) =>
        offerText(widget.lang, en, hu, ro);
    return AlertDialog(
      title: Text(
        t(
          'Import verified catalogue',
          'Ellenőrzött katalógus importálása',
          'Importă un catalog verificat',
        ),
      ),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t(
                  'Paste JSON with schema_version: 1 and offers: [...]. Source, package, price, dates and area are required. The update package includes the format and a dated public snapshot.',
                  'Illeszd be a schema_version: 1 és offers: [...] mezőket tartalmazó JSON-t. Kötelező a forrás, kiszerelés, ár, érvényesség és terület. A formátum és egy dátumozott nyilvános mintakatalógus a frissítőcsomagban található.',
                  'Lipește JSON cu schema_version: 1 și offers: [...]. Sursa, ambalajul, prețul, datele și aria sunt obligatorii. Formatul și un catalog public datat sunt incluse în pachet.',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _text,
                minLines: 7,
                maxLines: 12,
                decoration: InputDecoration(
                  labelText: 'JSON',
                  errorText: _error,
                  errorMaxLines: 3,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(t('Cancel', 'Mégse', 'Anulează')),
        ),
        FilledButton(
          onPressed: _saving
              ? null
              : () async {
            setState(() {
              _saving = true;
              _error = null;
            });
            try {
              await ref
                  .read(offersProvider.notifier)
                  .importJson(_text.text);
              if (context.mounted) Navigator.pop(context);
            } catch (_) {
              if (mounted)
                setState(() {
                  _saving = false;
                  _error = t(
                    'Invalid JSON or offer fields. Nothing was imported.',
                    'Hibás JSON vagy ajánlatmezők. Nem történt importálás.',
                    'JSON sau câmpuri de ofertă incorecte. Nu s-a importat nimic.',
                  );
                });
            }
          },
          child: Text(t('Import', 'Importálás', 'Importă')),
        ),
      ],
    );
  }
}

class ManualOfferDialog extends StatefulWidget {
  final String lang, date;
  const ManualOfferDialog({super.key, required this.lang, required this.date});
  @override
  State<ManualOfferDialog> createState() => _ManualOfferDialogState();
}

class _ManualOfferDialogState extends State<ManualOfferDialog> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController(),
      _price = TextEditingController(),
      _quantity = TextEditingController(),
      _url = TextEditingController(
        text: 'https://carrefour.ro/corporate/cataloage',
      ),
      _deposit = TextEditingController(text: '0'),
      _conditions = TextEditingController();
  late final TextEditingController _from, _to;
  String _store = 'carrefour', _unit = 'g', _city = '';
  bool _card = false, _coupon = false, _weighted = false;
  @override
  void initState() {
    super.initState();
    _from = TextEditingController(text: widget.date);
    _to = TextEditingController(
      text: calendarDay(
        DateTime.parse(widget.date).add(const Duration(days: 6)),
      ),
    );
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _price,
      _quantity,
      _url,
      _deposit,
      _conditions,
      _from,
      _to,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _value(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));
  @override
  Widget build(BuildContext context) {
    String t(String en, String hu, String ro) =>
        offerText(widget.lang, en, hu, ro);
    String? positive(String? text) {
      final value = _value(text ?? '');
      return value != null && value.isFinite && value > 0
          ? null
          : t(
        'Positive number required',
        'Pozitív szám szükséges',
        'Este necesar un număr pozitiv',
      );
    }

    Widget numeric(TextEditingController c, String label) => TextFormField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
      validator: positive,
    );
    return AlertDialog(
      title: Text(
        t(
          'Add a verified price',
          'Ellenőrzött ár felvétele',
          'Adaugă un preț verificat',
        ),
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppSelectField<String>(
                  lang: widget.lang,
                  initialValue: _store,
                  decoration: InputDecoration(
                    labelText: t('Shop', 'Bolt', 'Magazin'),
                  ),
                  items: [
                    for (final store in offerStores)
                      DropdownMenuItem(
                        value: store,
                        child: Text(store.toUpperCase()),
                      ),
                  ],
                  onChanged: (value) => setState(() {
                    _store = value!;
                    _url.text = switch (value) {
                      'lidl' =>
                      'https://www.lidl.ro/c/cataloage-online/s10019911',
                      'penny' => 'https://www.penny.ro/oferte',
                      'kaufland' => 'https://www.kaufland.ro/oferte.html',
                      _ => 'https://carrefour.ro/corporate/cataloage',
                    };
                  }),
                ),
                TextFormField(
                  controller: _title,
                  decoration: InputDecoration(
                    labelText: t(
                      'Exact product name',
                      'Pontos terméknév',
                      'Denumirea exactă',
                    ),
                  ),
                  validator: (value) => value?.trim().isNotEmpty == true
                      ? null
                      : t('Required', 'Kötelező', 'Obligatoriu'),
                ),
                numeric(
                  _price,
                  t(
                    'Price per package / weighted unit • lei',
                    'Ár csomagonként / súlyegységenként • lej',
                    'Preț pe ambalaj / unitate cântărită • lei',
                  ),
                ),
                numeric(
                  _quantity,
                  t(
                    'Quantity covered by the price',
                    'Az árhoz tartozó mennyiség',
                    'Cantitatea aferentă prețului',
                  ),
                ),
                AppSelectField<String>(
                  lang: widget.lang,
                  initialValue: _unit,
                  decoration: InputDecoration(
                    labelText: t('Unit', 'Mértékegység', 'Unitate'),
                  ),
                  items: [
                    for (final unit in ['g', 'ml', 'each'])
                      DropdownMenuItem(
                        value: unit,
                        child: Text(
                          unit == 'each'
                              ? t('pieces', 'darab', 'bucăți')
                              : unit,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() {
                    _unit = value!;
                    if (_unit != 'g') _weighted = false;
                  }),
                ),
                if (_unit == 'g')
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      t(
                        'Sold by weight • proportional price',
                        'Lemérhető • arányos ár',
                        'Vândut la cântar • preț proporțional',
                      ),
                    ),
                    value: _weighted,
                    onChanged: (value) => setState(() => _weighted = value),
                  ),
                TextFormField(
                  controller: _deposit,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: t(
                      'Extra deposit per package • lei',
                      'Külön betétdíj csomagonként • lej',
                      'Garanție suplimentară per ambalaj • lei',
                    ),
                  ),
                  validator: (text) {
                    final value = _value(text ?? '');
                    return value != null && value.isFinite && value >= 0
                        ? null
                        : t(
                      'Enter 0 or a positive fee',
                      '0-t vagy pozitív díjat adj meg',
                      'Introdu 0 sau o taxă pozitivă',
                    );
                  },
                ),
                TextFormField(
                  controller: _from,
                  decoration: InputDecoration(
                    labelText: t(
                      'Valid from • yyyy-MM-dd',
                      'Érvényes ettől • yyyy-MM-dd',
                      'Valabil din • yyyy-MM-dd',
                    ),
                  ),
                  validator: (value) => isCalendarDay(value ?? '')
                      ? null
                      : t('Invalid date', 'Hibás dátum', 'Dată incorectă'),
                ),
                TextFormField(
                  controller: _to,
                  decoration: InputDecoration(
                    labelText: t(
                      'Valid to • yyyy-MM-dd',
                      'Érvényes eddig • yyyy-MM-dd',
                      'Valabil până • yyyy-MM-dd',
                    ),
                  ),
                  validator: (value) =>
                  isCalendarDay(value ?? '') &&
                      value!.compareTo(_from.text) >= 0
                      ? null
                      : t(
                    'Invalid end date',
                    'Hibás záródátum',
                    'Data finală incorectă',
                  ),
                ),
                AppSelectField<String>(
                  lang: widget.lang,
                  initialValue: _city,
                  decoration: InputDecoration(
                    labelText: t(
                      'Confirmed area',
                      'Megerősített terület',
                      'Aria confirmată',
                    ),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: '',
                      child: Text(t('National', 'Országos', 'Național')),
                    ),
                    const DropdownMenuItem(
                      value: 'Zalău',
                      child: Text('Zalău'),
                    ),
                  ],
                  onChanged: (value) => setState(() => _city = value!),
                ),
                CheckboxListTile(
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    t(
                      'Loyalty card required',
                      'Hűségkártya szükséges',
                      'Necesită card',
                    ),
                  ),
                  value: _card,
                  onChanged: (value) => setState(() => _card = value!),
                ),
                CheckboxListTile(
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    t(
                      'Personal coupon / other condition • excluded from planning',
                      'Személyes kupon / egyéb feltétel • tervezésből kihagyva',
                      'Cupon personal / alte condiții • exclus din planificare',
                    ),
                  ),
                  value: _coupon,
                  onChanged: (value) => setState(() => _coupon = value!),
                ),
                TextFormField(
                  controller: _conditions,
                  decoration: InputDecoration(
                    labelText: t('Conditions', 'Feltételek', 'Condiții'),
                  ),
                ),
                TextFormField(
                  controller: _url,
                  decoration: InputDecoration(
                    labelText: t(
                      'Catalogue source • HTTPS URL',
                      'Katalógus forrása • HTTPS URL',
                      'Sursa catalogului • URL HTTPS',
                    ),
                  ),
                  validator: (value) {
                    final uri = Uri.tryParse(value ?? '');
                    return uri != null &&
                        uri.scheme == 'https' &&
                        uri.host.isNotEmpty &&
                        uri.userInfo.isEmpty
                        ? null
                        : t(
                      'HTTPS source required',
                      'HTTPS-forrás szükséges',
                      'Este necesară o sursă HTTPS',
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('Cancel', 'Mégse', 'Anulează')),
        ),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            final quantity = _value(_quantity.text)!;
            final productKey =
                'manual:$_store:${normalizedFoodName(_title.text)}:$_unit:$quantity';
            final offer = CatalogueOffer(
              id: 'manual:${DateTime.now().microsecondsSinceEpoch}',
              productKey: productKey,
              store: _store,
              title: _title.text.trim(),
              price: _value(_price.text)!,
              packQuantity: quantity,
              packUnit: _unit,
              validFrom: _from.text,
              validTo: _to.text,
              sourceUrl: _url.text.trim(),
              scope: _city.isEmpty ? 'national' : 'city',
              city: _city,
              soldByWeight: _weighted,
              requiresCard: _card,
              requiresCoupon: _coupon,
              deposit: _value(_deposit.text)!,
              conditions: _conditions.text.trim(),
              checkedAt: DateTime.now().toUtc().toIso8601String(),
              packageText: '$quantity $_unit',
            );
            offer.validate();
            Navigator.pop(context, offer);
          },
          child: Text(
            t(
              'Save verified price',
              'Ellenőrzött ár mentése',
              'Salvează prețul verificat',
            ),
          ),
        ),
      ],
    );
  }
}
