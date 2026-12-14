import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

import '../models/models.dart';

class HiveCache {
  static const _boxName = 'nutritrack_cache';
  Box get _box => Hive.box(_boxName);

  UserProfile loadProfile() {
    final raw = _box.get('profile') as String?;
    if (raw == null) return const UserProfile();
    return UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveProfile(UserProfile profile) async {
    await _box.put('profile', jsonEncode(profile.toJson()));
  }

  Set<String> loadFavoriteIds() {
    final list = _box.get('favorite_ids') as List?;
    return list?.map((e) => e.toString()).toSet() ?? {};
  }

  Future<void> saveFavoriteIds(Set<String> ids) async {
    await _box.put('favorite_ids', ids.toList());
  }

  Set<String> loadExcludedIds() {
    final list = _box.get('excluded_ids') as List?;
    return list?.map((e) => e.toString()).toSet() ?? {};
  }

  Future<void> saveExcludedIds(Set<String> ids) async {
    await _box.put('excluded_ids', ids.toList());
  }

  List<DailyLogEntry> loadDailyLogs(String dateKey) {
    final raw = _box.get('logs_$dateKey') as String?;
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => DailyLogEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> saveDailyLogs(String dateKey, List<DailyLogEntry> logs) async {
    await _box.put(
      'logs_$dateKey',
      jsonEncode(logs.map((e) => e.toJson()).toList()),
    );
  }

  List<WeightLogEntry> loadWeightLogs() {
    final raw = _box.get('weight_logs') as String?;
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => WeightLogEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> saveWeightLogs(List<WeightLogEntry> entries) async {
    await _box.put(
      'weight_logs',
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
  }

  List<CustomFoodItem> loadCustomFoods() {
    final raw = _box.get('custom_foods') as String?;
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => CustomFoodItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> saveCustomFoods(List<CustomFoodItem> items) async {
    await _box.put(
      'custom_foods',
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  int loadWaterMl(String dateKey) {
    return (_box.get('water_$dateKey') as int?) ?? 0;
  }

  Future<void> saveWaterMl(String dateKey, int ml) async {
    await _box.put('water_$dateKey', ml);
  }
}
