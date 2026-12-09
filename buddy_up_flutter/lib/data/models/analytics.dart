import 'package:freezed_annotation/freezed_annotation.dart';

part 'analytics.freezed.dart';
part 'analytics.g.dart';

@freezed
abstract class AnalyticsUserInfo with _$AnalyticsUserInfo {
  const factory AnalyticsUserInfo({
    @Default('') String username,
    @JsonKey(name: 'display_name') @Default('') String displayName,
    @JsonKey(name: 'avatar_url') @Default('') String avatarUrl,
    @JsonKey(name: 'streak_days') @Default(0) int streakDays,
  }) = _AnalyticsUserInfo;

  factory AnalyticsUserInfo.fromJson(Map<String, dynamic> json) =>
      _$AnalyticsUserInfoFromJson(json);
}

@freezed
abstract class ActivityTypeBreakdown with _$ActivityTypeBreakdown {
  const factory ActivityTypeBreakdown({
    @Default('') String label,
    @Default(0) int count,
    @Default(0) double calories,
    @Default(0) double distance,
    @Default(0) double duration,
    @JsonKey(name: 'distance_km') @Default(0) double distanceKm,
  }) = _ActivityTypeBreakdown;

  factory ActivityTypeBreakdown.fromJson(Map<String, dynamic> json) =>
      _$ActivityTypeBreakdownFromJson(json);
}

@freezed
abstract class WorkoutRecent with _$WorkoutRecent {
  const factory WorkoutRecent({
    @Default('') String id,
    @JsonKey(name: 'performed_at') String? performedAt,
    @JsonKey(name: 'workout_type') @Default('') String workoutType,
    @Default('') String category,
    @Default('') String exercise,
    int? sets,
    int? reps,
    @JsonKey(name: 'weight_kg') double? weightKg,
    @JsonKey(name: 'duration_minutes') @Default(0) int durationMinutes,
    @JsonKey(name: 'distance_meters') double? distanceMeters,
    @JsonKey(name: 'calories_burned') double? caloriesBurned,
    Map<String, dynamic>? provenance,
    @Default('') String notes,
  }) = _WorkoutRecent;

  factory WorkoutRecent.fromJson(Map<String, dynamic> json) =>
      _$WorkoutRecentFromJson(json);
}

@freezed
abstract class WorkoutSummary with _$WorkoutSummary {
  const factory WorkoutSummary({
    @Default(0) int count,
    @JsonKey(name: 'total_calories_burned')
    @Default(0)
    double totalCaloriesBurned,
    @JsonKey(name: 'total_volume') @Default(0) double totalVolume,
    @JsonKey(name: 'by_type')
    @Default(<ActivityTypeBreakdown>[])
    List<ActivityTypeBreakdown> byType,
    @JsonKey(name: 'most_trained') String? mostTrained,
    @Default(<WorkoutRecent>[]) List<WorkoutRecent> recent,
  }) = _WorkoutSummary;

  factory WorkoutSummary.fromJson(Map<String, dynamic> json) =>
      _$WorkoutSummaryFromJson(json);
}

@freezed
abstract class ActivityRecent with _$ActivityRecent {
  const factory ActivityRecent({
    @Default('') String id,
    @JsonKey(name: 'activity_type') @Default('') String activityType,
    @Default('') String source,
    @JsonKey(name: 'started_at') String? startedAt,
    @JsonKey(name: 'duration_seconds') @Default(0) int durationSeconds,
    @JsonKey(name: 'distance_meters') @Default(0) double distanceMeters,
    @JsonKey(name: 'distance_km') @Default(0) double distanceKm,
    @JsonKey(name: 'avg_pace') double? avgPace,
    @JsonKey(name: 'calories_burned') double? caloriesBurned,
    @Default(0) int steps,
    @JsonKey(name: 'highlights_count') @Default(0) int highlightsCount,
    @JsonKey(name: 'provenance') Map<String, dynamic>? provenance,
    @Default('') String notes,
    @Default(<dynamic>[]) List<dynamic> route,
  }) = _ActivityRecent;

  factory ActivityRecent.fromJson(Map<String, dynamic> json) =>
      _$ActivityRecentFromJson(json);
}

@freezed
abstract class ActivitySummary with _$ActivitySummary {
  const factory ActivitySummary({
    @Default(0) int count,
    @JsonKey(name: 'total_distance_km') @Default(0) double totalDistanceKm,
    @JsonKey(name: 'total_duration_seconds')
    @Default(0)
    int totalDurationSeconds,
    @JsonKey(name: 'total_calories_burned')
    @Default(0)
    double totalCaloriesBurned,
    @JsonKey(name: 'total_steps') @Default(0) int totalSteps,
    @JsonKey(name: 'avg_pace') double? avgPace,
    @JsonKey(name: 'by_type')
    @Default(<ActivityTypeBreakdown>[])
    List<ActivityTypeBreakdown> byType,
    @Default(<ActivityRecent>[]) List<ActivityRecent> recent,
  }) = _ActivitySummary;

  factory ActivitySummary.fromJson(Map<String, dynamic> json) =>
      _$ActivitySummaryFromJson(json);
}

@freezed
abstract class BodySeriesPoint with _$BodySeriesPoint {
  const factory BodySeriesPoint({
    @Default('') String id,
    @JsonKey(name: 'weight_kg') @Default(0) double weightKg,
    @JsonKey(name: 'body_fat_pct') double? bodyFatPct,
    @JsonKey(name: 'measured_at') String? measuredAt,
    @JsonKey(name: 'photo_url') @Default('') String photoUrl,
    @JsonKey(name: 'scale_photo_url') @Default('') String scalePhotoUrl,
  }) = _BodySeriesPoint;

  factory BodySeriesPoint.fromJson(Map<String, dynamic> json) =>
      _$BodySeriesPointFromJson(json);
}

@freezed
abstract class BodySummary with _$BodySummary {
  const factory BodySummary({
    @Default(0) int count,
    @JsonKey(name: 'start_weight_kg') double? startWeightKg,
    @JsonKey(name: 'latest_weight_kg') double? latestWeightKg,
    @JsonKey(name: 'weight_change_kg') double? weightChangeKg,
    @JsonKey(name: 'latest_body_fat_pct') double? latestBodyFatPct,
    @Default(<BodySeriesPoint>[]) List<BodySeriesPoint> series,
  }) = _BodySummary;

  factory BodySummary.fromJson(Map<String, dynamic> json) =>
      _$BodySummaryFromJson(json);
}

@freezed
abstract class LivesSummary with _$LivesSummary {
  const factory LivesSummary({
    @JsonKey(name: 'joined_count') @Default(0) int joinedCount,
    @JsonKey(name: 'total_duration_seconds')
    @Default(0)
    int totalDurationSeconds,
    @JsonKey(name: 'by_type')
    @Default(<ActivityTypeBreakdown>[])
    List<ActivityTypeBreakdown> byType,
  }) = _LivesSummary;

  factory LivesSummary.fromJson(Map<String, dynamic> json) =>
      _$LivesSummaryFromJson(json);
}

@freezed
abstract class SpendingCategory with _$SpendingCategory {
  const factory SpendingCategory({
    @Default('') String category,
    @Default(0) int quantity,
    @Default(0) int count,
    @Default('') String label,
  }) = _SpendingCategory;

  factory SpendingCategory.fromJson(Map<String, dynamic> json) =>
      _$SpendingCategoryFromJson(json);
}

@freezed
abstract class SpendingSummary with _$SpendingSummary {
  const factory SpendingSummary({
    @JsonKey(name: 'gifts_sent')
    @Default(SpendingCategory())
    SpendingCategory giftsSent,
    @JsonKey(name: 'gifts_received')
    @Default(SpendingCategory())
    SpendingCategory giftsReceived,
    @JsonKey(name: 'tips_sent')
    @Default(SpendingCategory())
    SpendingCategory tipsSent,
    @JsonKey(name: 'tips_received')
    @Default(SpendingCategory())
    SpendingCategory tipsReceived,
    @JsonKey(name: 'live_fees')
    @Default(SpendingCategory())
    SpendingCategory liveFees,
    @JsonKey(name: 'gym_subscriptions')
    @Default(SpendingCategory())
    SpendingCategory gymSubscriptions,
    @JsonKey(name: 'session_fees')
    @Default(SpendingCategory())
    SpendingCategory sessionFees,
    @JsonKey(name: 'marketplace_spend')
    @Default(SpendingCategory())
    SpendingCategory marketplaceSpend,
    @JsonKey(name: 'total_transactions') @Default(0) int totalTransactions,
    @JsonKey(name: 'total_artifacts_spent') @Default(0) int totalArtifactsSpent,
    @Default(<SpendingCategory>[]) List<SpendingCategory> breakdown,
  }) = _SpendingSummary;

  factory SpendingSummary.fromJson(Map<String, dynamic> json) =>
      _$SpendingSummaryFromJson(json);
}

@freezed
abstract class CountdownEntry with _$CountdownEntry {
  const factory CountdownEntry({
    @Default('') String id,
    @Default('') String reason,
    @Default('') String icon,
    @Default('days') String unit,
    @JsonKey(name: 'countdown_type') @Default('') String countdownType,
    @JsonKey(name: 'current_count') @Default(0) int currentCount,
    @JsonKey(name: 'target_count') @Default(0) int targetCount,
    @JsonKey(name: 'elapsed_units') @Default(0) int elapsedUnits,
    @JsonKey(name: 'longest_run_units') @Default(0) double longestRunUnits,
    @Default(0) int checkins,
    @Default(0) int resets,
    @Default(false) bool completed,
    @JsonKey(name: 'is_active') @Default(true) bool isActive,
    @JsonKey(name: 'last_event_at') String? lastEventAt,
  }) = _CountdownEntry;

  factory CountdownEntry.fromJson(Map<String, dynamic> json) =>
      _$CountdownEntryFromJson(json);
}

@freezed
abstract class CountdownEventEntry with _$CountdownEventEntry {
  const factory CountdownEventEntry({
    @Default('') String id,
    @JsonKey(name: 'countdown_id') @Default('') String countdownId,
    @JsonKey(name: 'event_type') @Default('') String eventType,
    @JsonKey(name: 'count_after') @Default(0) int countAfter,
    @JsonKey(name: 'elapsed_seconds') @Default(0) double elapsedSeconds,
    @JsonKey(name: 'run_elapsed_seconds') @Default(0) double runElapsedSeconds,
    @Default('days') String unit,
    @JsonKey(name: 'occurred_at') @Default('') String occurredAt,
  }) = _CountdownEventEntry;

  factory CountdownEventEntry.fromJson(Map<String, dynamic> json) =>
      _$CountdownEventEntryFromJson(json);
}

@freezed
abstract class CadenceSummary with _$CadenceSummary {
  const factory CadenceSummary({
    @JsonKey(name: 'median_gap_seconds') double? medianGapSeconds,
    @JsonKey(name: 'on_time_checkins') @Default(0) int onTimeCheckins,
    @JsonKey(name: 'late_checkins') @Default(0) int lateCheckins,
  }) = _CadenceSummary;

  factory CadenceSummary.fromJson(Map<String, dynamic> json) =>
      _$CadenceSummaryFromJson(json);
}

@freezed
abstract class CountdownSummary with _$CountdownSummary {
  const factory CountdownSummary({
    @Default(0) int count,
    @JsonKey(name: 'active_count') @Default(0) int activeCount,
    @JsonKey(name: 'total_checkins') @Default(0) int totalCheckins,
    @JsonKey(name: 'total_resets') @Default(0) int totalResets,
    @JsonKey(name: 'total_completions') @Default(0) int totalCompletions,
    @JsonKey(name: 'current_streak_units')
    @Default(0)
    double currentStreakUnits,
    @JsonKey(name: 'longest_streak_units')
    @Default(0)
    double longestStreakUnits,
    @JsonKey(name: 'total_streak_days') @Default(0) double totalStreakDays,
    @JsonKey(name: 'by_countdown')
    @Default(<CountdownEntry>[])
    List<CountdownEntry> byCountdown,
    @JsonKey(name: 'recent_events')
    @Default(<CountdownEventEntry>[])
    List<CountdownEventEntry> recentEvents,
    @JsonKey(name: 'cadence') @Default(CadenceSummary()) CadenceSummary cadence,
  }) = _CountdownSummary;

  factory CountdownSummary.fromJson(Map<String, dynamic> json) =>
      _$CountdownSummaryFromJson(json);
}

@freezed
abstract class RoutineCategoryCount with _$RoutineCategoryCount {
  const factory RoutineCategoryCount({
    @Default('') String category,
    @Default('') String label,
    @Default(0) int count,
  }) = _RoutineCategoryCount;

  factory RoutineCategoryCount.fromJson(Map<String, dynamic> json) =>
      _$RoutineCategoryCountFromJson(json);
}

@freezed
abstract class RoutineTrackingCount with _$RoutineTrackingCount {
  const factory RoutineTrackingCount({
    @Default('') String tracking,
    @Default(0) int count,
  }) = _RoutineTrackingCount;

  factory RoutineTrackingCount.fromJson(Map<String, dynamic> json) =>
      _$RoutineTrackingCountFromJson(json);
}

@freezed
abstract class RoutinesSummary with _$RoutinesSummary {
  const factory RoutinesSummary({
    @JsonKey(name: 'active_routines') @Default(0) int activeRoutines,
    @JsonKey(name: 'total_checkins') @Default(0) int totalCheckins,
    @JsonKey(name: 'by_category')
    @Default(<RoutineCategoryCount>[])
    List<RoutineCategoryCount> byCategory,
    @JsonKey(name: 'by_tracking')
    @Default(<RoutineTrackingCount>[])
    List<RoutineTrackingCount> byTracking,
  }) = _RoutinesSummary;

  factory RoutinesSummary.fromJson(Map<String, dynamic> json) =>
      _$RoutinesSummaryFromJson(json);
}

@freezed
abstract class ProgrammesSummary with _$ProgrammesSummary {
  const factory ProgrammesSummary({
    @JsonKey(name: 'programmes_purchased') @Default(0) int programmesPurchased,
    @JsonKey(name: 'meal_plans_purchased') @Default(0) int mealPlansPurchased,
    @JsonKey(name: 'active_enrolments') @Default(0) int activeEnrolments,
    @JsonKey(name: 'completed_enrolments') @Default(0) int completedEnrolments,
    @JsonKey(name: 'avg_progress_pct') double? avgProgressPct,
  }) = _ProgrammesSummary;

  factory ProgrammesSummary.fromJson(Map<String, dynamic> json) =>
      _$ProgrammesSummaryFromJson(json);
}

@freezed
abstract class NutritionSlotCount with _$NutritionSlotCount {
  const factory NutritionSlotCount({
    @Default('') String label,
    @Default(0) int count,
  }) = _NutritionSlotCount;

  factory NutritionSlotCount.fromJson(Map<String, dynamic> json) =>
      _$NutritionSlotCountFromJson(json);
}

@freezed
abstract class NutritionSummary with _$NutritionSummary {
  const factory NutritionSummary({
    @Default(0) int count,
    @Default(0) int done,
    @Default(0) int skipped,
    @JsonKey(name: 'adherence_pct') double? adherencePct,
    @JsonKey(name: 'total_calories') @Default(0) double totalCalories,
    @JsonKey(name: 'total_protein_g') @Default(0) double totalProteinG,
    @JsonKey(name: 'total_carbs_g') @Default(0) double totalCarbsG,
    @JsonKey(name: 'total_fat_g') @Default(0) double totalFatG,
    @JsonKey(name: 'by_type')
    @Default(<NutritionSlotCount>[])
    List<NutritionSlotCount> byType,
    @JsonKey(name: 'avg_daily_calories') double? avgDailyCalories,
    @Default(<Map<String, dynamic>>[]) List<Map<String, dynamic>> recent,
  }) = _NutritionSummary;

  factory NutritionSummary.fromJson(Map<String, dynamic> json) =>
      _$NutritionSummaryFromJson(json);
}

@freezed
abstract class AnalyticsSummaryData with _$AnalyticsSummaryData {
  const factory AnalyticsSummaryData({
    @Default('all') String period,
    @Default(AnalyticsUserInfo()) AnalyticsUserInfo user,
    @Default(WorkoutSummary()) WorkoutSummary workouts,
    @Default(ActivitySummary()) ActivitySummary activity,
    @Default(BodySummary()) BodySummary body,
    @Default(LivesSummary()) LivesSummary lives,
    @Default(SpendingSummary()) SpendingSummary spending,
    @Default(ProgrammesSummary()) ProgrammesSummary programmes,
    @Default(CountdownSummary()) CountdownSummary countdowns,
    @Default(RoutinesSummary()) RoutinesSummary routines,
    @Default(NutritionSummary()) NutritionSummary nutrition,
  }) = _AnalyticsSummaryData;

  factory AnalyticsSummaryData.fromJson(Map<String, dynamic> json) =>
      _$AnalyticsSummaryDataFromJson(json);
}

@freezed
abstract class AnalyticsReportResult with _$AnalyticsReportResult {
  const factory AnalyticsReportResult({
    @Default('') String id,
    @Default('all') String period,
    @Default(AnalyticsSummaryData()) AnalyticsSummaryData data,
    @JsonKey(name: 'image_url') @Default('') String imageUrl,
  }) = _AnalyticsReportResult;

  factory AnalyticsReportResult.fromJson(Map<String, dynamic> json) =>
      _$AnalyticsReportResultFromJson(json);
}

@freezed
abstract class ShareReportResult with _$ShareReportResult {
  const factory ShareReportResult({
    @JsonKey(name: 'report_id') @Default('') String reportId,
    @JsonKey(name: 'post_id') @Default('') String postId,
    @JsonKey(name: 'image_url') @Default('') String imageUrl,
  }) = _ShareReportResult;

  factory ShareReportResult.fromJson(Map<String, dynamic> json) =>
      _$ShareReportResultFromJson(json);
}

/// One photo/video/voice moment captured during an activity.
///
/// Hand-written (not freezed) because the backend shape is nested and still
/// settling: `activity` is a summary map on the recent-highlights feed and
/// plain id (or absent) elsewhere, and the file may arrive as `file_url`,
/// `url` or `media_url`. All reads here are defensive.
class ActivityHighlight {
  const ActivityHighlight({
    required this.id,
    this.activityId = '',
    this.activitySummary,
    this.kind = 'photo',
    this.fileUrl = '',
    this.thumbnailUrl = '',
    this.caption = '',
    this.durationMs,
    this.capturedAt,
    this.elapsedSeconds,
    this.exercise = '',
    this.setNumber,
    this.clientId = '',
  });

  final String id;

  /// Owning activity id (from `activity_id` or the nested summary).
  final String activityId;

  /// Nested activity summary when the feed embeds one
  /// (`activity: {id, activity_type, started_at, ...}`).
  final Map<String, dynamic>? activitySummary;

  /// `photo` | `video` | `voice`.
  final String kind;
  final String fileUrl;
  final String thumbnailUrl;
  final String caption;
  final int? durationMs;
  final String? capturedAt;
  final int? elapsedSeconds;
  final String exercise;
  final int? setNumber;
  final String clientId;

  String get displayUrl => thumbnailUrl.isNotEmpty ? thumbnailUrl : fileUrl;

  factory ActivityHighlight.fromJson(Map<String, dynamic> json) {
    int? asInt(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
    Map<String, dynamic>? summary;
    var activityId = (json['activity_id'] ?? '').toString();
    final rawActivity = json['activity'];
    if (rawActivity is Map) {
      summary = Map<String, dynamic>.from(rawActivity);
      if (activityId.isEmpty) activityId = (summary['id'] ?? '').toString();
    } else if (rawActivity != null && activityId.isEmpty) {
      activityId = rawActivity.toString();
    }
    final rawSummary = json['activity_summary'];
    if (summary == null && rawSummary is Map) {
      summary = Map<String, dynamic>.from(rawSummary);
      if (activityId.isEmpty) activityId = (summary['id'] ?? '').toString();
    }
    final fileUrl =
        (json['file_url'] ?? json['url'] ?? json['media_url'] ?? json['file'])
            ?.toString() ??
        '';
    return ActivityHighlight(
      id: (json['id'] ?? '').toString(),
      activityId: activityId,
      activitySummary: summary,
      kind: ((json['kind'] ?? 'photo') as Object).toString().isEmpty
          ? 'photo'
          : (json['kind'] ?? 'photo').toString(),
      fileUrl: fileUrl.startsWith('http') || fileUrl.startsWith('/')
          ? fileUrl
          : fileUrl,
      thumbnailUrl: (json['thumbnail_url'] ?? '').toString(),
      caption: (json['caption'] ?? '').toString(),
      durationMs: asInt(json['duration_ms']),
      capturedAt: json['captured_at']?.toString(),
      elapsedSeconds: asInt(json['elapsed_seconds']),
      exercise: (json['exercise'] ?? '').toString(),
      setNumber: asInt(json['set_number']),
      clientId: (json['client_id'] ?? '').toString(),
    );
  }
}

/// Defensive parse of a highlights list payload (`data` may be a bare list,
/// `{results: [...]}`, or rows with a different envelope).
List<ActivityHighlight> parseActivityHighlights(dynamic raw) {
  dynamic data = raw;
  if (raw is Map) {
    data = raw['data'] ?? raw['results'] ?? raw['highlights'] ?? raw;
    if (data is Map) {
      data = data['results'] ?? data['highlights'] ?? data['data'];
    }
  }
  if (data is! List) return const [];
  return [
    for (final row in data)
      if (row is Map)
        ActivityHighlight.fromJson(Map<String, dynamic>.from(row)),
  ];
}

/// The `GET /analytics/today/` payload. Shapes per section are the backend's
/// (routines/countdowns are serializer rows, programme_today is a list of
/// flat rows, next_booking/meal_plan_today are maps or null, pending_pings
/// a list) but every read here tolerates counts/maps/lists so a backend
/// tweak degrades to a hidden card instead of a crash.
class AnalyticsToday {
  const AnalyticsToday({
    this.date = '',
    this.routinesDue = const [],
    this.countdownsReady = const [],
    this.programmeToday = const [],
    this.nextBooking,
    this.mealPlanToday,
    this.pendingPings = const [],
    this.pendingPingsCount,
  });

  final String date;
  final List<Map<String, dynamic>> routinesDue;
  final List<Map<String, dynamic>> countdownsReady;
  final List<Map<String, dynamic>> programmeToday;
  final Map<String, dynamic>? nextBooking;
  final Map<String, dynamic>? mealPlanToday;
  final List<Map<String, dynamic>> pendingPings;
  final int? pendingPingsCount;

  int get pendingPingCount => pendingPingsCount ?? pendingPings.length;

  factory AnalyticsToday.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> asList(dynamic v) => v is List
        ? [
            for (final e in v)
              if (e is Map) Map<String, dynamic>.from(e),
          ]
        : const [];
    Map<String, dynamic>? asMap(dynamic v) =>
        v is Map ? Map<String, dynamic>.from(v) : null;
    final pings = asList(json['pending_pings']);
    final declaredCount = json['pending_pings_count'];
    return AnalyticsToday(
      date: (json['date'] ?? '').toString(),
      routinesDue: asList(json['routines_due']),
      countdownsReady: asList(json['countdowns_ready']),
      programmeToday: asList(json['programme_today']),
      nextBooking: asMap(json['next_booking']),
      mealPlanToday: asMap(json['meal_plan_today']),
      pendingPings: pings,
      pendingPingsCount: declaredCount is num
          ? declaredCount.toInt()
          : int.tryParse('${declaredCount ?? ''}'),
    );
  }
}
