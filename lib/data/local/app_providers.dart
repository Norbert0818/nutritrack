import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/utils/profile_targets.dart';
import '../../core/utils/portion_planner.dart';
import '../../core/utils/offer_pricing.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../models/custom_recipe.dart';
import '../services/barcode_service.dart';
import '../services/photo_ai_service.dart';
import '../services/recipe_repository.dart';
import '../services/sync_service.dart';
import 'hive_cache.dart';
import 'auth_providers.dart';
import 'app_language.dart';

// All mutations save locally first. A failed background upload must not
// become an unhandled Future error or prevent using the app offline.
void _queueSync(Future<void> request) {
  unawaited(
    request.catchError((Object error, StackTrace stack) {
      debugPrint('NutriTrack cloud sync failed: $error');
    }),
  );
}

final hiveCacheProvider = Provider<HiveCache>(
      (ref) => HiveCache(accountId: ref.watch(currentAccountProvider)?.id),
);

// Capture the storage handle once. Its global language key is shared by the
// guest and signed-in accounts; changing accounts must not reset the UI locale.
final appLanguageStorageProvider = Provider<HiveCache>(
      (ref) => ref.read(hiveCacheProvider),
);
final appLanguageProvider = StateNotifierProvider<AppLanguageNotifier, String>(
      (ref) => AppLanguageNotifier(ref.watch(appLanguageStorageProvider)),
);

final syncServiceProvider = Provider<SyncService>(
      (ref) => SyncService(
    Supabase.instance.client,
    ownerId: ref.watch(currentAccountProvider)?.id,
  ),
);

final photoAiServiceProvider = Provider<PhotoAiService>(
      (ref) => PhotoAiService(
    Supabase.instance.client,
    auth: ref.watch(authServiceProvider),
  ),
);

final barcodeServiceProvider = Provider<BarcodeService>(
      (ref) => BarcodeService(),
);

final recipeRepositoryProvider = Provider<RecipeRepository>(
      (ref) => RecipeRepository(),
);

final baseRecipesProvider = FutureProvider<List<Recipe>>((ref) {
  return ref.read(recipeRepositoryProvider).loadRecipes();
});
final recipesProvider = FutureProvider<List<Recipe>>((ref) async {
  final custom = ref.watch(customRecipesProvider);
  try {
    return [
      ...await ref.watch(baseRecipesProvider.future),
      ...custom.map((recipe) => recipe.asRecipe),
    ];
  } catch (_) {
    if (custom.isEmpty) rethrow;
    return custom.map((recipe) => recipe.asRecipe).toList();
  }
});

class CustomRecipesNotifier extends StateNotifier<List<CustomRecipe>> {
  final HiveCache cache;
  final SyncService sync;
  CustomRecipesNotifier(this.cache, this.sync)
      : super(cache.loadCustomRecipes());
  Future<void> add(CustomRecipe recipe) async {
    recipe.validate();
    if (state.any((item) => item.id == recipe.id))
      throw const FormatException('Use a new recipe ID');
    final next = [...state, recipe];
    await cache.saveCustomRecipes(next);
    if (mounted) state = next;
    _queueSync(sync.syncCustomRecipe(recipe));
  }
}

final customRecipesProvider =
StateNotifierProvider<CustomRecipesNotifier, List<CustomRecipe>>(
      (ref) => CustomRecipesNotifier(
    ref.watch(hiveCacheProvider),
    ref.watch(syncServiceProvider),
  ),
);

final selectedDateProvider = StateProvider<String>(
      (ref) => DateFormat('yyyy-MM-dd').format(DateTime.now()),
);

/// Bumped whenever multi-day plans are generated so Shopping & calendar dots refresh.
final planVersionProvider = StateProvider<int>((ref) => 0);
final planGeneratingProvider = StateProvider<bool>((ref) => false);

class ProfileSetupNotifier extends StateNotifier<bool> {
  final HiveCache cache;
  ProfileSetupNotifier(this.cache) : super(cache.onboardingComplete);
  Future<void> complete() async {
    await cache.setOnboardingComplete(true);
    if (mounted) state = true;
  }

  Future<void> restoreLegacy() async {
    await cache.restoreLegacyGuest();
    if (mounted) state = cache.onboardingComplete;
  }
}

final profileSetupProvider = StateNotifierProvider<ProfileSetupNotifier, bool>(
      (ref) => ProfileSetupNotifier(ref.watch(hiveCacheProvider)),
);

// Cloud loading is separate from authentication: a missing table must never
// turn a successful login into an apparent password/registration error.
final accountBootstrapProvider = FutureProvider<void>((ref) async {
  final account = ref.watch(currentAccountProvider),
      cache = ref.watch(hiveCacheProvider);
  final sync = ref.watch(syncServiceProvider);
  if (account == null || cache.hasSavedProfile) return;
  var active = true;
  ref.onDispose(() => active = false);
  final values = await Future.wait<Object?>([
    sync.fetchProfile(),
    sync.fetchCustomRecipes(),
  ]).timeout(const Duration(seconds: 15));
  if (!active) return;
  await cache.saveCustomRecipes(values[1] as List<CustomRecipe>);
  if (!active) return;
  ref.invalidate(customRecipesProvider);
  final profile = values[0] as UserProfile?;
  if (profile == null) return;
  ProfileTargets.calculate(profile);
  await cache.saveProfile(ProfileTargets.migrate(profile));
  await cache.setOnboardingComplete(true);
  if (!active) return;
  ref.invalidate(profileProvider);
  ref.invalidate(profileSetupProvider);
});

// User Profile Notifier
class ProfileNotifier extends StateNotifier<UserProfile> {
  final HiveCache _cache;
  final SyncService _sync;
  final Future<void> Function(String)? _changeLanguage;
  Future<void> _profileWrites = Future.value(),
      _profileUploads = Future.value();

  ProfileNotifier(
      this._cache,
      this._sync, {
        String? language,
        Future<void> Function(String)? changeLanguage,
      }) : _changeLanguage = changeLanguage,
        super(
        ProfileTargets.migrate(_cache.loadProfile()).copyWith(lang: language),
      );

  Future<void> update(UserProfile updated) async {
    final next = ProfileTargets.recalculate(updated.copyWith(lang: state.lang));
    state = next;
    final save = _profileWrites
        .catchError((Object _) {})
        .then((_) => _cache.saveProfile(next));
    _profileWrites = save;
    await save;
    _profileUploads = _profileUploads
        .catchError((Object _) {})
        .then((_) => _sync.syncProfile(next));
    _queueSync(_profileUploads);
  }

  void applyLanguage(String lang) {
    if (mounted && state.lang != lang) state = state.copyWith(lang: lang);
  }

  Future<void> setLanguage(String lang) async {
    if (!AppLanguageNotifier.supported.contains(lang))
      throw ArgumentError.value(lang, 'lang');
    if (_changeLanguage != null) return _changeLanguage(lang);
    applyLanguage(lang);
    await _cache.saveAppLanguage(lang);
  }
}

final profileProvider = StateNotifierProvider<ProfileNotifier, UserProfile>((
    ref,
    ) {
  final notifier = ProfileNotifier(
    ref.watch(hiveCacheProvider),
    ref.watch(syncServiceProvider),
    language: ref.read(appLanguageProvider),
    changeLanguage: (lang) =>
        ref.read(appLanguageProvider.notifier).setLanguage(lang),
  );
  ref.listen<String>(
    appLanguageProvider,
        (_, next) => notifier.applyLanguage(next),
  );
  return notifier;
});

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
    ref.watch(hiveCacheProvider),
    ref.watch(syncServiceProvider),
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
    // A photo review can outlive the selected diary day. Keep its explicit date.
    if (entry.logDate != _dateKey) {
      await _cache.saveDailyLogs(entry.logDate, [
        ..._cache
            .loadDailyLogs(entry.logDate)
            .where((item) => item.id != entry.id),
        entry,
      ]);
      _queueSync(_sync.upsertDailyLog(entry));
      return;
    }
    state = [...state.where((item) => item.id != entry.id), entry];
    await _saveAndSync(entry);
  }

  Future<void> replaceEntry(String oldId, DailyLogEntry replacement) async {
    if (replacement.logDate != _dateKey) {
      await _cache.saveDailyLogs(replacement.logDate, [
        for (final item in _cache.loadDailyLogs(replacement.logDate))
          if (item.id == oldId) replacement else item,
      ]);
      _queueSync(_sync.upsertDailyLog(replacement));
      return;
    }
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
    OfferPricing? offerPricing,
    List<IngredientNeed> previousNeeds = const [],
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
      hasOffer: offerPricing?.hasOfferForRecipe,
      offerPreference: offerPricing == null
          ? null
          : (portion, earlier) => offerPricing.preference([
        ...previousNeeds,
        ...OfferPricing.forLogs(retained, allRecipes),
        for (final meal in earlier)
          ...OfferPricing.forPortion(meal.portion),
        ...OfferPricing.forPortion(portion),
      ]),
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
    OfferPricing? offerPricing,
  }) {
    return _generateForDate(
      dateKey: _dateKey,
      allRecipes: allRecipes,
      profile: profile,
      prefs: prefs,
      recentRecipeIds: state.map((e) => e.recipeId).whereType<String>().toSet(),
      random: Random(),
      offerPricing: offerPricing,
    );
  }

  Future<List<String>> generateWeeklyPlan({
    required List<Recipe> allRecipes,
    required UserProfile profile,
    required FoodPrefsState prefs,
    int days = 7,
    OfferPricing? offerPricing,
  }) async {
    if (days < 1 || days > 31) throw ArgumentError.value(days, 'days');
    final start = DateTime.parse(_dateKey);
    final random = Random();
    final recent = <String>{};
    final issues = <String>{};
    final previousNeeds = <IngredientNeed>[];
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
          offerPricing: offerPricing,
          previousNeeds: previousNeeds,
        ),
      );
      if (offerPricing != null)
        previousNeeds.addAll(
          OfferPricing.forLogs(
            _cache.loadDailyLogs(DateFormat('yyyy-MM-dd').format(date)),
            allRecipes,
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
    ref.watch(hiveCacheProvider),
    ref.watch(syncServiceProvider),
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
    ref.watch(hiveCacheProvider),
    ref.watch(syncServiceProvider),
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
    ref.watch(hiveCacheProvider),
    ref.watch(syncServiceProvider),
  ),
);

// Custom Foods Notifier (Saved products, barcodes & AI meals)
class CustomFoodsNotifier extends StateNotifier<List<CustomFoodItem>> {
  final HiveCache _cache;
  final SyncService _sync;

  CustomFoodsNotifier(this._cache, this._sync)
      : super(_cache.loadCustomFoods());

  Future<void> saveFood(CustomFoodItem item) async {
    item.validate();
    final previous = state;
    final updated = [
      item,
      ...state.where(
            (e) =>
        e.id != item.id &&
            (item.barcode == null || e.barcode != item.barcode),
      ),
    ];
    state = updated;
    try {
      await _cache.saveCustomFoods(updated);
    } catch (_) {
      if (mounted && identical(state, updated)) state = previous;
      rethrow;
    }
    for (final duplicate in previous.where(
          (food) =>
      food.id != item.id &&
          item.barcode != null &&
          food.barcode == item.barcode,
    )) {
      _queueSync(_sync.deleteCustomFood(duplicate.id));
    }
    _queueSync(_sync.upsertCustomFood(item));
  }

  Future<void> deleteFood(String id) async {
    final previous = state;
    final updated = state.where((e) => e.id != id).toList();
    state = updated;
    try {
      await _cache.saveCustomFoods(updated);
    } catch (_) {
      if (mounted && identical(state, updated)) state = previous;
      rethrow;
    }
    _queueSync(_sync.deleteCustomFood(id));
  }
}

final customFoodsProvider =
StateNotifierProvider<CustomFoodsNotifier, List<CustomFoodItem>>(
      (ref) => CustomFoodsNotifier(
    ref.watch(hiveCacheProvider),
    ref.watch(syncServiceProvider),
  ),
);
