import '../../../data/models/messaging.dart';

/// Identity normalisation for "is this message mine?".
///
/// Why this exists: the backend sends `sender_id` as
/// `str(msg.sender.user_id)` (chat consumer) — the *profile's* `user_id`,
/// i.e. the Django auth user's UUID. `Profile.userId` (`user_id` on the
/// wire) and `User.id` are therefore the same UUID in theory, but the
/// Flutter auth state is populated asynchronously: on a cold start only the
/// access token is restored (`AuthNotifier._init`), and `user`/`profile`
/// stay null until the profile fetch lands. The old chat code compared
/// against `user?.id` alone, so during that window *every* message — mine
/// included — compared false and rendered left-aligned, and the "other
/// participant" lookup (`participantsData.where(p => p.userId != myId)`)
/// happily picked *me* as the other person.
///
/// Comparing against both ids (and normalising case/whitespace) makes the
/// check independent of which half of the auth state has loaded yet.

/// Canonical form for user-id comparison: trimmed, lower-cased, `''` for
/// null/blank. Empty ids never match anything (see [isMineSenderId]).
String normalizeUserId(String? id) => (id ?? '').trim().toLowerCase();

/// The set of ids that mean "me": the auth user's id and the profile's
/// `user_id`, whichever are present and non-empty.
Set<String> myUserIds({String? authUserId, String? profileUserId}) {
  final ids = <String>{};
  for (final raw in [authUserId, profileUserId]) {
    final id = normalizeUserId(raw);
    if (id.isNotEmpty) ids.add(id);
  }
  return ids;
}

/// One representative id ("me") for APIs that take a single id, preferring
/// the profile `user_id` (the format `sender_id` is emitted in), falling
/// back to the auth user id. Null when neither has loaded.
String? primaryMyUserId({String? authUserId, String? profileUserId}) {
  if (normalizeUserId(profileUserId).isNotEmpty) return profileUserId!.trim();
  if (normalizeUserId(authUserId).isNotEmpty) return authUserId!.trim();
  return null;
}

/// True when [senderId] is one of [myIds] (entries may be null/blank or
/// either id format).
bool isMineSenderId(String senderId, Iterable<String?> myIds) {
  final sender = normalizeUserId(senderId);
  if (sender.isEmpty) return false;
  for (final raw in myIds) {
    final id = normalizeUserId(raw);
    if (id.isNotEmpty && id == sender) return true;
  }
  return false;
}

/// True when [msg] was sent by me, matching on `senderId` against every id
/// in [myIds] and — when a payload carries it — `senderData.userId`.
/// (The message serializer omits the id from `sender_data`, so that field
/// is a bonus signal only; `senderId` is authoritative.)
bool isMineMessage(Message msg, Iterable<String?> myIds) {
  if (isMineSenderId(msg.senderId, myIds)) return true;
  final senderDataId = msg.senderData.userId;
  if (normalizeUserId(senderDataId).isNotEmpty) {
    return isMineSenderId(senderDataId, myIds);
  }
  return false;
}
