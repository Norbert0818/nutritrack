class MacroTargets {
  final int kcal;
  final int protein;
  final int carbs;
  final int fat;
  final DateTime? estimatedGoalDate;
  final bool isTooLow;

  const MacroTargets({
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.estimatedGoalDate,
    this.isTooLow = false,
  });
}

class MacroCalculator {
  static double _activityMultiplier(String level) {
    switch (level) {
      case 'sedentary':
        return 1.2;
      case 'light':
        return 1.375;
      case 'active':
        return 1.725;
      case 'moderate':
      default:
        return 1.55;
    }
  }

  static MacroTargets calculate({
    required int heightCm,
    required double weightKg,
    required double targetWeightKg,
    required int age,
    required String gender,
    required String activityLevel,
    required double paceKgPerWeek,
  }) {
    // Mifflin-St Jeor BMR
    final bmr = (10 * weightKg) +
        (6.25 * heightCm) -
        (5 * age) +
        (gender == 'female' ? -161 : 5);

    final tdee = bmr * _activityMultiplier(activityLevel);

    // 1 kg body weight ≈ 7700 kcal -> daily delta = pace * 1100
    final rawKcal = (tdee + (paceKgPerWeek * 1100)).round();
    final isTooLow = rawKcal < 1500;
    final targetKcal = rawKcal.clamp(1200, 4500);

    // High-protein target anchored to height/lean mass (approx 1.5g/kg, capped cleanly)
    final protein = (weightKg * 1.5).round().clamp(120, 240);
    final fat = ((targetKcal * 0.25) / 9).round().clamp(45, 130);
    final remainingKcal = targetKcal - (protein * 4) - (fat * 9);
    final carbs = (remainingKcal / 4).round().clamp(50, 600);

    DateTime? goalDate;
    final diffKg = targetWeightKg - weightKg;
    if (paceKgPerWeek != 0 && (diffKg * paceKgPerWeek) > 0) {
      final weeks = (diffKg / paceKgPerWeek).abs();
      goalDate = DateTime.now().add(Duration(days: (weeks * 7).round()));
    }

    return MacroTargets(
      kcal: targetKcal,
      protein: protein,
      carbs: carbs,
      fat: fat,
      estimatedGoalDate: goalDate,
      isTooLow: isTooLow,
    );
  }
}