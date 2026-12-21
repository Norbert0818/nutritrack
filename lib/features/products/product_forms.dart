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
      _barcode = TextEditingController();
  final _values = List.generate(4, (_) => TextEditingController());
  bool _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    final food = widget.initial;
    _name.text = food?.title ?? '';
    _brand.text = food?.storeHint ?? '';
    _barcode.text = food?.barcode ?? widget.barcode ?? '';
    if (food != null) {
      final n = food.per100g;
      final values = [n.kcal, n.protein, n.carbs, n.fat];
      for (var i = 0; i < 4; i++)
        _values[i].text = values[i]
            .toStringAsFixed(4)
            .replaceFirst(RegExp(r'\.?0+$'), '');
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _brand, _barcode, ..._values]) c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    final editing = ref
        .watch(customFoodsProvider)
        .any((food) => food.id == widget.initial?.id);
    String t(String key) => FoodStrings.t(lang, key);
    return Scaffold(
      appBar: AppBar(title: Text(t(editing ? 'edit_product' : 'new_product'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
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
                          color: NutriColors.secondary,
                          size: 32,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          t('label'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(t('label_note')),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const Key('product-name'),
                controller: _name,
                maxLength: 180,
                decoration: InputDecoration(labelText: t('name')),
                validator: (v) =>
                v?.trim().isNotEmpty == true ? null : t('required'),
              ),
              TextFormField(
                key: const Key('product-brand'),
                controller: _brand,
                maxLength: 200,
                decoration: InputDecoration(labelText: t('brand')),
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < 4; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextFormField(
                    key: Key('product-nutrient-$i'),
                    controller: _values[i],
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: i == 0
                          ? 'kcal / 100 g'
                          : '${t(['protein', 'carbs', 'fat'][i - 1])} / 100 g',
                    ),
                    validator: (text) {
                      final value = DiaryFood.number(text ?? '');
                      return value != null &&
                          value.isFinite &&
                          value >= 0 &&
                          value <= (i == 0 ? 5000 : 1000)
                          ? null
                          : t('invalid');
                    },
                  ),
                ),
              TextFormField(
                key: const Key('product-barcode'),
                controller: _barcode,
                maxLength: 128,
                decoration: InputDecoration(labelText: t('barcode')),
              ),
              const SizedBox(height: 12),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              PressScale(
                child: FilledButton.icon(
                  key: const Key('save-product'),
                  onPressed: _saving
                      ? null
                      : () async {
                    if (!_form.currentState!.validate()) return;
                    final scope = ref.read(hiveCacheProvider).scope;
                    final products = ref.read(
                      customFoodsProvider.notifier,
                    );
                    final values = _values
                        .map((c) => DiaryFood.number(c.text)!)
                        .toList();
                    final product = CustomFoodItem(
                      id: widget.initial?.id ?? const Uuid().v4(),
                      title: _name.text.trim(),
                      barcode: _barcode.text.trim().isEmpty
                          ? null
                          : _barcode.text.trim(),
                      storeHint: _brand.text.trim().isEmpty
                          ? null
                          : _brand.text.trim(),
                      calories: values[0],
                      protein: values[1],
                      carbs: values[2],
                      fat: values[3],
                      servingGrams: 100,
                    );
                    setState(() {
                      _saving = true;
                      _error = null;
                    });
                    try {
                      await products.saveFood(product);
                      if (mounted &&
                          ref.read(hiveCacheProvider).scope == scope)
                        Navigator.pop(context, product);
                    } catch (_) {
                      if (mounted)
                        setState(() {
                          _saving = false;
                          _error = t('save_failed');
                        });
                    }
                  },
                  icon: const Icon(Icons.check_rounded),
                  label: Text(t('save_product')),
                ),
              ),
            ],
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
    ),
  ),
);

class ProductPortionSheet extends ConsumerStatefulWidget {
  final CustomFoodItem food;
  final String date, slot;
  final DailyLogEntry? replacing;
  final FoodReference? reference;
  const ProductPortionSheet({
    super.key,
    required this.food,
    required this.date,
    this.slot = 'snack',
    this.replacing,
    this.reference,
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
    '${widget.replacing?.foodPortion?['grams'] ?? widget.food.servingGrams}';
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
            '${widget.date} · ${FoodStrings.nutrients(widget.food.per100g)} / 100 g',
            style: const TextStyle(color: NutriColors.muted),
          ),
          const SizedBox(height: 20),
          if (widget.reference case final reference?) ...[
            Text('CoFID 2021 · ${reference.sourceCode}\n${reference.en}'),
            if (reference.note.isNotEmpty) Text(reference.note),
            Text(
              accountText(
                lang,
                'Weigh the part and preparation described above. All amounts use a 100 g basis, not millilitres.',
                'A fenti leírás szerinti részt és elkészítési állapotot mérd. Az alap 100 gramm, nem milliliter.',
                'Cântărește partea și starea de preparare de mai sus. Baza este 100 grame, nu mililitri.',
              ),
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
              labelText: t('amount'),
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
                  label: Text('$amount g'),
                  onPressed: _saving
                      ? null
                      : () => setState(() => _grams.text = '$amount'),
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
