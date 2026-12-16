import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/utils/portion_planner.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/models.dart';
import '../../core/l10n/account_strings.dart';
import 'custom_recipes_screen.dart';

class RecipesScreen extends ConsumerStatefulWidget {
  final bool embedded;
  const RecipesScreen({super.key, this.embedded = false});

  @override
  ConsumerState<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends ConsumerState<RecipesScreen> {
  String _query = '';
  String _mealFilter = 'all';
  bool _favoritesOnly = false;
  bool _quickOnly = false;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final prefs = ref.watch(foodPrefsProvider);
    final recipesAsync = ref.watch(recipesProvider);
    final lang = profile.lang;

    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(
        title: Text(AppStrings.t(lang, 'tab_recipes')),
        actions: [
          IconButton(
            tooltip: accountText(
              lang,
              'My recipes',
              'Saját receptek',
              'Rețetele mele',
            ),
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const CustomRecipesScreen(),
              ),
            ),
          ),
          IconButton(
            tooltip: accountText(
              lang,
              'New recipe',
              'Új recept',
              'Rețetă nouă',
            ),
            icon: const Icon(Icons.add),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const CustomRecipeForm(),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v.toLowerCase()),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: AppStrings.t(lang, 'search_recipes'),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                isDense: true,
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final slot in [
                  'all',
                  'breakfast',
                  'lunch',
                  'snack',
                  'dinner',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        slot == 'all' ? 'All' : AppStrings.t(lang, slot),
                      ),
                      selected: _mealFilter == slot,
                      onSelected: (_) => setState(() => _mealFilter = slot),
                    ),
                  ),
                FilterChip(
                  label: Text(AppStrings.t(lang, 'favorites_only')),
                  selected: _favoritesOnly,
                  onSelected: (v) => setState(() => _favoritesOnly = v),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: Text(AppStrings.t(lang, 'quick_only')),
                  selected: _quickOnly,
                  onSelected: (v) => setState(() => _quickOnly = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: recipesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (recipes) {
                final filtered = recipes.where((r) {
                  if (_mealFilter != 'all' && r.mealType != _mealFilter) {
                    return false;
                  }
                  if (_favoritesOnly && !prefs.favorites.contains(r.id)) {
                    return false;
                  }
                  if (_quickOnly && r.prepMinutes > 15) return false;
                  if (_query.isNotEmpty &&
                      !r.title.of(lang).toLowerCase().contains(_query)) {
                    return false;
                  }
                  return true;
                }).toList();

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final r = filtered[index];
                    final portion = r.customNutrition == null
                        ? PortionPlanner.forProfile(r, profile)
                        : RecipePortion(
                      r,
                      1 / r.servings,
                      null,
                      r.nutrition.scaled(1 / r.servings),
                    );
                    final isFav = prefs.favorites.contains(r.id);
                    final isExcl = prefs.excluded.contains(r.id);

                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        onTap: () {
                          if (r.customNutrition != null) {
                            final own = ref
                                .read(customRecipesProvider)
                                .firstWhere((recipe) => recipe.id == r.id);
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    CustomRecipeDetails(recipe: own),
                              ),
                            );
                          } else {
                            _showRecipeDetails(context, r, profile);
                          }
                        },
                        title: Text(
                          r.title.of(lang),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            decoration: isExcl
                                ? TextDecoration.lineThrough
                                : null,
                            color: isExcl ? Colors.grey : null,
                          ),
                        ),
                        subtitle: Text(
                          '${AppStrings.t(lang, r.mealType)} • ${r.prepMinutes}m • '
                              '${portion.nutrition.kcal.round()} kcal | ${portion.nutrition.protein.round()}g P',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(
                                isFav ? Icons.star : Icons.star_border,
                                color: isFav ? Colors.amber : null,
                              ),
                              onPressed: () => ref
                                  .read(foodPrefsProvider.notifier)
                                  .toggleFavorite(r.id),
                            ),
                            IconButton(
                              icon: Icon(
                                isExcl ? Icons.restore : Icons.block,
                                color: isExcl ? Colors.green : Colors.redAccent,
                              ),
                              onPressed: () => ref
                                  .read(foodPrefsProvider.notifier)
                                  .toggleExcluded(r.id),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showRecipeDetails(
      BuildContext context,
      Recipe recipe,
      UserProfile profile,
      ) {
    final lang = profile.lang;
    final selectedDate = ref.read(selectedDateProvider);

    final existing = ref.read(dailyLogsProvider);
    final slot =
    recipe.mealType == 'snack' &&
        profile.mealsPerDay == 5 &&
        !existing.any((entry) => entry.mealSlot == 'morning_snack')
        ? 'morning_snack'
        : recipe.mealType;
    final portion = PortionPlanner.forProfile(recipe, profile, slot: slot);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.94,
        builder: (_, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              recipe.title.of(lang),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              '${recipe.prepMinutes} min • ${portion.nutrition.kcal.round()} kcal • '
                  'P: ${portion.nutrition.protein.round()}g | C: ${portion.nutrition.carbs.round()}g | F: ${portion.nutrition.fat.round()}g',
              style: TextStyle(color: Colors.grey.shade400),
            ),
            const SizedBox(height: 6),
            Text(
              AppStrings.t(
                lang,
                recipe.hasIngredientNutrition
                    ? 'ingredient_nutrition_mode'
                    : 'recipe_nutrition_mode',
              ),
            ),
            const Divider(height: 24),
            Text(
              AppStrings.t(lang, 'your_ingredients'),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...recipe.ingredients.asMap().entries.map(
                  (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text('• ${item.value.displayName(lang)}')),
                    Text(
                      '${portion.gramsForIngredient(item.key).round()} g  [${item.value.store.toUpperCase()}]',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 24),
            const Text(
              'Steps',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...recipe.steps.asMap().entries.map(
                  (e) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('${e.key + 1}. ${e.value.of(lang)}'),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () async {
                await ref
                    .read(dailyLogsProvider.notifier)
                    .addEntry(
                  portion.toLog(
                    id: const Uuid().v4(),
                    date: selectedDate,
                    slot: slot,
                    lang: lang,
                  ),
                );
                if (!ctx.mounted || !context.mounted) return;
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '${AppStrings.t(lang, 'add_to_plan')} ($selectedDate)',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.add_task),
              label: Text(
                '${AppStrings.t(lang, 'add_to_plan')} ($selectedDate)',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
