// Pure composer/send rules, extracted so widget state and unit tests share
// one definition of "can send" and "view-once applies".

/// The single send-enabled rule for the chat composer: there is text, an
/// attachment is staged, or an emoji/sticker is pending insertion.
bool composerCanSend({
  required String text,
  bool hasAttachment = false,
  bool hasPendingEmojiOrSticker = false,
}) => text.trim().isNotEmpty || hasAttachment || hasPendingEmojiOrSticker;

/// Message kind for an upload mime type — mirrors the chat screen's upload
/// mapping (`/messaging/upload/` returns the stored mime).
String mediaKindForMime(String mime) {
  final m = mime.toLowerCase();
  if (m.startsWith('image/')) return 'photo';
  if (m.startsWith('video/')) return 'video';
  if (m.startsWith('audio/')) return 'voice';
  return 'document';
}

/// Extension-based kind + mime for a picked file, used to build the
/// optimistic bubble before the upload returns the authoritative mime.
({String kind, String mime}) mediaKindForFileName(String fileName) {
  final dot = fileName.lastIndexOf('.');
  final ext = dot >= 0 ? fileName.substring(dot + 1).toLowerCase() : '';
  const photos = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'gif': 'image/gif',
    'heic': 'image/heic',
  };
  const videos = {
    'mp4': 'video/mp4',
    'mov': 'video/quicktime',
    'webm': 'video/webm',
    'm4v': 'video/x-m4v',
    'mkv': 'video/x-matroska',
  };
  const audios = {
    'mp3': 'audio/mpeg',
    'm4a': 'audio/mp4',
    'aac': 'audio/aac',
    'wav': 'audio/wav',
    'ogg': 'audio/ogg',
  };
  if (photos.containsKey(ext)) return (kind: 'photo', mime: photos[ext]!);
  if (videos.containsKey(ext)) return (kind: 'video', mime: videos[ext]!);
  if (audios.containsKey(ext)) return (kind: 'voice', mime: audios[ext]!);
  return (kind: 'document', mime: 'application/octet-stream');
}

/// View-once only ever applies to photo/video/voice payloads — never to
/// documents/files, whose recipient copy must stay openable.
bool effectiveViewOnce({required bool requested, required String kind}) =>
    requested && kind != 'document';

/// The socket payload for an uploaded-media message. [viewOnce] is run
/// through [effectiveViewOnce] so a document can never accidentally be
/// sent view-once even if a stale toggle state survives a kind change.
Map<String, dynamic> buildOutgoingMediaPayload({
  required String kind,
  required String mediaUrl,
  required String mediaMime,
  required String fileName,
  bool viewOnce = false,
  String body = '',
  String? replyToId,
  Map<String, dynamic> metadata = const {},
}) {
  return {
    'body': body,
    'message_type': kind,
    'media_url': mediaUrl,
    'media_mime': mediaMime,
    'file_name': fileName,
    'reply_to_id': ?replyToId,
    'view_once': effectiveViewOnce(requested: viewOnce, kind: kind),
    'metadata': ?(metadata.isEmpty ? null : metadata),
  };
}
