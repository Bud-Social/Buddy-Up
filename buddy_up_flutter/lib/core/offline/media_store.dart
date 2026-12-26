import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'log_sync.dart';
import 'outbox.dart';

/// Copies picked media into app-owned storage so a queued upload survives
/// the OS clearing the gallery/cache copy.
///
/// Files picked from the gallery live in cache directories the OS may purge
/// at any time. An offline highlight can wait hours for a connection, so the
/// outbox owns a copy under `<documents>/offline_media/` and deletes it only
/// after the server accepts the upload (or the op is dropped for good).
class OfflineMediaStore {
  OfflineMediaStore({Future<Directory> Function()? documentsDirectory})
    : _documentsDirectory =
          documentsDirectory ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _documentsDirectory;
  static const _uuid = Uuid();

  Future<Directory> _dir() async {
    final base = await _documentsDirectory();
    final dir = Directory('${base.path}/offline_media');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Copy [sourcePath] in and return the owned path. The filename keeps the
  /// original name (the server validates by extension), prefixed with a
  /// unique id so two picks of the same photo never collide.
  Future<String> persist(String sourcePath, {String? filename}) async {
    final name = (filename != null && filename.isNotEmpty)
        ? filename
        : sourcePath.replaceAll('\\', '/').split('/').last;
    final safe = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final dir = await _dir();
    final dest = File('${dir.path}/${_uuid.v4()}-$safe');
    if (File(sourcePath).path != dest.path) {
      await File(sourcePath).copy(dest.path);
    }
    return dest.path;
  }

  /// Persist in-memory bytes (composer items that never touched disk).
  Future<String> persistBytes(List<int> bytes, String filename) async {
    final safe = filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final dir = await _dir();
    final dest = File('${dir.path}/${_uuid.v4()}-$safe');
    await dest.writeAsBytes(bytes, flush: true);
    return dest.path;
  }

  /// Best-effort delete; a missing file is already the desired end state.
  Future<void> delete(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Nothing else to do: an orphaned cache copy is harmless.
    }
  }
}

/// Queues one multipart media upload in the shared outbox.
///
/// Used by every highlight surface (routine highlights, day-log media,
/// activity/workout highlights). The file is copied first, then an op with
/// the endpoint's scalar fields plus the owned path is enqueued; the sender
/// turns it into FormData on replay.
class MediaOutboxQueuer {
  MediaOutboxQueuer(this._store, this._media, {LocalMediaLogStore? logStore})
    : _logStore = logStore;

  final OutboxStore _store;
  final OfflineMediaStore _media;
  final LocalMediaLogStore? _logStore;

  /// Persist [filePath] and enqueue the upload. Returns false when there is
  /// no signed-in owner able to own the op.
  Future<bool> queue({
    required String? ownerId,
    required String kind,
    required String path,
    required String filePath,
    String? filename,
    Map<String, dynamic> fields = const {},
    String? clientId,
    String dedupeKey = '',
    String? tempId,
    LogSyncMode mode = LogSyncMode.online,
    String targetType = '',
    String targetId = '',
    String caption = '',
    int? durationMs,
    String capturedAtIso = '',
  }) async {
    if (ownerId == null || ownerId.isEmpty) return false;
    final persisted = await _media.persist(filePath, filename: filename);
    final fieldsWithMode = <String, dynamic>{
      ...fields,
      if (mode == LogSyncMode.hybrid) '_retain': true,
    };
    await _store.add(
      ownerId: ownerId,
      kind: kind,
      method: 'POST',
      path: path,
      body: fieldsWithMode,
      clientId: clientId,
      tempId: tempId,
      dedupeKey: dedupeKey,
      filePath: persisted,
      filename: filename ?? persisted.split('/').last,
    );
    if (mode == LogSyncMode.hybrid &&
        _logStore != null &&
        targetType.isNotEmpty) {
      await _logStore.create(
        ownerId: ownerId,
        targetType: targetType,
        targetId: targetId,
        kind: '${fields['kind'] ?? 'photo'}',
        filePath: persisted,
        filename: filename ?? persisted.split('/').last,
        clientId: clientId ?? '',
        mode: mode,
        caption: caption,
        durationMs: durationMs,
        capturedAtIso: capturedAtIso,
      );
    }
    return true;
  }

  /// Persist a device-only media log (offline mode): owned file copy plus a
  /// local record previews can render from. Never touches the network.
  Future<LocalMediaLog?> saveLocalOnly({
    required String ownerId,
    required String targetType,
    required String targetId,
    required String kind,
    required String filePath,
    required String clientId,
    String? filename,
    String caption = '',
    int? durationMs,
    String capturedAtIso = '',
    Map<String, dynamic> extra = const {},
    LogSyncMode mode = LogSyncMode.offline,
  }) async {
    final store = _logStore;
    if (store == null) return null;
    final persisted = await _media.persist(filePath, filename: filename);
    return store.create(
      ownerId: ownerId,
      targetType: targetType,
      targetId: targetId,
      kind: kind,
      filePath: persisted,
      filename: filename ?? persisted.split('/').last,
      clientId: clientId,
      mode: mode,
      caption: caption,
      durationMs: durationMs,
      capturedAtIso: capturedAtIso,
      extra: extra,
    );
  }
}
