class NutritionValues {
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;
  const NutritionValues(this.kcal, this.protein, this.carbs, this.fat);
  static const zero = NutritionValues(0, 0, 0, 0);
  NutritionValues scaled(double factor) => NutritionValues(
    kcal * factor,
    protein * factor,
    carbs * factor,
    fat * factor,
  );
  NutritionValues operator +(NutritionValues other) => NutritionValues(
    kcal + other.kcal,
    protein + other.protein,
    carbs + other.carbs,
    fat + other.fat,
  );
  static NutritionValues? tryParse(dynamic value) {
    if (value is! Map) return null;
    final values = [
      'kcal',
      'protein',
      'carbs',
      'fat',
    ].map((key) => value[key]).toList();
    if (values.any((v) => v is! num || !v.isFinite || v < 0)) return null;
    return NutritionValues(
      (values[0] as num).toDouble(),
      (values[1] as num).toDouble(),
      (values[2] as num).toDouble(),
      (values[3] as num).toDouble(),
    );
  }
}

class LocalizedText {
  final String en;
  final String hu;
  final String ro;

  const LocalizedText({required this.en, required this.hu, required this.ro});

  String of(String lang) {
    switch (lang) {
      case 'hu':
        return hu;
      case 'ro':
        return ro;
      default:
        return en;
    }
  }

  factory LocalizedText.fromJson(Map<String, dynamic> json) => LocalizedText(
    en: json['en'] as String? ?? '',
    hu: json['hu'] as String? ?? '',
    ro: json['ro'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {'en': en, 'hu': hu, 'ro': ro};
}

class RecipeIngredient {
  final LocalizedText name;
  final double grams;
  final String store;
  final NutritionValues? nutritionPer100g;
  final String? nutritionSource;
  final String portionGroup;
  final String weightState;

  const RecipeIngredient({
    required this.name,
    required this.grams,
    this.store = 'any',
    this.nutritionPer100g,
    this.nutritionSource,
    this.portionGroup = 'mixed',
    this.weightState = 'unspecified',
  });

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) =>
      RecipeIngredient(
        name: LocalizedText.fromJson(Map<String, dynamic>.from(json['name'])),
        grams: (json['grams'] as num).toDouble(),
        store: json['store'] as String? ?? 'any',
        nutritionPer100g: NutritionValues.tryParse(json['nutritionPer100g']),
        nutritionSource: json['nutritionSource'] as String?,
        portionGroup: json['portionGroup'] as String? ?? 'mixed',
        weightState: json['weightState'] as String? ?? 'unspecified',
      );

  String displayName(String lang) {
    final state = switch (weightState) {
      'raw' =>
      lang == 'hu'
          ? 'nyers'
          : lang == 'ro'
          ? 'crud'
          : 'raw',
      'cooked' =>
      lang == 'hu'
          ? 'főtt/sült'
          : lang == 'ro'
          ? 'gătit'
          : 'cooked',
      'as_sold' =>
      lang == 'hu'
          ? 'csomagolás szerint'
          : lang == 'ro'
          ? 'ca atare'
          : 'as sold',
      _ => '',
    };
    return state.isEmpty ? name.of(lang) : '${name.of(lang)} ($state)';
  }

  bool get hasDocumentedNutrition =>
      nutritionPer100g != null &&
          (nutritionSource?.trim().isNotEmpty ?? false) &&
          grams.isFinite &&
          grams >= 0;
}

class Recipe {
  final String id;
  final String mealType;
  final LocalizedText title;
  final int prepMinutes;
  final int baseCalories;
  final double baseProtein;
  final double baseCarbs;
  final double baseFat;
  final List<RecipeIngredient> ingredients;
  final List<LocalizedText> steps;
  final List<String> tags;
  final NutritionValues? customNutrition;
  final double? yieldGrams;
  final int servings;

  bool get hasIngredientNutrition =>
      ingredients.isNotEmpty &&
          ingredients.every((ingredient) => ingredient.hasDocumentedNutrition);

  NutritionValues get nutrition =>
      customNutrition ??
          (hasIngredientNutrition
              ? ingredients.fold<NutritionValues>(
            NutritionValues.zero,
                (sum, ing) => sum + ing.nutritionPer100g!.scaled(ing.grams / 100),
          )
              : NutritionValues(
            baseCalories.toDouble(),
            baseProtein,
            baseCarbs,
            baseFat,
          ));

  const Recipe({
    required this.id,
    required this.mealType,
    required this.title,
    required this.prepMinutes,
    required this.baseCalories,
    required this.baseProtein,
    required this.baseCarbs,
    required this.baseFat,
    required this.ingredients,
    required this.steps,
    this.tags = const [],
    this.customNutrition,
    this.yieldGrams,
    this.servings = 1,
  });

  factory Recipe.fromJson(Map<String, dynamic> json) => Recipe(
    id: json['id'] as String,
    mealType: json['mealType'] as String,
    title: LocalizedText.fromJson(Map<String, dynamic>.from(json['title'])),
    prepMinutes: json['prepMinutes'] as int,
    baseCalories: json['baseCalories'] as int,
    baseProtein: (json['baseProtein'] as num).toDouble(),
    baseCarbs: (json['baseCarbs'] as num).toDouble(),
    baseFat: (json['baseFat'] as num).toDouble(),
    ingredients: (json['ingredients'] as List)
        .map((e) => RecipeIngredient.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    steps: (json['steps'] as List)
        .map((e) => LocalizedText.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    tags: List<String>.from(json['tags'] ?? const []),
  );
}

class UserProfile {
  final String lang;
  final int heightCm;
  final double weightKg;
  final double? targetWeightKg;
  final int age;
  final String gender;
  final String activityLevel;
  final String goal;
  final double paceKgPerWeek;
  final int targetKcal;
  final int targetProtein;
  final int targetCarbs;
  final int targetFat;
  final int mealsPerDay;
  final bool postmenopausal;

  /// Zero selects an editable app estimate of beverages, not total EFSA water.
  final int waterGoalMl;

  /// Null means unknown: use Mifflin–St Jeor rather than guessing body fat.
  final double? bodyFatPercent;
  final String macroStyle;
  final double proteinPerKg;
  final String? requestedGoalDate;
  final double? requestedGoalPace;
  final int? manualProtein, manualCarbs, manualFat;
  final bool useManualTargets;
  bool get hasManualTargets =>
      manualProtein != null && manualCarbs != null && manualFat != null;

  const UserProfile({
    this.lang = 'hu',
    this.heightCm = 170,
    this.weightKg = 70.0,
    this.targetWeightKg,
    this.age = 30,
    this.gender = 'male',
    this.activityLevel = 'light',
    this.goal = 'maintain',
    this.paceKgPerWeek = 0,
    this.targetKcal = 2000,
    this.targetProtein = 100,
    this.targetCarbs = 250,
    this.targetFat = 67,
    this.mealsPerDay = 4,
    this.postmenopausal = false,
    this.waterGoalMl = 0,
    this.bodyFatPercent,
    this.macroStyle = 'protein_focus',
    this.proteinPerKg = 1.6,
    this.requestedGoalDate,
    this.requestedGoalPace,
    this.manualProtein,
    this.manualCarbs,
    this.manualFat,
    this.useManualTargets = false,
  });

  UserProfile copyWith({
    String? lang,
    int? heightCm,
    double? weightKg,
    double? targetWeightKg,
    bool clearTargetWeight = false,
    int? age,
    String? gender,
    String? activityLevel,
    String? goal,
    double? paceKgPerWeek,
    int? targetKcal,
    int? targetProtein,
    int? targetCarbs,
    int? targetFat,
    int? mealsPerDay,
    bool? postmenopausal,
    int? waterGoalMl,
    double? bodyFatPercent,
    bool clearBodyFat = false,
    String? macroStyle,
    double? proteinPerKg,
    String? requestedGoalDate,
    double? requestedGoalPace,
    bool clearGoalSchedule = false,
    int? manualProtein,
    int? manualCarbs,
    int? manualFat,
    bool clearManualTargets = false,
    bool? useManualTargets,
  }) => UserProfile(
    lang: lang ?? this.lang,
    heightCm: heightCm ?? this.heightCm,
    weightKg: weightKg ?? this.weightKg,
    targetWeightKg: clearTargetWeight
        ? null
        : targetWeightKg ?? this.targetWeightKg,
    age: age ?? this.age,
    gender: gender ?? this.gender,
    activityLevel: activityLevel ?? this.activityLevel,
    goal: goal ?? this.goal,
    paceKgPerWeek: paceKgPerWeek ?? this.paceKgPerWeek,
    targetKcal: targetKcal ?? this.targetKcal,
    targetProtein: targetProtein ?? this.targetProtein,
    targetCarbs: targetCarbs ?? this.targetCarbs,
    targetFat: targetFat ?? this.targetFat,
    mealsPerDay: mealsPerDay ?? this.mealsPerDay,
    postmenopausal: postmenopausal ?? this.postmenopausal,
    waterGoalMl: waterGoalMl ?? this.waterGoalMl,
    bodyFatPercent: clearBodyFat ? null : bodyFatPercent ?? this.bodyFatPercent,
    macroStyle: macroStyle ?? this.macroStyle,
    proteinPerKg: proteinPerKg ?? this.proteinPerKg,
    requestedGoalDate: clearGoalSchedule
        ? null
        : requestedGoalDate ?? this.requestedGoalDate,
    requestedGoalPace: clearGoalSchedule
        ? null
        : requestedGoalPace ?? this.requestedGoalPace,
    manualProtein: clearManualTargets
        ? null
        : manualProtein ?? this.manualProtein,
    manualCarbs: clearManualTargets ? null : manualCarbs ?? this.manualCarbs,
    manualFat: clearManualTargets ? null : manualFat ?? this.manualFat,
    useManualTargets: clearManualTargets
        ? false
        : useManualTargets ?? this.useManualTargets,
  );

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    lang: json['lang'] as String? ?? 'hu',
    heightCm: json['height_cm'] as int? ?? 170,
    weightKg: (json['weight_kg'] as num?)?.toDouble() ?? 70.0,
    targetWeightKg: (json['target_weight_kg'] as num?)?.toDouble(),
    age: json['age'] as int? ?? 30,
    gender: json['gender'] as String? ?? 'male',
    activityLevel: json['activity_level'] as String? ?? 'light',
    goal: json['goal'] as String? ?? 'maintain',
    paceKgPerWeek: (json['pace_kg_per_week'] as num?)?.toDouble() ?? 0,
    targetKcal: json['target_kcal'] as int? ?? 2000,
    targetProtein: json['target_protein'] as int? ?? 100,
    targetCarbs: json['target_carbs'] as int? ?? 250,
    targetFat: json['target_fat'] as int? ?? 67,
    mealsPerDay: json['meals_per_day'] as int? ?? 4,
    postmenopausal: json['postmenopausal'] as bool? ?? false,
    waterGoalMl: json['water_goal_ml'] as int? ?? 0,
    bodyFatPercent: (json['body_fat_percent'] as num?)?.toDouble(),
    macroStyle: json['macro_style'] as String? ?? 'protein_focus',
    proteinPerKg: (json['protein_per_kg'] as num?)?.toDouble() ?? 1.6,
    requestedGoalDate: json['requested_goal_date'] as String?,
    requestedGoalPace: (json['requested_goal_pace'] as num?)?.toDouble(),
    manualProtein: json['manual_protein'] as int?,
    manualCarbs: json['manual_carbs'] as int?,
    manualFat: json['manual_fat'] as int?,
    useManualTargets: json['use_manual_targets'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'lang': lang,
    'height_cm': heightCm,
    'weight_kg': weightKg,
    'target_weight_kg': targetWeightKg,
    'age': age,
    'gender': gender,
    'activity_level': activityLevel,
    'goal': goal,
    'pace_kg_per_week': paceKgPerWeek,
    'target_kcal': targetKcal,
    'target_protein': targetProtein,
    'target_carbs': targetCarbs,
    'target_fat': targetFat,
    'meals_per_day': mealsPerDay,
    'postmenopausal': postmenopausal,
    'water_goal_ml': waterGoalMl,
    'body_fat_percent': bodyFatPercent,
    'macro_style': macroStyle,
    'protein_per_kg': proteinPerKg,
    'requested_goal_date': requestedGoalDate,
    'requested_goal_pace': requestedGoalPace,
    'manual_protein': manualProtein,
    'manual_carbs': manualCarbs,
    'manual_fat': manualFat,
    'use_manual_targets': useManualTargets,
  };
}

class DailyLogEntry {
  final String id;
  final String logDate;
  final String mealSlot;
  final String source;
  final String? recipeId;
  final String title;
  final double scaleFactor;
  final int calories;
  final double protein;
  final double carbs;
  final double fat;
  final bool consumed;

  /// Null means unknown; older entries never acquire an invented zero.
  final double? fiber;

  /// Immutable per-100g source snapshot and selected grams for food editing.
  final Map<String, dynamic>? foodPortion;

  /// Grams in recipe ingredient order; old logs fall back to scaleFactor.
  final List<double>? ingredientGrams;

  const DailyLogEntry({
    required this.id,
    required this.logDate,
    required this.mealSlot,
    this.source = 'plan',
    this.recipeId,
    required this.title,
    this.scaleFactor = 1.0,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.consumed = false,
    this.fiber,
    this.foodPortion,
    this.ingredientGrams,
  });

  DailyLogEntry copyWith({
    String? title,
    double? scaleFactor,
    int? calories,
    double? protein,
    double? carbs,
    double? fat,
    bool? consumed,
    double? fiber,
    bool clearFiber = false,
    Map<String, dynamic>? foodPortion,
    String? source,
    String? recipeId,
    List<double>? ingredientGrams,
    bool clearRecipe = false,
  }) => DailyLogEntry(
    id: id,
    logDate: logDate,
    mealSlot: mealSlot,
    source: source ?? this.source,
    recipeId:
    clearRecipe || (source != null && source != 'plan' && recipeId == null)
        ? null
        : recipeId ?? this.recipeId,
    title: title ?? this.title,
    scaleFactor: scaleFactor ?? this.scaleFactor,
    calories: calories ?? this.calories,
    protein: protein ?? this.protein,
    carbs: carbs ?? this.carbs,
    fat: fat ?? this.fat,
    consumed: consumed ?? this.consumed,
    fiber: clearFiber ? null : fiber ?? this.fiber,
    foodPortion: foodPortion ?? this.foodPortion,
    ingredientGrams:
    clearRecipe || (source != null && source != 'plan' && recipeId == null)
        ? null
        : ingredientGrams ??
        (recipeId != null && recipeId != this.recipeId
            ? null
            : this.ingredientGrams),
  );

  factory DailyLogEntry.fromJson(Map<String, dynamic> json) => DailyLogEntry(
    id: json['id'] as String,
    logDate: json['log_date'] as String,
    mealSlot: json['meal_slot_key'] as String? ?? json['meal_slot'] as String,
    source: json['source'] as String? ?? 'plan',
    recipeId: json['recipe_id'] as String?,
    title: json['title'] as String,
    scaleFactor: (json['scale_factor'] as num?)?.toDouble() ?? 1.0,
    calories: json['calories'] as int,
    protein: (json['protein'] as num).toDouble(),
    carbs: (json['carbs'] as num).toDouble(),
    fat: (json['fat'] as num).toDouble(),
    consumed: json['consumed'] as bool? ?? false,
    fiber: (json['fiber'] as num?)?.toDouble(),
    foodPortion: json['food_portion'] is Map
        ? Map<String, dynamic>.from(json['food_portion'])
        : null,
    ingredientGrams: (json['ingredient_grams'] as List?)
        ?.map((value) => (value as num).toDouble())
        .toList(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'log_date': logDate,
    'meal_slot': mealSlot,
    'source': source,
    'recipe_id': recipeId,
    'title': title,
    'scale_factor': scaleFactor,
    'calories': calories,
    'protein': protein,
    'carbs': carbs,
    'fat': fat,
    'consumed': consumed,
    'fiber': fiber,
    'food_portion': foodPortion,
    'ingredient_grams': ingredientGrams,
  };

  /// Keep the legacy meal_slot vocabulary for existing database CHECKs.
  /// The additional nullable column preserves the distinct morning snack.
  Map<String, dynamic> toCloudJson() => {
    ...toJson(),
    'meal_slot': mealSlot == 'morning_snack' ? 'snack' : mealSlot,
    'meal_slot_key': mealSlot,
  };

  double gramsForIngredient(int index, double baseGrams) {
    final grams = ingredientGrams;
    return grams != null && index < grams.length
        ? grams[index]
        : baseGrams * scaleFactor;
  }
}

class WeightLogEntry {
  final String id;
  final String logDate;
  final double weightKg;

  const WeightLogEntry({
    required this.id,
    required this.logDate,
    required this.weightKg,
  });

  factory WeightLogEntry.fromJson(Map<String, dynamic> json) => WeightLogEntry(
    id: json['id'] as String,
    logDate: json['log_date'] as String,
    weightKg: (json['weight_kg'] as num).toDouble(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'log_date': logDate,
    'weight_kg': weightKg,
  };
}

class CustomFoodItem {
  final String id;
  final String? barcode;
  final String title;
  final num calories;
  final double protein;
  final double carbs;
  final double fat;
  final int servingGrams;
  final String? storeHint;

  /// Nutrition is expressed per servingGrams units (legacy field name).
  /// New labels use a basis of 100; ml is never converted to grams.
  final String unit;
  final double? portionAmount;
  final double? fiber, saturatedFat, sugar, salt;
  final String? note;

  const CustomFoodItem({
    required this.id,
    this.barcode,
    required this.title,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.servingGrams = 100,
    this.storeHint,
    this.unit = 'g',
    this.portionAmount,
    this.fiber,
    this.saturatedFat,
    this.sugar,
    this.salt,
    this.note,
  });

  factory CustomFoodItem.fromJson(Map<String, dynamic> json) => CustomFoodItem(
    id: json['id'] as String,
    barcode: json['barcode'] as String?,
    title: json['title'] as String,
    calories: json['calories'] as num,
    protein: (json['protein'] as num).toDouble(),
    carbs: (json['carbs'] as num).toDouble(),
    fat: (json['fat'] as num).toDouble(),
    servingGrams: json['serving_grams'] as int? ?? 100,
    storeHint: json['store_hint'] as String?,
    unit: json['unit'] as String? ?? 'g',
    portionAmount: (json['portion_amount'] as num?)?.toDouble(),
    fiber: (json['fiber'] as num?)?.toDouble(),
    saturatedFat: (json['saturated_fat'] as num?)?.toDouble(),
    sugar: (json['sugar'] as num?)?.toDouble(),
    salt: (json['salt'] as num?)?.toDouble(),
    note: json['note'] as String?,
  );

  NutritionValues get nutrition =>
      NutritionValues(calories.toDouble(), protein, carbs, fat);
  NutritionValues get per100g => nutrition.scaled(100 / servingGrams);
  NutritionValues get per100 => per100g;
  double get defaultAmount => portionAmount ?? servingGrams.toDouble();
  double? scaledLabel(double? value, double amount) =>
      value == null ? null : value * amount / servingGrams;
  void validate() {
    if (id.isEmpty ||
        title.trim().isEmpty ||
        title.length > 200 ||
        servingGrams < 1 ||
        servingGrams > 100000 ||
        (barcode?.length ?? 0) > 128 ||
        (storeHint?.length ?? 0) > 200 ||
        !['g', 'ml'].contains(unit) ||
        (note?.length ?? 0) > 1000 ||
        (portionAmount != null &&
            (!portionAmount!.isFinite ||
                portionAmount! <= 0 ||
                portionAmount! > 100000)) ||
        [fiber, saturatedFat, sugar, salt].any(
              (value) =>
          value != null && (!value.isFinite || value < 0 || value > 100000),
        ) ||
        (saturatedFat != null && saturatedFat! > fat + .000001) ||
        (sugar != null && sugar! > carbs + .000001) ||
        ![
          calories,
          protein,
          carbs,
          fat,
        ].every((value) => value.isFinite && value >= 0 && value <= 100000)) {
      throw const FormatException('Invalid product');
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'barcode': barcode,
    'title': title,
    'calories': calories,
    'protein': protein,
    'carbs': carbs,
    'fat': fat,
    'serving_grams': servingGrams,
    'store_hint': storeHint,
    'unit': unit,
    'portion_amount': portionAmount,
    'fiber': fiber,
    'saturated_fat': saturatedFat,
    'sugar': sugar,
    'salt': salt,
    'note': note,
  };
}
