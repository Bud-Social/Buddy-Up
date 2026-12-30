import 'dart:ui' show Offset;

/// Parsed workout/activity metrics for feed cards and share cards.
///
/// Ported from the private parsers that used to live in
/// `post_share_card.dart` (web `lib/workoutMetrics.ts` parity): activity
/// summary shape first, then workout / countdown / routine shapes. Unknown
/// raw keys (e.g. `source`) are never surfaced — only formatted metrics.
class WorkoutMetricsResult {
  const WorkoutMetricsResult({
    required this.title,
    required this.metrics,
    this.routePoints = const [],
  });

  final String title;
  final List<({String label, String value, bool orange})> metrics;

  /// Route points as `Offset(lng, lat)` (longitude in dx, latitude in dy),
  /// matching the backend's `[[lat, lng], ...]` storage order.
  final List<Offset> routePoints;
}

/// Parses a `workout_log_data`-style payload into display-ready metrics
/// plus route points. Returns null when no recognised metric shape is
/// present (route-only payloads still parse via [extractWorkoutRoutePoints]).
WorkoutMetricsResult? parseWorkoutMetricsResult(
  Map<String, dynamic>? data, [
  String postType = 'workout_log',
]) {
  if (data == null) return null;
  final parsed = _parseMetrics(data, postType);
  if (parsed == null) return null;
  return WorkoutMetricsResult(
    title: parsed.title,
    metrics: parsed.metrics,
    routePoints: extractWorkoutRoutePoints(data),
  );
}

/// Extracts `[[lat, lng], ...]` route points as `Offset(lng, lat)`.
List<Offset> extractWorkoutRoutePoints(Map<String, dynamic>? data) {
  final raw = data?['route'];
  if (raw is! List) return const [];
  final points = <Offset>[];
  for (final item in raw) {
    if (item is List && item.length >= 2) {
      final lat = double.tryParse('${item[0]}');
      final lng = double.tryParse('${item[1]}');
      if (lat != null && lng != null) points.add(Offset(lng, lat));
    }
  }
  return points;
}

// ── Metrics parsing (port of web lib/workoutMetrics.ts) ─────────────────────

({String title, List<({String label, String value, bool orange})> metrics})?
_parseMetrics(Map<String, dynamic> data, String postType) {
  if (postType == 'workout_log') {
    final summary = _parseActivitySummary(data);
    if (summary != null) return summary;
  }
  if (postType == 'workout_log' || postType == 'countdown') {
    return _parseWorkoutMetrics(data);
  }
  // Synthetic delegations (activity/routine cards) carry their own shapes.
  return _parseActivitySummary(data) ?? _parseWorkoutMetrics(data);
}

String? _numText(dynamic value) {
  if (value == null) return null;
  if (value is num) {
    if (!value.isFinite) return null;
    final rounded = (value * 10).round() / 10;
    return rounded == rounded.roundToDouble()
        ? '${rounded.toInt()}'
        : '$rounded';
  }
  final s = '$value'.trim();
  return s.isEmpty ? null : s;
}

double? _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse('$value');
}

String? _formatKm(double? meters) {
  if (meters == null || !meters.isFinite || meters <= 0) return null;
  final km = (meters / 1000 * 10).round() / 10;
  return km == km.roundToDouble() ? '${km.toInt()} km' : '$km km';
}

String? _formatDurationShort(double? seconds) {
  if (seconds == null || !seconds.isFinite || seconds <= 0) return null;
  if (seconds < 60) return '${seconds.round()}s';
  final h = (seconds / 3600).floor();
  final m = ((seconds % 3600) / 60).round();
  if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}m';
  return '${m}m';
}

String? _formatPace(double? secPerKm) {
  if (secPerKm == null || !secPerKm.isFinite || secPerKm <= 0) return null;
  final m = (secPerKm / 60).floor();
  final s = (secPerKm % 60).round();
  return '$m:${s.toString().padLeft(2, '0')}';
}

String _withCommas(int value) {
  final s = '$value';
  final buffer = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buffer.write(',');
    buffer.write(s[i]);
  }
  return buffer.toString();
}

({String title, List<({String label, String value, bool orange})> metrics})?
_parseActivitySummary(Map<String, dynamic> data) {
  final activityType = _numText(data['activity_type']);
  var distanceKm = _asDouble(data['distance_meters']);
  if (distanceKm != null && distanceKm > 0) {
    distanceKm = distanceKm / 1000;
  } else {
    distanceKm = _asDouble(data['distance_km']);
    if (distanceKm != null && !distanceKm.isFinite) distanceKm = null;
  }
  if (activityType == null && distanceKm == null) return null;

  final type = (activityType ?? 'activity').toLowerCase();
  final title = type.isEmpty
      ? 'Activity'
      : '${type[0].toUpperCase()}${type.substring(1)}';

  var seconds = _asDouble(data['duration_seconds']) ?? 0;
  if (!(seconds > 0)) {
    seconds = (_asDouble(data['duration_minutes']) ?? 0) * 60;
  }

  final metrics = <({String label, String value, bool orange})>[];
  final distance = _formatKm(
    distanceKm != null && distanceKm.isFinite ? distanceKm * 1000 : null,
  );
  if (distance != null) {
    metrics.add((label: 'Distance', value: distance, orange: false));
  }
  final duration = _formatDurationShort(seconds > 0 ? seconds : null);
  if (duration != null) {
    metrics.add((label: 'Time', value: duration, orange: false));
  }

  final isRide = type == 'cycle';
  final derivedPace = seconds > 0 && distanceKm != null && distanceKm > 0
      ? seconds / distanceKm
      : null;
  final derivedSpeed = seconds > 0 && distanceKm != null && distanceKm > 0
      ? distanceKm / (seconds / 3600)
      : null;
  if (isRide) {
    final speed = _asDouble(data['avg_speed_kmh']) ?? derivedSpeed;
    if (speed != null && speed.isFinite && speed > 0) {
      final rounded = (speed * 10).round() / 10;
      final text = rounded == rounded.roundToDouble()
          ? '${rounded.toInt()}'
          : '$rounded';
      metrics.add((label: 'Speed', value: '$text km/h', orange: false));
    }
  } else {
    final pace = _asDouble(data['avg_pace']) ?? derivedPace;
    final formatted = _formatPace(pace);
    if (formatted != null) {
      metrics.add((label: 'Pace', value: '$formatted/km', orange: false));
    }
  }

  final steps = _asDouble(data['steps']);
  if (steps != null && steps > 0) {
    metrics.add((
      label: 'Steps',
      value: _withCommas(steps.round()),
      orange: false,
    ));
  }
  final calories = _asDouble(data['calories'] ?? data['calories_burned']);
  if (calories != null && calories > 0) {
    metrics.add((
      label: 'Calories',
      value: '${calories.round()}',
      orange: true,
    ));
  }
  if (metrics.length < 5) {
    final speed = _asDouble(data['avg_speed_kmh']) ?? derivedSpeed;
    final hasSpeed = metrics.any((m) => m.label == 'Speed');
    final hasPace = metrics.any((m) => m.label == 'Pace');
    if (!hasSpeed && speed != null && speed.isFinite && speed > 0) {
      final rounded = (speed * 10).round() / 10;
      final text = rounded == rounded.roundToDouble()
          ? '${rounded.toInt()}'
          : '$rounded';
      metrics.add((label: hasPace ? 'Avg speed' : 'Speed', value: '$text km/h', orange: false));
    }
  }
  return metrics.isEmpty ? null : (title: title, metrics: metrics.take(5).toList());
}

({String title, List<({String label, String value, bool orange})> metrics})?
_parseWorkoutMetrics(Map<String, dynamic> data) {
  // Routine shape (synthetic delegation + live routine shares).
  final routineName = _numText(data['routine_name'] ?? data['routineName']);
  if (routineName != null) {
    final metrics = <({String label, String value, bool orange})>[];
    final streak = _numText(data['streak']);
    if (streak != null) {
      metrics.add((label: 'Streak', value: streak, orange: false));
    }
    final target = _numText(data['target']);
    if (target != null) {
      final unit = _numText(data['unit']) ?? '';
      metrics.add((
        label: 'Target',
        value: unit.isEmpty ? target : '$target $unit',
        orange: false,
      ));
    }
    final checkins = _numText(data['checkin_count']);
    if (checkins != null && metrics.length < 5) {
      metrics.add((label: 'Check-ins', value: checkins, orange: true));
    }
    if (metrics.isNotEmpty) return (title: routineName, metrics: metrics);
  }

  // Countdown shape (legacy snapshot keys + live-merged keys).
  final countdownReason = _numText(
    data['countdown_reason'] ?? data['display_reason'],
  );
  if (countdownReason != null) {
    final unit = _numText(data['countdown_unit'] ?? data['unit']) ?? 'days';
    final count = _numText(data['count'] ?? data['current_count']);
    final target = _numText(data['target_count'] ?? data['target']);
    final streak = _numText(data['elapsed_units']);
    final metrics = <({String label, String value, bool orange})>[];
    if (count != null) {
      final targetNum = target != null ? double.tryParse(target) : null;
      metrics.add((
        label: targetNum != null && targetNum > 0 ? '$unit / $target' : unit,
        value: count,
        orange: false,
      ));
    }
    final streakNum = streak != null ? double.tryParse(streak) : null;
    final countNum = count != null ? double.tryParse(count) : null;
    if (streakNum != null && streakNum > 0 && streakNum != countNum) {
      metrics.add((label: 'Streak', value: streak!, orange: false));
    }
    final highest = _numText(data['highest_count']);
    if (highest != null && metrics.length < 5) {
      final highestNum = double.tryParse(highest);
      if (highestNum != null && highestNum > 0 && highestNum != countNum) {
        metrics.add((label: 'Highest', value: highest, orange: false));
      }
    }
    if (data['countdown_type'] == 'automatic') {
      metrics.add((label: 'Mode', value: 'Automatic', orange: true));
    }
    return metrics.isEmpty ? null : (title: countdownReason, metrics: metrics);
  }

  // Exercise list shape.
  final rawExercises = data['exercises'];
  if (rawExercises is List && rawExercises.isNotEmpty) {
    final exercises = rawExercises
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (exercises.isNotEmpty) {
      final names = exercises
          .map((e) => _numText(e['name']))
          .whereType<String>()
          .toList();
      final title = names.length > 1
          ? '${names[0]} +${names.length - 1} more'
          : (names.isNotEmpty ? names[0] : 'Workout');
      final first = exercises.first;
      final metrics = <({String label, String value, bool orange})>[];
      final sets = _numText(first['sets']);
      if (sets != null) {
        metrics.add((label: 'Sets', value: sets, orange: false));
      }
      final reps = _numText(first['reps']);
      if (reps != null) {
        metrics.add((label: 'Reps', value: reps, orange: false));
      }
      final weight = _numText(first['weight'] ?? first['weight_kg']);
      if (weight != null) {
        metrics.add((label: 'kg', value: weight, orange: true));
      }
      return metrics.isEmpty ? null : (title: title, metrics: metrics);
    }
  }

  // Flat workout / activity shape.
  final isActivity =
      _numText(data['activity_type']) != null ||
      _numText(data['distance_km']) != null;
  final title =
      _numText(data['exercise']) ??
      _numText(data['activity_type']) ??
      _numText(data['title']) ??
      'Workout';
  final metrics = <({String label, String value, bool orange})>[];
  if (isActivity) {
    final distance = _numText(data['distance_km']);
    if (distance != null) {
      metrics.add((label: 'km', value: distance, orange: false));
    }
    final duration = _numText(data['duration_minutes']);
    if (duration != null) {
      metrics.add((label: 'min', value: duration, orange: false));
    }
    final calories = _numText(data['calories'] ?? data['calories_burned']);
    if (calories != null) {
      metrics.add((label: 'Cal', value: calories, orange: true));
    }
  } else {
    final sets = _numText(data['sets']);
    if (sets != null) {
      metrics.add((label: 'Sets', value: sets, orange: false));
    }
    final reps = _numText(data['reps']);
    if (reps != null) {
      metrics.add((label: 'Reps', value: reps, orange: false));
    }
    final weight = _numText(data['weight_kg'] ?? data['weight']);
    final calories = _numText(data['calories'] ?? data['calories_burned']);
    if (weight != null) {
      metrics.add((label: 'kg', value: weight, orange: true));
    } else if (calories != null) {
      metrics.add((label: 'Cal', value: calories, orange: true));
    }
  }
  return metrics.isEmpty ? null : (title: title, metrics: metrics);
}
