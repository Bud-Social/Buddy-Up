import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'log_sync.dart';

/// Preference key for "keep notes on this device only".
const String kKeepNotesLocalKey = 'notes.keep_local';

/// Whether notes stay on the device (never uploaded). Device-local by
/// design: it must work offline and takes effect immediately. Backed by the
/// unified log sync mode (see log_sync.dart): offline == keep-local.
Future<bool> keepNotesLocalEnabled() async {
  return (await logSyncMode()) == LogSyncMode.offline;
}

Future<void> setKeepNotesLocalEnabled(bool value) async {
  await setLogSyncMode(value ? LogSyncMode.offline : LogSyncMode.online);
}

/// One note kept only on this device: a routine check-in note, a countdown
/// note, or an activity note the user chose not to upload.
class LocalNote {
  const LocalNote({
    required this.id,
    required this.ownerId,
    required this.targetType,
    required this.targetId,
    required this.text,
    required this.createdAtMs,
    this.date = '',
  });

  final String id;
  final String ownerId;

  /// `routine` | `activity` | `countdown`
  final String targetType;
  final String targetId;
  final String text;
  final int createdAtMs;

  /// YYYY-MM-DD the note belongs to (routines), when known.
  final String date;

  Map<String, dynamic> toJson() => {
    'id': id,
    'owner_id': ownerId,
    'target_type': targetType,
    'target_id': targetId,
    'text': text,
    'created_at': createdAtMs,
    'date': date,
  };

  factory LocalNote.fromJson(Map<String, dynamic> json) => LocalNote(
    id: json['id'] as String? ?? '',
    ownerId: json['owner_id'] as String? ?? '',
    targetType: json['target_type'] as String? ?? '',
    targetId: json['target_id'] as String? ?? '',
    text: json['text'] as String? ?? '',
    createdAtMs: (json['created_at'] as num?)?.toInt() ?? 0,
    date: json['date'] as String? ?? '',
  );
}

/// On-device store for local-only notes and day-log entries.
///
/// Account-scoped in one prefs list (filtered by owner) so a second account
/// on the same phone never sees the first account's private notes.
class LocalNotesStore {
  static const _notesKey = 'notes.local.v1';
  static const _dayLogsKey = 'notes.local_daylogs.v1';
  static const _uuid = Uuid();

  Future<List<T>> _readList<T>(
    String key,
    T Function(Map<String, dynamic>) parse,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return <T>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <T>[];
      return [
        for (final entry in decoded)
          if (entry is Map) parse(Map<String, dynamic>.from(entry)),
      ];
    } catch (_) {
      return <T>[];
    }
  }

  Future<void> _writeList(String key, List<dynamic> items) async {
    final prefs = await SharedPreferences.getInstance();
    if (items.isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, jsonEncode(items));
    }
  }

  Future<List<LocalNote>> notesFor(String ownerId) async {
    final all = await _readList(_notesKey, LocalNote.fromJson);
    return all.where((note) => note.ownerId == ownerId).toList();
  }

  Future<LocalNote> addNote({
    required String ownerId,
    required String targetType,
    required String targetId,
    required String text,
    String date = '',
  }) async {
    final note = LocalNote(
      id: _uuid.v4(),
      ownerId: ownerId,
      targetType: targetType,
      targetId: targetId,
      text: text,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      date: date,
    );
    final all = await _readList(_notesKey, LocalNote.fromJson);
    all.add(note);
    // Bounded: notes are small but a journal-keeping user can accrue many.
    final bounded = all.length > 1000 ? all.sublist(all.length - 1000) : all;
    await _writeList(_notesKey, [for (final n in bounded) n.toJson()]);
    return note;
  }

  /// Day-log entries kept only on this device, stored as wire rows so they
  /// merge with server entries without a second model.
  Future<List<Map<String, dynamic>>> dayLogsFor(
    String ownerId,
    String date,
  ) async {
    final all = await _readList(
      _dayLogsKey,
      (row) => {...row, '_owner_id': row['_owner_id'] ?? ownerId},
    );
    return [
      for (final row in all)
        if (row['_owner_id'] == ownerId && row['date'] == date) row,
    ];
  }

  Future<void> saveDayLog(String ownerId, Map<String, dynamic> entry) async {
    final all = await _readList(_dayLogsKey, (row) => row);
    all.removeWhere((row) => row['id'] == entry['id']);
    all.add({...entry, '_owner_id': ownerId});
    final bounded = all.length > 500 ? all.sublist(all.length - 500) : all;
    await _writeList(_dayLogsKey, bounded);
  }
}
