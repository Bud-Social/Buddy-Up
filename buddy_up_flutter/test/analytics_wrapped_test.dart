import 'package:buddy_up_flutter/features/analytics/providers/analytics_provider.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fixture shaped like the landed `GET /analytics/wrapped/` payload
/// (engine.build_wrapped): current/previous window metrics, delta_pct
/// with nulls, and the highlights block.
Map<String, dynamic> wrappedFixture() => {
  'period': 'week',
  'label': 'This week',
  'current': {
    'activity_count': 4,
    'activity_minutes': 180.0,
    'activity_distance_km': 25.5,
    'activity_calories': 900.0,
    'workout_count': 3,
    'workout_minutes': 140.0,
    'workout_calories': 400.0,
    'routine_checkins_done': 5,
    'routine_checkins_skipped': 1,
    'routine_completion_pct': 83.3,
    'countdown_advances': 2,
    'body_weight_latest_kg': 71.0,
    'body_weight_change_kg': -1.0,
    'active_days': 5,
    'best_streak_days': 3,
    'top_exercise': 'Squat',
    'top_activity_type': 'run',
    'highlights_captured_count': 2,
    'day_logs_count': 4,
  },
  'previous': {
    'activity_count': 2,
    'activity_minutes': 90.0,
    'activity_distance_km': 12.75,
    'workout_count': 3,
    'routine_checkins_done': 5,
    'active_days': 2,
    'best_streak_days': 1,
    'top_exercise': null,
    'top_activity_type': null,
    'highlights_captured_count': 0,
    'day_logs_count': 1,
  },
  'delta_pct': {
    'activity_distance_km': 100.0,
    'workout_count': 0.0,
    'routine_checkins_done': 0.0,
    'active_days': 150.0,
    'highlights_captured_count': null,
  },
  'highlights': {
    'active_days': 5,
    'best_streak_days': 3,
    'total_distance_km': 25.5,
    'workouts': 3,
    'routine_completion_pct': 83.3,
    'top_exercise': 'Squat',
    'top_activity_type': 'run',
    'highlights_captured_count': 2,
    'day_logs_count': 4,
  },
};

void main() {
  group('AnalyticsWrapped parsing', () {
    test('period, label, current and highlights land', () {
      final w = AnalyticsWrapped.fromJson(wrappedFixture());
      expect(w.period, 'week');
      expect(w.label, 'This week');
      expect(w.current.firstNum(['activity_distance_km']), 25.5);
      expect(w.current.firstNum(['workout_count']), 3);
      expect(w.highlights.activeDays, 5);
      expect(w.highlights.bestStreakDays, 3);
      expect(w.highlights.totalDistanceKm, 25.5);
      expect(w.highlights.topExercise, 'Squat');
      expect(w.highlights.topActivityType, 'run');
      expect(w.highlights.highlightsCapturedCount, 2);
      expect(w.highlights.dayLogsCount, 4);
      expect(w.highlights.routineCompletionPct, 83.3);
    });

    test('delta_pct nulls are dropped, real deltas kept', () {
      final w = AnalyticsWrapped.fromJson(wrappedFixture());
      expect(w.deltaPct['activity_distance_km'], 100.0);
      expect(w.deltaPct.containsKey('highlights_captured_count'), isFalse);
      expect(w.deltaFor(['activity_distance_km']), 100.0);
      expect(w.deltaFor(['workout_count']), 0.0);
    });

    test('delta falls back to current vs previous computation', () {
      final fixture = wrappedFixture()..['delta_pct'] = <String, dynamic>{};
      final w = AnalyticsWrapped.fromJson(fixture);
      // 25.5 vs 12.75 -> +100%
      expect(w.deltaFor(['activity_distance_km']), closeTo(100.0, 0.01));
      // active_days 5 vs 2 -> +150%
      expect(w.deltaFor(['active_days']), closeTo(150.0, 0.01));
    });

    test('no previous baseline means no delta, not a crash', () {
      final fixture = wrappedFixture();
      (fixture['previous'] as Map<String, dynamic>)['activity_distance_km'] = 0;
      (fixture['delta_pct'] as Map<String, dynamic>).remove(
        'activity_distance_km',
      );
      final w = AnalyticsWrapped.fromJson(fixture);
      expect(w.deltaFor(['activity_distance_km']), isNull);
    });

    test('null top_exercise in highlights reads as empty', () {
      final h = WrappedHighlights.fromJson({
        'top_exercise': null,
        'top_activity_type': null,
      });
      expect(h.topExercise, '');
      expect(h.topActivityType, '');
    });

    test('empty payload parses to defaults', () {
      final w = AnalyticsWrapped.fromJson({});
      expect(w.period, '');
      expect(w.highlights.activeDays, 0);
      expect(w.deltaFor(['activity_distance_km']), isNull);
    });
  });

  group('AnalyticsSeries parsing', () {
    test('buckets parse with landed body_weight_avg key', () {
      final series = AnalyticsSeries.tryParse({
        'bucket_unit': 'day',
        'buckets': [
          {
            'label': 'Mon',
            'start': '2026-12-01',
            'end': '2026-12-01',
            'activity_minutes': 30.0,
            'distance_km': 5.0,
            'calories': 200.0,
            'workouts': 1,
            'routine_checkins': 2,
            'countdown_advances': 1,
            'body_weight_avg': 71.5,
          },
          {
            'label': 'Tue',
            'start': '2026-12-02',
            'end': '2026-12-02',
            'activity_minutes': 0.0,
            'distance_km': 0.0,
            'calories': 0.0,
            'workouts': 0,
            'routine_checkins': 0,
            'countdown_advances': 0,
            'body_weight_avg': null,
          },
        ],
      });
      expect(series, isNotNull);
      expect(series!.bucketUnit, 'day');
      expect(series.buckets, hasLength(2));
      expect(series.buckets.first.activityMinutes, 30.0);
      expect(series.buckets.first.bodyWeight, 71.5);
      expect(series.buckets.last.bodyWeight, isNull);
      expect(series.values((b) => b.workouts.toDouble()), [1.0, 0.0]);
      expect(series.labels, ['Mon', 'Tue']);
    });

    test('missing series parses to null (older payloads)', () {
      expect(AnalyticsSeries.tryParse(null), isNull);
      expect(AnalyticsSeries.tryParse({'nope': 1}), isNull);
    });
  });
}
