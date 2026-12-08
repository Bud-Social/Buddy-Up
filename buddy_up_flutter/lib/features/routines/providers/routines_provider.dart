import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../data/models/routine.dart';
import '../../../data/repositories/routine_repository.dart';
import '../services/routines_reminder_service.dart';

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

  const RoutinesState({
    this.routines = const [],
    this.publicRoutines = const [],
    this.checkIns = const {},
    this.isLoading = false,
    this.error,
  });

  RoutinesState copyWith({
    List<Routine>? routines,
    List<Routine>? publicRoutines,
    Map<String, List<RoutineCheckIn>>? checkIns,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return RoutinesState(
      routines: routines ?? this.routines,
      publicRoutines: publicRoutines ?? this.publicRoutines,
      checkIns: checkIns ?? this.checkIns,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class RoutinesNotifier extends Notifier<RoutinesState> {
  static const _pendingKey = 'routines.pending_checkins.v1';

  @override
  RoutinesState build() => const RoutinesState();

  RoutineRepository get _repo => ref.read(routineRepositoryProvider);

  static List<Routine> _parse(dynamic raw) {
    dynamic data = raw;
    // Retrofit normally returns the decoded body. Accept a Dio Response too
    // so a valid response can never turn into an empty routine screen.
    if (raw != null && raw.runtimeType.toString().contains('Response')) {
      data = raw.data ?? raw;
    }
    if (data is Map && data['data'] != null) data = data['data'];
    if (data is Map && data['data'] != null) data = data['data'];
    final list = data is List
        ? data
        : (data is Map
              ? (data['results'] ??
                    data['items'] ??
                    data['routines'] ??
                    data['records'])
              : null);
    if (list is! List) return const [];
    final parsed = <Routine>[];
    for (final item in list.whereType<Map>()) {
      try {
        final json = Map<String, dynamic>.from(item);
        // Older deployments returned null for optional text fields. Keep one
        // legacy row from hiding all the valid rows in the response.
        json['id'] = json['id']?.toString() ?? '';
        if ((json['id'] as String).isEmpty) continue;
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
        final rawDays = json['days'];
        json['days'] = rawDays is List
            ? rawDays.map((value) => int.tryParse('$value') ?? 0).toList()
            : <int>[];
        final rawReminders = json['reminder_minutes'];
        json['reminder_minutes'] = rawReminders is List
            ? rawReminders.map((value) => int.tryParse('$value') ?? 0).toList()
            : <int>[];
        for (final key in const [
          'target',
          'sort_order',
          'streak',
          'checkin_count',
        ]) {
          json[key] = int.tryParse('${json[key] ?? 0}') ?? 0;
        }
        // Per-key defaults: a missing/null is_active must default TRUE (a
        // routine the server didn't flag inactive is active); the other two
        // default false. '1'/'yes' (and 'true') count as true, anything else
        // — including an absent key — falls back to the key's default.
        const boolDefaults = <String, bool>{
          'is_active': true,
          'completed_today': false,
          'auto_generated': false,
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
              : const {
                  'true',
                  '1',
                  'yes',
                }.contains(value.toString().trim().toLowerCase());
        }
        parsed.add(Routine.fromJson(json));
      } catch (_) {
        // Skip malformed legacy records rather than blanking the whole list.
      }
    }
    return parsed..sort((a, b) {
      final byOrder = a.sortOrder.compareTo(b.sortOrder);
      if (byOrder != 0) return byOrder;
      return b.createdAt?.compareTo(a.createdAt ?? '') ?? 0;
    });
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final raw = await _repo.getRoutines();
      state = state.copyWith(
        routines: _parse(raw),
        isLoading: false,
        clearError: true,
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
      state = state.copyWith(publicRoutines: _parse(raw));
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
      'custom_name': ?customName,
      'target_day': ?targetDay,
      'time_of_day': ?timeOfDay,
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
      state = state.copyWith(error: 'Could not save that routine');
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
        'username': username.trim(),
      });
      return true;
    } catch (_) {
      state = state.copyWith(error: 'Could not invite that buddy');
      return false;
    }
  }
}

final routinesProvider = NotifierProvider<RoutinesNotifier, RoutinesState>(
  RoutinesNotifier.new,
);
