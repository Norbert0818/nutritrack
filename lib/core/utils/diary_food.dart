import '../../data/models/models.dart';

abstract final class DiaryFood {
  static const slots = [
    'breakfast',
    'morning_snack',
    'lunch',
    'snack',
    'dinner',
    'extra',
  ];
  static double? number(String value) =>
      double.tryParse(value.trim().replaceAll(',', '.'));
  static bool validAmount(double? value) =>
      value != null && value.isFinite && value > 0 && value <= 100000;
  static bool validNutrients(NutritionValues value) => [
    value.kcal,
    value.protein,
    value.carbs,
    value.fat,
  ].every((v) => v.isFinite && v >= 0 && v <= 100000);

  static DailyLogEntry product(
      CustomFoodItem food, {
        required String id,
        required String date,
        required String slot,
        required double grams,
      }) {
    food.validate();
    if (!validAmount(grams) || !slots.contains(slot))
      throw const FormatException('Invalid amount or meal');
    final value = food.nutrition.scaled(grams / food.servingGrams);
    final amount = grams.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    return quick(
      id: id,
      date: date,
      slot: slot,
      title: '${food.title} ($amount ${food.unit})',
      value: value,
      source: food.barcode == null ? 'custom' : 'barcode',
    ).copyWith(
      fiber: food.scaledLabel(food.fiber, grams),
      foodPortion: {
        'amount': grams,
        'unit': food.unit,
        'product': food.toJson(),
      },
    );
  }

  static DailyLogEntry quick({
    required String id,
    required String date,
    required String slot,
    required String title,
    required NutritionValues value,
    String source = 'custom',
  }) {
    if (!slots.contains(slot) ||
        title.trim().isEmpty ||
        title.length > 300 ||
        !validNutrients(value))
      throw const FormatException('Invalid diary entry');
    return DailyLogEntry(
      id: id,
      logDate: date,
      mealSlot: slot,
      source: source,
      title: title.trim(),
      calories: value.kcal.round(),
      protein: value.protein,
      carbs: value.carbs,
      fat: value.fat,
      consumed: true,
    );
  }
}
