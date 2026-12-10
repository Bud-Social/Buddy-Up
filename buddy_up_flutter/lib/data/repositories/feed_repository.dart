import 'dart:io';

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';
import '../models/post.dart';

part 'feed_repository.g.dart';

@RestApi()
abstract class FeedRepository {
  factory FeedRepository(Dio dio, {String baseUrl}) = _FeedRepository;

  @GET('/feed/')
  Future<dynamic> getFeed({
    @Query('tab') String? tab,
    @Query('cursor') String? cursor,
    @Query('exclude_post_types') String? excludePostTypes,
  });

  @GET('/feed/{id}/')
  Future<dynamic> getPost(@Path('id') String postId);

  @POST('/feed/create/')
  @MultiPart()
  Future<dynamic> createPost(
    @Part() Map<String, dynamic> data, {
    @Header('Idempotency-Key') String? idempotencyKey,
  });

  @DELETE('/feed/{id}/')
  Future<void> deletePost(@Path('id') String postId);

  @POST('/feed/{id}/react/')
  Future<dynamic> react(@Path('id') String postId, @Body() ReactionInput input);

  @DELETE('/feed/{id}/react/')
  Future<void> unreact(@Path('id') String postId);

  @GET('/feed/{id}/comments/')
  Future<dynamic> getComments(@Path('id') String postId);

  @POST('/feed/{id}/comments/')
  Future<dynamic> addComment(
    @Path('id') String postId,
    @Body() CommentCreateInput input,
  );

  @POST('/feed/comments/media/')
  @MultiPart()
  Future<dynamic> uploadCommentMedia(
    @Part(name: 'file') File file,
    @Part(name: 'media_type') String mediaType,
  );

  /// Make a sticker from a video clip (backend cuts [startMs]..+3000ms).
  /// Returns the uploaded sticker media payload ({url, ...}).
  @POST('/feed/comments/sticker-from-video/')
  @MultiPart()
  Future<dynamic> stickerFromVideo(
    @Part(name: 'file') File file,
    @Part(name: 'start_ms') String startMs,
    @Part(name: 'duration_ms') String durationMs,
  );

  @DELETE('/feed/{id}/comments/{cid}/')
  Future<void> deleteComment(
    @Path('id') String postId,
    @Path('cid') String commentId,
  );

  @GET('/feed/{id}/comments/{cid}/replies/')
  Future<dynamic> getCommentReplies(
    @Path('id') String postId,
    @Path('cid') String commentId,
  );

  /// Report a comment. Body `{reason}` (spam/harassment/sexual/violence/
  /// other) → 201 `{data: {status: 'received'}}`.
  @POST('/feed/posts/{postId}/comments/{commentId}/report/')
  Future<dynamic> reportComment(
    @Path('postId') String postId,
    @Path('commentId') String commentId,
    @Body() Map<String, dynamic> body,
  );

  @POST('/feed/{id}/comments/{cid}/react/')
  Future<dynamic> reactToComment(
    @Path('id') String postId,
    @Path('cid') String commentId,
    @Body() ReactionInput input,
  );

  @DELETE('/feed/{id}/comments/{cid}/react/')
  Future<void> unreactToComment(
    @Path('id') String postId,
    @Path('cid') String commentId,
  );

  @POST('/feed/{id}/repost/')
  Future<dynamic> repost(
    @Path('id') String postId,
    @Body() RepostPayload payload,
  );

  @POST('/feed/{id}/share/')
  Future<dynamic> sharePost(
    @Path('id') String postId,
    @Body() Map<String, dynamic> body,
  );

  @GET('/feed/{id}/shares/')
  Future<dynamic> getPostShares(@Path('id') String postId);

  @POST('/feed/{id}/view/')
  Future<dynamic> recordView(@Path('id') String postId);

  @GET('/feed/creator/insights/')
  Future<dynamic> getCreatorInsights();

  @POST('/feed/{id}/save/')
  Future<dynamic> save(@Path('id') String postId, @Body() SavePayload payload);

  @DELETE('/feed/{id}/save/')
  Future<void> unsave(@Path('id') String postId);

  @POST('/feed/{id}/poll/vote/')
  Future<dynamic> voteOnPoll(
    @Path('id') String postId,
    @Body() Map<String, dynamic> body,
  );

  @POST('/feed/{id}/pin/')
  Future<dynamic> pin(@Path('id') String postId);

  /// Hide a post from the viewer's feed ("Not interested").
  /// Backend may still be rolling out — callers must handle 404 defensively.
  @POST('/feed/{id}/hide/')
  Future<dynamic> hidePost(@Path('id') String postId);

  @DELETE('/feed/{id}/hide/')
  Future<void> unhidePost(@Path('id') String postId);

  /// "Don't suggest this creator" — mute the author.
  @POST('/profiles/{username}/mute/')
  Future<dynamic> muteUser(@Path('username') String username);

  @DELETE('/profiles/{username}/unmute/')
  Future<void> unmuteUser(@Path('username') String username);

  /// File a moderation report. Reason must be one of the backend
  /// ModerationReport.REPORT_REASONS values (spam, harassment, hate_speech,
  /// nudity, adult_ungated, violence, misinformation, impersonation, other).
  @POST('/moderation/reports/')
  Future<dynamic> submitModerationReport(@Body() Map<String, dynamic> body);

  @GET('/feed/saved/')
  Future<dynamic> getSavedPosts({@Query('collection') String? collection});

  @GET('/feed/drafts/')
  Future<dynamic> getDrafts();

  @POST('/feed/drafts/')
  Future<dynamic> saveDraft(@Body() Draft draft);

  @DELETE('/feed/drafts/{id}/')
  Future<void> deleteDraft(@Path('id') String draftId);

  @GET('/feed/workout/analyze/')
  Future<dynamic> analyzeWorkout();

  @GET('/feed/health-insights/')
  Future<dynamic> getHealthInsights({@Query('period') String? period});

  @POST('/feed/workout-form/')
  @MultiPart()
  Future<dynamic> analyzeWorkoutForm(@Part() Map<String, dynamic> data);

  @GET('/sounds/')
  Future<dynamic> getSounds({
    @Query('q') String? q,
    @Query('ordering') String? ordering,
  });

  @POST('/sounds/{id}/use/')
  Future<dynamic> useSound(@Path('id') String soundId);

  @POST('/feed/studio/transcribe/')
  @MultiPart()
  Future<dynamic> transcribeStudioMedia(@Part(name: 'media') File file);

  /// Per-clip captions edited in the Bud Press studio, keyed by a
  /// client-generated item id. Persisted so they survive between studio
  /// sessions and ship with the post as media[].captions.
  @GET('/feed/studio/captions/{item_id}/')
  Future<dynamic> getStudioCaptions(@Path('item_id') String itemId);

  @POST('/feed/studio/captions/{item_id}/')
  Future<dynamic> saveStudioCaptions(
    @Path('item_id') String itemId,
    @Body() Map<String, dynamic> body,
  );
}
