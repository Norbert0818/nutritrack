import 'package:material_ui/material_ui.dart';

import '../../core/l10n/account_strings.dart';
import '../../core/l10n/food_strings.dart';
import '../../core/ui/app_theme.dart';
import '../../core/utils/diary_food.dart';
import '../../data/models/meal_analysis.dart';
import '../../data/services/photo_ai_service.dart';
import '../../core/l10n/photo_strings.dart';
import '../products/product_forms.dart';

/// Values refer to each item's displayed quantity, not to 100 g.
/// A quantity edit scales its current values; any nutrient can then be corrected.
class MealAnalysisEditor extends StatefulWidget {
  final MealAnalysis initial;
  final String lang, date, initialSlot;
  final Future<void> Function(MealAnalysis result, String slot) onSave;
  const MealAnalysisEditor({
    super.key,
    required this.initial,
    required this.lang,
    required this.date,
    required this.initialSlot,
    required this.onSave,
  });
  @override
  State<MealAnalysisEditor> createState() => _MealAnalysisEditorState();
}

class _MealAnalysisEditorState extends State<MealAnalysisEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final List<_ItemFields> _items;
  late String _slot;
  double _multiplier = 1;
  bool _saving = false, _saved = false;
  String? _error;
  String t(String en, String hu, String ro) =>
      accountText(widget.lang, en, hu, ro);
  bool get _enabled => !_saving && !_saved;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.initial.title);
    _items = [for (final item in widget.initial.items) _ItemFields(item)];
    _slot = DiaryFood.slots.contains(widget.initialSlot)
        ? widget.initialSlot
        : 'snack';
  }

  @override
  void dispose() {
    _title.dispose();
    for (final item in _items) item.dispose();
    super.dispose();
  }

  MealAnalysis? _read() {
    if (_title.text.trim().isEmpty || _title.text.trim().length > 200)
      return null;
    final items = <MealAnalysisItem>[];
    for (final item in _items) {
      final values = item.values.map((c) => DiaryFood.number(c.text)).toList();
      if (item.name.text.trim().isEmpty ||
          item.name.text.trim().length > 200 ||
          values.any((v) => v == null || !v.isFinite || v < 0 || v > 100000) ||
          values.first! <= 0)
        return null;
      items.add(
        MealAnalysisItem(
          item.name.text.trim(),
          values[0]!,
          values[1]!.round(),
          values[2]!,
          values[3]!,
          values[4]!,
        ),
      );
    }
    return MealAnalysis(_title.text.trim(), widget.initial.confidence, items);
  }

  void _editQuantity(_ItemFields item, String value) {
    final grams = DiaryFood.number(value);
    if (grams != null && grams.isFinite && grams > 0 && grams <= 100000) {
      // An unknown/zero AI amount cannot be used as a divisor.
      if (item.lastGrams > 0) {
        final factor = grams / item.lastGrams;
        for (final field in item.values.skip(1)) {
          final current = DiaryFood.number(field.text);
          if (current != null && current.isFinite)
            field.text = _ItemFields.number(current * factor);
        }
      }
      item.lastGrams = grams;
    }
    setState(() {
      _multiplier = 1;
      _error = null;
    });
  }

  void _scale(double next) {
    if (_read() == null) {
      _form.currentState!.validate();
      return;
    }
    final factor = next / _multiplier;
    setState(() {
      for (final item in _items) {
        for (final field in item.values)
          field.text = _ItemFields.number(
            DiaryFood.number(field.text)! * factor,
          );
        item.lastGrams = DiaryFood.number(item.values.first.text)!;
      }
      _multiplier = next;
      _error = null;
    });
  }

  Future<void> _save() async {
    if (!_enabled || !_form.currentState!.validate()) return;
    final result = _read();
    if (result == null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(result, _slot);
      if (mounted) setState(() => _saved = true);
    } on PhotoAiFailure catch (error) {
      if (mounted)
        setState(() => _error = photoMessage(widget.lang, error.code));
    } catch (_) {
      if (mounted)
        setState(() => _error = FoodStrings.t(widget.lang, 'save_failed'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _read();
    return Card(
      margin: const EdgeInsets.only(top: 20),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('Review your meal', 'Ellenőrizd az ételt', 'Verifică masa'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                t(
                  'Photo estimates can be inaccurate. Edit the amounts and values before saving. Changing grams scales that item’s nutrients.',
                  'A fotós becslés pontatlan lehet. Mentés előtt javíthatod a mennyiségeket és az értékeket. A gramm átírása arányosan módosítja az adott étel tápértékeit.',
                  'Estimarea foto poate fi inexactă. Corectează cantitățile și valorile înainte de salvare. Modificarea gramajului recalculează proporțional nutrienții alimentului.',
                ),
                style: const TextStyle(color: NutriColors.muted),
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const Key('photo-meal-title'),
                controller: _title,
                enabled: _enabled,
                maxLength: 200,
                decoration: InputDecoration(
                  labelText: t('Meal name', 'Étkezés neve', 'Numele mesei'),
                ),
                validator: _validateName,
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: 8),
              MealSlotField(
                lang: widget.lang,
                value: _slot,
                onChanged: _enabled
                    ? (value) => setState(() => _slot = value)
                    : null,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final amount in [.75, 1.0, 1.25, 1.5])
                    ChoiceChip(
                      label: Text('${amount}×'),
                      selected: _multiplier == amount,
                      onSelected: _enabled ? (_) => _scale(amount) : null,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              for (var index = 0; index < _items.length; index++)
                _itemCard(context, index),
              const SizedBox(height: 8),
              Container(
                key: const Key('photo-edited-totals'),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: NutriColors.raised,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: result == null
                    ? Text(
                  t(
                    'Check the values above.',
                    'Ellenőrizd a fenti értékeket.',
                    'Verifică valorile de mai sus.',
                  ),
                )
                    : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${result.calories} kcal',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'P: ${FoodStrings.number(result.protein)} g · C: ${FoodStrings.number(result.carbs)} g · F: ${FoodStrings.number(result.fat)} g',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${t('Diary date', 'Napló dátuma', 'Data din jurnal')}: ${widget.date}',
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('save-photo-meal'),
                onPressed: _enabled ? _save : null,
                icon: Icon(_saved ? Icons.check_rounded : Icons.add_rounded),
                label: Text(
                  _saved
                      ? FoodStrings.t(widget.lang, 'saved')
                      : _saving
                      ? t('Saving…', 'Mentés…', 'Se salvează…')
                      : FoodStrings.t(widget.lang, 'add'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _validateName(String? value) =>
      value == null || value.trim().isEmpty || value.trim().length > 200
          ? FoodStrings.t(widget.lang, 'required')
          : null;

  Widget _itemCard(BuildContext context, int index) {
    final item = _items[index];
    final labels = [
      t('Amount (g)', 'Mennyiség (g)', 'Cantitate (g)'),
      'kcal',
      for (final key in ['protein', 'carbs', 'fat'])
        FoodStrings.t(widget.lang, key),
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: Key('photo-item-$index-name'),
            controller: item.name,
            enabled: _enabled,
            maxLength: 200,
            decoration: InputDecoration(
              labelText: t(
                'Food ${index + 1}',
                '${index + 1}. étel',
                'Aliment ${index + 1}',
              ),
            ),
            validator: _validateName,
            onChanged: (_) => setState(() => _error = null),
          ),
          Text(
            t(
              'Values for this amount',
              'Értékek erre a mennyiségre',
              'Valori pentru această cantitate',
            ),
            style: const TextStyle(fontSize: 12, color: NutriColors.muted),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns =
              constraints.maxWidth >= 260 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 19
                  ? 2
                  : 1;
              final width =
                  (constraints.maxWidth - (columns - 1) * 12) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 16,
                children: [
                  for (var i = 0; i < item.values.length; i++)
                    SizedBox(
                      width: width,
                      child: TextFormField(
                        key: Key('photo-item-$index-value-$i'),
                        controller: item.values[i],
                        enabled: _enabled,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: labels[i],
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          errorMaxLines: 3,
                        ),
                        validator: (text) {
                          final n = DiaryFood.number(text ?? '');
                          return n == null ||
                              !n.isFinite ||
                              n < 0 ||
                              n > 100000 ||
                              (i == 0 && n == 0)
                              ? t(
                            'Enter ${i == 0 ? '> 0' : '0'}–100000.',
                            '${i == 0 ? '0-nál több' : '0'}–100000 közötti érték.',
                            'Introdu ${i == 0 ? '> 0' : '0'}–100000.',
                          )
                              : null;
                        },
                        onChanged: i == 0
                            ? (value) => _editQuantity(item, value)
                            : (_) => setState(() {
                          _multiplier = 1;
                          _error = null;
                        }),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ItemFields {
  final TextEditingController name;
  final List<TextEditingController> values;
  double lastGrams;
  _ItemFields(MealAnalysisItem item)
      : name = TextEditingController(text: item.name),
        lastGrams = item.grams,
        values = [
          for (final n in [
            item.grams,
            item.calories,
            item.protein,
            item.carbs,
            item.fat,
          ])
            TextEditingController(text: number(n.toDouble())),
        ];
  static String number(double value) =>
      value.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
  void dispose() {
    name.dispose();
    for (final field in values) field.dispose();
  }
}
