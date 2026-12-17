import 'package:freezed_annotation/freezed_annotation.dart';

part 'gym.freezed.dart';
part 'gym.g.dart';

// Backend speaks snake_case (plain DRF JSONRenderer). These helpers keep
// parsing tolerant: ids may arrive as int, counts/ratings as strings,
// booleans as "true"/"false", nested maps as Map<dynamic, dynamic>, and
// optional text fields as null. A single `as String` / `as num` cast on any
// of those used to crash the whole members/reviews/feed tab.
String _str(dynamic v) => v?.toString() ?? '';
String _strId(dynamic v) => v?.toString() ?? '';
String? _optStr(dynamic v) => v?.toString();
String? _optStrId(dynamic v) => v?.toString();
dynamic _idToJson(String s) => int.tryParse(s) ?? s;
List<dynamic> _idsToJson(List<String> ids) =>
    ids.map(_idToJson).toList(growable: false);
double? _optDouble(dynamic v) => v == null
    ? null
    : (v is num ? v.toDouble() : double.tryParse(v.toString()));
int _int(dynamic v) =>
    v is num ? v.toInt() : (int.tryParse(v?.toString() ?? '') ?? 0);
int? _optInt(dynamic v) =>
    v == null ? null : (v is num ? v.toInt() : int.tryParse(v.toString()));
bool _bool(dynamic v) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  final s = v?.toString().toLowerCase().trim();
  return s == 'true' || s == '1' || s == 'yes';
}

String _orDefault(dynamic v, String fallback) {
  final s = v?.toString() ?? '';
  return s.isEmpty ? fallback : s;
}

String _rating(dynamic v) => _orDefault(v, 'general');
String _accessType(dynamic v) => _orDefault(v, 'public');
String _subscriptionType(dynamic v) => _orDefault(v, 'free');
String _tier(dynamic v) => _orDefault(v, 'regular');
String _gymType(dynamic v) => _orDefault(v, 'standard');
String _memberRole(dynamic v) => _orDefault(v, 'member');
String _pendingStatus(dynamic v) => _orDefault(v, 'pending');
String _visibility(dynamic v) => _orDefault(v, 'public');
String _eventType(dynamic v) => _orDefault(v, 'in_person');
String _registrationStatus(dynamic v) => _orDefault(v, 'unverified');
String _verificationStatus(dynamic v) => _orDefault(v, 'none');

List<String> _strList(dynamic v) => v is List
    ? v.map((e) => e?.toString() ?? '').where((e) => e.isNotEmpty).toList()
    : const <String>[];
List<int> _intList(dynamic v) =>
    v is List ? v.map(_int).toList() : const <int>[];
Map<String, int> _intMap(dynamic v) => v is Map
    ? v.map((k, e) => MapEntry(k.toString(), _int(e)))
    : const <String, int>{};
Map<String, dynamic> _dynMap(dynamic v) => v is Map
    ? v.map((k, e) => MapEntry(k.toString(), e))
    : const <String, dynamic>{};

MemberData _memberData(dynamic v) => v is Map
    ? MemberData.fromJson(Map<String, dynamic>.from(v))
    : const MemberData(
        userId: '',
        username: '',
        displayName: '',
        avatarUrl: '',
      );
MemberData? _optMemberData(dynamic v) => v is Map ? _memberData(v) : null;

@freezed
abstract class OwnerData with _$OwnerData {
  const factory OwnerData({
    @JsonKey(name: 'user_id', fromJson: _strId) required String userId,
    @JsonKey(fromJson: _str) required String username,
    @JsonKey(name: 'display_name', fromJson: _str) required String displayName,
    @JsonKey(name: 'avatar_url', fromJson: _str) required String avatarUrl,
    @JsonKey(fromJson: _str) required String role,
  }) = _OwnerData;

  factory OwnerData.fromJson(Map<String, dynamic> json) =>
      _$OwnerDataFromJson(json);
}

@freezed
abstract class MemberData with _$MemberData {
  const factory MemberData({
    @JsonKey(name: 'user_id', fromJson: _strId) required String userId,
    @JsonKey(fromJson: _str) required String username,
    @JsonKey(name: 'display_name', fromJson: _str) required String displayName,
    @JsonKey(name: 'avatar_url', fromJson: _str) required String avatarUrl,
    @JsonKey(name: 'verification_status', fromJson: _verificationStatus)
    @Default('none')
    String verificationStatus,
  }) = _MemberData;

  factory MemberData.fromJson(Map<String, dynamic> json) =>
      _$MemberDataFromJson(json);
}

@freezed
abstract class GymCategory with _$GymCategory {
  const factory GymCategory({
    @JsonKey(fromJson: _strId, toJson: _idToJson) required String id,
    @JsonKey(fromJson: _str) required String name,
    @JsonKey(name: 'display_name', fromJson: _str) required String displayName,
    @JsonKey(fromJson: _str) @Default('') String icon,
    @JsonKey(name: 'is_active', fromJson: _bool) @Default(true) bool isActive,
  }) = _GymCategory;

  factory GymCategory.fromJson(Map<String, dynamic> json) =>
      _$GymCategoryFromJson(json);
}

@freezed
abstract class GymCategoryPricing with _$GymCategoryPricing {
  const factory GymCategoryPricing({
    @JsonKey(fromJson: _optStr) String? id,
    @JsonKey(fromJson: _strId, toJson: _idToJson) required String category,
    @JsonKey(name: 'category_name', fromJson: _optStr) String? categoryName,
    @JsonKey(name: 'fee_per_day', fromJson: _optDouble) double? feePerDay,
    @JsonKey(name: 'fee_per_week', fromJson: _optDouble) double? feePerWeek,
    @JsonKey(name: 'fee_per_month', fromJson: _optDouble) double? feePerMonth,
    @JsonKey(name: 'fee_per_year', fromJson: _optDouble) double? feePerYear,
    @JsonKey(name: 'is_free', fromJson: _bool) @Default(false) bool isFree,
  }) = _GymCategoryPricing;

  factory GymCategoryPricing.fromJson(Map<String, dynamic> json) =>
      _$GymCategoryPricingFromJson(json);
}

@freezed
abstract class FollowedMember with _$FollowedMember {
  const factory FollowedMember({
    @JsonKey(name: 'user_id', fromJson: _strId) required String userId,
    @JsonKey(fromJson: _str) required String username,
    @JsonKey(name: 'display_name', fromJson: _str) required String displayName,
    @JsonKey(name: 'avatar_url', fromJson: _str) required String avatarUrl,
  }) = _FollowedMember;

  factory FollowedMember.fromJson(Map<String, dynamic> json) =>
      _$FollowedMemberFromJson(json);
}

@freezed
abstract class LocationSummary with _$LocationSummary {
  const factory LocationSummary({
    @JsonKey(name: 'has_physical', fromJson: _bool)
    @Default(false)
    bool hasPhysical,
    @JsonKey(name: 'venue_count', fromJson: _int) @Default(0) int venueCount,
    @JsonKey(fromJson: _strList) @Default(<String>[]) List<String> cities,
    @JsonKey(name: 'nearest_km', fromJson: _optDouble)
    @Default(null)
    double? nearestKm,
  }) = _LocationSummary;

  factory LocationSummary.fromJson(Map<String, dynamic> json) =>
      _$LocationSummaryFromJson(json);
}

@freezed
abstract class GymVenue with _$GymVenue {
  const factory GymVenue({
    @JsonKey(fromJson: _optStrId, includeIfNull: false) String? id,
    @JsonKey(fromJson: _str) @Default('') String name,
    @JsonKey(fromJson: _str) @Default('') String address,
    @JsonKey(fromJson: _str) @Default('') String city,
    @JsonKey(fromJson: _str) @Default('') String country,
    @JsonKey(fromJson: _optDouble, includeIfNull: false) double? latitude,
    @JsonKey(fromJson: _optDouble, includeIfNull: false) double? longitude,
  }) = _GymVenue;

  factory GymVenue.fromJson(Map<String, dynamic> json) =>
      _$GymVenueFromJson(json);
}

@freezed
abstract class GymService with _$GymService {
  const factory GymService({
    @JsonKey(fromJson: _optStrId, includeIfNull: false) String? id,
    @JsonKey(fromJson: _str) @Default('') String name,
    @JsonKey(fromJson: _str) @Default('') String description,
    @JsonKey(name: 'price_artifacts', fromJson: _intMap)
    @Default(<String, int>{})
    Map<String, int> priceArtifacts,
    @JsonKey(name: 'price_currency', fromJson: _optStr, includeIfNull: false)
    String? priceCurrency,
    @JsonKey(
      name: 'price_amount_minor',
      fromJson: _optInt,
      includeIfNull: false,
    )
    int? priceAmountMinor,
    @JsonKey(name: 'duration_minutes', fromJson: _optInt, includeIfNull: false)
    int? durationMinutes,
  }) = _GymService;

  factory GymService.fromJson(Map<String, dynamic> json) =>
      _$GymServiceFromJson(json);
}

/// Create-payload pickup station application (`pickup_station: {apply, name}`).
@freezed
abstract class GymPickupStationRequest with _$GymPickupStationRequest {
  const factory GymPickupStationRequest({
    @JsonKey(fromJson: _bool) @Default(false) bool apply,
    @JsonKey(fromJson: _str) @Default('') String name,
  }) = _GymPickupStationRequest;

  factory GymPickupStationRequest.fromJson(Map<String, dynamic> json) =>
      _$GymPickupStationRequestFromJson(json);
}

@freezed
abstract class Gym with _$Gym {
  const factory Gym({
    @JsonKey(fromJson: _strId) required String id,
    @JsonKey(fromJson: _str) required String name,
    @JsonKey(fromJson: _str) required String handle,
    @JsonKey(fromJson: _str) @Default('') String description,
    @JsonKey(name: 'logoUrl', fromJson: _str) @Default('') String logoUrl,
    @JsonKey(name: 'coverUrl', fromJson: _str) @Default('') String coverUrl,
    @JsonKey(fromJson: _str) @Default('') String category,
    @JsonKey(name: 'content_rating', fromJson: _rating)
    @Default('general')
    String contentRating,
    @Default(<GymCategory>[]) List<GymCategory> categories,
    @JsonKey(name: 'access_type', fromJson: _accessType)
    @Default('public')
    String accessType,
    @JsonKey(name: 'subscription_type', fromJson: _subscriptionType)
    @Default('free')
    String subscriptionType,
    @JsonKey(name: 'tier', fromJson: _tier) @Default('regular') String tier,
    @JsonKey(name: 'gym_type', fromJson: _gymType)
    @Default('standard')
    String gymType,
    @JsonKey(name: 'member_limit', fromJson: _optInt) int? memberLimit,
    @JsonKey(name: 'allow_member_posts', fromJson: _bool)
    @Default(false)
    bool allowMemberPosts,
    @JsonKey(name: 'can_post', fromJson: _optBool) bool? canPost,
    @JsonKey(fromJson: _serviceList)
    @Default(<GymService>[])
    List<GymService> services,
    @JsonKey(fromJson: _venueList) @Default(<GymVenue>[]) List<GymVenue> venues,
    @JsonKey(name: 'pickup_station_status', fromJson: _optStr)
    String? pickupStationStatus,
    @JsonKey(name: 'online_capacity', fromJson: _int)
    @Default(0)
    int onlineCapacity,
    @JsonKey(name: 'physical_capacity', fromJson: _int)
    @Default(0)
    int physicalCapacity,
    @JsonKey(name: 'currently_serving', fromJson: _int)
    @Default(0)
    int currentlyServing,
    @JsonKey(name: 'is_verified', fromJson: _bool)
    @Default(false)
    bool isVerified,
    @JsonKey(name: 'is_reviews_enabled', fromJson: _bool)
    @Default(true)
    bool isReviewsEnabled,
    @JsonKey(name: 'is_donations_enabled', fromJson: _bool)
    @Default(false)
    bool isDonationsEnabled,
    @JsonKey(name: 'average_rating', fromJson: _optDouble)
    double? averageRating,
    @JsonKey(name: 'review_count', fromJson: _int) @Default(0) int reviewCount,
    @JsonKey(name: 'recent_reviewers')
    @Default(<MemberData>[])
    List<MemberData> recentReviewers,
    @JsonKey(fromJson: _strList) @Default(<String>[]) List<String> rules,
    @JsonKey(fromJson: _strList) @Default(<String>[]) List<String> tags,
    @JsonKey(name: 'member_count', fromJson: _int) @Default(0) int memberCount,
    @JsonKey(name: 'active_today', fromJson: _int) @Default(0) int activeToday,
    @JsonKey(name: 'location_city', fromJson: _str)
    @Default('')
    String locationCity,
    @JsonKey(name: 'location_country', fromJson: _str)
    @Default('')
    String locationCountry,
    @JsonKey(name: 'delivery_modes', fromJson: _strList)
    @Default(<String>[])
    List<String> deliveryModes,
    @JsonKey(name: 'distance_km', fromJson: _optDouble) double? distanceKm,
    @JsonKey(name: 'owner_data')
    @Default(<OwnerData>[])
    List<OwnerData> ownerData,
    @JsonKey(name: 'membership_role', fromJson: _optStr) String? membershipRole,
    @JsonKey(name: 'is_member', fromJson: _bool) @Default(false) bool isMember,
    // Phase A: followed-member social proof + multi-location summary.
    @JsonKey(name: 'followed_members')
    @Default(<FollowedMember>[])
    List<FollowedMember> followedMembers,
    @JsonKey(name: 'followed_members_count', fromJson: _int)
    @Default(0)
    int followedMembersCount,
    @JsonKey(name: 'location_summary') LocationSummary? locationSummary,
    @JsonKey(name: 'registration_status', fromJson: _registrationStatus)
    @Default('unverified')
    String registrationStatus,
    @JsonKey(name: 'created_at', fromJson: _str) required String createdAt,
    @JsonKey(name: 'updated_at', fromJson: _optStr) String? updatedAt,
  }) = _Gym;

  factory Gym.fromJson(Map<String, dynamic> json) => _$GymFromJson(json);
}

bool? _optBool(dynamic v) => v == null ? null : _bool(v);
List<GymService> _serviceList(dynamic v) => v is List
    ? v
          .whereType<Map>()
          .map((e) => GymService.fromJson(Map<String, dynamic>.from(e)))
          .toList()
    : const <GymService>[];
List<GymVenue> _venueList(dynamic v) => v is List
    ? v
          .whereType<Map>()
          .map((e) => GymVenue.fromJson(Map<String, dynamic>.from(e)))
          .toList()
    : const <GymVenue>[];

@freezed
abstract class GymMembership with _$GymMembership {
  const factory GymMembership({
    @JsonKey(fromJson: _strId) required String id,
    @JsonKey(name: 'gym_id', fromJson: _strId) required String gymId,
    @JsonKey(name: 'member_id', fromJson: _strId) required String memberId,
    @JsonKey(fromJson: _memberRole) @Default('member') String role,
    @JsonKey(name: 'subscription_active', fromJson: _bool)
    @Default(false)
    bool subscriptionActive,
    @JsonKey(name: 'subscription_expires_at', fromJson: _optStr)
    String? subscriptionExpiresAt,
    @JsonKey(name: 'member_data', fromJson: _memberData)
    required MemberData memberData,
    @JsonKey(name: 'created_at', fromJson: _str) required String createdAt,
  }) = _GymMembership;

  factory GymMembership.fromJson(Map<String, dynamic> json) =>
      _$GymMembershipFromJson(json);
}

@freezed
abstract class JoinRequest with _$JoinRequest {
  const factory JoinRequest({
    @JsonKey(fromJson: _strId) required String id,
    @JsonKey(name: 'gym_id', fromJson: _strId) required String gymId,
    @JsonKey(fromJson: _strId) required String requester,
    @JsonKey(name: 'requester_data', fromJson: _memberData)
    required MemberData requesterData,
    @JsonKey(fromJson: _str) @Default('') String message,
    @JsonKey(fromJson: _pendingStatus) @Default('pending') String status,
    @JsonKey(name: 'reviewed_by', fromJson: _optStrId) String? reviewedBy,
    @JsonKey(name: 'reviewed_at', fromJson: _optStr) String? reviewedAt,
    @JsonKey(name: 'created_at', fromJson: _str) required String createdAt,
  }) = _JoinRequest;

  factory JoinRequest.fromJson(Map<String, dynamic> json) =>
      _$JoinRequestFromJson(json);
}

@freezed
abstract class GymInvite with _$GymInvite {
  const factory GymInvite({
    @JsonKey(fromJson: _strId) required String id,
    @JsonKey(name: 'gym_id', fromJson: _strId) required String gymId,
    @JsonKey(name: 'invited_user', fromJson: _strId)
    required String invitedUser,
    @JsonKey(name: 'invited_user_data', fromJson: _memberData)
    required MemberData invitedUserData,
    @JsonKey(name: 'invited_by', fromJson: _strId) required String invitedBy,
    @JsonKey(name: 'invited_by_data', fromJson: _dynMap)
    required Map<String, dynamic> invitedByData,
    @JsonKey(fromJson: _pendingStatus) @Default('pending') String status,
    @JsonKey(name: 'created_at', fromJson: _str) required String createdAt,
  }) = _GymInvite;

  factory GymInvite.fromJson(Map<String, dynamic> json) =>
      _$GymInviteFromJson(json);
}

@freezed
abstract class CityResult with _$CityResult {
  const factory CityResult({
    @JsonKey(name: 'place_id', fromJson: _strId) required String placeId,
    @JsonKey(fromJson: _str) required String city,
    @JsonKey(fromJson: _str) @Default('') String country,
    @JsonKey(fromJson: _str) required String description,
  }) = _CityResult;

  factory CityResult.fromJson(Map<String, dynamic> json) =>
      _$CityResultFromJson(json);
}

@freezed
abstract class GymSchedulePost with _$GymSchedulePost {
  const factory GymSchedulePost({
    @JsonKey(fromJson: _strId) required String id,
    @JsonKey(name: 'gym_id', fromJson: _strId) required String gymId,
    @JsonKey(fromJson: _strId) required String author,
    @JsonKey(name: 'author_data', fromJson: _memberData)
    required MemberData authorData,
    @JsonKey(fromJson: _str) @Default('') String title,
    @JsonKey(fromJson: _str) @Default('') String content,
    @JsonKey(name: 'activity_type', fromJson: _str)
    @Default('')
    String activityType,
    @JsonKey(name: 'custom_activity_type', fromJson: _str)
    @Default('')
    String customActivityType,
    @JsonKey(name: 'location_mode', fromJson: _str)
    @Default('')
    String locationMode,
    @JsonKey(name: 'start_time', fromJson: _optStr) String? startTime,
    @JsonKey(name: 'end_time', fromJson: _optStr) String? endTime,
    @JsonKey(fromJson: _optStr) String? recurrence,
    @JsonKey(name: 'recurrence_end_date', fromJson: _optStr)
    String? recurrenceEndDate,
    @JsonKey(name: 'recurrence_days', fromJson: _intList)
    List<int>? recurrenceDays,
    @JsonKey(name: 'max_slots', fromJson: _int) @Default(0) int maxSlots,
    @JsonKey(name: 'enrollment_count', fromJson: _int)
    @Default(0)
    int enrollmentCount,
    @JsonKey(name: 'is_enrolled', fromJson: _bool)
    @Default(false)
    bool isEnrolled,
    @JsonKey(name: 'created_at', fromJson: _str) required String createdAt,
  }) = _GymSchedulePost;

  factory GymSchedulePost.fromJson(Map<String, dynamic> json) =>
      _$GymSchedulePostFromJson(json);
}

@freezed
abstract class GymReview with _$GymReview {
  const factory GymReview({
    @JsonKey(fromJson: _strId) required String id,
    @JsonKey(name: 'gym_id', fromJson: _strId) required String gymId,
    @JsonKey(fromJson: _strId) required String reviewer,
    @JsonKey(name: 'reviewer_data', fromJson: _memberData)
    required MemberData reviewerData,
    @JsonKey(fromJson: _int) required int rating,
    @JsonKey(fromJson: _str) @Default('') String comment,
    @JsonKey(name: 'reply_text', fromJson: _str) @Default('') String replyText,
    @JsonKey(name: 'replied_by', fromJson: _optStrId) String? repliedBy,
    @JsonKey(name: 'replied_by_data', fromJson: _optMemberData)
    MemberData? repliedByData,
    @JsonKey(name: 'replied_at', fromJson: _optStr) String? repliedAt,
    @JsonKey(name: 'created_at', fromJson: _str) required String createdAt,
  }) = _GymReview;

  factory GymReview.fromJson(Map<String, dynamic> json) =>
      _$GymReviewFromJson(json);
}

@freezed
abstract class GymDonation with _$GymDonation {
  const factory GymDonation({
    @JsonKey(fromJson: _strId) required String id,
    @JsonKey(name: 'gym_id', fromJson: _strId) required String gymId,
    @JsonKey(fromJson: _strId) required String donor,
    @JsonKey(name: 'donor_data', fromJson: _memberData)
    required MemberData donorData,
    @JsonKey(fromJson: _str) required String amount,
    @JsonKey(fromJson: _str) @Default('') String message,
    @JsonKey(name: 'created_at', fromJson: _str) required String createdAt,
  }) = _GymDonation;

  factory GymDonation.fromJson(Map<String, dynamic> json) =>
      _$GymDonationFromJson(json);
}

@freezed
abstract class GymEvent with _$GymEvent {
  const factory GymEvent({
    @JsonKey(fromJson: _strId) required String id,
    @JsonKey(name: 'gym_id', fromJson: _optStrId) String? gymId,
    @JsonKey(fromJson: _str) required String title,
    @JsonKey(fromJson: _str) @Default('') String description,
    @JsonKey(name: 'start_datetime', fromJson: _optStr) String? startTime,
    @JsonKey(name: 'end_datetime', fromJson: _optStr) String? endTime,
    @JsonKey(fromJson: _str) @Default('') String location,
    @JsonKey(name: 'cover_image_url', fromJson: _str)
    @Default('')
    String coverImageUrl,
    @JsonKey(name: 'location_lat', fromJson: _optDouble) double? locationLat,
    @JsonKey(name: 'location_lng', fromJson: _optDouble) double? locationLng,
    @JsonKey(name: 'event_type', fromJson: _eventType)
    @Default('in_person')
    String eventType,
    @JsonKey(fromJson: _str) @Default('') String category,
    @JsonKey(fromJson: _int) @Default(0) int capacity,
    @JsonKey(name: 'attendee_count', fromJson: _int)
    @Default(0)
    int attendeeCount,
    @JsonKey(name: 'is_free', fromJson: _bool) @Default(true) bool isFree,
    @JsonKey(name: 'ticket_price_artifacts', fromJson: _intMap)
    @Default(<String, int>{})
    Map<String, int> ticketPriceArtifacts,
    @JsonKey(name: 'member_price_artifacts', fromJson: _intMapOrNull)
    Map<String, int>? memberPriceArtifacts,
    @JsonKey(name: 'non_member_price_artifacts', fromJson: _intMapOrNull)
    Map<String, int>? nonMemberPriceArtifacts,
    @JsonKey(name: 'gym_photo_roll', fromJson: _strList)
    @Default(<String>[])
    List<String> gymPhotoRoll,
    @JsonKey(fromJson: _visibility) @Default('public') String visibility,
    @JsonKey(name: 'is_registered', fromJson: _bool)
    @Default(false)
    bool isRegistered,
    @JsonKey(name: 'reminder_minutes') int? reminderMinutes,
    @JsonKey(name: 'spots_remaining', fromJson: _optInt) int? spotsRemaining,
    @JsonKey(name: 'created_at', fromJson: _optStr) String? createdAt,
  }) = _GymEvent;

  factory GymEvent.fromJson(Map<String, dynamic> json) =>
      _$GymEventFromJson(json);
}

Map<String, int>? _intMapOrNull(dynamic v) => v == null ? null : _intMap(v);

@freezed
abstract class CreateGymPayload with _$CreateGymPayload {
  const factory CreateGymPayload({
    required String name,
    required String handle,
    String? description,
    required String category,
    @JsonKey(name: 'content_rating') @Default('general') String contentRating,
    @JsonKey(name: 'category_ids', fromJson: _strList, toJson: _idsToJson)
    @Default(<String>[])
    List<String> categoryIds,
    @JsonKey(name: 'access_type') @Default('public') String accessType,
    @JsonKey(name: 'subscription_type')
    @Default('free')
    String subscriptionType,
    @JsonKey(name: 'tier') @Default('regular') String tier,
    @JsonKey(name: 'gym_type') @Default('standard') String gymType,
    @JsonKey(name: 'member_limit', includeIfNull: false) int? memberLimit,
    @JsonKey(name: 'allow_member_posts') @Default(true) bool allowMemberPosts,
    @JsonKey(name: 'online_capacity') @Default(0) int onlineCapacity,
    @JsonKey(name: 'physical_capacity') @Default(0) int physicalCapacity,
    @JsonKey(name: 'currently_serving') @Default(0) int currentlyServing,
    @JsonKey(name: 'location_city') String? locationCity,
    @JsonKey(name: 'location_country') String? locationCountry,
    @Default(<String>[]) List<String> rules,
    @Default(<String>[]) List<String> tags,
    @JsonKey(name: 'category_pricing')
    @Default(<GymCategoryPricing>[])
    List<GymCategoryPricing> categoryPricing,
    @JsonKey(includeIfNull: false) @Default(<GymVenue>[]) List<GymVenue> venues,
    @JsonKey(includeIfNull: false)
    @Default(<GymService>[])
    List<GymService> services,
    @JsonKey(name: 'pickup_station', includeIfNull: false)
    GymPickupStationRequest? pickupStation,
    @JsonKey(name: 'community_ids', fromJson: _strList, toJson: _idsToJson)
    @Default(<String>[])
    List<String> communityIds,
    @JsonKey(name: 'coach_user_ids', fromJson: _strList, toJson: _idsToJson)
    @Default(<String>[])
    List<String> coachUserIds,
  }) = _CreateGymPayload;

  factory CreateGymPayload.fromJson(Map<String, dynamic> json) =>
      _$CreateGymPayloadFromJson(json);
}
