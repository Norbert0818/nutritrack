import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/l10n/app_strings.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/models.dart';

class RecipesScreen extends ConsumerStatefulWidget {
  const RecipesScreen({super.key});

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
      appBar: AppBar(title: Text(AppStrings.t(lang, 'tab_recipes'))),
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
                for (final slot in ['all', 'breakfast', 'lunch', 'snack', 'dinner'])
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
                    final isFav = prefs.favorites.contains(r.id);
                    final isExcl = prefs.excluded.contains(r.id);

                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        onTap: () => _showRecipeDetails(context, r, profile),
                        title: Text(
                          r.title.of(lang),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            decoration:
                            isExcl ? TextDecoration.lineThrough : null,
                            color: isExcl ? Colors.grey : null,
                          ),
                        ),
                        subtitle: Text(
                          '${AppStrings.t(lang, r.mealType)} • ${r.prepMinutes}m • '
                              '${r.baseCalories} kcal | ${r.baseProtein.round()}g P',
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

    // Scale portion to ~1/4 of daily target kcal (or ~1/5 for snack)
    final slotShare = recipe.mealType == 'snack' ? 0.16 : 0.28;
    final targetSlotKcal = profile.targetKcal * slotShare;
    final scale = (targetSlotKcal / recipe.baseCalories.clamp(1, 9999))
        .clamp(0.6, 2.2);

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
              '${recipe.prepMinutes} min • Base: ${recipe.baseCalories} kcal • '
                  'P: ${recipe.baseProtein.round()}g | C: ${recipe.baseCarbs.round()}g | F: ${recipe.baseFat.round()}g',
              style: TextStyle(color: Colors.grey.shade400),
            ),
            const Divider(height: 24),
            const Text(
              'Ingredients',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...recipe.ingredients.map(
                  (ing) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text('• ${ing.name.of(lang)}')),
                    Text(
                      '${ing.grams.round()} g  [${ing.store.toUpperCase()}]',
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
              onPressed: () {
                ref.read(dailyLogsProvider.notifier).addEntry(
                  DailyLogEntry(
                    id: const Uuid().v4(),
                    logDate: selectedDate,
                    mealSlot: recipe.mealType,
                    source: 'plan',
                    recipeId: recipe.id,
                    title: recipe.title.of(lang),
                    scaleFactor: double.parse(scale.toStringAsFixed(2)),
                    calories: (recipe.baseCalories * scale).round(),
                    protein: double.parse(
                      (recipe.baseProtein * scale).toStringAsFixed(1),
                    ),
                    carbs: double.parse(
                      (recipe.baseCarbs * scale).toStringAsFixed(1),
                    ),
                    fat: double.parse(
                      (recipe.baseFat * scale).toStringAsFixed(1),
                    ),
                    consumed: false,
                  ),
                );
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