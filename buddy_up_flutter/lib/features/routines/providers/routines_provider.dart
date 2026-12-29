import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/api/envelope.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/cache/cache_provider.dart';
import '../../../core/offline/offline_providers.dart';
import '../../../core/offline/local_notes.dart';
import '../../../core/offline/log_sync.dart';
import '../../../core/offline/offline_sync.dart';
import '../../../core/offline/outbox.dart' show isPendingClientId;
import '../../../data/models/routine.dart';
import '../../../data/repositories/routine_repository.dart';
import '../models/day_log.dart';
import '../models/routine_schedule.dart';
import '../services/routines_reminder_service.dart';

export '../models/day_log.dart';

final routineApiClientProvider = Provider<ApiClient>((_) => ApiClient());

final routineRepositoryProvider = Provider<RoutineRepository>((ref) {
  final dio = ref.watch(routineApiClientProvider).dio;
  return RoutineRepository(dio);
});

class RoutinesState {
  final List<Routine> routines;
  final List<Routine> publicRoutines;
  final Map<String, List<RoutineCheckIn>> checkIns;
  final bool isLoading;
  final String? error;

  /// Most recently loaded/saved day journal entry (for the selected day).
  final DayLogEntry? currentDayLog;

  /// All journal entries for the currently selected day (new backend shape:
  /// multiple entries per day). Empty until a day is loaded.
  final List<DayLogEntry> dayEntries;

  /// Rows the last routines parse had to skip (empty id / malformed).
  /// Debug visibility only — surfaces silently dropped server rows instead
  /// of letting them look like an empty workspace.
  final int parseSkipped;

  const RoutinesState({
    this.routines = const [],
    this.publicRoutines = const [],
    this.checkIns = const {},
    this.isLoading = false,
    this.error,
    this.currentDayLog,
    this.dayEntries = const [],
    this.parseSkipped = 0,
  });

  RoutinesState copyWith({
    List<Routine>? routines,
    List<Routine>? publicRoutines,
    Map<String, List<RoutineCheckIn>>? checkIns,
    bool? isLoading,
    String? error,
    DayLogEntry? currentDayLog,
    List<DayLogEntry>? dayEntries,
    int? parseSkipped,
    bool clearError = false,
    bool clearDayLog = false,
  }) {
    return RoutinesState(
      routines: routines ?? this.routines,
      publicRoutines: publicRoutines ?? this.publicRoutines,
      checkIns: checkIns ?? this.checkIns,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      currentDayLog: clearDayLog ? null : (currentDayLog ?? this.currentDayLog),
      dayEntries: dayEntries ?? (clearDayLog ? const [] : this.dayEntries),
      parseSkipped: parseSkipped ?? this.parseSkipped,
    );
  }
}

class RoutinesNotifier extends Notifier<RoutinesState> {
  static const _pendingKey = 'routines.pending_checkins.v1';
  static const _uuid = Uuid();

  @override
  RoutinesState build() => const RoutinesState();

  RoutineRepository get _repo => ref.read(routineRepositoryProvider);

  String? get _ownerId {
    final auth = ref.read(authProvider);
    return auth.user?.id ?? auth.profile?.userId;
  }

  String get _cacheKey => 'routines_${_ownerId ?? 'anon'}';

  /// Persist the workspace so an offline cold start still shows it.
  Future<void> _saveSnapshot() async {
    try {
      final cache = await ref.read(cacheServiceProvider.future);
      await cache.set(_cacheKey, {
        'routines': [for (final r in state.routines) r.toJson()],
        'check_ins': {
          for (final entry in state.checkIns.entries)
            entry.key: [for (final c in entry.value) c.toJson()],
        },
      });
    } catch (_) {
      // Caching is an optimisation; a failure must not break the feature.
    }
  }

  Future<bool> _restoreSnapshot() async {
    try {
      final cache = await ref.read(cacheServiceProvider.future);
      final hit = await cache.get<Map<String, dynamic>>(_cacheKey);
      if (hit == null) return false;
      final routines = [
        for (final row in (hit['routines'] as List? ?? const []))
          if (row is Map) Routine.fromJson(Map<String, dynamic>.from(row)),
      ];
      final checkIns = <String, List<RoutineCheckIn>>{};
      final rawCheckIns = hit['check_ins'];
      if (rawCheckIns is Map) {
        for (final entry in rawCheckIns.entries) {
          final rows = entry.value;
          if (rows is List) {
            checkIns['${entry.key}'] = [
              for (final row in rows)
                if (row is Map)
                  RoutineCheckIn.fromJson(Map<String, dynamic>.from(row)),
            ];
          }
        }
      }
      state = RoutinesState(routines: routines, checkIns: checkIns);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _queue({
    required String kind,
    required String method,
    required String path,
    Map<String, dynamic> body = const {},
    String? clientId,
    String? tempId,
    String dedupeKey = '',
  }) async {
    final owner = _ownerId;
    if (owner == null) return;
    await ref
        .read(outboxStoreProvider)
        .add(
          ownerId: owner,
          kind: kind,
          method: method,
          path: path,
          body: body,
          clientId: clientId,
          tempId: tempId,
          dedupeKey: dedupeKey,
        );
    await ref.read(offlineSyncServiceProvider).refreshCount(owner);
  }

  String get _todayKey => DateTime.now().toIso8601String().substring(0, 10);

  /// Parses a routines list payload (envelope, bare list, or DRF page).
  /// Malformed rows are skipped individually so one legacy record can never
  /// blank the whole list; [parseRoutinesForTest] exposes this to tests.
  static List<Routine> parseRoutines(dynamic raw) =>
      _parseWithSkipped(raw).routines;

  /// Test alias for [parseRoutines].
  @visibleForTesting
  static List<Routine> parseRoutinesForTest(dynamic raw) => parseRoutines(raw);

  static ({List<Routine> routines, int skipped}) _parseWithSkipped(
    dynamic raw,
  ) {
    // Envelope unwrap (twice) + results/items/routines/records fallback —
    // shared with the rest of the app via envelope.dart. A Dio Response is
    // accepted too, so a valid response can never become an empty screen.
    final items = dataItems(raw);
    final parsed = <Routine>[];
    var skipped = 0;
    for (final item in items) {
      if (item is! Map) {
        skipped++;
        continue;
      }
      try {
        final json = Map<String, dynamic>.from(item);
        // Older deployments returned null for optional text fields. Keep one
        // legacy row from hiding all the valid rows in the response.
        json['id'] = json['id']?.toString() ?? '';
        if ((json['id'] as String).isEmpty) {
          skipped++;
          continue;
        }
        for (final key in const [
          'type',
          'type_label',
          'custom_name',
          'display_name',
          'name',
          'unit',
          'activation',
          'tracking',
          'visibility',
        ]) {
          json[key] ??= '';
        }
        json['reminder_mode'] ??= 'ping';
        if (json['highlights'] is! List) json['highlights'] = <dynamic>[];
        final rawDays = json['days'];
        json['days'] = rawDays is List
            ? rawDays.map((value) => int.tryParse('$value') ?? 0).toList()
            : <int>[];
        final rawReminders = json['reminder_minutes'];
        json['reminder_minutes'] = rawReminders is List
            ? rawReminders.map((value) => int.tryParse('$value') ?? 0).toList()
            : <int>[];
        for (final key in const ['month_of_year', 'day_of_month']) {
          final v = json[key];
          json[key] = v == null ? null : int.tryParse('$v');
        }
        for (final key in const ['holiday_dates', 'special_dates']) {
          final v = json[key];
          json[key] = v is List ? v.map((e) => '$e').toList() : <String>[];
        }
        if (json['status'] == null) json['status'] = 'done';
        for (final key in const [
          'target',
          'sort_order',
          'streak',
          'checkin_count',
        ]) {
          json[key] = int.tryParse('${json[key] ?? 0}') ?? 0;
        }
        // Per-key defaults: a missing/null is_active must default TRUE (a
        // routine the server didn't flag inactive is active); the others
        // default false. Recognised truthy/falsy spellings ('true'/'1'/'yes',
        // 'false'/'0'/'inactive', …) win; anything unrecognised — including
        // an absent key — falls back to the key's default.
        const boolDefaults = <String, bool>{
          'is_active': true,
          'completed_today': false,
          'auto_generated': false,
          'is_owner': true,
          'seeking_partner': false,
        };
        for (final entry in boolDefaults.entries) {
          final key = entry.key;
          final fallback = entry.value;
          final value = json[key];
          json[key] = value is bool
              ? value
              : value is num
              ? value != 0
              : value == null
              ? fallback
              : _boolFromString(value.toString(), fallback);
        }
        parsed.add(Routine.fromJson(json));
      } catch (_) {
        // Skip malformed legacy records rather than blanking the whole list.
        skipped++;
      }
    }
    parsed.sort((a, b) {
      final byOrder = a.sortOrder.compareTo(b.sortOrder);
      if (byOrder != 0) return byOrder;
      return b.createdAt?.compareTo(a.createdAt ?? '') ?? 0;
    });
    return (routines: parsed, skipped: skipped);
  }

  static bool _boolFromString(String value, bool fallback) {
    final normalized = value.trim().toLowerCase();
    if (const {'true', '1', 'yes', 'active'}.contains(normalized)) return true;
    if (const {'false', '0', 'no', 'inactive'}.contains(normalized)) {
      return false;
    }
    return fallback;
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final raw = await _repo.getRoutines();
      // State is set before check-in hydration below, so the list renders
      // even if a logs request hangs or fails.
      final parsed = _parseWithSkipped(raw);
      var routines = parsed.routines;
      // Keep offline-created routines visible until their outbox create syncs.
      if (_ownerId != null) {
        final pending = await ref.read(outboxStoreProvider).pending(_ownerId!);
        final pendingCreates = pending.where((o) => o.kind == 'routine.create' && (o.tempId ?? '').isNotEmpty);
        final serverIds = routines.map((r) => r.id).toSet();
        for (final op in pendingCreates) {
          final tempId = op.tempId!;
          if (serverIds.contains(tempId)) continue;
          Routine? existing;
          for (final r in state.routines) {
            if (r.id == tempId) { existing = r; break; }
          }
          if (existing != null) {
            routines = [existing, ...routines];
            continue;
          }
          try {
            final body = Map<String, dynamic>.from(op.body);
            routines = [
              Routine.fromJson({
                ...body,
                'id': tempId,
                'display_name': (body['custom_name'] ?? '').toString().trim().isNotEmpty
                    ? body['custom_name']
                    : ((body['name'] ?? '').toString().trim().isNotEmpty ? body['name'] : 'Routine'),
                'is_owner': true,
                'created_at': DateTime.now().toIso8601String(),
              }),
              ...routines,
            ];
          } catch (_) {}
        }
      }
      state = state.copyWith(
        routines: routines,
        isLoading: false,
        clearError: true,
        parseSkipped: parsed.skipped,
      );
      // Logs are part of the routine workspace, not a separate analytics
      // screen. Hydrate them immediately so the Logs & notes tab is useful on
      // first open and after a pull-to-refresh.
      await Future.wait(
        state.routines.map((routine) => loadCheckIns(routine.id)),
      );
      await _flushPendingCheckIns();
      // (Re)schedule on-device reminders from the freshest routine list.
      // Best-effort inside the service — never breaks loading.
      await RoutinesReminderService.scheduleForRoutines(state.routines);
      await _saveSnapshot();
    } catch (e) {
      if (await _restoreSnapshot()) return;
      state = state.copyWith(
        isLoading: false,
        error: 'Could not load routines',
      );
    }
  }

  Future<void> loadPublic() async {
    try {
      final raw = await _repo.getPublicRoutines();
      state = state.copyWith(publicRoutines: parseRoutines(raw));
    } catch (_) {
      state = state.copyWith(error: 'Could not load public routines');
    }
  }

  Future<void> loadCheckIns(String routineId) async {
    try {
      final raw = await _repo.getCheckIns(routineId, limit: '50');
      dynamic value = raw is Map ? raw['data'] : raw;
      if (value is Map && value['data'] != null) value = value['data'];
      final list = value is List
          ? value
          : (value is Map
                ? (value['results'] ?? value['items'] ?? value['check_ins'])
                : null);
      final parsed = list is List
          ? list
                .whereType<Map>()
                .map(
                  (e) => RoutineCheckIn.fromJson(Map<String, dynamic>.from(e)),
                )
                .toList()
          : <RoutineCheckIn>[];
      state = state.copyWith(checkIns: {...state.checkIns, routineId: parsed});
    } catch (_) {
      // Logs are supplemental; the routine remains usable when offline.
    }
  }

  Future<bool> createOrUpdate({
    String? existingId,
    required String type,
    String? customName,
    String? name,
    required int target,
    required String unit,
    required List<int> days,
    int? targetDay,
    String? timeOfDay,
    required List<int> reminderMinutes,
    String reminderMode = 'ping',
    required String activation,
    required String tracking,
    String visibility = 'private',
    bool seekingPartner = false,
    int? monthOfYear,
    int? dayOfMonth,
    List<String> holidayDates = const [],
    List<String> specialDates = const [],
  }) async {
    final payload = <String, dynamic>{
      'type': type,
      'name': name ?? '',
      'target': target,
      'unit': unit,
      'days': days,
      'reminder_minutes': reminderMinutes,
      'reminder_mode': reminderMode,
      'activation': activation,
      'tracking': tracking,
      'visibility': visibility,
      'seeking_partner': seekingPartner,
      'custom_name': ?customName,
      'target_day': ?targetDay,
      'time_of_day': ?timeOfDay,
      // Only the fields relevant to the activation ride along; nulls omitted.
      if (activation == 'month' && monthOfYear != null)
        'month_of_year': monthOfYear,
      if (activation == 'month' && dayOfMonth != null)
        'day_of_month': dayOfMonth,
      if (activation == 'holiday' && holidayDates.isNotEmpty)
        'holiday_dates': holidayDates,
      if (activation == 'special' && specialDates.isNotEmpty)
        'special_dates': specialDates,
    };
    try {
      if (existingId != null) {
        await _repo.updateRoutine(existingId, payload);
      } else {
        await _repo.createRoutine(payload);
      }
      await load();
      return true;
    } catch (e) {
      if (isRetryableOutboxError(e) && _ownerId != null) {
        await _queueRoutineSave(existingId: existingId, payload: payload);
        return true;
      }
      // Surface the server's friendly wording (e.g. the one-active-per-type
      // singleton rule) instead of flattening it.
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not save that routine'),
      );
      return false;
    }
  }

  /// Persist a routine save in the outbox and reflect it locally.
  Future<void> _queueRoutineSave({
    required String? existingId,
    required Map<String, dynamic> payload,
  }) async {
    final isNew = existingId == null;
    final clientId = _uuid.v4();
    final body = {...payload, 'client_id': clientId};
    final tempId = isNew ? 'client:$clientId' : null;
    await _queue(
      kind: isNew ? 'routine.create' : 'routine.update',
      method: isNew ? 'POST' : 'PATCH',
      path: isNew
          ? '/countdowns/routines/'
          : '/countdowns/routines/$existingId/',
      body: body,
      clientId: clientId,
      tempId: tempId,
      dedupeKey: isNew ? '' : 'routine.update:$existingId',
    );
    if (isNew) {
      final optimistic = Routine.fromJson({
        ...body,
        'id': tempId,
        'display_name':
            payload['custom_name'] is String &&
                (payload['custom_name'] as String).isNotEmpty
            ? payload['custom_name']
            : (payload['name'] is String &&
                      (payload['name'] as String).isNotEmpty
                  ? payload['name']
                  : 'New routine'),
        'is_owner': true,
        'created_at': DateTime.now().toIso8601String(),
      });
      state = state.copyWith(
        routines: [...state.routines, optimistic],
        error: 'Saved offline — it will sync when you reconnect.',
      );
    } else {
      state = state.copyWith(
        error: 'Saved offline — it will sync when you reconnect.',
      );
    }
    await _saveSnapshot();
  }

  /// Skip today's check-in for [id] (`POST …/checkin/ {skipped: true}`).
  Future<bool> skipCheckIn(String id) async {
    try {
      await _repo.checkIn(id, {'skipped': true});
      await load();
      await loadCheckIns(id);
      return true;
    } catch (e) {
      if (isRetryableOutboxError(e) && _ownerId != null) {
        final clientId = _uuid.v4();
        await _queue(
          kind: 'routine.checkin',
          method: 'POST',
          path: '/countdowns/routines/$id/checkin/',
          body: {'skipped': true, 'client_id': clientId},
          clientId: clientId,
          dedupeKey: 'routine.checkin:$id:$_todayKey',
        );
        state = state.copyWith(
          error: 'Saved offline — it will sync when you reconnect',
        );
        await _saveSnapshot();
        return true;
      }
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not skip that routine'),
      );
      return false;
    }
  }

  /// Undo a check-in (DELETE …/checkins/{checkinId}/), then reload.
  Future<bool> uncheckIn(String id, String checkinId) async {
    try {
      await _repo.deleteCheckIn(id, checkinId);
      await load();
      await loadCheckIns(id);
      return true;
    } catch (e) {
      if (isRetryableOutboxError(e) && _ownerId != null) {
        await _queue(
          kind: 'routine.uncheck',
          method: 'DELETE',
          path: '/countdowns/routines/$id/checkins/$checkinId/',
          dedupeKey: 'routine.uncheck:$checkinId',
        );
        state = state.copyWith(
          checkIns: {
            ...state.checkIns,
            id: [
              for (final row in state.checkIns[id] ?? const <RoutineCheckIn>[])
                if (row.id != checkinId) row,
            ],
          },
          error: 'Saved offline — it will sync when you reconnect',
        );
        await _saveSnapshot();
        return true;
      }
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not undo that check-in'),
      );
      return false;
    }
  }

  /// Toggle public/private via PATCH, then reload.
  Future<bool> updateVisibility(String id, String visibility) async {
    try {
      await _repo.updateRoutine(id, {'visibility': visibility});
      await load();
      return true;
    } catch (e) {
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not change visibility'),
      );
      return false;
    }
  }

  /// Ping an accountability partner about a routine (profile ping endpoint
  /// with `target_type: 'routine'`).
  Future<bool> pingRoutinePartner({
    required String username,
    required String routineId,
    required String message,
  }) async {
    try {
      await ref
          .read(routineApiClientProvider)
          .dio
          .post(
            '/profiles/$username/ping/',
            data: {
              'message': message,
              'target_type': 'routine',
              'target_id': routineId,
            },
          );
      return true;
    } catch (_) {
      return false;
    }
  }

  // ── Day journal ──────────────────────────────────────────────────────────

  /// Normalizes a day-log payload into every entry it carries. The backend
  /// is moving from one log per day (single map) to multiple entries per
  /// day (list); both shapes parse here (see [normalizeDayLogEntries]).
  static List<DayLogEntry> parseDayLogEntries(dynamic raw) =>
      normalizeDayLogEntries(raw);

  @visibleForTesting
  static List<DayLogEntry> parseDayLogEntriesForTest(dynamic raw) =>
      parseDayLogEntries(raw);

  static DayLogEntry? parseDayLog(dynamic raw) {
    final entries = parseDayLogEntries(raw);
    return entries.isEmpty ? null : entries.first;
  }

  @visibleForTesting
  static DayLogEntry? parseDayLogForTest(dynamic raw) => parseDayLog(raw);

  /// All journal entries for [date] (possibly empty). Updates
  /// [RoutinesState.dayEntries] and the legacy [RoutinesState.currentDayLog]
  /// (first entry) so existing readers keep working.
  Future<List<DayLogEntry>> getDayLogEntries(DateTime date) async {
    try {
      final raw = await _repo.getDayLog(routineIsoDate(date));
      final entries = parseDayLogEntries(raw);
      final merged = await _mergeLocalDayLogs(entries, date);
      state = state.copyWith(
        dayEntries: merged,
        currentDayLog: merged.isEmpty ? null : merged.first,
        clearDayLog: merged.isEmpty,
      );
      return merged;
    } catch (_) {
      // Offline: keep showing entries already loaded for this day (including
      // ones created offline) instead of blanking the journal.
      final key = routineIsoDate(date);
      final cached = [
        for (final entry in state.dayEntries)
          if (entry.date == key) entry,
      ];
      return _mergeLocalDayLogs(cached, date);
    }
  }

  /// Legacy single-entry accessor: the first entry for [date], or null.
  Future<DayLogEntry?> getDayLog(DateTime date) async {
    final entries = await getDayLogEntries(date);
    return entries.isEmpty ? null : entries.first;
  }

  Future<List<DayLogEntry>> listDayLogs(DateTime from, DateTime to) async {
    try {
      final raw = await _repo.listDayLogs(
        from: routineIsoDate(from),
        to: routineIsoDate(to),
      );
      return dataList(
        raw,
      ).map(DayLogEntry.fromJson).where((e) => e.id.isNotEmpty).toList();
    } catch (_) {
      return const [];
    }
  }

  /// Creates ONE journal entry for [date] (`POST {date, mood, text}`).
  ///
  /// The backend is changing POST from upsert-per-day to create-entry: the
  /// returned entry is the one to attach captured media to (see
  /// [uploadDayLogMedia]). Falls back to reloading the day and picking the
  /// entry that wasn't there before when the POST response carries no
  /// usable entry body.
  Future<DayLogEntry?> createDayLogEntry({
    required DateTime date,
    String? mood,
    String? text,
  }) async {
    if (await keepNotesLocalEnabled() && _ownerId != null) {
      final entry = DayLogEntry(
        id: 'client:${_uuid.v4()}',
        date: routineIsoDate(date),
        mood: mood,
        text: text ?? '',
        createdAt: DateTime.now().toIso8601String(),
      );
      await ref.read(localNotesStoreProvider).saveDayLog(_ownerId!, {
        'id': entry.id,
        'date': entry.date,
        'mood': entry.mood,
        'text': entry.text,
        'media': const [],
        'created_at': entry.createdAt,
      });
      state = state.copyWith(
        dayEntries: [...state.dayEntries, entry],
        currentDayLog: entry,
      );
      await _saveSnapshot();
      return entry;
    }
    final knownIds = state.dayEntries.map((e) => e.id).toSet();
    try {
      final raw = await _repo.upsertDayLog({
        'date': routineIsoDate(date),
        'mood': ?mood,
        'text': ?text,
      });
      var entry = parseDayLog(raw);
      if (entry == null) {
        final refreshed = await getDayLogEntries(date);
        DayLogEntry? fresh;
        for (final candidate in refreshed) {
          if (!knownIds.contains(candidate.id)) fresh = candidate;
        }
        entry = fresh ?? (refreshed.isEmpty ? null : refreshed.first);
      }
      if (entry != null) {
        final exists = state.dayEntries.any((e) => e.id == entry!.id);
        state = state.copyWith(
          dayEntries: exists ? state.dayEntries : [...state.dayEntries, entry],
          currentDayLog: entry,
        );
      }
      return entry;
    } catch (e) {
      if (isRetryableOutboxError(e) && _ownerId != null) {
        final clientId = _uuid.v4();
        final body = <String, dynamic>{
          'date': routineIsoDate(date),
          'mood': ?mood,
          'text': ?text,
          'client_id': clientId,
        };
        await _queue(
          kind: 'daylog.create',
          method: 'POST',
          path: '/countdowns/day-logs/',
          body: body,
          clientId: clientId,
          tempId: 'client:$clientId',
        );
        final optimistic = DayLogEntry(
          id: 'client:$clientId',
          date: routineIsoDate(date),
          mood: mood,
          text: text ?? '',
          createdAt: DateTime.now().toIso8601String(),
        );
        state = state.copyWith(
          dayEntries: [...state.dayEntries, optimistic],
          currentDayLog: optimistic,
          error: 'Saved offline — it will sync when you reconnect',
        );
        await _saveSnapshot();
        return optimistic;
      }
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not save your day log'),
      );
      return null;
    }
  }

  /// Legacy name for [createDayLogEntry] (POST semantics are changing from
  /// upsert to create on the backend; callers should migrate).
  Future<DayLogEntry?> upsertDayLog({
    required DateTime date,
    String? mood,
    String? text,
  }) => createDayLogEntry(date: date, mood: mood, text: text);

  /// Notes kept only on this device for [date] (routine check-in notes
  /// captured while the keep-local privacy choice is on).
  Future<List<LocalNote>> localNotesForDate(DateTime date) async {
    final owner = _ownerId;
    if (owner == null) return const [];
    final key = routineIsoDate(date);
    final notes = await ref.read(localNotesStoreProvider).notesFor(owner);
    return [
      for (final note in notes)
        if (note.targetType == 'routine' && note.date == key) note,
    ];
  }

  /// Fold device-only day-log entries for [date] into [entries].
  Future<List<DayLogEntry>> _mergeLocalDayLogs(
    List<DayLogEntry> entries,
    DateTime date,
  ) async {
    final owner = _ownerId;
    if (owner == null) return entries;
    final locals = await ref
        .read(localNotesStoreProvider)
        .dayLogsFor(owner, routineIsoDate(date));
    if (locals.isEmpty) return entries;
    final known = entries.map((e) => e.id).toSet();
    final knownClientIds = {
      for (final e in entries)
        if (e.clientId.isNotEmpty) e.clientId,
    };
    return [
      ...entries,
      for (final row in locals)
        if (!known.contains('${row['id']}') &&
            !knownClientIds.contains('${row['client_id'] ?? ''}'))
          DayLogEntry.fromJson(row),
    ];
  }

  /// Attach a locally-kept media preview to the cached entry (and its
  /// device-only copy) so the journal can review it offline.
  Future<void> _attachLocalMediaPreview(String logId, DayMedia media) async {
    final entries = [
      for (final entry in state.dayEntries)
        entry.id == logId
            ? entry.copyWith(media: [...entry.media, media])
            : entry,
    ];
    state = state.copyWith(
      dayEntries: entries,
      currentDayLog: state.currentDayLog?.id == logId
          ? entries.where((e) => e.id == logId).firstOrNull
          : state.currentDayLog,
    );
    final owner = _ownerId;
    if (owner == null) return;
    for (final entry in entries) {
      if (entry.id == logId) {
        await ref.read(localNotesStoreProvider).saveDayLog(owner, {
          ...entry.toJson(),
          if (entry.clientId.isEmpty && entry.id.startsWith('client:'))
            'client_id': entry.id.substring('client:'.length),
          'media': [for (final m in entry.media) m.toJson()],
        });
      }
    }
    await _saveSnapshot();
  }

  Future<bool> uploadDayLogMedia({
    required String logId,
    required String filePath,
    required String kind,
    String caption = '',
    int? durationMs,
    DateTime? capturedAt,
    String? clientId,
    LogSyncMode? syncMode,
  }) async {
    final effectiveClientId =
        clientId ?? 'mobile-${DateTime.now().microsecondsSinceEpoch}';
    final mode = await resolveLogSyncMode(perItem: syncMode);
    if (mode == LogSyncMode.offline && _ownerId != null) {
      final record = await ref
          .read(mediaOutboxQueuerProvider)
          .saveLocalOnly(
            ownerId: _ownerId!,
            targetType: 'daylog_media',
            targetId: logId,
            kind: kind,
            filePath: filePath,
            clientId: effectiveClientId,
            caption: caption,
            durationMs: durationMs,
            capturedAtIso: (capturedAt ?? DateTime.now().toUtc())
                .toIso8601String(),
          );
      if (record != null) {
        await _attachLocalMediaPreview(
          logId,
          DayMedia(
            id: 'client:$effectiveClientId',
            kind: kind,
            fileUrl: record.filePath,
            caption: caption,
            durationMs: durationMs,
            capturedAt: record.capturedAtIso,
            clientId: effectiveClientId,
          ),
        );
      }
      return true;
    }
    try {
      final file = await MultipartFile.fromFile(
        filePath,
        filename: File(filePath).uri.pathSegments.last,
      );
      await _repo.uploadDayLogMedia(
        logId,
        file,
        kind,
        caption,
        '${durationMs ?? 0}',
        (capturedAt ?? DateTime.now().toUtc()).toIso8601String(),
        effectiveClientId,
      );
      // Refresh the cached journal for the entry's date, preserving state.
      final entryDate = _entryDateFor(logId);
      if (entryDate != null) await getDayLogEntries(entryDate);
      if (mode == LogSyncMode.hybrid && _ownerId != null) {
        final record = await ref
            .read(mediaOutboxQueuerProvider)
            .saveLocalOnly(
              ownerId: _ownerId!,
              targetType: 'daylog_media',
              targetId: logId,
              kind: kind,
              filePath: filePath,
              clientId: effectiveClientId,
              caption: caption,
              durationMs: durationMs,
              capturedAtIso: (capturedAt ?? DateTime.now().toUtc())
                  .toIso8601String(),
              mode: LogSyncMode.hybrid,
            );
        if (record != null) {
          await _attachLocalMediaPreview(
            logId,
            DayMedia(
              id: 'client:$effectiveClientId',
              kind: kind,
              fileUrl: record.filePath,
              caption: caption,
              durationMs: durationMs,
              capturedAt: record.capturedAtIso,
              clientId: effectiveClientId,
            ),
          );
        }
      }
      return true;
    } catch (e) {
      if (isRetryableOutboxError(e) && _ownerId != null) {
        final queued = await ref
            .read(mediaOutboxQueuerProvider)
            .queue(
              ownerId: _ownerId,
              kind: 'daylog.media',
              path: '/countdowns/day-logs/$logId/media/',
              filePath: filePath,
              fields: {
                'kind': kind,
                'caption': caption,
                'duration_ms': '${durationMs ?? 0}',
                'captured_at': (capturedAt ?? DateTime.now().toUtc())
                    .toIso8601String(),
                'client_id': effectiveClientId,
              },
              clientId: effectiveClientId,
              mode: mode,
              targetType: 'daylog_media',
              targetId: logId,
              caption: caption,
              durationMs: durationMs,
              capturedAtIso: (capturedAt ?? DateTime.now().toUtc())
                  .toIso8601String(),
            );
        if (queued) {
          state = state.copyWith(
            error: 'Saved offline — it will upload when you reconnect',
          );
          await _saveSnapshot();
          return true;
        }
      }
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not upload that media'),
      );
      return false;
    }
  }

  /// Local (offline-only or hybrid-retained) highlights for [routineId],
  /// merged into the studio list alongside server rows.
  Future<List<RoutineHighlight>> localRoutineHighlights(
    String routineId,
  ) async {
    final owner = _ownerId;
    if (owner == null) return const [];
    final idMap = await ref.read(outboxStoreProvider).idMap();
    final records = await ref
        .read(localMediaLogStoreProvider)
        .recordsFor(owner, 'routine_highlight', routineId, idMap: idMap);
    return [
      for (final record in records)
        RoutineHighlight(
          id: record.serverId.isNotEmpty
              ? record.serverId
              : 'client:${record.clientId}',
          routine: routineId,
          kind: record.kind,
          fileUrl: record.filePath,
          caption: record.caption,
          durationMs: record.durationMs,
          clientId: record.clientId,
          createdAt: record.createdAtMs > 0
              ? DateTime.fromMillisecondsSinceEpoch(
                  record.createdAtMs,
                ).toIso8601String()
              : '',
        ),
    ];
  }

  /// Upload one routine highlight, queueing it when offline.
  ///
  /// Returns true when the server accepted it or it is durably queued. The
  /// queued case leaves [RoutinesState.error] carrying the offline message,
  /// which the sheet shows instead of a generic failure.
  Future<bool> uploadHighlight({
    required String routineId,
    required String filePath,
    required String kind,
    String caption = '',
    int durationMs = 0,
    String? filename,
    LogSyncMode? syncMode,
  }) async {
    final clientId = _uuid.v4();
    final mode = await resolveLogSyncMode(perItem: syncMode);
    if (mode == LogSyncMode.offline && _ownerId != null) {
      await ref
          .read(mediaOutboxQueuerProvider)
          .saveLocalOnly(
            ownerId: _ownerId!,
            targetType: 'routine_highlight',
            targetId: routineId,
            kind: kind,
            filePath: filePath,
            filename: filename,
            clientId: clientId,
            caption: caption,
            durationMs: durationMs,
          );
      state = state.copyWith(
        error: 'Saved on this device only — it never uploads',
      );
      await _saveSnapshot();
      return true;
    }
    try {
      final form = FormData.fromMap(<String, dynamic>{
        'file': await MultipartFile.fromFile(
          filePath,
          filename: filename ?? File(filePath).uri.pathSegments.last,
        ),
        'kind': kind,
        'caption': caption,
        'duration_ms': '$durationMs',
        'client_id': clientId,
      });
      final response = await ref
          .read(routineApiClientProvider)
          .dio
          .post('/countdowns/routines/$routineId/highlights/', data: form);
      if (mode == LogSyncMode.hybrid && _ownerId != null) {
        await ref
            .read(mediaOutboxQueuerProvider)
            .saveLocalOnly(
              ownerId: _ownerId!,
              targetType: 'routine_highlight',
              targetId: routineId,
              kind: kind,
              filePath: filePath,
              filename: filename,
              clientId: clientId,
              caption: caption,
              durationMs: durationMs,
              mode: LogSyncMode.hybrid,
            );
        final data = response.data is Map
            ? (response.data as Map)['data']
            : null;
        if (data is Map && data['id'] != null) {
          await ref
              .read(localMediaLogStoreProvider)
              .markSynced(clientId, '${data['id']}');
        }
      }
      return true;
    } catch (e) {
      if (isRetryableOutboxError(e) && _ownerId != null) {
        final queued = await ref
            .read(mediaOutboxQueuerProvider)
            .queue(
              ownerId: _ownerId,
              kind: 'routine.highlight',
              path: '/countdowns/routines/$routineId/highlights/',
              filePath: filePath,
              filename: filename,
              fields: {
                'kind': kind,
                'caption': caption,
                'duration_ms': '$durationMs',
                'client_id': clientId,
              },
              clientId: clientId,
              mode: mode,
              targetType: 'routine_highlight',
              targetId: routineId,
              caption: caption,
              durationMs: durationMs,
            );
        if (queued) {
          state = state.copyWith(
            error: 'Saved offline — it will upload when you reconnect',
          );
          await _saveSnapshot();
          return true;
        }
      }
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not upload that highlight'),
      );
      return false;
    }
  }

  /// Local date of the cached entry [entryId], if it is loaded.
  DateTime? _entryDateFor(String entryId) {
    for (final entry in state.dayEntries) {
      if (entry.id == entryId) return DateTime.tryParse(entry.date);
    }
    final current = state.currentDayLog;
    return (current != null && current.id == entryId)
        ? DateTime.tryParse(current.date)
        : null;
  }

  /// Deletes ONE journal entry (`DELETE /countdowns/day-logs/{entry_id}/`,
  /// owner-only on the backend). The generated repository has no method for
  /// this route yet, so it goes through the shared Dio client directly.
  /// Optimistically removes the entry locally; restores it on failure.
  Future<bool> deleteDayLogEntry(String entryId) async {
    final previousEntries = state.dayEntries;
    final previousCurrent = state.currentDayLog;
    state = state.copyWith(
      dayEntries: [
        for (final e in state.dayEntries)
          if (e.id != entryId) e,
      ],
      currentDayLog: previousCurrent?.id == entryId ? null : previousCurrent,
      clearDayLog: previousCurrent?.id == entryId,
    );
    try {
      await ref
          .read(routineApiClientProvider)
          .dio
          .delete('/countdowns/day-logs/$entryId/');
      return true;
    } catch (e) {
      state = state.copyWith(
        dayEntries: previousEntries,
        currentDayLog: previousCurrent,
        error: apiErrorMessage(e, fallback: 'Could not delete that entry'),
      );
      return false;
    }
  }

  Future<bool> deleteDayLogMedia(String logId, String mediaId) async {
    try {
      await _repo.deleteDayLogMedia(logId, mediaId);
      // Optimistic local removal across the cached entries, then refresh.
      final entryDate = _entryDateFor(logId);
      state = state.copyWith(
        dayEntries: [
          for (final entry in state.dayEntries)
            entry.id == logId
                ? entry.copyWith(
                    media: entry.media.where((m) => m.id != mediaId).toList(),
                  )
                : entry,
        ],
        currentDayLog: state.currentDayLog?.id == logId
            ? state.currentDayLog!.copyWith(
                media: state.currentDayLog!.media
                    .where((m) => m.id != mediaId)
                    .toList(),
              )
            : state.currentDayLog,
      );
      if (entryDate != null) await getDayLogEntries(entryDate);
      return true;
    } catch (e) {
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not remove that media'),
      );
      return false;
    }
  }

  Future<void> deleteRoutine(String id) async {
    try {
      await _repo.deleteRoutine(id);
      await load();
    } catch (e) {
      if (isRetryableOutboxError(e) && _ownerId != null) {
        await _queue(
          kind: 'routine.delete',
          method: 'DELETE',
          path: '/countdowns/routines/$id/',
          tempId: isPendingClientId(id) ? id : null,
          dedupeKey: 'routine.delete:$id',
        );
        state = state.copyWith(
          routines: [
            for (final routine in state.routines)
              if (routine.id != id) routine,
          ],
          error: 'Deleted on this device — it will sync when you reconnect',
        );
        await _saveSnapshot();
        return;
      }
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not delete that routine'),
      );
    }
  }

  Future<RoutineCheckIn?> checkIn(String id, {int? value, String? note}) async {
    // Privacy choice: the note stays on this device and never uploads; the
    // check-in itself still syncs.
    final keepLocal =
        note != null && note.isNotEmpty && await keepNotesLocalEnabled();
    if (keepLocal && _ownerId != null) {
      await ref
          .read(localNotesStoreProvider)
          .addNote(
            ownerId: _ownerId!,
            targetType: 'routine',
            targetId: id,
            text: note,
            date: _todayKey,
          );
    }
    final payload = <String, dynamic>{
      'value': ?value,
      if (note != null && note.isNotEmpty && !keepLocal) 'note': note,
    };
    try {
      final raw = await _repo.checkIn(id, payload);
      dynamic data = raw is Map ? raw['data'] : null;
      if (data is Map && data['data'] is Map) data = data['data'];
      if (data is! Map && raw is Map) data = raw;
      final checkIn = data is Map && data['check_in'] is Map
          ? Map<String, dynamic>.from(data['check_in'] as Map)
          : null;
      await load();
      await loadCheckIns(id);
      if (checkIn != null) {
        return RoutineCheckIn.fromJson(checkIn);
      }
      return null;
    } catch (_) {
      final clientId = _uuid.v4();
      await _queue(
        kind: 'routine.checkin',
        method: 'POST',
        path: '/countdowns/routines/$id/checkin/',
        body: {...payload, 'client_id': clientId},
        clientId: clientId,
        dedupeKey: 'routine.checkin:$id:$_todayKey',
      );
      _markCompletedToday(id);
      final optimistic = RoutineCheckIn(
        id: 'client:${_uuid.v4()}',
        routine: id,
        value: value,
        note: note ?? '',
        occurredAt: DateTime.now().toIso8601String(),
      );
      state = state.copyWith(
        checkIns: {
          ...state.checkIns,
          id: [optimistic, ...(state.checkIns[id] ?? const [])],
        },
        error: 'Saved offline — it will sync when you reconnect',
      );
      await _saveSnapshot();
      return optimistic;
    }
  }

  void _markCompletedToday(String id) {
    state = state.copyWith(
      routines: [
        for (final routine in state.routines)
          routine.id == id ? routine.copyWith(completedToday: true) : routine,
      ],
    );
  }

  Future<void> _flushPendingCheckIns() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingKey);
    if (raw == null || raw.isEmpty) return;
    List<Map<String, dynamic>> rows;
    try {
      final decoded = jsonDecode(raw);
      rows = decoded is List
          ? decoded
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
          : <Map<String, dynamic>>[];
    } catch (_) {
      await prefs.remove(_pendingKey);
      return;
    }
    final remaining = <Map<String, dynamic>>[];
    for (final row in rows) {
      final id = row['routine_id']?.toString();
      final payload = row['payload'];
      if (id == null || payload is! Map) continue;
      try {
        await _repo.checkIn(id, Map<String, dynamic>.from(payload));
      } catch (_) {
        remaining.add(row);
      }
    }
    if (remaining.isEmpty) {
      await prefs.remove(_pendingKey);
    } else {
      await prefs.setString(_pendingKey, jsonEncode(remaining));
    }
  }

  /// [routines] reordered to match [orderedIds] (sortOrder reassigned by
  /// position). Routines missing from [orderedIds] keep their relative
  /// order after all listed ones. Pure — exposed for tests.
  @visibleForTesting
  static List<Routine> optimisticReorderedRoutines(
    List<Routine> routines,
    List<String> orderedIds,
  ) => reorderedRoutinesWithSortOrder(routines, orderedIds);

  /// Reorders routines by [orderedIds] (FULL active-id order only).
  ///
  /// Optimistically applies the new order locally, then persists it. On
  /// failure the previous order is restored, [RoutinesState.error] carries
  /// the server's message, and the list is reloaded from the server (the
  /// error is re-applied afterwards, since [load] clears it).
  Future<void> reorder(List<String> orderedIds) async {
    final previous = state.routines;
    // Only active routines are reordered/sent; any active routine the
    // caller missed is appended so the payload stays a full permutation.
    final activeIds = previous
        .where((r) => r.isActive)
        .map((r) => r.id)
        .toSet();
    final sendIds = <String>[
      for (final id in orderedIds)
        if (activeIds.contains(id)) id,
      for (final routine in previous)
        if (routine.isActive && !orderedIds.contains(routine.id)) routine.id,
    ];
    state = state.copyWith(
      routines: optimisticReorderedRoutines(previous, sendIds),
      clearError: true,
    );
    try {
      await _repo.reorder({'ordered_ids': sendIds});
      await load();
    } catch (e) {
      if (isRetryableOutboxError(e) && _ownerId != null) {
        await _queue(
          kind: 'routine.reorder',
          method: 'POST',
          path: '/countdowns/routines/reorder/',
          body: {'ordered_ids': sendIds},
          dedupeKey: 'routine.reorder',
        );
        state = state.copyWith(
          error: 'Saved offline — it will sync when you reconnect',
        );
        await _saveSnapshot();
        return;
      }
      final message = apiErrorMessage(
        e,
        fallback: 'Could not save the new order',
      );
      state = state.copyWith(routines: previous, error: message);
      try {
        await load();
      } catch (_) {
        // Keep the rollback + reorder error even if the reload also fails.
      }
      state = state.copyWith(error: message);
    }
  }

  /// Share a routine as a post or story. Returns the created post's type on
  /// success, or null when the server refused; [error] carries the reason.
  Future<String?> shareRoutine(
    String id, {
    required bool asStory,
    required String overlayPosition,
    required String visibility,
    required String body,
    String? mediaUrl,
  }) async {
    try {
      final raw = await _repo.shareRoutine(id, {
        'as_story': asStory,
        'overlay_position': overlayPosition,
        'visibility': visibility,
        'body': body,
        if (mediaUrl != null && mediaUrl.isNotEmpty) 'media_url': mediaUrl,
      });
      final data = raw is Map ? raw['data'] : null;
      return data is Map
          ? '${data['post_type'] ?? (asStory ? 'moment' : 'workout_log')}'
          : null;
    } catch (e) {
      // Keep the server's own wording (e.g. a rejected visibility) instead
      // of flattening it — the share sheet shows provider [error] verbatim.
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not share the routine.'),
      );
      return null;
    }
  }

  /// Join a public / partner-seeking routine. On success the workspace is
  /// reloaded so the routine appears in the main list (as a partner routine).
  Future<bool> joinRoutine(String routineId) async {
    try {
      await _repo.joinRoutine(routineId);
      await load();
      return true;
    } catch (_) {
      state = state.copyWith(error: 'Could not join that routine');
      return false;
    }
  }

  Future<bool> invitePartner(String routineId, String username) async {
    try {
      await _repo.inviteRoutinePartner(routineId, {
        'username': username.trim().replaceFirst('@', ''),
      });
      state = state.copyWith(clearError: true);
      return true;
    } catch (e) {
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not invite that buddy'),
      );
      return false;
    }
  }

  /// Current accountability partners for a routine (raw rows:
  /// `{id, profile_id, username, display_name, avatar_url, status, …}`).
  /// Loaded lazily by the share sheet only — never per card.
  Future<List<Map<String, dynamic>>> getRoutinePartners(
    String routineId,
  ) async {
    try {
      final raw = await _repo.getRoutinePartners(routineId);
      return dataList(raw);
    } catch (e) {
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not load partners'),
      );
      return const [];
    }
  }

  /// Invite several accountability buddies at once via the bulk endpoint
  /// (`POST /countdowns/routines/{id}/partners/bulk/ {usernames}` →
  /// `{data: {invited, errors}}`). Returns how many were invited and any
  /// per-user error strings; [state.error] carries the first failure when
  /// nobody could be invited.
  Future<({int invited, List<String> errors})> inviteRoutinePartnersBulk(
    String routineId,
    List<String> usernames,
  ) async {
    final cleaned = <String>[];
    final seen = <String>{};
    for (final rawName in usernames) {
      final name = rawName.trim().replaceFirst('@', '').trim();
      if (name.isEmpty) continue;
      if (seen.add(name.toLowerCase())) cleaned.add(name);
    }
    if (cleaned.isEmpty) return (invited: 0, errors: const <String>[]);
    try {
      final response = await ref
          .read(routineApiClientProvider)
          .dio
          .post(
            '/countdowns/routines/$routineId/partners/bulk/',
            data: {'usernames': cleaned},
          );
      final data = dataMap(response.data) ?? const <String, dynamic>{};
      final invitedRaw = data['invited'];
      final invited = invitedRaw is List
          ? invitedRaw.length
          : invitedRaw is num
          ? invitedRaw.toInt()
          : 0;
      final errorsRaw = data['errors'];
      final errors = <String>[
        if (errorsRaw is List) ...errorsRaw.map((e) => '$e'),
        if (errorsRaw is Map)
          ...errorsRaw.values.map((e) => e is List ? e.join(' ') : '$e'),
        if (errorsRaw is String && errorsRaw.isNotEmpty) errorsRaw,
      ];
      if (errors.isNotEmpty && invited == 0) {
        state = state.copyWith(error: errors.first);
      } else {
        state = state.copyWith(clearError: true);
      }
      return (invited: invited, errors: errors);
    } catch (e) {
      final message = apiErrorMessage(
        e,
        fallback: 'Could not invite those buddies',
      );
      state = state.copyWith(error: message);
      return (invited: 0, errors: [message]);
    }
  }
}

final routinesProvider = NotifierProvider<RoutinesNotifier, RoutinesState>(
  RoutinesNotifier.new,
);
