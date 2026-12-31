import '../../../data/models/messaging.dart';
import 'message_identity.dart';

/// Resolved display identity for a conversation.
///
/// Group chats and communities always present their OWN identity
/// (groupName / groupAvatarUrl) — never a random participant's personal
/// profile. Only 1:1 DMs fall back to the partner's identity, and the
/// partner is the first participant that is not me.
///
/// This is the single source of truth for "who/what is this conversation".
/// Callers must use [partner], [isGroup] and [participantCount] here rather
/// than re-deriving them, so the header title, subtitle, avatar and any
/// profile/block action can never disagree (that previously happened because
/// the chat screen passed a single id here while using the full id set for
/// the partner lookup).
class ConversationIdentity {
  final String name;
  final String avatarUrl;
  final bool isGroup;

  /// The 1:1 counterpart, or null when it cannot be resolved safely
  /// (cold start before auth/profile loads, or no non-self participant).
  /// Never falls back to the viewer themself.
  final ParticipantData? partner;

  /// Roster size excluding the viewer (for group headers).
  final int participantCount;

  const ConversationIdentity({
    required this.name,
    required this.avatarUrl,
    required this.isGroup,
    this.partner,
    this.participantCount = 0,
  });

  /// Build the identity from the full set of ids that mean "me" plus the
  /// viewer's username. Pass [myIds] (from [myUserIds]) so the resolution is
  /// independent of which auth/profile field has loaded.
  static ConversationIdentity resolve(
    Conversation? convo, {
    Set<String> myIds = const <String>{},
    String myUsername = '',
  }) {
    if (convo == null) {
      return const ConversationIdentity(
        name: 'Chat',
        avatarUrl: '',
        isGroup: false,
      );
    }
    final ids = myIds;
    final meUname = myUsername.trim().toLowerCase();
    final hasIdentity = ids.isNotEmpty || meUname.isNotEmpty;

    bool isMe(ParticipantData p) {
      if (isMineSenderId(p.userId, ids)) return true;
      final uname = p.username.trim().toLowerCase();
      if (uname.isNotEmpty && meUname.isNotEmpty && uname == meUname) {
        return true;
      }
      return false;
    }

    final participants = convo.participantsData;
    ParticipantData? partner;
    if (hasIdentity) {
      for (final p in participants) {
        if (!isMe(p)) {
          partner = p;
          break;
        }
      }
    }
    // With no identity info at all (cold start) we cannot know who "me" is, so
    // never guess — leave partner null so the tile/header shows a neutral label
    // instead of the viewer themself or a wrong person.

    final isGroup = convo.isGroup || convo.isCommunity;
    final selfIncluded = hasIdentity && participants.any(isMe);
    // Roster excluding the viewer when the viewer is a known participant.
    final participantCount = isGroup
        ? (participants.length - (selfIncluded ? 1 : 0))
        : 1;

    if (isGroup) {
      final gname = convo.groupName.trim();
      return ConversationIdentity(
        name: gname.isNotEmpty ? gname : 'Group',
        avatarUrl: convo.groupAvatarUrl,
        isGroup: true,
        partner: partner,
        participantCount: participantCount > 0 ? participantCount : 0,
      );
    }
    final name = (partner?.displayName.trim().isNotEmpty ?? false)
        ? partner!.displayName
        : ((partner?.username.trim().isNotEmpty ?? false) ? partner!.username : 'Chat');
    return ConversationIdentity(
      name: name,
      avatarUrl: partner?.avatarUrl ?? '',
      isGroup: false,
      partner: partner,
      participantCount: 1,
    );
  }

  /// Convenience overload that builds the id set from the two auth/profile ids.
  /// [myUserId] is positional for backward compatibility with existing callers.
  static ConversationIdentity of(
    Conversation? convo,
    String? myUserId, {
    String? myUsername,
    String? myProfileUserId,
  }) {
    return resolve(
      convo,
      myIds: myUserIds(authUserId: myUserId, profileUserId: myProfileUserId),
      myUsername: myUsername ?? '',
    );
  }

  /// Searchable text: group/community name plus every participant's names.
  String get searchText {
    return conversationSearchTextOf(name, partner, participantCount);
  }
}

/// Search text across group name AND all member names/usernames.
String conversationSearchText(Conversation convo) {
  final parts = <String>[convo.groupName];
  for (final p in convo.participantsData) {
    parts.add(p.displayName);
    parts.add(p.username);
  }
  return parts.join(' ').toLowerCase();
}

/// Search text built from a resolved identity plus its roster.
String conversationSearchTextOf(String name, ParticipantData? partner, int count) {
  final parts = <String>[name];
  if (partner != null) {
    parts.add(partner.displayName);
    parts.add(partner.username);
  }
  // For groups the full roster isn't derivable from the identity alone; the
  // caller should use [conversationSearchText] on the raw conversation for
  // member search. This helper covers the 1:1 partner + group name.
  if (count > 1 && partner != null) {
    // Multi-participant: name is the group; partner is just one member.
  }
  return parts.join(' ').toLowerCase();
}
