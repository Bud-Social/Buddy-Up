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

/// The local calendar day a check-in belongs to (from `occurred_at`, falling
/// back to `created_at`), as a midnight local [DateTime]; null when the
/// check-in carries no parseable timestamp.
DateTime? checkInLocalDay(RoutineCheckIn checkIn) {
  final when =
      DateTime.tryParse(checkIn.occurredAt)?.toLocal() ??
      DateTime.tryParse(checkIn.createdAt ?? '')?.toLocal();
  if (when == null) return null;
  return DateTime(when.year, when.month, when.day);
}

/// Whether [a] and [b] fall on the same local calendar day.
bool isSameLocalDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Every `(routine, check-in)` log whose local date is [date], newest first.
///
/// Pure helper behind the day journal's "Logs · …" section: check-ins are
/// matched by their local calendar day (`occurred_at`, else `created_at`),
/// so a check-in logged just after midnight local time belongs to the new
/// day even when its UTC date is still the previous one.
List<({Routine routine, RoutineCheckIn log})> filterLogsForDate({
  required List<Routine> routines,
  required Map<String, List<RoutineCheckIn>> checkIns,
  required DateTime date,
}) {
  final day = DateTime(date.year, date.month, date.day);
  final rows = <({Routine routine, RoutineCheckIn log})>[];
  for (final routine in routines) {
    for (final log in checkIns[routine.id] ?? const <RoutineCheckIn>[]) {
      final logDay = checkInLocalDay(log);
      if (logDay != null && isSameLocalDay(logDay, day)) {
        rows.add((routine: routine, log: log));
      }
    }
  }
  rows.sort((a, b) {
    final byTime = (checkInLocalDay(b.log) ?? day).compareTo(
      checkInLocalDay(a.log) ?? day,
    );
    if (byTime != 0) return byTime;
    // Same local day: fall back to the raw timestamps, newest first.
    final aRaw = a.log.occurredAt.isNotEmpty
        ? a.log.occurredAt
        : (a.log.createdAt ?? '');
    final bRaw = b.log.occurredAt.isNotEmpty
        ? b.log.occurredAt
        : (b.log.createdAt ?? '');
    return bRaw.compareTo(aRaw);
  });
  return rows;
}

/// Weekday short names (Mon…Sun) for the journal date strip.
const routineWeekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Strip caption for [day]: `Today` / `Tomorrow` relative to [today],
/// otherwise the weekday short name (the day-of-month number is shown on
/// the second line of the strip tile, so together they read e.g. "Wed 9").
String journalStripLabel(DateTime day, DateTime today) {
  final d = DateTime(day.year, day.month, day.day);
  final t = DateTime(today.year, today.month, today.day);
  if (d == t) return 'Today';
  if (d == t.add(const Duration(days: 1))) return 'Tomorrow';
  return routineWeekdayShort[d.weekday - 1];
}

/// First day of the 7-day journal strip when [selected] is chosen: the
/// strip starts today (so index 0 is Today, index 1 Tomorrow) while the
/// selected day is within today…+6; past/far-future selections (via the
/// calendar) centre the window on the selected day instead.
DateTime journalStripStartFor(DateTime selected, DateTime today) {
  final s = DateTime(selected.year, selected.month, selected.day);
  final t = DateTime(today.year, today.month, today.day);
  final weekEnd = t.add(const Duration(days: 6));
  if (!s.isBefore(t) && !s.isAfter(weekEnd)) return t;
  return s.subtract(const Duration(days: 3));
}

/// [routines] reordered to match [orderedIds] (sortOrder reassigned by
/// position), for optimistic reorder updates. Routines missing from
/// [orderedIds] keep their relative order after all listed ones.
List<Routine> reorderedRoutinesWithSortOrder(
  List<Routine> routines,
  List<String> orderedIds,
) {
  final position = <String, int>{
    for (var i = 0; i < orderedIds.length; i++) orderedIds[i]: i,
  };
  final listed = <Routine>[];
  final unlisted = <Routine>[];
  for (final routine in routines) {
    (position.containsKey(routine.id) ? listed : unlisted).add(routine);
  }
  listed.sort((a, b) => position[a.id]!.compareTo(position[b.id]!));
  var order = 0;
  return [
    for (final routine in [...listed, ...unlisted])
      routine.copyWith(sortOrder: order++),
  ];
}
