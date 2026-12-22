import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import '../services/community_product_service.dart';
import 'app_providers.dart';
import 'auth_providers.dart';
import 'hive_cache.dart';

final communityProductServiceProvider = Provider<CommunityProductService>(
      (ref) => CommunityProductService(
    Supabase.instance.client,
    ownerId: ref.watch(currentAccountProvider)?.id,
  ),
);
final communityProductsProvider = FutureProvider.autoDispose
    .family<List<CustomFoodItem>, (String, int)>(
      (ref, query) => ref
      .watch(communityProductServiceProvider)
      .search(query.$1, query.$2)
      .timeout(const Duration(seconds: 15)),
);

class ProductSharingState {
  final Map<String, CustomFoodItem> pending;
  final Map<String, String> outcomes;
  final bool busy, failed;
  const ProductSharingState({
    this.pending = const {},
    this.outcomes = const {},
    this.busy = false,
    this.failed = false,
  });
  factory ProductSharingState.fromJson(Map<String, dynamic> j) =>
      ProductSharingState(
        pending: {
          for (final e in (j['pending'] as Map? ?? {}).entries)
            e.key as String: CustomFoodItem.fromJson(
              Map<String, dynamic>.from(e.value as Map),
            ),
        },
        outcomes: Map<String, String>.from(j['outcomes'] as Map? ?? {}),
      );
  Map<String, dynamic> toJson() => {
    'pending': {for (final e in pending.entries) e.key: e.value.toJson()},
    'outcomes': outcomes,
  };
}

class ProductSharingNotifier extends StateNotifier<ProductSharingState> {
  final HiveCache cache;
  final CommunityProductService service;
  final void Function() refresh;
  Future<void> _writes = Future.value();
  bool _sending = false;
  ProductSharingNotifier(this.cache, this.service, this.refresh)
      : super(ProductSharingState.fromJson(cache.loadProductPublications()));
  Future<void> _commit(
      Future<ProductSharingState> Function(ProductSharingState) change,
      ) {
    final task = _writes.catchError((Object _) {}).then((_) async {
      if (!mounted) return;
      final next = await change(state);
      await cache.saveProductPublications(next.toJson());
      if (mounted) state = next;
    });
    _writes = task;
    return task;
  }

  Future<void> save(
      CustomFoodItem food,
      Future<void> Function() savePersonal,
      ) async {
    food.validate();
    await _commit((old) async {
      await savePersonal();
      return ProductSharingState(
        pending: {...old.pending, food.id: food},
        outcomes: {...old.outcomes}..remove(food.id),
        busy: old.busy,
      );
    });
    if (mounted) unawaited(flush());
  }

  Future<void> flush() async {
    if (_sending || !mounted || cache.accountId == null) return;
    _sending = true;
    state = ProductSharingState(
      pending: state.pending,
      outcomes: state.outcomes,
      busy: true,
    );
    try {
      await _writes;
      while (mounted && state.pending.isNotEmpty) {
        final food = state.pending.values.first,
            sent = jsonEncode(state.pending.values.first.toJson());
        final result = await service
            .publish(food)
            .timeout(const Duration(seconds: 15));
        await _commit((old) async {
          if (jsonEncode(old.pending[food.id]?.toJson()) != sent) return old;
          return ProductSharingState(
            pending: {...old.pending}..remove(food.id),
            outcomes: {...old.outcomes, food.id: result.status},
            busy: true,
          );
        });
        if (mounted) refresh();
      }
    } catch (_) {
      if (mounted)
        state = ProductSharingState(
          pending: state.pending,
          outcomes: state.outcomes,
          busy: true,
          failed: true,
        );
    } finally {
      _sending = false;
      if (mounted) {
        state = ProductSharingState(
          pending: state.pending,
          outcomes: state.outcomes,
          failed: state.failed,
        );
        if (state.pending.isNotEmpty && !state.failed) unawaited(flush());
      }
    }
  }

  Future<void> cancel(String id) => _commit(
        (old) async => ProductSharingState(
      pending: {...old.pending}..remove(id),
      outcomes: {...old.outcomes}..remove(id),
      busy: old.busy,
      failed: old.failed,
    ),
  );
}

final productSharingProvider =
StateNotifierProvider<ProductSharingNotifier, ProductSharingState>((ref) {
  final notifier = ProductSharingNotifier(
    ref.watch(hiveCacheProvider),
    ref.watch(communityProductServiceProvider),
        () => ref.invalidate(communityProductsProvider),
  );
  Future.microtask(notifier.flush);
  return notifier;
});
