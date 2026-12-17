// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'messaging.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ParticipantData _$ParticipantDataFromJson(Map<String, dynamic> json) =>
    _ParticipantData(
      userId: json['user_id'] as String? ?? '',
      username: json['username'] as String,
      displayName: json['display_name'] as String,
      avatarUrl: json['avatar_url'] as String? ?? '',
      verificationStatus: json['verification_status'] as String? ?? 'none',
      role: json['role'] as String? ?? '',
    );

Map<String, dynamic> _$ParticipantDataToJson(_ParticipantData instance) =>
    <String, dynamic>{
      'user_id': instance.userId,
      'username': instance.username,
      'display_name': instance.displayName,
      'avatar_url': instance.avatarUrl,
      'verification_status': instance.verificationStatus,
      'role': instance.role,
    };

_LastMessageData _$LastMessageDataFromJson(Map<String, dynamic> json) =>
    _LastMessageData(
      body: json['body'] as String? ?? '',
      messageType: json['message_type'] as String? ?? 'text',
      mediaUrl: json['media_url'] as String? ?? '',
      senderName: json['sender_name'] as String? ?? '',
    );

Map<String, dynamic> _$LastMessageDataToJson(_LastMessageData instance) =>
    <String, dynamic>{
      'body': instance.body,
      'message_type': instance.messageType,
      'media_url': instance.mediaUrl,
      'sender_name': instance.senderName,
    };

_Conversation _$ConversationFromJson(Map<String, dynamic> json) =>
    _Conversation(
      id: json['id'] as String,
      isGroup: json['is_group'] as bool? ?? false,
      isCommunity: json['is_community'] as bool? ?? false,
      groupName: json['group_name'] as String? ?? '',
      groupAvatarUrl: json['group_avatar_url'] as String? ?? '',
      groupGymId: json['group_gym_id'] as String?,
      subChannel: json['sub_channel'] as String? ?? '',
      callInProgress: json['call_in_progress'] as bool? ?? false,
      isArchived: json['is_archived'] as bool? ?? false,
      isMuted: json['is_muted'] as bool? ?? false,
      isPinned: json['is_pinned'] as bool? ?? false,
      description: json['description'] as String? ?? '',
      coverUrl: json['cover_url'] as String? ?? '',
      inviteCode: json['invite_code'] as String? ?? '',
      isPublic: json['is_public'] as bool? ?? false,
      participantsData:
          (json['participants_data'] as List<dynamic>?)
              ?.map((e) => ParticipantData.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <ParticipantData>[],
      memberCount: (json['member_count'] as num?)?.toInt() ?? 0,
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
      membershipRole: json['membership_role'] as String?,
      lastMessage: json['last_message'] == null
          ? null
          : LastMessageData.fromJson(
              json['last_message'] as Map<String, dynamic>,
            ),
      lastMessageAt: json['last_message_at'] as String?,
      origin: json['origin'] as String? ?? 'direct',
      promotedAt: json['promoted_at'] as String?,
      promotable: json['promotable'] as bool? ?? false,
      promotionStatus: json['promotion_status'] as String?,
      createdAt: json['created_at'] as String? ?? '',
    );

Map<String, dynamic> _$ConversationToJson(_Conversation instance) =>
    <String, dynamic>{
      'id': instance.id,
      'is_group': instance.isGroup,
      'is_community': instance.isCommunity,
      'group_name': instance.groupName,
      'group_avatar_url': instance.groupAvatarUrl,
      'group_gym_id': instance.groupGymId,
      'sub_channel': instance.subChannel,
      'call_in_progress': instance.callInProgress,
      'is_archived': instance.isArchived,
      'is_muted': instance.isMuted,
      'is_pinned': instance.isPinned,
      'description': instance.description,
      'cover_url': instance.coverUrl,
      'invite_code': instance.inviteCode,
      'is_public': instance.isPublic,
      'participants_data': instance.participantsData,
      'member_count': instance.memberCount,
      'unread_count': instance.unreadCount,
      'membership_role': instance.membershipRole,
      'last_message': instance.lastMessage,
      'last_message_at': instance.lastMessageAt,
      'origin': instance.origin,
      'promoted_at': instance.promotedAt,
      'promotable': instance.promotable,
      'promotion_status': instance.promotionStatus,
      'created_at': instance.createdAt,
    };

_CommunityMember _$CommunityMemberFromJson(Map<String, dynamic> json) =>
    _CommunityMember(
      userId: json['user_id'] as String? ?? '',
      username: json['username'] as String? ?? '',
      displayName: json['display_name'] as String? ?? '',
      avatarUrl: json['avatar_url'] as String? ?? '',
      verificationStatus: json['verification_status'] as String? ?? 'none',
      role: json['role'] as String? ?? 'member',
      createdAt: json['created_at'] as String? ?? '',
    );

Map<String, dynamic> _$CommunityMemberToJson(_CommunityMember instance) =>
    <String, dynamic>{
      'user_id': instance.userId,
      'username': instance.username,
      'display_name': instance.displayName,
      'avatar_url': instance.avatarUrl,
      'verification_status': instance.verificationStatus,
      'role': instance.role,
      'created_at': instance.createdAt,
    };

_CommunityPostComment _$CommunityPostCommentFromJson(
  Map<String, dynamic> json,
) => _CommunityPostComment(
  id: json['id'] as String,
  postId: json['post_id'] as String? ?? '',
  body: json['body'] as String? ?? '',
  replyToId: json['reply_to_id'] as String?,
  replyCount: (json['reply_count'] as num?)?.toInt() ?? 0,
  authorData: json['author_data'] == null
      ? const ProfileBrief()
      : ProfileBrief.fromJson(json['author_data'] as Map<String, dynamic>),
  createdAt: json['created_at'] as String? ?? '',
);

Map<String, dynamic> _$CommunityPostCommentToJson(
  _CommunityPostComment instance,
) => <String, dynamic>{
  'id': instance.id,
  'post_id': instance.postId,
  'body': instance.body,
  'reply_to_id': instance.replyToId,
  'reply_count': instance.replyCount,
  'author_data': instance.authorData,
  'created_at': instance.createdAt,
};

_ProfileBrief _$ProfileBriefFromJson(Map<String, dynamic> json) =>
    _ProfileBrief(
      userId: json['user_id'] as String? ?? '',
      username: json['username'] as String? ?? '',
      displayName: json['display_name'] as String? ?? '',
      avatarUrl: json['avatar_url'] as String? ?? '',
      role: json['role'] as String? ?? '',
      verificationStatus: json['verification_status'] as String? ?? '',
    );

Map<String, dynamic> _$ProfileBriefToJson(_ProfileBrief instance) =>
    <String, dynamic>{
      'user_id': instance.userId,
      'username': instance.username,
      'display_name': instance.displayName,
      'avatar_url': instance.avatarUrl,
      'role': instance.role,
      'verification_status': instance.verificationStatus,
    };

_ModerationBadge _$ModerationBadgeFromJson(Map<String, dynamic> json) =>
    _ModerationBadge(
      reason: json['reason'] as String? ?? '',
      biasAssessed: json['bias_assessed'] as bool? ?? false,
    );

Map<String, dynamic> _$ModerationBadgeToJson(_ModerationBadge instance) =>
    <String, dynamic>{
      'reason': instance.reason,
      'bias_assessed': instance.biasAssessed,
    };

_ModerationNotice _$ModerationNoticeFromJson(Map<String, dynamic> json) =>
    _ModerationNotice(
      status: json['status'] as String? ?? '',
      reason: json['reason'] as String? ?? '',
      message: json['message'] as String? ?? '',
      appealPath: json['appeal_path'] as String? ?? '',
      canAppeal: json['can_appeal'] as bool? ?? false,
    );

Map<String, dynamic> _$ModerationNoticeToJson(_ModerationNotice instance) =>
    <String, dynamic>{
      'status': instance.status,
      'reason': instance.reason,
      'message': instance.message,
      'appeal_path': instance.appealPath,
      'can_appeal': instance.canAppeal,
    };

_CommunityPost _$CommunityPostFromJson(Map<String, dynamic> json) =>
    _CommunityPost(
      id: json['id'] as String,
      conversationId: json['conversation_id'] as String? ?? '',
      authorId: json['author_id'] as String? ?? '',
      body: json['body'] as String? ?? '',
      mediaUrl: json['media_url'] as String? ?? '',
      mediaMime: json['media_mime'] as String? ?? '',
      isPinned: json['is_pinned'] as bool? ?? false,
      likeCount: (json['like_count'] as num?)?.toInt() ?? 0,
      commentCount: (json['comment_count'] as num?)?.toInt() ?? 0,
      authorData: json['author_data'] == null
          ? const ProfileBrief()
          : ProfileBrief.fromJson(json['author_data'] as Map<String, dynamic>),
      isLiked: json['is_liked'] as bool? ?? false,
      comments:
          (json['comments'] as List<dynamic>?)
              ?.map(
                (e) => CommunityPostComment.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const <CommunityPostComment>[],
      createdAt: json['created_at'] as String? ?? '',
      viewCount: (json['viewCount'] as num?)?.toInt() ?? 0,
      repostCount: (json['repostCount'] as num?)?.toInt() ?? 0,
      shareCount: (json['shareCount'] as num?)?.toInt() ?? 0,
      saveCount: (json['saveCount'] as num?)?.toInt() ?? 0,
      isRepost: json['isRepost'] as bool? ?? false,
      isAnonymous: json['isAnonymous'] as bool? ?? false,
      moderationStatus: json['moderation_status'] as String? ?? 'clean',
      moderationReason: json['moderation_reason'] as String? ?? '',
      moderationNotice: json['moderation_notice'] == null
          ? null
          : ModerationNotice.fromJson(
              json['moderation_notice'] as Map<String, dynamic>,
            ),
      moderationBadges:
          (json['moderation_badges'] as List<dynamic>?)
              ?.map((e) => ModerationBadge.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <ModerationBadge>[],
      isPersonalExperience: json['is_personal_experience'] as bool? ?? false,
      evidenceLinks:
          (json['evidence_links'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const <String>[],
    );

Map<String, dynamic> _$CommunityPostToJson(_CommunityPost instance) =>
    <String, dynamic>{
      'id': instance.id,
      'conversation_id': instance.conversationId,
      'author_id': instance.authorId,
      'body': instance.body,
      'media_url': instance.mediaUrl,
      'media_mime': instance.mediaMime,
      'is_pinned': instance.isPinned,
      'like_count': instance.likeCount,
      'comment_count': instance.commentCount,
      'author_data': instance.authorData,
      'is_liked': instance.isLiked,
      'comments': instance.comments,
      'created_at': instance.createdAt,
      'viewCount': instance.viewCount,
      'repostCount': instance.repostCount,
      'shareCount': instance.shareCount,
      'saveCount': instance.saveCount,
      'isRepost': instance.isRepost,
      'isAnonymous': instance.isAnonymous,
      'moderation_status': instance.moderationStatus,
      'moderation_reason': instance.moderationReason,
      'moderation_notice': instance.moderationNotice,
      'moderation_badges': instance.moderationBadges,
      'is_personal_experience': instance.isPersonalExperience,
      'evidence_links': instance.evidenceLinks,
    };

_CommunityListData _$CommunityListDataFromJson(Map<String, dynamic> json) =>
    _CommunityListData(
      mine:
          (json['mine'] as List<dynamic>?)
              ?.map((e) => Conversation.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <Conversation>[],
      discover:
          (json['discover'] as List<dynamic>?)
              ?.map((e) => Conversation.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <Conversation>[],
    );

Map<String, dynamic> _$CommunityListDataToJson(_CommunityListData instance) =>
    <String, dynamic>{'mine': instance.mine, 'discover': instance.discover};

_CommunityDetail _$CommunityDetailFromJson(Map<String, dynamic> json) =>
    _CommunityDetail(
      id: json['id'] as String,
      isGroup: json['is_group'] as bool? ?? false,
      isCommunity: json['is_community'] as bool? ?? true,
      groupName: json['group_name'] as String? ?? '',
      groupAvatarUrl: json['group_avatar_url'] as String? ?? '',
      groupGymId: json['group_gym_id'] as String?,
      subChannel: json['sub_channel'] as String? ?? '',
      callInProgress: json['call_in_progress'] as bool? ?? false,
      isArchived: json['is_archived'] as bool? ?? false,
      isMuted: json['is_muted'] as bool? ?? false,
      isPinned: json['is_pinned'] as bool? ?? false,
      description: json['description'] as String? ?? '',
      coverUrl: json['cover_url'] as String? ?? '',
      inviteCode: json['invite_code'] as String? ?? '',
      isPublic: json['is_public'] as bool? ?? false,
      membershipRole: json['membership_role'] as String?,
      myRole: json['my_role'] as String?,
      memberCount: (json['member_count'] as num?)?.toInt() ?? 0,
      participantsData:
          (json['participants_data'] as List<dynamic>?)
              ?.map((e) => ParticipantData.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <ParticipantData>[],
      members:
          (json['members'] as List<dynamic>?)
              ?.map((e) => CommunityMember.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <CommunityMember>[],
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
      lastMessage: json['last_message'] == null
          ? null
          : LastMessageData.fromJson(
              json['last_message'] as Map<String, dynamic>,
            ),
      lastMessageAt: json['last_message_at'] as String?,
      createdAt: json['created_at'] as String? ?? '',
    );

Map<String, dynamic> _$CommunityDetailToJson(_CommunityDetail instance) =>
    <String, dynamic>{
      'id': instance.id,
      'is_group': instance.isGroup,
      'is_community': instance.isCommunity,
      'group_name': instance.groupName,
      'group_avatar_url': instance.groupAvatarUrl,
      'group_gym_id': instance.groupGymId,
      'sub_channel': instance.subChannel,
      'call_in_progress': instance.callInProgress,
      'is_archived': instance.isArchived,
      'is_muted': instance.isMuted,
      'is_pinned': instance.isPinned,
      'description': instance.description,
      'cover_url': instance.coverUrl,
      'invite_code': instance.inviteCode,
      'is_public': instance.isPublic,
      'membership_role': instance.membershipRole,
      'my_role': instance.myRole,
      'member_count': instance.memberCount,
      'participants_data': instance.participantsData,
      'members': instance.members,
      'unread_count': instance.unreadCount,
      'last_message': instance.lastMessage,
      'last_message_at': instance.lastMessageAt,
      'created_at': instance.createdAt,
    };

_ReplyData _$ReplyDataFromJson(Map<String, dynamic> json) => _ReplyData(
  id: json['id'] as String,
  body: json['body'] as String? ?? '',
  senderName: json['sender_name'] as String? ?? '',
  messageType: json['message_type'] as String? ?? 'text',
  mediaUrl: json['media_url'] as String? ?? '',
);

Map<String, dynamic> _$ReplyDataToJson(_ReplyData instance) =>
    <String, dynamic>{
      'id': instance.id,
      'body': instance.body,
      'sender_name': instance.senderName,
      'message_type': instance.messageType,
      'media_url': instance.mediaUrl,
    };

_Message _$MessageFromJson(Map<String, dynamic> json) => _Message(
  id: json['id'] as String,
  conversationId: json['conversation_id'] as String,
  senderId: json['sender_id'] as String,
  messageType: json['message_type'] as String? ?? 'text',
  body: json['body'] as String? ?? '',
  mediaUrl: json['media_url'] as String? ?? '',
  mediaMime: json['media_mime'] as String? ?? '',
  fileName: json['file_name'] as String? ?? '',
  replyToId: json['reply_to_id'] as String?,
  metadata:
      json['metadata'] as Map<String, dynamic>? ?? const <String, dynamic>{},
  isRead: json['is_read'] as bool? ?? false,
  deletedFor:
      (json['deleted_for'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const <String>[],
  viewOnce: json['view_once'] as bool? ?? false,
  viewOnceOpenedAt: json['view_once_opened_at'] as String?,
  senderData: ParticipantData.fromJson(
    json['sender_data'] as Map<String, dynamic>,
  ),
  replyData: json['reply_data'] == null
      ? null
      : ReplyData.fromJson(json['reply_data'] as Map<String, dynamic>),
  reactions:
      (json['reactions'] as Map<String, dynamic>?)?.map(
        (k, e) => MapEntry(k, (e as num).toInt()),
      ) ??
      const <String, int>{},
  createdAt: json['created_at'] as String? ?? '',
);

Map<String, dynamic> _$MessageToJson(_Message instance) => <String, dynamic>{
  'id': instance.id,
  'conversation_id': instance.conversationId,
  'sender_id': instance.senderId,
  'message_type': instance.messageType,
  'body': instance.body,
  'media_url': instance.mediaUrl,
  'media_mime': instance.mediaMime,
  'file_name': instance.fileName,
  'reply_to_id': instance.replyToId,
  'metadata': instance.metadata,
  'is_read': instance.isRead,
  'deleted_for': instance.deletedFor,
  'view_once': instance.viewOnce,
  'view_once_opened_at': instance.viewOnceOpenedAt,
  'sender_data': instance.senderData,
  'reply_data': instance.replyData,
  'reactions': instance.reactions,
  'created_at': instance.createdAt,
};

_CallLog _$CallLogFromJson(Map<String, dynamic> json) => _CallLog(
  id: json['id'] as String,
  conversationId: json['conversation_id'] as String? ?? '',
  callType: json['call_type'] as String? ?? 'audio',
  status: json['status'] as String? ?? '',
  durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
  callerData:
      json['caller_data'] as Map<String, dynamic>? ?? const <String, dynamic>{},
  calleeData:
      json['callee_data'] as Map<String, dynamic>? ?? const <String, dynamic>{},
  createdAt: json['created_at'] as String? ?? '',
  endedAt: json['ended_at'] as String?,
);

Map<String, dynamic> _$CallLogToJson(_CallLog instance) => <String, dynamic>{
  'id': instance.id,
  'conversation_id': instance.conversationId,
  'call_type': instance.callType,
  'status': instance.status,
  'duration_seconds': instance.durationSeconds,
  'caller_data': instance.callerData,
  'callee_data': instance.calleeData,
  'created_at': instance.createdAt,
  'ended_at': instance.endedAt,
};

_Story _$StoryFromJson(Map<String, dynamic> json) => _Story(
  id: json['id'] as String,
  body: json['body'] as String? ?? '',
  mediaUrls:
      (json['media_urls'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const <String>[],
  visibility: json['visibility'] as String? ?? 'public',
  createdAt: json['created_at'] as String? ?? '',
  likeCount: (json['like_count'] as num?)?.toInt() ?? 0,
  likedByMe: json['liked_by_me'] as bool? ?? false,
);

Map<String, dynamic> _$StoryToJson(_Story instance) => <String, dynamic>{
  'id': instance.id,
  'body': instance.body,
  'media_urls': instance.mediaUrls,
  'visibility': instance.visibility,
  'created_at': instance.createdAt,
  'like_count': instance.likeCount,
  'liked_by_me': instance.likedByMe,
};

_StoryAuthor _$StoryAuthorFromJson(Map<String, dynamic> json) => _StoryAuthor(
  userId: json['user_id'] as String? ?? '',
  username: json['username'] as String? ?? '',
  displayName: json['display_name'] as String? ?? '',
  avatarUrl: json['avatar_url'] as String? ?? '',
  verificationStatus: json['verification_status'] as String? ?? 'none',
);

Map<String, dynamic> _$StoryAuthorToJson(_StoryAuthor instance) =>
    <String, dynamic>{
      'user_id': instance.userId,
      'username': instance.username,
      'display_name': instance.displayName,
      'avatar_url': instance.avatarUrl,
      'verification_status': instance.verificationStatus,
    };

_StoryReel _$StoryReelFromJson(Map<String, dynamic> json) => _StoryReel(
  user: StoryAuthor.fromJson(json['user'] as Map<String, dynamic>),
  stories:
      (json['stories'] as List<dynamic>?)
          ?.map((e) => Story.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <Story>[],
  latestAt: json['latest_at'] as String? ?? '',
);

Map<String, dynamic> _$StoryReelToJson(_StoryReel instance) =>
    <String, dynamic>{
      'user': instance.user,
      'stories': instance.stories,
      'latest_at': instance.latestAt,
    };

_CallHistoryEntry _$CallHistoryEntryFromJson(Map<String, dynamic> json) =>
    _CallHistoryEntry(
      id: json['id'] as String,
      conversationId: json['conversation_id'] as String? ?? '',
      conversationLabel:
          json['conversation_label'] as String? ?? 'Conversation',
      counterpartName: json['counterpart_name'] as String? ?? '',
      counterpartUsername: json['counterpart_username'] as String? ?? '',
      counterpartAvatarUrl: json['counterpart_avatar_url'] as String? ?? '',
      callType: json['call_type'] as String? ?? 'audio',
      status: json['status'] as String? ?? '',
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
      isOutgoing: json['is_outgoing'] as bool? ?? false,
      activeCall: json['active_call'] as Map<String, dynamic>?,
      createdAt: json['created_at'] as String? ?? '',
    );

Map<String, dynamic> _$CallHistoryEntryToJson(_CallHistoryEntry instance) =>
    <String, dynamic>{
      'id': instance.id,
      'conversation_id': instance.conversationId,
      'conversation_label': instance.conversationLabel,
      'counterpart_name': instance.counterpartName,
      'counterpart_username': instance.counterpartUsername,
      'counterpart_avatar_url': instance.counterpartAvatarUrl,
      'call_type': instance.callType,
      'status': instance.status,
      'duration_seconds': instance.durationSeconds,
      'is_outgoing': instance.isOutgoing,
      'active_call': instance.activeCall,
      'created_at': instance.createdAt,
    };

_LinkPreviewData _$LinkPreviewDataFromJson(Map<String, dynamic> json) =>
    _LinkPreviewData(
      url: json['url'] as String,
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      image: json['image'] as String? ?? '',
      domain: json['domain'] as String? ?? '',
    );

Map<String, dynamic> _$LinkPreviewDataToJson(_LinkPreviewData instance) =>
    <String, dynamic>{
      'url': instance.url,
      'title': instance.title,
      'description': instance.description,
      'image': instance.image,
      'domain': instance.domain,
    };

_PendingCall _$PendingCallFromJson(Map<String, dynamic> json) => _PendingCall(
  conversationId: json['conversation_id'] as String? ?? '',
  fromUserId: json['from_user_id'] as String? ?? '',
  fromUsername: json['from_username'] as String? ?? '',
  fromDisplayName: json['from_display_name'] as String? ?? '',
  fromAvatarUrl: json['from_avatar_url'] as String? ?? '',
  callType: json['call_type'] as String? ?? 'audio',
  data: json['data'] as Map<String, dynamic>? ?? const <String, dynamic>{},
);

Map<String, dynamic> _$PendingCallToJson(_PendingCall instance) =>
    <String, dynamic>{
      'conversation_id': instance.conversationId,
      'from_user_id': instance.fromUserId,
      'from_username': instance.fromUsername,
      'from_display_name': instance.fromDisplayName,
      'from_avatar_url': instance.fromAvatarUrl,
      'call_type': instance.callType,
      'data': instance.data,
    };

_SendMessagePayload _$SendMessagePayloadFromJson(Map<String, dynamic> json) =>
    _SendMessagePayload(
      messageType: json['messageType'] as String? ?? 'text',
      body: json['body'] as String?,
      mediaUrl: json['mediaUrl'] as String?,
      mediaMime: json['mediaMime'] as String?,
      fileName: json['fileName'] as String?,
      replyToId: json['replyToId'] as String?,
      viewOnce: json['view_once'] as bool? ?? false,
      metadata:
          json['metadata'] as Map<String, dynamic>? ??
          const <String, dynamic>{},
    );

Map<String, dynamic> _$SendMessagePayloadToJson(_SendMessagePayload instance) =>
    <String, dynamic>{
      'messageType': instance.messageType,
      'body': instance.body,
      'mediaUrl': instance.mediaUrl,
      'mediaMime': instance.mediaMime,
      'fileName': instance.fileName,
      'replyToId': instance.replyToId,
      'view_once': instance.viewOnce,
      'metadata': instance.metadata,
    };

_ForwardPayload _$ForwardPayloadFromJson(Map<String, dynamic> json) =>
    _ForwardPayload(conversationId: json['conversationId'] as String);

Map<String, dynamic> _$ForwardPayloadToJson(_ForwardPayload instance) =>
    <String, dynamic>{'conversationId': instance.conversationId};

_MessageReactionPayload _$MessageReactionPayloadFromJson(
  Map<String, dynamic> json,
) => _MessageReactionPayload(emoji: json['emoji'] as String);

Map<String, dynamic> _$MessageReactionPayloadToJson(
  _MessageReactionPayload instance,
) => <String, dynamic>{'emoji': instance.emoji};

ChatEventMessage _$ChatEventMessageFromJson(Map<String, dynamic> json) =>
    ChatEventMessage(
      data: json['data'] as Map<String, dynamic>,
      $type: json['runtimeType'] as String?,
    );

Map<String, dynamic> _$ChatEventMessageToJson(ChatEventMessage instance) =>
    <String, dynamic>{'data': instance.data, 'runtimeType': instance.$type};

ChatEventTypingStart _$ChatEventTypingStartFromJson(
  Map<String, dynamic> json,
) => ChatEventTypingStart(
  userId: json['userId'] as String,
  username: json['username'] as String,
  displayName: json['displayName'] as String,
  avatarUrl: json['avatarUrl'] as String,
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$ChatEventTypingStartToJson(
  ChatEventTypingStart instance,
) => <String, dynamic>{
  'userId': instance.userId,
  'username': instance.username,
  'displayName': instance.displayName,
  'avatarUrl': instance.avatarUrl,
  'runtimeType': instance.$type,
};

ChatEventTypingStop _$ChatEventTypingStopFromJson(Map<String, dynamic> json) =>
    ChatEventTypingStop(
      userId: json['userId'] as String,
      username: json['username'] as String,
      $type: json['runtimeType'] as String?,
    );

Map<String, dynamic> _$ChatEventTypingStopToJson(
  ChatEventTypingStop instance,
) => <String, dynamic>{
  'userId': instance.userId,
  'username': instance.username,
  'runtimeType': instance.$type,
};

ChatEventRead _$ChatEventReadFromJson(Map<String, dynamic> json) =>
    ChatEventRead(
      conversationId: json['conversationId'] as String,
      readerId: json['readerId'] as String,
      messageId: json['messageId'] as String?,
      count: (json['count'] as num?)?.toInt() ?? 0,
      $type: json['runtimeType'] as String?,
    );

Map<String, dynamic> _$ChatEventReadToJson(ChatEventRead instance) =>
    <String, dynamic>{
      'conversationId': instance.conversationId,
      'readerId': instance.readerId,
      'messageId': instance.messageId,
      'count': instance.count,
      'runtimeType': instance.$type,
    };

ChatEventReact _$ChatEventReactFromJson(Map<String, dynamic> json) =>
    ChatEventReact(
      conversationId: json['conversationId'] as String,
      messageId: json['messageId'] as String,
      reactions:
          (json['reactions'] as Map<String, dynamic>?)?.map(
            (k, e) => MapEntry(k, (e as num).toInt()),
          ) ??
          const <String, int>{},
      $type: json['runtimeType'] as String?,
    );

Map<String, dynamic> _$ChatEventReactToJson(ChatEventReact instance) =>
    <String, dynamic>{
      'conversationId': instance.conversationId,
      'messageId': instance.messageId,
      'reactions': instance.reactions,
      'runtimeType': instance.$type,
    };

ChatEventCallSignal _$ChatEventCallSignalFromJson(Map<String, dynamic> json) =>
    ChatEventCallSignal(
      signalType: json['signalType'] as String,
      data: json['data'] as Map<String, dynamic>,
      callType: json['callType'] as String? ?? 'audio',
      $type: json['runtimeType'] as String?,
    );

Map<String, dynamic> _$ChatEventCallSignalToJson(
  ChatEventCallSignal instance,
) => <String, dynamic>{
  'signalType': instance.signalType,
  'data': instance.data,
  'callType': instance.callType,
  'runtimeType': instance.$type,
};

_CommunityEvent _$CommunityEventFromJson(Map<String, dynamic> json) =>
    _CommunityEvent(
      id: json['id'] as String,
      communityId: json['community_id'] as String?,
      communityName: json['community_name'] as String? ?? '',
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      gymId: json['gym_id'] as String?,
      eventType: json['event_type'] as String? ?? 'in_person',
      location: json['location'] as String? ?? '',
      onlineUrl: json['online_url'] as String? ?? '',
      startDatetime: json['start_datetime'] as String,
      endDatetime: json['end_datetime'] as String,
      coverImageUrl: json['cover_image_url'] as String? ?? '',
      isFree: json['is_free'] as bool? ?? true,
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      spotsRemaining: (json['spots_remaining'] as num?)?.toInt(),
      isPublished: json['is_published'] as bool? ?? true,
      isCancelled: json['is_cancelled'] as bool? ?? false,
    );

Map<String, dynamic> _$CommunityEventToJson(_CommunityEvent instance) =>
    <String, dynamic>{
      'id': instance.id,
      'community_id': instance.communityId,
      'community_name': instance.communityName,
      'title': instance.title,
      'description': instance.description,
      'gym_id': instance.gymId,
      'event_type': instance.eventType,
      'location': instance.location,
      'online_url': instance.onlineUrl,
      'start_datetime': instance.startDatetime,
      'end_datetime': instance.endDatetime,
      'cover_image_url': instance.coverImageUrl,
      'is_free': instance.isFree,
      'capacity': instance.capacity,
      'spots_remaining': instance.spotsRemaining,
      'is_published': instance.isPublished,
      'is_cancelled': instance.isCancelled,
    };

_CommunityLive _$CommunityLiveFromJson(Map<String, dynamic> json) =>
    _CommunityLive(
      id: json['id'] as String,
      communityId: json['community_id'] as String?,
      communityName: json['community_name'] as String? ?? '',
      title: json['title'] as String,
      liveType: json['live_type'] as String? ?? 'buddy_circle',
      category: json['category'] as String? ?? '',
      access: json['access'] as String? ?? 'public',
      status: json['status'] as String? ?? 'scheduled',
      scheduledFor: json['scheduled_for'] as String?,
    );

Map<String, dynamic> _$CommunityLiveToJson(_CommunityLive instance) =>
    <String, dynamic>{
      'id': instance.id,
      'community_id': instance.communityId,
      'community_name': instance.communityName,
      'title': instance.title,
      'live_type': instance.liveType,
      'category': instance.category,
      'access': instance.access,
      'status': instance.status,
      'scheduled_for': instance.scheduledFor,
    };

_CommunitySchedule _$CommunityScheduleFromJson(Map<String, dynamic> json) =>
    _CommunitySchedule(
      id: json['id'] as String,
      communityId: json['community_id'] as String?,
      communityName: json['community_name'] as String? ?? '',
      gymId: json['gym_id'] as String?,
      title: json['title'] as String? ?? '',
      content: json['content'] as String? ?? '',
      activityType: json['activity_type'] as String? ?? 'other',
      customActivityType: json['custom_activity_type'] as String? ?? '',
      locationMode: json['location_mode'] as String? ?? 'in_house',
      startTime: json['start_time'] as String?,
      endTime: json['end_time'] as String?,
      recurrence: json['recurrence'] as String? ?? 'none',
      recurrenceDays:
          (json['recurrence_days'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const <int>[],
      maxSlots: (json['max_slots'] as num?)?.toInt() ?? 0,
      enrollmentCount: (json['enrollment_count'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$CommunityScheduleToJson(_CommunitySchedule instance) =>
    <String, dynamic>{
      'id': instance.id,
      'community_id': instance.communityId,
      'community_name': instance.communityName,
      'gym_id': instance.gymId,
      'title': instance.title,
      'content': instance.content,
      'activity_type': instance.activityType,
      'custom_activity_type': instance.customActivityType,
      'location_mode': instance.locationMode,
      'start_time': instance.startTime,
      'end_time': instance.endTime,
      'recurrence': instance.recurrence,
      'recurrence_days': instance.recurrenceDays,
      'max_slots': instance.maxSlots,
      'enrollment_count': instance.enrollmentCount,
    };
