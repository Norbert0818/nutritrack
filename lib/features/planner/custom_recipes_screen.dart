import '../../core/ui/app_select_field.dart';

import 'package:material_ui/material_ui.dart';
import '../products/base_food_browser.dart';
import '../../data/models/food_reference.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/account_strings.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/utils/portion_planner.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/models.dart';
import '../../data/models/custom_recipe.dart';

String nutrientLine(NutritionValues value) =>
    '${value.kcal.toStringAsFixed(1)} kcal • P ${value.protein.toStringAsFixed(1)} g • C ${value.carbs.toStringAsFixed(1)} g • F ${value.fat.toStringAsFixed(1)} g';
double? recipeNumber(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));

class CustomRecipesScreen extends ConsumerWidget {
  final bool embedded;
  const CustomRecipesScreen({super.key, this.embedded = false});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(profileProvider).lang,
        recipes = ref.watch(customRecipesProvider);
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    return Scaffold(
      appBar: embedded
          ? null
          : AppBar(
        title: Text(t('My recipes', 'Saját receptek', 'Rețetele mele')),
      ),
      floatingActionButton: embedded
          ? null
          : FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: Text(t('New recipe', 'Új recept', 'Rețetă nouă')),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const CustomRecipeForm(),
          ),
        ),
      ),
      body: recipes.isEmpty
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            t(
              'Add your recipe with ingredient label values or known recipe totals.',
              'Vegyél fel saját receptet az alapanyagok címkeadataival vagy a recept ismert összértékeivel.',
              'Adaugă o rețetă cu valorile ingredientelor sau totalurile cunoscute ale rețetei.',
            ),
          ),
        ),
      )
          : ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
        children: [
          for (final recipe in recipes)
            Card(
              child: ListTile(
                title: Text(recipe.title),
                subtitle: Text(
                  '${t('One serving', 'Egy adag', 'O porție')}: ${nutrientLine(recipe.perServing)}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CustomRecipeDetails(recipe: recipe),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class CustomRecipeForm extends ConsumerStatefulWidget {
  const CustomRecipeForm({super.key});
  @override
  ConsumerState<CustomRecipeForm> createState() => _CustomRecipeFormState();
}

class _CustomRecipeFormState extends ConsumerState<CustomRecipeForm> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController(),
      _servings = TextEditingController(text: '1'),
      _yield = TextEditingController(),
      _steps = TextEditingController();
  final _nutrition = List.generate(4, (_) => TextEditingController());
  final _ingredients = <CustomRecipeIngredient>[];
  bool _ingredientMode = true, _saving = false;
  String _meal = 'lunch';
  String? _error;
  @override
  void dispose() {
    for (final controller in [
      _title,
      _servings,
      _yield,
      _steps,
      ..._nutrition,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  CustomRecipe _recipe() => CustomRecipe(
    id: 'custom_recipe_${const Uuid().v4()}',
    title: _title.text.trim(),
    mealType: _meal,
    steps: _steps.text.trim(),
    servings: recipeNumber(_servings.text)!.round(),
    yieldGrams: recipeNumber(_yield.text),
    ingredients: _ingredientMode ? List.of(_ingredients) : [],
    enteredTotal: _ingredientMode
        ? null
        : NutritionValues(
      recipeNumber(_nutrition[0].text)!,
      recipeNumber(_nutrition[1].text)!,
      recipeNumber(_nutrition[2].text)!,
      recipeNumber(_nutrition[3].text)!,
    ),
  );
  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    String? positive(String? text) {
      final number = recipeNumber(text ?? '');
      return number != null && number.isFinite && number > 0
          ? null
          : t(
        'Enter a positive number.',
        'Pozitív számot adj meg.',
        'Introdu un număr pozitiv.',
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(t('New recipe', 'Új saját recept', 'Rețetă proprie nouă')),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('custom-recipe-title'),
                controller: _title,
                maxLength: 200,
                decoration: InputDecoration(
                  labelText: t('Recipe name', 'Recept neve', 'Numele rețetei'),
                ),
                validator: (text) => (text?.trim().isNotEmpty ?? false)
                    ? null
                    : t('Enter a name.', 'Adj meg nevet.', 'Introdu un nume.'),
              ),
              AppSelectField<String>(
                lang: lang,
                initialValue: _meal,
                decoration: InputDecoration(
                  labelText: t('Meal type', 'Étkezés típusa', 'Tipul mesei'),
                ),
                items: [
                  for (final meal in ['breakfast', 'lunch', 'snack', 'dinner'])
                    DropdownMenuItem(
                      value: meal,
                      child: Text(AppStrings.t(lang, meal)),
                    ),
                ],
                onChanged: (value) => setState(() => _meal = value!),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('custom-recipe-servings'),
                controller: _servings,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: t(
                    'Servings in the full recipe',
                    'Adagok száma a teljes receptben',
                    'Numărul de porții al rețetei',
                  ),
                ),
                validator: (text) {
                  final value = recipeNumber(text ?? '');
                  return value != null &&
                      value >= 1 &&
                      value <= 100 &&
                      value == value.roundToDouble()
                      ? null
                      : t(
                    'Enter 1–100 whole servings.',
                    '1–100 közötti egész adagszámot adj meg.',
                    'Introdu 1–100 porții întregi.',
                  );
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('custom-recipe-yield'),
                controller: _yield,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: t(
                    'Finished food weight (g, optional)',
                    'Kész étel össztömege (g, opcionális)',
                    'Greutatea finală (g, opțional)',
                  ),
                  helperText: t(
                    'Weigh the finished batch to calculate per 100 g and log grams. Without it, portions still work.',
                    '100 g-os számításhoz és grammos naplózáshoz a kész ételt mérd le. Üresen adagonként továbbra is számolunk.',
                    'Cântărește preparatul final pentru calcul la 100 g și jurnal în grame. Fără gramaj, calculul pe porții funcționează.',
                  ),
                  helperMaxLines: 3,
                ),
                validator: (text) =>
                (text?.trim().isEmpty ?? true) ? null : positive(text),
              ),
              const SizedBox(height: 16),
              AppChoiceGroup<bool>(
                segments: [
                  ButtonSegment(
                    value: true,
                    label: Text(t('Ingredients', 'Alapanyagok', 'Ingrediente')),
                  ),
                  ButtonSegment(
                    value: false,
                    label: Text(
                      t('Recipe totals', 'Recept összesen', 'Total rețetă'),
                    ),
                  ),
                ],
                selected: {_ingredientMode},
                onSelectionChanged: (value) =>
                    setState(() => _ingredientMode = value.first),
              ),
              const SizedBox(height: 12),
              if (_ingredientMode) ...[
                Text(
                  t(
                    'For each ingredient, enter the amount used and label values per 100 g. We add them before rounding.',
                    'Alapanyagonként add meg a felhasznált grammot és a címkén 100 g-ra szereplő adatokat. Kerekítés előtt összeadjuk az értékeket.',
                    'Pentru fiecare ingredient introdu cantitatea folosită și valorile la 100 g. Adunăm înainte de rotunjire.',
                  ),
                ),
                for (final item in _ingredients.asMap().entries)
                  Card(
                    child: ListTile(
                      title: Text('${item.value.name} • ${item.value.grams} g'),
                      subtitle: Text(
                        nutrientLine(
                          item.value.per100g.scaled(item.value.grams / 100),
                        ),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () =>
                            setState(() => _ingredients.removeAt(item.key)),
                      ),
                    ),
                  ),
                OutlinedButton.icon(
                  key: const Key('add-recipe-ingredient'),
                  icon: const Icon(Icons.add),
                  label: Text(
                    t(
                      'Add ingredient',
                      'Alapanyag hozzáadása',
                      'Adaugă ingredient',
                    ),
                  ),
                  onPressed: () async {
                    final ingredient = await showDialog<CustomRecipeIngredient>(
                      context: context,
                      builder: (_) => _IngredientDialog(lang: lang),
                    );
                    if (mounted && ingredient != null)
                      setState(() => _ingredients.add(ingredient));
                  },
                ),
              ] else ...[
                Text(
                  t(
                    'These values must describe the entire batch, not 100 g or one portion.',
                    'Ezek a teljes elkészített recept értékei legyenek, ne 100 grammé vagy egyetlen adagé.',
                    'Valorile trebuie să fie pentru întreaga rețetă, nu pentru 100 g sau o singură porție.',
                  ),
                ),
                for (var i = 0; i < 4; i++)
                  TextFormField(
                    key: Key('custom-total-$i'),
                    controller: _nutrition[i],
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: [
                        t('Total kcal', 'Teljes kcal', 'Total kcal'),
                        t(
                          'Total protein (g)',
                          'Összes fehérje (g)',
                          'Total proteine (g)',
                        ),
                        t(
                          'Total carbs (g)',
                          'Összes szénhidrát (g)',
                          'Total carbohidrați (g)',
                        ),
                        t(
                          'Total fat (g)',
                          'Összes zsír (g)',
                          'Total grăsimi (g)',
                        ),
                      ][i],
                    ),
                    validator: (text) {
                      final value = recipeNumber(text ?? '');
                      return value != null && value.isFinite && value >= 0
                          ? null
                          : t(
                        'Enter a nonnegative value.',
                        '0 vagy pozitív értéket adj meg.',
                        'Introdu 0 sau o valoare pozitivă.',
                      );
                    },
                  ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _steps,
                maxLines: 3,
                maxLength: 10000,
                decoration: InputDecoration(
                  labelText: t(
                    'Steps (optional)',
                    'Elkészítés (opcionális)',
                    'Preparare (opțional)',
                  ),
                ),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              FilledButton.icon(
                key: const Key('save-custom-recipe'),
                icon: const Icon(Icons.save_outlined),
                label: Text(
                  t('Save recipe', 'Recept mentése', 'Salvează rețeta'),
                ),
                onPressed: _saving
                    ? null
                    : () async {
                  if (!_form.currentState!.validate()) return;
                  try {
                    final recipe = _recipe();
                    recipe.validate();
                    setState(() {
                      _saving = true;
                      _error = null;
                    });
                    await ref
                        .read(customRecipesProvider.notifier)
                        .add(recipe);
                    if (context.mounted)
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              CustomRecipeDetails(recipe: recipe),
                        ),
                      );
                  } catch (_) {
                    if (mounted)
                      setState(() {
                        _saving = false;
                        _error = t(
                          'Add ingredients or valid recipe totals, and check the serving count/weight.',
                          'Adj meg alapanyagokat vagy érvényes receptösszeget, és ellenőrizd az adagszámot/tömeget.',
                          'Adaugă ingrediente sau totaluri valide și verifică porțiile/gramajul.',
                        );
                      });
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IngredientDialog extends ConsumerStatefulWidget {
  final String lang;
  const _IngredientDialog({required this.lang});
  @override
  ConsumerState<_IngredientDialog> createState() => _IngredientDialogState();
}

class _IngredientDialogState extends ConsumerState<_IngredientDialog> {
  final _form = GlobalKey<FormState>();
  String? _sourceNote;
  final _controllers = List.generate(6, (_) => TextEditingController());
  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String hu, String ro) =>
        accountText(widget.lang, en, hu, ro);
    final products = ref.watch(customFoodsProvider);
    final labels = [
      t('Ingredient name', 'Alapanyag neve', 'Numele ingredientului'),
      t(
        'Amount used (g)',
        'Felhasznált mennyiség (g)',
        'Cantitate folosită (g)',
      ),
      'kcal / 100 g',
      t('Protein / 100 g', 'Fehérje / 100 g', 'Proteine / 100 g'),
      t('Carbs / 100 g', 'Szénhidrát / 100 g', 'Carbohidrați / 100 g'),
      t('Fat / 100 g', 'Zsír / 100 g', 'Grăsimi / 100 g'),
    ];
    return AlertDialog(
      title: Text(
        t(
          'Ingredient label values',
          'Alapanyag címkeadatai',
          'Valorile ingredientului',
        ),
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.search),
                  label: Text(
                    t(
                      'From the food database',
                      'Alapélelmiszer-adatbázisból',
                      'Din baza de alimente',
                    ),
                  ),
                  onPressed: () async {
                    final food = await Navigator.push<FoodReference>(
                      context,
                      MaterialPageRoute(builder: (_) => const BaseFoodPicker()),
                    );
                    if (!mounted || food == null) return;
                    final n = food.per100g;
                    setState(() {
                      _controllers[0].text = food.name(widget.lang);
                      if (_controllers[1].text.isEmpty)
                        _controllers[1].text = '100';
                      final values = [n.kcal, n.protein, n.carbs, n.fat];
                      for (var i = 0; i < values.length; i++)
                        _controllers[i + 2].text = '${values[i]}';
                      _sourceNote =
                      'CoFID 2021 · ${food.sourceCode} · ${food.en}${food.trace.isEmpty ? '' : ' · ≈ Tr: ${food.trace.join(', ')}'}';
                    });
                  },
                ),
                if (_sourceNote != null)
                  Text(
                    '$_sourceNote\n${t('Selected composition data; trace (Tr) is approximated as 0. You can edit these values.', 'Kiválasztott összetételi adatok; a nyomnyi (Tr) mennyiség közelítő 0. Az értékeket módosíthatod.', 'Datele de compoziție selectate; urmele (Tr) sunt aproximate cu 0. Poți modifica valorile.')}',
                  ),
                if (products.isNotEmpty) ...[
                  AppSelectField<String>(
                    lang: widget.lang,
                    key: const Key('ingredient-saved-product'),

                    decoration: InputDecoration(
                      labelText: t(
                        'From my products',
                        'Saját termékeimből',
                        'Din produsele mele',
                      ),
                    ),
                    items: [
                      for (final food in products)
                        DropdownMenuItem(
                          value: food.id,
                          child: Text(
                            food.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (id) {
                      final food = products.firstWhere((food) => food.id == id),
                          value = products
                              .firstWhere((food) => food.id == id)
                              .per100g;
                      final values = [
                        value.kcal,
                        value.protein,
                        value.carbs,
                        value.fat,
                      ];
                      setState(() {
                        _sourceNote = null;
                        _controllers[0].text = food.title;
                        for (var i = 0; i < 4; i++)
                          _controllers[i + 2].text = values[i].toString();
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                for (var i = 0; i < 6; i++)
                  TextFormField(
                    key: Key('ingredient-input-$i'),
                    controller: _controllers[i],
                    keyboardType: i == 0
                        ? TextInputType.text
                        : const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: labels[i]),
                    validator: (text) {
                      if (i == 0)
                        return text?.trim().isNotEmpty == true
                            ? null
                            : t('Required', 'Kötelező', 'Obligatoriu');
                      final value = recipeNumber(text ?? '');
                      return value != null &&
                          value.isFinite &&
                          (i == 1 ? value > 0 : value >= 0)
                          ? null
                          : t(
                        'Check the value.',
                        'Ellenőrizd az értéket.',
                        'Verifică valoarea.',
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
            final values = _controllers
                .skip(1)
                .map((controller) => recipeNumber(controller.text)!)
                .toList();
            Navigator.pop(
              context,
              CustomRecipeIngredient(
                _controllers[0].text.trim(),
                values[0],
                NutritionValues(values[1], values[2], values[3], values[4]),
                sourceNote: _sourceNote,
              ),
            );
          },
          child: Text(t('Add', 'Hozzáadás', 'Adaugă')),
        ),
      ],
    );
  }
}

class CustomRecipeDetails extends ConsumerStatefulWidget {
  final CustomRecipe recipe;
  const CustomRecipeDetails({super.key, required this.recipe});
  @override
  ConsumerState<CustomRecipeDetails> createState() =>
      _CustomRecipeDetailsState();
}

class _CustomRecipeDetailsState extends ConsumerState<CustomRecipeDetails> {
  final _amount = TextEditingController(text: '1');
  String _unit = 'portion';
  bool _saved = false;
  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final recipe = widget.recipe,
        lang = ref.watch(profileProvider).lang,
        date = ref.watch(selectedDateProvider);
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    final amount = recipeNumber(_amount.text),
        scale = amount == null || !amount.isFinite || amount <= 0
            ? null
            : _unit == 'g'
            ? amount / recipe.yieldGrams!
            : amount / recipe.servings;
    final portion = scale == null ? null : recipe.total.scaled(scale);
    return Scaffold(
      appBar: AppBar(title: Text(recipe.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            t('Full recipe', 'Teljes recept', 'Rețetă completă'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(nutrientLine(recipe.total)),
          const SizedBox(height: 12),
          Text(
            '${t('One serving', 'Egy adag', 'O porție')} (1/${recipe.servings}):',
          ),
          Text(nutrientLine(recipe.perServing)),
          const SizedBox(height: 12),
          if (recipe.per100g != null) ...[
            const Text('100 g:'),
            Text(nutrientLine(recipe.per100g!)),
          ] else
            Text(
              t(
                'Per-100-g values need the measured finished weight.',
                'A 100 g-os értékhez a kész étel lemért össztömege szükséges.',
                'Calculul la 100 g necesită greutatea finală măsurată.',
              ),
            ),
          if (recipe.yieldGrams != null)
            Text(
              '${t('Finished batch', 'Kész étel', 'Preparat final')}: ${recipe.yieldGrams} g',
            ),
          const Divider(height: 28),
          Text(
            t(
              'My consumed amount',
              'Elfogyasztott mennyiségem',
              'Cantitatea consumată',
            ),
          ),
          AppSelectField<String>(
            lang: lang,
            initialValue: _unit,
            decoration: InputDecoration(
              labelText: t('Unit', 'Mértékegység', 'Unitate'),
            ),
            items: [
              DropdownMenuItem(
                value: 'portion',
                child: Text(t('Servings', 'Adag', 'Porții')),
              ),
              if (recipe.yieldGrams != null)
                const DropdownMenuItem(value: 'g', child: Text('g')),
            ],
            onChanged: _saved
                ? null
                : (value) => setState(() {
              _unit = value!;
              _amount.text = value == 'g' ? '100' : '1';
            }),
          ),
          TextField(
            key: const Key('custom-consumed-amount'),
            controller: _amount,
            enabled: !_saved,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: _unit == 'g'
                  ? t('Grams eaten', 'Elfogyasztott gramm', 'Grame consumate')
                  : t(
                'Servings eaten',
                'Elfogyasztott adag',
                'Porții consumate',
              ),
            ),
          ),
          if (portion != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                nutrientLine(portion),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          FilledButton.icon(
            key: const Key('log-custom-recipe'),
            icon: const Icon(Icons.check),
            label: Text(
              _saved
                  ? t('Saved', 'Mentve', 'Salvat')
                  : '${AppStrings.t(lang, 'add_to_today')} ($date)',
            ),
            onPressed: _saved || scale == null
                ? null
                : () async {
              final notifier = ref.read(dailyLogsProvider.notifier);
              setState(() => _saved = true);
              final sized = RecipePortion(
                recipe.asRecipe,
                scale,
                null,
                portion!,
              );
              try {
                await notifier.addEntry(
                  sized.toLog(
                    id: const Uuid().v4(),
                    date: date,
                    slot: recipe.mealType,
                    lang: lang,
                    consumed: true,
                  ),
                );
              } catch (_) {
                if (mounted) setState(() => _saved = false);
              }
            },
          ),
          const Divider(height: 28),
          for (final ingredient in recipe.ingredients)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${ingredient.name} • ${ingredient.grams} g'),
              subtitle: Text(
                '${t('Label per 100 g', 'Címke 100 g-ra', 'Etichetă la 100 g')}: ${nutrientLine(ingredient.per100g)}',
              ),
            ),
          if (recipe.ingredients.isEmpty)
            Text(
              t(
                'No ingredient list entered.',
                'Nincs hozzávalólista megadva.',
                'Nu s-a introdus lista de ingrediente.',
              ),
            ),
          if (recipe.steps.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(recipe.steps),
            ),
        ],
      ),
    );
  }
}
