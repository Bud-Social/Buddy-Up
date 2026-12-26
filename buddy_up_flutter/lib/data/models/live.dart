import 'package:freezed_annotation/freezed_annotation.dart';

part 'live.freezed.dart';
part 'live.g.dart';

@freezed
abstract class AgoraCredentials with _$AgoraCredentials {
  const factory AgoraCredentials({
    @JsonKey(name: 'app_id') required String appId,
    required String channel,
    String? token,
  }) = _AgoraCredentials;

  factory AgoraCredentials.fromJson(Map<String, dynamic> json) =>
      _$AgoraCredentialsFromJson(json);
}

@freezed
abstract class LiveKitCredentials with _$LiveKitCredentials {
  const factory LiveKitCredentials({
    required String url,
    required String room,
    required String token,
    @JsonKey(name: 'can_publish') @Default(false) bool canPublish,
  }) = _LiveKitCredentials;

  factory LiveKitCredentials.fromJson(Map<String, dynamic> json) =>
      _$LiveKitCredentialsFromJson(json);
}

@freezed
abstract class LiveCredentials with _$LiveCredentials {
  const factory LiveCredentials({
    required AgoraCredentials agora,
    required LiveKitCredentials livekit,
  }) = _LiveCredentials;

  factory LiveCredentials.fromJson(Map<String, dynamic> json) =>
      _$LiveCredentialsFromJson(json);
}

@freezed
abstract class BuddyLiveHost with _$BuddyLiveHost {
  const factory BuddyLiveHost({
    @JsonKey(name: 'user_id') @Default('') String userId,
    @Default('') String username,
    @JsonKey(name: 'display_name') @Default('') String displayName,
    @JsonKey(name: 'avatar_url') @Default('') String avatarUrl,
  }) = _BuddyLiveHost;

  factory BuddyLiveHost.fromJson(Map<String, dynamic> json) =>
      _$BuddyLiveHostFromJson(json);
}

/// A live category row from `GET /lives/categories/` (`{value,label,icon,color}`).
@freezed
abstract class LiveCategory with _$LiveCategory {
  const factory LiveCategory({
    @Default('') String value,
    @Default('') String label,
    @Default('') String icon,
    @Default('') String color,
  }) = _LiveCategory;

  factory LiveCategory.fromJson(Map<String, dynamic> json) =>
      _$LiveCategoryFromJson(json);
}

@freezed
abstract class BuddyLive with _$BuddyLive {
  const factory BuddyLive({
    required String id,
    required BuddyLiveHost host,
    @Default('') String title,
    @JsonKey(name: 'audience_note') @Default('') String audienceNote,
    @JsonKey(name: 'live_type') @Default('open_sweat') String liveType,
    @JsonKey(name: 'media_mode') @Default('host_video') String mediaMode,
    @Default('') String category,
    @JsonKey(name: 'content_rating') @Default('general') String contentRating,
    @Default('public') String access,
    @Default('scheduled') String status,
    @JsonKey(name: 'started_at') String? startedAt,
    @JsonKey(name: 'ended_at') String? endedAt,
    @JsonKey(name: 'viewer_peak') @Default(0) int viewerPeak,
    @JsonKey(name: 'viewer_count') @Default(0) int viewerCount,
    @JsonKey(name: 'replay_url') @Default('') String replayUrl,
    @JsonKey(name: 'replay_saved') @Default(false) bool replaySaved,
    @JsonKey(name: 'mux_playback_id') String? muxPlaybackId,
    @JsonKey(name: 'scheduled_for') String? scheduledFor,
    @JsonKey(name: 'is_recurring') @Default(false) bool isRecurring,
    @JsonKey(name: 'equipment_list')
    @Default(<String>[])
    List<String> equipmentList,
    @JsonKey(name: 'has_rsvped') @Default(false) bool hasRsvped,
    @JsonKey(name: 'rsvp_count') @Default(0) int rsvpCount,
    @JsonKey(name: 'rsvp_reminder_minutes') int? rsvpReminderMinutes,
    @JsonKey(name: 'artifact_fee') Map<String, dynamic>? artifactFee,
    @JsonKey(name: 'recording_consent') String? recordingConsent,
    @JsonKey(name: 'recording_status') @Default('') String recordingStatus,
    @JsonKey(name: 'mux_status') @Default('') String muxStatus,
    @JsonKey(name: 'watermarked_replay_url')
    @Default('')
    String watermarkedReplayUrl,
    @JsonKey(name: 'watermark_status') @Default('') String watermarkStatus,
    @JsonKey(name: 'gym_id') String? gymId,
    @JsonKey(name: 'created_at') @Default('') String createdAt,
  }) = _BuddyLive;

  factory BuddyLive.fromJson(Map<String, dynamic> json) =>
      _$BuddyLiveFromJson(json);
}

@freezed
abstract class CoHost with _$CoHost {
  const factory CoHost({
    @JsonKey(name: 'user_id') @Default('') String userId,
    @JsonKey(name: 'display_name') @Default('') String displayName,
    @JsonKey(name: 'avatar_url') @Default('') String avatarUrl,
  }) = _CoHost;

  factory CoHost.fromJson(Map<String, dynamic> json) => _$CoHostFromJson(json);
}

@freezed
abstract class GiftInfo with _$GiftInfo {
  const factory GiftInfo({
    required String txId,
    required String artifactType,
    required int quantity,
    required String senderId,
    required String senderName,
    required int total,
  }) = _GiftInfo;

  factory GiftInfo.fromJson(Map<String, dynamic> json) =>
      _$GiftInfoFromJson(json);
}

@freezed
abstract class AttendeeInfo with _$AttendeeInfo {
  const factory AttendeeInfo({
    required String id,
    @JsonKey(name: 'display_name') required String displayName,
    @JsonKey(name: 'avatar_url') required String avatarUrl,
    @Default(false) bool isSpeaking,
    @Default(true) bool hasMicOn,
    @Default(true) bool hasVideoOn,
    @Default(false) bool isLocal,
    @Default(0) double audioLevel,
  }) = _AttendeeInfo;

  factory AttendeeInfo.fromJson(Map<String, dynamic> json) =>
      _$AttendeeInfoFromJson(json);
}

@freezed
abstract class LiveRoomData with _$LiveRoomData {
  const factory LiveRoomData({
    required LiveCredentials credentials,
    @JsonKey(name: 'live_type') @Default('') String liveType,
    @JsonKey(name: 'media_mode') @Default('host_video') String mediaMode,
    @JsonKey(name: 'audience_note') @Default('') String audienceNote,
    @Default('') String title,
    @JsonKey(name: 'host_name') @Default('') String hostName,
    @JsonKey(name: 'host_user_id') @Default('') String hostUserId,
    @JsonKey(name: 'host_avatar') @Default('') String hostAvatar,
    @Default('') String status,
    @JsonKey(name: 'viewer_count') @Default(0) int viewerCount,
    @JsonKey(name: 'recording_status') @Default('') String recordingStatus,
    @JsonKey(name: 'co_hosts') @Default(<CoHost>[]) List<CoHost> coHosts,
  }) = _LiveRoomData;

  factory LiveRoomData.fromJson(Map<String, dynamic> json) =>
      _$LiveRoomDataFromJson(json);
}

@freezed
abstract class StartLivePayload with _$StartLivePayload {
  const factory StartLivePayload({
    @Default('') String title,
    @JsonKey(name: 'live_type') @Default('open_sweat') String liveType,
    @JsonKey(name: 'media_mode') @Default('host_video') String mediaMode,
    @JsonKey(name: 'audience_note') @Default('') String audienceNote,
    @Default('strength') String category,
    @JsonKey(name: 'content_rating') @Default('general') String contentRating,
    @Default('public') String access,
    @JsonKey(name: 'gym_id') String? gymId,
    @JsonKey(name: 'scheduled_for') String? scheduledFor,
    @JsonKey(name: 'is_recurring') @Default(false) bool isRecurring,
    @JsonKey(name: 'equipment_list')
    @Default(<String>[])
    List<String> equipmentList,
    @JsonKey(name: 'co_hosts') @Default(<String>[]) List<String> coHosts,
    @JsonKey(name: 'recording_consent') String? recordingConsent,
  }) = _StartLivePayload;

  factory StartLivePayload.fromJson(Map<String, dynamic> json) =>
      _$StartLivePayloadFromJson(json);
}

@freezed
abstract class RandomDropPayload with _$RandomDropPayload {
  const factory RandomDropPayload({
    required String activityType,
    required int duration,
    String? fee,
  }) = _RandomDropPayload;

  factory RandomDropPayload.fromJson(Map<String, dynamic> json) =>
      _$RandomDropPayloadFromJson(json);
}

@freezed
abstract class RandomDropStatus with _$RandomDropStatus {
  const factory RandomDropStatus({
    @Default('not_searching') String status,
    @JsonKey(name: 'timeout_seconds') @Default(0) int timeoutSeconds,
    @JsonKey(name: 'live_id') String? liveId,
    LiveCredentials? credentials,
  }) = _RandomDropStatus;

  factory RandomDropStatus.fromJson(Map<String, dynamic> json) =>
      _$RandomDropStatusFromJson(json);
}

@freezed
abstract class JoinLiveResponse with _$JoinLiveResponse {
  const factory JoinLiveResponse({
    required LiveCredentials credentials,
    @Default('') String liveType,
    @Default('') String hostName,
  }) = _JoinLiveResponse;

  factory JoinLiveResponse.fromJson(Map<String, dynamic> json) =>
      _$JoinLiveResponseFromJson(json);
}

@freezed
abstract class StartLiveResponse with _$StartLiveResponse {
  const factory StartLiveResponse({
    required BuddyLive live,
    required LiveCredentials credentials,
  }) = _StartLiveResponse;

  factory StartLiveResponse.fromJson(Map<String, dynamic> json) =>
      _$StartLiveResponseFromJson(json);
}
