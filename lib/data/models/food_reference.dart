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
  final String displayEn, displayHu, displayRo, detailEn, detailHu, detailRo;
  final String source, release, published, sourceUrl, carbBasis;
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
    this.displayEn = '',
    this.displayHu = '',
    this.displayRo = '',
    this.detailEn = '',
    this.detailHu = '',
    this.detailRo = '',
    this.source = 'CoFID',
    this.release = '2021',
    this.published = '',
    this.sourceUrl = 'https://www.gov.uk/government/publications/composition-of-foods-integrated-dataset-cofid',
    this.carbBasis = 'available',
  });

  String name(String lang) {
    final short = lang == 'hu'
        ? displayHu
        : lang == 'ro'
        ? displayRo
        : displayEn;
    if (short.isNotEmpty) return short;
    return lang == 'hu' && hu.isNotEmpty
        ? hu
        : lang == 'ro' && ro.isNotEmpty
        ? ro
        : en;
  }

  String detail(String lang) => lang == 'hu'
      ? detailHu
      : lang == 'ro'
      ? detailRo
      : detailEn;
  bool get isUsda => source.startsWith('USDA');
  String get sourceLabel => '${isUsda ? 'USDA' : source} · $release';
  String get searchable => normalizeFoodSearch(
    '$en $hu $ro $displayEn $displayHu $displayRo $detailEn $detailHu $detailRo $aliases',
  );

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
      displayEn: j['display_en'] ?? '',
      displayHu: j['display_hu'] ?? '',
      displayRo: j['display_ro'] ?? '',
      detailEn: j['detail_en'] ?? '',
      detailHu: j['detail_hu'] ?? '',
      detailRo: j['detail_ro'] ?? '',
      source: j['source'] ?? 'CoFID',
      release: j['release'] ?? '2021',
      published: j['published'] ?? '',
      sourceUrl: j['url'] ?? 'https://www.gov.uk/government/publications/composition-of-foods-integrated-dataset-cofid',
      carbBasis: j['carb_basis'] ?? 'available',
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
    'aliases': aliases,
    'display_en': displayEn,
    'display_hu': displayHu,
    'display_ro': displayRo,
    'detail_en': detailEn,
    'detail_hu': detailHu,
    'detail_ro': detailRo,
    'source': source,
    'release': release,
    'published': published,
    'url': sourceUrl,
    'carb_basis': carbBasis,
    'per100g': {
      'kcal': per100g.kcal,
      'protein': per100g.protein,
      'carbs': per100g.carbs,
      'fat': per100g.fat,
    },
  };

  CustomFoodItem asProduct(String lang) => CustomFoodItem(
    id: '${isUsda ? 'usda' : 'cofid'}:$id',
    title: name(lang),
    calories: per100g.kcal,
    protein: per100g.protein,
    carbs: per100g.carbs,
    fat: per100g.fat,
    fiber: fiber,
    servingGrams: 100,
    storeHint: '$sourceLabel · $sourceCode',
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
