import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// How a log (routine log, highlight, note, media message) is kept:
///
/// - [online]: upload now, or queue and upload when connectivity returns;
///   the local copy is removed after the server accepts it.
/// - [offline]: never upload. The entry lives only on this device, with
///   preview/playback from the local file.
/// - [hybrid]: upload/queue like [online], but retain the local copy and a
///   local log record afterwards, so it stays reviewable offline forever.
///
/// The global default is a preference; capture surfaces may override it per
/// item. Hybrid retention and per-item overrides are the premium-packaged
/// part of the feature (see [logSyncPremiumEnabled]).
enum LogSyncMode {
  online,
  offline,
  hybrid;

  static LogSyncMode fromKey(String? key) => switch (key) {
    'offline' => LogSyncMode.offline,
    'hybrid' => LogSyncMode.hybrid,
    _ => LogSyncMode.online,
  };

  String get key => name;
}

/// Packaging hook for the premium log-sync features (hybrid retention and
/// per-item mode choices). There is no user-premium entitlement in the
/// product yet, so this is open to everyone for now; flip the default when
/// billing lands and callers already gate through here.
const bool logSyncPremiumEnabled = true;

const String _modeKey = 'logs.sync_mode';
const String _legacyKeepLocalKey = 'notes.keep_local';

/// The user's default log sync mode. Falls back to the older boolean
/// keep-notes-locally preference for existing installs.
Future<LogSyncMode> logSyncMode() async {
  final prefs = await SharedPreferences.getInstance();
  final stored = prefs.getString(_modeKey);
  if (stored != null) return LogSyncMode.fromKey(stored);
  if (prefs.getBool(_legacyKeepLocalKey) == true) return LogSyncMode.offline;
  return LogSyncMode.online;
}

Future<void> setLogSyncMode(LogSyncMode mode) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_modeKey, mode.key);
  // Keep the legacy boolean in step for notes-specific readers.
  await prefs.setBool(_legacyKeepLocalKey, mode == LogSyncMode.offline);
}

/// Resolve the effective mode for one item: the per-item choice when the
/// surface offered one and premium allows it, else the global default
/// (with hybrid downgraded to online when premium is off).
Future<LogSyncMode> resolveLogSyncMode({LogSyncMode? perItem}) async {
  final global = await logSyncMode();
  var effective = perItem ?? global;
  if (!logSyncPremiumEnabled && effective == LogSyncMode.hybrid) {
    effective = LogSyncMode.online;
  }
  return effective;
}

/// One media log kept on this device (offline-only, or the retained copy of
/// a hybrid upload). Metadata lives in prefs; bytes live in the media store.
class LocalMediaLog {
  const LocalMediaLog({
    required this.id,
    required this.ownerId,
    required this.targetType,
    required this.targetId,
    required this.kind,
    required this.filePath,
    required this.filename,
    required this.clientId,
    required this.mode,
    this.caption = '',
    this.durationMs,
    this.capturedAtIso = '',
    this.createdAtMs = 0,
    this.serverId = '',
    this.extra = const <String, dynamic>{},
  });

  /// Local record id.
  final String id;
  final String ownerId;

  /// `routine_highlight` | `activity_highlight` | `workout_highlight` |
  /// `daylog_media` | `chat_message`
  final String targetType;

  /// Routine/activity/workout/day-log/conversation id (may be a
  /// `client:<source_event_id>` placeholder for queued parents).
  final String targetId;
  final String kind;
  final String filePath;
  final String filename;

  /// Idempotency key shared with the server upload.
  final String clientId;
  final LogSyncMode mode;
  final String caption;
  final int? durationMs;
  final String capturedAtIso;
  final int createdAtMs;

  /// Server id once known (hybrid records): lets list merges dedupe.
  final String serverId;

  /// Surface-specific extras (chat body/reply metadata, etc.).
  final Map<String, dynamic> extra;

  LocalMediaLog copyWith({String? serverId}) => LocalMediaLog(
    id: id,
    ownerId: ownerId,
    targetType: targetType,
    targetId: targetId,
    kind: kind,
    filePath: filePath,
    filename: filename,
    clientId: clientId,
    mode: mode,
    caption: caption,
    durationMs: durationMs,
    capturedAtIso: capturedAtIso,
    createdAtMs: createdAtMs,
    serverId: serverId ?? this.serverId,
    extra: extra,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'owner_id': ownerId,
    'target_type': targetType,
    'target_id': targetId,
    'kind': kind,
    'file_path': filePath,
    'filename': filename,
    'client_id': clientId,
    'mode': mode.key,
    'caption': caption,
    'duration_ms': durationMs,
    'captured_at': capturedAtIso,
    'created_at': createdAtMs,
    'server_id': serverId,
    'extra': extra,
  };

  factory LocalMediaLog.fromJson(Map<String, dynamic> json) => LocalMediaLog(
    id: json['id'] as String? ?? '',
    ownerId: json['owner_id'] as String? ?? '',
    targetType: json['target_type'] as String? ?? '',
    targetId: json['target_id'] as String? ?? '',
    kind: json['kind'] as String? ?? 'photo',
    filePath: json['file_path'] as String? ?? '',
    filename: json['filename'] as String? ?? '',
    clientId: json['client_id'] as String? ?? '',
    mode: LogSyncMode.fromKey(json['mode'] as String?),
    caption: json['caption'] as String? ?? '',
    durationMs: (json['duration_ms'] as num?)?.toInt(),
    capturedAtIso: json['captured_at'] as String? ?? '',
    createdAtMs: (json['created_at'] as num?)?.toInt() ?? 0,
    serverId: json['server_id'] as String? ?? '',
    extra: Map<String, dynamic>.from(json['extra'] as Map? ?? const {}),
  );
}

/// Durable, account-scoped store of on-device media logs.
class LocalMediaLogStore {
  static const _key = 'logs.local_media.v1';
  static const _uuid = Uuid();

  Future<List<LocalMediaLog>> _readAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return <LocalMediaLog>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <LocalMediaLog>[];
      return [
        for (final entry in decoded)
          if (entry is Map)
            LocalMediaLog.fromJson(Map<String, dynamic>.from(entry)),
      ];
    } catch (_) {
      return <LocalMediaLog>[];
    }
  }

  Future<void> _writeAll(List<LocalMediaLog> items) async {
    final prefs = await SharedPreferences.getInstance();
    if (items.isEmpty) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(
        _key,
        jsonEncode([for (final item in items) item.toJson()]),
      );
    }
  }

  Future<List<LocalMediaLog>> recordsFor(
    String ownerId,
    String targetType,
    String targetId, {
    Map<String, String> idMap = const {},
  }) async {
    // A record queued against a placeholder parent (`client:<source id>`)
    // belongs to the server id it resolved to after sync.
    final resolved = idMap[targetId] ?? targetId;
    final all = await _readAll();
    return [
      for (final record in all)
        if (record.ownerId == ownerId &&
            record.targetType == targetType &&
            (record.targetId == targetId || record.targetId == resolved))
          record,
    ];
  }

  Future<LocalMediaLog> add(LocalMediaLog record) async {
    final all = await _readAll();
    all.removeWhere(
      (r) => r.clientId.isNotEmpty && r.clientId == record.clientId,
    );
    all.add(record);
    final bounded = all.length > 500 ? all.sublist(all.length - 500) : all;
    await _writeAll(bounded);
    return record;
  }

  Future<LocalMediaLog> create({
    required String ownerId,
    required String targetType,
    required String targetId,
    required String kind,
    required String filePath,
    required String filename,
    required String clientId,
    required LogSyncMode mode,
    String caption = '',
    int? durationMs,
    String capturedAtIso = '',
    Map<String, dynamic> extra = const {},
  }) {
    return add(
      LocalMediaLog(
        id: _uuid.v4(),
        ownerId: ownerId,
        targetType: targetType,
        targetId: targetId,
        kind: kind,
        filePath: filePath,
        filename: filename,
        clientId: clientId,
        mode: mode,
        caption: caption,
        durationMs: durationMs,
        capturedAtIso: capturedAtIso,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
        extra: extra,
      ),
    );
  }

  Future<void> remove(String id) async {
    final all = await _readAll()
      ..removeWhere((r) => r.id == id);
    await _writeAll(all);
  }

  Future<void> markSynced(String clientId, String serverId) async {
    if (clientId.isEmpty || serverId.isEmpty) return;
    final all = await _readAll();
    var changed = false;
    for (var i = 0; i < all.length; i++) {
      if (all[i].clientId == clientId) {
        all[i] = all[i].copyWith(serverId: serverId);
        changed = true;
      }
    }
    if (changed) await _writeAll(all);
  }
}
