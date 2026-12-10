import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/api/envelope.dart';
import '../models/countdown_models.dart';
import '../repositories/countdown_repository.dart';

/// Parses a countdown out of a mutation/list response, unwrapping the
/// `{success, data: {...countdown}}` envelope first.
///
/// Mutations used to be typed `Future<UserCountdown>` in Retrofit, so the
/// envelope itself was parsed as a countdown and every field fell back to
/// its default. When the unwrapped payload carries no id (older payloads),
/// [fallbackId] — the id the caller addressed — is stamped back on so the
/// updated row still matches the one in state.
UserCountdown parseUserCountdown(dynamic raw, {String fallbackId = ''}) {
  final map = dataMap(raw) ?? const <String, dynamic>{};
  final parsed = UserCountdown.fromJson(map);
  if (parsed.id.isEmpty && fallbackId.isNotEmpty) {
    return parsed.copyWith(id: fallbackId);
  }
  return parsed;
}

/// Signals an automatic countdown can advance on, mirroring the backend's
/// `KNOWN_SIGNALS` / `GET /countdowns/signals/` labels. Used as the offline
/// fallback when [CountdownsNotifier.fetchSignals] cannot reach the server,
/// so the create/edit sheets still offer the known signals — including the
/// time-passing calendar signals (`calendar_day` for days, `calendar_hour`
/// for hours).
const List<({String key, String label})> fallbackCountdownSignals = [
  (key: 'calendar_day', label: 'Time passing — each day'),
  (key: 'calendar_hour', label: 'Time passing — each hour'),
  (key: 'activity_walk', label: 'A logged walk'),
  (key: 'activity_run', label: 'A logged run'),
  (key: 'activity_cycle', label: 'A logged cycle'),
  (key: 'activity_hike', label: 'A logged hike'),
  (key: 'gym_checkin', label: 'A gym check-in'),
  (key: 'workout_logged', label: 'A logged workout'),
];

final countdownApiClientProvider = Provider<ApiClient>((_) => ApiClient());

final countdownRepositoryProvider = Provider<CountdownRepository>((ref) {
  final dio = ref.watch(countdownApiClientProvider).dio;
  return CountdownRepository(dio);
});

/// State for the countdowns feature.
class CountdownsState {
  final List<CountdownTemplate> templates;
  final List<UserCountdown> countdowns;
  final bool isLoading;
  final String? error;

  const CountdownsState({
    this.templates = const [],
    this.countdowns = const [],
    this.isLoading = false,
    this.error,
  });

  CountdownsState copyWith({
    List<CountdownTemplate>? templates,
    List<UserCountdown>? countdowns,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return CountdownsState(
      templates: templates ?? this.templates,
      countdowns: countdowns ?? this.countdowns,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class CountdownsNotifier extends Notifier<CountdownsState> {
  @override
  CountdownsState build() => const CountdownsState();

  CountdownRepository get _repository => ref.read(countdownRepositoryProvider);

  /// Test hook for [parseUserCountdown] (envelope unwrap + id fallback).
  @visibleForTesting
  static UserCountdown countdownFromEnvelope(
    dynamic raw, {
    String fallbackId = '',
  }) => parseUserCountdown(raw, fallbackId: fallbackId);

  List<Map<String, dynamic>> _listPayload(dynamic raw) => dataList(raw);

  /// Parses `GET /countdowns/signals/` rows (`{key, label, unit}` under the
  /// envelope's `data`) into (key, label) pairs. Malformed rows are skipped
  /// and an empty result falls back to [fallbackCountdownSignals].
  @visibleForTesting
  static List<({String key, String label})> parseCountdownSignals(dynamic raw) {
    final parsed = <({String key, String label})>[];
    for (final row in dataList(raw)) {
      final key = '${row['key'] ?? ''}'.trim();
      if (key.isEmpty) continue;
      final rawLabel = '${row['label'] ?? ''}'.trim();
      var fallbackLabel = key;
      for (final signal in fallbackCountdownSignals) {
        if (signal.key == key) {
          fallbackLabel = signal.label;
          break;
        }
      }
      final label = rawLabel.isNotEmpty ? rawLabel : fallbackLabel;
      parsed.add((key: key, label: label));
    }
    return parsed.isEmpty ? fallbackCountdownSignals : parsed;
  }

  /// Fetch the signals an automatic countdown can advance on. Any failure
  /// (offline, test environment with no Dio backend, empty payload) returns
  /// [fallbackCountdownSignals] so callers always have the known signals.
  Future<List<({String key, String label})>> fetchSignals() async {
    try {
      final raw = await _repository.listSignals();
      return parseCountdownSignals(raw);
    } catch (_) {
      return fallbackCountdownSignals;
    }
  }

  /// Fetch templates and the user's countdowns.
  Future<void> load({bool? isActive}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final templatePayload = await _repository.listTemplates();
      final countdownPayload = await _repository.listCountdowns(
        isActive: isActive,
      );
      final templates = _listPayload(
        templatePayload,
      ).map(CountdownTemplate.fromJson).toList();
      final countdowns = _listPayload(
        countdownPayload,
      ).map(UserCountdown.fromJson).toList();
      state = CountdownsState(
        templates: templates,
        countdowns: countdowns,
        isLoading: false,
      );
    } catch (e) {
      state = CountdownsState(
        templates: state.templates,
        countdowns: state.countdowns,
        isLoading: false,
        error: apiErrorMessage(e, fallback: 'Could not load countdowns.'),
      );
    }
  }

  /// Create a new countdown from a template or custom reason.
  Future<UserCountdown?> create({
    required String templateId,
    String? customReason,
    String countdownType = 'manual',
    String unit = 'days',
    int targetCount = 0,
    String? startDate,
    String? autoAdvanceSignal,
    String? visibility,
    String direction = 'forward',
    String? targetDate,
    String? targetMode,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final raw = await _repository.createCountdown(
        CreateUserCountdown(
          templateId: templateId.isNotEmpty ? templateId : null,
          customReason: customReason,
          countdownType: countdownType,
          unit: unit,
          targetCount: targetCount,
          targetDate: targetDate,
          targetMode: targetMode,
          direction: direction,
          startDate: startDate,
          // Manual countdowns must not carry a signal (backend 400s);
          // toRequestJson already omits null/empty, this keeps intent clear.
          autoAdvanceSignal: countdownType == 'automatic'
              ? autoAdvanceSignal
              : null,
          visibility: visibility,
        ).toRequestJson(),
      );
      final created = parseUserCountdown(raw);
      state = state.copyWith(
        countdowns: [created, ...state.countdowns],
        isLoading: false,
        clearError: true,
      );
      return created;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: apiErrorMessage(e, fallback: 'Could not create that countdown.'),
      );
      return null;
    }
  }

  /// Manual check-in: advance a manual countdown by one unit.
  ///
  /// Note: this deliberately sends no body — the backend accepts an optional
  /// `note` on check-in (see [addNote] for the event-stream note), and the
  /// countdowns screen's existing call shape must not change.
  Future<bool> checkIn(String id) async {
    try {
      final raw = await _repository.checkIn(id);
      final updated = parseUserCountdown(raw, fallbackId: id);
      state = state.copyWith(
        countdowns: [
          for (final c in state.countdowns)
            if (c.id == id) updated else c,
        ],
        clearError: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Check-in failed.'),
      );
      return false;
    }
  }

  /// Reset a countdown to zero.
  Future<bool> reset(String id) async {
    try {
      final raw = await _repository.reset(id);
      final updated = parseUserCountdown(raw, fallbackId: id);
      state = state.copyWith(
        countdowns: [
          for (final c in state.countdowns)
            if (c.id == id) updated else c,
        ],
        clearError: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not reset that countdown.'),
      );
      return false;
    }
  }

  /// Update a countdown (reason, target, etc.).
  Future<bool> update(String id, UpdateUserCountdown data) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final raw = await _repository.updateCountdown(id, data.toRequestJson());
      final updated = parseUserCountdown(raw, fallbackId: id);
      state = state.copyWith(
        countdowns: [
          for (final c in state.countdowns)
            if (c.id == id) updated else c,
        ],
        isLoading: false,
        clearError: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: apiErrorMessage(e, fallback: 'Could not save that countdown.'),
      );
      return false;
    }
  }

  /// Delete a countdown.
  Future<bool> delete(String id) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.deleteCountdown(id);
      state = state.copyWith(
        countdowns: state.countdowns.where((c) => c.id != id).toList(),
        isLoading: false,
        clearError: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: apiErrorMessage(e, fallback: 'Could not delete that countdown.'),
      );
      return false;
    }
  }

  /// Accountability partners for a countdown (raw serializer rows).
  Future<List<Map<String, dynamic>>> getCountdownPartners(String id) async {
    try {
      final raw = await _repository.getCountdownPartners(id);
      state = state.copyWith(clearError: true);
      return dataList(raw);
    } catch (e) {
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not load partners.'),
      );
      return const [];
    }
  }

  /// Invite several partners at once via the bulk endpoint
  /// (`{usernames} -> {data: {invited, errors}}`). Returns the invited count
  /// and any per-user error strings; [state.error] carries the first failure
  /// when nobody could be invited.
  Future<({int invited, List<String> errors})> inviteCountdownPartnersBulk(
    String id,
    List<String> usernames,
  ) async {
    final cleaned = _cleanUsernames(usernames);
    if (cleaned.isEmpty) return (invited: 0, errors: const <String>[]);
    try {
      final raw = await _repository.inviteCountdownPartnersBulk(id, {
        'usernames': cleaned,
      });
      final result = _bulkInviteResult(raw);
      if (result.errors.isNotEmpty && result.invited == 0) {
        state = state.copyWith(error: result.errors.first);
      } else {
        state = state.copyWith(clearError: true);
      }
      return result;
    } catch (e) {
      final message = apiErrorMessage(
        e,
        fallback: 'Could not invite those buddies.',
      );
      state = state.copyWith(error: message);
      return (invited: 0, errors: [message]);
    }
  }

  /// Join a partner-seeking countdown directly.
  Future<bool> joinCountdown(String id) async {
    try {
      await _repository.joinCountdown(id);
      state = state.copyWith(clearError: true);
      await load();
      return true;
    } catch (e) {
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not join that countdown.'),
      );
      return false;
    }
  }

  static List<String> _cleanUsernames(List<String> usernames) {
    final seen = <String>{};
    final cleaned = <String>[];
    for (final raw in usernames) {
      final name = raw.trim().replaceFirst('@', '').trim();
      if (name.isEmpty) continue;
      if (seen.add(name.toLowerCase())) cleaned.add(name);
    }
    return cleaned;
  }

  /// Reads a bulk-invite envelope `{data: {invited, errors}}` defensively:
  /// `invited` may be a count or a list of rows, `errors` a list or a map.
  static ({int invited, List<String> errors}) _bulkInviteResult(dynamic raw) {
    final data = dataMap(raw) ?? const <String, dynamic>{};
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
    return (invited: invited, errors: errors);
  }

  /// Advance automatic countdowns for a given signal (e.g. 'activity_walk').
  /// Called by the activity logger when a walk/run is saved.
  Future<void> autoAdvance(String signal) async {
    try {
      await _repository.autoAdvance({'signal': signal});
      // Refresh countdowns to pick up any advances.
      await load(isActive: true);
    } catch (_) {
      // Auto-advance failures are non-fatal; the countdowns will be
      // reconciled on the next load.
    }
  }

  /// Append a note to a countdown's event stream
  /// (`POST /countdowns/{id}/events/ {note}`). The backend endpoint is
  /// landing in parallel — callers must guard errors and surface the
  /// server message. Returns true on success.
  Future<bool> addNote(String id, String note) async {
    final trimmed = note.trim();
    if (trimmed.isEmpty) return false;
    try {
      await ref
          .read(countdownApiClientProvider)
          .dio
          .post('/countdowns/$id/events/', data: {'note': trimmed});
      state = state.copyWith(clearError: true);
      return true;
    } catch (e) {
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not add that note.'),
      );
      return false;
    }
  }

  void clearError() => state = state.copyWith(clearError: true);
}

final countdownsProvider =
    NotifierProvider<CountdownsNotifier, CountdownsState>(
      CountdownsNotifier.new,
    );
