import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/api/envelope.dart';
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
    this.parseSkipped = 0,
  });

  RoutinesState copyWith({
    List<Routine>? routines,
    List<Routine>? publicRoutines,
    Map<String, List<RoutineCheckIn>>? checkIns,
    bool? isLoading,
    String? error,
    DayLogEntry? currentDayLog,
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
      parseSkipped: parseSkipped ?? this.parseSkipped,
    );
  }
}

class RoutinesNotifier extends Notifier<RoutinesState> {
  static const _pendingKey = 'routines.pending_checkins.v1';

  @override
  RoutinesState build() => const RoutinesState();

  RoutineRepository get _repo => ref.read(routineRepositoryProvider);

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
      state = state.copyWith(
        routines: parsed.routines,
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
    } catch (e) {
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
      // Surface the server's friendly wording (e.g. the one-active-per-type
      // singleton rule) instead of flattening it.
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not save that routine'),
      );
      return false;
    }
  }

  /// Skip today's check-in for [id] (`POST …/checkin/ {skipped: true}`).
  Future<bool> skipCheckIn(String id) async {
    try {
      await _repo.checkIn(id, {'skipped': true});
      await load();
      await loadCheckIns(id);
      return true;
    } catch (e) {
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

  static DayLogEntry? parseDayLog(dynamic raw) {
    dynamic value = raw is Map ? raw['data'] : raw;
    if (value is Map && value['data'] != null) value = value['data'];
    if (value is Map && value['log'] != null) value = value['log'];
    if (value is! Map || value.isEmpty) return null;
    try {
      return DayLogEntry.fromJson(Map<String, dynamic>.from(value));
    } catch (_) {
      return null;
    }
  }

  @visibleForTesting
  static DayLogEntry? parseDayLogForTest(dynamic raw) => parseDayLog(raw);

  Future<DayLogEntry?> getDayLog(DateTime date) async {
    try {
      final raw = await _repo.getDayLog(routineIsoDate(date));
      final log = parseDayLog(raw);
      state = log == null
          ? state.copyWith(clearDayLog: true)
          : state.copyWith(currentDayLog: log);
      return log;
    } catch (_) {
      return null;
    }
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

  Future<DayLogEntry?> upsertDayLog({
    required DateTime date,
    String? mood,
    String? text,
  }) async {
    try {
      final raw = await _repo.upsertDayLog({
        'date': routineIsoDate(date),
        'mood': ?mood,
        'text': ?text,
      });
      final log = parseDayLog(raw) ?? await getDayLog(date);
      if (log != null) state = state.copyWith(currentDayLog: log);
      return log;
    } catch (e) {
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not save your day log'),
      );
      return null;
    }
  }

  Future<bool> uploadDayLogMedia({
    required String logId,
    required String filePath,
    required String kind,
    String caption = '',
    int? durationMs,
    DateTime? capturedAt,
    String? clientId,
  }) async {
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
        clientId ?? 'mobile-${DateTime.now().microsecondsSinceEpoch}',
      );
      // Refresh the cached journal for the log's date, preserving state.
      final current = state.currentDayLog;
      if (current != null && current.id == logId) {
        await getDayLog(DateTime.parse(current.date));
      }
      return true;
    } catch (e) {
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not upload that media'),
      );
      return false;
    }
  }

  Future<bool> deleteDayLogMedia(String logId, String mediaId) async {
    try {
      await _repo.deleteDayLogMedia(logId, mediaId);
      final current = state.currentDayLog;
      if (current != null && current.id == logId) {
        state = state.copyWith(
          currentDayLog: current.copyWith(
            media: current.media.where((m) => m.id != mediaId).toList(),
          ),
        );
        await getDayLog(DateTime.parse(current.date));
      }
      return true;
    } catch (e) {
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not remove that media'),
      );
      return false;
    }
  }

  Future<void> deleteRoutine(String id) async {
    await _repo.deleteRoutine(id);
    await load();
  }

  Future<RoutineCheckIn?> checkIn(String id, {int? value, String? note}) async {
    final payload = <String, dynamic>{
      'value': ?value,
      if (note != null && note.isNotEmpty) 'note': note,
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
      await _queueCheckIn(id, payload);
      _markCompletedToday(id);
      state = state.copyWith(
        error: 'Saved offline — it will sync when you reconnect',
      );
      return null;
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

  Future<void> _queueCheckIn(String id, Map<String, dynamic> payload) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingKey);
    final rows = <Map<String, dynamic>>[];
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          rows.addAll(
            decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
          );
        }
      } catch (_) {}
    }
    final today = DateTime.now().toIso8601String().substring(0, 10);
    rows.removeWhere((row) => row['routine_id'] == id && row['day'] == today);
    rows.add({'routine_id': id, 'day': today, 'payload': payload});
    await prefs.setString(_pendingKey, jsonEncode(rows));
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

  Future<void> reorder(List<String> orderedIds) async {
    await _repo.reorder({'ordered_ids': orderedIds});
    await load();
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
