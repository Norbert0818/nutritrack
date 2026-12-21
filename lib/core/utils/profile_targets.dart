import '../../data/models/models.dart';
import 'macro_calc.dart';

class ProfileTargets {
  static MacroTargets calculated(UserProfile p) => MacroCalculator.calculate(
    heightCm: p.heightCm,
    weightKg: p.weightKg,
    targetWeightKg: p.targetWeightKg,
    age: p.age,
    gender: p.gender,
    activityLevel: p.activityLevel,
    paceKgPerWeek: p.paceKgPerWeek,
    bodyFatPercent: p.bodyFatPercent,
    macroStyle: p.macroStyle,
    proteinPerKg: p.proteinPerKg,
  );

  /// Integer gram targets are the single source of energy in manual mode.
  /// Never silently clamp grams or show an unrelated calorie budget.
  static MacroTargets calculate(UserProfile p) {
    final automatic = calculated(p);
    if (!p.useManualTargets) return automatic;
    if (!p.hasManualTargets ||
        [
          p.manualProtein!,
          p.manualCarbs!,
          p.manualFat!,
        ].any((v) => v < 0 || v > 2000)) {
      throw ArgumentError('manual_macros');
    }
    final energy = p.manualProtein! * 4 + p.manualCarbs! * 4 + p.manualFat! * 9;
    // App input limits, matching the existing minimum energy safeguard.
    if (energy < (p.gender == 'female' ? 1200 : 1500) || energy > 8000) {
      throw ArgumentError('manual_energy');
    }
    final effectivePace = (energy - automatic.maintenanceKcal) / 1100;
    final diff = p.targetWeightKg == null
        ? null
        : p.targetWeightKg! - p.weightKg;
    DateTime? goalDate;
    if (diff != null &&
        effectivePace.abs() >= .01 &&
        diff * effectivePace > 0) {
      final days = (diff / effectivePace * 7).round();
      // Avoid nonsensical decades-long dates for an almost maintenance intake.
      if (days <= 365 * 10) {
        final now = DateTime.now();
        goalDate = DateTime(now.year, now.month, now.day + days);
      }
    }
    return MacroTargets(
      kcal: energy,
      protein: p.manualProtein!,
      carbs: p.manualCarbs!,
      fat: p.manualFat!,
      restingKcal: automatic.restingKcal,
      maintenanceKcal: automatic.maintenanceKcal,
      effectivePaceKgPerWeek: effectivePace,
      equation: automatic.equation,
      fatFreeMassKg: automatic.fatFreeMassKg,
      requestedPaceKgPerWeek: p.paceKgPerWeek,
      requestedKcal: energy.toDouble(),
      estimatedGoalDate: goalDate,
      adjustments: const [],
    );
  }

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
