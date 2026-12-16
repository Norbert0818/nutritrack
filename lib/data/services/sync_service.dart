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
      _ownerId != null && _supabase.auth.currentUser?.id == _ownerId
          ? _ownerId
          : null;

  // --- UPLOAD TO CLOUD ---

  Future<void> syncProfile(UserProfile profile) async {
    final uid = _userId;
    if (uid == null) return;
    await _supabase.from('profiles').upsert({
      'id': uid,
      ...profile.toJson(),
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
      'user_id': uid,
      ...entry.toCloudJson(),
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
    return (rows as List)
        .map((e) => DailyLogEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> upsertCustomFood(CustomFoodItem item) async {
    final uid = _userId;
    if (uid == null) return;
    await _supabase.from('custom_foods').upsert({
      'user_id': uid,
      ...item.toJson(),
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
    return (rows as List)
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
    return (rows as List)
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
          .select('amount_ml')
          .eq('user_id', uid)
          .eq('log_date', dateKey)
          .maybeSingle();
      if (data == null) return null;
      return data['amount_ml'] as int?;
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
        .select('recipe')
        .eq('user_id', uid);
    return [
      for (final row in rows)
        CustomRecipe.fromJson(Map<String, dynamic>.from(row['recipe'])),
    ];
  }
}
