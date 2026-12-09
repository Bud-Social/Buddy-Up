import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/upload/cloudinary_uploader.dart';
import '../providers/analytics_provider.dart';

/// Chart cards for the analytics tabs.
///
/// All colours come from [ColorScheme] tokens (plus a small derived
/// palette for donut slices) and every chart animates in with a
/// [TweenAnimationBuilder]. Empty data renders an empty state instead
/// of a broken chart.
///
/// Downloads: a card's share button captures its [RepaintBoundary] to
/// PNG and opens [showChartShareSheet] — post to BuddyUp Fit (Cloudinary
/// upload + draft publish), share externally, save via the system sheet,
/// or copy the summary text.
class ChartSlice {
  final String label;
  final double value;

  const ChartSlice({required this.label, required this.value});
}

/// Card wrapper: title/subtitle header, optional trailing share button,
/// padded body. Pass [boundaryKey] (the key of a RepaintBoundary the
/// caller wraps around this card — or let the card create one around
/// itself when [wrapBoundary] is true) to enable PNG capture, or an
/// [onShare] callback for a custom trailing action.
class ChartSectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget child;
  final GlobalKey? boundaryKey;
  final String? shareText;
  final VoidCallback? onShare;
  final Widget? trailing;
  final bool wrapBoundary;

  const ChartSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.icon,
    this.boundaryKey,
    this.shareText,
    this.onShare,
    this.trailing,
    this.wrapBoundary = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final showShare = onShare != null || boundaryKey != null || wrapBoundary;
    final card = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: cs.primary),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: cs.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          color: cs.onSurface.withValues(alpha: 0.6),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              ?trailing,
              if (showShare)
                IconButton(
                  icon: const Icon(LucideIcons.share2, size: 18),
                  tooltip: 'Share chart',
                  color: cs.onSurfaceVariant,
                  onPressed:
                      onShare ??
                      (boundaryKey == null
                          ? null
                          : () => showChartShareSheet(
                              context,
                              boundaryKey: boundaryKey!,
                              title: title,
                              text: shareText ?? title,
                            )),
                ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
    if (wrapBoundary) {
      return RepaintBoundary(key: boundaryKey, child: card);
    }
    return card;
  }
}

/// Alias kept for callers that think in "section cards": same contract
/// as [ChartSectionCard], including the optional trailing share.
class SectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget child;
  final GlobalKey? boundaryKey;
  final String? shareText;
  final VoidCallback? onShare;
  final Widget? trailing;
  final bool wrapBoundary;

  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.icon,
    this.boundaryKey,
    this.shareText,
    this.onShare,
    this.trailing,
    this.wrapBoundary = false,
  });

  @override
  Widget build(BuildContext context) => ChartSectionCard(
    title: title,
    subtitle: subtitle,
    icon: icon,
    boundaryKey: boundaryKey,
    shareText: shareText,
    onShare: onShare,
    trailing: trailing,
    wrapBoundary: wrapBoundary,
    child: child,
  );
}

Widget _emptyChart(BuildContext context, String message) {
  final cs = Theme.of(context).colorScheme;
  return Container(
    height: 120,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      message,
      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
      textAlign: TextAlign.center,
    ),
  );
}

/// Line/area chart with dots and min/max labels. [values] are the
/// points left→right; [labels] (optional) annotate the extremes row.
class AnalyticsLineCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<double> values;
  final List<String> labels;
  final String unit;
  final String Function(double)? valueFormatter;
  final GlobalKey? boundaryKey;
  final String? shareText;
  final Color? color;

  const AnalyticsLineCard({
    super.key,
    required this.title,
    required this.values,
    this.subtitle,
    this.labels = const [],
    this.unit = '',
    this.valueFormatter,
    this.boundaryKey,
    this.shareText,
    this.color,
  });

  String _fmt(double v) =>
      valueFormatter?.call(v) ??
      (unit.isEmpty ? v.toStringAsFixed(0) : '${v.toStringAsFixed(0)} $unit');

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lineColor = color ?? cs.primary;
    if (values.isEmpty) {
      return ChartSectionCard(
        title: title,
        subtitle: subtitle,
        boundaryKey: boundaryKey,
        shareText: shareText,
        child: _emptyChart(context, 'No data for this period yet.'),
      );
    }
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    return ChartSectionCard(
      title: title,
      subtitle: subtitle,
      boundaryKey: boundaryKey,
      shareText: shareText ?? '$title: ${_fmt(values.last)}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'min ${_fmt(minV)}',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
              ),
              const Spacer(),
              Text(
                _fmt(values.last),
                style: TextStyle(
                  color: cs.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                'max ${_fmt(maxV)}',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOut,
            builder: (context, progress, _) => SizedBox(
              height: 140,
              width: double.infinity,
              child: CustomPaint(
                painter: _LinePainter(
                  values: values,
                  color: lineColor,
                  progress: progress,
                ),
              ),
            ),
          ),
          if (labels.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  labels.first,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                ),
                const Spacer(),
                Text(
                  labels.last,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<double> values;
  final Color color;
  final double progress;

  _LinePainter({
    required this.values,
    required this.color,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final range = (maxV - minV).abs() < 0.0001 ? 1.0 : (maxV - minV);
    const padX = 6.0;
    const padY = 8.0;
    Offset pointAt(int i) {
      final x = values.length == 1
          ? size.width / 2
          : padX + (size.width - padX * 2) * i / (values.length - 1);
      final t = (values[i] - minV) / range;
      // Grow from the baseline as progress advances.
      final yBase = size.height - padY;
      final y = yBase - t * (size.height - padY * 2) * progress;
      return Offset(x, y);
    }

    if (values.length == 1) {
      canvas.drawCircle(pointAt(0), 4, Paint()..color = color);
      return;
    }
    final points = [for (var i = 0; i < values.length; i++) pointAt(i)];
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    final area = Path.from(line)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..color = color.withValues(alpha: 0.18)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final dotPaint = Paint()..color = color;
    for (final p in points) {
      canvas.drawCircle(p, 3.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.values != values || old.progress != progress || old.color != color;
}

/// Bucket bars. Tapping a bar selects it and shows its label + value
/// above the chart (selected-index state).
class AnalyticsBarCard extends StatefulWidget {
  final String title;
  final String? subtitle;
  final List<double> values;
  final List<String> labels;
  final String unit;
  final String Function(double)? valueFormatter;
  final GlobalKey? boundaryKey;
  final String? shareText;
  final Color? color;

  const AnalyticsBarCard({
    super.key,
    required this.title,
    required this.values,
    this.subtitle,
    this.labels = const [],
    this.unit = '',
    this.valueFormatter,
    this.boundaryKey,
    this.shareText,
    this.color,
  });

  @override
  State<AnalyticsBarCard> createState() => _AnalyticsBarCardState();
}

class _AnalyticsBarCardState extends State<AnalyticsBarCard> {
  int? _selected;

  String _fmt(double v) =>
      widget.valueFormatter?.call(v) ??
      (widget.unit.isEmpty
          ? v.toStringAsFixed(0)
          : '${v.toStringAsFixed(0)} ${widget.unit}');

  String _labelFor(int i) =>
      i < widget.labels.length && widget.labels[i].isNotEmpty
      ? widget.labels[i]
      : 'Bucket ${i + 1}';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final barColor = widget.color ?? cs.primary;
    if (widget.values.isEmpty) {
      return ChartSectionCard(
        title: widget.title,
        subtitle: widget.subtitle,
        boundaryKey: widget.boundaryKey,
        shareText: widget.shareText,
        child: _emptyChart(context, 'No data for this period yet.'),
      );
    }
    final maxV = widget.values.reduce(math.max);
    final selected = _selected;
    return ChartSectionCard(
      title: widget.title,
      subtitle: widget.subtitle,
      boundaryKey: widget.boundaryKey,
      shareText:
          widget.shareText ??
          '${widget.title}: ${_fmt(widget.values.reduce((a, b) => a + b))} total',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 20,
            child: selected != null && selected < widget.values.length
                ? Text(
                    '${_labelFor(selected)} · ${_fmt(widget.values[selected])}',
                    style: TextStyle(
                      color: cs.onSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : Text(
                    'Tap a bar for details',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                  ),
          ),
          const SizedBox(height: 4),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOut,
            builder: (context, progress, _) => SizedBox(
              height: 140,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < widget.values.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(
                          () => _selected = _selected == i ? null : i,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: SizedBox(
                            height: 140,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                height: maxV <= 0
                                    ? 4
                                    : 4 +
                                          (widget.values[i] / maxV) *
                                              124 *
                                              progress,
                                decoration: BoxDecoration(
                                  color: _selected == i
                                      ? barColor
                                      : barColor.withValues(alpha: 0.55),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(6),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (widget.labels.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  widget.labels.first,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                ),
                const Spacer(),
                Text(
                  widget.labels.last,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Donut of category shares with a legend (label · % · value).
class AnalyticsDonutCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<ChartSlice> slices;
  final String Function(double)? valueFormatter;
  final GlobalKey? boundaryKey;
  final String? shareText;

  const AnalyticsDonutCard({
    super.key,
    required this.title,
    required this.slices,
    this.subtitle,
    this.valueFormatter,
    this.boundaryKey,
    this.shareText,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final usable = slices.where((s) => s.value > 0).toList();
    if (usable.isEmpty) {
      return ChartSectionCard(
        title: title,
        subtitle: subtitle,
        boundaryKey: boundaryKey,
        shareText: shareText,
        child: _emptyChart(context, 'No data for this period yet.'),
      );
    }
    final total = usable.fold<double>(0, (a, s) => a + s.value);
    final colors = <Color>[
      cs.primary,
      cs.tertiary,
      cs.secondary,
      cs.error,
      cs.primary.withValues(alpha: 0.6),
      cs.tertiary.withValues(alpha: 0.6),
    ];
    String fmt(double v) => valueFormatter?.call(v) ?? v.toStringAsFixed(0);
    return ChartSectionCard(
      title: title,
      subtitle: subtitle,
      boundaryKey: boundaryKey,
      shareText:
          shareText ??
          '$title: ${usable.map((s) => '${s.label} ${fmt(s.value)}').join(' · ')}',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOut,
            builder: (context, progress, _) => SizedBox(
              width: 120,
              height: 120,
              child: CustomPaint(
                painter: _DonutPainter(
                  slices: usable,
                  colors: colors,
                  progress: progress,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < usable.length; i++) ...[
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: colors[i % colors.length],
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          usable[i].label,
                          style: TextStyle(
                            color: cs.onSurface,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        total > 0
                            ? '${(usable[i].value / total * 100).toStringAsFixed(0)}% · ${fmt(usable[i].value)}'
                            : fmt(usable[i].value),
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  if (i < usable.length - 1) const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<ChartSlice> slices;
  final List<Color> colors;
  final double progress;

  _DonutPainter({
    required this.slices,
    required this.colors,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold<double>(0, (a, s) => a + s.value);
    if (total <= 0) return;
    final rect = Offset.zero & size;
    final stroke = size.shortestSide * 0.22;
    var start = -math.pi / 2;
    for (var i = 0; i < slices.length; i++) {
      final sweep = (slices[i].value / total) * 2 * math.pi * progress;
      canvas.drawArc(
        rect.deflate(stroke / 2),
        start,
        sweep,
        false,
        Paint()
          ..color = colors[i % colors.length]
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.butt,
      );
      start += (slices[i].value / total) * 2 * math.pi;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.progress != progress || old.slices != slices;
}

/// Captures the boundary behind [key] to PNG bytes (2x), or null when
/// the boundary is not laid out / has no context.
Future<Uint8List?> captureRepaintBoundary(GlobalKey key) async {
  final ctx = key.currentContext;
  if (ctx == null) return null;
  final boundary = ctx.findRenderObject() as RenderRepaintBoundary?;
  if (boundary == null || boundary.debugNeedsPaint) return null;
  final image = await boundary.toImage(pixelRatio: 2);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  return byteData?.buffer.asUint8List();
}

/// Chart-share sheet: post the captured PNG to BuddyUp Fit, share it
/// externally, save via the system share sheet, or copy the summary text.
Future<void> showChartShareSheet(
  BuildContext context, {
  required GlobalKey boundaryKey,
  required String title,
  String text = '',
  Rect? sharePositionOrigin,
}) async {
  Future<File?> captureToFile() async {
    final bytes = await captureRepaintBoundary(boundaryKey);
    if (bytes == null) return null;
    final dir = await getTemporaryDirectory();
    final safe = title.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
    final file = File('${dir.path}/buddyup_$safe.png');
    await file.writeAsBytes(bytes);
    return file;
  }

  await showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(LucideIcons.send),
            title: const Text('Post to BuddyUp Fit'),
            subtitle: const Text('Publish this chart image to your feed'),
            onTap: () async {
              Navigator.pop(sheetContext);
              await _postChartToBuddyUp(
                context,
                captureToFile: captureToFile,
                title: title,
                text: text,
              );
            },
          ),
          ListTile(
            leading: const Icon(LucideIcons.share2),
            title: const Text('Share externally'),
            subtitle: const Text('Send the chart image to another app'),
            onTap: () async {
              Navigator.pop(sheetContext);
              final file = await captureToFile();
              if (!context.mounted) return;
              try {
                await SharePlus.instance.share(
                  ShareParams(
                    subject: title,
                    text: text,
                    files: file == null ? null : [XFile(file.path)],
                    sharePositionOrigin: sharePositionOrigin,
                  ),
                );
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not capture that chart to share.'),
                    ),
                  );
                }
              }
            },
          ),
          ListTile(
            leading: const Icon(LucideIcons.download),
            title: const Text('Save image'),
            subtitle: const Text(
              'Uses the system sheet — save to Files/Photos from there',
            ),
            onTap: () async {
              Navigator.pop(sheetContext);
              final file = await captureToFile();
              if (!context.mounted || file == null) return;
              try {
                await SharePlus.instance.share(
                  ShareParams(
                    subject: title,
                    files: [XFile(file.path)],
                    sharePositionOrigin: sharePositionOrigin,
                  ),
                );
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not save that chart image.'),
                    ),
                  );
                }
              }
            },
          ),
          ListTile(
            leading: const Icon(LucideIcons.copy),
            title: const Text('Copy summary text'),
            onTap: () async {
              Navigator.pop(sheetContext);
              await Clipboard.setData(ClipboardData(text: text));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Summary copied.')),
                );
              }
            },
          ),
        ],
      ),
    ),
  );
}

/// Uploads the captured chart PNG (Cloudinary direct) and publishes it as
/// a BuddyUp photo post via a feed draft + the share-publish endpoint.
Future<void> _postChartToBuddyUp(
  BuildContext context, {
  required Future<File?> Function() captureToFile,
  required String title,
  required String text,
}) async {
  void snack(String message) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  try {
    final file = await captureToFile();
    if (file == null) {
      snack('Could not capture that chart to post.');
      return;
    }
    if (!context.mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final dio = container.read(apiClientProvider12).dio;
    final uploader = CloudinaryUploader(dio);
    final filename = file.path.split('/').last;
    final sign = await uploader.sign(resourceType: 'image', filename: filename);
    if (sign == null) {
      snack('Posting is unavailable right now — try Share externally.');
      return;
    }
    final uploaded = await uploader.upload(file: file, sign: sign);
    final draftRes = await dio.post(
      '/feed/drafts/',
      data: {
        'post_type': 'photo',
        'body': text,
        'visibility': 'public',
        'media_urls': [uploaded.url],
      },
    );
    final draftData = draftRes.data is Map ? draftRes.data['data'] : null;
    final draftId = draftData is Map ? draftData['id']?.toString() : null;
    if (draftId == null || draftId.isEmpty) {
      snack('Could not prepare that chart post.');
      return;
    }
    await dio.post(
      '/analytics/share/draft/$draftId/publish/',
      data: {
        'body': text,
        'visibility': 'public',
        'media_urls': [uploaded.url],
      },
    );
    snack('Posted to BuddyUp Fit.');
  } catch (_) {
    snack('Could not post that chart. Try Share externally instead.');
  }
}
