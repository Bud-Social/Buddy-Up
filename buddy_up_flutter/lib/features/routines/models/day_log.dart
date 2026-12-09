/// Day journal models for `GET/POST /countdowns/day-logs/`.
///
/// Kept hand-parsed (not freezed) so the parallel backend contract can land
/// without another codegen cycle; tolerant of envelope/bare shapes.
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

  const DayLogEntry({
    required this.id,
    required this.date,
    this.mood,
    this.text = '',
    this.media = const [],
  });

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
  );

  DayLogEntry copyWith({List<DayMedia>? media}) => DayLogEntry(
    id: id,
    date: date,
    mood: mood,
    text: text,
    media: media ?? this.media,
  );
}
