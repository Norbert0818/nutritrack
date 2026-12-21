import 'dart:math' as math;

import '../../data/models/models.dart';

class MealSlot {
  final String key;
  final String recipeType;
  final double share;
  const MealSlot(this.key, this.recipeType, this.share);
}

class MealSchedule {
  static List<MealSlot> slots(int meals) => switch (meals) {
    3 => const [
      MealSlot('breakfast', 'breakfast', .25),
      MealSlot('lunch', 'lunch', .40),
      MealSlot('dinner', 'dinner', .35),
    ],
    5 => const [
      MealSlot('breakfast', 'breakfast', .22),
      MealSlot('morning_snack', 'snack', .08),
      MealSlot('lunch', 'lunch', .32),
      MealSlot('snack', 'snack', .08),
      MealSlot('dinner', 'dinner', .30),
    ],
    _ => const [
      MealSlot('breakfast', 'breakfast', .25),
      MealSlot('lunch', 'lunch', .35),
      MealSlot('snack', 'snack', .10),
      MealSlot('dinner', 'dinner', .30),
    ],
  };
  static double shareFor(String slot, int meals) {
    for (final item in slots(meals)) {
      if (item.key == slot) return item.share;
    }
    return slot == 'snack' || slot == 'morning_snack' ? .10 : .30;
  }
}

class RecipePortion {
  final Recipe recipe;
  final double scaleFactor;
  final List<double>? ingredientGrams;
  final NutritionValues nutrition;
  const RecipePortion(
      this.recipe,
      this.scaleFactor,
      this.ingredientGrams,
      this.nutrition,
      );
  double gramsForIngredient(int index) =>
      ingredientGrams?[index] ?? recipe.ingredients[index].grams * scaleFactor;
  DailyLogEntry toLog({
    required String id,
    required String date,
    required String slot,
    required String lang,
    bool consumed = false,
  }) => DailyLogEntry(
    id: id,
    logDate: date,
    mealSlot: slot,
    source: 'plan',
    recipeId: recipe.id,
    title: recipe.title.of(lang),
    scaleFactor: scaleFactor,
    ingredientGrams: ingredientGrams,
    calories: nutrition.kcal.round(),
    protein: _oneDecimal(nutrition.protein),
    carbs: _oneDecimal(nutrition.carbs),
    fat: _oneDecimal(nutrition.fat),
    consumed: consumed,
  );
  static double _oneDecimal(double value) => (value * 10).round() / 10;
}

class PortionPlanner {
  static const minRecipeScale = .4;
  static const maxRecipeScale = 2.5;
  static double _precise(double value) => (value * 1000000).round() / 1000000;
  static double score(NutritionValues actual, NutritionValues target) {
    double error(double actual, double wanted, double denominator) => math
        .pow((actual - wanted) / math.max(wanted, denominator), 2)
        .toDouble();
    return 3 * error(actual.kcal, target.kcal, 100) +
        error(actual.protein, target.protein, 10) +
        .45 * error(actual.carbs, target.carbs, 15) +
        .45 * error(actual.fat, target.fat, 8);
  }

  static RecipePortion fit(Recipe recipe, NutritionValues target) {
    final base = recipe.nutrition;
    if (!base.kcal.isFinite || base.kcal <= 0 || target.kcal <= 0) {
      throw ArgumentError('Recipe and meal target must have positive energy.');
    }
    final actualValues = [base.kcal, base.protein, base.carbs, base.fat];
    final wantedValues = [
      target.kcal,
      target.protein,
      target.carbs,
      target.fat,
    ];
    const weights = [3.0, 1.0, .45, .45];
    const floors = [100.0, 10.0, 15.0, 8.0];
    double numerator = 0, denominator = 0;
    for (var i = 0; i < actualValues.length; i++) {
      final weight =
          weights[i] / math.pow(math.max(wantedValues[i], floors[i]), 2);
      numerator += weight * actualValues[i] * wantedValues[i];
      denominator += weight * actualValues[i] * actualValues[i];
    }
    final scale = _precise(
      (numerator / denominator)
          .clamp(
        minRecipeScale /
            (recipe.customNutrition == null ? 1 : recipe.servings),
        maxRecipeScale /
            (recipe.customNutrition == null ? 1 : recipe.servings),
      )
          .toDouble(),
    );
    // Legacy datasets contain only whole-recipe nutrition. Preserve that
    // evidence; never infer ingredient nutrient values from names or AI.
    if (!recipe.hasIngredientNutrition || recipe.customNutrition != null) {
      return RecipePortion(recipe, scale, null, base.scaled(scale));
    }
    final groups = recipe.ingredients.map((ing) => ing.portionGroup).toSet();
    final factors = <String, double>{};
    (double, double) bounds(String group) => switch (group) {
      'fixed' => (1, 1),
      'vegetable' => (1, 2),
      'protein' => (.5, 2.5),
      'carbs' => (.3, 3),
      'fat' => (.3, 2),
      _ => (.4, 2.5),
    };
    for (final group in groups) {
      final (low, high) = bounds(group);
      factors[group] = scale.clamp(low, high).toDouble();
    }
    NutritionValues sum() => recipe.ingredients.fold(
      NutritionValues.zero,
          (total, ing) =>
      total +
          ing.nutritionPer100g!.scaled(
            ing.grams * factors[ing.portionGroup]! / 100,
          ),
    );
    var best = score(sum(), target);
    var step = .35;
    for (var pass = 0; pass < 15; pass++) {
      var improved = false;
      for (final group in groups) {
        final (low, high) = bounds(group);
        var selected = factors[group]!;
        final original = selected;
        for (final direction in [-1, 1]) {
          factors[group] = (original + step * direction)
              .clamp(low, high)
              .toDouble();
          final trial = score(sum(), target);
          if (trial + 1e-10 < best) {
            best = trial;
            selected = factors[group]!;
            improved = true;
          }
        }
        factors[group] = selected;
      }
      if (!improved || pass % 3 == 2) step *= .5;
    }
    final grams = recipe.ingredients
        .map((ing) => _precise(ing.grams * factors[ing.portionGroup]!))
        .toList();
    var nutrition = NutritionValues.zero;
    for (var i = 0; i < grams.length; i++) {
      nutrition =
          nutrition +
              recipe.ingredients[i].nutritionPer100g!.scaled(grams[i] / 100);
    }
    return RecipePortion(
      recipe,
      _precise(nutrition.kcal / base.kcal),
      List.unmodifiable(grams),
      nutrition,
    );
  }

  static RecipePortion forProfile(
      Recipe recipe,
      UserProfile profile, {
        String? slot,
      }) {
    final share = MealSchedule.shareFor(
      slot ?? recipe.mealType,
      profile.mealsPerDay,
    );
    return fit(
      recipe,
      NutritionValues(
        profile.targetKcal * share,
        profile.targetProtein * share,
        profile.targetCarbs * share,
        profile.targetFat * share,
      ),
    );
  }
}

class PlannedMeal {
  final String slot;
  final RecipePortion portion;
  const PlannedMeal(this.slot, this.portion);
}

class MealPlanResult {
  final List<PlannedMeal> meals;
  final List<String> issues;
  const MealPlanResult(this.meals, this.issues);
}

class MealPlanner {
  static MealPlanResult generate({
    required List<Recipe> recipes,
    required UserProfile profile,
    required Set<String> favorites,
    required Set<String> excluded,
    required List<DailyLogEntry> retained,
    required Set<String> recentRecipeIds,
    required math.Random random,
    double Function(RecipePortion, List<PlannedMeal>)? offerPreference,
    bool Function(Recipe)? hasOffer,
  }) {
    final target = NutritionValues(
      profile.targetKcal.toDouble(),
      profile.targetProtein.toDouble(),
      profile.targetCarbs.toDouble(),
      profile.targetFat.toDouble(),
    );
    final booked = retained.fold<NutritionValues>(
      NutritionValues.zero,
          (sum, e) =>
      sum +
          NutritionValues(e.calories.toDouble(), e.protein, e.carbs, e.fat),
    );
    final remainingKcal = target.kcal - booked.kcal;
    if (remainingKcal <= 0)
      return const MealPlanResult([], ['budget_exhausted']);
    final remaining = NutritionValues(
      remainingKcal,
      math.max(0, target.protein - booked.protein),
      math.max(0, target.carbs - booked.carbs),
      math.max(0, target.fat - booked.fat),
    );
    final occupied = retained.map((e) => e.mealSlot).toSet();
    final slots = MealSchedule.slots(
      profile.mealsPerDay,
    ).where((slot) => !occupied.contains(slot.key)).toList();
    if (slots.isEmpty) return const MealPlanResult([], []);
    final issues = <String>[];
    final pools = <String, List<Recipe>>{};
    bool usable(Recipe r) {
      final n = r.nutrition;
      return !excluded.contains(r.id) &&
          n.kcal.isFinite &&
          n.kcal > 0 &&
          [n.protein, n.carbs, n.fat].every((v) => v.isFinite && v >= 0);
    }

    for (final slot in slots) {
      final pool = recipes
          .where((r) => r.mealType == slot.recipeType && usable(r))
          .toList();
      if (pool.isEmpty) issues.add('missing_slot:${slot.key}');
      pools[slot.key] = pool;
    }
    final usableSlots = slots
        .where((slot) => pools[slot.key]!.isNotEmpty)
        .toList();
    if (usableSlots.isEmpty) return MealPlanResult([], issues);
    final totalShare = usableSlots.fold<double>(
      0,
          (sum, slot) => sum + slot.share,
    );
    List<PlannedMeal> bestDay = [];
    var bestScore = double.infinity;
    for (var attempt = 0; attempt < 6; attempt++) {
      final day = <PlannedMeal>[];
      final used = <String>{
        ...retained.map((e) => e.recipeId).whereType<String>(),
      };
      var dayPreference = 0.0;
      for (final slot in usableSlots) {
        final fullPool = pools[slot.key]!;
        var pool = fullPool
            .where(
              (r) => !used.contains(r.id) && !recentRecipeIds.contains(r.id),
        )
            .toList();
        if (pool.isEmpty)
          pool = fullPool.where((r) => !used.contains(r.id)).toList();
        if (pool.isEmpty) pool = List.of(fullPool);
        pool.shuffle(random);
        final slotTarget = remaining.scaled(slot.share / totalShare);
        RecipePortion? chosen;
        var chosenScore = double.infinity;
        final candidates =
        <String, Recipe>{
          for (final recipe in pool.take(16)) recipe.id: recipe,
          if (hasOffer != null)
            for (final recipe in pool.where(hasOffer).take(16))
              recipe.id: recipe,
        }.values
            .map((recipe) => PortionPlanner.fit(recipe, slotTarget))
            .toList();
        final nutritionBest = candidates
            .map(
              (portion) => PortionPlanner.score(portion.nutrition, slotTarget),
        )
            .reduce(math.min);
        for (final portion in candidates) {
          final recipe = portion.recipe;
          final nutritionScore = PortionPlanner.score(
            portion.nutrition,
            slotTarget,
          );
          // Price choices must remain close to the best available nutrition fit.
          if (offerPreference != null && nutritionScore > nutritionBest + .025)
            continue;
          final candidateScore = offerPreference == null
              ? nutritionScore - (favorites.contains(recipe.id) ? .035 : 0)
              : offerPreference(portion, day) +
              nutritionScore * .01 -
              (favorites.contains(recipe.id) ? .002 : 0);
          if (candidateScore < chosenScore) {
            chosen = portion;
            chosenScore = candidateScore;
          }
        }
        day.add(PlannedMeal(slot.key, chosen!));
        used.add(chosen.recipe.id);
        if (favorites.contains(chosen.recipe.id)) dayPreference -= .005;
      }
      final nutrition = day.fold<NutritionValues>(
        NutritionValues.zero,
            (sum, meal) => sum + meal.portion.nutrition,
      );
      final dayScore =
          PortionPlanner.score(nutrition, remaining) + dayPreference;
      if (dayScore < bestScore) {
        bestScore = dayScore;
        bestDay = day;
      }
    }
    // Refine actual portions against the residual of the whole day. Whole-
    // recipe nutrition keeps its fixed ratios; ingredient adjustments require
    // documented per-100g values, as in fit(). Retained meals never change.
    NutritionValues sumDay(List<PlannedMeal> day) => day.fold(
      NutritionValues.zero,
          (sum, meal) => sum + meal.portion.nutrition,
    );
    for (var pass = 0; pass < 4; pass++) {
      var improved = false;
      for (var i = 0; i < bestDay.length; i++) {
        final others = sumDay([
          for (var j = 0; j < bestDay.length; j++)
            if (i != j) bestDay[j],
        ]);
        final residual = NutritionValues(
          math.max(1, remaining.kcal - others.kcal),
          math.max(0, remaining.protein - others.protein),
          math.max(0, remaining.carbs - others.carbs),
          math.max(0, remaining.fat - others.fat),
        );
        final fitted = PortionPlanner.fit(bestDay[i].portion.recipe, residual);
        final before = PortionPlanner.score(sumDay(bestDay), remaining);
        if (PortionPlanner.score(others + fitted.nutrition, remaining) + 1e-8 <
            before) {
          bestDay[i] = PlannedMeal(bestDay[i].slot, fitted);
          improved = true;
        }
      }
      if (!improved) break;
    }
    final actual = sumDay(bestDay);
    final plannedKcal = bestDay.fold<double>(
      0,
          (sum, meal) => sum + meal.portion.nutrition.kcal,
    );
    if ((plannedKcal - remainingKcal).abs() >
        math.max(50, remainingKcal * .08)) {
      issues.add('portion_limits');
    }
    if ([
      (actual.protein, remaining.protein),
      (actual.carbs, remaining.carbs),
      (actual.fat, remaining.fat),
    ].any((v) => (v.$1 - v.$2).abs() > math.max(5, v.$2 * .10))) {
      issues.add('macro_limits');
    }
    return MealPlanResult(bestDay, List.unmodifiable(issues));
  }
}
