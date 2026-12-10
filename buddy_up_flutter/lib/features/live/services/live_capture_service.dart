import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/media/gallery_saver.dart';
import '../../../data/models/live.dart';

/// Fallback copies land under `<external storage>/BuddyUp Fit/Lives`;
/// the primary copy goes to the system gallery (MediaStore/Photos) album
/// "BuddyUp Fit" via [saveImageFileToGallery]/[saveVideoFileToGallery] so
/// every OEM gallery app surfaces them. Created on demand.
Future<Directory> liveSaveDirectory() async {
  final base =
      await getExternalStorageDirectory() ??
      await getApplicationDocumentsDirectory();
  final dir = Directory('${base.path}/BuddyUp Fit/Lives');
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

String _timestamp() {
  final now = DateTime.now();
  String p(int v) => v.toString().padLeft(2, '0');
  return '${now.year}${p(now.month)}${p(now.day)}-${p(now.hour)}${p(now.minute)}${p(now.second)}';
}

/// Renders a [RepaintBoundary] (the live stage) to a PNG under [dirOverride]
/// (or [liveSaveDirectory]). Returns the written file.
Future<File> saveLiveSnapshot(
  GlobalKey boundaryKey, {
  Directory? dirOverride,
  double pixelRatio = 2.0,
}) async {
  final context = boundaryKey.currentContext;
  if (context == null) {
    throw StateError('Live stage is not on screen yet.');
  }
  final boundary = context.findRenderObject() as RenderRepaintBoundary?;
  if (boundary == null) {
    throw StateError('Live stage is not ready to capture.');
  }
  final image = await boundary.toImage(pixelRatio: pixelRatio);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) throw StateError('Could not encode the snapshot.');
  final dir = dirOverride ?? await liveSaveDirectory();
  final file = File('${dir.path}/live-${_timestamp()}.png');
  await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
  // Surface it in every OEM gallery app (best effort; file copy remains).
  await saveImageFileToGallery(file);
  return file;
}

/// Downloads [url] into the lives folder with progress callbacks.
/// The filename is derived from the URL path (query stripped), falling
/// back to a timestamped MP4 name.
Future<File> downloadLiveFile(
  Dio dio,
  String url, {
  Directory? dirOverride,
  String? filename,
  void Function(int received, int total)? onProgress,
}) async {
  if (url.trim().isEmpty) {
    throw ArgumentError.value(url, 'url', 'Nothing to download yet.');
  }
  final dir = dirOverride ?? await liveSaveDirectory();
  final name = filename ?? _filenameFromUrl(url);
  final target = File('${dir.path}/$name');
  await dio.download(url, target.path, onReceiveProgress: onProgress);
  // Surface the downloaded replay in every OEM gallery app (best effort).
  await saveVideoFileToGallery(target);
  return target;
}

String _filenameFromUrl(String url) {
  final uri = Uri.tryParse(url);
  final last = uri?.pathSegments.isNotEmpty == true
      ? uri!.pathSegments.last
      : '';
  if (last.isNotEmpty && last.contains('.')) return last;
  return 'live-replay-${_timestamp()}.mp4';
}

/// Polls [fetch] every [interval] (default 5s) until the detail carries a
/// watermarked replay URL — at most [maxAttempts] tries (~2 minutes by
/// default). Returns the last fetched live, or null when it never landed.
/// Fetch failures are treated as "not ready yet" and polling continues.
Future<BuddyLive?> pollWatermarkedReplay(
  Future<BuddyLive> Function() fetch, {
  Duration interval = const Duration(seconds: 5),
  int maxAttempts = 24,
  Future<void> Function(Duration)? delay,
}) async {
  final sleep = delay ?? Future.delayed;
  BuddyLive? latest;
  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    if (attempt > 0) await sleep(interval);
    try {
      latest = await fetch();
    } catch (_) {
      continue;
    }
    if (latest.watermarkedReplayUrl.isNotEmpty) return latest;
  }
  return latest;
}
