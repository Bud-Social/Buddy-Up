import 'package:freezed_annotation/freezed_annotation.dart';

part 'session.freezed.dart';
part 'session.g.dart';

// Tolerant helpers for the trainer serializer's new fields: ids may arrive
// as ints and distances as numeric strings (Decimal serialisation).
String _idString(dynamic v) => v?.toString() ?? '';
String? _optIdString(dynamic v) => v?.toString();
double? _optDouble(dynamic v) => v == null
    ? null
    : (v is num ? v.toDouble() : double.tryParse(v.toString()));

/// One entry of `endorsed_by_gyms`.
@freezed
abstract class EndorsedGym with _$EndorsedGym {
  const factory EndorsedGym({
    @JsonKey(name: 'id', fromJson: _optIdString) String? id,
    @Default('') String name,
    @Default('') String handle,
    @JsonKey(name: 'logo_url') @Default('') String logoUrl,
  }) = _EndorsedGym;

  factory EndorsedGym.fromJson(Map<String, dynamic> json) =>
      _$EndorsedGymFromJson(json);
}

/// `serving_gym: {id, name, handle} | null`.
@freezed
abstract class ServingGymRef with _$ServingGymRef {
  const factory ServingGymRef({
    @JsonKey(fromJson: _idString) required String id,
    @Default('') String name,
    @Default('') String handle,
  }) = _ServingGymRef;

  factory ServingGymRef.fromJson(Map<String, dynamic> json) =>
      _$ServingGymRefFromJson(json);
}

/// `serving_venue: {id, name, city} | null`.
@freezed
abstract class ServingVenueRef with _$ServingVenueRef {
  const factory ServingVenueRef({
    @JsonKey(fromJson: _idString) required String id,
    @Default('') String name,
    @Default('') String city,
  }) = _ServingVenueRef;

  factory ServingVenueRef.fromJson(Map<String, dynamic> json) =>
      _$ServingVenueRefFromJson(json);
}

@freezed
abstract class TrainerProfile with _$TrainerProfile {
  const factory TrainerProfile({
    required String username,
    @JsonKey(name: 'display_name') required String displayName,
    @JsonKey(name: 'avatar_url') required String avatarUrl,
    @JsonKey(name: 'bio') @Default('') String bio,
    @JsonKey(name: 'specialties') @Default(<String>[]) List<String> specialties,
    @JsonKey(name: 'experience_years') @Default(0) int experienceYears,
    @JsonKey(name: 'certifications')
    @Default(<String>[])
    List<String> certifications,
    @JsonKey(name: 'average_rating') @Default(0.0) double averageRating,
    @JsonKey(name: 'review_count') @Default(0) int reviewCount,
    @JsonKey(name: 'session_count') @Default(0) int sessionCount,
    @JsonKey(name: 'hourly_rate') @Default(0.0) double hourlyRate,
    @JsonKey(name: 'currency') @Default('USD') String currency,
    @JsonKey(name: 'location') @Default('') String location,
    @JsonKey(name: 'is_available') @Default(false) bool isAvailable,
    @Default('') String role,
    @JsonKey(name: 'verification_status')
    @Default('')
    String verificationStatus,
    @JsonKey(name: 'is_certified') @Default(false) bool isCertified,
    @JsonKey(name: 'endorsed_by_gyms')
    @Default(<EndorsedGym>[])
    List<EndorsedGym> endorsedByGyms,
    @JsonKey(name: 'serving_gym') ServingGymRef? servingGym,
    @JsonKey(name: 'serving_venue') ServingVenueRef? servingVenue,
    @JsonKey(name: 'distance_km', fromJson: _optDouble) double? distanceKm,
    @JsonKey(name: 'professional_role') @Default('') String professionalRole,
    @JsonKey(name: 'latitude', fromJson: _optDouble) double? latitude,
    @JsonKey(name: 'longitude', fromJson: _optDouble) double? longitude,
  }) = _TrainerProfile;

  factory TrainerProfile.fromJson(Map<String, dynamic> json) =>
      _$TrainerProfileFromJson(json);
}

extension TrainerProfileBadges on TrainerProfile {
  /// Display names of gyms endorsing this trainer, handle as fallback.
  List<String> get endorsedGymNames => endorsedByGyms
      .map((g) => g.name.trim().isNotEmpty ? g.name.trim() : g.handle.trim())
      .where((n) => n.isNotEmpty)
      .toList();

  /// `Serving gym · Venue` style label, or null when neither is set.
  String? get servingLabel {
    final parts = <String>[
      if (servingGym != null &&
          (servingGym!.name.trim().isNotEmpty ||
              servingGym!.handle.trim().isNotEmpty))
        servingGym!.name.trim().isNotEmpty
            ? servingGym!.name.trim()
            : servingGym!.handle.trim(),
      if (servingVenue != null && servingVenue!.name.trim().isNotEmpty)
        servingVenue!.name.trim(),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  String? get distanceLabel =>
      distanceKm == null ? null : '${distanceKm!.toStringAsFixed(1)} km away';
}

@freezed
abstract class AvailabilitySlot with _$AvailabilitySlot {
  const factory AvailabilitySlot({
    required String id,
    @JsonKey(name: 'day_of_week') required int dayOfWeek,
    @JsonKey(name: 'start_time') required String startTime,
    @JsonKey(name: 'end_time') required String endTime,
    @Default(false) bool isBooked,
    @Default('general') String activity,
    @JsonKey(name: 'activity_label') @Default('') String activityLabel,
    @JsonKey(name: 'duration_minutes') @Default(60) int durationMinutes,
    @Default('online') String mode,
    @JsonKey(name: 'mode_label') @Default('') String modeLabel,
    @JsonKey(name: 'valid_from') String? validFrom,
    @JsonKey(name: 'valid_to') String? validTo,
    @JsonKey(name: 'member_rate') String? memberRate,
    @JsonKey(name: 'guest_rate') String? guestRate,
  }) = _AvailabilitySlot;

  factory AvailabilitySlot.fromJson(Map<String, dynamic> json) =>
      _$AvailabilitySlotFromJson(json);
}

@freezed
abstract class BookingSession with _$BookingSession {
  const factory BookingSession({
    required String id,
    @JsonKey(name: 'trainer_username') required String trainerUsername,
    @JsonKey(name: 'trainer_name') required String trainerName,
    @JsonKey(name: 'trainer_avatar') required String trainerAvatar,
    @JsonKey(name: 'student_username') required String studentUsername,
    @JsonKey(name: 'scheduled_date') required String scheduledDate,
    @JsonKey(name: 'scheduled_time') required String scheduledTime,
    @Default('pending') String status,
    @JsonKey(name: 'duration_minutes') @Default(60) int durationMinutes,
    @JsonKey(name: 'session_type') @Default('one_on_one') String sessionType,
    String? notes,
    @JsonKey(name: 'total_fee') double? totalFee,
    String? currency,
    @JsonKey(name: 'meeting_link') String? meetingLink,
    @JsonKey(name: 'cancellation_reason') String? cancellationReason,
    @JsonKey(name: 'created_at') required String createdAt,
  }) = _BookingSession;

  factory BookingSession.fromJson(Map<String, dynamic> json) =>
      _$BookingSessionFromJson(json);
}

@freezed
abstract class SessionReview with _$SessionReview {
  const factory SessionReview({
    required String id,
    @JsonKey(name: 'booking_id') required String bookingId,
    @JsonKey(name: 'trainer_username') required String trainerUsername,
    @JsonKey(name: 'reviewer_username') required String reviewerUsername,
    required int rating,
    String? comment,
    @JsonKey(name: 'created_at') required String createdAt,
  }) = _SessionReview;

  factory SessionReview.fromJson(Map<String, dynamic> json) =>
      _$SessionReviewFromJson(json);
}

@freezed
abstract class CreateBookingPayload with _$CreateBookingPayload {
  const factory CreateBookingPayload({
    @JsonKey(name: 'trainer_username') required String trainerUsername,
    @JsonKey(name: 'scheduled_date') required String scheduledDate,
    @JsonKey(name: 'scheduled_time') required String scheduledTime,
    @JsonKey(name: 'duration_minutes') @Default(60) int durationMinutes,
    @JsonKey(name: 'session_type') @Default('one_on_one') String sessionType,
    String? notes,
  }) = _CreateBookingPayload;

  factory CreateBookingPayload.fromJson(Map<String, dynamic> json) =>
      _$CreateBookingPayloadFromJson(json);
}

@freezed
abstract class ProgrammeWeek with _$ProgrammeWeek {
  const factory ProgrammeWeek({
    required String id,
    @JsonKey(name: 'programme_id') required String programmeId,
    @JsonKey(name: 'week_number') required int weekNumber,
    required String title,
    required String description,
    @JsonKey(name: 'is_completed') @Default(false) bool isCompleted,
  }) = _ProgrammeWeek;

  factory ProgrammeWeek.fromJson(Map<String, dynamic> json) =>
      _$ProgrammeWeekFromJson(json);
}

@freezed
abstract class ProgrammeEnrollment with _$ProgrammeEnrollment {
  const factory ProgrammeEnrollment({
    required String id,
    @JsonKey(name: 'programme_id') required String programmeId,
    @JsonKey(name: 'programme_title') required String programmeTitle,
    @JsonKey(name: 'total_weeks') @Default(0) int totalWeeks,
    @JsonKey(name: 'completed_weeks') @Default(0) int completedWeeks,
    @JsonKey(name: 'started_at') required String startedAt,
    @JsonKey(name: 'completed_at') String? completedAt,
  }) = _ProgrammeEnrollment;

  factory ProgrammeEnrollment.fromJson(Map<String, dynamic> json) =>
      _$ProgrammeEnrollmentFromJson(json);
}
