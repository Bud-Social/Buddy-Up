import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'countdown_repository.g.dart';

@RestApi()
abstract class CountdownRepository {
  factory CountdownRepository(Dio dio, {String baseUrl}) = _CountdownRepository;

  /// List active countdown templates offered to all users.
  @GET('/countdowns/templates/')
  Future<dynamic> listTemplates();

  /// Signals an automatic countdown can advance on
  /// (`{success, data: [{key, label, unit}]}` envelope).
  @GET('/countdowns/signals/')
  Future<dynamic> listSignals();

  /// Seed default countdown templates (staff only).
  @POST('/countdowns/templates/seed/')
  Future<dynamic> seedTemplates();

  /// List the authenticated user's countdowns.
  @GET('/countdowns/')
  Future<dynamic> listCountdowns({@Query('is_active') bool? isActive});

  // Mutations answer the standard envelope ({success, data: {...countdown},
  // message}), so they stay untyped (`dynamic`) and the provider unwraps —
  // typing them as UserCountdown made Retrofit parse the envelope itself
  // and hand back an empty countdown (id '', count 0).
  /// Create a new countdown.
  @POST('/countdowns/')
  Future<dynamic> createCountdown(@Body() dynamic data);

  /// Get a single countdown.
  @GET('/countdowns/{id}/')
  Future<dynamic> getCountdown(@Path('id') String id);

  /// Update a countdown.
  @PATCH('/countdowns/{id}/')
  Future<dynamic> updateCountdown(@Path('id') String id, @Body() dynamic data);

  /// Delete a countdown.
  @DELETE('/countdowns/{id}/')
  Future<void> deleteCountdown(@Path('id') String id);

  /// Manual check-in: advance a manual countdown by one unit. The backend
  /// accepts an optional `{note}` body; the provider keeps sending none.
  @POST('/countdowns/{id}/checkin/')
  Future<dynamic> checkIn(@Path('id') String id);

  /// Reset a countdown to zero.
  @POST('/countdowns/{id}/reset/')
  Future<dynamic> reset(@Path('id') String id);

  /// Accountability partners for a countdown.
  @GET('/countdowns/{id}/partners/')
  Future<dynamic> getCountdownPartners(@Path('id') String id);

  /// Invite one partner (`{profile_id}` / `{username}`).
  @POST('/countdowns/{id}/partners/')
  Future<dynamic> inviteCountdownPartner(
    @Path('id') String id,
    @Body() dynamic data,
  );

  /// Invite several partners at once:
  /// `{profile_ids, usernames} -> {data: {invited, errors}}`.
  @POST('/countdowns/{id}/partners/bulk/')
  Future<dynamic> inviteCountdownPartnersBulk(
    @Path('id') String id,
    @Body() dynamic data,
  );

  /// Join a partner-seeking countdown directly.
  @POST('/countdowns/{id}/join/')
  Future<dynamic> joinCountdown(@Path('id') String id);

  /// Server endpoint for automatic signals to advance a countdown.
  @POST('/countdowns/auto-advance/')
  Future<dynamic> autoAdvance(@Body() dynamic data);

  /// A countdown's event stream — every check-in, auto-advance, reset and
  /// completion, newest first. The endpoint wraps the list in the standard
  /// `{success, data}` envelope, so this stays untyped and the caller unwraps.
  @GET('/countdowns/{id}/events/')
  Future<dynamic> listEvents(
    @Path('id') String id, {
    @Query('limit') int? limit,
  });
}
