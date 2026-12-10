import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:buddy_up_flutter/core/theme/contrast_helper.dart';

void main() {
  group('relativeLuminance / contrastRatio', () {
    test('black is 0, white is 1, ratio is 21', () {
      expect(relativeLuminance(Colors.black), closeTo(0, 0.001));
      expect(relativeLuminance(Colors.white), closeTo(1, 0.001));
      expect(contrastRatio(Colors.black, Colors.white), closeTo(21, 0.1));
      expect(contrastRatio(Colors.white, Colors.black), closeTo(21, 0.1));
    });

    test('a colour against itself is 1', () {
      expect(
        contrastRatio(const Color(0xFF00C896), const Color(0xFF00C896)),
        1,
      );
    });
  });

  group('readableTextColor', () {
    test('on white picks black, on black picks white', () {
      expect(readableTextColor(Colors.white), Colors.black);
      expect(readableTextColor(Colors.black), Colors.white);
    });

    test('a passing preferred colour is returned unchanged', () {
      expect(
        readableTextColor(const Color(0xFF141414), preferred: Colors.white),
        Colors.white,
      );
    });

    test('white-on-white preferred is darkened until it passes 4.5', () {
      final c = readableTextColor(Colors.white, preferred: Colors.white);
      expect(c, isNot(Colors.white));
      expect(contrastRatio(c, Colors.white), greaterThanOrEqualTo(4.5));
    });

    test('brand green on white is adjusted, on black is kept', () {
      const green = Color(0xFF00C896);
      final onWhite = readableTextColor(Colors.white, preferred: green);
      expect(contrastRatio(onWhite, Colors.white), greaterThanOrEqualTo(4.5));

      final onBlack = readableTextColor(Colors.black, preferred: green);
      expect(onBlack, green);
    });
  });

  group('contrastingPair', () {
    test('dark background keeps a white preference', () {
      final pair = contrastingPair(const Color(0xFF141414), Colors.white);
      expect(pair.foreground, Colors.white);
      expect(pair.background, const Color(0xFF141414));
      expect(
        contrastRatio(pair.foreground, pair.background),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('light background fixes a white preference', () {
      final pair = contrastingPair(const Color(0xFFF8F8F8), Colors.white);
      expect(
        contrastRatio(pair.foreground, pair.background),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('mid-tone background always resolves to a passing pair', () {
      for (final bg in [
        const Color(0xFF808080),
        const Color(0xFF60A5FA),
        const Color(0xFFFB923C),
      ]) {
        final pair = contrastingPair(bg, bg);
        expect(
          contrastRatio(pair.foreground, pair.background),
          greaterThanOrEqualTo(4.5),
          reason: 'bg=$bg fg=${pair.foreground}',
        );
      }
    });
  });

  group('compositeOver / darken / lighten', () {
    test('translucent fill composited over a dark chat bg is opaque', () {
      final eff = compositeOver(
        const Color(0xFF00C896).withValues(alpha: 0.15),
        const Color(0xFF141414),
      );
      expect(eff.a, 1);
      expect(eff.r, greaterThan(0));
      expect(eff.r, lessThan(0.2));
    });

    test('opaque colour passes through compositeOver unchanged', () {
      const c = Color(0xFF60A5FA);
      expect(compositeOver(c, Colors.black), c);
    });

    test('darken/lighten hit the extremes at amount 1', () {
      expect(darkenColor(Colors.white, 1), Colors.black);
      expect(lightenColor(Colors.black, 1), Colors.white);
      expect(darkenColor(Colors.white, 0), Colors.white);
    });
  });
}
