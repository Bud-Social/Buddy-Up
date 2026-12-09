import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/workout_session.dart';

/// Session phases. `paused` remembers whether it came from working or
/// resting ([WorkoutSessionState.pausedFromRest]) so resume returns to the
/// right timer.
enum WorkoutPhase { ready, working, resting, paused, finished }

/// Immutable launch config for one workout session. The [clock] is excluded
/// from equality (tests inject a fake clock; the screen passes real time).
class WorkoutSessionConfig {
  const WorkoutSessionConfig({
    required this.title,
    required this.lineup,
    this.routineId,
    this.trainingProgrammePurchaseId,
    this.programmeActivityKey,
    this.asyncProgrammeId,
    this.asyncProgrammeWeek,
    this.bookingSessionId,
    this.mealPlanPurchaseId,
    this.togetherSessionId,
    this.programmeId,
    this.activityId,
    this.workoutType = 'strength',
    this.sessionId,
    this.clock,
  });

  final String title;
  final List<LineupBlock> lineup;
  final String? routineId;
  final String? trainingProgrammePurchaseId;
  final String? programmeActivityKey;
  final String? asyncProgrammeId;
  final int? asyncProgrammeWeek;
  final String? bookingSessionId;
  final String? mealPlanPurchaseId;
  final String? togetherSessionId;

  /// Marketplace programme id — needed for the progress PATCH on finish
  /// (the endpoint resolves the purchase server-side).
  final String? programmeId;

  /// GPS activity id when this timer runs alongside a tracked activity;
  /// highlight drafts can only upload when this exists.
  final String? activityId;
  final String workoutType;
  final String? sessionId;
  final DateTime Function()? clock;

  /// Provenance link ids in the backend's top-level write-key shape.
  Map<String, dynamic> get links => {
    if (routineId != null && routineId!.isNotEmpty) 'routine_id': routineId,
    if (trainingProgrammePurchaseId != null &&
        trainingProgrammePurchaseId!.isNotEmpty)
      'training_programme_purchase_id': trainingProgrammePurchaseId,
    if (programmeActivityKey != null && programmeActivityKey!.isNotEmpty)
      'programme_activity_key': programmeActivityKey,
    if (asyncProgrammeId != null && asyncProgrammeId!.isNotEmpty)
      'async_programme_id': asyncProgrammeId,
    if (asyncProgrammeWeek != null) 'async_programme_week': asyncProgrammeWeek,
    if (bookingSessionId != null && bookingSessionId!.isNotEmpty)
      'booking_session_id': bookingSessionId,
    if (mealPlanPurchaseId != null && mealPlanPurchaseId!.isNotEmpty)
      'meal_plan_purchase_id': mealPlanPurchaseId,
    if (togetherSessionId != null && togetherSessionId!.isNotEmpty)
      'together_session_id': togetherSessionId,
    if (programmeId != null && programmeId!.isNotEmpty)
      'programme_id': programmeId,
  };

  @override
  bool operator ==(Object other) =>
      other is WorkoutSessionConfig &&
      other.title == title &&
      jsonEncode(other.lineup.map((b) => b.toJson()).toList()) ==
          jsonEncode(lineup.map((b) => b.toJson()).toList()) &&
      other.routineId == routineId &&
      other.trainingProgrammePurchaseId == trainingProgrammePurchaseId &&
      other.programmeActivityKey == programmeActivityKey &&
      other.asyncProgrammeId == asyncProgrammeId &&
      other.asyncProgrammeWeek == asyncProgrammeWeek &&
      other.bookingSessionId == bookingSessionId &&
      other.mealPlanPurchaseId == mealPlanPurchaseId &&
      other.togetherSessionId == togetherSessionId &&
      other.programmeId == programmeId &&
      other.activityId == activityId &&
      other.workoutType == workoutType &&
      other.sessionId == sessionId;

  @override
  int get hashCode => Object.hash(
    title,
    jsonEncode(lineup.map((b) => b.toJson()).toList()),
    routineId,
    trainingProgrammePurchaseId,
    programmeActivityKey,
    asyncProgrammeId,
    asyncProgrammeWeek,
    bookingSessionId,
    mealPlanPurchaseId,
    togetherSessionId,
    programmeId,
    activityId,
    workoutType,
    sessionId,
  );
}

/// Mutable session state operated on by [WorkoutSessionMachine]. The
/// notifier publishes [clone]s so listeners see immutable snapshots; all
/// elapsed math is anchored on segment-start timestamps so pausing (which
/// folds the live segment into the accumulated counters) freezes timers
/// exactly, regardless of wall-clock jumps between ticks.
class WorkoutSessionState {
  WorkoutSessionState({
    required this.sessionId,
    required this.title,
    required this.lineup,
    this.configLinks = const {},
    this.workoutType = 'strength',
    this.activityId,
    this.phase = WorkoutPhase.ready,
  });

  final String sessionId;
  final String title;
  final List<LineupBlock> lineup;

  /// Provenance link ids copied from the config at build time.
  final Map<String, dynamic> configLinks;
  final String workoutType;
  final String? activityId;

  WorkoutPhase phase = WorkoutPhase.ready;
  int blockIndex = 0;
  int setIndex = 0;
  List<WorkoutSetResult> results = [];

  /// Folded session seconds (working + rest, excluding pauses).
  int accumulatedTotalSec = 0;

  /// Folded working-only seconds (excludes rests and pauses).
  int accumulatedWorkSec = 0;

  /// Epoch ms when the current working/resting segment started.
  int? segmentStartMs;

  /// Seconds already spent on the current set in earlier segments
  /// (a manual rest mid-set preserves the set clock).
  int currentSetBaseSec = 0;

  /// Epoch ms when the current set segment started (working only).
  int? currentSetSegmentStartMs;

  int? restEndsAtMs;
  int restDurationSec = 0;

  /// True when rest expiry/skip should advance to the next set; false when
  /// rest was taken mid-set and should return to the same set working.
  bool advanceAfterRest = false;

  /// Frozen rest seconds while paused from resting.
  int? frozenRestSec;
  bool pausedFromRest = false;

  List<HighlightDraft> highlightDrafts = [];

  LineupBlock? get currentBlock =>
      lineup.isEmpty || blockIndex >= lineup.length
      ? null
      : lineup[blockIndex];

  LineupSetTarget? get currentTarget {
    final block = currentBlock;
    if (block == null || setIndex >= block.sets.length) return null;
    return block.sets[setIndex];
  }

  /// Flattened position of the current set across the whole lineup.
  int get flatSetIndex {
    var index = setIndex;
    for (var i = 0; i < blockIndex && i < lineup.length; i++) {
      index += lineup[i].sets.length;
    }
    return index;
  }

  int get totalSetCount =>
      lineup.fold<int>(0, (sum, block) => sum + block.sets.length);

  /// Total session seconds at [now] (rests included, pauses excluded).
  int totalElapsedSecAt(DateTime now) {
    var total = accumulatedTotalSec;
    if ((phase == WorkoutPhase.working || phase == WorkoutPhase.resting) &&
        segmentStartMs != null) {
      total += now.millisecondsSinceEpoch >= segmentStartMs!
          ? (now.millisecondsSinceEpoch - segmentStartMs!) ~/ 1000
          : 0;
    }
    return total;
  }

  int currentSetElapsedSecAt(DateTime now) {
    var elapsed = currentSetBaseSec;
    if (phase == WorkoutPhase.working && currentSetSegmentStartMs != null) {
      elapsed += now.millisecondsSinceEpoch >= currentSetSegmentStartMs!
          ? (now.millisecondsSinceEpoch - currentSetSegmentStartMs!) ~/ 1000
          : 0;
    }
    return elapsed;
  }

  int restRemainingSecAt(DateTime now) {
    if (phase == WorkoutPhase.resting && restEndsAtMs != null) {
      final remaining = (restEndsAtMs! - now.millisecondsSinceEpoch) ~/ 1000;
      return remaining < 0 ? 0 : remaining;
    }
    if (phase == WorkoutPhase.paused && pausedFromRest) {
      return frozenRestSec ?? 0;
    }
    return 0;
  }

  /// Next set's block title/set number while resting (the Up-next banner).
  ({String blockTitle, int setNumber})? get upNext {
    final next = nextIndices();
    if (next == null) return null;
    final (b, s) = next;
    if (b >= lineup.length) return null;
    return (blockTitle: lineup[b].title, setNumber: s + 1);
  }

  /// Indices of the set after the current one, or null at the end.
  (int, int)? nextIndices() {
    if (lineup.isEmpty) return null;
    var b = blockIndex;
    var s = setIndex + 1;
    while (b < lineup.length && s >= lineup[b].sets.length) {
      b += 1;
      s = 0;
    }
    if (b >= lineup.length) return null;
    // Skip empty blocks.
    while (b < lineup.length && lineup[b].sets.isEmpty) {
      b += 1;
    }
    return b >= lineup.length ? null : (b, s);
  }

  WorkoutSessionState clone() {
    final copy = WorkoutSessionState(
      sessionId: sessionId,
      title: title,
      lineup: lineup,
      configLinks: configLinks,
      workoutType: workoutType,
      activityId: activityId,
      phase: phase,
    )
      ..blockIndex = blockIndex
      ..setIndex = setIndex
      ..results = List.of(results)
      ..accumulatedTotalSec = accumulatedTotalSec
      ..accumulatedWorkSec = accumulatedWorkSec
      ..segmentStartMs = segmentStartMs
      ..currentSetBaseSec = currentSetBaseSec
      ..currentSetSegmentStartMs = currentSetSegmentStartMs
      ..restEndsAtMs = restEndsAtMs
      ..restDurationSec = restDurationSec
      ..advanceAfterRest = advanceAfterRest
      ..frozenRestSec = frozenRestSec
      ..pausedFromRest = pausedFromRest
      ..highlightDrafts = List.of(highlightDrafts);
    return copy;
  }

  Map<String, dynamic> toCheckpointJson() => {
    'session_id': sessionId,
    'title': title,
    'lineup': [for (final b in lineup) b.toJson()],
    'links': configLinks,
    'workout_type': workoutType,
    if (activityId != null) 'activity_id': activityId,
    'phase': phase.name,
    'block_index': blockIndex,
    'set_index': setIndex,
    'results': [for (final r in results) r.toJson()],
    'accumulated_total_sec': accumulatedTotalSec,
    'accumulated_work_sec': accumulatedWorkSec,
    if (segmentStartMs != null) 'segment_start_ms': segmentStartMs,
    'current_set_base_sec': currentSetBaseSec,
    if (currentSetSegmentStartMs != null)
      'current_set_segment_start_ms': currentSetSegmentStartMs,
    if (restEndsAtMs != null) 'rest_ends_at_ms': restEndsAtMs,
    'rest_duration_sec': restDurationSec,
    'advance_after_rest': advanceAfterRest,
    if (frozenRestSec != null) 'frozen_rest_sec': frozenRestSec,
    'paused_from_rest': pausedFromRest,
    'highlight_drafts': [for (final d in highlightDrafts) d.toJson()],
  };

  factory WorkoutSessionState.fromCheckpointJson(Map<String, dynamic> json) {
    final rawLineup = json['lineup'];
    final phaseName = (json['phase'] ?? 'ready').toString();
    final phase = WorkoutPhase.values.firstWhere(
      (p) => p.name == phaseName,
      orElse: () => WorkoutPhase.ready,
    );
    int? asInt(dynamic v) =>
        v is num ? v.toInt() : int.tryParse('${v ?? ''}');
    return WorkoutSessionState(
      sessionId: (json['session_id'] ?? '').toString(),
      title: (json['title'] ?? 'Workout').toString(),
      lineup: rawLineup is List
          ? [
              for (final b in rawLineup)
                if (b is Map)
                  LineupBlock.fromJson(Map<String, dynamic>.from(b)),
            ]
          : const [],
      configLinks: json['links'] is Map
          ? Map<String, dynamic>.from(json['links'] as Map)
          : const {},
      workoutType: (json['workout_type'] ?? 'strength').toString(),
      activityId: json['activity_id']?.toString(),
      phase: phase,
    )
      ..blockIndex = asInt(json['block_index']) ?? 0
      ..setIndex = asInt(json['set_index']) ?? 0
      ..results = json['results'] is List
          ? [
              for (final r in json['results'] as List)
                if (r is Map)
                  WorkoutSetResult.fromJson(
                    Map<String, dynamic>.from(r),
                  ),
            ]
          : []
      ..accumulatedTotalSec = asInt(json['accumulated_total_sec']) ?? 0
      ..accumulatedWorkSec = asInt(json['accumulated_work_sec']) ?? 0
      ..segmentStartMs = asInt(json['segment_start_ms'])
      ..currentSetBaseSec = asInt(json['current_set_base_sec']) ?? 0
      ..currentSetSegmentStartMs = asInt(json['current_set_segment_start_ms'])
      ..restEndsAtMs = asInt(json['rest_ends_at_ms'])
      ..restDurationSec = asInt(json['rest_duration_sec']) ?? 0
      ..advanceAfterRest = json['advance_after_rest'] == true
      ..frozenRestSec = asInt(json['frozen_rest_sec'])
      ..pausedFromRest = json['paused_from_rest'] == true
      ..highlightDrafts = json['highlight_drafts'] is List
          ? [
              for (final d in json['highlight_drafts'] as List)
                if (d is Map)
                  HighlightDraft.fromJson(Map<String, dynamic>.from(d)),
            ]
          : [];
  }
}

/// Pure state machine for the workout timer. Extracted from the notifier so
/// unit tests can drive it with a fake clock — no ProviderContainer, no
/// platform channels.
class WorkoutSessionMachine {
  WorkoutSessionMachine(this.state, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  WorkoutSessionState state;
  final DateTime Function() _clock;

  DateTime get now => _clock();
  int get _nowMs => now.millisecondsSinceEpoch;

  WorkoutPhase get phase => state.phase;
  int get totalElapsedSec => state.totalElapsedSecAt(now);
  int get currentSetElapsedSec => state.currentSetElapsedSecAt(now);
  int get restRemainingSec => state.restRemainingSecAt(now);

  void start() {
    if (state.phase != WorkoutPhase.ready) return;
    state.phase = WorkoutPhase.working;
    state.segmentStartMs = _nowMs;
    state.currentSetSegmentStartMs = _nowMs;
  }

  void pause() {
    if (state.phase == WorkoutPhase.working) {
      // Preserve the set clock across the pause (resume continues it).
      state.currentSetBaseSec = currentSetElapsedSec;
      _foldSegment(countWork: true);
      state.currentSetSegmentStartMs = null;
      state.pausedFromRest = false;
      state.phase = WorkoutPhase.paused;
    } else if (state.phase == WorkoutPhase.resting) {
      state.frozenRestSec = restRemainingSec;
      _foldSegment(countWork: false);
      state.restEndsAtMs = null;
      state.pausedFromRest = true;
      state.phase = WorkoutPhase.paused;
    }
  }

  void resume() {
    if (state.phase != WorkoutPhase.paused) return;
    if (state.pausedFromRest) {
      state.restEndsAtMs = _nowMs + (state.frozenRestSec ?? 0) * 1000;
      state.frozenRestSec = null;
      state.segmentStartMs = _nowMs;
      state.phase = WorkoutPhase.resting;
    } else {
      state.segmentStartMs = _nowMs;
      state.currentSetSegmentStartMs = _nowMs;
      state.phase = WorkoutPhase.working;
    }
    state.pausedFromRest = false;
  }

  /// Folds the live segment into the accumulated counters and clears the
  /// segment anchor. Working segments count towards both totals; rest
  /// segments only towards the session total.
  void _foldSegment({required bool countWork}) {
    final start = state.segmentStartMs;
    if (start != null && _nowMs > start) {
      final secs = (_nowMs - start) ~/ 1000;
      state.accumulatedTotalSec += secs;
      if (countWork) state.accumulatedWorkSec += secs;
    }
    state.segmentStartMs = null;
  }

  void _beginWorkingSegment() {
    state.segmentStartMs = _nowMs;
    state.currentSetSegmentStartMs = _nowMs;
  }

  /// Records the current set as done and auto-starts rest (or finishes when
  /// it was the last set). Indices advance when the rest ends/skips.
  void completeSet() {
    if (state.phase != WorkoutPhase.working) return;
    final block = state.currentBlock;
    final target = state.currentTarget;
    final actualSetSec = currentSetElapsedSec;
    final totalAtComplete = totalElapsedSec;
    state.results.add(
      WorkoutSetResult(
        blockIndex: state.blockIndex,
        setIndex: state.setIndex,
        blockTitle: block?.title ?? state.title,
        reps: target?.reps,
        durationSec: target?.durationSec ?? actualSetSec,
        weightKg: target?.weightKg,
        restSec: target?.restSec,
        elapsedSec: totalAtComplete,
      ),
    );
    _foldSegment(countWork: true);
    state.currentSetBaseSec = 0;
    state.currentSetSegmentStartMs = null;
    if (state.nextIndices() == null) {
      state.phase = WorkoutPhase.finished;
      state.restEndsAtMs = null;
      return;
    }
    _enterRest(
      seconds: target?.restSec ?? 60,
      advanceAfter: true,
    );
  }

  void _enterRest({required int seconds, required bool advanceAfter}) {
    final secs = seconds <= 0 ? 60 : seconds;
    state.phase = WorkoutPhase.resting;
    state.advanceAfterRest = advanceAfter;
    state.restDurationSec = secs;
    state.restEndsAtMs = _nowMs + secs * 1000;
    state.segmentStartMs = _nowMs;
  }

  /// Manual rest mid-set: the set clock is preserved and rest expiry
  /// returns to the same set still working.
  void startRest([int? seconds]) {
    if (state.phase != WorkoutPhase.working) return;
    state.currentSetBaseSec = currentSetElapsedSec;
    _foldSegment(countWork: true);
    state.currentSetSegmentStartMs = null;
    _enterRest(
      seconds: seconds ?? state.currentTarget?.restSec ?? 60,
      advanceAfter: false,
    );
  }

  void adjustRest(int deltaSec) {
    if (state.phase == WorkoutPhase.resting && state.restEndsAtMs != null) {
      final adjusted = state.restEndsAtMs! + deltaSec * 1000;
      state.restEndsAtMs = adjusted < _nowMs ? _nowMs : adjusted;
      state.restDurationSec = (state.restEndsAtMs! - _nowMs) ~/ 1000;
    } else if (state.phase == WorkoutPhase.paused && state.pausedFromRest) {
      final frozen = (state.frozenRestSec ?? 0) + deltaSec;
      state.frozenRestSec = frozen < 0 ? 0 : frozen;
    }
  }

  void skipRest() {
    if (state.phase != WorkoutPhase.resting &&
        !(state.phase == WorkoutPhase.paused && state.pausedFromRest)) {
      return;
    }
    _foldSegment(countWork: false);
    state.restEndsAtMs = null;
    state.frozenRestSec = null;
    state.pausedFromRest = false;
    if (state.advanceAfterRest) {
      _advanceToNextSet();
    } else {
      state.phase = WorkoutPhase.working;
      _beginWorkingSegment();
    }
  }

  void _advanceToNextSet() {
    final next = state.nextIndices();
    if (next == null) {
      state.phase = WorkoutPhase.finished;
      return;
    }
    state.blockIndex = next.$1;
    state.setIndex = next.$2;
    state.currentSetBaseSec = 0;
    state.phase = WorkoutPhase.working;
    _beginWorkingSegment();
  }

  /// Back button. During rest (or paused-from-rest) it undoes the just
  /// completed set and returns to it working — the recorded result is
  /// removed. During working it restarts the current set's clock.
  void back() {
    final inRest =
        state.phase == WorkoutPhase.resting ||
        (state.phase == WorkoutPhase.paused && state.pausedFromRest);
    if (inRest) {
      if (state.results.isNotEmpty) {
        final last = state.results.removeLast();
        state.blockIndex = last.blockIndex;
        state.setIndex = last.setIndex;
      }
      state.restEndsAtMs = null;
      state.frozenRestSec = null;
      state.pausedFromRest = false;
      state.advanceAfterRest = false;
      state.currentSetBaseSec = 0;
      state.phase = WorkoutPhase.working;
      _beginWorkingSegment();
      return;
    }
    if (state.phase == WorkoutPhase.working) {
      state.currentSetBaseSec = 0;
      state.currentSetSegmentStartMs = _nowMs;
    }
  }

  /// Ends the session timer without logging (the screen logs + persists).
  void finish() {
    if (state.phase == WorkoutPhase.working) {
      _foldSegment(countWork: true);
    } else if (state.phase == WorkoutPhase.resting) {
      _foldSegment(countWork: false);
    }
    state.phase = WorkoutPhase.finished;
    state.restEndsAtMs = null;
    state.frozenRestSec = null;
    state.currentSetSegmentStartMs = null;
  }

  void discard() {
    final fresh = WorkoutSessionState(
      sessionId: state.sessionId,
      title: state.title,
      lineup: state.lineup,
      configLinks: state.configLinks,
      workoutType: state.workoutType,
      activityId: state.activityId,
    );
    state = fresh;
  }

  void addHighlightDraft(HighlightDraft draft) {
    state.highlightDrafts.add(draft);
  }

  /// Advances an expired rest. Returns true when state changed.
  bool tick() {
    if (state.phase != WorkoutPhase.resting || state.restEndsAtMs == null) {
      return false;
    }
    if (_nowMs < state.restEndsAtMs!) return false;
    skipRest();
    return true;
  }
}

/// Builds the single WorkoutLog payload for a finished session.
///
/// `duration_minutes` always rides along (session minutes, min 1 when any
/// set completed). `reps` is the total across sets when every completed
/// set was reps-based; timed/freeform sessions omit it. Provenance carries
/// `source: workout_timer`, the folded `set_results`, the `links` id map
/// and any locally-captured highlight client ids. The same link ids are
/// also sent as top-level write keys, which the backend folds into
/// provenance (unknown keys are ignored by older serializers).
Map<String, dynamic> buildWorkoutLogPayload(
  WorkoutSessionState state,
  int totalElapsedSec,
) {
  final results = state.results;
  final allRepsBased =
      results.isNotEmpty && results.every((r) => r.reps != null);
  final totalReps = allRepsBased
      ? results.fold<int>(0, (sum, r) => sum + (r.reps ?? 0))
      : null;
  final titles = state.lineup.map((b) => b.title).toList();
  final exercise = titles.isEmpty
      ? state.title
      : (titles.length == 1 ? titles.first : titles.take(2).join(' + '));
  final durationMinutes = totalElapsedSec <= 0
      ? 0
      : (totalElapsedSec / 60).ceil();

  final weights = results.map((r) => r.weightKg).toSet();
  final sharedWeight = results.isNotEmpty &&
      weights.length == 1 &&
      weights.first != null
      ? weights.first
      : null;

  final highlightClientIds = [
    for (final d in state.highlightDrafts) d.clientId,
  ];

  return <String, dynamic>{
    'workout_type': state.workoutType.isEmpty ? 'strength' : state.workoutType,
    'exercise': exercise,
    'sets': results.length,
    'reps': ?totalReps,
    'weight_kg': ?sharedWeight,
    'duration_minutes': durationMinutes,
    'source_event_id': state.sessionId,
    // Top-level provenance write keys (folded server-side when supported).
    ...state.configLinks,
    'links': state.configLinks,
    'set_results': [for (final r in results) r.toJson()],
    'provenance': <String, dynamic>{
      'source': 'workout_timer',
      'set_results': [for (final r in results) r.toJson()],
      'links': state.configLinks,
      ...state.configLinks,
      if (highlightClientIds.isNotEmpty)
        'highlight_client_ids': highlightClientIds,
    },
  };
}

// ---------------------------------------------------------------------------
// Checkpoint persistence (resume after process death)
// ---------------------------------------------------------------------------

const workoutSessionCheckpointKey = 'analytics.workout_session.v1';

Future<Map<String, dynamic>?> loadWorkoutSessionCheckpoint() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(workoutSessionCheckpointKey);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    final map = Map<String, dynamic>.from(decoded);
    if ((map['phase'] ?? 'finished') == 'finished') return null;
    return map;
  } catch (_) {
    return null;
  }
}

Future<void> clearWorkoutSessionCheckpoint() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove(workoutSessionCheckpointKey);
}

class WorkoutSessionNotifier extends Notifier<WorkoutSessionState> {
  WorkoutSessionNotifier(this.config);

  final WorkoutSessionConfig config;
  late final WorkoutSessionMachine _machine;

  WorkoutSessionMachine get machine => _machine;

  @override
  WorkoutSessionState build() {
    _machine = WorkoutSessionMachine(
      WorkoutSessionState(
        sessionId: config.sessionId ?? const Uuid().v4(),
        title: config.title,
        lineup: config.lineup,
        configLinks: config.links,
        workoutType: config.workoutType,
        activityId: config.activityId,
      ),
      clock: config.clock,
    );
    return _machine.state.clone();
  }

  void _saveCheckpoint() {
    unawaited(_persist());
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        workoutSessionCheckpointKey,
        jsonEncode(_machine.state.toCheckpointJson()),
      );
    } catch (_) {
      // Checkpoint storage is best-effort; the live session continues.
    }
  }

  void _emit({bool checkpoint = true}) {
    state = _machine.state.clone();
    if (checkpoint) _saveCheckpoint();
  }

  int get totalElapsedSec => _machine.totalElapsedSec;

  void start() {
    _machine.start();
    _emit();
  }

  void pause() {
    _machine.pause();
    _emit();
  }

  void resume() {
    _machine.resume();
    _emit();
  }

  void completeSet() {
    _machine.completeSet();
    _emit();
  }

  void back() {
    _machine.back();
    _emit();
  }

  void skipRest() {
    _machine.skipRest();
    _emit();
  }

  void startRest([int? seconds]) {
    _machine.startRest(seconds);
    _emit();
  }

  void adjustRest(int deltaSec) {
    _machine.adjustRest(deltaSec);
    _emit();
  }

  void finish() {
    _machine.finish();
    _emit();
  }

  Future<void> discard() async {
    _machine.discard();
    _emit(checkpoint: false);
    await clearWorkoutSessionCheckpoint();
  }

  void addHighlightDraft(HighlightDraft draft) {
    _machine.addHighlightDraft(draft);
    _emit();
  }

  /// Called by the screen's 1s timer: advances expired rests and refreshes
  /// the published snapshot so elapsed labels repaint.
  void tick() {
    final changed = _machine.tick();
    _emit(checkpoint: changed);
  }

  /// Restores a checkpoint loaded via [loadWorkoutSessionCheckpoint].
  void restoreFromCheckpointJson(Map<String, dynamic> json) {
    _machine.state = WorkoutSessionState.fromCheckpointJson(json);
    _emit();
  }

  Future<void> clearCheckpoint() => clearWorkoutSessionCheckpoint();
}

final workoutSessionProvider =
    NotifierProvider.family<
      WorkoutSessionNotifier,
      WorkoutSessionState,
      WorkoutSessionConfig
    >(WorkoutSessionNotifier.new);
