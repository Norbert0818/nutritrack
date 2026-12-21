import 'dart:convert';

/// Untrusted, meal-total estimates. They are never saved before user review.
class ExternalMeal {
  final String name, confidence, assumptions;
  final int kcal, protein, carbs, fat, fiber;
  final String? date, slot;
  const ExternalMeal({
    required this.name,
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.fiber,
    this.confidence = 'medium',
    this.assumptions = '',
    this.date,
    this.slot,
  });

  static const slots = [
    'breakfast',
    'morning_snack',
    'lunch',
    'snack',
    'dinner',
    'extra',
  ];
  static bool validDate(String value) {
    if (!RegExp(r'^20\d{2}-\d{2}-\d{2}$').hasMatch(value)) return false;
    final d = DateTime.tryParse(value);
    return d != null &&
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}' ==
            value;
  }

  static Uri? bridgeBase(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort ||
        uri.hasQuery ||
        uri.hasFragment ||
        !['', '/', '/log-meal'].contains(uri.path))
      return null;
    return uri.replace(path: '/log-meal');
  }

  Map<String, Object> toJson() => {
    'type': 'nutritrack-meal-v1',
    'name': name,
    'kcal': kcal,
    'protein': protein,
    'carbs': carbs,
    'fat': fat,
    'fiber': fiber,
    'confidence': confidence,
    'assumptions': assumptions,
    if (date != null) 'date': date!,
    if (slot != null) 'slot': slot!,
  };

  String get query => toJson().entries
      .where((e) => e.key != 'type')
      .map((e) => '${_component(e.key)}=${_component('${e.value}')}')
      .join('&');
  static String _component(String value) =>
      Uri.encodeComponent(value).replaceAllMapped(
        RegExp(r"[!'()*]"),
            (match) =>
        '%${match.group(0)!.codeUnitAt(0).toRadixString(16).toUpperCase()}',
      );
  Uri get appUri => Uri.parse('nutritrack://log-meal?$query');
  String link({String bridge = ''}) {
    final base = bridgeBase(bridge);
    // Fragments stay in the browser, outside the host's HTTP request/logs.
    return base == null ? '$appUri' : '$base#$query';
  }

  factory ExternalMeal.fromJson(Map<String, dynamic> data) {
    if (data['food'] == false) throw const FormatException('no_food');
    const allowed = {
      'type',
      'name',
      'kcal',
      'protein',
      'carbs',
      'fat',
      'fiber',
      'confidence',
      'assumptions',
      'date',
      'slot',
      'food',
    };
    if (data.keys.any((key) => !allowed.contains(key)) ||
        (data['type'] != null && data['type'] != 'nutritrack-meal-v1'))
      throw const FormatException('invalid_meal');
    int number(String key, int max) {
      final value = data[key];
      final parsed = value is int
          ? value
          : value is String && RegExp(r'^\d{1,5}$').hasMatch(value)
          ? int.tryParse(value)
          : null;
      if (parsed == null || parsed < 0 || parsed > max)
        throw const FormatException('invalid_meal');
      return parsed;
    }

    String text(String key, int max, {String fallback = ''}) {
      final value = data[key] ?? fallback;
      if (value is! String ||
          value.runes.length > max ||
          RegExp(r'[\x00-\x1f\x7f]').hasMatch(value))
        throw const FormatException('invalid_meal');
      return value.trim();
    }

    final name = text('name', 60),
        confidence = text('confidence', 10, fallback: 'medium');
    final date = data['date'], slot = data['slot'];
    if (name.isEmpty ||
        !['low', 'medium', 'high'].contains(confidence) ||
        (date != null && (date is! String || !validDate(date))) ||
        (slot != null && !slots.contains(slot)))
      throw const FormatException('invalid_meal');
    return ExternalMeal(
      name: name,
      kcal: number('kcal', 20000),
      protein: number('protein', 3000),
      carbs: number('carbs', 3000),
      fat: number('fat', 3000),
      fiber: number('fiber', 1000),
      confidence: confidence,
      assumptions: text('assumptions', 500),
      date: date as String?,
      slot: slot as String?,
    );
  }

  factory ExternalMeal.fromUri(Uri uri, {String bridge = ''}) {
    final base = bridgeBase(bridge);
    final native =
        uri.scheme == 'nutritrack' &&
            uri.host == 'log-meal' &&
            uri.path.isEmpty &&
            !uri.hasFragment;
    final web =
        base != null &&
            uri.scheme == 'https' &&
            uri.host == base.host &&
            uri.path == '/log-meal' &&
            !(uri.hasQuery && uri.hasFragment);
    if ((!native && !web) ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort ||
        uri.toString().length > 8192)
      throw const FormatException('invalid_link');
    final query = web && uri.hasFragment ? uri.fragment : uri.query;
    if (query.isEmpty || RegExp(r'%(?![0-9a-fA-F]{2})').hasMatch(query))
      throw const FormatException('invalid_link');
    final params = Uri.splitQueryString(query);
    // Repeated fields are ambiguous and may differ between browser and app.
    if (Uri(
      query: query,
    ).queryParametersAll.values.any((values) => values.length != 1))
      throw const FormatException('invalid_link');
    return ExternalMeal.fromJson(params);
  }

  factory ExternalMeal.fromText(String input, {String bridge = ''}) {
    if (input.length > 20000) throw const FormatException('invalid_meal');
    final text = input.trim().replaceAll('&amp;', '&');
    final matches = RegExp(
      r'''(?:nutritrack://log-meal|https://[^\s/<>]+/log-meal)[^\s<>`\)\]]*''',
    ).allMatches(text);
    final meals = <String, ExternalMeal>{};
    for (final match in matches) {
      try {
        final meal = ExternalMeal.fromUri(
          Uri.parse(match.group(0)!),
          bridge: bridge,
        );
        meals['${meal.appUri}'] = meal;
      } on FormatException {
        /* A foreign/malformed URL is never followed. */
      }
    }
    if (meals.length == 1) return meals.values.single;
    if (meals.length > 1) throw const FormatException('multiple_meals');
    final start = text.indexOf('{'), end = text.lastIndexOf('}');
    if (start >= 0 && end > start) {
      final data = jsonDecode(text.substring(start, end + 1));
      if (data is Map<String, dynamic> && data['type'] == 'nutritrack-meal-v1')
        return ExternalMeal.fromJson(data);
    }
    throw const FormatException('invalid_meal');
  }
}
