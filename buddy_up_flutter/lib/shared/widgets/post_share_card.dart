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
import '../../features/feed/widgets/workout_metrics.dart';

/// How the route panel renders on a share card.
enum ShareMapMode {
  /// No route panel.
  none,

  /// Stylised grid panel (classic look).
  grid,

  /// Real OpenStreetMap tiles stitched under the polyline.
  actual,
}

/// Where the metrics block sits on a highlight-photo card.
enum ShareLayout {
  classic,
  overlayTopLeft,
  overlayTopRight,
  overlayBottomLeft,
  overlayBottomRight,
}

/// Card-generator options threaded through the share sheet into
/// [PostShareCardRenderer.renderShareCard].
class ShareCardOptions {
  const ShareCardOptions({
    this.highlightFilePath,
    this.mapMode = ShareMapMode.actual,
    this.layout = ShareLayout.classic,
  });

  /// Local file path (or http(s) URL) of the chosen highlight photo.
  /// Non-null with an overlay [layout] switches to the full-frame overlay
  /// card; a missing/unloadable file falls back to the classic layout.
  final String? highlightFilePath;
  final ShareMapMode mapMode;
  final ShareLayout layout;

  ShareCardOptions copyWith({
    String? highlightFilePath,
    ShareMapMode? mapMode,
    ShareLayout? layout,
  }) => ShareCardOptions(
    highlightFilePath: highlightFilePath ?? this.highlightFilePath,
    mapMode: mapMode ?? this.mapMode,
    layout: layout ?? this.layout,
  );

  @override
  bool operator ==(Object other) =>
      other is ShareCardOptions &&
      other.highlightFilePath == highlightFilePath &&
      other.mapMode == mapMode &&
      other.layout == layout;

  @override
  int get hashCode => Object.hash(highlightFilePath, mapMode, layout);

  @override
  String toString() =>
      'ShareCardOptions(highlightFilePath: $highlightFilePath, '
      'mapMode: $mapMode, layout: $layout)';
}

/// Builds a share card for the given [ShareCardOptions] (unified share
/// sheet's options-aware sibling of the legacy zero-arg builder).
typedef ShareCardOptionsBuilder =
    Future<File?> Function(ShareCardOptions options);

/// A stitched OSM tile image ready to draw into the route panel.
class _ActualMap {
  const _ActualMap({
    required this.image,
    required this.crop,
    required this.minTilePxX,
    required this.minTilePxY,
    required this.zoom,
  });

  final ui.Image image;

  /// Source rect (in stitched-image pixels) to cover the panel.
  final Rect crop;
  final double minTilePxX;
  final double minTilePxY;
  final int zoom;
}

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

  Future<File> render(
    Post post, {
    String? permalink,
    ShareCardOptions options = const ShareCardOptions(),
  }) async {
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
      options: options,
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
    ShareCardOptions options = const ShareCardOptions(),
  }) async {
    final metrics = workout == null
        ? null
        : parseWorkoutMetricsResult(workout, postType);
    final route = metrics?.routePoints ?? extractWorkoutRoutePoints(workout);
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

    // Overlay layout: full-frame highlight photo with corner metrics.
    // A missing/unloadable highlight falls back to the classic card.
    final wantsOverlay =
        options.layout != ShareLayout.classic &&
        options.highlightFilePath != null;
    if (wantsOverlay) {
      final highlightImage = await _loadImageOrFile(options.highlightFilePath!);
      if (highlightImage != null) {
        return _renderOverlayCard(
          authorName: authorName,
          username: username,
          avatarImage: avatarImage,
          body: trimmedBody,
          metrics: metrics,
          highlightImage: highlightImage,
          layout: options.layout,
          fileName: fileName,
        );
      }
    }

    // Actual-map mode: stitch OSM tiles up-front; any failure falls back
    // to the grid panel below.
    final actualMap =
        options.mapMode == ShareMapMode.actual && route.length >= 2
        ? await _prepareActualMap(route, _frameW - _padding * 2, 210)
        : null;

    final metricRows = metrics == null
        ? 0
        : (metrics.metrics.length > 3 ? 2 : 1);
    final metricsH = metrics == null ? 0.0 : (metricRows == 2 ? 224.0 : 150.0);
    final routeH = route.length >= 2 && options.mapMode != ShareMapMode.none
        ? 222.0
        : 0.0;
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
      final headerLabel = (postType == 'workout_log' ||
              postType == 'workout' ||
              postType == 'activity')
          ? 'BUDDYUP FIT ACTIVITIES'
          : 'BUDDYUP FIT';
      _drawText(
        canvas,
        headerLabel,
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
    final name = authorName.isNotEmpty
        ? authorName
        : (username.isNotEmpty ? username : '');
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
      final shown = metrics.metrics.take(6).toList();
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
    if (route.length >= 2 && options.mapMode != ShareMapMode.none) {
      const cardX = _frameX + _padding;
      const cardW = _frameW - _padding * 2;
      // cursorY is metrics card bottom (web blockBottom), +12 gap, 210 high.
      if (actualMap != null) {
        _drawActualRoutePanel(
          canvas,
          route,
          actualMap,
          cardX,
          cursorY + 12,
          cardW,
          210,
        );
      } else {
        _drawRoutePanel(canvas, route, cardX, cursorY + 12, cardW, 210);
      }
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

    return _savePicture(recorder, fileName);
  }

  Future<File> _savePicture(
    ui.PictureRecorder recorder,
    String fileName,
  ) async {
    final picture = recorder.endRecording();
    final image = await picture.toImage(width.toInt(), height.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  // ── Overlay layout ────────────────────────────────────────────────────────

  Future<File> _renderOverlayCard({
    required String authorName,
    required String username,
    required ui.Image? avatarImage,
    required String body,
    required WorkoutMetricsResult? metrics,
    required ui.Image highlightImage,
    required ShareLayout layout,
    required String fileName,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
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

    const frameY = 150.0;
    const frameRect = Rect.fromLTWH(
      _frameX,
      frameY,
      _frameW,
      height - frameY - 120,
    );
    final frameRrect = RRect.fromRectAndRadius(
      frameRect,
      const Radius.circular(_mediaRadius),
    );
    canvas.save();
    canvas.clipRRect(frameRrect);
    // Full-frame highlight photo.
    _drawCover(canvas, highlightImage, frameRect);

    final isLeft =
        layout == ShareLayout.overlayTopLeft ||
        layout == ShareLayout.overlayBottomLeft;
    final isTop =
        layout == ShareLayout.overlayTopLeft ||
        layout == ShareLayout.overlayTopRight;
    final corner = Offset(
      isLeft ? frameRect.left : frameRect.right,
      isTop ? frameRect.top : frameRect.bottom,
    );
    // Scrim stronger at the chosen corner.
    final scrim = Paint()
      ..shader = ui.Gradient.linear(
        corner,
        frameRect.center,
        [
          Colors.black.withValues(alpha: 0.88),
          Colors.black.withValues(alpha: 0.35),
          Colors.transparent,
        ],
        const [0, 0.55, 1],
      );
    canvas.drawRect(frameRect, scrim);

    // Corner metrics block: title + up to 4 stacked mono metrics.
    final shown = (metrics?.metrics ?? const []).take(4).toList();
    const blockW = 560.0;
    const blockPad = 36.0;
    final blockH = 64.0 + shown.length * 72.0;
    final blockX = isLeft
        ? frameRect.left + blockPad
        : frameRect.right - blockPad - blockW;
    final blockY = isTop
        ? frameRect.top + blockPad
        : frameRect.bottom - blockPad - blockH;
    final alignRight = !isLeft;
    final title = metrics?.title.isNotEmpty == true
        ? metrics!.title
        : (authorName.isNotEmpty ? authorName : 'Workout');
    _drawDumbbell(
      canvas,
      alignRight ? blockX + blockW - 30 : blockX,
      blockY + 20,
    );
    _drawText(
      canvas,
      title,
      Offset(blockX, blockY + 2),
      fontSize: 36,
      color: _text,
      bold: true,
      maxWidth: blockW - 44,
      alignRight: alignRight,
    );
    for (var i = 0; i < shown.length; i++) {
      final y = blockY + 58 + i * 72.0;
      _drawText(
        canvas,
        shown[i].value,
        Offset(blockX, y),
        fontSize: 40,
        color: shown[i].orange ? _orange : _green,
        bold: true,
        maxWidth: blockW,
        alignRight: alignRight,
        fontFamily: 'JetBrains Mono',
      );
      _drawText(
        canvas,
        shown[i].label,
        Offset(blockX, y + 44),
        fontSize: 19,
        color: Colors.white.withValues(alpha: 0.82),
        maxWidth: blockW,
        alignRight: alignRight,
      );
    }
    if (body.isNotEmpty) {
      _drawText(
        canvas,
        body,
        Offset(blockX, math.min(blockY + blockH + 8, frameRect.bottom - 64)),
        fontSize: 24,
        color: Colors.white.withValues(alpha: 0.85),
        maxWidth: blockW,
        alignRight: alignRight,
      );
    }
    _drawWatermark(
      canvas,
      _frameX + _padding,
      frameRect.bottom - 28,
      onMedia: true,
    );
    canvas.restore();

    // Footer branding retained.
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
    final accent = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 0),
        const Offset(width, 0),
        [_green, _green.withValues(alpha: 0)],
      );
    canvas.drawRect(const Rect.fromLTWH(0, 0, width, 6), accent);
    return _savePicture(recorder, fileName);
  }

  // ── Actual OSM map panel ──────────────────────────────────────────────────

  /// Downloads (with a temp-dir cache) and stitches the OSM tiles covering
  /// [route] (`Offset(lng, lat)` points) at the tightest zoom in 5..16
  /// that needs at most ~12 tiles. Returns null on any failure so the
  /// caller can fall back to the grid panel.
  Future<_ActualMap?> _prepareActualMap(
    List<Offset> route,
    double panelW,
    double panelH,
  ) async {
    try {
      var minLng = route.first.dx, maxLng = route.first.dx;
      var minLat = route.first.dy, maxLat = route.first.dy;
      for (final p in route) {
        minLng = math.min(minLng, p.dx);
        maxLng = math.max(maxLng, p.dx);
        minLat = math.min(minLat, p.dy);
        maxLat = math.max(maxLat, p.dy);
      }
      int? zoom;
      var minTx = 0, maxTx = 0, minTy = 0, maxTy = 0;
      for (var z = 16; z >= 5; z--) {
        final a = _tileFor(minLat, minLng, z);
        final b = _tileFor(maxLat, maxLng, z);
        final count =
            (math.max(a.$1, b.$1) - math.min(a.$1, b.$1) + 1) *
            (math.max(a.$2, b.$2) - math.min(a.$2, b.$2) + 1);
        if (count <= 12) {
          zoom = z;
          minTx = math.min(a.$1, b.$1);
          maxTx = math.max(a.$1, b.$1);
          minTy = math.min(a.$2, b.$2);
          maxTy = math.max(a.$2, b.$2);
          break;
        }
      }
      if (zoom == null) return null;

      Directory cacheDir;
      try {
        cacheDir = Directory(
          '${(await getTemporaryDirectory()).path}/osm_tiles',
        );
        await cacheDir.create(recursive: true);
      } catch (_) {
        cacheDir = Directory('${Directory.systemTemp.path}/buddyup_osm_tiles');
        await cacheDir.create(recursive: true);
      }

      final tilesX = maxTx - minTx + 1;
      final tilesY = maxTy - minTy + 1;
      final recorder = ui.PictureRecorder();
      final stitchCanvas = Canvas(recorder);
      for (var ty = minTy; ty <= maxTy; ty++) {
        for (var tx = minTx; tx <= maxTx; tx++) {
          final image = await _loadTile(zoom, tx, ty, cacheDir);
          if (image == null) return null;
          stitchCanvas.drawImageRect(
            image,
            Rect.fromLTWH(
              0,
              0,
              image.width.toDouble(),
              image.height.toDouble(),
            ),
            Rect.fromLTWH((tx - minTx) * 256.0, (ty - minTy) * 256.0, 256, 256),
            Paint(),
          );
        }
      }
      final stitched = await recorder.endRecording().toImage(
        tilesX * 256,
        tilesY * 256,
      );

      // Crop centred on the route bounds, at the panel aspect.
      final stitchW = tilesX * 256.0;
      final stitchH = tilesY * 256.0;
      final panelAspect = panelW / panelH;
      var cropW = stitchW;
      var cropH = stitchH;
      if (stitchW / stitchH > panelAspect) {
        cropW = stitchH * panelAspect;
      } else {
        cropH = stitchW / panelAspect;
      }
      final centrePx = _worldPixel(
        (minLat + maxLat) / 2,
        (minLng + maxLng) / 2,
        zoom,
      );
      final centreX = centrePx.dx - minTx * 256.0;
      final centreY = centrePx.dy - minTy * 256.0;
      final cropX = (centreX - cropW / 2)
          .clamp(0.0, math.max(0.0, stitchW - cropW))
          .toDouble();
      final cropY = (centreY - cropH / 2)
          .clamp(0.0, math.max(0.0, stitchH - cropH))
          .toDouble();
      return _ActualMap(
        image: stitched,
        crop: Rect.fromLTWH(cropX, cropY, cropW, cropH),
        minTilePxX: minTx * 256.0,
        minTilePxY: minTy * 256.0,
        zoom: zoom,
      );
    } catch (_) {
      return null;
    }
  }

  Future<ui.Image?> _loadTile(
    int zoom,
    int x,
    int y,
    Directory cacheDir,
  ) async {
    final file = File('${cacheDir.path}/${zoom}_${x}_$y.png');
    try {
      if (await file.exists()) {
        return await _decode(await file.readAsBytes());
      }
    } catch (_) {
      // Fall through to the network fetch.
    }
    try {
      final response = await Dio().get<List<int>>(
        'https://tile.openstreetmap.org/$zoom/$x/$y.png',
        options: Options(
          responseType: ResponseType.bytes,
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
          headers: const {'User-Agent': 'BuddyUpFlutter/1.0 (share card map)'},
        ),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) return null;
      final data = Uint8List.fromList(bytes);
      try {
        await file.writeAsBytes(data, flush: true);
      } catch (_) {
        // Cache is best-effort.
      }
      return await _decode(data);
    } catch (_) {
      return null;
    }
  }

  (int, int) _tileFor(double lat, double lng, int zoom) {
    final px = _worldPixel(lat, lng, zoom);
    final maxTile = (1 << zoom) - 1;
    final tx = (px.dx / 256).floor().clamp(0, maxTile);
    final ty = (px.dy / 256).floor().clamp(0, maxTile);
    return (tx, ty);
  }

  /// Web-Mercator world pixel coordinates for [lat]/[lng] at [zoom]
  /// (256px tiles, matching tile.openstreetmap.org).
  Offset _worldPixel(double lat, double lng, int zoom) {
    final n = math.pow(2, zoom).toDouble();
    final clampedLat = lat.clamp(-85.05112878, 85.05112878);
    final x = (lng + 180) / 360 * n * 256;
    final latRad = clampedLat * math.pi / 180;
    final y =
        (1 - math.log(math.tan(latRad) + 1 / math.cos(latRad)) / math.pi) /
        2 *
        n *
        256;
    return Offset(x, y);
  }

  void _drawActualRoutePanel(
    Canvas canvas,
    List<Offset> route,
    _ActualMap map,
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
      Paint()..color = const Color(0xFF13241A),
    );
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        const Radius.circular(24),
      ),
    );
    canvas.drawImageRect(
      map.image,
      map.crop,
      Rect.fromLTWH(x, y, w, h),
      Paint(),
    );
    canvas.drawRect(
      Rect.fromLTWH(x, y, w, h),
      Paint()..color = Colors.black.withValues(alpha: 0.12),
    );

    final pts = route.map((p) {
      final px = _worldPixel(p.dy, p.dx, map.zoom);
      final sx = px.dx - map.minTilePxX;
      final sy = px.dy - map.minTilePxY;
      return Offset(
        x + (sx - map.crop.left) / map.crop.width * w,
        y + (sy - map.crop.top) / map.crop.height * h,
      );
    }).toList();
    if (pts.length > 1) {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.45)
          ..strokeWidth = 11
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = _green
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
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

    // OSM attribution (required when showing real tiles).
    const attribution = '© OpenStreetMap contributors';
    final attrLabel = _paragraph(
      attribution,
      fontSize: 15,
      color: Colors.white.withValues(alpha: 0.9),
      maxWidth: 340,
    );
    final attrW = attrLabel.width + 16;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + w - attrW - 10, y + h - 34, attrW, 24),
        const Radius.circular(8),
      ),
      Paint()..color = _ink.withValues(alpha: 0.55),
    );
    canvas.drawParagraph(attrLabel, Offset(x + w - attrW - 2, y + h - 29));
    canvas.restore();
  }

  Future<ui.Image?> _loadImageOrFile(String pathOrUrl) async {
    if (pathOrUrl.contains('://')) return _loadImage(pathOrUrl);
    try {
      final file = File(pathOrUrl);
      if (await file.exists()) {
        return await _decode(await file.readAsBytes());
      }
    } catch (_) {
      // Fall through to the network loader.
    }
    return _loadImage(pathOrUrl);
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
