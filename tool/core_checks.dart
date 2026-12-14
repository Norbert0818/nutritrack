import 'dart:convert';
import 'dart:math';
import '../lib/core/utils/macro_calc.dart';
import '../lib/core/utils/nutrition_references.dart';
import '../lib/core/utils/portion_planner.dart';
import '../lib/core/utils/profile_targets.dart';
import '../lib/data/models/models.dart';

void require(bool condition, String reason) {
  if (!condition) throw StateError(reason);
}

bool near(num a, num b, [double tolerance = .001]) =>
    (a - b).abs() <= tolerance;
const label = LocalizedText(en: 'Fixture', hu: 'Teszt', ro: 'Test');
Recipe recipe(
    String id,
    String type,
    int kcal, {
      List<RecipeIngredient>? ingredients,
    }) => Recipe(
  id: id,
  mealType: type,
  title: label,
  prepMinutes: 10,
  baseCalories: kcal,
  baseProtein: kcal * .20 / 4,
  baseCarbs: kcal * .50 / 4,
  baseFat: kcal * .30 / 9,
  ingredients: ingredients ?? [const RecipeIngredient(name: label, grams: 100)],
  steps: const [label],
);
List<Recipe> recipes() => [
  recipe('b1', 'breakfast', 400),
  recipe('b2', 'breakfast', 400),
  recipe('l1', 'lunch', 600),
  recipe('l2', 'lunch', 600),
  recipe('s1', 'snack', 200),
  recipe('s2', 'snack', 200),
  recipe('d1', 'dinner', 500),
  recipe('d2', 'dinner', 500),
];
MacroTargets calculate({
  String gender = 'female',
  int age = 22,
  int height = 172,
  double weight = 69,
  double target = 60,
  double pace = -.5,
  String activity = 'moderate',
}) => MacroCalculator.calculate(
  heightCm: height,
  weightKg: weight,
  targetWeightKg: target,
  age: age,
  gender: gender,
  activityLevel: activity,
  paceKgPerWeek: pace,
  now: DateTime(2026, 12, 14),
);
void main() {
  var passed = 0;
  void check(String name, void Function() body) {
    body();
    passed++;
    print('PASS $name');
  }

  check(
    'Sex coefficients produce the published 166 kcal resting difference',
        () {
      final f = calculate(pace: 0), m = calculate(gender: 'male', pace: 0);
      require(
        near(m.restingKcal - f.restingKcal, 166),
        'Wrong sex coefficient',
      );
      require(
        near(m.maintenanceKcal - f.maintenanceKcal, 166 * 1.55),
        'Wrong activity application',
      );
    },
  );
  check('Smaller profiles are no longer forced to 120 g protein', () {
    require(calculate().protein < 120, 'Fixed protein floor still present');
  });
  check('Macro energy agrees with target across 120 adult profiles', () {
    for (final sex in ['female', 'male']) {
      for (final age in [18, 30, 50, 70, 90]) {
        for (final weight in [50.0, 70.0, 100.0]) {
          for (final activity in ['sedentary', 'moderate', 'active', 'light']) {
            final t = calculate(
              gender: sex,
              age: age,
              weight: weight,
              target: weight - 5,
              activity: activity,
            );
            require(
              (t.protein * 4 + t.carbs * 4 + t.fat * 9 - t.kcal).abs() <= 2,
              'Macro energy mismatch',
            );
            require(
              t.kcal >= (sex == 'female' ? 1200 : 1500),
              'Energy safeguard lost',
            );
            require(
              t.carbs >= 0 && t.protein >= 0 && t.fat >= 0,
              'Negative nutrients',
            );
          }
        }
      }
    }
  });
  check('Limited pace and goal date use the actual target', () {
    final t = calculate(
      age: 40,
      height: 165,
      weight: 60,
      target: 55,
      pace: -1,
      activity: 'sedentary',
    );
    require(
      t.isTooLow && t.effectivePaceKgPerWeek > -1,
      'Pace was not limited',
    );
    final expected = DateTime(
      2026,
      12,
      14,
    ).add(Duration(days: (-5 / t.effectivePaceKgPerWeek * 7).round()));
    require(t.estimatedGoalDate == expected, 'Date still uses requested pace');
  });
  check('Underweight weight-loss requests do not receive a deficit', () {
    final t = calculate(height: 180, weight: 50, target: 45);
    require(
      t.adjustments.contains('underweight_goal'),
      'Missing underweight guard',
    );
    require(t.kcal >= t.maintenanceKcal.round(), 'Underweight deficit');
    require(t.estimatedGoalDate == null, 'Unsafe target date advertised');
  });
  check('Non-finite inputs, minors and unknown sex are rejected', () {
    for (final fn in <void Function()>[
          () => calculate(weight: double.nan),
          () => calculate(age: 17),
          () => calculate(gender: 'unknown'),
          () => calculate(pace: .5),
    ]) {
      var rejected = false;
      try {
        fn();
      } on ArgumentError {
        rejected = true;
      }
      require(rejected, 'Invalid profile accepted');
    }
  });
  check('References distinguish life stage and total water from beverages', () {
    require(
      NutritionReferences.ironMg('female') == 16 &&
          NutritionReferences.ironMg('female', postmenopausal: true) == 11 &&
          NutritionReferences.ironMg('male') == 11,
      'Wrong iron references',
    );
    require(
      NutritionReferences.totalWaterMl('female') == 2000 &&
          NutritionReferences.totalWaterMl('male') == 2500,
      'Wrong total water',
    );
    require(
      ProfileTargets.drinkGoalMl(
        const UserProfile(gender: 'female', waterGoalMl: 2300),
      ) ==
          2300,
      'Manual beverage target ignored',
    );
  });
  check('Legacy profiles and daily logs still deserialize', () {
    final old = const UserProfile().toJson()
      ..remove('water_goal_ml')
      ..remove('postmenopausal');
    final p = UserProfile.fromJson(old);
    require(
      p.waterGoalMl == 0 && !p.postmenopausal,
      'Legacy profile migration failed',
    );
    final entry = DailyLogEntry.fromJson({
      'id': 'old',
      'log_date': '2026-12-14',
      'meal_slot': 'lunch',
      'recipe_id': 'l1',
      'title': 'Old',
      'scale_factor': 1.3,
      'calories': 780,
      'protein': 39,
      'carbs': 97.5,
      'fat': 26,
      'consumed': false,
    });
    require(near(entry.gramsForIngredient(0, 100), 130), 'Legacy portion lost');
  });
  check('Incomplete ingredient nutrition never silently becomes zero', () {
    require(
      NutritionValues.tryParse({'kcal': 100, 'protein': 10}) == null,
      'Incomplete data accepted',
    );
    require(
      NutritionValues.tryParse({
        'kcal': -1,
        'protein': 1,
        'carbs': 1,
        'fat': 1,
      }) ==
          null,
      'Negative data accepted',
    );
  });
  check('Legacy recipe portion preview and persisted grams agree', () {
    final r = recipe('l', 'lunch', 600);
    final portion = PortionPlanner.forProfile(
      r,
      const UserProfile(targetKcal: 2100),
    );
    final log = portion.toLog(
      id: '1',
      date: '2026-12-14',
      slot: 'lunch',
      lang: 'hu',
    );
    final restored = DailyLogEntry.fromJson(
      jsonDecode(jsonEncode(log.toJson())) as Map<String, dynamic>,
    );
    require(
      near(portion.gramsForIngredient(0), restored.gramsForIngredient(0, 100)),
      'Serving factor changed',
    );
    require(
      restored.calories == portion.nutrition.kcal.round(),
      'Calories differ',
    );
  });
  check(
    'Documented ingredients are optimized and recomputed from actual grams',
        () {
      final r = recipe(
        'verified',
        'lunch',
        999,
        ingredients: const [
          RecipeIngredient(
            name: label,
            grams: 150,
            portionGroup: 'protein',
            nutritionPer100g: NutritionValues(150, 30, 0, 3.33),
            nutritionSource: 'synthetic test fixture',
          ),
          RecipeIngredient(
            name: label,
            grams: 80,
            portionGroup: 'carbs',
            nutritionPer100g: NutritionValues(350, 7, 78, 1.1),
            nutritionSource: 'synthetic test fixture',
          ),
          RecipeIngredient(
            name: label,
            grams: 200,
            portionGroup: 'vegetable',
            nutritionPer100g: NutritionValues(30, 2, 4, .4),
            nutritionSource: 'synthetic test fixture',
          ),
          RecipeIngredient(
            name: label,
            grams: 3,
            portionGroup: 'fixed',
            nutritionPer100g: NutritionValues.zero,
            nutritionSource: 'synthetic test fixture',
          ),
        ],
      );
      final portion = PortionPlanner.fit(
        r,
        const NutritionValues(500, 35, 60, 12),
      );
      require(portion.ingredientGrams != null, 'Ingredient mode unused');
      require(
        portion.gramsForIngredient(2) >= 200 &&
            near(portion.gramsForIngredient(3), 3),
        'Vegetables or seasoning incorrectly scaled',
      );
      var expected = NutritionValues.zero;
      for (var i = 0; i < r.ingredients.length; i++) {
        expected =
            expected +
                r.ingredients[i].nutritionPer100g!.scaled(
                  portion.gramsForIngredient(i) / 100,
                );
      }
      require(
        near(expected.kcal, portion.nutrition.kcal) &&
            near(expected.protein, portion.nutrition.protein),
        'Nutrition did not follow grams',
      );
      final saved = portion.toLog(
        id: 'v',
        date: '2026-12-14',
        slot: 'lunch',
        lang: 'hu',
      );
      final roundtrip = DailyLogEntry.fromJson(saved.toJson());
      require(
        near(
          roundtrip.gramsForIngredient(0, 150),
          portion.gramsForIngredient(0),
        ),
        'Ingredient grams not persisted',
      );
    },
  );
  check('Three, four and five meals use the chosen schedule', () {
    for (final count in [3, 4, 5]) {
      final result = MealPlanner.generate(
        recipes: recipes(),
        profile: UserProfile(
          mealsPerDay: count,
          targetKcal: 2000,
          targetProtein: 100,
          targetCarbs: 250,
          targetFat: 67,
        ),
        favorites: {},
        excluded: {},
        retained: [],
        recentRecipeIds: {},
        random: Random(4),
      );
      require(result.meals.length == count, 'Wrong number of meals');
      require(
        result.meals.map((m) => m.slot).toSet().length == count,
        'Duplicate meal slot',
      );
      final total = result.meals.fold<double>(
        0,
            (sum, m) => sum + m.portion.nutrition.kcal,
      );
      require(near(total, 2000, 2), 'Energy not distributed across schedule');
    }
  });
  check('Recorded extras and eaten meals reduce the remaining budget', () {
    const eaten = DailyLogEntry(
      id: 'eaten',
      logDate: '2026-12-14',
      mealSlot: 'lunch',
      title: 'Eaten lunch',
      calories: 600,
      protein: 30,
      carbs: 75,
      fat: 20,
      consumed: true,
    );
    const extra = DailyLogEntry(
      id: 'extra',
      logDate: '2026-12-14',
      mealSlot: 'extra',
      title: 'Extra',
      calories: 200,
      protein: 10,
      carbs: 25,
      fat: 6.7,
    );
    final result = MealPlanner.generate(
      recipes: recipes(),
      profile: const UserProfile(
        targetKcal: 2000,
        targetProtein: 100,
        targetCarbs: 250,
        targetFat: 67,
      ),
      favorites: {},
      excluded: {},
      retained: [eaten, extra],
      recentRecipeIds: {},
      random: Random(4),
    );
    require(
      result.meals.every((m) => m.slot != 'lunch'),
      'Eaten lunch overwritten',
    );
    final total =
        800 +
            result.meals.fold<double>(
              0,
                  (sum, m) => sum + m.portion.nutrition.kcal,
            );
    require(near(total, 2000, 2), 'Extras not deducted from energy');
  });
  check('Exclusions and unavailable slots are reported', () {
    final all = recipes();
    final result = MealPlanner.generate(
      recipes: all,
      profile: const UserProfile(),
      favorites: {},
      excluded: all.map((r) => r.id).toSet(),
      retained: [],
      recentRecipeIds: {},
      random: Random(1),
    );
    require(
      result.meals.isEmpty &&
          result.issues.any((s) => s.startsWith('missing_slot:')),
      'No-candidate condition hidden',
    );
  });
  check('Replacing a planned meal with custom food clears its recipe', () {
    const e = DailyLogEntry(
      id: 'r',
      logDate: '2026-12-14',
      mealSlot: 'lunch',
      recipeId: 'old',
      title: 'Recipe',
      calories: 500,
      protein: 25,
      carbs: 60,
      fat: 18,
      ingredientGrams: [150],
    );
    final custom = e.copyWith(source: 'custom', title: 'Different food');
    require(
      custom.recipeId == null && custom.ingredientGrams == null,
      'Old shopping ingredients remained attached',
    );
  });
  print('$passed/$passed core checks passed.');
}
