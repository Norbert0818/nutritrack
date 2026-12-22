import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import '../models/custom_recipe.dart';

class CloudFoodPrefs {
  final Set<String> favorites;
  final Set<String> excluded;

  const CloudFoodPrefs({required this.favorites, required this.excluded});
}

class SyncService {
  final SupabaseClient _supabase;
  final String? _ownerId;
  SyncService(this._supabase, {String? ownerId}) : _ownerId = ownerId;

  String? get _userId =>
      _ownerId != null &&
          _supabase.auth.currentSession != null &&
          !_supabase.auth.currentSession!.isExpired &&
          !_supabase.auth.currentSession!.user.isAnonymous &&
          _supabase.auth.currentSession!.user.id == _ownerId
          ? _ownerId
          : null;

  void _requireOwner(String uid, Map<String, dynamic> row, String column) {
    if (_userId != uid || row[column] != uid) {
      throw const CloudOwnershipException();
    }
  }

  List<Map<String, dynamic>> _ownedRows(String uid, List<dynamic> rows) {
    if (_userId != uid) throw const CloudOwnershipException();
    return [
      for (final value in rows)
        (() {
          final row = Map<String, dynamic>.from(value as Map);
          _requireOwner(uid, row, 'user_id');
          return row;
        })(),
    ];
  }

  // --- UPLOAD TO CLOUD ---

  static const activityTables = {
    'definitions': 'activity_definitions',
    'favorites': 'activity_favorites',
    'entries': 'activity_entries',
  };

  Future<bool> upsertActivityRecord(
      String kind,
      String id,
      Map<String, dynamic> data,
      ) async {
    final uid = _userId, table = activityTables[kind];
    if (uid == null) return false;
    if (table == null || data['id'] != id)
      throw const FormatException('Invalid activity record');
    await _supabase.from(table).upsert({
      'user_id': uid,
      'id': id,
      'data': data,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id,id');
    if (_userId != uid) throw const CloudOwnershipException();
    return true;
  }

  Future<Map<String, Map<String, Map<String, dynamic>>>>
  fetchActivityRecords() async {
    final uid = _userId;
    if (uid == null) return {};
    final result = <String, Map<String, Map<String, dynamic>>>{};
    for (final entry in activityTables.entries) {
      final records = <String, Map<String, dynamic>>{};
      var offset = 0;
      while (true) {
        final page = await _supabase
            .from(entry.value)
            .select('user_id,id,data')
            .eq('user_id', uid)
            .order('id')
            .range(offset, offset + 999);
        final owned = _ownedRows(uid, page);
        for (final row in owned) {
          final data = Map<String, dynamic>.from(row['data'] as Map);
          if (data['id'] != row['id'])
            throw const FormatException('Invalid activity record');
          records[row['id'] as String] = data;
        }
        if (page.length < 1000) break;
        offset += 1000;
      }
      result[entry.key] = records;
    }
    return result;
  }

  Future<void> syncProfile(UserProfile profile) async {
    final uid = _userId;
    if (uid == null) return;
    await _supabase.from('profiles').upsert({
      ...profile.toJson(),
      'id': uid,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> syncFoodPrefs(
      Set<String> favorites,
      Set<String> excluded,
      ) async {
    final uid = _userId;
    if (uid == null) return;
    await _supabase.from('user_food_prefs').upsert({
      'user_id': uid,
      'favorite_ids': favorites.toList(),
      'excluded_ids': excluded.toList(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> upsertDailyLog(DailyLogEntry entry) async {
    final uid = _userId;
    if (uid == null) return;
    await _supabase.from('daily_logs').upsert({
      ...entry.toCloudJson(),
      'user_id': uid,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteDailyLog(String id) async {
    final uid = _userId;
    if (uid == null) return;
    await _supabase.from('daily_logs').delete().eq('id', id).eq('user_id', uid);
  }

  // --- DOWNLOAD FROM CLOUD ---

  Future<UserProfile?> fetchProfile() async {
    final uid = _userId;
    if (uid == null) return null;
    final data = await _supabase
        .from('profiles')
        .select()
        .eq('id', uid)
        .maybeSingle();
    if (data == null) return null;
    _requireOwner(uid, data, 'id');
    if ([
      'height_cm',
      'weight_kg',
      'age',
      'gender',
      'activity_level',
    ].any((key) => data[key] == null))
      return null;
    return UserProfile.fromJson(Map<String, dynamic>.from(data));
  }

  Future<CloudFoodPrefs?> fetchFoodPrefs() async {
    final uid = _userId;
    if (uid == null) return null;
    final data = await _supabase
        .from('user_food_prefs')
        .select()
        .eq('user_id', uid)
        .maybeSingle();
    if (data == null) return null;
    _requireOwner(uid, data, 'user_id');
    return CloudFoodPrefs(
      favorites: Set<String>.from(data['favorite_ids'] ?? const []),
      excluded: Set<String>.from(data['excluded_ids'] ?? const []),
    );
  }

  Future<List<DailyLogEntry>> fetchDailyLogs(String dateKey) async {
    final uid = _userId;
    if (uid == null) return [];
    final rows = await _supabase
        .from('daily_logs')
        .select()
        .eq('user_id', uid)
        .eq('log_date', dateKey)
        .order('created_at');
    return _ownedRows(
      uid,
      rows,
    ).map((e) => DailyLogEntry.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<void> upsertCustomFood(CustomFoodItem item) async {
    final uid = _userId;
    if (uid == null) return;
    await _supabase.from('custom_foods').upsert({
      ...item.toJson(),
      'user_id': uid,
    });
  }

  Future<void> deleteCustomFood(String id) async {
    final uid = _userId;
    if (uid == null) return;
    await _supabase
        .from('custom_foods')
        .delete()
        .eq('id', id)
        .eq('user_id', uid);
  }

  Future<List<CustomFoodItem>> fetchCustomFoods() async {
    final uid = _userId;
    if (uid == null) return [];
    final rows = await _supabase
        .from('custom_foods')
        .select()
        .eq('user_id', uid)
        .order('created_at', ascending: false);
    return _ownedRows(uid, rows)
        .map((e) => CustomFoodItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> upsertWeightLog(WeightLogEntry entry) async {
    final uid = _userId;
    if (uid == null) return;
    await _supabase.from('weight_logs').upsert({
      'id': entry.id,
      'user_id': uid,
      'log_date': entry.logDate,
      'weight_kg': entry.weightKg,
    }, onConflict: 'user_id,log_date');
  }

  Future<List<WeightLogEntry>> fetchWeightLogs() async {
    final uid = _userId;
    if (uid == null) return [];
    final rows = await _supabase
        .from('weight_logs')
        .select()
        .eq('user_id', uid)
        .order('log_date');
    return _ownedRows(uid, rows)
        .map((e) => WeightLogEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> upsertWaterLog(String dateKey, int amountMl) async {
    final uid = _userId;
    if (uid == null) return;
    try {
      await _supabase.from('water_logs').upsert({
        'user_id': uid,
        'log_date': dateKey,
        'amount_ml': amountMl,
        'updated_at': DateTime.now().toIso8601String(),
      }, onConflict: 'user_id,log_date');
    } catch (_) {
      // Safe fallback if water_logs table is not yet created
    }
  }

  Future<int?> fetchWaterLog(String dateKey) async {
    final uid = _userId;
    if (uid == null) return null;
    try {
      final data = await _supabase
          .from('water_logs')
          .select('user_id,amount_ml')
          .eq('user_id', uid)
          .eq('log_date', dateKey)
          .maybeSingle();
      if (data == null) return null;
      _requireOwner(uid, data, 'user_id');
      return data['amount_ml'] as int?;
    } on CloudOwnershipException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  Future<void> syncCustomRecipe(CustomRecipe recipe) async {
    final uid = _userId;
    if (uid == null) return;
    await _supabase.from('custom_recipes').upsert({
      'id': recipe.id,
      'user_id': uid,
      'recipe': recipe.toJson(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<List<CustomRecipe>> fetchCustomRecipes() async {
    final uid = _userId;
    if (uid == null) return [];
    final rows = await _supabase
        .from('custom_recipes')
        .select('user_id,recipe')
        .eq('user_id', uid);
    return [
      for (final row in _ownedRows(uid, rows))
        CustomRecipe.fromJson(Map<String, dynamic>.from(row['recipe'])),
    ];
  }
}

class CloudOwnershipException implements Exception {
  const CloudOwnershipException();
  @override
  String toString() => 'cloud_account_mismatch';
}
