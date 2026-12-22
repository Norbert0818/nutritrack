import 'models.dart';

/// A public composition-table entry; preparation and weighing basis are part
/// of the original English name and are never inferred from a generic name.
class FoodReference {
  final String id, en, hu, ro, group, aliases, note;
  final String? foodCode;
  String get sourceCode => foodCode ?? id;
  final NutritionValues per100g;
  final double? fiber;
  final List<String> trace;
  const FoodReference({
    required this.id,
    this.foodCode,
    required this.en,
    this.hu = '',
    this.ro = '',
    required this.group,
    required this.per100g,
    this.aliases = '',
    this.note = '',
    this.fiber,
    this.trace = const [],
  });

  String name(String lang) => lang == 'hu' && hu.isNotEmpty
      ? hu
      : lang == 'ro' && ro.isNotEmpty
      ? ro
      : en;
  String get searchable => normalizeFoodSearch('$en $hu $ro $aliases');

  factory FoodReference.fromJson(Map<String, dynamic> j) {
    final n = NutritionValues.tryParse(j['per100g']);
    if (n == null || j['id'] is! String || j['en'] is! String) {
      throw const FormatException('Invalid food composition entry');
    }
    return FoodReference(
      id: j['id'],
      foodCode: j['food_code'] as String?,
      en: j['en'],
      hu: j['hu'] ?? '',
      ro: j['ro'] ?? '',
      group: j['group'] ?? '',
      aliases: j['aliases'] ?? '',
      note: j['note'] ?? '',
      per100g: n,
      fiber: (j['fiber'] as num?)?.toDouble(),
      trace: List<String>.from(j['trace'] ?? []),
    );
  }
  Map<String, dynamic> toJson() => {
    'id': id,
    'food_code': sourceCode,
    'en': en,
    'hu': hu,
    'ro': ro,
    'group': group,
    'note': note,
    'fiber': fiber,
    'trace': trace,
    'per100g': {
      'kcal': per100g.kcal,
      'protein': per100g.protein,
      'carbs': per100g.carbs,
      'fat': per100g.fat,
    },
  };

  CustomFoodItem asProduct(String lang) => CustomFoodItem(
    id: 'cofid:$id',
    title: name(lang),
    calories: per100g.kcal,
    protein: per100g.protein,
    carbs: per100g.carbs,
    fat: per100g.fat,
    fiber: fiber,
    servingGrams: 100,
    storeHint: 'CoFID 2021 · $sourceCode',
  );
}

String normalizeFoodSearch(String value) {
  const original = 'áéíóöőúüűăâîșşțţ';
  const plain = 'aeiooouuuaaisstt';
  var result = value.toLowerCase();
  for (var i = 0; i < original.length; i++) {
    result = result.replaceAll(original[i], plain[i]);
  }
  return result;
}
