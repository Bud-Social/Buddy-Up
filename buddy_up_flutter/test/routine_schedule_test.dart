import 'package:buddy_up_flutter/data/models/routine.dart';
import 'package:buddy_up_flutter/features/routines/models/routine_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

Routine _routine({
  String activation = 'week',
  List<int> days = const [],
  int? monthOfYear,
  int? dayOfMonth,
  List<String> holidayDates = const [],
  List<String> specialDates = const [],
  int? targetDay,
}) => Routine(
  id: 'r1',
  activation: activation,
  days: days,
  monthOfYear: monthOfYear,
  dayOfMonth: dayOfMonth,
  holidayDates: holidayDates,
  specialDates: specialDates,
  targetDay: targetDay,
);

// 2026-01-05 is a Monday; 2026-12-25 is a Friday; 2028 is a leap year.
void main() {
  group('routineDueOn week', () {
    test('matches Mon=0 weekday', () {
      final r = _routine(days: [0]);
      expect(routineDueOn(r, DateTime(2026, 1, 5)), isTrue); // Mon
      expect(routineDueOn(r, DateTime(2026, 1, 6)), isFalse); // Tue
    });

    test('empty days means due every day', () {
      final r = _routine();
      expect(routineDueOn(r, DateTime(2026, 1, 5)), isTrue);
      expect(routineDueOn(r, DateTime(2026, 1, 11)), isTrue); // Sun
    });
  });

  group('routineDueOn month', () {
    test('month + day_of_month pins one day a year', () {
      final r = _routine(activation: 'month', monthOfYear: 12, dayOfMonth: 25);
      expect(routineDueOn(r, DateTime(2026, 12, 25)), isTrue);
      expect(routineDueOn(r, DateTime(2026, 12, 26)), isFalse);
      expect(routineDueOn(r, DateTime(2026, 11, 25)), isFalse);
    });

    test('month + weekdays (no day_of_month)', () {
      final r = _routine(activation: 'month', monthOfYear: 12, days: [4]);
      expect(routineDueOn(r, DateTime(2026, 12, 4)), isTrue); // Fri
      expect(routineDueOn(r, DateTime(2026, 12, 5)), isFalse); // Sat
      expect(routineDueOn(r, DateTime(2026, 11, 6)), isFalse); // Fri, wrong month
    });

    test('month + empty days is due daily that month', () {
      final r = _routine(activation: 'month', monthOfYear: 2);
      expect(routineDueOn(r, DateTime(2026, 2, 10)), isTrue);
      expect(routineDueOn(r, DateTime(2026, 3, 10)), isFalse);
    });
  });

  group('routineDueOn holiday', () {
    test('MM-DD matches every year', () {
      final r = _routine(activation: 'holiday', holidayDates: ['12-25']);
      expect(routineDueOn(r, DateTime(2026, 12, 25)), isTrue);
      expect(routineDueOn(r, DateTime(2030, 12, 25)), isTrue);
      expect(routineDueOn(r, DateTime(2026, 12, 24)), isFalse);
    });

    test('Feb 29 holiday only fires in leap years', () {
      final r = _routine(activation: 'holiday', holidayDates: ['02-29']);
      expect(routineDueOn(r, DateTime(2028, 2, 29)), isTrue);
      expect(routineDueOn(r, DateTime(2026, 2, 28)), isFalse);
      expect(routineDueOn(r, DateTime(2027, 2, 28)), isFalse);
    });

    test('legacy target_day fallback when no holiday_dates', () {
      final r = _routine(activation: 'holiday', targetDay: 25);
      expect(routineDueOn(r, DateTime(2026, 1, 25)), isTrue);
      expect(routineDueOn(r, DateTime(2026, 1, 26)), isFalse);
    });
  });

  group('routineDueOn special', () {
    test('one-off ISO date only', () {
      final r = _routine(
        activation: 'special',
        specialDates: ['2026-12-25'],
      );
      expect(routineDueOn(r, DateTime(2026, 12, 25)), isTrue);
      expect(routineDueOn(r, DateTime(2027, 12, 25)), isFalse);
      expect(routineDueOn(r, DateTime(2026, 12, 26)), isFalse);
    });
  });

  group('done/skipped check-in lookup', () {
    test('done matches local date, skipped does not count as done', () {
      final r = _routine();
      final today = DateTime.now();
      final done = RoutineCheckIn(
        id: 'c1',
        routine: 'r1',
        occurredAt: today.toIso8601String(),
      );
      expect(isDoneOn(r, today, {'r1': [done]}), isTrue);
      final skipped = done.copyWith(status: 'skipped');
      expect(isDoneOn(r, today, {'r1': [skipped]}), isFalse);
      expect(isSkippedOn(r, today, {'r1': [skipped]}), isTrue);
      expect(skippedCheckInOn(r, today, {'r1': [skipped]})?.id, 'c1');
    });
  });
}
