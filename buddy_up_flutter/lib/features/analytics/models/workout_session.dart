/// Normalised lineup + result + highlight-draft models for the workout
/// timer, plus the programme-schedule parsing shared by the workout setup,
/// the programme focus screen and the "today" programme rows.
///
/// A [LineupBlock] is one exercise with a list of set targets. Sources are
/// deliberately loose (programme activity maps, routines, free entry) — the
/// `lineupFrom*` helpers below are the only place that knows the source
/// shapes, and everything downstream speaks [LineupBlock] only.
library;

import '../../../core/offline/log_sync.dart';

/// One set's prescription. Any subset may be known: a reps-based set has
/// [reps], a timed set has [durationSec], both may be absent (freeform).
class LineupSetTarget {
  const LineupSetTarget({
    this.reps,
    this.durationSec,
    this.weightKg,
    this.restSec,
  });

  final int? reps;
  final int? durationSec;
  final double? weightKg;

  /// Rest seconds suggested after this set completes.
  final int? restSec;

  String describe() {
    final parts = <String>[];
    if (reps != null) parts.add('$reps reps');
    if (durationSec != null && durationSec! > 0) {
      final s = durationSec!;
      parts.add(s >= 60 ? '${s ~/ 60} min' : '$s sec');
    }
    if (weightKg != null && weightKg! > 0) {
      parts.add('${weightKg!.toStringAsFixed(weightKg! % 1 == 0 ? 0 : 1)} kg');
    }
    if (restSec != null && restSec! > 0) parts.add('rest ${restSec}s');
    return parts.isEmpty ? 'Freeform set' : parts.join(' · ');
  }

  Map<String, dynamic> toJson() => {
    if (reps != null) 'reps': reps,
    if (durationSec != null) 'duration_sec': durationSec,
    if (weightKg != null) 'weight_kg': weightKg,
    if (restSec != null) 'rest_sec': restSec,
  };

  factory LineupSetTarget.fromJson(Map<String, dynamic> json) =>
      LineupSetTarget(
        reps: _asInt(json['reps']),
        durationSec:
            _asInt(json['duration_sec']) ?? _asInt(json['duration_seconds']),
        weightKg: _asDouble(json['weight_kg']),
        restSec: _asInt(json['rest_sec']) ?? _asInt(json['rest_seconds']),
      );

  @override
  bool operator ==(Object other) =>
      other is LineupSetTarget &&
      other.reps == reps &&
      other.durationSec == durationSec &&
      other.weightKg == weightKg &&
      other.restSec == restSec;

  @override
  int get hashCode => Object.hash(reps, durationSec, weightKg, restSec);
}

/// One titled exercise with its ordered set targets.
class LineupBlock {
  const LineupBlock({required this.title, required this.sets});

  final String title;
  final List<LineupSetTarget> sets;

  int get setCount => sets.length;

  Map<String, dynamic> toJson() => {
    'title': title,
    'sets': [for (final s in sets) s.toJson()],
  };

  factory LineupBlock.fromJson(Map<String, dynamic> json) {
    final rawSets = json['sets'];
    return LineupBlock(
      title: (json['title'] ?? 'Workout').toString(),
      sets: rawSets is List
          ? [
              for (final s in rawSets)
                if (s is Map)
                  LineupSetTarget.fromJson(Map<String, dynamic>.from(s)),
            ]
          : const [],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LineupBlock &&
      other.title == title &&
      _listEquals(other.sets, sets);

  @override
  int get hashCode => Object.hash(title, Object.hashAll(sets));
}

/// A completed-set record — mirrors what the backend folds into
/// `provenance.set_results`.
class WorkoutSetResult {
  const WorkoutSetResult({
    required this.blockIndex,
    required this.setIndex,
    required this.blockTitle,
    this.reps,
    this.durationSec,
    this.weightKg,
    this.restSec,
    this.elapsedSec = 0,
  });

  final int blockIndex;
  final int setIndex;
  final String blockTitle;
  final int? reps;

  /// Actual seconds spent on the set (target duration when timed).
  final int? durationSec;
  final double? weightKg;
  final int? restSec;

  /// Workout-active elapsed seconds at the moment the set completed.
  final int elapsedSec;

  Map<String, dynamic> toJson() => {
    'exercise': blockTitle,
    'block_index': blockIndex,
    'set_index': setIndex,
    'set_number': setIndex + 1,
    if (reps != null) 'reps': reps,
    if (durationSec != null) 'duration_sec': durationSec,
    if (weightKg != null) 'weight_kg': weightKg,
    if (restSec != null) 'rest_sec': restSec,
    'elapsed_sec': elapsedSec,
  };

  factory WorkoutSetResult.fromJson(Map<String, dynamic> json) =>
      WorkoutSetResult(
        blockIndex: _asInt(json['block_index']) ?? 0,
        setIndex:
            _asInt(json['set_index']) ??
            ((_asInt(json['set_number']) ?? 1) - 1),
        blockTitle: (json['exercise'] ?? json['title'] ?? '').toString(),
        reps: _asInt(json['reps']),
        durationSec: _asInt(json['duration_sec']),
        weightKg: _asDouble(json['weight_kg']),
        restSec: _asInt(json['rest_sec']),
        elapsedSec: _asInt(json['elapsed_sec']) ?? 0,
      );
}

/// Media captured mid-session (camera photo/video or mic voice note) that
/// has not been uploaded yet. For a GPS activity these upload to the
/// activity-highlights endpoint after the activity is saved; for a
/// workout-only session there is no activity row yet, so the drafts stay
/// local and only their [clientId]s ride in the workout provenance.
class HighlightDraft {
  const HighlightDraft({
    required this.clientId,
    required this.kind,
    required this.filePath,
    this.durationMs,
    this.caption,
    required this.elapsedSeconds,
    this.exercise,
    this.setNumber,
    required this.capturedAtIso,
    this.syncMode = LogSyncMode.online,
  });

  /// Idempotency key the backend dedupes highlight uploads on.
  final String clientId;

  /// `photo` | `video` | `voice`.
  final String kind;
  final String filePath;
  final int? durationMs;
  final String? caption;

  /// Session-active seconds when captured.
  final int elapsedSeconds;
  final String? exercise;
  final int? setNumber;
  final String capturedAtIso;

  /// Per-item sync choice from the capture sheet (online default).
  final LogSyncMode syncMode;

  Map<String, dynamic> toJson() => {
    'client_id': clientId,
    'kind': kind,
    'file_path': filePath,
    if (durationMs != null) 'duration_ms': durationMs,
    if (caption != null) 'caption': caption,
    'elapsed_seconds': elapsedSeconds,
    if (exercise != null) 'exercise': exercise,
    if (setNumber != null) 'set_number': setNumber,
    'captured_at': capturedAtIso,
    'sync_mode': syncMode.key,
  };

  factory HighlightDraft.fromJson(Map<String, dynamic> json) => HighlightDraft(
    clientId: (json['client_id'] ?? '').toString(),
    kind: (json['kind'] ?? 'photo').toString(),
    filePath: (json['file_path'] ?? json['path'] ?? '').toString(),
    durationMs: _asInt(json['duration_ms']),
    caption: json['caption']?.toString(),
    elapsedSeconds: _asInt(json['elapsed_seconds']) ?? 0,
    exercise: json['exercise']?.toString(),
    setNumber: _asInt(json['set_number']),
    capturedAtIso: (json['captured_at'] ?? '').toString(),
    syncMode: LogSyncMode.fromKey(json['sync_mode'] as String?),
  );
}

// ---------------------------------------------------------------------------
// Normalisation from programme activities / routines / free entry
// ---------------------------------------------------------------------------

int? _asInt(dynamic v) =>
    v is num ? v.toInt() : (v == null ? null : int.tryParse(v.toString()));

double? _asDouble(dynamic v) => v is num
    ? v.toDouble()
    : (v == null ? null : double.tryParse(v.toString()));

bool _listEquals(List<Object?> a, List<Object?> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

LineupSetTarget _targetFromMap(Map<String, dynamic> m) {
  var durationSec =
      _asInt(m['duration_sec']) ??
      _asInt(m['duration_seconds']) ??
      _asInt(m['duration_secs']);
  durationSec ??= _asInt(m['duration_minutes']) != null
      ? _asInt(m['duration_minutes'])! * 60
      : (_asInt(m['duration_mins']) != null
            ? _asInt(m['duration_mins'])! * 60
            : null);
  return LineupSetTarget(
    reps: _asInt(m['reps']),
    durationSec: durationSec,
    weightKg: _asDouble(m['weight_kg']),
    restSec:
        _asInt(m['rest_sec']) ?? _asInt(m['rest_seconds']) ?? _asInt(m['rest']),
  );
}

/// Builds set targets from a `sets` value that may be a count or a list of
/// per-set maps. Falls back to [countFallback] sets of [single] when the
/// shape carries neither.
List<LineupSetTarget> _targetsFromSetsValue(
  dynamic setsValue,
  LineupSetTarget single, {
  int countFallback = 1,
}) {
  if (setsValue is List && setsValue.isNotEmpty) {
    final targets = <LineupSetTarget>[];
    for (final entry in setsValue) {
      targets.add(
        entry is Map
            ? _targetFromMap(Map<String, dynamic>.from(entry))
            : single,
      );
    }
    return targets;
  }
  final count = _asInt(setsValue) ?? countFallback;
  return List.generate(count <= 0 ? 1 : count, (_) => single);
}

/// Programme activity map -> lineup.
///
/// If the activity carries an `exercises` list, each entry becomes a block
/// (with that entry's own sets/reps when present). Otherwise a single block
/// titled by the activity, using its `sets`/`reps`/`duration_*` fields:
/// reps-based when `reps` is present, otherwise timed — a whole-activity
/// `duration_minutes` is split evenly across the sets.
List<LineupBlock> lineupFromProgrammeActivity(
  Map<String, dynamic> activity, {
  String? fallbackTitle,
}) {
  final activityTitle =
      (activity['name'] ?? activity['title'] ?? fallbackTitle ?? 'Workout')
          .toString();

  final exercises = activity['exercises'];
  if (exercises is List && exercises.isNotEmpty) {
    final blocks = <LineupBlock>[];
    for (final raw in exercises) {
      if (raw is String) {
        blocks.add(LineupBlock(title: raw, sets: const [LineupSetTarget()]));
        continue;
      }
      if (raw is! Map) continue;
      final ex = Map<String, dynamic>.from(raw);
      final title =
          (ex['name'] ?? ex['title'] ?? ex['exercise'] ?? activityTitle)
              .toString();
      final single = _targetFromMap(ex);
      // A whole-activity duration must not be copied onto every exercise.
      final perSet = LineupSetTarget(
        reps: single.reps,
        durationSec:
            _asInt(ex['duration_sec']) ?? _asInt(ex['duration_seconds']),
        weightKg: single.weightKg,
        restSec: single.restSec,
      );
      blocks.add(
        LineupBlock(
          title: title,
          sets: _targetsFromSetsValue(
            ex['sets'] ?? ex['set_targets'],
            perSet,
            countFallback: _asInt(ex['sets_count']) ?? 1,
          ),
        ),
      );
    }
    if (blocks.isNotEmpty) return blocks;
  }

  final setCount = _asInt(activity['sets']) ?? 1;
  final reps = _asInt(activity['reps']);
  int? durationSec;
  if (reps == null) {
    durationSec =
        _asInt(activity['duration_sec']) ??
        _asInt(activity['duration_seconds']);
    durationSec ??= _asInt(activity['duration_minutes']) != null
        ? (_asInt(activity['duration_minutes'])! *
                  60 /
                  (setCount <= 0 ? 1 : setCount))
              .round()
        : (_asInt(activity['duration_mins']) != null
              ? (_asInt(activity['duration_mins'])! *
                        60 /
                        (setCount <= 0 ? 1 : setCount))
                    .round()
              : null);
  }
  final target = LineupSetTarget(
    reps: reps,
    durationSec: durationSec,
    weightKg: _asDouble(activity['weight_kg']),
    restSec:
        _asInt(activity['rest_sec']) ??
        _asInt(activity['rest_seconds']) ??
        _asInt(activity['rest']),
  );
  return [
    LineupBlock(
      title: activityTitle,
      sets: _targetsFromSetsValue(
        activity['sets'],
        target,
        countFallback: setCount,
      ),
    ),
  ];
}

/// Routine -> single-block lineup (spec: title = routine display name, one
/// set of `{durationSec: target if unit min else reps: target}`).
/// `unit` values on a routine are `min`/`sec`/`reps` and friends; anything
/// time-like maps to duration, everything else to reps.
LineupBlock lineupBlockFromRoutineFields({
  required String title,
  required int target,
  required String unit,
}) {
  final u = unit.trim().toLowerCase();
  final isMinutes =
      u == 'min' || u == 'mins' || u == 'minute' || u == 'minutes';
  final isSeconds =
      u == 'sec' || u == 'secs' || u == 'second' || u == 'seconds' || u == 's';
  final targetSet = isMinutes
      ? LineupSetTarget(durationSec: target * 60)
      : isSeconds
      ? LineupSetTarget(durationSec: target)
      : LineupSetTarget(reps: target);
  return LineupBlock(
    title: title.isEmpty ? 'Routine' : title,
    sets: [targetSet],
  );
}

/// Free workout setup (user-typed exercise + sets/reps/rest).
LineupBlock lineupBlockFromFreeExercise({
  required String name,
  int sets = 1,
  int? reps,
  int? durationSec,
  double? weightKg,
  int? restSec,
}) {
  final target = LineupSetTarget(
    reps: reps,
    durationSec: durationSec,
    weightKg: weightKg,
    restSec: restSec,
  );
  return LineupBlock(
    title: name.trim().isEmpty ? 'Workout' : name.trim(),
    sets: List.generate(sets <= 0 ? 1 : sets, (_) => target),
  );
}

// ---------------------------------------------------------------------------
// Programme schedule flattening + activity keys
// ---------------------------------------------------------------------------

/// One activity found inside a programme schedule, with the numbers needed
/// to build its progress key.
class ProgrammeActivityRef {
  const ProgrammeActivityRef({
    required this.activity,
    required this.weekNumber,
    required this.dayNumber,
    required this.activityIndex,
    this.timing,
  });

  final Map<String, dynamic> activity;

  /// 1-based week parsed from the schedule key (`week_1` -> 1), or the raw
  /// key index when the schedule uses plain ints.
  final int weekNumber;

  /// 1-based day parsed from the schedule key (`day_2` -> 2, Monday -> 1).
  final int dayNumber;
  final int activityIndex;
  final String? timing;

  String get title =>
      (activity['title'] ?? activity['name'] ?? 'Workout').toString();

  /// Backend-canonical progress key for marketplace schedules
  /// (`w{week}_d{day}_{idx}`, the shape the today dashboard emits).
  String get canonicalKey {
    final embedded = (activity['activity_key'] ?? '').toString();
    if (embedded.isNotEmpty) return embedded;
    final t = timing == null || timing!.isEmpty ? '' : '${timing}_';
    return 'w${weekNumber}_d${dayNumber}_$t$activityIndex';
  }
}

const Map<String, int> _weekdayNumbers = {
  'monday': 1,
  'mon': 1,
  'tuesday': 2,
  'tue': 2,
  'tues': 2,
  'wednesday': 3,
  'wed': 3,
  'thursday': 4,
  'thu': 4,
  'thur': 4,
  'thurs': 4,
  'friday': 5,
  'fri': 5,
  'saturday': 6,
  'sat': 6,
  'sunday': 7,
  'sun': 7,
};

/// Day token (`Monday`, `day_3`, `3`) -> 1-based day number, or null.
int? programmeDayNumber(String day) {
  final lower = day.trim().toLowerCase();
  final named = _weekdayNumbers[lower];
  if (named != null) return named;
  final digits = RegExp(r'\d+').firstMatch(lower)?.group(0);
  return digits == null ? null : int.tryParse(digits);
}

int _scheduleNumber(String key, int fallback) {
  final digits = RegExp(r'\d+').firstMatch(key)?.group(0);
  final parsed = digits == null ? null : int.tryParse(digits);
  return parsed ?? programmeDayNumber(key) ?? fallback;
}

/// Flattens a programme `schedule` (dict `week_N -> day_M -> [activities]`,
/// plain-int/weekday-name dicts, or the legacy list-of-entries shape) into
/// ordered activity refs. Non-map activity entries are skipped.
List<ProgrammeActivityRef> flattenProgrammeSchedule(dynamic schedule) {
  final refs = <ProgrammeActivityRef>[];
  if (schedule is Map) {
    var weekFallback = 0;
    for (final weekEntry in schedule.entries) {
      weekFallback += 1;
      final weekNumber = _scheduleNumber('${weekEntry.key}', weekFallback);
      final days = weekEntry.value;
      if (days is! Map) continue;
      var dayFallback = 0;
      for (final dayEntry in days.entries) {
        dayFallback += 1;
        final dayNumber = _scheduleNumber('${dayEntry.key}', dayFallback);
        final activities = dayEntry.value;
        if (activities is! List) continue;
        for (var i = 0; i < activities.length; i++) {
          final raw = activities[i];
          if (raw is! Map) continue;
          final activity = Map<String, dynamic>.from(raw);
          refs.add(
            ProgrammeActivityRef(
              activity: activity,
              weekNumber: weekNumber,
              dayNumber: dayNumber,
              activityIndex: i,
              timing:
                  (activity['timing'] ??
                          activity['session_type'] ??
                          activity['time_of_day'])
                      ?.toString(),
            ),
          );
        }
      }
    }
  } else if (schedule is List) {
    for (var i = 0; i < schedule.length; i++) {
      final raw = schedule[i];
      if (raw is! Map) continue;
      final entry = Map<String, dynamic>.from(raw);
      final nested = entry['activity'];
      final activity = nested is Map
          ? Map<String, dynamic>.from(nested)
          : entry;
      refs.add(
        ProgrammeActivityRef(
          activity: activity,
          weekNumber: _asInt(entry['week']) ?? 1,
          dayNumber:
              _asInt(entry['day']) ??
              programmeDayNumber('${entry['day'] ?? ''}') ??
              1,
          activityIndex: i,
          timing: (activity['timing'] ?? entry['time_of_day'])?.toString(),
        ),
      );
    }
  }
  return refs;
}

/// Canonical backend progress key (`w{week}_d{day}_{idx}`).
String canonicalProgrammeActivityKey({
  required int weekNumber,
  required int dayNumber,
  required int activityIndex,
  String? timing,
}) {
  final t = timing == null || timing.isEmpty ? '' : '${timing}_';
  return 'w${weekNumber}_d${dayNumber}_$t$activityIndex';
}

/// Progress key for the programme focus screen.
///
/// Preference order: an `activity_key` embedded in the activity map (the
/// backend's own key) wins; otherwise the task-specified fallback
/// `w{weekIndex}_d{day}_a{activityIndex}` with the day normalised to its
/// 1-based number when it is a weekday name/`day_N` token. (The marketplace
/// backend also emits `w{w}_d{d}_{idx}` keys — see [flattenProgrammeSchedule]
/// refs — but the focus screen's route params are 0-based indices, so the
/// embedded-key-first rule keeps web/mobile keys aligned whenever the
/// schedule carries one.)
String programmeActivityKeyFor({
  required int weekIndex,
  required String day,
  required int activityIndex,
  Map<String, dynamic>? activity,
}) {
  final embedded = (activity?['activity_key'] ?? '').toString();
  if (embedded.isNotEmpty) return embedded;
  final dayToken =
      programmeDayNumber(day)?.toString() ?? day.trim().toLowerCase();
  return 'w${weekIndex}_d${dayToken}_a$activityIndex';
}
