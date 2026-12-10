import 'package:buddy_up_flutter/features/countdowns/models/countdown_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('progressBandColor', () {
    const fallback = Color(0xFF111111);

    test('bands: blue <25, pink >=25, amber >=50, green >=75', () {
      expect(progressBandColor(1, fallback), countdownProgressBlue);
      expect(progressBandColor(24, fallback), countdownProgressBlue);
      expect(progressBandColor(25, fallback), countdownProgressPink);
      expect(progressBandColor(49, fallback), countdownProgressPink);
      expect(progressBandColor(50, fallback), countdownProgressAmber);
      expect(progressBandColor(74, fallback), countdownProgressAmber);
      expect(progressBandColor(75, fallback), countdownProgressGreen);
      expect(progressBandColor(100, fallback), countdownProgressGreen);
      expect(progressBandColor(150, fallback), countdownProgressGreen);
    });

    test('exact spec hex values', () {
      expect(countdownProgressBlue, const Color(0xFF3B82F6));
      expect(countdownProgressPink, const Color(0xFFEC4899));
      expect(countdownProgressAmber, const Color(0xFFF59E0B));
      expect(countdownProgressGreen, const Color(0xFF22C55E));
    });

    test('0 / negative / NaN keep the fallback (template colour)', () {
      // No-target countdowns report 0% progress, so they (and fresh 0%
      // countdowns) stay in their template colour.
      expect(progressBandColor(0, fallback), fallback);
      expect(progressBandColor(-5, fallback), fallback);
      expect(progressBandColor(double.nan, fallback), fallback);
    });
  });

  group('automaticCadenceLabel', () {
    test('days advance once per day, hours once per hour', () {
      expect(automaticCadenceLabel('days'), 'Advances once per day');
      expect(automaticCadenceLabel('hours'), 'Advances once per hour');
    });
  });

  group('custom reason duplicates', () {
    test('normalize trims, lowercases and collapses whitespace', () {
      expect(normalizeCountdownReason('  No   Coffee '), 'no coffee');
      expect(normalizeCountdownReason(''), '');
    });

    test('duplicate detection ignores empty typed/candidates', () {
      expect(hasDuplicateCustomReason('no coffee', ['No Coffee']), isTrue);
      expect(hasDuplicateCustomReason('  ', ['No Coffee']), isFalse);
      expect(hasDuplicateCustomReason('No coffee', ['']), isFalse);
      expect(hasDuplicateCustomReason('Tea', ['No Coffee']), isFalse);
    });
  });
}
