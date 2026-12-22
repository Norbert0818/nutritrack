import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

import '../models/models.dart';
import '../models/custom_recipe.dart';

class HiveCache {
  static const _boxName = 'nutritrack_cache';
  final String? accountId;
  final Box? storage;
  HiveCache({this.accountId, this.storage});
  Box get _box => storage ?? Hive.box(_boxName);
  String get scope => accountId == null ? 'guest' : 'user:$accountId';
  dynamic _get(String key) => _box.get('$scope:$key');
  Future<void> _put(String key, dynamic value) =>
      _box.put('$scope:$key', value);
  bool get hasSavedProfile =>
      _get('profile') != null &&
          (accountId == null || _get('profile_owner_id') == accountId);
  bool get onboardingComplete =>
      _get('onboarding_done') == true && hasSavedProfile;
  bool get hasUnverifiedProfile =>
      accountId != null &&
          _get('profile') != null &&
          _get('profile_owner_id') != accountId;
  Future<void> setOnboardingComplete(bool value) =>
      _put('onboarding_done', value);
  bool get hasLegacyProfile => _box.get('profile') != null;
  Future<void> restoreLegacyGuest() async {
    if (accountId != null || hasSavedProfile) return;
    final restored = <String, dynamic>{};
    for (final key in _box.keys.whereType<String>()) {
      if ([
        'profile',
        'onboarding_done',
        'favorite_ids',
        'excluded_ids',
        'weight_logs',
        'custom_foods',
        'catalogue_module_v1',
      ].contains(key) ||
          key.startsWith('logs_') ||
          key.startsWith('water_')) {
        restored['guest:$key'] = _box.get(key);
      }
    }
    await _box.putAll(restored);
  }

  Future<void> removeLegacyAiKey() => _box.delete('gemini_api_key');

  // Language is a device preference, independent of account nutrition data.
  String? loadAppLanguage() => _box.get('app_language_v1') as String?;
  Future<void> saveAppLanguage(String lang) =>
      _box.put('app_language_v1', lang);

  UserProfile loadProfile() {
    // Older, unverified caches stay on disk but are not assigned to a user.
    // Signed-in accounts reload their own profile through the owner-checked API.
    if (!hasSavedProfile) return const UserProfile();
    final raw = _get('profile') as String?;
    if (raw == null) return const UserProfile();
    return UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveProfile(UserProfile profile) async {
    await _box.putAll({
      '$scope:profile': jsonEncode(profile.toJson()),
      if (accountId != null) '$scope:profile_owner_id': accountId,
    });
  }

  Set<String> loadFavoriteIds() {
    final list = _get('favorite_ids') as List?;
    return list?.map((e) => e.toString()).toSet() ?? {};
  }

  Future<void> saveFavoriteIds(Set<String> ids) async {
    await _put('favorite_ids', ids.toList());
  }

  Set<String> loadExcludedIds() {
    final list = _get('excluded_ids') as List?;
    return list?.map((e) => e.toString()).toSet() ?? {};
  }

  Future<void> saveExcludedIds(Set<String> ids) async {
    await _put('excluded_ids', ids.toList());
  }

  List<DailyLogEntry> loadDailyLogs(String dateKey) {
    final raw = _get('logs_$dateKey') as String?;
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => DailyLogEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> saveDailyLogs(String dateKey, List<DailyLogEntry> logs) async {
    await _put(
      'logs_$dateKey',
      jsonEncode(logs.map((e) => e.toJson()).toList()),
    );
  }

  List<WeightLogEntry> loadWeightLogs() {
    final raw = _get('weight_logs') as String?;
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => WeightLogEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> saveWeightLogs(List<WeightLogEntry> entries) async {
    await _put(
      'weight_logs',
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
  }

  List<CustomFoodItem> loadCustomFoods() {
    final raw = _get('custom_foods') as String?;
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => CustomFoodItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> saveCustomFoods(List<CustomFoodItem> items) async {
    await _put(
      'custom_foods',
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  Map<String, dynamic> loadActivityData() {
    final raw = _get('activity_v1') as String?;
    return raw == null ? {} : Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  Future<void> saveActivityData(Map<String, dynamic> data) =>
      _put('activity_v1', jsonEncode(data));

  Map<String, dynamic> loadProductPublications() {
    final raw = _get('product_publications_v14') as String?;
    return raw == null ? {} : Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  Future<void> saveProductPublications(Map<String, dynamic> data) =>
      _put('product_publications_v14', jsonEncode(data));

  int loadWaterMl(String dateKey) {
    return (_get('water_$dateKey') as int?) ?? 0;
  }

  Future<void> saveWaterMl(String dateKey, int ml) async {
    await _put('water_$dateKey', ml);
  }

  Map<String, dynamic> loadOfferModule() {
    final raw = _get('catalogue_module_v1') as String?;
    return raw == null ? {} : Map<String, dynamic>.from(jsonDecode(raw));
  }

  Future<void> saveOfferModule(Map<String, dynamic> value) =>
      _put('catalogue_module_v1', jsonEncode(value));
  List<CustomRecipe> loadCustomRecipes() {
    final raw = _get('custom_recipes') as String?;
    return raw == null
        ? []
        : [
      for (final item in jsonDecode(raw) as List)
        CustomRecipe.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  Future<void> saveCustomRecipes(List<CustomRecipe> recipes) => _put(
    'custom_recipes',
    jsonEncode(recipes.map((recipe) => recipe.toJson()).toList()),
  );
}
