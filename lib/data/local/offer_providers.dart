import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/offer_pricing.dart';
import '../models/catalogue_offer.dart';
import '../services/catalogue_service.dart';
import 'app_providers.dart';
import 'hive_cache.dart';

final catalogueServiceProvider = Provider<CatalogueService>(
      (ref) => CatalogueService(Supabase.instance.client),
);

class OffersState {
  final OfferPreferences preferences;
  final List<CatalogueOffer> remoteOffers, manualOffers;
  final List<CatalogueStatus> sources;
  final String? lastSync, error;
  final bool refreshing;
  const OffersState({
    this.preferences = const OfferPreferences(),
    this.remoteOffers = const [],
    this.manualOffers = const [],
    this.sources = const [],
    this.lastSync,
    this.error,
    this.refreshing = false,
  });
  List<CatalogueOffer> get offers => [...remoteOffers, ...manualOffers];
  OfferPricing pricing(String fallbackDate) =>
      OfferPricing(offers, preferences, preferences.purchaseDay(fallbackDate));
  List<CatalogueOffer> newFavoriteOffers(String day) => offers
      .where(
        (offer) =>
    offer.availableFor(preferences, day) &&
        preferences.favorites.containsKey(offer.productKey) &&
        !preferences.seenOfferIds.contains(offer.id),
  )
      .toList();
  OffersState copyWith({
    OfferPreferences? preferences,
    List<CatalogueOffer>? remoteOffers,
    List<CatalogueOffer>? manualOffers,
    List<CatalogueStatus>? sources,
    String? lastSync,
    String? error,
    bool? refreshing,
  }) => OffersState(
    preferences: preferences ?? this.preferences,
    remoteOffers: remoteOffers ?? this.remoteOffers,
    manualOffers: manualOffers ?? this.manualOffers,
    sources: sources ?? this.sources,
    lastSync: lastSync ?? this.lastSync,
    error: error,
    refreshing: refreshing ?? this.refreshing,
  );
  factory OffersState.fromJson(Map<String, dynamic> json) => OffersState(
    preferences: OfferPreferences.fromJson(
      Map<String, dynamic>.from(json['preferences'] ?? {}),
    ),
    remoteOffers: [
      for (final item in json['remote_offers'] as List? ?? [])
        CatalogueOffer.fromJson(Map<String, dynamic>.from(item)),
    ],
    manualOffers: [
      for (final item in json['manual_offers'] as List? ?? [])
        CatalogueOffer.fromJson(Map<String, dynamic>.from(item)),
    ],
    sources: [
      for (final item in json['sources'] as List? ?? [])
        CatalogueStatus.fromJson(Map<String, dynamic>.from(item)),
    ],
    lastSync: json['last_sync'] as String?,
  );
  Map<String, dynamic> toJson() => {
    'preferences': preferences.toJson(),
    'remote_offers': remoteOffers.map((item) => item.toJson()).toList(),
    'manual_offers': manualOffers.map((item) => item.toJson()).toList(),
    'sources': sources.map((item) => item.toJson()).toList(),
    'last_sync': lastSync,
  };
}

class OffersNotifier extends StateNotifier<OffersState> {
  final HiveCache _cache;
  final CatalogueService Function() _service;
  OffersNotifier(this._cache, this._service)
      : super(OffersState.fromJson(_cache.loadOfferModule()));

  Future<void> _save(OffersState next) async {
    await _cache.saveOfferModule(next.toJson());
    if (mounted) state = next;
  }

  Future<void> preferences(OfferPreferences preferences) =>
      _save(state.copyWith(preferences: preferences));
  Future<void> toggleFavorite(CatalogueOffer offer) {
    final favorites = Map<String, FavoriteProduct>.of(
      state.preferences.favorites,
    );
    if (favorites.containsKey(offer.productKey)) {
      favorites.remove(offer.productKey);
    } else {
      favorites[offer.productKey] = FavoriteProduct(
        offer.productKey,
        offer.title,
        offer.store,
      );
    }
    return preferences(state.preferences.copyWith(favorites: favorites));
  }

  Future<void> removeFavorite(String key) {
    final favorites = Map<String, FavoriteProduct>.of(
      state.preferences.favorites,
    )..remove(key);
    return preferences(state.preferences.copyWith(favorites: favorites));
  }

  Future<void> assign(ProductIngredientLink link) => preferences(
    state.preferences.copyWith(
      links: [
        ...state.preferences.links.where(
              (item) =>
          !(item.productKey == link.productKey &&
              item.ingredient == link.ingredient),
        ),
        link,
      ],
    ),
  );
  Future<void> removeLink(ProductIngredientLink link) => preferences(
    state.preferences.copyWith(
      links: state.preferences.links.where((item) => item != link).toList(),
    ),
  );
  Future<void> markFavoritesSeen(String day) => preferences(
    state.preferences.copyWith(
      seenOfferIds: {
        ...state.preferences.seenOfferIds,
        ...newlyAvailableIds(day),
      },
    ),
  );
  Iterable<String> newlyAvailableIds(String day) =>
      state.newFavoriteOffers(day).map((e) => e.id);

  Future<void> refresh({bool force = false}) async {
    if (state.refreshing) return;
    final last = DateTime.tryParse(state.lastSync ?? '');
    if (last != null &&
        DateTime.now().difference(last) <
            (force ? const Duration(minutes: 2) : const Duration(hours: 24)))
      return;
    state = state.copyWith(refreshing: true);
    try {
      final result = await _service().download();
      if (!mounted) return;
      await _save(
        state.copyWith(
          remoteOffers: result.offers,
          sources: result.sources,
          lastSync: DateTime.now().toUtc().toIso8601String(),
          refreshing: false,
        ),
      );
    } catch (_) {
      if (mounted)
        state = state.copyWith(
          refreshing: false,
          error: 'catalogue_unavailable',
        );
      // Keep every last successful snapshot on network/schema/server failure.
    }
  }

  Future<void> addManual(CatalogueOffer offer) async {
    offer.validate();
    if (offer.sourceId != 'manual')
      throw const FormatException('Manual source required');
    await _save(
      state.copyWith(
        manualOffers: [
          ...state.manualOffers.where((item) => item.id != offer.id),
          offer,
        ],
      ),
    );
  }

  Future<void> removeManual(String id) => _save(
    state.copyWith(
      manualOffers: state.manualOffers.where((item) => item.id != id).toList(),
    ),
  );

  // A bounded, transactional text import works without paid OCR or storage access.
  // Source URLs and dates remain mandatory. Importing never changes shop settings.
  Future<int> importJson(String text) async {
    if (text.length > 2000000)
      throw const FormatException('Maximum import size: 2 MB');
    final value = jsonDecode(text);
    if (value is! Map ||
        value['schema_version'] != 1 ||
        value['offers'] is! List) {
      throw const FormatException('Expected schema_version: 1 and offers: []');
    }
    final rows = value['offers'] as List;
    if (rows.length > 2000) throw const FormatException('Maximum 2000 offers');
    final parsed = [
      for (final row in rows)
        CatalogueOffer.fromJson({
          ...Map<String, dynamic>.from(row),
          'source_id': 'manual',
          'id': 'manual:${row['id']}',
        }),
    ];
    final merged = {for (final offer in state.manualOffers) offer.id: offer};
    for (final offer in parsed) {
      merged[offer.id] = offer;
    }
    if (merged.length > 4000)
      throw const FormatException('Remove old manual offers first');
    await _save(state.copyWith(manualOffers: merged.values.toList()));
    return parsed.length;
  }
}

final offersProvider = StateNotifierProvider<OffersNotifier, OffersState>(
      (ref) => OffersNotifier(
    ref.watch(hiveCacheProvider),
        () => ref.read(catalogueServiceProvider),
  ),
);
