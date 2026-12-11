import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/models.dart';

class HiveCache {
  static const _boxName = 'nutritrack_cache';
  Box get _box => Hive.box(_boxName);

  // Profile
  UserProfile loadProfile() {
    final raw = _box.get('profile') as String?;
    if (raw == null) return const UserProfile();
    return UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveProfile(UserProfile profile) async {
    await _box.put('profile', jsonEncode(profile.toJson()));
  }

  // Favorite & Excluded Recipe IDs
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

  // Daily Logs (keyed by YYYY-MM-DD)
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
}