// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'gym.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_OwnerData _$OwnerDataFromJson(Map<String, dynamic> json) => _OwnerData(
  userId: _strId(json['user_id']),
  username: _str(json['username']),
  displayName: _str(json['display_name']),
  avatarUrl: _str(json['avatar_url']),
  role: _str(json['role']),
);

Map<String, dynamic> _$OwnerDataToJson(_OwnerData instance) =>
    <String, dynamic>{
      'user_id': instance.userId,
      'username': instance.username,
      'display_name': instance.displayName,
      'avatar_url': instance.avatarUrl,
      'role': instance.role,
    };

_MemberData _$MemberDataFromJson(Map<String, dynamic> json) => _MemberData(
  userId: _strId(json['user_id']),
  username: _str(json['username']),
  displayName: _str(json['display_name']),
  avatarUrl: _str(json['avatar_url']),
  verificationStatus: json['verification_status'] == null
      ? 'none'
      : _verificationStatus(json['verification_status']),
);

Map<String, dynamic> _$MemberDataToJson(_MemberData instance) =>
    <String, dynamic>{
      'user_id': instance.userId,
      'username': instance.username,
      'display_name': instance.displayName,
      'avatar_url': instance.avatarUrl,
      'verification_status': instance.verificationStatus,
    };

_GymCategory _$GymCategoryFromJson(Map<String, dynamic> json) => _GymCategory(
  id: _strId(json['id']),
  name: _str(json['name']),
  displayName: _str(json['display_name']),
  icon: json['icon'] == null ? '' : _str(json['icon']),
  isActive: json['is_active'] == null ? true : _bool(json['is_active']),
);

Map<String, dynamic> _$GymCategoryToJson(_GymCategory instance) =>
    <String, dynamic>{
      'id': _idToJson(instance.id),
      'name': instance.name,
      'display_name': instance.displayName,
      'icon': instance.icon,
      'is_active': instance.isActive,
    };

_GymCategoryPricing _$GymCategoryPricingFromJson(Map<String, dynamic> json) =>
    _GymCategoryPricing(
      id: _optStr(json['id']),
      category: _strId(json['category']),
      categoryName: _optStr(json['category_name']),
      feePerDay: _optDouble(json['fee_per_day']),
      feePerWeek: _optDouble(json['fee_per_week']),
      feePerMonth: _optDouble(json['fee_per_month']),
      feePerYear: _optDouble(json['fee_per_year']),
      isFree: json['is_free'] == null ? false : _bool(json['is_free']),
    );

Map<String, dynamic> _$GymCategoryPricingToJson(_GymCategoryPricing instance) =>
    <String, dynamic>{
      'id': instance.id,
      'category': _idToJson(instance.category),
      'category_name': instance.categoryName,
      'fee_per_day': instance.feePerDay,
      'fee_per_week': instance.feePerWeek,
      'fee_per_month': instance.feePerMonth,
      'fee_per_year': instance.feePerYear,
      'is_free': instance.isFree,
    };

_FollowedMember _$FollowedMemberFromJson(Map<String, dynamic> json) =>
    _FollowedMember(
      userId: _strId(json['user_id']),
      username: _str(json['username']),
      displayName: _str(json['display_name']),
      avatarUrl: _str(json['avatar_url']),
    );

Map<String, dynamic> _$FollowedMemberToJson(_FollowedMember instance) =>
    <String, dynamic>{
      'user_id': instance.userId,
      'username': instance.username,
      'display_name': instance.displayName,
      'avatar_url': instance.avatarUrl,
    };

_LocationSummary _$LocationSummaryFromJson(
  Map<String, dynamic> json,
) => _LocationSummary(
  hasPhysical: json['has_physical'] == null
      ? false
      : _bool(json['has_physical']),
  venueCount: json['venue_count'] == null ? 0 : _int(json['venue_count']),
  cities: json['cities'] == null ? const <String>[] : _strList(json['cities']),
  nearestKm: json['nearest_km'] == null ? null : _optDouble(json['nearest_km']),
);

Map<String, dynamic> _$LocationSummaryToJson(_LocationSummary instance) =>
    <String, dynamic>{
      'has_physical': instance.hasPhysical,
      'venue_count': instance.venueCount,
      'cities': instance.cities,
      'nearest_km': instance.nearestKm,
    };

_GymVenue _$GymVenueFromJson(Map<String, dynamic> json) => _GymVenue(
  id: _optStrId(json['id']),
  name: json['name'] == null ? '' : _str(json['name']),
  address: json['address'] == null ? '' : _str(json['address']),
  city: json['city'] == null ? '' : _str(json['city']),
  country: json['country'] == null ? '' : _str(json['country']),
  latitude: _optDouble(json['latitude']),
  longitude: _optDouble(json['longitude']),
);

Map<String, dynamic> _$GymVenueToJson(_GymVenue instance) => <String, dynamic>{
  'id': ?instance.id,
  'name': instance.name,
  'address': instance.address,
  'city': instance.city,
  'country': instance.country,
  'latitude': ?instance.latitude,
  'longitude': ?instance.longitude,
};

_GymService _$GymServiceFromJson(Map<String, dynamic> json) => _GymService(
  id: _optStrId(json['id']),
  name: json['name'] == null ? '' : _str(json['name']),
  description: json['description'] == null ? '' : _str(json['description']),
  priceArtifacts: json['price_artifacts'] == null
      ? const <String, int>{}
      : _intMap(json['price_artifacts']),
  priceCurrency: _optStr(json['price_currency']),
  priceAmountMinor: _optInt(json['price_amount_minor']),
  durationMinutes: _optInt(json['duration_minutes']),
);

Map<String, dynamic> _$GymServiceToJson(_GymService instance) =>
    <String, dynamic>{
      'id': ?instance.id,
      'name': instance.name,
      'description': instance.description,
      'price_artifacts': instance.priceArtifacts,
      'price_currency': ?instance.priceCurrency,
      'price_amount_minor': ?instance.priceAmountMinor,
      'duration_minutes': ?instance.durationMinutes,
    };

_GymPickupStationRequest _$GymPickupStationRequestFromJson(
  Map<String, dynamic> json,
) => _GymPickupStationRequest(
  apply: json['apply'] == null ? false : _bool(json['apply']),
  name: json['name'] == null ? '' : _str(json['name']),
);

Map<String, dynamic> _$GymPickupStationRequestToJson(
  _GymPickupStationRequest instance,
) => <String, dynamic>{'apply': instance.apply, 'name': instance.name};

_Gym _$GymFromJson(Map<String, dynamic> json) => _Gym(
  id: _strId(json['id']),
  name: _str(json['name']),
  handle: _str(json['handle']),
  description: json['description'] == null ? '' : _str(json['description']),
  logoUrl: json['logoUrl'] == null ? '' : _str(json['logoUrl']),
  coverUrl: json['coverUrl'] == null ? '' : _str(json['coverUrl']),
  category: json['category'] == null ? '' : _str(json['category']),
  contentRating: json['content_rating'] == null
      ? 'general'
      : _rating(json['content_rating']),
  categories:
      (json['categories'] as List<dynamic>?)
          ?.map((e) => GymCategory.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <GymCategory>[],
  accessType: json['access_type'] == null
      ? 'public'
      : _accessType(json['access_type']),
  subscriptionType: json['subscription_type'] == null
      ? 'free'
      : _subscriptionType(json['subscription_type']),
  tier: json['tier'] == null ? 'regular' : _tier(json['tier']),
  gymType: json['gym_type'] == null ? 'standard' : _gymType(json['gym_type']),
  memberLimit: _optInt(json['member_limit']),
  allowMemberPosts: json['allow_member_posts'] == null
      ? false
      : _bool(json['allow_member_posts']),
  canPost: _optBool(json['can_post']),
  services: json['services'] == null
      ? const <GymService>[]
      : _serviceList(json['services']),
  venues: json['venues'] == null
      ? const <GymVenue>[]
      : _venueList(json['venues']),
  pickupStationStatus: _optStr(json['pickup_station_status']),
  onlineCapacity: json['online_capacity'] == null
      ? 0
      : _int(json['online_capacity']),
  physicalCapacity: json['physical_capacity'] == null
      ? 0
      : _int(json['physical_capacity']),
  currentlyServing: json['currently_serving'] == null
      ? 0
      : _int(json['currently_serving']),
  isVerified: json['is_verified'] == null ? false : _bool(json['is_verified']),
  isReviewsEnabled: json['is_reviews_enabled'] == null
      ? true
      : _bool(json['is_reviews_enabled']),
  isDonationsEnabled: json['is_donations_enabled'] == null
      ? false
      : _bool(json['is_donations_enabled']),
  averageRating: _optDouble(json['average_rating']),
  reviewCount: json['review_count'] == null ? 0 : _int(json['review_count']),
  recentReviewers:
      (json['recent_reviewers'] as List<dynamic>?)
          ?.map((e) => MemberData.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <MemberData>[],
  rules: json['rules'] == null ? const <String>[] : _strList(json['rules']),
  tags: json['tags'] == null ? const <String>[] : _strList(json['tags']),
  memberCount: json['member_count'] == null ? 0 : _int(json['member_count']),
  activeToday: json['active_today'] == null ? 0 : _int(json['active_today']),
  locationCity: json['location_city'] == null
      ? ''
      : _str(json['location_city']),
  locationCountry: json['location_country'] == null
      ? ''
      : _str(json['location_country']),
  deliveryModes: json['delivery_modes'] == null
      ? const <String>[]
      : _strList(json['delivery_modes']),
  distanceKm: _optDouble(json['distance_km']),
  ownerData:
      (json['owner_data'] as List<dynamic>?)
          ?.map((e) => OwnerData.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <OwnerData>[],
  membershipRole: _optStr(json['membership_role']),
  isMember: json['is_member'] == null ? false : _bool(json['is_member']),
  followedMembers:
      (json['followed_members'] as List<dynamic>?)
          ?.map((e) => FollowedMember.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <FollowedMember>[],
  followedMembersCount: json['followed_members_count'] == null
      ? 0
      : _int(json['followed_members_count']),
  locationSummary: json['location_summary'] == null
      ? null
      : LocationSummary.fromJson(
          json['location_summary'] as Map<String, dynamic>,
        ),
  registrationStatus: json['registration_status'] == null
      ? 'unverified'
      : _registrationStatus(json['registration_status']),
  createdAt: _str(json['created_at']),
  updatedAt: _optStr(json['updated_at']),
);

Map<String, dynamic> _$GymToJson(_Gym instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'handle': instance.handle,
  'description': instance.description,
  'logoUrl': instance.logoUrl,
  'coverUrl': instance.coverUrl,
  'category': instance.category,
  'content_rating': instance.contentRating,
  'categories': instance.categories,
  'access_type': instance.accessType,
  'subscription_type': instance.subscriptionType,
  'tier': instance.tier,
  'gym_type': instance.gymType,
  'member_limit': instance.memberLimit,
  'allow_member_posts': instance.allowMemberPosts,
  'can_post': instance.canPost,
  'services': instance.services,
  'venues': instance.venues,
  'pickup_station_status': instance.pickupStationStatus,
  'online_capacity': instance.onlineCapacity,
  'physical_capacity': instance.physicalCapacity,
  'currently_serving': instance.currentlyServing,
  'is_verified': instance.isVerified,
  'is_reviews_enabled': instance.isReviewsEnabled,
  'is_donations_enabled': instance.isDonationsEnabled,
  'average_rating': instance.averageRating,
  'review_count': instance.reviewCount,
  'recent_reviewers': instance.recentReviewers,
  'rules': instance.rules,
  'tags': instance.tags,
  'member_count': instance.memberCount,
  'active_today': instance.activeToday,
  'location_city': instance.locationCity,
  'location_country': instance.locationCountry,
  'delivery_modes': instance.deliveryModes,
  'distance_km': instance.distanceKm,
  'owner_data': instance.ownerData,
  'membership_role': instance.membershipRole,
  'is_member': instance.isMember,
  'followed_members': instance.followedMembers,
  'followed_members_count': instance.followedMembersCount,
  'location_summary': instance.locationSummary,
  'registration_status': instance.registrationStatus,
  'created_at': instance.createdAt,
  'updated_at': instance.updatedAt,
};

_GymMembership _$GymMembershipFromJson(Map<String, dynamic> json) =>
    _GymMembership(
      id: _strId(json['id']),
      gymId: _strId(json['gym_id']),
      memberId: _strId(json['member_id']),
      role: json['role'] == null ? 'member' : _memberRole(json['role']),
      subscriptionActive: json['subscription_active'] == null
          ? false
          : _bool(json['subscription_active']),
      subscriptionExpiresAt: _optStr(json['subscription_expires_at']),
      memberData: _memberData(json['member_data']),
      createdAt: _str(json['created_at']),
    );

Map<String, dynamic> _$GymMembershipToJson(_GymMembership instance) =>
    <String, dynamic>{
      'id': instance.id,
      'gym_id': instance.gymId,
      'member_id': instance.memberId,
      'role': instance.role,
      'subscription_active': instance.subscriptionActive,
      'subscription_expires_at': instance.subscriptionExpiresAt,
      'member_data': instance.memberData,
      'created_at': instance.createdAt,
    };

_JoinRequest _$JoinRequestFromJson(Map<String, dynamic> json) => _JoinRequest(
  id: _strId(json['id']),
  gymId: _strId(json['gym_id']),
  requester: _strId(json['requester']),
  requesterData: _memberData(json['requester_data']),
  message: json['message'] == null ? '' : _str(json['message']),
  status: json['status'] == null ? 'pending' : _pendingStatus(json['status']),
  reviewedBy: _optStrId(json['reviewed_by']),
  reviewedAt: _optStr(json['reviewed_at']),
  createdAt: _str(json['created_at']),
);

Map<String, dynamic> _$JoinRequestToJson(_JoinRequest instance) =>
    <String, dynamic>{
      'id': instance.id,
      'gym_id': instance.gymId,
      'requester': instance.requester,
      'requester_data': instance.requesterData,
      'message': instance.message,
      'status': instance.status,
      'reviewed_by': instance.reviewedBy,
      'reviewed_at': instance.reviewedAt,
      'created_at': instance.createdAt,
    };

_GymInvite _$GymInviteFromJson(Map<String, dynamic> json) => _GymInvite(
  id: _strId(json['id']),
  gymId: _strId(json['gym_id']),
  invitedUser: _strId(json['invited_user']),
  invitedUserData: _memberData(json['invited_user_data']),
  invitedBy: _strId(json['invited_by']),
  invitedByData: _dynMap(json['invited_by_data']),
  status: json['status'] == null ? 'pending' : _pendingStatus(json['status']),
  createdAt: _str(json['created_at']),
);

Map<String, dynamic> _$GymInviteToJson(_GymInvite instance) =>
    <String, dynamic>{
      'id': instance.id,
      'gym_id': instance.gymId,
      'invited_user': instance.invitedUser,
      'invited_user_data': instance.invitedUserData,
      'invited_by': instance.invitedBy,
      'invited_by_data': instance.invitedByData,
      'status': instance.status,
      'created_at': instance.createdAt,
    };

_CityResult _$CityResultFromJson(Map<String, dynamic> json) => _CityResult(
  placeId: _strId(json['place_id']),
  city: _str(json['city']),
  country: json['country'] == null ? '' : _str(json['country']),
  description: _str(json['description']),
);

Map<String, dynamic> _$CityResultToJson(_CityResult instance) =>
    <String, dynamic>{
      'place_id': instance.placeId,
      'city': instance.city,
      'country': instance.country,
      'description': instance.description,
    };

_GymSchedulePost _$GymSchedulePostFromJson(Map<String, dynamic> json) =>
    _GymSchedulePost(
      id: _strId(json['id']),
      gymId: _strId(json['gym_id']),
      author: _strId(json['author']),
      authorData: _memberData(json['author_data']),
      title: json['title'] == null ? '' : _str(json['title']),
      content: json['content'] == null ? '' : _str(json['content']),
      activityType: json['activity_type'] == null
          ? ''
          : _str(json['activity_type']),
      customActivityType: json['custom_activity_type'] == null
          ? ''
          : _str(json['custom_activity_type']),
      locationMode: json['location_mode'] == null
          ? ''
          : _str(json['location_mode']),
      startTime: _optStr(json['start_time']),
      endTime: _optStr(json['end_time']),
      recurrence: _optStr(json['recurrence']),
      recurrenceEndDate: _optStr(json['recurrence_end_date']),
      recurrenceDays: _intList(json['recurrence_days']),
      maxSlots: json['max_slots'] == null ? 0 : _int(json['max_slots']),
      enrollmentCount: json['enrollment_count'] == null
          ? 0
          : _int(json['enrollment_count']),
      isEnrolled: json['is_enrolled'] == null
          ? false
          : _bool(json['is_enrolled']),
      createdAt: _str(json['created_at']),
    );

Map<String, dynamic> _$GymSchedulePostToJson(_GymSchedulePost instance) =>
    <String, dynamic>{
      'id': instance.id,
      'gym_id': instance.gymId,
      'author': instance.author,
      'author_data': instance.authorData,
      'title': instance.title,
      'content': instance.content,
      'activity_type': instance.activityType,
      'custom_activity_type': instance.customActivityType,
      'location_mode': instance.locationMode,
      'start_time': instance.startTime,
      'end_time': instance.endTime,
      'recurrence': instance.recurrence,
      'recurrence_end_date': instance.recurrenceEndDate,
      'recurrence_days': instance.recurrenceDays,
      'max_slots': instance.maxSlots,
      'enrollment_count': instance.enrollmentCount,
      'is_enrolled': instance.isEnrolled,
      'created_at': instance.createdAt,
    };

_GymReview _$GymReviewFromJson(Map<String, dynamic> json) => _GymReview(
  id: _strId(json['id']),
  gymId: _strId(json['gym_id']),
  reviewer: _strId(json['reviewer']),
  reviewerData: _memberData(json['reviewer_data']),
  rating: _int(json['rating']),
  comment: json['comment'] == null ? '' : _str(json['comment']),
  replyText: json['reply_text'] == null ? '' : _str(json['reply_text']),
  repliedBy: _optStrId(json['replied_by']),
  repliedByData: _optMemberData(json['replied_by_data']),
  repliedAt: _optStr(json['replied_at']),
  createdAt: _str(json['created_at']),
);

Map<String, dynamic> _$GymReviewToJson(_GymReview instance) =>
    <String, dynamic>{
      'id': instance.id,
      'gym_id': instance.gymId,
      'reviewer': instance.reviewer,
      'reviewer_data': instance.reviewerData,
      'rating': instance.rating,
      'comment': instance.comment,
      'reply_text': instance.replyText,
      'replied_by': instance.repliedBy,
      'replied_by_data': instance.repliedByData,
      'replied_at': instance.repliedAt,
      'created_at': instance.createdAt,
    };

_GymDonation _$GymDonationFromJson(Map<String, dynamic> json) => _GymDonation(
  id: _strId(json['id']),
  gymId: _strId(json['gym_id']),
  donor: _strId(json['donor']),
  donorData: _memberData(json['donor_data']),
  amount: _str(json['amount']),
  message: json['message'] == null ? '' : _str(json['message']),
  createdAt: _str(json['created_at']),
);

Map<String, dynamic> _$GymDonationToJson(_GymDonation instance) =>
    <String, dynamic>{
      'id': instance.id,
      'gym_id': instance.gymId,
      'donor': instance.donor,
      'donor_data': instance.donorData,
      'amount': instance.amount,
      'message': instance.message,
      'created_at': instance.createdAt,
    };

_GymEvent _$GymEventFromJson(Map<String, dynamic> json) => _GymEvent(
  id: _strId(json['id']),
  gymId: _optStrId(json['gym_id']),
  title: _str(json['title']),
  description: json['description'] == null ? '' : _str(json['description']),
  startTime: _optStr(json['start_datetime']),
  endTime: _optStr(json['end_datetime']),
  location: json['location'] == null ? '' : _str(json['location']),
  coverImageUrl: json['cover_image_url'] == null
      ? ''
      : _str(json['cover_image_url']),
  locationLat: _optDouble(json['location_lat']),
  locationLng: _optDouble(json['location_lng']),
  eventType: json['event_type'] == null
      ? 'in_person'
      : _eventType(json['event_type']),
  category: json['category'] == null ? '' : _str(json['category']),
  capacity: json['capacity'] == null ? 0 : _int(json['capacity']),
  attendeeCount: json['attendee_count'] == null
      ? 0
      : _int(json['attendee_count']),
  isFree: json['is_free'] == null ? true : _bool(json['is_free']),
  ticketPriceArtifacts: json['ticket_price_artifacts'] == null
      ? const <String, int>{}
      : _intMap(json['ticket_price_artifacts']),
  memberPriceArtifacts: _intMapOrNull(json['member_price_artifacts']),
  nonMemberPriceArtifacts: _intMapOrNull(json['non_member_price_artifacts']),
  gymPhotoRoll: json['gym_photo_roll'] == null
      ? const <String>[]
      : _strList(json['gym_photo_roll']),
  visibility: json['visibility'] == null
      ? 'public'
      : _visibility(json['visibility']),
  isRegistered: json['is_registered'] == null
      ? false
      : _bool(json['is_registered']),
  reminderMinutes: (json['reminder_minutes'] as num?)?.toInt(),
  spotsRemaining: _optInt(json['spots_remaining']),
  createdAt: _optStr(json['created_at']),
);

Map<String, dynamic> _$GymEventToJson(_GymEvent instance) => <String, dynamic>{
  'id': instance.id,
  'gym_id': instance.gymId,
  'title': instance.title,
  'description': instance.description,
  'start_datetime': instance.startTime,
  'end_datetime': instance.endTime,
  'location': instance.location,
  'cover_image_url': instance.coverImageUrl,
  'location_lat': instance.locationLat,
  'location_lng': instance.locationLng,
  'event_type': instance.eventType,
  'category': instance.category,
  'capacity': instance.capacity,
  'attendee_count': instance.attendeeCount,
  'is_free': instance.isFree,
  'ticket_price_artifacts': instance.ticketPriceArtifacts,
  'member_price_artifacts': instance.memberPriceArtifacts,
  'non_member_price_artifacts': instance.nonMemberPriceArtifacts,
  'gym_photo_roll': instance.gymPhotoRoll,
  'visibility': instance.visibility,
  'is_registered': instance.isRegistered,
  'reminder_minutes': instance.reminderMinutes,
  'spots_remaining': instance.spotsRemaining,
  'created_at': instance.createdAt,
};

_CreateGymPayload _$CreateGymPayloadFromJson(Map<String, dynamic> json) =>
    _CreateGymPayload(
      name: json['name'] as String,
      handle: json['handle'] as String,
      description: json['description'] as String?,
      category: json['category'] as String,
      contentRating: json['content_rating'] as String? ?? 'general',
      categoryIds: json['category_ids'] == null
          ? const <String>[]
          : _strList(json['category_ids']),
      accessType: json['access_type'] as String? ?? 'public',
      subscriptionType: json['subscription_type'] as String? ?? 'free',
      tier: json['tier'] as String? ?? 'regular',
      gymType: json['gym_type'] as String? ?? 'standard',
      memberLimit: (json['member_limit'] as num?)?.toInt(),
      allowMemberPosts: json['allow_member_posts'] as bool? ?? true,
      onlineCapacity: (json['online_capacity'] as num?)?.toInt() ?? 0,
      physicalCapacity: (json['physical_capacity'] as num?)?.toInt() ?? 0,
      currentlyServing: (json['currently_serving'] as num?)?.toInt() ?? 0,
      locationCity: json['location_city'] as String?,
      locationCountry: json['location_country'] as String?,
      rules:
          (json['rules'] as List<dynamic>?)?.map((e) => e as String).toList() ??
          const <String>[],
      tags:
          (json['tags'] as List<dynamic>?)?.map((e) => e as String).toList() ??
          const <String>[],
      categoryPricing:
          (json['category_pricing'] as List<dynamic>?)
              ?.map(
                (e) => GymCategoryPricing.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const <GymCategoryPricing>[],
      venues:
          (json['venues'] as List<dynamic>?)
              ?.map((e) => GymVenue.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <GymVenue>[],
      services:
          (json['services'] as List<dynamic>?)
              ?.map((e) => GymService.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <GymService>[],
      pickupStation: json['pickup_station'] == null
          ? null
          : GymPickupStationRequest.fromJson(
              json['pickup_station'] as Map<String, dynamic>,
            ),
      communityIds: json['community_ids'] == null
          ? const <String>[]
          : _strList(json['community_ids']),
      coachUserIds: json['coach_user_ids'] == null
          ? const <String>[]
          : _strList(json['coach_user_ids']),
    );

Map<String, dynamic> _$CreateGymPayloadToJson(_CreateGymPayload instance) =>
    <String, dynamic>{
      'name': instance.name,
      'handle': instance.handle,
      'description': instance.description,
      'category': instance.category,
      'content_rating': instance.contentRating,
      'category_ids': _idsToJson(instance.categoryIds),
      'access_type': instance.accessType,
      'subscription_type': instance.subscriptionType,
      'tier': instance.tier,
      'gym_type': instance.gymType,
      'member_limit': ?instance.memberLimit,
      'allow_member_posts': instance.allowMemberPosts,
      'online_capacity': instance.onlineCapacity,
      'physical_capacity': instance.physicalCapacity,
      'currently_serving': instance.currentlyServing,
      'location_city': instance.locationCity,
      'location_country': instance.locationCountry,
      'rules': instance.rules,
      'tags': instance.tags,
      'category_pricing': instance.categoryPricing,
      'venues': instance.venues,
      'services': instance.services,
      'pickup_station': ?instance.pickupStation,
      'community_ids': _idsToJson(instance.communityIds),
      'coach_user_ids': _idsToJson(instance.coachUserIds),
    };
