import '../photo_ai/external_ai_screen.dart';
import '../../core/ui/app_select_field.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/food_strings.dart';
import '../../core/l10n/account_strings.dart';
import '../../core/ui/app_theme.dart';
import '../../core/ui/motion.dart';
import '../../core/utils/diary_food.dart';
import '../../core/utils/portion_planner.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/models.dart';
import '../products/product_forms.dart';
import '../products/products_screen.dart';
import '../products/base_food_browser.dart';
import '../products/community_products.dart';
import '../../data/models/food_reference.dart';
import '../planner/custom_recipes_screen.dart';
import '../photo_ai/photo_ai_screen.dart';

class AddFoodScreen extends ConsumerStatefulWidget {
  final String date, initialSlot;
  final DailyLogEntry? replacing;
  const AddFoodScreen({
    super.key,
    required this.date,
    this.initialSlot = 'snack',
    this.replacing,
  });
  @override
  ConsumerState<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends ConsumerState<AddFoodScreen> {
  late String _slot;
  int _tab = 0;
  String _query = '';
  bool _openingPhoto = false;
  @override
  void initState() {
    super.initState();
    _slot = widget.initialSlot;
    _tab = widget.replacing == null ? 3 : 2;
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang,
        foods = ref.watch(customFoodsProvider);
    String t(String key) => FoodStrings.t(lang, key);
    return Scaffold(
      appBar: AppBar(
        title: Text(t('add_food')),
        actions: [
          IconButton(
            tooltip: t('scan'),
            icon: const Icon(Icons.qr_code_scanner_rounded),
            onPressed: () async {
              final scope = ref.read(hiveCacheProvider).scope;
              final food = await scanProduct(context, ref);
              if (food != null &&
                  mounted &&
                  ref.read(hiveCacheProvider).scope == scope)
                _chooseProduct(food);
            },
          ),
        ],
      ),
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.date,
                    style: const TextStyle(color: NutriColors.muted),
                  ),
                  const SizedBox(height: 12),
                  MealSlotField(
                    lang: lang,
                    value: _slot,
                    onChanged: (slot) => setState(() => _slot = slot),
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stack =
                          constraints.maxWidth < 300 ||
                              MediaQuery.textScalerOf(context).scale(14) > 20;
                      final actions = [
                        OutlinedButton.icon(
                          key: const Key('food-manual-option'),
                          onPressed: () => setState(() {
                            _tab = 2;
                            _query = '';
                          }),
                          icon: const Icon(Icons.edit_note_rounded),
                          label: Text(
                            accountText(
                              lang,
                              'Type it in',
                              'Beírom',
                              'Introduc manual',
                            ),
                          ),
                        ),
                        FilledButton.icon(
                          key: const Key('food-photo-option'),
                          onPressed: _openPhoto,
                          icon: const Icon(Icons.add_a_photo_outlined),
                          label: Text(
                            accountText(
                              lang,
                              'Photograph it',
                              'Lefotózom',
                              'Fotografiez',
                            ),
                          ),
                        ),
                      ];
                      return stack
                          ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          actions[0],
                          const SizedBox(height: 10),
                          actions[1],
                        ],
                      )
                          : Row(
                        children: [
                          Expanded(child: actions[0]),
                          const SizedBox(width: 10),
                          Expanded(child: actions[1]),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('food-external-ai-option'),
                    onPressed: _openingPhoto ? null : _openExternalAi,
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: Text(
                      accountText(
                        lang,
                        'Use my own AI chat',
                        'Saját AI-csevegést használok',
                        'Folosesc propriul chat AI',
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final i in [3, 0, 4, 1, 2])
                        ChoiceChip(
                          label: Text(
                            i == 4
                                ? accountText(
                              lang,
                              'My products',
                              'Saját termékek',
                              'Produsele mele',
                            )
                                : i == 0
                                ? accountText(
                              lang,
                              'Community',
                              'Közös termékek',
                              'Comunitate',
                            )
                                : i == 3
                                ? accountText(
                              lang,
                              'Basic foods',
                              'Alapélelmiszerek',
                              'Alimente de bază',
                            )
                                : t(['products', 'recipes', 'quick'][i]),
                          ),
                          selected: _tab == i,
                          showCheckmark: false,
                          onSelected: (_) => setState(() {
                            _tab = i;
                            _query = '';
                          }),
                        ),
                    ],
                  ),
                  if (_tab != 2) ...[
                    const SizedBox(height: 12),
                    TextField(
                      key: ValueKey('food-search-$_tab'),
                      onChanged: (text) =>
                          setState(() => _query = text.toLowerCase().trim()),
                      decoration: InputDecoration(
                        hintText: t('search_food'),
                        prefixIcon: const Icon(Icons.search_rounded),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        body: AnimatedSwitcher(
          duration: motionDuration(context, 180),
          child: _tab == 3
              ? BaseFoodBrowser(
            query: _query,
            onSelected: (food) => _chooseReference(food, lang),
          )
              : _tab == 2
              ? _QuickFoodForm(
            key: const ValueKey('quick-food'),
            date: widget.date,
            slot: _slot,
            replacing: widget.replacing,
          )
              : _tab == 0
              ? CommunityProductsBrowser(
            query: _query,
            onSelected: (food) async {
              final saved = await showProductPortion(
                context,
                food,
                date: widget.date,
                slot: _slot,
                replacing: widget.replacing,
                shared: true,
              );
              if (saved == true && mounted) Navigator.pop(context);
            },
          )
              : _tab == 4
              ? _products(foods, lang)
              : _recipes(lang),
        ),
      ),
    );
  }

  Future<void> _openExternalAi() async {
    if (_openingPhoto) return;
    _openingPhoto = true;
    try {
      final scope = ref.read(hiveCacheProvider).scope;
      final saved = await Navigator.push<bool>(
        context,
        AppPageRoute(
          builder: (_) => ExternalAiScreen(
            date: widget.date,
            initialSlot: _slot,
            replacing: widget.replacing,
          ),
        ),
      );
      if (saved == true &&
          mounted &&
          ref.read(hiveCacheProvider).scope == scope)
        Navigator.pop(context, true);
    } finally {
      _openingPhoto = false;
    }
  }

  Future<void> _openPhoto() async {
    if (_openingPhoto) return;
    _openingPhoto = true;
    try {
      final scope = ref.read(hiveCacheProvider).scope;
      final saved = await Navigator.push<bool>(
        context,
        AppPageRoute(
          builder: (_) => PhotoAiScreen(
            date: widget.date,
            initialSlot: _slot,
            replacing: widget.replacing,
            closeAfterSave: true,
          ),
        ),
      );
      if (saved == true &&
          mounted &&
          ref.read(hiveCacheProvider).scope == scope)
        Navigator.pop(context, true);
    } finally {
      _openingPhoto = false;
    }
  }

  Widget _products(List<CustomFoodItem> foods, String lang) {
    String t(String key) => FoodStrings.t(lang, key);
    final filtered = foods
        .where(
          (food) => '${food.title} ${food.storeHint ?? ''}'
          .toLowerCase()
          .contains(_query),
    )
        .toList();
    return ListView(
      key: const ValueKey('choose-product'),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        OutlinedButton.icon(
          onPressed: () async {
            final scope = ref.read(hiveCacheProvider).scope;
            final food = await Navigator.push<CustomFoodItem>(
              context,
              AppPageRoute(builder: (_) => const ProductForm()),
            );
            if (food != null &&
                mounted &&
                ref.read(hiveCacheProvider).scope == scope)
              _chooseProduct(food);
          },
          icon: const Icon(Icons.add_rounded),
          label: Text(t('new_product')),
        ),
        const SizedBox(height: 14),
        if (foods.isEmpty)
          EmptyPanel(
            icon: Icons.inventory_2_outlined,
            title: t('no_products'),
            message: t('no_products_note'),
          ),
        if (foods.isNotEmpty && filtered.isEmpty)
          Center(child: Text(t('no_results'))),
        for (final food in filtered)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ProductTile(
              food: food,
              lang: lang,
              onTap: () => _chooseProduct(food),
            ),
          ),
      ],
    );
  }

  Future<void> _chooseProduct(CustomFoodItem food) async {
    final saved = await showProductPortion(
      context,
      food,
      date: widget.date,
      slot: _slot,
      replacing: widget.replacing,
    );
    if (saved == true && mounted) Navigator.pop(context);
  }

  Future<void> _chooseReference(FoodReference food, String lang) async {
    final saved = await showProductPortion(
      context,
      food.asProduct(lang),
      reference: food,
      date: widget.date,
      slot: _slot,
      replacing: widget.replacing,
    );
    if (saved == true && mounted) Navigator.pop(context);
  }

  Widget _recipes(String lang) => ref
      .watch(recipesProvider)
      .when(
    loading: () => const Center(child: CircularProgressIndicator()),
    error: (_, __) => EmptyPanel(
      icon: Icons.menu_book_outlined,
      title: FoodStrings.t(lang, 'no_recipe'),
      message: FoodStrings.t(lang, 'recipe_missing'),
      action: FilledButton(
        onPressed: () => Navigator.push(
          context,
          AppPageRoute(builder: (_) => const CustomRecipeForm()),
        ),
        child: Text(FoodStrings.t(lang, 'new_recipe')),
      ),
    ),
    data: (recipes) {
      final filtered = recipes
          .where(
            (recipe) =>
            recipe.title.of(lang).toLowerCase().contains(_query),
      )
          .toList();
      return ListView(
        key: const ValueKey('choose-recipe'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          if (filtered.isEmpty)
            Center(child: Text(FoodStrings.t(lang, 'no_results'))),
          for (final recipe in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.restaurant_menu_rounded,
                    color: NutriColors.accent,
                  ),
                  title: Text(recipe.title.of(lang)),
                  subtitle: Text(
                    '${FoodStrings.number(recipe.nutrition.kcal / recipe.servings)} kcal / ${FoodStrings.t(lang, 'servings')}',
                  ),
                  trailing: const Icon(
                    Icons.add_circle_outline_rounded,
                    color: NutriColors.primary,
                  ),
                  onTap: () async {
                    final added = await showModalBottomSheet<bool>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      builder: (_) => _RecipePortionSheet(
                        recipe: recipe,
                        date: widget.date,
                        slot: _slot,
                        replacing: widget.replacing,
                      ),
                    );
                    if (added == true && mounted) Navigator.pop(context);
                  },
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _QuickFoodForm extends ConsumerStatefulWidget {
  final String date, slot;
  final DailyLogEntry? replacing;
  const _QuickFoodForm({
    super.key,
    required this.date,
    required this.slot,
    this.replacing,
  });
  @override
  ConsumerState<_QuickFoodForm> createState() => _QuickFoodFormState();
}

class _QuickFoodFormState extends ConsumerState<_QuickFoodForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(), _fiber = TextEditingController();
  final _values = List.generate(4, (_) => TextEditingController());
  bool _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    final old = widget.replacing;
    _name.text = old?.title ?? '';
    _fiber.text = old?.fiber == null ? '' : FoodStrings.number(old!.fiber!);
    final values = old == null
        ? null
        : [old.calories, old.protein, old.carbs, old.fat];
    for (var i = 0; i < 4; i++)
      _values[i].text = values == null
          ? (i == 0 ? '' : '0')
          : FoodStrings.number(values[i]);
  }

  @override
  void dispose() {
    _name.dispose();
    _fiber.dispose();
    for (final value in _values) value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    String t(String key) => FoodStrings.t(lang, key);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('quick_note'),
              style: const TextStyle(color: NutriColors.muted),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('quick-food-name'),
              controller: _name,
              maxLength: 180,
              decoration: InputDecoration(labelText: t('food_name')),
              validator: (v) =>
              v?.trim().isNotEmpty == true ? null : t('required'),
            ),
            for (var i = 0; i < 4; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextFormField(
                  key: Key('quick-food-nutrient-$i'),
                  controller: _values[i],
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: i == 0
                        ? 'kcal'
                        : t(['protein', 'carbs', 'fat'][i - 1]),
                  ),
                  validator: (text) {
                    final value = DiaryFood.number(text ?? '');
                    return value != null &&
                        value.isFinite &&
                        value >= 0 &&
                        value <= 100000
                        ? null
                        : t('invalid');
                  },
                ),
              ),
            TextFormField(
              key: const Key('quick-food-fiber'),
              controller: _fiber,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: accountText(
                  lang,
                  'Fiber (g, optional)',
                  'Rost (g, nem kötelező)',
                  'Fibre (g, opțional)',
                ),
              ),
              validator: (text) {
                if (text == null || text.trim().isEmpty) return null;
                final n = DiaryFood.number(text);
                return n != null && n.isFinite && n >= 0 && n <= 1000
                    ? null
                    : t('invalid');
              },
            ),
            const SizedBox(height: 12),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            PressScale(
              child: FilledButton.icon(
                key: const Key('log-quick-food'),
                onPressed: _saving
                    ? null
                    : () async {
                  if (!_form.currentState!.validate()) return;
                  final notifier = ref.read(dailyLogsProvider.notifier);
                  final values = _values
                      .map((c) => DiaryFood.number(c.text)!)
                      .toList();
                  final entry =
                  DiaryFood.quick(
                    id: widget.replacing?.id ?? const Uuid().v4(),
                    date: widget.date,
                    slot: widget.slot,
                    title: _name.text,
                    value: NutritionValues(
                      values[0],
                      values[1],
                      values[2],
                      values[3],
                    ),
                  ).copyWith(
                    fiber: DiaryFood.number(_fiber.text),
                    clearFiber: _fiber.text.trim().isEmpty,
                  );
                  setState(() {
                    _saving = true;
                    _error = null;
                  });
                  try {
                    if (widget.replacing == null) {
                      await notifier.addEntry(entry);
                    } else {
                      await notifier.replaceEntry(entry.id, entry);
                    }
                    if (context.mounted) Navigator.pop(context);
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
      ),
    );
  }
}

class _RecipePortionSheet extends ConsumerStatefulWidget {
  final Recipe recipe;
  final String date, slot;
  final DailyLogEntry? replacing;
  const _RecipePortionSheet({
    required this.recipe,
    required this.date,
    required this.slot,
    this.replacing,
  });
  @override
  ConsumerState<_RecipePortionSheet> createState() =>
      _RecipePortionSheetState();
}

class _RecipePortionSheetState extends ConsumerState<_RecipePortionSheet> {
  final _amount = TextEditingController(text: '1');
  String _unit = 'portion';
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang, recipe = widget.recipe;
    String t(String key) => FoodStrings.t(lang, key);
    final amount = DiaryFood.number(_amount.text);
    final scale = DiaryFood.validAmount(amount)
        ? (_unit == 'g'
        ? amount! / recipe.yieldGrams!
        : amount! / recipe.servings)
        : null;
    final value = scale == null ? null : recipe.nutrition.scaled(scale);
    final valid = value != null && DiaryFood.validNutrients(value);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        4,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            recipe.title.of(lang),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 18),
          if (recipe.yieldGrams != null)
            AppChoiceGroup<String>(
              segments: [
                ButtonSegment(value: 'portion', label: Text(t('servings'))),
                ButtonSegment(value: 'g', label: Text(t('grams'))),
              ],
              selected: {_unit},
              onSelectionChanged: _saving
                  ? null
                  : (values) => setState(() {
                _unit = values.first;
                _amount.text = _unit == 'g' ? '100' : '1';
              }),
            ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('recipe-extra-amount'),
            controller: _amount,
            enabled: !_saving,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: t(_unit == 'g' ? 'amount' : 'portion'),
              errorText: valid ? null : t('invalid'),
            ),
          ),
          const SizedBox(height: 18),
          if (value != null)
            Text(
              FoodStrings.nutrients(value),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          const SizedBox(height: 20),
          if (_error != null) Text(_error!),
          FilledButton.icon(
            key: const Key('log-extra-recipe'),
            onPressed: _saving || !valid
                ? null
                : () async {
              final notifier = ref.read(dailyLogsProvider.notifier);
              setState(() {
                _saving = true;
                _error = null;
              });
              try {
                final entry = RecipePortion(recipe, scale!, null, value)
                    .toLog(
                  id: widget.replacing?.id ?? const Uuid().v4(),
                  date: widget.date,
                  slot: widget.slot,
                  lang: lang,
                  consumed: true,
                )
                    .copyWith(source: 'custom', recipeId: recipe.id);
                if (widget.replacing == null) {
                  await notifier.addEntry(entry);
                } else {
                  await notifier.replaceEntry(entry.id, entry);
                }
                if (context.mounted) Navigator.pop(context, true);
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
        ],
      ),
    );
  }
}
