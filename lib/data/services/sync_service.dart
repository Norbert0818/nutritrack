import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';

class CloudFoodPrefs {
  final Set<String> favorites;
  final Set<String> excluded;

  const CloudFoodPrefs({
    required this.favorites,
    required this.excluded,
  });
}

class SyncService {
  final SupabaseClient _supabase;
  SyncService(this._supabase);

  String? get _userId => _supabase.auth.currentUser?.id;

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

  Future<void> syncFoodPrefs(Set<String> favorites, Set<String> excluded) async {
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
      ...entry.toJson(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteDailyLog(String id) async {
    final uid = _userId;
    if (uid == null) return;
    await _supabase
        .from('daily_logs')
        .delete()
        .eq('id', id)
        .eq('user_id', uid);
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
}