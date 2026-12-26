import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// True for an id that only exists on this device until the outbox syncs it.
bool isPendingClientId(String id) => id.startsWith('client:');

/// One durable mutation waiting for the network.
///
/// The outbox is deliberately transport-agnostic: an op is a method, a path
/// and a JSON body, which is exactly what the API client needs to replay it.
/// Feature providers enqueue ops and apply the same change locally so the UI
/// stays usable while the device is offline.
class OutboxOp {
  const OutboxOp({
    required this.id,
    required this.ownerId,
    required this.kind,
    required this.method,
    required this.path,
    this.body = const <String, dynamic>{},
    this.clientId,
    this.tempId,
    this.dedupeKey = '',
    this.filePath,
    this.filename,
    this.filePaths = const <String>[],
    this.createdAtMs = 0,
    this.attempts = 0,
    this.lastError = '',
  });

  /// Local op id (never sent to the server).
  final String id;

  /// Account that created the op. A queued write is only ever replayed for
  /// the same user, even if someone else signs in on this device.
  final String ownerId;

  /// Dotted verb such as `routine.checkin` (diagnostics + collapse rules).
  final String kind;

  final String method;
  final String path;
  final Map<String, dynamic> body;

  /// Idempotency key sent with the request when the endpoint accepts one.
  final String? clientId;

  /// Local placeholder id this op creates, resolved to the server id after
  /// the op succeeds so later ops can reference it.
  final String? tempId;

  /// Ops sharing a non-empty key replace each other (e.g. one check-in per
  /// routine per day).
  final String dedupeKey;

  /// App-owned copy of the file to upload (media ops only). The sync layer
  /// turns [body] + this file into multipart form data and deletes the file
  /// once the server accepts it.
  final String? filePath;
  final String? filename;

  /// Extra files for multi-file ops (a post's media). [filePath] is the
  /// first/only file for single-file ops; the sync layer sends every path
  /// in [filePaths] (plus [filePath] when set) under one form field.
  final List<String> filePaths;

  final int createdAtMs;
  final int attempts;
  final String lastError;

  OutboxOp copyWith({
    Map<String, dynamic>? body,
    int? attempts,
    String? lastError,
    String? path,
  }) {
    return OutboxOp(
      id: id,
      ownerId: ownerId,
      kind: kind,
      method: method,
      path: path ?? this.path,
      body: body ?? this.body,
      clientId: clientId,
      tempId: tempId,
      dedupeKey: dedupeKey,
      filePath: filePath,
      filename: filename,
      filePaths: filePaths,
      createdAtMs: createdAtMs,
      attempts: attempts ?? this.attempts,
      lastError: lastError ?? this.lastError,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'owner_id': ownerId,
    'kind': kind,
    'method': method,
    'path': path,
    'body': body,
    'client_id': clientId,
    'temp_id': tempId,
    'dedupe_key': dedupeKey,
    'file_path': filePath,
    'filename': filename,
    'created_at': createdAtMs,
    'attempts': attempts,
    'last_error': lastError,
  };

  factory OutboxOp.fromJson(Map<String, dynamic> json) => OutboxOp(
    id: json['id'] as String? ?? '',
    ownerId: json['owner_id'] as String? ?? '',
    kind: json['kind'] as String? ?? '',
    method: json['method'] as String? ?? 'POST',
    path: json['path'] as String? ?? '',
    body: Map<String, dynamic>.from(json['body'] as Map? ?? const {}),
    clientId: json['client_id'] as String?,
    tempId: json['temp_id'] as String?,
    dedupeKey: json['dedupe_key'] as String? ?? '',
    filePath: json['file_path'] as String?,
    filename: json['filename'] as String?,
    filePaths: [
      if (json['file_paths'] is List)
        for (final path in json['file_paths'] as List) '$path',
    ],
    createdAtMs: (json['created_at'] as num?)?.toInt() ?? 0,
    attempts: (json['attempts'] as num?)?.toInt() ?? 0,
    lastError: json['last_error'] as String? ?? '',
  );
}

/// Durable, account-scoped FIFO outbox stored in SharedPreferences.
///
/// JSON payloads are small (a routine, a check-in, a day log), so prefs are
/// enough; media ops reference an owned file copy (see OfflineMediaStore)
/// instead of embedding bytes. Corrupt storage is treated as empty rather
/// than bricking the feature, matching the activity queue.
class OutboxStore {
  OutboxStore({
    this.prefsKey = 'offline.outbox.v1',
    this.idMapKey = 'offline.idmap.v1',
  });

  final String prefsKey;
  final String idMapKey;
  static const _uuid = Uuid();

  Future<List<OutboxOp>> all() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(prefsKey);
    if (raw == null || raw.isEmpty) return <OutboxOp>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <OutboxOp>[];
      return [
        for (final entry in decoded)
          if (entry is Map) OutboxOp.fromJson(Map<String, dynamic>.from(entry)),
      ];
    } catch (_) {
      return <OutboxOp>[];
    }
  }

  Future<List<OutboxOp>> pending(String ownerId) async {
    // Insertion order is FIFO order: ops are appended, and a merged update
    // keeps the create's position. Sorting by timestamp would be unstable
    // for ops queued in the same millisecond and could replay a check-in
    // before the create it depends on.
    return (await all()).where((op) => op.ownerId == ownerId).toList();
  }

  Future<void> _writeAll(List<OutboxOp> items) async {
    final prefs = await SharedPreferences.getInstance();
    if (items.isEmpty) {
      await prefs.remove(prefsKey);
    } else {
      await prefs.setString(
        prefsKey,
        jsonEncode([for (final item in items) item.toJson()]),
      );
    }
  }

  /// Add an op, applying the small set of collapse rules that keep the queue
  /// honest:
  /// - an update to an entity whose create is still queued merges into it;
  /// - a delete of an entity whose create is still queued drops both;
  /// - ops with the same [dedupeKey] replace each other.
  Future<OutboxOp> add({
    required String ownerId,
    required String kind,
    required String method,
    required String path,
    Map<String, dynamic> body = const {},
    String? clientId,
    String? tempId,
    String dedupeKey = '',
    String? filePath,
    String? filename,
    List<String> filePaths = const <String>[],
  }) async {
    final items = await all();

    if (tempId != null) {
      final createIndex = items.indexWhere(
        (op) =>
            op.ownerId == ownerId &&
            op.tempId == tempId &&
            op.kind.endsWith('.create'),
      );
      if (createIndex >= 0 && kind.endsWith('.update')) {
        final create = items[createIndex];
        items[createIndex] = create.copyWith(body: {...create.body, ...body});
        await _writeAll(items);
        return items[createIndex];
      }
      if (createIndex >= 0 && kind.endsWith('.delete')) {
        items.removeAt(createIndex);
        items.removeWhere((op) => op.ownerId == ownerId && op.tempId == tempId);
        await _writeAll(items);
        return OutboxOp(
          id: _uuid.v4(),
          ownerId: ownerId,
          kind: kind,
          method: method,
          path: path,
          tempId: tempId,
        );
      }
    }

    if (dedupeKey.isNotEmpty) {
      items.removeWhere(
        (op) => op.ownerId == ownerId && op.dedupeKey == dedupeKey,
      );
    }

    final op = OutboxOp(
      id: _uuid.v4(),
      ownerId: ownerId,
      kind: kind,
      method: method,
      path: path,
      body: body,
      clientId: clientId,
      tempId: tempId,
      dedupeKey: dedupeKey,
      filePath: filePath,
      filename: filename,
      filePaths: filePaths,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    items.add(op);
    await _writeAll(items);
    return op;
  }

  Future<void> remove(String id) async {
    final items = await all()
      ..removeWhere((op) => op.id == id);
    await _writeAll(items);
  }

  Future<void> markFailed(OutboxOp op, String error) async {
    final items = await all();
    final index = items.indexWhere((item) => item.id == op.id);
    if (index < 0) return;
    items[index] = items[index].copyWith(
      attempts: items[index].attempts + 1,
      lastError: error.length > 300 ? error.substring(0, 300) : error,
    );
    await _writeAll(items);
  }

  /// Local placeholder id -> server id, for ops queued behind a create.
  Future<Map<String, String>> idMap() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(idMapKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return {
          for (final entry in decoded.entries)
            if (entry.value is String) '${entry.key}': entry.value as String,
        };
      }
    } catch (_) {}
    return {};
  }

  Future<void> mapId(String tempId, String serverId) async {
    final map = await idMap();
    map[tempId] = serverId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(idMapKey, jsonEncode(map));
  }

  /// Drops mappings no queued op could still reference (keeps storage bounded).
  Future<void> pruneIdMap() async {
    final map = await idMap();
    if (map.isEmpty) return;
    final items = await all();
    final text = items
        .map((op) => '${op.path} ${jsonEncode(op.body)}')
        .join('\n');
    final next = {
      for (final entry in map.entries)
        if (text.contains(entry.key)) entry.key: entry.value,
    };
    if (next.length == map.length) return;
    final prefs = await SharedPreferences.getInstance();
    if (next.isEmpty) {
      await prefs.remove(idMapKey);
    } else {
      await prefs.setString(idMapKey, jsonEncode(next));
    }
  }
}
