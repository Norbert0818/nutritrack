import 'dart:math' as math;

/// Estimates for otherwise healthy adults, not a medical diet prescription.
/// See docs/NUTRITION_SOURCES.md for sources and separate app planning choices.
class MacroTargets {
  final int kcal;
  final int protein;
  final int carbs;
  final int fat;
  final double restingKcal;
  final double maintenanceKcal;
  final double effectivePaceKgPerWeek;
  final String equation;
  final double? fatFreeMassKg;
  final double requestedPaceKgPerWeek;
  final double requestedKcal;
  final DateTime? estimatedGoalDate;
  final bool isTooLow;
  final List<String> adjustments;

  const MacroTargets({
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.restingKcal = 0,
    this.maintenanceKcal = 0,
    this.effectivePaceKgPerWeek = 0,
    this.equation = 'mifflin_st_jeor',
    this.fatFreeMassKg,
    this.requestedPaceKgPerWeek = 0,
    this.requestedKcal = 0,
    this.estimatedGoalDate,
    this.isTooLow = false,
    this.adjustments = const [],
  });

  /// Positive is a deficit; negative is a surplus. Preserve full precision.
  double get dailyDeficitKcal => maintenanceKcal - kcal;
}

class MacroCalculator {
  static const minBodyFatPercent = 3.0;
  static const maxBodyFatPercent = 70.0;
  static const activityMultipliers = <String, double>{
    'sedentary': 1.2,
    'light': 1.375,
    'moderate': 1.55,
    'active': 1.725,
    'athlete': 1.9,
  };

  static List<String> validate({
    required int heightCm,
    required double weightKg,
    double? targetWeightKg,
    required int age,
    required String gender,
    required String activityLevel,
    required double paceKgPerWeek,
    double? bodyFatPercent,
  }) {
    final errors = <String>[];
    if (heightCm < 120 || heightCm > 230) errors.add('height_range');
    if (!weightKg.isFinite || weightKg < 30 || weightKg > 350) {
      errors.add('weight_range');
    }
    if (targetWeightKg != null &&
        (!targetWeightKg.isFinite ||
            targetWeightKg < 30 ||
            targetWeightKg > 350)) {
      errors.add('target_weight_range');
    }
    if (age < 18 || age > 100) errors.add('adult_age_range');
    if (gender != 'female' && gender != 'male') errors.add('invalid_gender');
    if (bodyFatPercent != null &&
        (!bodyFatPercent.isFinite ||
            bodyFatPercent < minBodyFatPercent ||
            bodyFatPercent > maxBodyFatPercent)) {
      errors.add('body_fat_range');
    }
    if (!activityMultipliers.containsKey(activityLevel))
      errors.add('invalid_activity');
    if (!paceKgPerWeek.isFinite || paceKgPerWeek < -1 || paceKgPerWeek > 0.5) {
      errors.add('pace_range');
    } else if (targetWeightKg != null &&
        paceKgPerWeek != 0 &&
        (targetWeightKg - weightKg) * paceKgPerWeek <= 0) {
      errors.add('pace_direction');
    }
    return errors;
  }

  static MacroTargets calculate({
    required int heightCm,
    required double weightKg,
    double? targetWeightKg,
    required int age,
    required String gender,
    required String activityLevel,
    required double paceKgPerWeek,
    double? bodyFatPercent,
    DateTime? now,
  }) {
    final errors = validate(
      heightCm: heightCm,
      weightKg: weightKg,
      targetWeightKg: targetWeightKg,
      age: age,
      gender: gender,
      activityLevel: activityLevel,
      paceKgPerWeek: paceKgPerWeek,
      bodyFatPercent: bodyFatPercent,
    );
    if (errors.isNotEmpty) throw ArgumentError(errors.join(', '));
    // Match TDEECalculator's model choice. Do not invent a default body-fat
    // percentage. Retain all precision until presentation and daily targets.
    final fatFreeMass = bodyFatPercent == null
        ? null
        : weightKg * (1 - bodyFatPercent / 100);
    final resting = fatFreeMass == null
        ? 10 * weightKg +
        6.25 * heightCm -
        5 * age +
        (gender == 'female' ? -161 : 5)
        : 370 + 21.6 * fatFreeMass;
    final maintenance = resting * activityMultipliers[activityLevel]!;
    final requested = maintenance + paceKgPerWeek * 1100;
    final adjustments = <String>[];
    final heightM = heightCm / 100;
    final underweightLoss =
        paceKgPerWeek < 0 &&
            (weightKg / (heightM * heightM) < 18.5 ||
                (targetWeightKg != null &&
                    targetWeightKg / (heightM * heightM) < 18.5));
    // App safeguards, not universal physiological minimum requirements.
    final energyFloor = gender == 'female' ? 1200 : 1500;
    final minimum = math.max(energyFloor.toDouble(), maintenance * 0.75);
    final maximum = math.max(minimum, maintenance * 1.15);
    final proposed = underweightLoss ? maintenance : requested;
    if (underweightLoss) adjustments.add('underweight_goal');
    if (requested < energyFloor) adjustments.add('energy_floor');
    if (requested < maintenance * 0.75) adjustments.add('deficit_limited');
    if (requested > maximum) adjustments.add('surplus_limited');
    final targetKcal = proposed.clamp(minimum, maximum).round();
    // Balanced app planning choice: initially 20% protein, 30% fat, remainder
    // carbs. EFSA's 0.83 g/kg PRI is a population reference, not a sports target.
    final referenceProtein = weightKg * 0.83;
    final proteinBudget = targetKcal * 0.25 / 4;
    final protein = math
        .max(referenceProtein, targetKcal * 0.20 / 4)
        .clamp(0, proteinBudget)
        .round();
    if (protein + 0.5 < referenceProtein)
      adjustments.add('protein_reference_unmet');
    final fat = (targetKcal * 0.30 / 9).round();
    final carbs = ((targetKcal - protein * 4 - fat * 9) / 4).round();
    // 7700 kcal/kg is a rough planning approximation, not a weight forecast.
    final effectivePace = (targetKcal - maintenance) / 1100;
    final diff = targetWeightKg == null ? null : targetWeightKg - weightKg;
    DateTime? goalDate;
    if (!underweightLoss &&
        diff != null &&
        paceKgPerWeek != 0 &&
        effectivePace.abs() >= 0.01 &&
        diff * effectivePace > 0) {
      goalDate = (now ?? DateTime.now()).add(
        Duration(days: (diff / effectivePace * 7).round()),
      );
    }
    return MacroTargets(
      kcal: targetKcal,
      protein: protein,
      carbs: carbs,
      fat: fat,
      restingKcal: resting,
      maintenanceKcal: maintenance,
      effectivePaceKgPerWeek: effectivePace,
      equation: fatFreeMass == null ? 'mifflin_st_jeor' : 'katch_mcardle',
      fatFreeMassKg: fatFreeMass,
      requestedPaceKgPerWeek: paceKgPerWeek,
      requestedKcal: requested,
      estimatedGoalDate: goalDate,
      isTooLow: requested < energyFloor,
      adjustments: List.unmodifiable(adjustments),
    );
  }
}
