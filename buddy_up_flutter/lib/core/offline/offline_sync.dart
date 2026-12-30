import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'log_sync.dart';
import 'media_store.dart';
import 'outbox.dart';

/// Outcome of one replay pass.
class FlushReport {
  const FlushReport({
    required this.synced,
    required this.failed,
    required this.remaining,
  });

  final int synced;
  final int failed;
  final int remaining;

  static const empty = FlushReport(synced: 0, failed: 0, remaining: 0);
}

/// Sends one op to the API. Injected so the replay logic is testable without
/// a network stack; the app wires it to the shared Dio client.
typedef OutboxSender =
    Future<dynamic> Function(
      String method,
      String path,
      Map<String, dynamic> body,
    );

/// Errors worth retrying: never reached a server, server unavailable,
/// rate-limited, or auth temporarily unavailable. A payload rejection
/// (4xx other than those) is dropped so the queue cannot wedge forever.
bool isRetryableOutboxError(Object error) {
  if (error is DioException) {
    final status = error.response?.statusCode;
    if (status == null) return true;
    if (status >= 500) return true;
    return status == 401 || status == 403 || status == 408 || status == 429;
  }
  return true;
}

/// Replays the outbox oldest-first, in order, one account at a time.
///
/// Ordering matters: an update queued after a create must not run before it.
/// The pass stops at the first retryable error (the connection is probably
/// gone, so later ops would fail too) and resumes from the same op next time.
class OfflineSyncService {
  OfflineSyncService(
    this._store,
    this._send, {
    OfflineMediaStore? media,
    LocalMediaLogStore? logStore,
  }) : _media = media ?? OfflineMediaStore(),
       _logStore = logStore ?? LocalMediaLogStore();

  final OutboxStore _store;
  final OutboxSender _send;
  final OfflineMediaStore _media;
  final LocalMediaLogStore _logStore;

  /// Pending ops for the account last read by [refreshCount].
  final ValueNotifier<int> pendingCount = ValueNotifier<int>(0);

  /// Increments when a pass actually uploaded something, so listeners can
  /// reload the affected lists.
  final ValueNotifier<int> syncedTotal = ValueNotifier<int>(0);

  /// True while a replay pass is running.
  final ValueNotifier<bool> syncing = ValueNotifier<bool>(false);

  Future<FlushReport>? _inFlight;

  Future<int> refreshCount(String? ownerId) async {
    final count = ownerId == null ? 0 : (await _store.pending(ownerId)).length;
    pendingCount.value = count;
    return count;
  }

  Future<FlushReport> flush(String? ownerId) {
    if (ownerId == null) return Future.value(FlushReport.empty);
    final running = _inFlight;
    if (running != null) return running;
    final future = _run(ownerId);
    _inFlight = future;
    return future.whenComplete(() => _inFlight = null);
  }

  Future<FlushReport> _run(String ownerId) async {
    syncing.value = true;
    try {
      var idMap = await _store.idMap();
      final ops = await _store.pending(ownerId);
      var synced = 0;
      var failed = 0;

    for (final op in ops) {
      try {
        // Media ops carry their file reference in the body the sender gets;
        // the production sender turns it into multipart form data.
        final allPaths = [
          if (op.filePath != null) op.filePath!,
          ...op.filePaths,
        ];
        final resolvedBody = <String, dynamic>{
          ..._resolveBody(op.body, idMap),
          if (allPaths.isNotEmpty) '_file_paths': allPaths,
          if (op.filePath != null) '_file_name': op.filename,
        };
        final response = await _send(
          op.method,
          _resolveText(op.path, idMap),
          resolvedBody,
        );
        if (op.tempId != null) {
          final serverId = _extractId(response);
          if (serverId != null) {
            await _store.mapId(op.tempId!, serverId);
            // Later ops in this same pass already reference the placeholder.
            idMap = {...idMap, op.tempId!: serverId};
          }
        }
        await _store.remove(op.id);
        if (op.body['_retain'] == true) {
          // Hybrid: keep the local copy; link the record to its server row.
          final serverId = _extractId(response);
          if (serverId != null && op.clientId != null) {
            await _logStore.markSynced(op.clientId!, serverId);
          }
        } else {
          await _deleteOpFiles(op);
        }
        synced += 1;
      } catch (error) {
        if (isRetryableOutboxError(error)) {
          await _store.markFailed(op, '$error');
          break;
        }
        await _store.remove(op.id);
        await _deleteOpFiles(op);
        failed += 1;
      }
    }

      await _store.pruneIdMap();
      final remaining = await refreshCount(ownerId);
      if (synced > 0) syncedTotal.value += synced;
      return FlushReport(synced: synced, failed: failed, remaining: remaining);
    } finally {
      syncing.value = false;
    }
  }

  Future<void> _deleteOpFiles(OutboxOp op) async {
    await _media.delete(op.filePath);
    for (final path in op.filePaths) {
      await _media.delete(path);
    }
  }

  static String _resolveText(String value, Map<String, String> idMap) {
    var resolved = value;
    for (final entry in idMap.entries) {
      resolved = resolved.replaceAll(entry.key, entry.value);
    }
    return resolved;
  }

  static Map<String, dynamic> _resolveBody(
    Map<String, dynamic> body,
    Map<String, String> idMap,
  ) {
    if (idMap.isEmpty) return body;
    final text = _resolveText(jsonEncode(body), idMap);
    try {
      final decoded = jsonDecode(text);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : body;
    } catch (_) {
      return body;
    }
  }

  /// The server id of a created row, from any of the shapes the API returns:
  /// the standard envelope, a bare row map, or a Dio response.
  static String? _extractId(dynamic response) {
    dynamic data = response;
    if (data is Response) data = data.data;
    if (data is Map && data['data'] != null) data = data['data'];
    if (data is Map && data['id'] != null) return '${data['id']}';
    // Upload endpoints answer with a url instead of an id; a chained op
    // (e.g. a queued media message) references the upload by placeholder.
    if (data is Map && data['url'] != null) return '${data['url']}';
    return null;
  }
}
