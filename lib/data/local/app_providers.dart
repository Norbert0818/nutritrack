import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../services/barcode_service.dart';
import '../services/photo_ai_service.dart';
import '../services/recipe_repository.dart';
import '../services/sync_service.dart';
import 'hive_cache.dart';

// Core service providers
final hiveCacheProvider = Provider<HiveCache>((ref) => HiveCache());

final syncServiceProvider = Provider<SyncService>(
      (ref) => SyncService(Supabase.instance.client),
);

final photoAiServiceProvider = Provider<PhotoAiService>(
      (ref) => PhotoAiService(Supabase.instance.client),
);

final barcodeServiceProvider = Provider<BarcodeService>(
      (ref) => BarcodeService(),
);

final recipeRepositoryProvider = Provider<RecipeRepository>(
      (ref) => RecipeRepository(),
);

final recipesProvider = FutureProvider<List<Recipe>>((ref) {
  return ref.read(recipeRepositoryProvider).loadRecipes();
});

// Active date string (YYYY-MM-DD)
final selectedDateProvider = StateProvider<String>(
      (ref) => DateFormat('yyyy-MM-dd').format(DateTime.now()),
);

// User Profile Notifier
class ProfileNotifier extends StateNotifier<UserProfile> {
  final HiveCache _cache;
  final SyncService _sync;

  ProfileNotifier(this._cache, this._sync) : super(_cache.loadProfile());

  Future<void> update(UserProfile updated) async {
    state = updated;
    await _cache.saveProfile(updated);
    _sync.syncProfile(updated); // Background sync
  }

  Future<void> setLanguage(String lang) => update(state.copyWith(lang: lang));
}

final profileProvider = StateNotifierProvider<ProfileNotifier, UserProfile>(
      (ref) => ProfileNotifier(
    ref.read(hiveCacheProvider),
    ref.read(syncServiceProvider),
  ),
);

// Food Preferences (Favorites & Excluded)
class FoodPrefsState {
  final Set<String> favorites;
  final Set<String> excluded;

  const FoodPrefsState({
    required this.favorites,
    required this.excluded,
  });
}

class FoodPrefsNotifier extends StateNotifier<FoodPrefsState> {
  final HiveCache _cache;
  final SyncService _sync;

  FoodPrefsNotifier(this._cache, this._sync)
      : super(
    FoodPrefsState(
      favorites: _cache.loadFavoriteIds(),
      excluded: _cache.loadExcludedIds(),
    ),
  );

  Future<void> toggleFavorite(String recipeId) async {
    final favs = Set<String>.from(state.favorites);
    final excl = Set<String>.from(state.excluded);

    if (favs.contains(recipeId)) {
      favs.remove(recipeId);
    } else {
      favs.add(recipeId);
      excl.remove(recipeId);
    }

    state = FoodPrefsState(favorites: favs, excluded: excl);
    await _cache.saveFavoriteIds(favs);
    await _cache.saveExcludedIds(excl);
    _sync.syncFoodPrefs(favs, excl);
  }

  Future<void> toggleExcluded(String recipeId) async {
    final favs = Set<String>.from(state.favorites);
    final excl = Set<String>.from(state.excluded);

    if (excl.contains(recipeId)) {
      excl.remove(recipeId);
    } else {
      excl.add(recipeId);
      favs.remove(recipeId);
    }

    state = FoodPrefsState(favorites: favs, excluded: excl);
    await _cache.saveFavoriteIds(favs);
    await _cache.saveExcludedIds(excl);
    _sync.syncFoodPrefs(favs, excl);
  }
}

final foodPrefsProvider =
StateNotifierProvider<FoodPrefsNotifier, FoodPrefsState>(
      (ref) => FoodPrefsNotifier(
    ref.read(hiveCacheProvider),
    ref.read(syncServiceProvider),
  ),
);

// Daily Logs Notifier
class DailyLogsNotifier extends StateNotifier<List<DailyLogEntry>> {
  final HiveCache _cache;
  final SyncService _sync;
  final String _dateKey;
  final _uuid = const Uuid();

  DailyLogsNotifier(this._cache, this._sync, this._dateKey)
      : super(_cache.loadDailyLogs(_dateKey));

  Future<void> _saveAndSync(DailyLogEntry changed) async {
    await _cache.saveDailyLogs(_dateKey, state);
    _sync.upsertDailyLog(changed);
  }

  Future<void> toggleConsumed(String id) async {
    DailyLogEntry? updatedItem;
    state = [
      for (final item in state)
        if (item.id == id)
          updatedItem = item.copyWith(consumed: !item.consumed)
        else
          item,
    ];
    if (updatedItem != null) {
      await _saveAndSync(updatedItem);
    }
  }

  Future<void> addEntry(DailyLogEntry entry) async {
    state = [...state, entry];
    await _saveAndSync(entry);
  }

  Future<void> replaceEntry(String oldId, DailyLogEntry replacement) async {
    state = [
      for (final item in state)
        if (item.id == oldId) replacement else item,
    ];
    await _saveAndSync(replacement);
  }

  Future<void> removeEntry(String id) async {
    state = state.where((e) => e.id != id).toList();
    await _cache.saveDailyLogs(_dateKey, state);
    _sync.deleteDailyLog(id);
  }

  /// Generates a 4-meal daily plan dynamically scaled to the user's calorie target.
  Future<void> generateDailyPlan({
    required List<Recipe> allRecipes,
    required UserProfile profile,
    required FoodPrefsState prefs,
  }) async {
    final rng = Random();
    const slots = ['breakfast', 'lunch', 'snack', 'dinner'];
    final picked = <Recipe>[];

    for (final slot in slots) {
      final pool = allRecipes
          .where((r) => r.mealType == slot && !prefs.excluded.contains(r.id))
          .toList();
      if (pool.isEmpty) continue;

      final favPool =
      pool.where((r) => prefs.favorites.contains(r.id)).toList();
      final sourcePool = favPool.isNotEmpty ? favPool : pool;
      picked.add(sourcePool[rng.nextInt(sourcePool.length)]);
    }

    if (picked.isEmpty) return;

    final baseTotalKcal =
    picked.fold<int>(0, (sum, r) => sum + r.baseCalories).clamp(1, 99999);
    final scale = (profile.targetKcal / baseTotalKcal).clamp(0.55, 2.3);

    // Keep any manually added extra items, replace planned slots
    final extras = state.where((e) => e.mealSlot == 'extra').toList();
    final generated = picked.map((recipe) {
      return DailyLogEntry(
        id: _uuid.v4(),
        logDate: _dateKey,
        mealSlot: recipe.mealType,
        source: 'plan',
        recipeId: recipe.id,
        title: recipe.title.of(profile.lang),
        scaleFactor: double.parse(scale.toStringAsFixed(2)),
        calories: (recipe.baseCalories * scale).round(),
        protein: double.parse((recipe.baseProtein * scale).toStringAsFixed(1)),
        carbs: double.parse((recipe.baseCarbs * scale).toStringAsFixed(1)),
        fat: double.parse((recipe.baseFat * scale).toStringAsFixed(1)),
        consumed: false,
      );
    }).toList();

    state = [...generated, ...extras];
    await _cache.saveDailyLogs(_dateKey, state);
    for (final entry in generated) {
      _sync.upsertDailyLog(entry);
    }
  }
}

final dailyLogsProvider =
StateNotifierProvider<DailyLogsNotifier, List<DailyLogEntry>>((ref) {
  final dateKey = ref.watch(selectedDateProvider);
  return DailyLogsNotifier(
    ref.read(hiveCacheProvider),
    ref.read(syncServiceProvider),
    dateKey,
  );
});