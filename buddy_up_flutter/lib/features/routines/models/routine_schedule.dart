import '../../../data/models/routine.dart';

/// Local `yyyy-MM-dd` for [date] (no timezone shift — components as given).
String routineIsoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// Local `MM-DD` for [date].
String routineMonthDay(DateTime date) =>
    '${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// Whether [routine] is due on local calendar [date], per its activation:
///
/// - `week`: weekday (Mon=0) in [Routine.days]; empty days means due daily.
/// - `month`: [Routine.monthOfYear] matches (null = any month, legacy) and
///   either [Routine.dayOfMonth] matches, or the weekday rule applies.
/// - `holiday`: `MM-DD` in [Routine.holidayDates]; when that list is empty,
///   legacy [Routine.targetDay] matches the day-of-month. `02-29` therefore
///   only fires in leap years.
/// - `special`: full ISO date in [Routine.specialDates] (one-off).
/// Unknown activations fall back to the weekly rule.
bool routineDueOn(Routine routine, DateTime date) {
  final weekday = date.weekday - 1; // Mon=0 … Sun=6
  bool weekdayDue() => routine.days.isEmpty || routine.days.contains(weekday);
  switch (routine.activation) {
    case 'month':
      if (routine.monthOfYear != null && routine.monthOfYear != date.month) {
        return false;
      }
      if (routine.dayOfMonth != null) return date.day == routine.dayOfMonth;
      return weekdayDue();
    case 'holiday':
      if (routine.holidayDates.isNotEmpty) {
        return routine.holidayDates.contains(routineMonthDay(date));
      }
      return routine.targetDay != null && date.day == routine.targetDay;
    case 'special':
      return routine.specialDates.contains(routineIsoDate(date));
    case 'week':
    default:
      return weekdayDue();
  }
}

/// The done check-in for [routine] on local day [date], if any. A check-in
/// counts as done when its status is not `skipped`.
RoutineCheckIn? doneCheckInOn(
  Routine routine,
  DateTime date,
  Map<String, List<RoutineCheckIn>> checkIns,
) {
  for (final c in checkIns[routine.id] ?? const <RoutineCheckIn>[]) {
    if (c.status == 'skipped') continue;
    final occurred = DateTime.tryParse(c.occurredAt)?.toLocal();
    final created = occurred == null
        ? DateTime.tryParse(c.createdAt ?? '')?.toLocal()
        : null;
    final when = occurred ?? created;
    if (when != null &&
        when.year == date.year &&
        when.month == date.month &&
        when.day == date.day) {
      return c;
    }
    if (when == null && c.occurredAt.isEmpty && date == _today(date)) {
      // No timestamp to compare against — only trust it for "today".
      return c;
    }
  }
  return null;
}

DateTime _today(DateTime d) => DateTime(d.year, d.month, d.day);

bool isDoneOn(
  Routine routine,
  DateTime date,
  Map<String, List<RoutineCheckIn>> checkIns,
) => doneCheckInOn(routine, date, checkIns) != null;

RoutineCheckIn? skippedCheckInOn(
  Routine routine,
  DateTime date,
  Map<String, List<RoutineCheckIn>> checkIns,
) {
  for (final c in checkIns[routine.id] ?? const <RoutineCheckIn>[]) {
    if (c.status != 'skipped') continue;
    final when =
        DateTime.tryParse(c.occurredAt)?.toLocal() ??
        DateTime.tryParse(c.createdAt ?? '')?.toLocal();
    if (when != null &&
        when.year == date.year &&
        when.month == date.month &&
        when.day == date.day) {
      return c;
    }
  }
  return null;
}

bool isSkippedOn(
  Routine routine,
  DateTime date,
  Map<String, List<RoutineCheckIn>> checkIns,
) {
  for (final c in checkIns[routine.id] ?? const <RoutineCheckIn>[]) {
    if (c.status != 'skipped') continue;
    final when =
        DateTime.tryParse(c.occurredAt)?.toLocal() ??
        DateTime.tryParse(c.createdAt ?? '')?.toLocal();
    if (when != null &&
        when.year == date.year &&
        when.month == date.month &&
        when.day == date.day) {
      return true;
    }
  }
  return false;
}
