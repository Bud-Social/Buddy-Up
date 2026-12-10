import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Luminance-aware colour helpers for surfaces whose fill is chosen at
/// runtime (chat appearance colours, bubble fills over a custom chat
/// background, call status text over video).
///
/// All ratios follow WCAG 2.x relative luminance. Where a preferred colour
/// does not reach [minRatio] against the background it is blended toward
/// black or white — whichever reaches the target first — so brand hues are
/// kept when they already pass and only *adjusted* when they would be
/// illegible. One of black/white always clears 4.5:1 against any opaque
/// background, so the blend loop always terminates with a passing colour.

/// Standard alpha compositing: [fg] painted over opaque [under].
Color compositeOver(Color fg, Color under) {
  final a = fg.a;
  if (a >= 1) return fg;
  if (a <= 0) return under;
  // Color.r/g/b are normalized 0..1 doubles; fromARGB wants 0..255 ints.
  return Color.fromARGB(
    255,
    (fg.r * 255 * a + under.r * 255 * (1 - a)).round(),
    (fg.g * 255 * a + under.g * 255 * (1 - a)).round(),
    (fg.b * 255 * a + under.b * 255 * (1 - a)).round(),
  );
}

/// WCAG relative luminance of an (assumed opaque) colour, 0..1.
double relativeLuminance(Color color) {
  double channel(double v) {
    final c = v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return c;
  }

  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

/// WCAG contrast ratio between [a] and [b], 1..21.
double contrastRatio(Color a, Color b) {
  final la = relativeLuminance(a);
  final lb = relativeLuminance(b);
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

/// True when [color] is closer to black than to white in luminance terms —
/// i.e. white text is the readable choice on it.
bool isDarkColor(Color color) => relativeLuminance(color) < 0.5;

/// Blends [color] toward black by [amount] (0 = unchanged, 1 = black).
Color darkenColor(Color color, double amount) =>
    Color.lerp(color, Colors.black, amount.clamp(0.0, 1.0))!;

/// Blends [color] toward white by [amount] (0 = unchanged, 1 = white).
Color lightenColor(Color color, double amount) =>
    Color.lerp(color, Colors.white, amount.clamp(0.0, 1.0))!;

/// The effective (opaque) version of [color] when painted over [under].
Color _effective(Color color, Color under) =>
    color.a >= 1 ? color : compositeOver(color, under);

/// Returns [preferred] over [bg] when it already meets [minRatio];
/// otherwise walks [preferred] toward black and toward white in steps and
/// returns the first passing blend (preferring the smaller adjustment, and
/// the higher ratio on a tie). Falls back to whichever of black/white
/// contrasts more — guaranteed to clear 4.5:1.
Color contrastingColor(Color bg, Color preferred, {double minRatio = 4.5}) {
  final bgEff = _effective(bg, Colors.white);
  final prefEff = _effective(preferred, bgEff);
  if (contrastRatio(prefEff, bgEff) >= minRatio) return prefEff;

  Color? towardBlack;
  Color? towardWhite;
  double blackT = 1;
  double whiteT = 1;
  for (var i = 1; i <= 20; i++) {
    final t = i / 20;
    if (towardBlack == null) {
      final c = Color.lerp(prefEff, Colors.black, t)!;
      if (contrastRatio(c, bgEff) >= minRatio) {
        towardBlack = c;
        blackT = t;
      }
    }
    if (towardWhite == null) {
      final c = Color.lerp(prefEff, Colors.white, t)!;
      if (contrastRatio(c, bgEff) >= minRatio) {
        towardWhite = c;
        whiteT = t;
      }
    }
    if (towardBlack != null && towardWhite != null) break;
  }

  if (towardBlack != null && towardWhite != null) {
    if (blackT < whiteT) return towardBlack;
    if (whiteT < blackT) return towardWhite;
    return contrastRatio(towardBlack, bgEff) >=
            contrastRatio(towardWhite, bgEff)
        ? towardBlack
        : towardWhite;
  }
  if (towardBlack != null) return towardBlack;
  if (towardWhite != null) return towardWhite;
  // Unreachable for minRatio <= ~4.58, kept as a hard floor.
  return contrastRatio(Colors.black, bgEff) >=
          contrastRatio(Colors.white, bgEff)
      ? Colors.black
      : Colors.white;
}

/// A readable text colour for [bg]: [preferred] adjusted to clear
/// [minRatio] (default WCAG AA 4.5:1 for normal text). With no preference,
/// picks black or white, whichever contrasts more.
Color readableTextColor(Color bg, {Color? preferred, double minRatio = 4.5}) {
  if (preferred != null) {
    return contrastingColor(bg, preferred, minRatio: minRatio);
  }
  final bgEff = _effective(bg, Colors.white);
  return contrastRatio(Colors.white, bgEff) >=
          contrastRatio(Colors.black, bgEff)
      ? Colors.white
      : Colors.black;
}

/// [preferred] adjusted against [bg] (see [contrastingColor]) together with
/// the effective opaque [bg] — the pair to paint as background/foreground.
({Color foreground, Color background}) contrastingPair(
  Color bg,
  Color preferred, {
  double minRatio = 4.5,
}) {
  final bgEff = _effective(bg, Colors.white);
  return (
    foreground: contrastingColor(bgEff, preferred, minRatio: minRatio),
    background: bgEff,
  );
}
