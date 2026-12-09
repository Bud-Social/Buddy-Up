import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'routine_repository.g.dart';

/// Retrofit client for the countdowns `/routines/` endpoints.
///
/// Routines share the countdowns streak engine with the web app; expect the
/// same JSON shape the React app consumes (Rest envelopes, UUID keys,
/// Monday=0 weekdays).
@RestApi()
abstract class RoutineRepository {
  factory RoutineRepository(Dio dio, {String baseUrl}) = _RoutineRepository;

  @GET('/countdowns/routines/')
  Future<dynamic> getRoutines();

  @GET('/countdowns/routines/public/')
  Future<dynamic> getPublicRoutines();

  @POST('/countdowns/routines/')
  Future<dynamic> createRoutine(@Body() Map<String, dynamic> data);

  @GET('/countdowns/routines/{id}/')
  Future<dynamic> getRoutine(@Path('id') String id);

  @PATCH('/countdowns/routines/{id}/')
  Future<dynamic> updateRoutine(
    @Path('id') String id,
    @Body() Map<String, dynamic> data,
  );

  @DELETE('/countdowns/routines/{id}/')
  Future<void> deleteRoutine(@Path('id') String id);

  @POST('/countdowns/routines/reorder/')
  Future<dynamic> reorder(@Body() Map<String, dynamic> body);

  @POST('/countdowns/routines/{id}/checkin/')
  Future<dynamic> checkIn(
    @Path('id') String id,
    @Body() Map<String, dynamic> data,
  );

  @DELETE('/countdowns/routines/{id}/checkins/{checkin_id}/')
  Future<void> deleteCheckIn(
    @Path('id') String id,
    @Path('checkin_id') String checkinId,
  );

  @GET('/countdowns/routines/{id}/checkins/')
  Future<dynamic> getCheckIns(
    @Path('id') String id, {
    @Query('limit') String? limit,
  });

  @GET('/countdowns/routines/{id}/highlights/')
  Future<dynamic> getHighlights(@Path('id') String id);

  @POST('/countdowns/routines/{id}/highlights/')
  @MultiPart()
  Future<dynamic> uploadHighlight(
    @Path('id') String id,
    @Part(name: 'file') MultipartFile file,
    @Part(name: 'kind') String kind,
    @Part(name: 'caption') String caption,
    @Part(name: 'duration_ms') String durationMs,
  );

  @DELETE('/countdowns/routines/{id}/highlights/{highlight_id}/')
  Future<void> deleteHighlight(
    @Path('id') String id,
    @Path('highlight_id') String highlightId,
  );

  /// Share a routine as a feed post or a moment (story). The server builds the
  /// workout-log metrics from the routine and returns the new post's id/type.
  @POST('/countdowns/routines/{id}/share/')
  Future<dynamic> shareRoutine(
    @Path('id') String id,
    @Body() Map<String, dynamic> body,
  );

  @GET('/countdowns/routines/{id}/partners/')
  Future<dynamic> getRoutinePartners(@Path('id') String id);

  @POST('/countdowns/routines/{id}/partners/')
  Future<dynamic> inviteRoutinePartner(
    @Path('id') String id,
    @Body() Map<String, dynamic> body,
  );

  @PATCH('/countdowns/routines/{id}/partners/')
  Future<dynamic> updateRoutinePartner(
    @Path('id') String id,
    @Body() Map<String, dynamic> body,
  );

  /// Join a public / partner-seeking routine as an accepted accountability
  /// partner (direct join; the owner is notified server-side).
  @POST('/countdowns/routines/{id}/join/')
  Future<dynamic> joinRoutine(@Path('id') String id);

  /// Day journal: one log per day (mood + thoughts + captured media).
  @GET('/countdowns/day-logs/')
  Future<dynamic> getDayLog(@Query('date') String date);

  @GET('/countdowns/day-logs/')
  Future<dynamic> listDayLogs({
    @Query('from') String? from,
    @Query('to') String? to,
  });

  @POST('/countdowns/day-logs/')
  Future<dynamic> upsertDayLog(@Body() Map<String, dynamic> data);

  @POST('/countdowns/day-logs/{id}/media/')
  @MultiPart()
  Future<dynamic> uploadDayLogMedia(
    @Path('id') String id,
    @Part(name: 'file') MultipartFile file,
    @Part(name: 'kind') String kind,
    @Part(name: 'caption') String caption,
    @Part(name: 'duration_ms') String durationMs,
    @Part(name: 'captured_at') String capturedAt,
    @Part(name: 'client_id') String clientId,
  );

  @DELETE('/countdowns/day-logs/{id}/media/{media_id}/')
  Future<void> deleteDayLogMedia(
    @Path('id') String id,
    @Path('media_id') String mediaId,
  );
}
