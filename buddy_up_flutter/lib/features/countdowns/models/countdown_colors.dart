import 'package:flutter/material.dart';

import 'countdown_models.dart';

/// Progress band colours for countdown counters.
///
/// Bands (by elapsed percentage towards target):
/// - `(0, 25)` blue, `[25, 50)` pink, `[50, 75)` amber, `>= 75` green.
/// - `<= 0` (including the `0` that `progressPercent` reports for a
///   no-target countdown) keeps [fallback] — the template colour — so a
///   fresh / target-less countdown still reads in its own colour.
const Color countdownProgressBlue = Color(0xFF3B82F6);
const Color countdownProgressPink = Color(0xFFEC4899);
const Color countdownProgressAmber = Color(0xFFF59E0B);
const Color countdownProgressGreen = Color(0xFF22C55E);

/// Pure progress-band colour lookup, extracted for unit testing.
///
/// Backward countdowns use the same bands: `percent` there is still the
/// elapsed percentage (`currentCount / targetCount`, see
/// `UserCountdown.progressPercent`), so the colour warms towards green as
/// the elapsed run approaches the target even though the remaining count
/// shrinks.
Color progressBandColor(double percent, Color fallback) {
  if (percent.isNaN || percent <= 0) return fallback;
  if (percent >= 75) return countdownProgressGreen;
  if (percent >= 50) return countdownProgressAmber;
  if (percent >= 25) return countdownProgressPink;
  return countdownProgressBlue;
}

/// Cadence label for an automatic countdown, by unit. The gate itself is
/// enforced server-side (days = local day, hours = hour bucket); Flutter
/// only labels it.
String automaticCadenceLabel(String unit) =>
    unit == 'hours' ? 'Advances once per hour' : 'Advances once per day';

/// Normalizes a countdown reason for duplicate comparison: trimmed,
/// lower-cased, internal whitespace collapsed.
String normalizeCountdownReason(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Signals compatible with [unit], filtered from [signals] (key/label rows).
///
/// Days accept the time-passing signal (`calendar_day`), every `activity_*`
/// signal, `gym_checkin` and `workout_logged` (unknown keys default to
/// days-compatible so a future activity signal needs no client release).
/// Hours accept only `calendar_hour` — the server gates hourly advances to
/// the hour bucket, so no activity can advance an hourly countdown.
List<({String key, String label})> compatibleSignals(
  List<({String key, String label})> signals,
  String unit,
) {
  bool compatible(String key) {
    if (unit == 'hours') return key == 'calendar_hour';
    if (key == 'calendar_day' ||
        key == 'gym_checkin' ||
        key == 'workout_logged' ||
        key.startsWith('activity_')) {
      return true;
    }
    return key != 'calendar_hour';
  }

  return signals.where((s) => compatible(s.key)).toList();
}

/// The signal to keep when [unit] changes: [selected] if it is still
/// compatible, else the time-passing signal for [unit] (`calendar_day` /
/// `calendar_hour`) when present, else the first compatible signal. A null
/// [selected] stays null (nothing picked yet — the sheet should not invent
/// a choice the user never made).
String? resolveCompatibleSignal(
  List<({String key, String label})> signals,
  String unit,
  String? selected,
) {
  if (selected == null) return null;
  final compatible = compatibleSignals(signals, unit);
  if (compatible.isEmpty) return null;
  if (compatible.any((s) => s.key == selected)) {
    return selected;
  }
  final timePassing = unit == 'hours' ? 'calendar_hour' : 'calendar_day';
  for (final signal in compatible) {
    if (signal.key == timePassing) return signal.key;
  }
  return compatible.first.key;
}

const _monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _formatTargetDate(DateTime target, bool withTime) {
  final base = '${target.day} ${_monthNames[target.month - 1]} ${target.year}';
  if (!withTime) return base;
  final hour = target.hour.toString().padLeft(2, '0');
  final minute = target.minute.toString().padLeft(2, '0');
  return '$base, $hour:$minute';
}

/// Human preview of a future target date, e.g.
/// `76 days from now · counts down to 12 Jun 2027` (days) or
/// `30 hours from now · counts down to 12 Jun 2027, 14:00` (hours).
///
/// Returns null when [target] is not in the future for [unit] (same calendar
/// day or earlier for days; now or earlier for hours), so callers can show a
/// "pick a future date" hint instead.
String? targetDatePreview(DateTime target, String unit, DateTime now) {
  if (unit == 'hours') {
    final hours = target.difference(now).inHours;
    if (hours <= 0) return null;
    final unitLabel = hours == 1 ? 'hour' : 'hours';
    return '$hours $unitLabel from now · counts down to '
        '${_formatTargetDate(target, true)}';
  }
  final targetDay = DateTime(target.year, target.month, target.day);
  final today = DateTime(now.year, now.month, now.day);
  final days = targetDay.difference(today).inDays;
  if (days <= 0) return null;
  final unitLabel = days == 1 ? 'day' : 'days';
  return '$days $unitLabel from now · counts down to '
      '${_formatTargetDate(target, false)}';
}

/// Template categories in display order, with their header labels.
/// Unknown/empty categories fall into `Other`.
const List<(String, String)> kCountdownTemplateCategoryOrder = [
  ('health', 'Health'),
  ('habits', 'Habits'),
  // Backend category key is singular 'challenge'; 'challenges' accepted
  // as an alias in groupTemplatesByCategory below.
  ('challenge', 'Challenges'),
  ('events', 'Events'),
  ('other', 'Other'),
];

/// Groups [templates] by `template.category` (fallback `other`) in
/// [kCountdownTemplateCategoryOrder] order, skipping empty groups.
List<({String label, List<CountdownTemplate> templates})>
groupTemplatesByCategory(List<CountdownTemplate> templates) {
  final byCategory = <String, List<CountdownTemplate>>{};
  for (final template in templates) {
    final normalized = template.category == 'challenges'
        ? 'challenge'
        : template.category;
    final known = kCountdownTemplateCategoryOrder.any(
      (entry) => entry.$1 == normalized,
    );
    final key = known ? normalized : 'other';
    byCategory.putIfAbsent(key, () => []).add(template);
  }
  return [
    for (final (value, label) in kCountdownTemplateCategoryOrder)
      if ((byCategory[value] ?? const []).isNotEmpty)
        (label: label, templates: byCategory[value]!),
  ];
}

/// Whether [typed] duplicates any active candidate reason (already
/// normalized on both sides), ignoring empty candidates.
bool hasDuplicateCustomReason(String typed, Iterable<String> candidates) {
  final normalized = normalizeCountdownReason(typed);
  if (normalized.isEmpty) return false;
  return candidates.any(
    (candidate) => normalizeCountdownReason(candidate) == normalized,
  );
}
