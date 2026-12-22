import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/activity.dart';
import '../services/sync_service.dart';
import 'app_providers.dart';
import 'hive_cache.dart';

class ActivityState {
  final Map<String, Map<String, Map<String, dynamic>>> records;
  final Set<String> pending;
  final bool syncing, syncFailed;
  ActivityState({
    required Map<String, Map<String, Map<String, dynamic>>> records,
    Set<String> pending = const {},
    this.syncing = false,
    this.syncFailed = false,
  }) : records = Map.unmodifiable({
    for (final kind in records.entries)
      kind.key: Map<String, Map<String, dynamic>>.unmodifiable({
        for (final row in kind.value.entries)
          row.key: Map<String, dynamic>.unmodifiable(row.value),
      }),
  }),
        pending = Set.unmodifiable(pending);
  factory ActivityState.fromJson(Map<String, dynamic> j) => ActivityState(
    records: {
      for (final kind in SyncService.activityTables.keys)
        kind: {
          for (final row
          in ((j['records'] as Map?)?[kind] as Map? ?? {}).entries)
            row.key as String: Map<String, dynamic>.from(row.value as Map),
        },
    },
    pending: Set<String>.from(j['pending'] as List? ?? const []),
  );
  Map<String, dynamic> toJson() => {
    'records': records,
    'pending': pending.toList(),
  };
  List<ActivityDefinition> get definitions => [
    ...activityPresets,
    for (final row
    in records['definitions']?.values ?? <Map<String, dynamic>>[])
      if (row['deleted'] != true) ActivityDefinition.fromJson(row),
  ];
  Set<String> get favorites => {
    for (final row in records['favorites']?.values ?? <Map<String, dynamic>>[])
      if (row['active'] == true) row['id'] as String,
  };
  List<ActivityEntry> entriesFor(String date) => [
    for (final row in records['entries']?.values ?? <Map<String, dynamic>>[])
      if (row['deleted'] != true && row['date'] == date)
        ActivityEntry.fromJson(row),
  ];
  ActivityState flags({bool? syncing, bool? syncFailed}) => ActivityState(
    records: records,
    pending: pending,
    syncing: syncing ?? this.syncing,
    syncFailed: syncFailed ?? this.syncFailed,
  );
}

class ActivityNotifier extends StateNotifier<ActivityState> {
  final HiveCache cache;
  final SyncService sync;
  Future<void> _writes = Future.value();
  bool _syncing = false;
  int _revision = 0;
  ActivityNotifier(this.cache, this.sync)
      : super(ActivityState.fromJson(cache.loadActivityData()));

  Future<void> _commit(ActivityState Function(ActivityState) change) {
    final task = _writes.catchError((Object _) {}).then((_) async {
      if (!mounted) return;
      final next = change(state);
      if (identical(next, state)) return;
      await cache.saveActivityData(next.toJson());
      if (mounted) {
        state = next;
        _revision++;
      }
    });
    _writes = task;
    return task;
  }

  Future<void> _put(String kind, String id, Map<String, dynamic> data) async {
    await _commit((old) {
      final rows = {
        for (final entry in old.records.entries) entry.key: {...entry.value},
      };
      (rows[kind] ??= {})[id] = data;
      return ActivityState(
        records: rows,
        pending: {...old.pending, '$kind|$id'},
        syncing: old.syncing,
        syncFailed: old.syncFailed,
      );
    });
    if (mounted) unawaited(syncNow());
  }

  Future<void> saveDefinition(ActivityDefinition value) async {
    value.validate();
    if (!value.custom || value.id.startsWith('comp:'))
      throw const FormatException('Custom activities only');
    await _put('definitions', value.id, value.toJson());
  }

  Future<void> removeDefinition(ActivityDefinition value) async {
    if (!value.custom) return;
    await _put('definitions', value.id, {...value.toJson(), 'deleted': true});
  }

  Future<void> toggleFavorite(String id) async {
    await _commit((old) {
      final rows = {
        for (final entry in old.records.entries) entry.key: {...entry.value},
      };
      (rows['favorites'] ??= {})[id] = {
        'id': id,
        'active': !old.favorites.contains(id),
      };
      return ActivityState(
        records: rows,
        pending: {...old.pending, 'favorites|$id'},
        syncing: old.syncing,
        syncFailed: old.syncFailed,
      );
    });
    if (mounted) unawaited(syncNow());
  }

  Future<void> saveEntry(ActivityEntry value) async {
    value.validate();
    await _commit((old) {
      final minutes = old
          .entriesFor(value.date)
          .where((e) => e.id != value.id)
          .fold<double>(value.minutes, (sum, e) => sum + e.minutes);
      if (minutes > 1440)
        throw const FormatException('Daily activity time exceeds 24 hours');
      final rows = {
        for (final entry in old.records.entries) entry.key: {...entry.value},
      };
      (rows['entries'] ??= {})[value.id] = value.toJson();
      return ActivityState(
        records: rows,
        pending: {...old.pending, 'entries|${value.id}'},
        syncing: old.syncing,
        syncFailed: old.syncFailed,
      );
    });
    if (mounted) unawaited(syncNow());
  }

  Future<void> removeEntry(ActivityEntry value) =>
      _put('entries', value.id, {...value.toJson(), 'deleted': true});

  // A persistent outbox survives an app restart, failed upload or logout.
  // Remote responses never overwrite a local edit made while they were loading.
  Future<void> syncNow() async {
    if (_syncing || cache.accountId == null || !mounted) return;
    _syncing = true;
    state = state.flags(syncing: true, syncFailed: false);
    try {
      await _writes;
      while (mounted && state.pending.isNotEmpty) {
        final key = state.pending.first,
            split = state.pending.first.indexOf('|');
        final kind = key.substring(0, split), id = key.substring(split + 1);
        final data = state.records[kind]?[id];
        if (data == null)
          throw const FormatException('Invalid activity outbox');
        final sent = jsonEncode(data);
        final uploaded = await sync
            .upsertActivityRecord(kind, id, data)
            .timeout(const Duration(seconds: 15));
        if (!uploaded) throw StateError('Account unavailable');
        await _commit((old) {
          if (jsonEncode(old.records[kind]?[id]) != sent) return old;
          return ActivityState(
            records: old.records,
            pending: {...old.pending}..remove(key),
            syncing: true,
            syncFailed: false,
          );
        });
      }
      if (!mounted) return;
      final revision = _revision;
      final cloud = await sync.fetchActivityRecords().timeout(
        const Duration(seconds: 20),
      );
      // Validate before persisting any cloud data.
      for (final row
      in cloud['definitions']?.values ?? <Map<String, dynamic>>[]) {
        final definition = ActivityDefinition.fromJson(row);
        if (!definition.custom || definition.id.startsWith('comp:'))
          throw const FormatException('Invalid custom activity');
      }
      for (final row in cloud['entries']?.values ?? <Map<String, dynamic>>[]) {
        ActivityEntry.fromJson(row);
      }
      for (final row
      in cloud['favorites']?.values ?? <Map<String, dynamic>>[]) {
        if (row['active'] is! bool || row['id'] is! String)
          throw const FormatException('Invalid favorite');
      }
      await _commit((old) {
        if (_revision != revision || old.pending.isNotEmpty) return old;
        return ActivityState(
          records: {
            for (final kind in SyncService.activityTables.keys)
              kind: {...?old.records[kind], ...?cloud[kind]},
          },
          syncing: true,
        );
      });
    } catch (_) {
      if (mounted) state = state.flags(syncFailed: true);
    } finally {
      _syncing = false;
      if (mounted) {
        state = state.flags(syncing: false);
        if (state.pending.isNotEmpty && !state.syncFailed) unawaited(syncNow());
      }
    }
  }
}

final activityProvider = StateNotifierProvider<ActivityNotifier, ActivityState>(
      (ref) {
    final notifier = ActivityNotifier(
      ref.watch(hiveCacheProvider),
      ref.watch(syncServiceProvider),
    );
    Future.microtask(() => unawaited(notifier.syncNow()));
    return notifier;
  },
);
