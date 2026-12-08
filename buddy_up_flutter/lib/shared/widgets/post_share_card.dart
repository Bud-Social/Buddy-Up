import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/models/post.dart';
import '../../features/analytics/utils/analytics_share.dart'
    show buddyUpSiteHost;

/// Web `lib/shareCard.ts` parity renderer: a 1080x1350 branded PNG whose
/// layout mirrors the web card exactly — ink background with a green glow,
/// "BuddyUp • FIT TOGETHER" watermark header, the post inside a rounded
/// frame (media, author row, caption, metrics card, route panel), and
/// "Shared from BuddyUp Fit / www.buddyupfit.com" footer branding. The
/// permalink travels in the share text, not printed on the card (web parity).
///
/// Activity and routine cards delegate here with synthetic metric payloads
/// so every downloaded card is the same card.
class PostShareCardRenderer {
  static const double width = 1080;
  static const double height = 1350;

  static const Color _green = Color(0xFF22C55E);
  static const Color _ink = Color(0xFF0B0F0D);
  static const Color _text = Color(0xFFF4F7F5);
  static const Color _muted = Color(0xFF9BA69F);
  static const Color _orange = Color(0xFFF59E0B);

  static const double _frameX = 48;
  static const double _frameW = width - 96;
  static const double _padding = 32;
  static const double _mediaRadius = 36;

  Future<File> render(Post post, {String? permalink}) async {
    final author = post.authorData;
    String? mediaUrl;
    for (final m in post.media) {
      final candidate = m.isVideo ? (m.posterUrl ?? m.url) : m.url;
      if (candidate.isNotEmpty) {
        mediaUrl = candidate;
        break;
      }
    }
    mediaUrl ??= post.mediaUrls.where((u) => u.isNotEmpty).firstOrNull;
    return renderShareCard(
      authorName: author.displayName,
      username: author.username,
      avatarUrl: author.avatarUrl.isEmpty ? null : author.avatarUrl,
      body: post.body,
      workout: post.workoutLogData,
      mediaUrl: mediaUrl,
      postType: post.postType,
      fileName: 'buddyup_card_${post.id}.png',
    );
  }

  /// Generic entry point shared by post/activity/routine cards.
  Future<File> renderShareCard({
    required String authorName,
    required String username,
    String? avatarUrl,
    String body = '',
    Map<String, dynamic>? workout,
    String? mediaUrl,
    String postType = 'workout_log',
    required String fileName,
  }) async {
    final metrics = _parseMetrics(workout, postType);
    final route = _extractRoute(workout);
    final trimmedBody = body.trim();

    // Measure the caption (web: 34px Inter, 46px lines, max 4).
    double bodyH = 0;
    ui.Paragraph? bodyParagraph;
    if (trimmedBody.isNotEmpty) {
      bodyParagraph = _paragraph(
        trimmedBody,
        fontSize: 34,
        color: _text,
        maxWidth: _frameW - _padding * 2,
        maxLines: 4,
        lineHeight: 46 / 34,
      );
      bodyH = bodyParagraph.height;
    }

    final mediaImage = mediaUrl != null ? await _loadImage(mediaUrl) : null;
    final avatarImage = avatarUrl != null ? await _loadImage(avatarUrl) : null;

    final metricRows = metrics == null
        ? 0
        : (metrics.metrics.length > 3 ? 2 : 1);
    final metricsH = metrics == null ? 0.0 : (metricRows == 2 ? 224.0 : 150.0);
    final routeH = route.length >= 2 ? 222.0 : 0.0;
    final chromeH =
        8 + 92 + bodyH + (metrics != null ? metricsH + 10 : 0) + routeH + 94;

    const frameY = 150.0;
    final roomForMedia = math.max(320.0, height - 64 - frameY - chromeH);
    final mediaH = mediaImage != null ? math.min(540.0, roomForMedia) : 0.0;
    final frameH = (mediaImage != null ? 0.0 : 54.0) + mediaH + chromeH;
    final settledFrameY = mediaImage != null
        ? frameY
        : math.max(frameY, frameY + (1060 - frameH) / 2);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Background + soft green glow (web parity).
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, width, height),
      Paint()..color = _ink,
    );
    final glow = Paint()
      ..shader = ui.Gradient.radial(const Offset(880, 120), 620, const [
        Color(0x4D22C55E),
        Color(0x0022C55E),
      ]);
    canvas.drawRect(const Rect.fromLTWH(0, 0, width, height), glow);

    _drawHeader(canvas);

    // Post frame.
    final frameRect = Rect.fromLTWH(_frameX, settledFrameY, _frameW, frameH);
    final frameRrect = RRect.fromRectAndRadius(
      frameRect,
      const Radius.circular(_mediaRadius),
    );
    canvas.save();
    canvas.clipRRect(frameRrect);
    final panelPaint = Paint()
      ..shader = ui.Gradient.linear(
        frameRect.topLeft,
        frameRect.bottomRight,
        const [Color(0xFF13241A), Color(0xFF0E1712)],
      );
    canvas.drawRect(frameRect, panelPaint);

    var cursorY = settledFrameY + _padding;
    if (mediaImage != null) {
      _drawCover(
        canvas,
        mediaImage,
        Rect.fromLTWH(_frameX, settledFrameY, _frameW, mediaH),
      );
      cursorY = settledFrameY + mediaH + 8;
    } else {
      _drawText(
        canvas,
        'BUDDYUP POST',
        Offset(_frameX + _padding, cursorY + 2),
        fontSize: 20,
        color: _green.withValues(alpha: 0.9),
        bold: true,
        maxWidth: _frameW - _padding * 2,
      );
      cursorY += 54;
      _drawWatermark(
        canvas,
        _frameX + _padding,
        settledFrameY + frameH - 36,
        onMedia: false,
      );
    }

    // Author row.
    _drawAvatar(
      canvas,
      avatarImage,
      authorName,
      _frameX + _padding,
      cursorY + 12,
      64,
    );
    final name = authorName.isNotEmpty ? authorName : 'BuddyUp member';
    _drawText(
      canvas,
      name,
      Offset(_frameX + _padding + 82, cursorY + 14),
      fontSize: 32,
      color: _text,
      bold: true,
      maxWidth: _frameW - _padding - 82,
    );
    if (username.isNotEmpty) {
      _drawText(
        canvas,
        '@$username',
        Offset(_frameX + _padding + 82, cursorY + 52),
        fontSize: 23,
        color: _muted,
        maxWidth: _frameW - _padding - 82,
      );
    }
    cursorY += 92;

    // Caption.
    if (bodyParagraph != null) {
      canvas.drawParagraph(
        bodyParagraph,
        Offset(_frameX + _padding, cursorY + 10),
      );
      cursorY += bodyH + 10;
    }

    // Metrics card.
    if (metrics != null) {
      const cardX = _frameX + _padding;
      const cardW = _frameW - _padding * 2;
      final cardY = cursorY + 4;
      final cardH = metricRows == 2 ? 214.0 : 140.0;
      final shown = metrics.metrics.take(5).toList();
      _drawDumbbell(canvas, cardX + 24, cardY + 34);
      _drawText(
        canvas,
        metrics.title,
        Offset(cardX + 60, cardY + 20),
        fontSize: 26,
        color: _text,
        bold: true,
        maxWidth: cardW - 84,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cardX, cardY, cardW, cardH),
          const Radius.circular(24),
        ),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.05)
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cardX, cardY, cardW, cardH),
          const Radius.circular(24),
        ),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.10)
          ..strokeWidth = 1.5
          ..style = PaintingStyle.stroke,
      );
      // Title/icon sit above the card fill in web; redraw title over fill.
      _drawDumbbell(canvas, cardX + 24, cardY + 34);
      _drawText(
        canvas,
        metrics.title,
        Offset(cardX + 60, cardY + 20),
        fontSize: 26,
        color: _text,
        bold: true,
        maxWidth: cardW - 84,
      );
      const colW = (cardW - 48) / 3;
      for (var i = 0; i < shown.length; i++) {
        final row = i ~/ 3;
        final col = i % 3;
        final inRow = row == 0 ? 3 : shown.length - 3;
        final rowOffset = row == 0 ? 0.0 : (3 - inRow) * colW / 2;
        final cx = cardX + 24 + rowOffset + colW * col + colW / 2;
        final valueY = cardY + 92 + row * 74;
        _drawText(
          canvas,
          shown[i].value,
          Offset(cx - colW / 2, valueY - 36),
          fontSize: 36,
          color: shown[i].orange ? _orange : _green,
          bold: true,
          maxWidth: colW,
          centered: true,
          fontFamily: 'JetBrains Mono',
        );
        _drawText(
          canvas,
          shown[i].label,
          Offset(cx - colW / 2, valueY + 8),
          fontSize: 18,
          color: _muted,
          maxWidth: colW,
          centered: true,
        );
      }
      cursorY = cardY + cardH;
    }

    // Route panel.
    if (route.length >= 2) {
      const cardX = _frameX + _padding;
      const cardW = _frameW - _padding * 2;
      // cursorY is metrics card bottom (web blockBottom), +12 gap, 210 high.
      _drawRoutePanel(canvas, route, cardX, cursorY + 12, cardW, 210);
      cursorY += 222;
    }

    if (mediaImage != null) {
      _drawWatermark(
        canvas,
        _frameX + _padding,
        settledFrameY + frameH - 28,
        onMedia: true,
      );
    }
    canvas.restore();

    // Footer branding (permalink lives in share text/metadata, not printed).
    _drawText(
      canvas,
      'Shared from BuddyUp Fit',
      const Offset(48, height - 64),
      fontSize: 22,
      color: _muted.withValues(alpha: 0.75),
      maxWidth: 500,
    );
    _drawText(
      canvas,
      buddyUpSiteHost,
      const Offset(width - 48 - 400, height - 64),
      fontSize: 22,
      color: _muted.withValues(alpha: 0.75),
      maxWidth: 400,
      alignRight: true,
    );

    // Green accent line along the top edge.
    final accent = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 0),
        const Offset(width, 0),
        [_green, _green.withValues(alpha: 0)],
      );
    canvas.drawRect(const Rect.fromLTWH(0, 0, width, 6), accent);

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.toInt(), height.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  void _drawHeader(Canvas canvas) {
    final wordmark = _paragraph(
      'BuddyUp',
      fontSize: 38,
      color: _text,
      bold: true,
      fontFamily: 'Syne',
      maxWidth: 600,
    );
    canvas.drawParagraph(wordmark, const Offset(48, 42));
    canvas.drawCircle(
      Offset(48 + wordmark.width + 13, 62),
      8,
      Paint()..color = _green,
    );
    _drawText(
      canvas,
      'FIT TOGETHER',
      const Offset(48, 88),
      fontSize: 16,
      color: _muted,
      bold: true,
      maxWidth: 400,
    );
  }

  void _drawWatermark(
    Canvas canvas,
    double x,
    double baselineY, {
    required bool onMedia,
  }) {
    final label = _paragraph(
      'BuddyUp Fit',
      fontSize: 22,
      color: onMedia
          ? Colors.white.withValues(alpha: 0.82)
          : _text.withValues(alpha: 0.55),
      bold: true,
      fontFamily: 'Syne',
      maxWidth: 300,
    );
    canvas.drawParagraph(label, Offset(x, baselineY - 22));
    canvas.drawCircle(
      Offset(x + label.width + 10, baselineY - 8),
      5,
      Paint()..color = _green.withValues(alpha: onMedia ? 0.95 : 0.8),
    );
  }

  void _drawAvatar(
    Canvas canvas,
    ui.Image? image,
    String name,
    double x,
    double y,
    double size,
  ) {
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromLTWH(x, y, size, size)));
    if (image != null) {
      _drawCover(canvas, image, Rect.fromLTWH(x, y, size, size));
    } else {
      canvas.drawRect(
        Rect.fromLTWH(x, y, size, size),
        Paint()..color = const Color(0xFF1B2A21),
      );
      final initial = name.trim().isEmpty ? 'B' : name.trim()[0].toUpperCase();
      _drawText(
        canvas,
        initial,
        Offset(x, y + size / 2 - 19),
        fontSize: 30,
        color: _green,
        bold: true,
        maxWidth: size,
        centered: true,
      );
    }
    canvas.restore();
    canvas.drawCircle(
      Offset(x + size / 2, y + size / 2),
      size / 2 - 1,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.16)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
  }

  void _drawDumbbell(Canvas canvas, double x, double y) {
    // Mirrors the web card's dumbbell glyph at (x, y): bar + plates.
    final paint = Paint()..color = _green;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y - 3, 30, 6),
        const Radius.circular(3),
      ),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 1, y - 10, 5, 20),
        const Radius.circular(2),
      ),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 24, y - 10, 5, 20),
        const Radius.circular(2),
      ),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 8, y - 7, 4, 14),
        const Radius.circular(2),
      ),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 18, y - 7, 4, 14),
        const Radius.circular(2),
      ),
      paint,
    );
  }

  void _drawRoutePanel(
    Canvas canvas,
    List<Offset> points,
    double x,
    double y,
    double w,
    double h,
  ) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        const Radius.circular(24),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.04),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        const Radius.circular(24),
      ),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.10)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke,
    );
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        const Radius.circular(24),
      ),
    );
    // Map grid (web: verticals every 40px, horizontals every 36px).
    final gridPaint = Paint()
      ..color = _green.withValues(alpha: 0.10)
      ..strokeWidth = 1;
    for (double gx = x; gx <= x + w; gx += 40) {
      canvas.drawLine(Offset(gx, y), Offset(gx, y + h), gridPaint);
    }
    for (double gy = y; gy <= y + h; gy += 36) {
      canvas.drawLine(Offset(x, gy), Offset(x + w, gy), gridPaint);
    }

    final projected = _projectRoute(points, w, h, 34);
    final pts = projected.map((p) => Offset(x + p.dx, y + p.dy)).toList();
    if (pts.length == 1) {
      canvas.drawCircle(pts.first, 9, Paint()..color = _green);
      canvas.drawCircle(
        pts.first,
        9,
        Paint()
          ..color = _green.withValues(alpha: 0.35)
          ..strokeWidth = 10
          ..style = PaintingStyle.stroke,
      );
    } else if (pts.length > 1) {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      final shadow = Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      canvas.drawPath(path, shadow);
      final stroke = Paint()
        ..color = _green
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      canvas.drawPath(path, stroke);
      // Start (dark dot, green ring) and end (green dot).
      canvas.drawCircle(pts.first, 7, Paint()..color = const Color(0xFF0E1712));
      canvas.drawCircle(
        pts.first,
        7,
        Paint()
          ..color = _green
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke,
      );
      canvas.drawCircle(pts.last, 7, Paint()..color = _green);
      canvas.drawCircle(
        pts.last,
        7,
        Paint()
          ..color = _ink.withValues(alpha: 0.6)
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
    }

    // ROUTE chip.
    final chipLabel = _paragraph(
      'ROUTE',
      fontSize: 16,
      color: _green.withValues(alpha: 0.95),
      bold: true,
      maxWidth: 200,
    );
    final chipW = chipLabel.width + 24;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 16, y + 14, chipW, 30),
        const Radius.circular(15),
      ),
      Paint()..color = _ink.withValues(alpha: 0.72),
    );
    canvas.drawParagraph(chipLabel, Offset(x + 28, y + 19));
    canvas.restore();
  }

  List<Offset> _extractRoute(Map<String, dynamic>? data) {
    final raw = data?['route'];
    if (raw is! List) return const [];
    final points = <Offset>[];
    for (final item in raw) {
      if (item is List && item.length >= 2) {
        final lat = double.tryParse('${item[0]}');
        final lng = double.tryParse('${item[1]}');
        if (lat != null && lng != null) points.add(Offset(lng, lat));
      }
    }
    return points;
  }

  /// Aspect-preserving projection into a w×h box with padding (web parity).
  List<Offset> _projectRoute(
    List<Offset> points,
    double w,
    double h,
    double padding,
  ) {
    if (points.isEmpty) return const [];
    var minX = points.first.dx, maxX = points.first.dx;
    var minY = points.first.dy, maxY = points.first.dy;
    for (final p in points) {
      minX = math.min(minX, p.dx);
      maxX = math.max(maxX, p.dx);
      minY = math.min(minY, p.dy);
      maxY = math.max(maxY, p.dy);
    }
    final spanX = maxX - minX;
    final spanY = maxY - minY;
    final availW = math.max(1.0, w - padding * 2);
    final availH = math.max(1.0, h - padding * 2);
    final scale = (spanX == 0 && spanY == 0)
        ? 0.0
        : math.min(
            spanX > 0 ? availW / spanX : double.infinity,
            spanY > 0 ? availH / spanY : double.infinity,
          );
    final drawnW = spanX * scale;
    final drawnH = spanY * scale;
    final offX = (w - drawnW) / 2;
    final offY = (h - drawnH) / 2;
    return points
        .map(
          (p) => Offset(
            offX + (p.dx - minX) * scale,
            // Latitude grows upward on a map; canvas y grows downward.
            offY + (maxY - p.dy) * scale,
          ),
        )
        .toList();
  }

  // ── Metrics parsing (port of web lib/workoutMetrics.ts) ──────────────────

  ({String title, List<({String label, String value, bool orange})> metrics})?
  _parseMetrics(Map<String, dynamic>? data, String postType) {
    if (data == null) return null;
    if (postType == 'workout_log') {
      final summary = _parseActivitySummary(data);
      if (summary != null) return summary;
    }
    if (postType == 'workout_log' || postType == 'countdown') {
      return _parseWorkoutMetrics(data);
    }
    // Synthetic delegations (activity/routine cards) carry their own shapes.
    return _parseActivitySummary(data) ?? _parseWorkoutMetrics(data);
  }

  String? _numText(dynamic value) {
    if (value == null) return null;
    if (value is num) {
      if (!value.isFinite) return null;
      final rounded = (value * 10).round() / 10;
      return rounded == rounded.roundToDouble()
          ? '${rounded.toInt()}'
          : '$rounded';
    }
    final s = '$value'.trim();
    return s.isEmpty ? null : s;
  }

  double? _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value');
  }

  String? _formatKm(double? meters) {
    if (meters == null || !meters.isFinite || meters <= 0) return null;
    final km = (meters / 1000 * 10).round() / 10;
    return km == km.roundToDouble() ? '${km.toInt()} km' : '$km km';
  }

  String? _formatDurationShort(double? seconds) {
    if (seconds == null || !seconds.isFinite || seconds <= 0) return null;
    if (seconds < 60) return '${seconds.round()}s';
    final h = (seconds / 3600).floor();
    final m = ((seconds % 3600) / 60).round();
    if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}m';
    return '${m}m';
  }

  String? _formatPace(double? secPerKm) {
    if (secPerKm == null || !secPerKm.isFinite || secPerKm <= 0) return null;
    final m = (secPerKm / 60).floor();
    final s = (secPerKm % 60).round();
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  String _withCommas(int value) {
    final s = '$value';
    final buffer = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buffer.write(',');
      buffer.write(s[i]);
    }
    return buffer.toString();
  }

  ({String title, List<({String label, String value, bool orange})> metrics})?
  _parseActivitySummary(Map<String, dynamic> data) {
    final activityType = _numText(data['activity_type']);
    var distanceKm = _asDouble(data['distance_meters']);
    if (distanceKm != null && distanceKm > 0) {
      distanceKm = distanceKm / 1000;
    } else {
      distanceKm = _asDouble(data['distance_km']);
      if (distanceKm != null && !distanceKm.isFinite) distanceKm = null;
    }
    if (activityType == null && distanceKm == null) return null;

    final type = (activityType ?? 'activity').toLowerCase();
    final title = type.isEmpty
        ? 'Activity'
        : '${type[0].toUpperCase()}${type.substring(1)}';

    var seconds = _asDouble(data['duration_seconds']) ?? 0;
    if (!(seconds > 0)) {
      seconds = (_asDouble(data['duration_minutes']) ?? 0) * 60;
    }

    final metrics = <({String label, String value, bool orange})>[];
    final distance = _formatKm(
      distanceKm != null && distanceKm.isFinite ? distanceKm * 1000 : null,
    );
    if (distance != null) {
      metrics.add((label: 'Distance', value: distance, orange: false));
    }
    final duration = _formatDurationShort(seconds > 0 ? seconds : null);
    if (duration != null) {
      metrics.add((label: 'Time', value: duration, orange: false));
    }

    final isRide = type == 'cycle';
    final derivedPace = seconds > 0 && distanceKm != null && distanceKm > 0
        ? seconds / distanceKm
        : null;
    final derivedSpeed = seconds > 0 && distanceKm != null && distanceKm > 0
        ? distanceKm / (seconds / 3600)
        : null;
    if (isRide) {
      final speed = _asDouble(data['avg_speed_kmh']) ?? derivedSpeed;
      if (speed != null && speed.isFinite && speed > 0) {
        final rounded = (speed * 10).round() / 10;
        final text = rounded == rounded.roundToDouble()
            ? '${rounded.toInt()}'
            : '$rounded';
        metrics.add((label: 'Speed', value: '$text km/h', orange: false));
      }
    } else {
      final pace = _asDouble(data['avg_pace']) ?? derivedPace;
      final formatted = _formatPace(pace);
      if (formatted != null) {
        metrics.add((label: 'Pace', value: '$formatted/km', orange: false));
      }
    }

    final steps = _asDouble(data['steps']);
    if (steps != null && steps > 0) {
      metrics.add((
        label: 'Steps',
        value: _withCommas(steps.round()),
        orange: false,
      ));
    }
    final calories = _asDouble(data['calories'] ?? data['calories_burned']);
    if (calories != null && calories > 0) {
      metrics.add((
        label: 'Calories',
        value: '${calories.round()}',
        orange: true,
      ));
    }
    return metrics.isEmpty ? null : (title: title, metrics: metrics);
  }

  ({String title, List<({String label, String value, bool orange})> metrics})?
  _parseWorkoutMetrics(Map<String, dynamic> data) {
    // Routine shape (synthetic delegation + live routine shares).
    final routineName = _numText(data['routine_name'] ?? data['routineName']);
    if (routineName != null) {
      final metrics = <({String label, String value, bool orange})>[];
      final streak = _numText(data['streak']);
      if (streak != null) {
        metrics.add((label: 'Streak', value: streak, orange: false));
      }
      final target = _numText(data['target']);
      if (target != null) {
        final unit = _numText(data['unit']) ?? '';
        metrics.add((
          label: 'Target',
          value: unit.isEmpty ? target : '$target $unit',
          orange: false,
        ));
      }
      final checkins = _numText(data['checkin_count']);
      if (checkins != null && metrics.length < 5) {
        metrics.add((label: 'Check-ins', value: checkins, orange: true));
      }
      if (metrics.isNotEmpty) return (title: routineName, metrics: metrics);
    }

    // Countdown shape (legacy snapshot keys + live-merged keys).
    final countdownReason = _numText(
      data['countdown_reason'] ?? data['display_reason'],
    );
    if (countdownReason != null) {
      final unit = _numText(data['countdown_unit'] ?? data['unit']) ?? 'days';
      final count = _numText(data['count'] ?? data['current_count']);
      final target = _numText(data['target_count'] ?? data['target']);
      final streak = _numText(data['elapsed_units']);
      final metrics = <({String label, String value, bool orange})>[];
      if (count != null) {
        final targetNum = target != null ? double.tryParse(target) : null;
        metrics.add((
          label: targetNum != null && targetNum > 0 ? '$unit / $target' : unit,
          value: count,
          orange: false,
        ));
      }
      final streakNum = streak != null ? double.tryParse(streak) : null;
      final countNum = count != null ? double.tryParse(count) : null;
      if (streakNum != null && streakNum > 0 && streakNum != countNum) {
        metrics.add((label: 'Streak', value: streak!, orange: false));
      }
      final highest = _numText(data['highest_count']);
      if (highest != null && metrics.length < 5) {
        final highestNum = double.tryParse(highest);
        if (highestNum != null && highestNum > 0 && highestNum != countNum) {
          metrics.add((label: 'Highest', value: highest, orange: false));
        }
      }
      if (data['countdown_type'] == 'automatic') {
        metrics.add((label: 'Mode', value: 'Automatic', orange: true));
      }
      return metrics.isEmpty
          ? null
          : (title: countdownReason, metrics: metrics);
    }

    // Exercise list shape.
    final rawExercises = data['exercises'];
    if (rawExercises is List && rawExercises.isNotEmpty) {
      final exercises = rawExercises
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (exercises.isNotEmpty) {
        final names = exercises
            .map((e) => _numText(e['name']))
            .whereType<String>()
            .toList();
        final title = names.length > 1
            ? '${names[0]} +${names.length - 1} more'
            : (names.isNotEmpty ? names[0] : 'Workout');
        final first = exercises.first;
        final metrics = <({String label, String value, bool orange})>[];
        final sets = _numText(first['sets']);
        if (sets != null) {
          metrics.add((label: 'Sets', value: sets, orange: false));
        }
        final reps = _numText(first['reps']);
        if (reps != null) {
          metrics.add((label: 'Reps', value: reps, orange: false));
        }
        final weight = _numText(first['weight'] ?? first['weight_kg']);
        if (weight != null) {
          metrics.add((label: 'kg', value: weight, orange: true));
        }
        return metrics.isEmpty ? null : (title: title, metrics: metrics);
      }
    }

    // Flat workout / activity shape.
    final isActivity =
        _numText(data['activity_type']) != null ||
        _numText(data['distance_km']) != null;
    final title =
        _numText(data['exercise']) ??
        _numText(data['activity_type']) ??
        _numText(data['title']) ??
        'Workout';
    final metrics = <({String label, String value, bool orange})>[];
    if (isActivity) {
      final distance = _numText(data['distance_km']);
      if (distance != null) {
        metrics.add((label: 'km', value: distance, orange: false));
      }
      final duration = _numText(data['duration_minutes']);
      if (duration != null) {
        metrics.add((label: 'min', value: duration, orange: false));
      }
      final calories = _numText(data['calories'] ?? data['calories_burned']);
      if (calories != null) {
        metrics.add((label: 'Cal', value: calories, orange: true));
      }
    } else {
      final sets = _numText(data['sets']);
      if (sets != null) {
        metrics.add((label: 'Sets', value: sets, orange: false));
      }
      final reps = _numText(data['reps']);
      if (reps != null) {
        metrics.add((label: 'Reps', value: reps, orange: false));
      }
      final weight = _numText(data['weight_kg'] ?? data['weight']);
      final calories = _numText(data['calories'] ?? data['calories_burned']);
      if (weight != null) {
        metrics.add((label: 'kg', value: weight, orange: true));
      } else if (calories != null) {
        metrics.add((label: 'Cal', value: calories, orange: true));
      }
    }
    return metrics.isEmpty ? null : (title: title, metrics: metrics);
  }

  // ── Image loading / drawing helpers ──────────────────────────────────────

  Future<ui.Image?> _loadImage(String url) async {
    try {
      final response = await Dio().get<List<int>>(
        url,
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 25),
        ),
      );
      if (response.data == null) return null;
      return await _decode(Uint8List.fromList(response.data!));
    } catch (_) {
      return null;
    }
  }

  Future<ui.Image> _decode(Uint8List bytes) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromList(bytes, (image) => completer.complete(image));
    return completer.future;
  }

  void _drawCover(Canvas canvas, ui.Image image, Rect target) {
    final source = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final sourceAspect = source.width / source.height;
    final targetAspect = target.width / target.height;
    Rect crop = source;
    if (sourceAspect > targetAspect) {
      final w = source.height * targetAspect;
      crop = Rect.fromLTWH((source.width - w) / 2, 0, w, source.height);
    } else {
      final h = source.width / targetAspect;
      crop = Rect.fromLTWH(0, (source.height - h) / 2, source.width, h);
    }
    canvas.drawImageRect(image, crop, target, Paint());
  }

  ui.Paragraph _paragraph(
    String text, {
    required double fontSize,
    required Color color,
    bool bold = false,
    bool centered = false,
    bool alignRight = false,
    double maxWidth = 900,
    int maxLines = 1,
    double lineHeight = 1.1,
    String fontFamily = 'Inter',
  }) {
    final style = ui.TextStyle(
      color: color,
      fontSize: fontSize,
      height: lineHeight,
      fontFamily: fontFamily,
      fontFamilyFallback: const ['Inter'],
      fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
    );
    final paragraphStyle = ui.ParagraphStyle(
      textAlign: centered
          ? TextAlign.center
          : alignRight
          ? TextAlign.right
          : TextAlign.left,
      maxLines: maxLines,
      ellipsis: '…',
    );
    final builder = ui.ParagraphBuilder(paragraphStyle)..pushStyle(style);
    builder.addText(text);
    return builder.build()..layout(ui.ParagraphConstraints(width: maxWidth));
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset origin, {
    required double fontSize,
    required Color color,
    bool bold = false,
    bool centered = false,
    bool alignRight = false,
    double maxWidth = 900,
    int maxLines = 1,
    double lineHeight = 1.1,
    String fontFamily = 'Inter',
  }) {
    final paragraph = _paragraph(
      text,
      fontSize: fontSize,
      color: color,
      bold: bold,
      centered: centered,
      alignRight: alignRight,
      maxWidth: maxWidth,
      maxLines: maxLines,
      lineHeight: lineHeight,
      fontFamily: fontFamily,
    );
    final dx = centered ? origin.dx : origin.dx;
    canvas.drawParagraph(paragraph, Offset(dx, origin.dy));
  }
}
