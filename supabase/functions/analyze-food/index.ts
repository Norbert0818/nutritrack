class LocalizedText {
  final String en;
  final String hu;
  final String ro;

  const LocalizedText({
    required this.en,
    required this.hu,
    required this.ro,
  });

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
  final String store; // lidl, penny, kaufland, carrefour, any

  const RecipeIngredient({
    required this.name,
    required this.grams,
    this.store = 'any',
  });

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) =>
      RecipeIngredient(
        name: LocalizedText.fromJson(Map<String, dynamic>.from(json['name'])),
        grams: (json['grams'] as num).toDouble(),
        store: json['store'] as String? ?? 'any',
      );
}

class Recipe {
  final String id;
  final String mealType; // breakfast, lunch, snack, dinner
  final LocalizedText title;
  final int prepMinutes;
  final int baseCalories;
  final double baseProtein;
  final double baseCarbs;
  final double baseFat;
  final List<RecipeIngredient> ingredients;
  final List<LocalizedText> steps;
  final List<String> tags;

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
  final String lang; // en, hu, ro
  final int heightCm;
  final double weightKg;
  final double targetWeightKg;
  final int age;
  final String gender; // male, female
  final String activityLevel; // sedentary, light, moderate, active
  final String goal; // cut, maintain, bulk
  final double paceKgPerWeek;
  final int targetKcal;
  final int targetProtein;
  final int targetCarbs;
  final int targetFat;
  final int mealsPerDay;

  const UserProfile({
    this.lang = 'hu',
    this.heightCm = 188,
    this.weightKg = 112.0,
    this.targetWeightKg = 95.0,
    this.age = 28,
    this.gender = 'male',
    this.activityLevel = 'moderate',
    this.goal = 'cut',
    this.paceKgPerWeek = -0.75,
    this.targetKcal = 2100,
    this.targetProtein = 165,
    this.targetCarbs = 200,
    this.targetFat = 65,
    this.mealsPerDay = 4,
  });

  UserProfile copyWith({
    String? lang,
    int? heightCm,
    double? weightKg,
    double? targetWeightKg,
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
  }) =>
      UserProfile(
        lang: lang ?? this.lang,
        heightCm: heightCm ?? this.heightCm,
        weightKg: weightKg ?? this.weightKg,
        targetWeightKg: targetWeightKg ?? this.targetWeightKg,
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
      );

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        lang: json['lang'] as String? ?? 'hu',
        heightCm: json['height_cm'] as int? ?? 188,
        weightKg: (json['weight_kg'] as num?)?.toDouble() ?? 112.0,
        targetWeightKg: (json['target_weight_kg'] as num?)?.toDouble() ?? 95.0,
        age: json['age'] as int? ?? 28,
        gender: json['gender'] as String? ?? 'male',
        activityLevel: json['activity_level'] as String? ?? 'moderate',
        goal: json['goal'] as String? ?? 'cut',
        paceKgPerWeek: (json['pace_kg_per_week'] as num?)?.toDouble() ?? -0.75,
        targetKcal: json['target_kcal'] as int? ?? 2100,
        targetProtein: json['target_protein'] as int? ?? 165,
        targetCarbs: json['target_carbs'] as int? ?? 200,
        targetFat: json['target_fat'] as int? ?? 65,
        mealsPerDay: json['meals_per_day'] as int? ?? 4,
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
      };
}

class DailyLogEntry {
  final String id;
  final String logDate; // YYYY-MM-DD
  final String mealSlot; // breakfast, lunch, snack, dinner, extra
  final String source; // plan, custom, photo_ai, barcode
  final String? recipeId;
  final String title;
  final double scaleFactor;
  final int calories;
  final double protein;
  final double carbs;
  final double fat;
  final bool consumed;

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
  });

  DailyLogEntry copyWith({
    String? title,
    double? scaleFactor,
    int? calories,
    double? protein,
    double? carbs,
    double? fat,
    bool? consumed,
    String? source,
    String? recipeId,
  }) =>
      DailyLogEntry(
        id: id,
        logDate: logDate,
        mealSlot: mealSlot,
        source: source ?? this.source,
        recipeId: recipeId ?? this.recipeId,
        title: title ?? this.title,
        scaleFactor: scaleFactor ?? this.scaleFactor,
        calories: calories ?? this.calories,
        protein: protein ?? this.protein,
        carbs: carbs ?? this.carbs,
        fat: fat ?? this.fat,
        consumed: consumed ?? this.consumed,
      );

  factory DailyLogEntry.fromJson(Map<String, dynamic> json) => DailyLogEntry(
        id: json['id'] as String,
        logDate: json['log_date'] as String,
        mealSlot: json['meal_slot'] as String,
        source: json['source'] as String? ?? 'plan',
        recipeId: json['recipe_id'] as String?,
        title: json['title'] as String,
        scaleFactor: (json['scale_factor'] as num?)?.toDouble() ?? 1.0,
        calories: json['calories'] as int,
        protein: (json['protein'] as num).toDouble(),
        carbs: (json['carbs'] as num).toDouble(),
        fat: (json['fat'] as num).toDouble(),
        consumed: json['consumed'] as bool? ?? false,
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
      };
}

class WeightLogEntry {
  final String id;
  final String logDate; // YYYY-MM-DD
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
  final int calories; // per servingGrams
  final double protein;
  final double carbs;
  final double fat;
  final int servingGrams;
  final String? storeHint;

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
  });

  factory CustomFoodItem.fromJson(Map<String, dynamic> json) => CustomFoodItem(
        id: json['id'] as String,
        barcode: json['barcode'] as String?,
        title: json['title'] as String,
        calories: json['calories'] as int,
        protein: (json['protein'] as num).toDouble(),
        carbs: (json['carbs'] as num).toDouble(),
        fat: (json['fat'] as num).toDouble(),
        servingGrams: json['serving_grams'] as int? ?? 100,
        storeHint: json['store_hint'] as String?,
      );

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
      };
}