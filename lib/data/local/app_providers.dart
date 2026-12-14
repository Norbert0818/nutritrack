import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/utils/profile_targets.dart';
import '../../core/utils/portion_planner.dart';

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

// All mutations save locally first. A failed background upload must not
// become an unhandled Future error or prevent using the app offline.
void _queueSync(Future<void> request) {
  unawaited(
    request.catchError((Object error, StackTrace stack) {
      debugPrint('NutriTrack cloud sync failed: $error');
    }),
  );
}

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

final selectedDateProvider = StateProvider<String>(
      (ref) => DateFormat('yyyy-MM-dd').format(DateTime.now()),
);

/// Bumped whenever multi-day plans are generated so Shopping & calendar dots refresh.
final planVersionProvider = StateProvider<int>((ref) => 0);
final planGeneratingProvider = StateProvider<bool>((ref) => false);

// User Profile Notifier
class ProfileNotifier extends StateNotifier<UserProfile> {
  final HiveCache _cache;
  final SyncService _sync;

  ProfileNotifier(this._cache, this._sync)
      : super(ProfileTargets.migrate(_cache.loadProfile()));

  Future<void> update(UserProfile updated) async {
    state = ProfileTargets.recalculate(updated);
    await _cache.saveProfile(state);
    _queueSync(_sync.syncProfile(state));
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

  const FoodPrefsState({required this.favorites, required this.excluded});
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
    _queueSync(_sync.syncFoodPrefs(favs, excl));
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
    _queueSync(_sync.syncFoodPrefs(favs, excl));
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
    _queueSync(_sync.upsertDailyLog(changed));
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
    _queueSync(_sync.deleteDailyLog(id));
  }

  Future<List<String>> _generateForDate({
    required String dateKey,
    required List<Recipe> allRecipes,
    required UserProfile profile,
    required FoodPrefsState prefs,
    required Set<String> recentRecipeIds,
    required Random random,
  }) async {
    final existing = dateKey == _dateKey
        ? state
        : _cache.loadDailyLogs(dateKey);
    final retained = existing
        .where((e) => e.consumed || e.mealSlot == 'extra' || e.source != 'plan')
        .toList();
    final result = MealPlanner.generate(
      recipes: allRecipes,
      profile: profile,
      favorites: prefs.favorites,
      excluded: prefs.excluded,
      retained: retained,
      recentRecipeIds: recentRecipeIds,
      random: random,
    );
    // Missing all candidates is an input problem: preserve the existing day.
    if (result.meals.isEmpty &&
        result.issues.any((issue) => issue.startsWith('missing_slot:'))) {
      return result.issues;
    }
    final generated = result.meals
        .map(
          (meal) => meal.portion.toLog(
        id: _uuid.v4(),
        date: dateKey,
        slot: meal.slot,
        lang: profile.lang,
      ),
    )
        .toList();
    recentRecipeIds.addAll(result.meals.map((meal) => meal.portion.recipe.id));
    final combined = [...retained, ...generated];
    final order = MealSchedule.slots(
      profile.mealsPerDay,
    ).map((slot) => slot.key).toList();
    int rank(DailyLogEntry e) =>
        order.contains(e.mealSlot) ? order.indexOf(e.mealSlot) : 99;
    combined.sort((a, b) => rank(a).compareTo(rank(b)));
    await _cache.saveDailyLogs(dateKey, combined);
    if (dateKey == _dateKey) state = combined;
    final ids = combined.map((e) => e.id).toSet();
    for (final old in existing.where((e) => !ids.contains(e.id))) {
      _queueSync(_sync.deleteDailyLog(old.id));
    }
    for (final entry in generated) {
      _queueSync(_sync.upsertDailyLog(entry));
    }
    return result.issues;
  }

  Future<List<String>> generateDailyPlan({
    required List<Recipe> allRecipes,
    required UserProfile profile,
    required FoodPrefsState prefs,
  }) {
    return _generateForDate(
      dateKey: _dateKey,
      allRecipes: allRecipes,
      profile: profile,
      prefs: prefs,
      recentRecipeIds: state.map((e) => e.recipeId).whereType<String>().toSet(),
      random: Random(),
    );
  }

  Future<List<String>> generateWeeklyPlan({
    required List<Recipe> allRecipes,
    required UserProfile profile,
    required FoodPrefsState prefs,
    int days = 7,
  }) async {
    if (days < 1 || days > 31) throw ArgumentError.value(days, 'days');
    final start = DateTime.parse(_dateKey);
    final random = Random();
    final recent = <String>{};
    final issues = <String>{};
    for (var i = 0; i < days; i++) {
      final date = DateTime(start.year, start.month, start.day + i);
      issues.addAll(
        await _generateForDate(
          dateKey: DateFormat('yyyy-MM-dd').format(date),
          allRecipes: allRecipes,
          profile: profile,
          prefs: prefs,
          recentRecipeIds: recent,
          random: random,
        ),
      );
    }
    return issues.toList();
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

// Water Intake Notifier (in milliliters per selected date)
class WaterIntakeNotifier extends StateNotifier<int> {
  final HiveCache _cache;
  final SyncService _sync;
  final String _dateKey;

  WaterIntakeNotifier(this._cache, this._sync, this._dateKey)
      : super(_cache.loadWaterMl(_dateKey));

  Future<void> addWater(int deltaMl) async {
    final next = (state + deltaMl).clamp(0, 10000);
    state = next;
    await _cache.saveWaterMl(_dateKey, next);
    _queueSync(_sync.upsertWaterLog(_dateKey, next));
  }

  Future<void> setWater(int ml) async {
    final next = ml.clamp(0, 10000);
    state = next;
    await _cache.saveWaterMl(_dateKey, next);
    _queueSync(_sync.upsertWaterLog(_dateKey, next));
  }
}

final waterIntakeProvider = StateNotifierProvider<WaterIntakeNotifier, int>((
    ref,
    ) {
  final dateKey = ref.watch(selectedDateProvider);
  return WaterIntakeNotifier(
    ref.read(hiveCacheProvider),
    ref.read(syncServiceProvider),
    dateKey,
  );
});

// Weight Logs Notifier
class WeightLogsNotifier extends StateNotifier<List<WeightLogEntry>> {
  final HiveCache _cache;
  final SyncService _sync;
  final _uuid = const Uuid();

  WeightLogsNotifier(this._cache, this._sync) : super(_cache.loadWeightLogs());

  Future<void> logWeight(String dateKey, double weightKg) async {
    final existingIndex = state.indexWhere((e) => e.logDate == dateKey);
    final entry = WeightLogEntry(
      id: existingIndex >= 0 ? state[existingIndex].id : _uuid.v4(),
      logDate: dateKey,
      weightKg: double.parse(weightKg.toStringAsFixed(1)),
    );

    final updated = [...state];
    if (existingIndex >= 0) {
      updated[existingIndex] = entry;
    } else {
      updated.add(entry);
    }
    updated.sort((a, b) => a.logDate.compareTo(b.logDate));

    state = updated;
    await _cache.saveWeightLogs(state);
    _queueSync(_sync.upsertWeightLog(entry));
  }
}

final weightLogsProvider =
StateNotifierProvider<WeightLogsNotifier, List<WeightLogEntry>>(
      (ref) => WeightLogsNotifier(
    ref.read(hiveCacheProvider),
    ref.read(syncServiceProvider),
  ),
);

// Custom Foods Notifier (Saved products, barcodes & AI meals)
class CustomFoodsNotifier extends StateNotifier<List<CustomFoodItem>> {
  final HiveCache _cache;
  final SyncService _sync;

  CustomFoodsNotifier(this._cache, this._sync)
      : super(_cache.loadCustomFoods());

  Future<void> saveFood(CustomFoodItem item) async {
    final updated = [
      item,
      ...state.where(
            (e) =>
        e.id != item.id &&
            (item.barcode == null || e.barcode != item.barcode),
      ),
    ];
    state = updated;
    await _cache.saveCustomFoods(state);
    _queueSync(_sync.upsertCustomFood(item));
  }

  Future<void> deleteFood(String id) async {
    state = state.where((e) => e.id != id).toList();
    await _cache.saveCustomFoods(state);
    _queueSync(_sync.deleteCustomFood(id));
  }
}

final customFoodsProvider =
StateNotifierProvider<CustomFoodsNotifier, List<CustomFoodItem>>(
      (ref) => CustomFoodsNotifier(
    ref.read(hiveCacheProvider),
    ref.read(syncServiceProvider),
  ),
);
