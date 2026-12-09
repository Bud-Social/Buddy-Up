import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'analytics_repository.g.dart';

@RestApi()
abstract class AnalyticsRepository {
  factory AnalyticsRepository(Dio dio, {String baseUrl}) = _AnalyticsRepository;

  @GET('/analytics/summary/')
  Future<dynamic> getSummary({@Query('period') String? period});

  @GET('/analytics/activities/')
  Future<dynamic> getActivities({
    @Query('activity_type') String? activityType,
    @Query('start') String? start,
    @Query('end') String? end,
  });

  @POST('/analytics/activities/')
  Future<dynamic> createActivity(
    @Body() Map<String, dynamic> data,
  );

  @DELETE('/analytics/activities/{id}/')
  Future<void> deleteActivity(@Path('id') String id);

  @GET('/analytics/workouts/')
  Future<dynamic> getWorkouts();

  @POST('/analytics/workouts/')
  Future<dynamic> createWorkout(@Body() Map<String, dynamic> data);

  @DELETE('/analytics/workouts/{id}/')
  Future<void> deleteWorkout(@Path('id') String id);

  @GET('/analytics/body/')
  Future<dynamic> getBodyMetrics();

  @POST('/analytics/body/')
  @MultiPart()
  Future<dynamic> createBodyMetric(
    @Part() Map<String, dynamic> data,
  );

  @POST('/analytics/body/read-weight/')
  @MultiPart()
  Future<dynamic> readBodyWeight(
    @Part() Map<String, dynamic> data,
  );

  @DELETE('/analytics/body/{id}/')
  Future<void> deleteBodyMetric(@Path('id') String id);

  @GET('/analytics/report/')
  Future<dynamic> generateReport({
    @Query('period') String? period,
  });

  /// Prepare a share draft server-side (draft_id + prefilled caption/tags).
  /// Lives are shared as `long_video`; the server writes the Draft row.
  @POST('/analytics/share/prepare/')
  Future<dynamic> sharePrepare(@Body() Map<String, dynamic> body);

  /// Publish a prepared draft — rarely called directly; the composer uses
  /// its own create path and deletes the server draft afterwards.
  @POST('/analytics/share/draft/{id}/publish/')
  Future<dynamic> sharePublish(
    @Path('id') String draftId,
    @Body() Map<String, dynamic> body,
  );

  @GET('/analytics/report/download/')
  Future<dynamic> downloadReport({
    @Query('period') String? period,
    @Query('id') String? id,
  });

  @POST('/analytics/report/share/')
  Future<dynamic> shareReport(@Body() Map<String, dynamic> data);

  @POST('/analytics/{kind}/{id}/share/')
  Future<dynamic> shareActivity(
    @Path('kind') String kind,
    @Path('id') String id,
    @Body() Map<String, dynamic> data,
  );

  /// Correct grammar in a social caption via the AI microservice.
  @POST('/analytics/caption/correct/')
  Future<dynamic> correctCaption(@Body() Map<String, dynamic> data);

  /// Everything due today (routines, countdowns, programme, booking,
  /// meal plan, pending pings) in one envelope payload.
  @GET('/analytics/today/')
  Future<dynamic> getToday();

  /// Highlights captured during one owned activity.
  @GET('/analytics/activities/{id}/highlights/')
  Future<dynamic> getActivityHighlights(@Path('id') String id);

  /// Upload one highlight file (multipart). Prefer the
  /// `uploadActivityHighlight` extension below, which builds the
  /// [FormData] from a file path and omits empty meta fields.
  @POST('/analytics/activities/{id}/highlights/')
  Future<dynamic> uploadActivityHighlightForm(
    @Path('id') String id,
    @Body() FormData data,
  );

  @DELETE('/analytics/activities/{id}/highlights/{highlight_id}/')
  Future<void> deleteActivityHighlight(
    @Path('id') String id,
    @Path('highlight_id') String highlightId,
  );

  /// Highlights captured during one owned timer workout.
  @GET('/analytics/workouts/{id}/highlights/')
  Future<dynamic> getWorkoutHighlights(@Path('id') String id);

  @POST('/analytics/workouts/{id}/highlights/')
  Future<dynamic> uploadWorkoutHighlightForm(
    @Path('id') String id,
    @Body() FormData data,
  );

  @DELETE('/analytics/workouts/{id}/highlights/{highlight_id}/')
  Future<void> deleteWorkoutHighlight(
    @Path('id') String id,
    @Path('highlight_id') String highlightId,
  );

  /// The caller's most recent highlights across activities (rows carry a
  /// nested activity summary).
  @GET('/analytics/highlights/')
  Future<dynamic> getRecentHighlights({@Query('limit') int? limit});
}

/// Builds and sends one highlight upload from a local file path.
///
/// Meta fields are only included when present, so an empty string never
/// reaches the backend's optional-int parsing. Response envelope is
/// `data = highlight`.
extension AnalyticsHighlightUpload on AnalyticsRepository {
  Future<dynamic> uploadActivityHighlight(
    String activityId,
    String filePath,
    String kind, {
    String? caption,
    int? durationMs,
    String? capturedAt,
    int? elapsedSeconds,
    String? exercise,
    int? setNumber,
    String? clientId,
  }) async {
    final filename = filePath.replaceAll('\\', '/').split('/').last;
    final form = FormData.fromMap(<String, dynamic>{
      'file': await MultipartFile.fromFile(filePath, filename: filename),
      'kind': kind,
      if (caption != null && caption.isNotEmpty) 'caption': caption,
      if (durationMs != null) 'duration_ms': durationMs.toString(),
      if (capturedAt != null && capturedAt.isNotEmpty)
        'captured_at': capturedAt,
      if (elapsedSeconds != null)
        'elapsed_seconds': elapsedSeconds.toString(),
      if (exercise != null && exercise.isNotEmpty) 'exercise': exercise,
      if (setNumber != null) 'set_number': setNumber.toString(),
      if (clientId != null && clientId.isNotEmpty) 'client_id': clientId,
    });
    return uploadActivityHighlightForm(activityId, form);
  }

  Future<dynamic> uploadWorkoutHighlight(
    String workoutId,
    String filePath,
    String kind, {
    String? caption,
    int? durationMs,
    String? capturedAt,
    int? elapsedSeconds,
    String? exercise,
    int? setNumber,
    String? clientId,
  }) async {
    final filename = filePath.replaceAll('\\', '/').split('/').last;
    final form = FormData.fromMap(<String, dynamic>{
      'file': await MultipartFile.fromFile(filePath, filename: filename),
      'kind': kind,
      if (caption != null && caption.isNotEmpty) 'caption': caption,
      if (durationMs != null) 'duration_ms': durationMs.toString(),
      if (capturedAt != null && capturedAt.isNotEmpty)
        'captured_at': capturedAt,
      if (elapsedSeconds != null)
        'elapsed_seconds': elapsedSeconds.toString(),
      if (exercise != null && exercise.isNotEmpty) 'exercise': exercise,
      if (setNumber != null) 'set_number': setNumber.toString(),
      if (clientId != null && clientId.isNotEmpty) 'client_id': clientId,
    });
    return uploadWorkoutHighlightForm(workoutId, form);
  }
}
