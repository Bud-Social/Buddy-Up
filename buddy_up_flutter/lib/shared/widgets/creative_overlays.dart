import 'dart:math' as math;

import 'package:flutter/material.dart';

/// TikTok-style text color presets shared with the web studio.
Color? _hexColor(String? hex) {
  if (hex == null) return null;
  var h = hex.replaceAll('#', '');
  if (h.length == 6) h = 'FF$h';
  if (h.length != 8) return null;
  return Color(int.tryParse(h, radix: 16) ?? 0xFFFFFFFF);
}

Color _resolveColor(String? name) {
  const values = {
    'white': Color(0xFFFFFFFF),
    'yellow': Color(0xFFFFD400),
    'cyan': Color(0xFF38E1FF),
    'black': Color(0xFF111111),
    'pink': Color(0xFFFF3CA7),
    'green': Color(0xFF00FF9D),
  };
  final key = (name ?? '').toLowerCase();
  if (values.containsKey(key)) return values[key]!;
  return _hexColor(name) ?? Colors.white;
}

/// Display-face mapping for the web studio font catalog. System fonts only;
/// display faces approximate through weight, style and spacing.
TextStyle _fontFor(String? id) {
  switch (id) {
    case 'typewriter':
    case 'retro':
    case 'gamer':
      return const TextStyle(fontFamily: 'monospace');
    case 'handwrite':
    case 'script':
    case 'satisfy':
    case 'kaushan':
      return const TextStyle(
        fontStyle: FontStyle.italic,
        fontWeight: FontWeight.w600,
      );
    case 'serif':
      return const TextStyle(fontFamily: 'serif');
    case 'lucky':
    case 'bangers':
    case 'anton':
    case 'bebas':
    case 'bungee':
    case 'racing':
    case 'neon':
    case 'spooky':
    case 'grotesk':
      return const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5);
    case 'marker':
      return const TextStyle(fontWeight: FontWeight.w700);
    case 'soft':
      return const TextStyle(fontWeight: FontWeight.w600, letterSpacing: 0.3);
    case 'classic':
    default:
      return const TextStyle(fontWeight: FontWeight.w600);
  }
}

double _overlayPx(num size) {
  final s = size.toDouble().clamp(0.0, 2.0);
  return 12 * math.pow(1.85, s).toDouble();
}

/// Renders timed text overlays + stickers from studio `edit_meta`,
/// mirroring the web CreativeLayer. Purely presentational.
class CreativeOverlays extends StatelessWidget {
  final Map<String, dynamic>? meta;
  final int positionMs;

  const CreativeOverlays({
    super.key,
    required this.meta,
    required this.positionMs,
  });

  bool _visible(int start, int end) =>
      positionMs >= start - 60 && positionMs <= end + 60;

  @override
  Widget build(BuildContext context) {
    final meta = this.meta;
    if (meta == null) return const SizedBox.shrink();
    final children = <Widget>[];

    final stickers = meta['stickers'];
    if (stickers is List) {
      for (final raw in stickers) {
        if (raw is! Map) continue;
        final start = (raw['start_ms'] as num?)?.toInt() ?? 0;
        final end = (raw['end_ms'] as num?)?.toInt() ?? 0;
        if (!_visible(start, end)) continue;
        final kind = raw['kind'] as String? ?? 'emoji';
        final content = raw['content'] as String? ?? '';
        final x = ((raw['x'] as num?)?.toDouble() ?? 50).clamp(0.0, 100.0);
        final y = ((raw['y'] as num?)?.toDouble() ?? 50).clamp(0.0, 100.0);
        final scale = ((raw['scale'] as num?)?.toDouble() ?? 1).clamp(0.5, 2.0);
        final String text;
        if (kind == 'countdown') {
          final remaining = ((end - positionMs) / 1000).ceil().clamp(0, 999);
          text = '$remaining';
        } else if (kind == 'mention') {
          text = '@$content';
        } else {
          text = content;
        }
        final rotDeg = ((raw['rotation'] as num?)?.toDouble() ?? 0).clamp(
          -180.0,
          180.0,
        );
        children.add(
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: 0,
            child: Align(
              alignment: Alignment((x - 50) / 50, (y - 50) / 50),
              child: Transform.rotate(
                angle: rotDeg * 3.14159265 / 180,
                child: Text(
                  text,
                  style: TextStyle(fontSize: 26 * scale, height: 1.0),
                ),
              ),
            ),
          ),
        );
      }
    }

    final overlays = meta['text_overlays'];
    if (overlays is List) {
      for (final raw in overlays) {
        if (raw is! Map) continue;
        final start = (raw['start_ms'] as num?)?.toInt() ?? 0;
        final end = (raw['end_ms'] as num?)?.toInt() ?? 0;
        if (!_visible(start, end)) continue;
        final text = raw['text'] as String? ?? '';
        if (text.isEmpty) continue;
        final color = _resolveColor(raw['color'] as String?);
        final x = ((raw['x'] as num?)?.toDouble() ?? 50).clamp(0.0, 100.0);
        final y = ((raw['y'] as num?)?.toDouble() ?? 0).clamp(0.0, 100.0);
        final size = _overlayPx((raw['size'] as num?) ?? 1);
        final effect = raw['effect'] as String? ?? 'none';
        final bg = raw['bg'] as String? ?? 'none';
        final bgColor =
            _hexColor(raw['bg_color'] as String?) ?? const Color(0x8C000000);
        final rotDeg = ((raw['rotation'] as num?)?.toDouble() ?? 0).clamp(
          -180.0,
          180.0,
        );
        children.add(
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: 0,
            child: Align(
              alignment: Alignment((x - 50) / 50, (y - 50) / 50),
              child: Transform.rotate(
                angle: rotDeg * 3.14159265 / 180,
                child: _StyledText(
                  text: text,
                  color: color,
                  size: size,
                  font: _fontFor(raw['font'] as String?),
                  effect: effect,
                  bg: bg,
                  bgColor: bgColor,
                ),
              ),
            ),
          ),
        );
      }
    }

    if (children.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(child: Stack(children: children));
  }
}

class _StyledText extends StatelessWidget {
  final String text;
  final Color color;
  final double size;
  final TextStyle font;
  final String effect;
  final String bg;
  final Color bgColor;

  const _StyledText({
    required this.text,
    required this.color,
    required this.size,
    required this.font,
    required this.effect,
    required this.bg,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = color.computeLuminance() < 0.4;
    TextStyle base = font.copyWith(color: color, fontSize: size, height: 1.25);
    Widget child = Text(text, textAlign: TextAlign.center, style: base);

    switch (effect) {
      case 'outline':
        child = Stack(
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: base.copyWith(
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 3
                  ..color = Colors.black.withValues(alpha: 0.92),
              ),
            ),
            Text(text, textAlign: TextAlign.center, style: base),
          ],
        );
        break;
      case 'glow':
        child = Text(
          text,
          textAlign: TextAlign.center,
          style: base.copyWith(
            shadows: [
              Shadow(color: color, blurRadius: 6),
              Shadow(color: color, blurRadius: 14),
              Shadow(color: color, blurRadius: 28),
            ],
          ),
        );
        break;
      case 'neon':
        child = Text(
          text,
          textAlign: TextAlign.center,
          style: base.copyWith(
            color: const Color(0xFF3FF3FF),
            shadows: const [
              Shadow(color: Color(0xFF2EE6FF), blurRadius: 4),
              Shadow(color: Color(0xFF1680D8), blurRadius: 10),
              Shadow(color: Color(0xFF7A05F0), blurRadius: 22),
              Shadow(color: Color(0xFFC017D9), blurRadius: 48),
            ],
          ),
        );
        break;
      case 'bubble':
        child = Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: Colors.black.withValues(alpha: 0.9),
              width: 3,
            ),
          ),
          child: Text(text, textAlign: TextAlign.center, style: base),
        );
        break;
      case 'highlight':
        child = Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFFFFD400) : color,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: base.copyWith(color: const Color(0xFF111111)),
          ),
        );
        break;
      case 'shadow':
        child = Text(
          text,
          textAlign: TextAlign.center,
          style: base.copyWith(
            shadows: const [
              Shadow(
                color: Color(0x8C000000),
                offset: Offset(0, 4),
                blurRadius: 0,
              ),
              Shadow(
                color: Color(0x73000000),
                offset: Offset(0, 8),
                blurRadius: 18,
              ),
            ],
          ),
        );
        break;
      default:
        child = Text(
          text,
          textAlign: TextAlign.center,
          style: base.copyWith(
            shadows: const [
              Shadow(
                color: Color(0x8C000000),
                offset: Offset(0, 1),
                blurRadius: 4,
              ),
            ],
          ),
        );
    }

    if (bg == 'pill' || bg == 'block') {
      child = Container(
        padding: bg == 'pill'
            ? const EdgeInsets.symmetric(horizontal: 10, vertical: 3)
            : const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(bg == 'pill' ? 999 : 8),
        ),
        child: child,
      );
    }
    return child;
  }
}

/// ── Capture helpers (pure, unit-tested) ──────────────────────────────────

/// Aspect value for a capture-ratio label ('9:16' → 9/16, …).
double captureRatioValue(String label) => switch (label) {
  '1:1' => 1.0,
  '4:5' => 4 / 5,
  '16:9' => 16 / 9,
  _ => 9 / 16,
};

/// Duration cap (ms) for a capture mode; null = uncapped (Video/Photo/Text
/// and any unknown label).
int? captureModeDurationMs(String mode) => switch (mode) {
  '15s' => 15 * 1000,
  '60s' => 60 * 1000,
  '3m' => 3 * 60 * 1000,
  '10m' => 10 * 60 * 1000,
  _ => null,
};

/// Filter presets shared by capture effects and the edit-mode Filters tool.
const List<String> studioFilterPresets = [
  'none',
  'vivid',
  'muted',
  'warm',
  'cool',
  'dramatic',
  'mono',
  'chrome',
];

const List<String> studioRetouchPresets = [
  'natural',
  'smooth',
  'bright',
  'soft',
];

/// 4×5 colour matrix for a filter preset (identity for 'none'/unknown).
/// Adjust values (brightness/contrast/saturation, -100..100) compose on top
/// when present so Filters and Adjust share one preview reply; the same
/// values are serialised into `editMeta` for the backend render pass.
List<double> filterMatrixForPreset(
  String? preset, {
  double brightness = 0,
  double contrast = 0,
  double saturation = 0,
}) {
  const identity = <double>[
    1,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];
  List<double> saturate(double s) => [
    0.213 + 0.787 * s,
    0.715 - 0.715 * s,
    0.072 - 0.072 * s,
    0,
    0,
    0.213 - 0.213 * s,
    0.715 + 0.285 * s,
    0.072 - 0.072 * s,
    0,
    0,
    0.213 - 0.213 * s,
    0.715 - 0.715 * s,
    0.072 + 0.928 * s,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];
  List<double> base = switch (preset) {
    'vivid' => saturate(1.6),
    'muted' => saturate(0.45),
    'warm' => [
      1.12,
      0,
      0,
      0,
      8,
      0,
      1.02,
      0,
      0,
      2,
      0,
      0,
      0.88,
      0,
      -6,
      0,
      0,
      0,
      1,
      0,
    ],
    'cool' => [
      0.9,
      0,
      0,
      0,
      -4,
      0,
      1.0,
      0,
      0,
      2,
      0,
      0,
      1.16,
      0,
      10,
      0,
      0,
      0,
      1,
      0,
    ],
    'dramatic' => saturate(1.35),
    'mono' => saturate(0),
    'chrome' => [
      1.25,
      -0.1,
      -0.1,
      0,
      12,
      -0.05,
      1.15,
      -0.05,
      0,
      6,
      -0.05,
      -0.1,
      1.35,
      0,
      16,
      0,
      0,
      0,
      1,
      0,
    ],
    _ => identity,
  };
  if (preset == 'dramatic') {
    // Extra contrast baked into the dramatic preset.
    const c = 1.22;
    const offset = 128 * (1 - c);
    base = [
      base[0] * c,
      base[1] * c,
      base[2] * c,
      0,
      base[4] * c + offset,
      base[5] * c,
      base[6] * c,
      base[7] * c,
      0,
      base[9] * c + offset,
      base[10] * c,
      base[11] * c,
      base[12] * c,
      0,
      base[14] * c + offset,
      0,
      0,
      0,
      1,
      0,
    ];
  }
  // Compose Adjust on top: out = in * contrastFactor + brightness, with a
  // saturation blend on the first three rows.
  if (brightness == 0 && contrast == 0 && saturation == 0) return base;
  final cf = 1 + contrast / 100;
  final sf = 1 + saturation / 100;
  final b = brightness;
  List<double> satRow(int row) {
    final r = base.sublist(row * 5, row * 5 + 3);
    // Apply saturation as row-wise blend toward luminance weights.
    const lum = [0.213, 0.715, 0.072];
    final applied = [
      for (var j = 0; j < 3; j++) (r[j] + (lum[row] - r[j]) * (1 - sf)) * cf,
    ];
    return [...applied, 0.0, base[row * 5 + 4] * cf + b + 128 * (1 - cf)];
  }

  return [...satRow(0), ...satRow(1), ...satRow(2), 0, 0, 0, 1, 0];
}

/// Matrix stored in an editMeta map. Understands both adjustment shapes:
/// the Flutter studio's flat `adjust_*` deltas (-100..100) and the canonical
/// server dict `adjust` (0..100, neutral 50 — what the backend stores and
/// web posts carry). `filter_strength` (0..100) lerps toward identity,
/// matching the web preview and the server-side card render.
List<double> filterMatrixForMeta(Map<String, dynamic>? meta) {
  if (meta == null) return filterMatrixForPreset(null);
  final canonical = meta['adjust'];
  double deltaFor(String key) {
    final flat = meta['adjust_$key'];
    if (flat is num) return flat.toDouble().clamp(-100, 100);
    if (canonical is Map) {
      final v = canonical[key];
      if (v is num) return ((v.toDouble() - 50) * 2).clamp(-100, 100);
    }
    return 0;
  }

  final matrix = filterMatrixForPreset(
    meta['filter'] as String?,
    brightness: deltaFor('brightness'),
    contrast: deltaFor('contrast'),
    saturation: deltaFor('saturation'),
  );
  final strength =
      ((meta['filter_strength'] as num?)?.toDouble() ?? 100).clamp(0, 100) /
      100;
  if (strength >= 1) return matrix;
  const identity = <double>[
    1,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];
  return [
    for (var i = 0; i < matrix.length; i++)
      i % 5 == 4
          ? matrix[i] * strength
          : identity[i] + (matrix[i] - identity[i]) * strength,
  ];
}
