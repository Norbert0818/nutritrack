import '../../core/ui/app_select_field.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/l10n/food_strings.dart';
import '../../core/l10n/account_strings.dart';
import '../../core/ui/app_theme.dart';
import '../../core/ui/motion.dart';
import '../../core/utils/diary_food.dart';
import '../../data/local/app_providers.dart';
import '../../data/local/community_product_providers.dart';
import 'food_source_info.dart';
import '../../data/models/models.dart';
import '../../data/models/food_reference.dart';

class ProductForm extends ConsumerStatefulWidget {
  final CustomFoodItem? initial;
  final String? barcode;
  const ProductForm({super.key, this.initial, this.barcode});
  @override
  ConsumerState<ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends ConsumerState<ProductForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _brand = TextEditingController(),
      _barcode = TextEditingController(),
      _portion = TextEditingController(),
      _note = TextEditingController();
  // kcal, protein, carbs, fat, saturated fat, sugars, fibre, salt.
  final _values = List.generate(8, (_) => TextEditingController());
  String _unit = 'g';
  late final String _draftId, _ownerScope;
  bool _saving = false;
  String? _error;
  String _num(num value) =>
      value.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
  @override
  void initState() {
    super.initState();
    _draftId = widget.initial?.id ?? const Uuid().v4();
    _ownerScope = ref.read(hiveCacheProvider).scope;
    final food = widget.initial;
    _name.text = food?.title ?? '';
    _brand.text = food?.storeHint ?? '';
    _barcode.text = food?.barcode ?? widget.barcode ?? '';
    _note.text = food?.note ?? '';
    _unit = food?.unit ?? 'g';
    if (food != null) {
      final n = food.per100;
      final values = <num?>[
        n.kcal,
        n.protein,
        n.carbs,
        n.fat,
        food.scaledLabel(food.saturatedFat, 100),
        food.scaledLabel(food.sugar, 100),
        food.scaledLabel(food.fiber, 100),
        food.scaledLabel(food.salt, 100),
      ];
      for (var i = 0; i < values.length; i++) {
        _values[i].text = values[i] == null ? '' : _num(values[i]!);
      }
      if (food.portionAmount != null) _portion.text = _num(food.portionAmount!);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _brand, _barcode, _portion, _note, ..._values]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    final editing = ref
        .watch(customFoodsProvider)
        .any((food) => food.id == widget.initial?.id);
    String t(String key) => FoodStrings.t(lang, key);
    String l(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    final labels = [
      'kcal',
      t('protein'),
      t('carbs'),
      t('fat'),
      l('of which saturates', 'ebből telített zsír', 'din care saturate'),
      l('of which sugars', 'ebből cukrok', 'din care zaharuri'),
      l('Fibre', 'Rost', 'Fibre'),
      l('Salt', 'Só', 'Sare'),
    ];
    Widget nutrient(int i) => Padding(
      padding: EdgeInsets.only(bottom: 16, left: i == 4 || i == 5 ? 12 : 0),
      child: TextFormField(
        key: Key('product-nutrient-$i'),
        controller: _values[i],
        enabled: !_saving,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          labelText: '${labels[i]}${i < 4 ? ' *' : ''}',
          suffixText: i == 0 ? 'kcal' : 'g',
          helperText: i < 4
              ? null
              : l(
            'Optional • blank = unknown',
            'Nem kötelező • üres = ismeretlen',
            'Opțional • gol = necunoscut',
          ),
        ),
        validator: (text) {
          if (i >= 4 && (text?.trim().isEmpty ?? true)) return null;
          final value = DiaryFood.number(text ?? '');
          if (value == null ||
              !value.isFinite ||
              value < 0 ||
              value >
                  (i == 0
                      ? 5000
                      : _unit == 'g'
                      ? 100
                      : 1000))
            return t('invalid');
          final parent = i == 4
              ? DiaryFood.number(_values[3].text)
              : i == 5
              ? DiaryFood.number(_values[2].text)
              : null;
          if (parent != null && value > parent)
            return l(
              'Cannot exceed ${i == 4 ? t('fat') : t('carbs')}.',
              'Nem lehet több, mint a(z) ${i == 4 ? t('fat') : t('carbs')}.',
              'Nu poate depăși ${i == 4 ? t('fat') : t('carbs')}.',
            );
          return null;
        },
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(t(editing ? 'edit_product' : 'new_product'))),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppReveal(
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.inventory_2_outlined,
                                color: NutriColors.primary,
                                size: 32,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                l(
                                  'Your product, your label',
                                  'Saját termék, pontos címkeadatok',
                                  'Produsul tău, valorile de pe etichetă',
                                ),
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l(
                                  'Enter the package values per 100 g or 100 ml. When signed in, saving also shares this label so others can reuse it. Your private note is not shared.',
                                  'A csomagolás 100 g-ra vagy 100 ml-re megadott értékeit írd be. Bejelentkezve a mentés a közös terméktárba is feltölti a címkét, így más is használhatja. A megjegyzésed nem nyilvános.',
                                  'Introdu valorile de pe ambalaj la 100 g sau 100 ml. Când ești autentificat, salvarea partajează eticheta pentru a o folosi și ceilalți. Nota personală nu se partajează.',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      key: const Key('product-name'),
                      controller: _name,
                      enabled: !_saving,
                      maxLength: 180,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: '${t('name')} *',
                        hintText: 'Orez cu pui',
                      ),
                      validator: (v) =>
                      v?.trim().isNotEmpty == true ? null : t('required'),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      key: const Key('product-brand'),
                      controller: _brand,
                      enabled: !_saving,
                      maxLength: 200,
                      decoration: InputDecoration(
                        labelText: t('brand'),
                        hintText: 'Auchan',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l(
                        'Nutrition per 100',
                        'Tápérték 100 egységre',
                        'Valori nutriționale la 100',
                      ),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        for (final unit in ['g', 'ml'])
                          ChoiceChip(
                            key: Key('product-unit-$unit'),
                            label: Text('100 $unit'),
                            selected: _unit == unit,
                            onSelected: _saving
                                ? null
                                : (_) => setState(() => _unit = unit),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l(
                        'Use the unit printed on the label. Switching the unit does not convert the numbers.',
                        'A címke mértékegységét válaszd. A váltás nem számítja át a beírt számokat.',
                        'Alege unitatea de pe etichetă. Schimbarea unității nu convertește numerele introduse.',
                      ),
                      style: const TextStyle(color: NutriColors.muted),
                    ),
                    const SizedBox(height: 20),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
                        child: Column(
                          children: [
                            for (final i in [0, 3, 4, 2, 5, 6, 1, 7])
                              nutrient(i),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      key: const Key('product-serving'),
                      controller: _portion,
                      enabled: !_saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: l(
                          'One portion (optional)',
                          'Egy adag mérete (nem kötelező)',
                          'Mărimea unei porții (opțional)',
                        ),
                        suffixText: _unit,
                        helperText: l(
                          'For example 300. Blank uses 100.',
                          'Például 300. Üresen 100 az alap.',
                          'De exemplu 300. Dacă rămâne gol, se folosește 100.',
                        ),
                      ),
                      validator: (v) =>
                      (v?.trim().isEmpty ?? true) ||
                          DiaryFood.validAmount(DiaryFood.number(v!))
                          ? null
                          : t('amount_invalid'),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      key: const Key('product-barcode'),
                      controller: _barcode,
                      enabled: !_saving,
                      maxLength: 128,
                      decoration: InputDecoration(labelText: t('barcode')),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      key: const Key('product-note'),
                      controller: _note,
                      enabled: !_saving,
                      maxLength: 1000,
                      minLines: 2,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: l(
                          'Note (optional)',
                          'Megjegyzés (nem kötelező)',
                          'Notă (opțional)',
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    PressScale(
                      child: FilledButton.icon(
                        key: const Key('save-product'),
                        onPressed: _saving
                            ? null
                            : () async {
                          FocusScope.of(context).unfocus();
                          if (!_form.currentState!.validate()) return;
                          final scope = ref.read(hiveCacheProvider).scope;
                          if (scope != _ownerScope) return;
                          final products = ref.read(
                            customFoodsProvider.notifier,
                          );
                          double? n(int i) =>
                              DiaryFood.number(_values[i].text);
                          final product = CustomFoodItem(
                            id: _draftId,
                            title: _name.text.trim(),
                            barcode: _barcode.text.trim().isEmpty
                                ? null
                                : _barcode.text.trim(),
                            storeHint: _brand.text.trim().isEmpty
                                ? null
                                : _brand.text.trim(),
                            calories: n(0)!,
                            protein: n(1)!,
                            carbs: n(2)!,
                            fat: n(3)!,
                            servingGrams: 100,
                            unit: _unit,
                            portionAmount: DiaryFood.number(
                              _portion.text,
                            ),
                            saturatedFat: n(4),
                            sugar: n(5),
                            fiber: n(6),
                            salt: n(7),
                            note: _note.text.trim().isEmpty
                                ? null
                                : _note.text.trim(),
                          );
                          setState(() {
                            _saving = true;
                            _error = null;
                          });
                          try {
                            await ref
                                .read(productSharingProvider.notifier)
                                .save(
                              product,
                                  () => products.saveFood(product),
                            );
                            if (mounted &&
                                ref.read(hiveCacheProvider).scope ==
                                    scope)
                              Navigator.pop(context, product);
                          } catch (_) {
                            if (mounted)
                              setState(() {
                                _saving = false;
                                _error = t('save_failed');
                              });
                          }
                        },
                        icon: _saving
                            ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                            : const Icon(Icons.check_rounded),
                        label: Text(t('save_product')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MealSlotField extends StatelessWidget {
  final String lang, value;
  final ValueChanged<String>? onChanged;
  const MealSlotField({
    super.key,
    required this.lang,
    required this.value,
    this.onChanged,
  });
  @override
  Widget build(BuildContext context) => AppSelectField<String>(
    lang: lang,
    key: const Key('food-meal-slot'),
    initialValue: value,

    decoration: InputDecoration(
      labelText: FoodStrings.t(lang, 'meal'),
      prefixIcon: const Icon(Icons.restaurant_outlined),
    ),
    items: [
      for (final slot in DiaryFood.slots)
        DropdownMenuItem(value: slot, child: Text(AppStrings.t(lang, slot))),
    ],
    onChanged: onChanged == null ? null : (value) => onChanged!(value!),
  );
}

Future<bool?> showProductPortion(
    BuildContext context,
    CustomFoodItem product, {
      required String date,
      String slot = 'snack',
      DailyLogEntry? replacing,
      FoodReference? reference,
      bool shared = false,
    }) => showModalBottomSheet<bool>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => SafeArea(
    top: false,
    child: ProductPortionSheet(
      food: product,
      date: date,
      slot: slot,
      replacing: replacing,
      reference: reference,
      shared: shared,
    ),
  ),
);

class ProductPortionSheet extends ConsumerStatefulWidget {
  final CustomFoodItem food;
  final String date, slot;
  final DailyLogEntry? replacing;
  final FoodReference? reference;
  final bool shared;
  const ProductPortionSheet({
    super.key,
    required this.food,
    required this.date,
    this.slot = 'snack',
    this.replacing,
    this.reference,
    this.shared = false,
  });
  @override
  ConsumerState<ProductPortionSheet> createState() =>
      _ProductPortionSheetState();
}

class _ProductPortionSheetState extends ConsumerState<ProductPortionSheet> {
  final _grams = TextEditingController();
  late String _slot;
  bool _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _grams.text =
    '${widget.replacing?.foodPortion?['amount'] ?? widget.replacing?.foodPortion?['grams'] ?? widget.food.defaultAmount}';
    _slot = widget.slot;
  }

  @override
  void dispose() {
    _grams.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    String t(String key) => FoodStrings.t(lang, key);
    final grams = DiaryFood.number(_grams.text);
    final value = DiaryFood.validAmount(grams)
        ? widget.food.nutrition.scaled(grams! / widget.food.servingGrams)
        : null;
    final valid = value != null && DiaryFood.validNutrients(value);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        4,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.food.title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            '${widget.date} · ${FoodStrings.nutrients(widget.food.per100)} / 100 ${widget.food.unit}',
            style: const TextStyle(color: NutriColors.muted),
          ),
          const SizedBox(height: 20),
          if (widget.shared)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                accountText(
                  lang,
                  'Community label • entered by a user, not an official nutrition record. Check the package.',
                  'Közös címkeadat • felhasználó adta meg, nem hivatalos tápértékadat. Ellenőrizd a csomagolást.',
                  'Etichetă din comunitate • introdusă de un utilizator, nu o înregistrare oficială. Verifică ambalajul.',
                ),
              ),
            ),
          if (widget.food.note?.isNotEmpty == true) ...[
            Text(widget.food.note!),
            const SizedBox(height: 12),
          ],
          if (widget.reference case final reference?) ...[
            if (reference.detail(lang).isNotEmpty) Text(reference.detail(lang)),
            TextButton.icon(
              onPressed: () => showFoodSource(context, lang, food: reference),
              icon: const Icon(Icons.info_outline, size: 18),
              label: Text(
                '${reference.sourceLabel} · ${accountText(lang, 'Details', 'Részletek', 'Detalii')}',
              ),
            ),
            if (reference.carbBasis == 'total_with_fiber')
              Text(
                accountText(
                  lang,
                  'USDA carbohydrate includes fibre.',
                  'Az USDA szénhidrátértéke a rostot is tartalmazza.',
                  'Glucidele USDA includ fibrele.',
                ),
                style: const TextStyle(color: NutriColors.muted),
              ),
            if (reference.trace.isNotEmpty)
              Text(
                accountText(
                  lang,
                  '≈ Source marks trace amounts (${reference.trace.join(', ')}); portion arithmetic approximates these as 0.',
                  '≈ A forrás nyomnyi mennyiséget jelöl (${reference.trace.join(', ')}); az adagszámítás ezt közelítő 0-ként kezeli.',
                  '≈ Sursa indică urme (${reference.trace.join(', ')}); calculul porției le aproximează cu 0.',
                ),
              ),
            if (value != null)
              Text(
                '${accountText(lang, 'Fiber', 'Rost', 'Fibre')}: '
                    '${reference.fiber == null ? '—' : (reference.fiber! * grams! / 100).toStringAsFixed(1)} g',
              ),
            const SizedBox(height: 12),
          ],
          MealSlotField(
            lang: lang,
            value: _slot,
            onChanged: _saving ? null : (v) => setState(() => _slot = v),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('product-eaten-grams'),
            controller: _grams,
            enabled: !_saving,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: accountText(lang, 'Amount', 'Mennyiség', 'Cantitate'),
              suffixText: widget.food.unit,
              errorText: valid ? null : t('amount_invalid'),
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final amount in [50, 100, 150, 200, 250])
                ActionChip(
                  label: Text('$amount ${widget.food.unit}'),
                  onPressed: _saving
                      ? null
                      : () => setState(() => _grams.text = '$amount'),
                ),
              if (widget.food.portionAmount != null)
                ActionChip(
                  label: Text(
                    '${accountText(lang, '1 portion', '1 adag', '1 porție')} · ${FoodStrings.number(widget.food.defaultAmount)} ${widget.food.unit}',
                  ),
                  onPressed: _saving
                      ? null
                      : () => setState(
                        () => _grams.text = '${widget.food.defaultAmount}',
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedSize(
            duration: motionDuration(context),
            alignment: Alignment.topCenter,
            child: value == null
                ? const SizedBox.shrink()
                : Card(
              color: NutriColors.raised,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('this_amount'),
                      style: const TextStyle(color: NutriColors.muted),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      FoodStrings.nutrients(value),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    for (final label in <(String, double?)>[
                      (
                      accountText(lang, 'Fibre', 'Rost', 'Fibre'),
                      widget.food.fiber,
                      ),
                      (
                      accountText(
                        lang,
                        'Saturates',
                        'Telített zsír',
                        'Grăsimi saturate',
                      ),
                      widget.food.saturatedFat,
                      ),
                      (
                      accountText(lang, 'Sugars', 'Cukrok', 'Zaharuri'),
                      widget.food.sugar,
                      ),
                      (
                      accountText(lang, 'Salt', 'Só', 'Sare'),
                      widget.food.salt,
                      ),
                    ])
                      if (label.$2 != null)
                        Text(
                          '${label.$1}: ${FoodStrings.number(widget.food.scaledLabel(label.$2, grams!)!)} g',
                        ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          PressScale(
            child: FilledButton.icon(
              key: const Key('log-product'),
              onPressed: _saving || !valid
                  ? null
                  : () async {
                final notifier = ref.read(dailyLogsProvider.notifier);
                setState(() {
                  _saving = true;
                  _error = null;
                });
                try {
                  final entry =
                  DiaryFood.product(
                    widget.food,
                    id: widget.replacing?.id ?? const Uuid().v4(),
                    date: widget.date,
                    slot: _slot,
                    grams: DiaryFood.number(_grams.text)!,
                  ).copyWith(
                    source: widget.shared ? 'community' : null,
                    consumed: widget.replacing?.consumed ?? true,
                    fiber: widget.reference?.fiber == null
                        ? null
                        : widget.reference!.fiber! *
                        DiaryFood.number(_grams.text)! /
                        100,
                    foodPortion: widget.reference == null
                        ? null
                        : {
                      'grams': DiaryFood.number(_grams.text)!,
                      'food': widget.reference!.toJson(),
                    },
                  );
                  if (widget.replacing == null) {
                    await notifier.addEntry(entry);
                  } else {
                    await notifier.replaceEntry(
                      widget.replacing!.id,
                      entry,
                    );
                  }
                  if (mounted) Navigator.pop(context, true);
                } catch (_) {
                  if (mounted)
                    setState(() {
                      _saving = false;
                      _error = t('save_failed');
                    });
                }
              },
              icon: const Icon(Icons.add_rounded),
              label: Text(t('add')),
            ),
          ),
        ],
      ),
    );
  }
}
