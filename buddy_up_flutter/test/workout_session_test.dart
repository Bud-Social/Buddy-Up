import 'package:buddy_up_flutter/data/models/analytics.dart';
import 'package:buddy_up_flutter/features/analytics/models/workout_session.dart';
import 'package:buddy_up_flutter/features/analytics/providers/workout_session_provider.dart';
import 'package:flutter_test/flutter_test.dart';

/// Controllable clock for the session machine.
class FakeClock {
  FakeClock(this.now);

  DateTime now;

  DateTime call() => now;

  void advance(Duration d) => now = now.add(d);
}

WorkoutSessionMachine _machine(
  FakeClock clock, {
  List<LineupBlock>? lineup,
  Map<String, dynamic> links = const {},
}) {
  final state = WorkoutSessionState(
    sessionId: 'session-1',
    title: 'Test workout',
    lineup:
        lineup ??
        const [
          LineupBlock(
            title: 'Squats',
            sets: [
              LineupSetTarget(reps: 10, restSec: 30),
              LineupSetTarget(reps: 10, restSec: 30),
            ],
          ),
        ],
    configLinks: links,
  );
  return WorkoutSessionMachine(state, clock: clock.call);
}

void main() {
  group('lineup normalisation', () {
    test('programme activity with exercises list becomes one block each', () {
      final lineup = lineupFromProgrammeActivity({
        'name': 'Leg day',
        'exercises': [
          {'name': 'Back squat', 'sets': 3, 'reps': 8, 'rest_sec': 90},
          {'title': 'Walking lunges', 'sets': 2, 'reps': 12},
          'Plank',
        ],
      });
      expect(lineup, hasLength(3));
      expect(lineup[0].title, 'Back squat');
      expect(lineup[0].sets, hasLength(3));
      expect(lineup[0].sets.first.reps, 8);
      expect(lineup[0].sets.first.restSec, 90);
      expect(lineup[1].sets, hasLength(2));
      expect(lineup[2].title, 'Plank');
      expect(lineup[2].sets, hasLength(1));
    });

    test('programme activity without exercises uses sets/reps/duration', () {
      final repsLineup = lineupFromProgrammeActivity({
        'title': 'Push day',
        'sets': 4,
        'reps': 10,
      });
      expect(repsLineup.single.title, 'Push day');
      expect(repsLineup.single.sets, hasLength(4));
      expect(repsLineup.single.sets.every((s) => s.reps == 10), isTrue);

      // Timed: whole-activity duration is split across the sets.
      final timed = lineupFromProgrammeActivity({
        'name': 'Yoga flow',
        'sets': 2,
        'duration_minutes': 20,
      });
      expect(timed.single.sets, hasLength(2));
      expect(timed.single.sets.first.durationSec, 600);
      expect(timed.single.sets.first.reps, isNull);
    });

    test('programme per-set list shape is honoured', () {
      final lineup = lineupFromProgrammeActivity({
        'name': 'Mixed',
        'exercises': [
          {
            'exercise': 'Deadlift',
            'sets': [
              {'reps': 5, 'weight_kg': 100},
              {'reps': 5, 'weight_kg': 110},
            ],
          },
        ],
      });
      expect(lineup.single.sets, hasLength(2));
      expect(lineup.single.sets[1].weightKg, 110);
    });

    test('routine normalisation: minutes -> duration, else reps', () {
      final minutes = lineupBlockFromRoutineFields(
        title: 'Read',
        target: 20,
        unit: 'min',
      );
      expect(minutes.title, 'Read');
      expect(minutes.sets.single.durationSec, 1200);
      expect(minutes.sets.single.reps, isNull);

      final reps = lineupBlockFromRoutineFields(
        title: 'Push-ups',
        target: 15,
        unit: 'reps',
      );
      expect(reps.sets.single.reps, 15);
      expect(reps.sets.single.durationSec, isNull);
    });

    test('free exercise builds repeated targets', () {
      final block = lineupBlockFromFreeExercise(
        name: 'Rows',
        sets: 3,
        reps: 12,
        restSec: 45,
      );
      expect(block.sets, hasLength(3));
      expect(block.sets.every((s) => s.reps == 12 && s.restSec == 45), isTrue);
    });
  });

  group('programme schedule + keys', () {
    test('flattens week_N/day_M dict schedules', () {
      final refs = flattenProgrammeSchedule({
        'week_1': {
          'day_1': [
            {'title': 'Upper body push', 'duration_mins': 45, 'timing': 'morning'},
          ],
          'day_2': [
            {'title': 'Squats', 'duration_mins': 40, 'timing': 'evening'},
          ],
        },
        'week_2': {
          'day_1': [
            {'title': 'Pull', 'timing': 'morning'},
          ],
        },
      });
      expect(refs, hasLength(3));
      expect(refs[0].weekNumber, 1);
      expect(refs[0].dayNumber, 1);
      expect(refs[0].canonicalKey, 'w1_d1_morning_0');
      expect(refs[1].canonicalKey, 'w1_d2_evening_0');
      expect(refs[2].weekNumber, 2);
    });

    test('focus-screen key prefers embedded, else w/d/a fallback', () {
      expect(
        programmeActivityKeyFor(
          weekIndex: 0,
          day: 'Monday',
          activityIndex: 1,
          activity: {'activity_key': 'w1_d1_morning_0'},
        ),
        'w1_d1_morning_0',
      );
      expect(
        programmeActivityKeyFor(
          weekIndex: 0,
          day: 'Monday',
          activityIndex: 1,
        ),
        'w0_d1_a1',
      );
      expect(
        programmeActivityKeyFor(
          weekIndex: 2,
          day: 'day_3',
          activityIndex: 0,
        ),
        'w2_d3_a0',
      );
    });
  });

  group('session state machine', () {
    test('start -> complete set auto-starts rest targeting next set', () {
      final clock = FakeClock(DateTime(2026, 1, 1, 10));
      final machine = _machine(clock);
      machine.start();
      clock.advance(const Duration(seconds: 40));
      machine.completeSet();

      expect(machine.phase, WorkoutPhase.resting);
      expect(machine.state.results, hasLength(1));
      expect(machine.state.results.single.reps, 10);
      expect(machine.state.results.single.durationSec, 40);
      expect(machine.restRemainingSec, 30);
      expect(machine.state.upNext, isNotNull);
      expect(machine.state.upNext!.setNumber, 2);

      clock.advance(const Duration(seconds: 30));
      expect(machine.tick(), isTrue);
      expect(machine.phase, WorkoutPhase.working);
      expect(machine.state.setIndex, 1);
      // Session total includes the rest; work total does not.
      expect(machine.state.totalElapsedSecAt(clock.now), 70);
      expect(machine.state.accumulatedWorkSec, 40);
    });

    test('back during rest undoes the completed set', () {
      final clock = FakeClock(DateTime(2026, 1, 1, 10));
      final machine = _machine(clock);
      machine.start();
      clock.advance(const Duration(seconds: 20));
      machine.completeSet();
      expect(machine.phase, WorkoutPhase.resting);

      machine.back();
      expect(machine.phase, WorkoutPhase.working);
      expect(machine.state.results, isEmpty);
      expect(machine.state.setIndex, 0);
      expect(machine.currentSetElapsedSec, 0);
    });

    test('pause freezes elapsed; resume continues', () {
      final clock = FakeClock(DateTime(2026, 1, 1, 10));
      final machine = _machine(clock);
      machine.start();
      clock.advance(const Duration(seconds: 25));
      machine.pause();
      expect(machine.totalElapsedSec, 25);

      clock.advance(const Duration(minutes: 5));
      expect(machine.totalElapsedSec, 25, reason: 'paused time excluded');

      machine.resume();
      clock.advance(const Duration(seconds: 5));
      expect(machine.totalElapsedSec, 30);
      expect(machine.currentSetElapsedSec, 30);
    });

    test('pause during rest freezes the rest countdown', () {
      final clock = FakeClock(DateTime(2026, 1, 1, 10));
      final machine = _machine(clock);
      machine.start();
      clock.advance(const Duration(seconds: 10));
      machine.completeSet();
      expect(machine.restRemainingSec, 30);

      machine.pause();
      clock.advance(const Duration(minutes: 2));
      expect(machine.restRemainingSec, 30);
      expect(machine.state.pausedFromRest, isTrue);

      machine.resume();
      expect(machine.phase, WorkoutPhase.resting);
      expect(machine.restRemainingSec, 30);
      clock.advance(const Duration(seconds: 15));
      expect(machine.restRemainingSec, 15);
    });

    test('skipRest advances; last set completes to finished', () {
      final clock = FakeClock(DateTime(2026, 1, 1, 10));
      final machine = _machine(clock);
      machine.start();
      machine.completeSet();
      machine.skipRest();
      expect(machine.phase, WorkoutPhase.working);
      expect(machine.state.setIndex, 1);

      machine.completeSet();
      expect(machine.phase, WorkoutPhase.finished);
      expect(machine.state.results, hasLength(2));
    });

    test('manual rest mid-set returns to same set with clock preserved', () {
      final clock = FakeClock(DateTime(2026, 1, 1, 10));
      final machine = _machine(clock);
      machine.start();
      clock.advance(const Duration(seconds: 12));
      machine.startRest(const Duration(seconds: 20).inSeconds);
      expect(machine.phase, WorkoutPhase.resting);
      clock.advance(const Duration(seconds: 20));
      expect(machine.tick(), isTrue);
      expect(machine.phase, WorkoutPhase.working);
      expect(machine.state.setIndex, 0);
      expect(machine.currentSetElapsedSec, 12);
    });

    test('adjustRest shifts the rest end', () {
      final clock = FakeClock(DateTime(2026, 1, 1, 10));
      final machine = _machine(clock);
      machine.start();
      machine.completeSet();
      machine.adjustRest(15);
      expect(machine.restRemainingSec, 45);
      machine.adjustRest(-15);
      expect(machine.restRemainingSec, 30);
    });
  });

  group('workout log payload', () {
    test('reps-based session totals reps and folds provenance', () {
      final clock = FakeClock(DateTime(2026, 1, 1, 10));
      final machine = _machine(
        clock,
        links: const {
          'routine_id': 'r1',
          'programme_activity_key': 'w1_d1_0',
          'booking_session_id': 'b1',
        },
      );
      machine.start();
      clock.advance(const Duration(seconds: 60));
      machine.completeSet();
      machine.skipRest();
      clock.advance(const Duration(seconds: 60));
      machine.completeSet();

      final payload = buildWorkoutLogPayload(
        machine.state,
        machine.totalElapsedSec,
      );
      expect(payload['workout_type'], 'strength');
      expect(payload['exercise'], 'Squats');
      expect(payload['sets'], 2);
      expect(payload['reps'], 20);
      expect(payload['duration_minutes'], 2);
      expect(payload['source_event_id'], 'session-1');
      expect(payload['routine_id'], 'r1');
      expect(payload['links']['booking_session_id'], 'b1');
      final provenance = payload['provenance'] as Map<String, dynamic>;
      expect(provenance['source'], 'workout_timer');
      expect(provenance['set_results'], hasLength(2));
      expect(provenance['routine_id'], 'r1');
    });

    test('timed session omits reps', () {
      final clock = FakeClock(DateTime(2026, 1, 1, 10));
      final machine = _machine(
        clock,
        lineup: const [
          LineupBlock(
            title: 'Plank',
            sets: [LineupSetTarget(durationSec: 60)],
          ),
        ],
      );
      machine.start();
      clock.advance(const Duration(seconds: 60));
      machine.completeSet();

      final payload = buildWorkoutLogPayload(
        machine.state,
        machine.totalElapsedSec,
      );
      expect(payload.containsKey('reps'), isFalse);
      expect(payload['duration_minutes'], 1);
      expect(payload['sets'], 1);
    });
  });

  group('checkpoint round-trip', () {
    test('state serialises and restores incl. drafts and results', () {
      final clock = FakeClock(DateTime(2026, 1, 1, 10));
      final machine = _machine(clock, links: const {'routine_id': 'r9'});
      machine.start();
      clock.advance(const Duration(seconds: 10));
      machine.completeSet();
      machine.addHighlightDraft(
        const HighlightDraft(
          clientId: 'c1',
          kind: 'photo',
          filePath: '/tmp/a.jpg',
          elapsedSeconds: 10,
          exercise: 'Squats',
          setNumber: 1,
          capturedAtIso: '2026-01-01T10:00:10Z',
        ),
      );

      final restored = WorkoutSessionState.fromCheckpointJson(
        machine.state.toCheckpointJson(),
      );
      expect(restored.sessionId, 'session-1');
      expect(restored.phase, WorkoutPhase.resting);
      expect(restored.results, hasLength(1));
      expect(restored.highlightDrafts.single.clientId, 'c1');
      expect(restored.highlightDrafts.single.filePath, '/tmp/a.jpg');
      expect(restored.configLinks['routine_id'], 'r9');
      expect(restored.lineup.single.title, 'Squats');
    });
  });

  group('highlight + today parsing', () {
    test('ActivityHighlight reads nested summary and file fallbacks', () {
      final highlights = parseActivityHighlights({
        'data': [
          {
            'id': 'h1',
            'activity': {
              'id': 'a1',
              'activity_type': 'run',
              'started_at': '2026-01-01T09:00:00Z',
              'duration_seconds': 600,
              'distance_meters': 1500,
            },
            'kind': 'photo',
            'file_url': 'https://cdn.example.com/x.jpg',
            'caption': 'Summit',
            'elapsed_seconds': 300,
          },
          {
            'id': 'h2',
            'activity_id': 'a2',
            'kind': 'voice',
            'url': 'https://cdn.example.com/y.m4a',
            'duration_ms': 4200,
          },
        ],
      });
      expect(highlights, hasLength(2));
      expect(highlights[0].activityId, 'a1');
      expect(highlights[0].activitySummary?['activity_type'], 'run');
      expect(highlights[0].elapsedSeconds, 300);
      expect(highlights[1].activityId, 'a2');
      expect(highlights[1].fileUrl, 'https://cdn.example.com/y.m4a');
      expect(highlights[1].durationMs, 4200);
    });

    test('AnalyticsToday parses the backend sections defensively', () {
      final today = AnalyticsToday.fromJson({
        'date': '2026-01-01',
        'routines_due': [
          {'id': 'r1', 'display_name': 'Read'},
        ],
        'countdowns_ready': [
          {'id': 'c1', 'reason': 'Gym'},
        ],
        'programme_today': [
          {
            'programme_id': 'p1',
            'activity_title': 'Squats',
            'activity_key': 'w1_d1_0',
            'week': 1,
            'day': 'Thursday',
          },
        ],
        'next_booking': {'id': 'b1', 'session_type': 'pt'},
        'meal_plan_today': null,
        'pending_pings': [
          {'id': 'ping1'},
        ],
        'pending_pings_count': 3,
      });
      expect(today.routinesDue.single['display_name'], 'Read');
      expect(today.countdownsReady, hasLength(1));
      expect(today.programmeToday.single['programme_id'], 'p1');
      expect(today.nextBooking?['id'], 'b1');
      expect(today.mealPlanToday, isNull);
      expect(today.pendingPingCount, 3);
    });

    test('ActivityRecent carries highlights_count and provenance', () {
      final recent = ActivityRecent.fromJson({
        'id': 'a1',
        'activity_type': 'run',
        'highlights_count': 2,
        'provenance': {
          'routine_id': 'r1',
          'links': {'booking_session_id': 'b1'},
        },
        'notes': 'Felt strong',
        'route': [
          [1.0, 2.0],
        ],
      });
      expect(recent.highlightsCount, 2);
      expect(recent.provenance?['routine_id'], 'r1');
      expect(recent.notes, 'Felt strong');
    });
  });
}
