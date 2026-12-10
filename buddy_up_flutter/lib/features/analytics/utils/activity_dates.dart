import 'package:intl/intl.dart';

/// Tolerant activity timestamp parsing: tries [iso] first, then
/// [fallbackIso] (e.g. a raw row's `created_at` when `performed_at` /
/// `started_at` is missing), returning local time or null when neither
/// parses.
DateTime? parseActivityWhen(String? iso, String? fallbackIso) {
  for (final candidate in [iso, fallbackIso]) {
    if (candidate == null || candidate.trim().isEmpty) continue;
    final parsed = DateTime.tryParse(candidate.trim());
    if (parsed != null) return parsed.toLocal();
  }
  return null;
}

/// `MMM d, HH:mm` label for an activity timestamp, with an optional
/// [fallbackIso] used when [iso] is missing/unparseable. Missing dates
/// render as `—` (same placeholder as `formatDate`).
String formatActivityWhen(String? iso, {String? fallbackIso}) {
  final when = parseActivityWhen(iso, fallbackIso);
  if (when == null) return '—';
  return DateFormat('MMM d, HH:mm').format(when);
}

/// Newest-first comparator for merged activity/workout recents: dated
/// entries sort descending, null dates go last, and equal (or both-null)
/// dates fall back to ascending id comparison so the order is stable and
/// deterministic across rebuilds.
int compareActivityWhenDesc(
  DateTime? aDate,
  String aId,
  DateTime? bDate,
  String bId,
) {
  if (aDate == null && bDate == null) return aId.compareTo(bId);
  if (aDate == null) return 1;
  if (bDate == null) return -1;
  final byDate = bDate.compareTo(aDate);
  if (byDate != 0) return byDate;
  return aId.compareTo(bId);
}
