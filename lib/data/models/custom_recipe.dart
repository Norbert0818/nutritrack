import 'models.dart';

class CustomRecipeIngredient {
  final String name;
  final double grams;
  final NutritionValues per100g;
  final String? sourceNote;
  const CustomRecipeIngredient(
      this.name,
      this.grams,
      this.per100g, {
        this.sourceNote,
      });
  Map<String, dynamic> toJson() => {
    'name': name,
    'grams': grams,
    'per100g': nutritionJson(per100g),
    'source_note': sourceNote,
  };
  factory CustomRecipeIngredient.fromJson(Map<String, dynamic> json) =>
      CustomRecipeIngredient(
        json['name'] as String,
        (json['grams'] as num).toDouble(),
        NutritionValues.tryParse(json['per100g']) ??
            (throw const FormatException('Invalid ingredient nutrition')),
        sourceNote: json['source_note'] as String?,
      );
}

Map<String, dynamic> nutritionJson(NutritionValues nutrition) => {
  'kcal': nutrition.kcal,
  'protein': nutrition.protein,
  'carbs': nutrition.carbs,
  'fat': nutrition.fat,
};

class CustomRecipe {
  final String id, title, mealType, steps;
  final int servings;
  final double? yieldGrams;
  final List<CustomRecipeIngredient> ingredients;
  final NutritionValues? enteredTotal;
  const CustomRecipe({
    required this.id,
    required this.title,
    required this.mealType,
    this.steps = '',
    this.servings = 1,
    this.yieldGrams,
    this.ingredients = const [],
    this.enteredTotal,
  });
  NutritionValues get total =>
      enteredTotal ??
          ingredients.fold(
            NutritionValues.zero,
                (sum, item) => sum + item.per100g.scaled(item.grams / 100),
          );
  NutritionValues get perServing => total.scaled(1 / servings);
  NutritionValues? get per100g =>
      yieldGrams == null ? null : total.scaled(100 / yieldGrams!);
  NutritionValues forGrams(double grams) {
    if (yieldGrams == null || !grams.isFinite || grams <= 0)
      throw const FormatException('Finished weight required');
    return total.scaled(grams / yieldGrams!);
  }

  void validate() {
    if (!id.startsWith('custom_recipe_') ||
        title.trim().isEmpty ||
        title.length > 200 ||
        !['breakfast', 'lunch', 'snack', 'dinner'].contains(mealType) ||
        servings < 1 ||
        servings > 100 ||
        (yieldGrams != null &&
            (!yieldGrams!.isFinite ||
                yieldGrams! <= 0 ||
                yieldGrams! > 100000)) ||
        ingredients.length > 100 ||
        (enteredTotal == null && ingredients.isEmpty) ||
        steps.length > 10000)
      throw const FormatException('Invalid recipe');
    for (final item in ingredients) {
      if (item.name.trim().isEmpty ||
          item.name.length > 200 ||
          !item.grams.isFinite ||
          item.grams <= 0 ||
          item.grams > 100000 ||
          NutritionValues.tryParse(nutritionJson(item.per100g)) == null)
        throw const FormatException('Invalid ingredient');
    }
    if (NutritionValues.tryParse(nutritionJson(total)) == null ||
        total.kcal <= 0 ||
        total.kcal > 1000000)
      throw const FormatException('Invalid recipe nutrition');
  }

  Recipe get asRecipe {
    final name = LocalizedText(en: title, hu: title, ro: title);
    return Recipe(
      id: id,
      mealType: mealType,
      title: name,
      prepMinutes: 0,
      baseCalories: total.kcal.round(),
      baseProtein: total.protein,
      baseCarbs: total.carbs,
      baseFat: total.fat,
      customNutrition: total,
      yieldGrams: yieldGrams,
      servings: servings,
      tags: const ['custom_recipe'],
      ingredients: [
        for (final ingredient in ingredients)
          RecipeIngredient(
            name: LocalizedText(
              en: ingredient.name,
              hu: ingredient.name,
              ro: ingredient.name,
            ),
            grams: ingredient.grams,
            nutritionPer100g: ingredient.per100g,
            nutritionSource: ingredient.sourceNote ?? 'user_input',
            portionGroup: 'mixed',
            weightState: 'unspecified',
          ),
      ],
      steps: steps.trim().isEmpty
          ? []
          : [LocalizedText(en: steps, hu: steps, ro: steps)],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'meal_type': mealType,
    'steps': steps,
    'servings': servings,
    'yield_grams': yieldGrams,
    'ingredients': ingredients.map((item) => item.toJson()).toList(),
    'entered_total': enteredTotal == null ? null : nutritionJson(enteredTotal!),
  };
  factory CustomRecipe.fromJson(Map<String, dynamic> json) {
    final recipe = CustomRecipe(
      id: json['id'] as String,
      title: json['title'] as String,
      mealType: json['meal_type'] as String,
      steps: json['steps'] as String? ?? '',
      servings: json['servings'] as int? ?? 1,
      yieldGrams: (json['yield_grams'] as num?)?.toDouble(),
      ingredients: [
        for (final item in json['ingredients'] as List? ?? [])
          CustomRecipeIngredient.fromJson(Map<String, dynamic>.from(item)),
      ],
      enteredTotal: json['entered_total'] == null
          ? null
          : NutritionValues.tryParse(json['entered_total']) ??
          (throw const FormatException('Invalid recipe totals')),
    );
    recipe.validate();
    return recipe;
  }
}
