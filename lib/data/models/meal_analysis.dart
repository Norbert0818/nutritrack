class MealAnalysisItem {
  final String name;
  final double grams, protein, carbs, fat;
  final int calories;
  const MealAnalysisItem(
      this.name,
      this.grams,
      this.calories,
      this.protein,
      this.carbs,
      this.fat,
      );
  factory MealAnalysisItem.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    if (name is! String || name.trim().isEmpty || name.length > 200)
      throw const FormatException('Invalid item');
    double read(String key, double max) {
      final value = json[key];
      if (value is! num || !value.isFinite || value < 0 || value > max)
        throw const FormatException('Invalid nutrition');
      return value.toDouble();
    }

    return MealAnalysisItem(
      name.trim(),
      read('grams', 5000),
      read('calories', 15000).round(),
      read('protein', 2000),
      read('carbs', 2000),
      read('fat', 2000),
    );
  }
}

class MealAnalysis {
  final String title, confidence;
  final List<MealAnalysisItem> items;
  const MealAnalysis(this.title, this.confidence, this.items);
  int get calories => items.fold(0, (sum, item) => sum + item.calories);
  double get protein => items.fold(0, (sum, item) => sum + item.protein);
  double get carbs => items.fold(0, (sum, item) => sum + item.carbs);
  double get fat => items.fold(0, (sum, item) => sum + item.fat);
  factory MealAnalysis.fromJson(Map<String, dynamic> json) {
    final title = json['meal_title'],
        confidence = json['confidence'],
        raw = json['items'];
    if (title is! String ||
        title.trim().isEmpty ||
        title.length > 200 ||
        !['high', 'medium', 'low'].contains(confidence) ||
        raw is! List ||
        raw.isEmpty ||
        raw.length > 40) {
      throw const FormatException('Invalid meal estimate');
    }
    return MealAnalysis(
      title.trim(),
      confidence as String,
      List.unmodifiable([
        for (final item in raw)
          MealAnalysisItem.fromJson(Map<String, dynamic>.from(item)),
      ]),
    );
  }
}
