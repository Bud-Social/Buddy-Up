// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'live.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_AgoraCredentials _$AgoraCredentialsFromJson(Map<String, dynamic> json) =>
    _AgoraCredentials(
      appId: json['app_id'] as String,
      channel: json['channel'] as String,
      token: json['token'] as String?,
    );

Map<String, dynamic> _$AgoraCredentialsToJson(_AgoraCredentials instance) =>
    <String, dynamic>{
      'app_id': instance.appId,
      'channel': instance.channel,
      'token': instance.token,
    };

_LiveKitCredentials _$LiveKitCredentialsFromJson(Map<String, dynamic> json) =>
    _LiveKitCredentials(
      url: json['url'] as String,
      room: json['room'] as String,
      token: json['token'] as String,
      canPublish: json['can_publish'] as bool? ?? false,
    );

Map<String, dynamic> _$LiveKitCredentialsToJson(_LiveKitCredentials instance) =>
    <String, dynamic>{
      'url': instance.url,
      'room': instance.room,
      'token': instance.token,
      'can_publish': instance.canPublish,
    };

_LiveCredentials _$LiveCredentialsFromJson(Map<String, dynamic> json) =>
    _LiveCredentials(
      agora: AgoraCredentials.fromJson(json['agora'] as Map<String, dynamic>),
      livekit: LiveKitCredentials.fromJson(
        json['livekit'] as Map<String, dynamic>,
      ),
    );

Map<String, dynamic> _$LiveCredentialsToJson(_LiveCredentials instance) =>
    <String, dynamic>{'agora': instance.agora, 'livekit': instance.livekit};

_BuddyLiveHost _$BuddyLiveHostFromJson(Map<String, dynamic> json) =>
    _BuddyLiveHost(
      userId: json['user_id'] as String? ?? '',
      username: json['username'] as String? ?? '',
      displayName: json['display_name'] as String? ?? '',
      avatarUrl: json['avatar_url'] as String? ?? '',
    );

Map<String, dynamic> _$BuddyLiveHostToJson(_BuddyLiveHost instance) =>
    <String, dynamic>{
      'user_id': instance.userId,
      'username': instance.username,
      'display_name': instance.displayName,
      'avatar_url': instance.avatarUrl,
    };

_LiveCategory _$LiveCategoryFromJson(Map<String, dynamic> json) =>
    _LiveCategory(
      value: json['value'] as String? ?? '',
      label: json['label'] as String? ?? '',
      icon: json['icon'] as String? ?? '',
      color: json['color'] as String? ?? '',
    );

Map<String, dynamic> _$LiveCategoryToJson(_LiveCategory instance) =>
    <String, dynamic>{
      'value': instance.value,
      'label': instance.label,
      'icon': instance.icon,
      'color': instance.color,
    };

_BuddyLive _$BuddyLiveFromJson(Map<String, dynamic> json) => _BuddyLive(
  id: json['id'] as String,
  host: BuddyLiveHost.fromJson(json['host'] as Map<String, dynamic>),
  title: json['title'] as String? ?? '',
  audienceNote: json['audience_note'] as String? ?? '',
  liveType: json['live_type'] as String? ?? 'open_sweat',
  mediaMode: json['media_mode'] as String? ?? 'host_video',
  category: json['category'] as String? ?? '',
  contentRating: json['content_rating'] as String? ?? 'general',
  access: json['access'] as String? ?? 'public',
  status: json['status'] as String? ?? 'scheduled',
  startedAt: json['started_at'] as String?,
  endedAt: json['ended_at'] as String?,
  viewerPeak: (json['viewer_peak'] as num?)?.toInt() ?? 0,
  viewerCount: (json['viewer_count'] as num?)?.toInt() ?? 0,
  replayUrl: json['replay_url'] as String? ?? '',
  replaySaved: json['replay_saved'] as bool? ?? false,
  muxPlaybackId: json['mux_playback_id'] as String?,
  scheduledFor: json['scheduled_for'] as String?,
  isRecurring: json['is_recurring'] as bool? ?? false,
  equipmentList:
      (json['equipment_list'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const <String>[],
  hasRsvped: json['has_rsvped'] as bool? ?? false,
  rsvpCount: (json['rsvp_count'] as num?)?.toInt() ?? 0,
  rsvpReminderMinutes: (json['rsvp_reminder_minutes'] as num?)?.toInt(),
  artifactFee: json['artifact_fee'] as Map<String, dynamic>?,
  recordingConsent: json['recording_consent'] as String?,
  recordingStatus: json['recording_status'] as String? ?? '',
  muxStatus: json['mux_status'] as String? ?? '',
  watermarkedReplayUrl: json['watermarked_replay_url'] as String? ?? '',
  watermarkStatus: json['watermark_status'] as String? ?? '',
  gymId: json['gym_id'] as String?,
  createdAt: json['created_at'] as String? ?? '',
);

Map<String, dynamic> _$BuddyLiveToJson(_BuddyLive instance) =>
    <String, dynamic>{
      'id': instance.id,
      'host': instance.host,
      'title': instance.title,
      'audience_note': instance.audienceNote,
      'live_type': instance.liveType,
      'media_mode': instance.mediaMode,
      'category': instance.category,
      'content_rating': instance.contentRating,
      'access': instance.access,
      'status': instance.status,
      'started_at': instance.startedAt,
      'ended_at': instance.endedAt,
      'viewer_peak': instance.viewerPeak,
      'viewer_count': instance.viewerCount,
      'replay_url': instance.replayUrl,
      'replay_saved': instance.replaySaved,
      'mux_playback_id': instance.muxPlaybackId,
      'scheduled_for': instance.scheduledFor,
      'is_recurring': instance.isRecurring,
      'equipment_list': instance.equipmentList,
      'has_rsvped': instance.hasRsvped,
      'rsvp_count': instance.rsvpCount,
      'rsvp_reminder_minutes': instance.rsvpReminderMinutes,
      'artifact_fee': instance.artifactFee,
      'recording_consent': instance.recordingConsent,
      'recording_status': instance.recordingStatus,
      'mux_status': instance.muxStatus,
      'watermarked_replay_url': instance.watermarkedReplayUrl,
      'watermark_status': instance.watermarkStatus,
      'gym_id': instance.gymId,
      'created_at': instance.createdAt,
    };

_CoHost _$CoHostFromJson(Map<String, dynamic> json) => _CoHost(
  userId: json['user_id'] as String? ?? '',
  displayName: json['display_name'] as String? ?? '',
  avatarUrl: json['avatar_url'] as String? ?? '',
);

Map<String, dynamic> _$CoHostToJson(_CoHost instance) => <String, dynamic>{
  'user_id': instance.userId,
  'display_name': instance.displayName,
  'avatar_url': instance.avatarUrl,
};

_GiftInfo _$GiftInfoFromJson(Map<String, dynamic> json) => _GiftInfo(
  txId: json['txId'] as String,
  artifactType: json['artifactType'] as String,
  quantity: (json['quantity'] as num).toInt(),
  senderId: json['senderId'] as String,
  senderName: json['senderName'] as String,
  total: (json['total'] as num).toInt(),
);

Map<String, dynamic> _$GiftInfoToJson(_GiftInfo instance) => <String, dynamic>{
  'txId': instance.txId,
  'artifactType': instance.artifactType,
  'quantity': instance.quantity,
  'senderId': instance.senderId,
  'senderName': instance.senderName,
  'total': instance.total,
};

_AttendeeInfo _$AttendeeInfoFromJson(Map<String, dynamic> json) =>
    _AttendeeInfo(
      id: json['id'] as String,
      displayName: json['display_name'] as String,
      avatarUrl: json['avatar_url'] as String,
      isSpeaking: json['isSpeaking'] as bool? ?? false,
      hasMicOn: json['hasMicOn'] as bool? ?? true,
      hasVideoOn: json['hasVideoOn'] as bool? ?? true,
      isLocal: json['isLocal'] as bool? ?? false,
      audioLevel: (json['audioLevel'] as num?)?.toDouble() ?? 0,
    );

Map<String, dynamic> _$AttendeeInfoToJson(_AttendeeInfo instance) =>
    <String, dynamic>{
      'id': instance.id,
      'display_name': instance.displayName,
      'avatar_url': instance.avatarUrl,
      'isSpeaking': instance.isSpeaking,
      'hasMicOn': instance.hasMicOn,
      'hasVideoOn': instance.hasVideoOn,
      'isLocal': instance.isLocal,
      'audioLevel': instance.audioLevel,
    };

_LiveRoomData _$LiveRoomDataFromJson(Map<String, dynamic> json) =>
    _LiveRoomData(
      credentials: LiveCredentials.fromJson(
        json['credentials'] as Map<String, dynamic>,
      ),
      liveType: json['live_type'] as String? ?? '',
      mediaMode: json['media_mode'] as String? ?? 'host_video',
      audienceNote: json['audience_note'] as String? ?? '',
      title: json['title'] as String? ?? '',
      hostName: json['host_name'] as String? ?? '',
      hostUserId: json['host_user_id'] as String? ?? '',
      hostAvatar: json['host_avatar'] as String? ?? '',
      status: json['status'] as String? ?? '',
      viewerCount: (json['viewer_count'] as num?)?.toInt() ?? 0,
      recordingStatus: json['recording_status'] as String? ?? '',
      coHosts:
          (json['co_hosts'] as List<dynamic>?)
              ?.map((e) => CoHost.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <CoHost>[],
    );

Map<String, dynamic> _$LiveRoomDataToJson(_LiveRoomData instance) =>
    <String, dynamic>{
      'credentials': instance.credentials,
      'live_type': instance.liveType,
      'media_mode': instance.mediaMode,
      'audience_note': instance.audienceNote,
      'title': instance.title,
      'host_name': instance.hostName,
      'host_user_id': instance.hostUserId,
      'host_avatar': instance.hostAvatar,
      'status': instance.status,
      'viewer_count': instance.viewerCount,
      'recording_status': instance.recordingStatus,
      'co_hosts': instance.coHosts,
    };

_StartLivePayload _$StartLivePayloadFromJson(Map<String, dynamic> json) =>
    _StartLivePayload(
      title: json['title'] as String? ?? '',
      liveType: json['live_type'] as String? ?? 'open_sweat',
      mediaMode: json['media_mode'] as String? ?? 'host_video',
      audienceNote: json['audience_note'] as String? ?? '',
      category: json['category'] as String? ?? 'strength',
      contentRating: json['content_rating'] as String? ?? 'general',
      access: json['access'] as String? ?? 'public',
      gymId: json['gym_id'] as String?,
      scheduledFor: json['scheduled_for'] as String?,
      isRecurring: json['is_recurring'] as bool? ?? false,
      equipmentList:
          (json['equipment_list'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const <String>[],
      coHosts:
          (json['co_hosts'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const <String>[],
      recordingConsent: json['recording_consent'] as String?,
    );

Map<String, dynamic> _$StartLivePayloadToJson(_StartLivePayload instance) =>
    <String, dynamic>{
      'title': instance.title,
      'live_type': instance.liveType,
      'media_mode': instance.mediaMode,
      'audience_note': instance.audienceNote,
      'category': instance.category,
      'content_rating': instance.contentRating,
      'access': instance.access,
      'gym_id': instance.gymId,
      'scheduled_for': instance.scheduledFor,
      'is_recurring': instance.isRecurring,
      'equipment_list': instance.equipmentList,
      'co_hosts': instance.coHosts,
      'recording_consent': instance.recordingConsent,
    };

_RandomDropPayload _$RandomDropPayloadFromJson(Map<String, dynamic> json) =>
    _RandomDropPayload(
      activityType: json['activityType'] as String,
      duration: (json['duration'] as num).toInt(),
      fee: json['fee'] as String?,
    );

Map<String, dynamic> _$RandomDropPayloadToJson(_RandomDropPayload instance) =>
    <String, dynamic>{
      'activityType': instance.activityType,
      'duration': instance.duration,
      'fee': instance.fee,
    };

_RandomDropStatus _$RandomDropStatusFromJson(Map<String, dynamic> json) =>
    _RandomDropStatus(
      status: json['status'] as String? ?? 'not_searching',
      timeoutSeconds: (json['timeout_seconds'] as num?)?.toInt() ?? 0,
      liveId: json['live_id'] as String?,
      credentials: json['credentials'] == null
          ? null
          : LiveCredentials.fromJson(
              json['credentials'] as Map<String, dynamic>,
            ),
    );

Map<String, dynamic> _$RandomDropStatusToJson(_RandomDropStatus instance) =>
    <String, dynamic>{
      'status': instance.status,
      'timeout_seconds': instance.timeoutSeconds,
      'live_id': instance.liveId,
      'credentials': instance.credentials,
    };

_JoinLiveResponse _$JoinLiveResponseFromJson(Map<String, dynamic> json) =>
    _JoinLiveResponse(
      credentials: LiveCredentials.fromJson(
        json['credentials'] as Map<String, dynamic>,
      ),
      liveType: json['liveType'] as String? ?? '',
      hostName: json['hostName'] as String? ?? '',
    );

Map<String, dynamic> _$JoinLiveResponseToJson(_JoinLiveResponse instance) =>
    <String, dynamic>{
      'credentials': instance.credentials,
      'liveType': instance.liveType,
      'hostName': instance.hostName,
    };

_StartLiveResponse _$StartLiveResponseFromJson(Map<String, dynamic> json) =>
    _StartLiveResponse(
      live: BuddyLive.fromJson(json['live'] as Map<String, dynamic>),
      credentials: LiveCredentials.fromJson(
        json['credentials'] as Map<String, dynamic>,
      ),
    );

Map<String, dynamic> _$StartLiveResponseToJson(_StartLiveResponse instance) =>
    <String, dynamic>{
      'live': instance.live,
      'credentials': instance.credentials,
    };
