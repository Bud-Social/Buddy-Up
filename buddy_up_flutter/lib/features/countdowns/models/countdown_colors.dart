import 'package:flutter/material.dart';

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

/// Whether [typed] duplicates any active candidate reason (already
/// normalized on both sides), ignoring empty candidates.
bool hasDuplicateCustomReason(String typed, Iterable<String> candidates) {
  final normalized = normalizeCountdownReason(typed);
  if (normalized.isEmpty) return false;
  return candidates.any(
    (candidate) => normalizeCountdownReason(candidate) == normalized,
  );
}
