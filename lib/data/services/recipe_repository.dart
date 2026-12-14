import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';

List<Recipe> _parseRecipes(String rawJson) {
  final decoded = jsonDecode(rawJson) as List<dynamic>;
  return decoded
      .map((item) => Recipe.fromJson(Map<String, dynamic>.from(item as Map)))
      .toList();
}

class RecipeRepository {
  List<Recipe>? _cache;

  Future<List<Recipe>> loadRecipes() async {
    if (_cache != null) return _cache!;

    final rawJson = await rootBundle.loadString(
      'assets/data/recipes_1500.json',
    );
    _cache = await compute(_parseRecipes, rawJson);
    return _cache!;
  }
}
