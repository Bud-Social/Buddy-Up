import '../../../core/api/envelope.dart';

/// Day journal models for `GET/POST /countdowns/day-logs/`.
///
/// Kept hand-parsed (not freezed) so the parallel backend contract can land
/// without another codegen cycle; tolerant of envelope/bare shapes.
///
/// Backend migration note: `DayLog` used to be UNIQUE per (user, date) and
/// `GET ?date=` returned a single log map (or null). The coordinator is
/// changing it to multiple entries per day: `GET ?date=` may return a list
/// of entries and `POST` creates a new entry. [normalizeDayLogEntries]
/// accepts both shapes (and envelope/DRF wrappers) defensively.
class DayMedia {
  final String id;
  final String kind; // photo | video | audio | voice
  final String fileUrl;
  final String thumbnailUrl;
  final String caption;
  final int? durationMs;
  final String? capturedAt;
  final String? clientId;

  const DayMedia({
    required this.id,
    this.kind = 'photo',
    this.fileUrl = '',
    this.thumbnailUrl = '',
    this.caption = '',
    this.durationMs,
    this.capturedAt,
    this.clientId,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    'file_url': fileUrl,
    'thumbnail_url': thumbnailUrl,
    'caption': caption,
    'duration_ms': durationMs,
    'captured_at': capturedAt,
    'client_id': clientId,
  };

  factory DayMedia.fromJson(Map<String, dynamic> json) => DayMedia(
    id: '${json['id'] ?? ''}',
    kind: '${json['kind'] ?? 'photo'}',
    fileUrl: '${json['file_url'] ?? ''}',
    thumbnailUrl: '${json['thumbnail_url'] ?? ''}',
    caption: '${json['caption'] ?? ''}',
    durationMs: int.tryParse('${json['duration_ms'] ?? ''}'),
    capturedAt: json['captured_at']?.toString(),
    clientId: json['client_id']?.toString(),
  );
}

class DayLogEntry {
  final String id;
  final String date; // YYYY-MM-DD
  final String? mood;
  final String text;
  final List<DayMedia> media;
  final String? createdAt;
  final String? updatedAt;

  /// Client idempotency key (offline/hybrid local copies dedupe on it).
  final String clientId;

  const DayLogEntry({
    required this.id,
    required this.date,
    this.mood,
    this.text = '',
    this.media = const [],
    this.createdAt,
    this.updatedAt,
    this.clientId = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date,
    'mood': mood,
    'text': text,
    'media': [for (final m in media) m.toJson()],
    'created_at': createdAt,
    'updated_at': updatedAt,
    'client_id': clientId,
  };

  factory DayLogEntry.fromJson(Map<String, dynamic> json) => DayLogEntry(
    id: '${json['id'] ?? ''}',
    date: '${json['date'] ?? ''}',
    mood: json['mood']?.toString(),
    text: '${json['text'] ?? ''}',
    media: (json['media'] is List
        ? (json['media'] as List)
              .whereType<Map>()
              .map((e) => DayMedia.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : const <DayMedia>[]),
    createdAt: json['created_at']?.toString(),
    updatedAt: json['updated_at']?.toString(),
    clientId: json['client_id']?.toString() ?? '',
  );

  DayLogEntry copyWith({
    List<DayMedia>? media,
    String? mood,
    String? text,
    String? date,
    String? createdAt,
    String? updatedAt,
  }) => DayLogEntry(
    id: id,
    date: date ?? this.date,
    mood: mood ?? this.mood,
    text: text ?? this.text,
    media: media ?? this.media,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

/// `m:ss` media clock label, e.g. `0:12`.
String mediaTimeLabel(Duration duration) {
  final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
  final minutes = totalSeconds ~/ 60;
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

/// Normalizes a `GET /countdowns/day-logs/?date=` (or POST) payload into a
/// list of entries. Accepts both the old single-log shape and the new
/// multi-entry shape, with or without the `{success, data}` envelope:
///
/// - `null` / `{data: null}` → `[]`
/// - a bare entry map (`{id, date, mood, text, media}`) → `[entry]`
/// - a bare list of entry maps → entries
/// - `{data: <entry>}` / `{data: [<entry>, …]}` (unwrapped twice)
/// - `{results|items|entries|logs: [...]}` DRF-style lists
/// - `{log: <entry>}` / `{log: [...]}`
///
/// Order is preserved as returned by the server; malformed (non-map) rows
/// are skipped individually.
List<DayLogEntry> normalizeDayLogEntries(dynamic raw) {
  // Envelope with an explicit null payload means "no log that day".
  if (raw is Map && raw.containsKey('data') && raw['data'] == null) {
    // A bare entry map never carries a `data` key, so this is the envelope.
    if (!raw.containsKey('id') && !raw.containsKey('date')) return const [];
  }
  final dynamic value = unwrapData(raw);
  return _entriesFromValue(value);
}

List<DayLogEntry> _entriesFromValue(dynamic value) {
  if (value == null) return const [];
  if (value is List) {
    final parsed = <DayLogEntry>[];
    for (final item in value) {
      if (item is Map) {
        parsed.add(DayLogEntry.fromJson(Map<String, dynamic>.from(item)));
      }
    }
    return parsed;
  }
  if (value is Map) {
    final map = Map<String, dynamic>.from(value);
    // List-shaped wrappers.
    for (final key in const ['results', 'items', 'entries', 'logs', 'data']) {
      final candidate = map[key];
      if (candidate is List) return _entriesFromValue(candidate);
    }
    // Single-entry wrappers.
    final log = map['log'];
    if (log is Map) {
      return [DayLogEntry.fromJson(Map<String, dynamic>.from(log))];
    }
    if (log is List) return _entriesFromValue(log);
    final data = map['data'];
    if (data is Map) {
      return [DayLogEntry.fromJson(Map<String, dynamic>.from(data))];
    }
    if (map.containsKey('data') && data == null) return const [];
    // Bare single entry map.
    return [DayLogEntry.fromJson(map)];
  }
  return const [];
}
