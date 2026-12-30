import '../../../data/models/messaging.dart';
import 'message_identity.dart';

/// Resolved display identity for a conversation.
///
/// Group chats and communities always present their OWN identity
/// (groupName / groupAvatarUrl) — never a random participant's personal
/// profile. Only 1:1 DMs fall back to the partner's identity, and the
/// partner is the first participant that is not me.
class ConversationIdentity {
  final String name;
  final String avatarUrl;
  final bool isGroup;
  final ParticipantData? partner;

  const ConversationIdentity({
    required this.name,
    required this.avatarUrl,
    required this.isGroup,
    this.partner,
  });

  static ConversationIdentity of(
    Conversation? convo,
    String? myUserId, {
    String? myUsername,
    String? myProfileUserId,
  }) {
    if (convo == null) {
      return const ConversationIdentity(
        name: 'Chat',
        avatarUrl: '',
        isGroup: false,
      );
    }
    final ids = myUserIds(authUserId: myUserId, profileUserId: myProfileUserId);
    bool isMe(ParticipantData p) {
      if (isMineSenderId(p.userId, ids)) return true;
      final uname = p.username.trim().toLowerCase();
      final meUname = (myUsername ?? '').trim().toLowerCase();
      if (uname.isNotEmpty && meUname.isNotEmpty && uname == meUname) {
        return true;
      }
      return false;
    }

    ParticipantData? partner;
    for (final p in convo.participantsData) {
      if (!isMe(p)) {
        partner = p;
        break;
      }
    }
    // When "me" can't be identified (cold start before auth/profile loads),
    // never fall back to participantsData.first — in a 1:1 that is often the
    // viewer themself, which makes tiles show the wrong person. Leave partner
    // null so the name falls back to a neutral label until identity resolves.
    if (partner == null && ids.isEmpty && (myUsername ?? '').trim().isEmpty) {
      partner = null;
    } else {
      partner ??=
          convo.participantsData.isNotEmpty ? convo.participantsData.first : null;
    }

    final isGroup = convo.isGroup || convo.isCommunity;
    if (isGroup) {
      return ConversationIdentity(
        name: convo.groupName.trim().isNotEmpty ? convo.groupName.trim() : 'Group',
        avatarUrl: convo.groupAvatarUrl,
        isGroup: true,
        partner: partner,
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
    );
  }

  /// Searchable text: group/community name plus every participant's names.
  String get searchText {
    final parts = <String>[name];
    // name already contains groupName for groups; include partners too so
    // users can find a community by a member's name.
    return parts.join(' ').toLowerCase();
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
