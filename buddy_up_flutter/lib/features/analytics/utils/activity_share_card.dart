import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/analytics.dart';

/// Offline renderer for the same compact metrics-first activity card used by
/// the feed. Route points are drawn locally so sharing still works offline.
class ActivityShareCardRenderer {
  static const double width = 1080;
  static const double height = 1350;

  Future<File> render(ActivityRecent activity, String label) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, width, height),
      Paint()..color = const Color(0xFF0B0F0D),
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, width, 18),
      Paint()..color = BuddyColors.green,
    );
    _text(
      canvas,
      'BuddyUp Fit',
      const Offset(56, 58),
      44,
      Colors.white,
      bold: true,
    );
    _text(
      canvas,
      'Find Your Fitness Family',
      const Offset(58, 116),
      22,
      const Color(0xFF9BAAA1),
    );
    _text(
      canvas,
      'BUDDYUP FIT POST',
      const Offset(58, 192),
      22,
      BuddyColors.green,
      bold: true,
    );
    _text(
      canvas,
      label,
      const Offset(58, 260),
      58,
      Colors.white,
      bold: true,
      maxLines: 1,
    );

    final mapTop = 315.0;
    final hasRoute = _drawRoute(canvas, activity.route, mapTop);
    final cardTop = hasRoute ? 735.0 : 370.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(48, cardTop, width - 96, 390),
        const Radius.circular(28),
      ),
      Paint()..color = const Color(0xFF14221B),
    );
    _text(
      canvas,
      label,
      Offset(80, cardTop + 30),
      28,
      BuddyColors.green,
      bold: true,
    );
    final metrics = <({String label, String value, Color color})>[
      (
        label: 'DISTANCE',
        value: '${activity.distanceKm.toStringAsFixed(2)} km',
        color: BuddyColors.green,
      ),
      (
        label: 'TIME',
        value: _duration(activity.durationSeconds),
        color: BuddyColors.electric,
      ),
      (
        label: 'PACE',
        value: activity.avgPace == null ? '—' : _pace(activity.avgPace!),
        color: BuddyColors.green,
      ),
      (label: 'STEPS', value: '${activity.steps}', color: BuddyColors.green),
      (
        label: 'CALORIES',
        value: '${activity.caloriesBurned?.round() ?? 0}',
        color: BuddyColors.gold,
      ),
      (
        label: 'ROUTE',
        value: hasRoute ? 'Map included' : 'Metrics only',
        color: BuddyColors.electric,
      ),
    ];
    for (var i = 0; i < metrics.length; i++) {
      final row = i ~/ 3;
      final col = i % 3;
      final x = 80 + col * 305.0;
      final y = cardTop + 94 + row * 135.0;
      _text(
        canvas,
        metrics[i].value,
        Offset(x, y),
        34,
        metrics[i].color,
        bold: true,
        maxWidth: 270,
      );
      _text(
        canvas,
        metrics[i].label,
        Offset(x, y + 52),
        18,
        const Color(0xFF9BAAA1),
        bold: true,
        maxWidth: 270,
      );
    }
    canvas.drawLine(
      const Offset(56, 1190),
      const Offset(width - 56, 1190),
      Paint()
        ..color = const Color(0xFF26332C)
        ..strokeWidth = 2,
    );
    _text(
      canvas,
      'Shared from BuddyUp Fit',
      const Offset(56, 1228),
      26,
      const Color(0xFF9BAAA1),
    );
    _text(
      canvas,
      'buddyupfit.com',
      const Offset(width - 360, 1228),
      28,
      Colors.white,
      bold: true,
      maxWidth: 304,
      alignRight: true,
    );

    final image = await recorder.endRecording().toImage(
      width.toInt(),
      height.toInt(),
    );
    final bytes = (await image.toByteData(
      format: ui.ImageByteFormat.png,
    ))!.buffer.asUint8List();
    final dir = await getApplicationDocumentsDirectory();
    final id = activity.id.isEmpty
        ? DateTime.now().millisecondsSinceEpoch
        : activity.id;
    final file = File('${dir.path}/buddyup_activity_$id.png');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  bool _drawRoute(Canvas canvas, List<dynamic> route, double top) {
    final points = <Offset>[];
    for (final raw in route) {
      if (raw is! List || raw.length < 2) continue;
      final lat = (raw[0] as num?)?.toDouble();
      final lng = (raw[1] as num?)?.toDouble();
      if (lat != null && lng != null) points.add(Offset(lng, lat));
    }
    if (points.length < 2) return false;
    final minX = points.map((p) => p.dx).reduce((a, b) => a < b ? a : b);
    final maxX = points.map((p) => p.dx).reduce((a, b) => a > b ? a : b);
    final minY = points.map((p) => p.dy).reduce((a, b) => a < b ? a : b);
    final maxY = points.map((p) => p.dy).reduce((a, b) => a > b ? a : b);
    final dx = (maxX - minX).abs() < 0.000001 ? 1 : maxX - minX;
    final dy = (maxY - minY).abs() < 0.000001 ? 1 : maxY - minY;
    final mapped = points
        .map(
          (p) => Offset(
            76 + ((p.dx - minX) / dx) * 928,
            top + 32 + ((maxY - p.dy) / dy) * 280,
          ),
        )
        .toList();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(48, 305, width - 96, 350),
        const Radius.circular(28),
      ),
      Paint()..color = const Color(0xFF111B16),
    );
    final path = Path()..moveTo(mapped.first.dx, mapped.first.dy);
    for (final p in mapped.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = BuddyColors.green
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(mapped.first, 12, Paint()..color = Colors.white);
    canvas.drawCircle(mapped.last, 12, Paint()..color = BuddyColors.gold);
    _text(
      canvas,
      'WALK MAP',
      const Offset(76, 326),
      18,
      const Color(0xFF9BAAA1),
      bold: true,
    );
    return true;
  }

  String _duration(int seconds) =>
      '${seconds ~/ 60}m ${(seconds % 60).toString().padLeft(2, '0')}s';
  String _pace(double secondsPerKm) =>
      "${secondsPerKm ~/ 60}:${(secondsPerKm.round() % 60).toString().padLeft(2, '0')}/km";

  void _text(
    Canvas canvas,
    String value,
    Offset offset,
    double size,
    Color color, {
    bool bold = false,
    double maxWidth = 900,
    int maxLines = 1,
    bool alignRight = false,
  }) {
    final paragraph =
        (ui.ParagraphBuilder(
                ui.ParagraphStyle(
                  maxLines: maxLines,
                  ellipsis: '…',
                  textAlign: alignRight ? TextAlign.right : TextAlign.left,
                ),
              )
              ..pushStyle(
                ui.TextStyle(
                  color: color,
                  fontSize: size,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
                  fontFamily: 'Inter',
                ),
              )
              ..addText(value))
            .build()
          ..layout(ui.ParagraphConstraints(width: maxWidth));
    canvas.drawParagraph(paragraph, offset);
  }
}
