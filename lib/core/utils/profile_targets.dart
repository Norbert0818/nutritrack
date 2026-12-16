import '../../data/models/models.dart';
import 'macro_calc.dart';

class ProfileTargets {
  static MacroTargets calculate(UserProfile p) => MacroCalculator.calculate(
    heightCm: p.heightCm,
    weightKg: p.weightKg,
    targetWeightKg: p.targetWeightKg,
    age: p.age,
    gender: p.gender,
    activityLevel: p.activityLevel,
    paceKgPerWeek: p.paceKgPerWeek,
    bodyFatPercent: p.bodyFatPercent,
  );
  static UserProfile recalculate(UserProfile p) {
    final targets = calculate(p);
    return p.copyWith(
      targetKcal: targets.kcal,
      targetProtein: targets.protein,
      targetCarbs: targets.carbs,
      targetFat: targets.fat,
      goal: p.paceKgPerWeek < 0
          ? 'cut'
          : p.paceKgPerWeek > 0
          ? 'bulk'
          : 'maintain',
    );
  }

  static UserProfile migrate(UserProfile p) {
    try {
      return recalculate(p);
    } on ArgumentError {
      return p;
    }
  }

  static int drinkGoalMl(UserProfile p) =>
      p.waterGoalMl > 0 ? p.waterGoalMl : defaultDrinkGoalMl(p.gender);

  // Editable app starting value, separate from the food calculation.
  static int defaultDrinkGoalMl(String gender) =>
      gender == 'female' ? 1600 : 2000;
}
