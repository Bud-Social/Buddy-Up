import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'messaging_repository.g.dart';

@RestApi()
abstract class MessagingRepository {
  factory MessagingRepository(Dio dio, {String baseUrl}) = _MessagingRepository;

  @GET('/messaging/conversations/')
  Future<dynamic> getConversations({
    @Query('kind') String? kind,
    @Query('archived') String? archived,
  });

  @POST('/messaging/conversations/start/')
  Future<dynamic> startConversation(@Body() Map<String, dynamic> body);

  @GET('/messaging/conversations/{id}/')
  Future<dynamic> getConversation(@Path('id') String conversationId);

  @GET('/messaging/conversations/{id}/messages/')
  Future<dynamic> getMessages(
    @Path('id') String conversationId, {
    @Query('before') String? before,
    @Query('attachment_type') String? attachmentType,
  });

  @POST('/messaging/conversations/{id}/messages/')
  Future<dynamic> sendMessage(
    @Path('id') String conversationId,
    @Body() Map<String, dynamic> body,
  );

  @POST('/messaging/conversations/{id}/read/')
  Future<dynamic> markRead(@Path('id') String conversationId);

  /// Per-user archive / mute / pin state for this conversation.
  @PATCH('/messaging/conversations/{id}/preferences/')
  Future<dynamic> updateConversationPreferences(
    @Path('id') String conversationId,
    @Body() Map<String, dynamic> body,
  );

  @PATCH('/messaging/conversations/{id}/rename/')
  Future<dynamic> renameConversation(
    @Path('id') String conversationId,
    @Body() Map<String, dynamic> body,
  );

  @POST('/messaging/messages/{mid}/react/')
  Future<dynamic> reactToMessage(
    @Path('mid') String messageId,
    @Body() Map<String, dynamic> body,
  );

  @DELETE('/messaging/messages/{mid}/delete/')
  Future<void> deleteMessage(
    @Path('mid') String messageId,
    @Body() Map<String, dynamic> body,
  );

  @POST('/messaging/upload/')
  @MultiPart()
  Future<dynamic> uploadAttachment(@Part() Map<String, dynamic> file);

  @GET('/messaging/conversations/{id}/calls/')
  Future<dynamic> getCallLogs(@Path('id') String conversationId);

  @POST('/messaging/conversations/{id}/calls/')
  Future<dynamic> logCall(
    @Path('id') String conversationId,
    @Body() Map<String, dynamic> body,
  );

  /// Every call touching the viewer, newest first, with each conversation's
  /// currently-live session folded in (`active_call`) — powers the Calls
  /// tab and its Rejoin pill.
  @GET('/messaging/calls/')
  Future<dynamic> getCallHistory();

  /// Last 24h of `moment` posts from buddies + followed users, grouped by
  /// author — the stories strip on the messages surface.
  @GET('/messaging/stories/')
  Future<dynamic> getStories();

  /// Mark a view-once message as opened by the recipient. The serializer
  /// withholds the media URL from everyone but the sender afterwards.
  @POST('/messaging/messages/{mid}/view-once/')
  Future<dynamic> markViewOnceOpened(@Path('mid') String messageId);

  /// Ring a buddy into the live call for this conversation.
  @POST('/messaging/conversations/{id}/calls/session/add/')
  Future<dynamic> addCallBuddy(
    @Path('id') String conversationId,
    @Body() Map<String, dynamic> body,
  );

  /// Accept or reject a pending voice→video (or video→voice) switch.
  @POST('/messaging/conversations/{id}/calls/session/switch/')
  Future<dynamic> switchCallType(
    @Path('id') String conversationId,
    @Body() Map<String, dynamic> body,
  );

  // ── Multi-party LiveKit calls ────────────────────────────────────────────
  @POST('/messaging/conversations/{id}/calls/session/')
  Future<dynamic> startOrJoinCallSession(
    @Path('id') String conversationId,
    @Body() Map<String, dynamic> body,
  );

  @GET('/messaging/conversations/{id}/calls/session/')
  Future<dynamic> getActiveCallSession(@Path('id') String conversationId);

  @DELETE('/messaging/conversations/{id}/calls/session/')
  Future<dynamic> leaveCallSession(@Path('id') String conversationId);

  @POST('/messaging/messages/{mid}/forward/')
  Future<dynamic> forwardMessage(
    @Path('mid') String messageId,
    @Body() Map<String, dynamic> body,
  );

  @POST('/messaging/link-preview/')
  Future<dynamic> getLinkPreview(@Body() Map<String, dynamic> body);

  // ── Buddy promotion ───────────────────────────────────────────────────────
  // A discovery DM becomes a buddy relationship by asking the other side to
  // accept. 409 when they are already confirmed buddies.
  @POST('/messaging/conversations/{id}/promote/')
  Future<dynamic> promoteConversation(@Path('id') String conversationId);

  /// [id] is the promotion's own uuid (not the conversation id). Only the
  /// other participant may respond; [body] is `{accept: bool}`.
  @POST('/messaging/conversations/promotions/{id}/respond/')
  Future<dynamic> respondToPromotion(
    @Path('id') String promotionId,
    @Body() Map<String, dynamic> body,
  );

  // ── Communities ──────────────────────────────────────────────────────────
  @GET('/messaging/communities/')
  Future<dynamic> getCommunities();

  @POST('/messaging/communities/')
  Future<dynamic> createCommunity(@Body() Map<String, dynamic> body);

  @GET('/messaging/communities/{id}/')
  Future<dynamic> getCommunity(@Path('id') String communityId);

  @PATCH('/messaging/communities/{id}/')
  Future<dynamic> updateCommunity(
    @Path('id') String communityId,
    @Body() Map<String, dynamic> body,
  );

  @POST('/messaging/communities/join/')
  Future<dynamic> joinCommunityByCode(@Body() Map<String, dynamic> body);

  @POST('/messaging/communities/{id}/join/')
  Future<dynamic> joinCommunity(
    @Path('id') String communityId,
    @Body() Map<String, dynamic> body,
  );

  @POST('/messaging/communities/{id}/leave/')
  Future<dynamic> leaveCommunity(@Path('id') String communityId);

  @POST('/messaging/communities/{id}/members/')
  Future<dynamic> addCommunityMembers(
    @Path('id') String communityId,
    @Body() Map<String, dynamic> body,
  );

  @DELETE('/messaging/communities/{id}/members/{uid}/')
  Future<dynamic> removeCommunityMember(
    @Path('id') String communityId,
    @Path('uid') String userId,
  );

  @PATCH('/messaging/communities/{id}/members/{uid}/role/')
  Future<dynamic> setCommunityRole(
    @Path('id') String communityId,
    @Path('uid') String userId,
    @Body() Map<String, dynamic> body,
  );

  @POST('/messaging/communities/{id}/transfer/')
  Future<dynamic> transferCommunityOwnership(
    @Path('id') String communityId,
    @Body() Map<String, dynamic> body,
  );

  @POST('/messaging/communities/{id}/invite/')
  Future<dynamic> rotateInviteCode(@Path('id') String communityId);

  @GET('/messaging/communities/{id}/posts/')
  Future<dynamic> getCommunityPosts(
    @Path('id') String communityId, {
    @Query('author_id') String? authorId,
    @Query('pinned') bool? pinned,
  });

  /// Aggregated community feed (All tab): posts from every joined or public
  /// community in one call, matching the web `/communities/posts/` endpoint.
  @GET('/communities/posts/')
  Future<dynamic> getAllCommunityPosts({@Query('cursor') String? cursor});

  @POST('/messaging/communities/{id}/posts/')
  Future<dynamic> createCommunityPost(
    @Path('id') String communityId,
    @Body() Map<String, dynamic> body,
  );

  @GET('/messaging/communities/{id}/posts/{pid}/')
  Future<dynamic> getCommunityPost(
    @Path('id') String communityId,
    @Path('pid') String postId,
  );

  @PATCH('/messaging/communities/{id}/posts/{pid}/')
  Future<dynamic> updateCommunityPost(
    @Path('id') String communityId,
    @Path('pid') String postId,
    @Body() Map<String, dynamic> body,
  );

  @DELETE('/messaging/communities/{id}/posts/{pid}/')
  Future<dynamic> deleteCommunityPost(
    @Path('id') String communityId,
    @Path('pid') String postId,
  );

  @POST('/messaging/communities/{id}/posts/{pid}/like/')
  Future<dynamic> togglePostLike(
    @Path('id') String communityId,
    @Path('pid') String postId,
  );

  @GET('/messaging/communities/{id}/posts/{pid}/comments/')
  Future<dynamic> getPostComments(
    @Path('id') String communityId,
    @Path('pid') String postId,
  );

  @POST('/messaging/communities/{id}/posts/{pid}/comments/')
  Future<dynamic> addPostComment(
    @Path('id') String communityId,
    @Path('pid') String postId,
    @Body() Map<String, dynamic> body,
  );

  @DELETE('/messaging/communities/{id}/posts/{pid}/comments/{cid}/')
  Future<dynamic> deletePostComment(
    @Path('id') String communityId,
    @Path('pid') String postId,
    @Path('cid') String commentId,
  );

  @POST('/messaging/communities/{id}/posts/{pid}/repost/')
  Future<dynamic> repostCommunityPost(
    @Path('id') String communityId,
    @Path('pid') String postId,
  );

  @POST('/messaging/communities/{id}/posts/{pid}/save/')
  Future<dynamic> saveCommunityPost(
    @Path('id') String communityId,
    @Path('pid') String postId,
  );

  @POST('/messaging/communities/{id}/posts/{pid}/react/')
  Future<dynamic> reactCommunityPost(
    @Path('id') String communityId,
    @Path('pid') String postId,
    @Body() Map<String, dynamic> body,
  );

  @POST('/messaging/communities/{id}/posts/{pid}/view/')
  Future<dynamic> recordCommunityPostView(
    @Path('id') String communityId,
    @Path('pid') String postId,
  );

  // ── Community activities (events / lives / schedules) ─────────────────
  @GET('/messaging/communities/{id}/events/')
  Future<dynamic> getCommunityEvents(@Path('id') String communityId);

  @POST('/messaging/communities/{id}/events/')
  Future<dynamic> createCommunityEvent(
    @Path('id') String communityId,
    @Body() Map<String, dynamic> body,
  );

  @DELETE('/messaging/communities/{id}/events/{eid}/')
  Future<dynamic> deleteCommunityEvent(
    @Path('id') String communityId,
    @Path('eid') String eventId,
  );

  @GET('/messaging/communities/{id}/lives/')
  Future<dynamic> getCommunityLives(@Path('id') String communityId);

  @POST('/messaging/communities/{id}/lives/')
  Future<dynamic> createCommunityLive(
    @Path('id') String communityId,
    @Body() Map<String, dynamic> body,
  );

  @DELETE('/messaging/communities/{id}/lives/{lid}/')
  Future<dynamic> deleteCommunityLive(
    @Path('id') String communityId,
    @Path('lid') String liveId,
  );

  @GET('/messaging/communities/{id}/schedules/')
  Future<dynamic> getCommunitySchedules(@Path('id') String communityId);

  @POST('/messaging/communities/{id}/schedules/')
  Future<dynamic> createCommunitySchedule(
    @Path('id') String communityId,
    @Body() Map<String, dynamic> body,
  );

  @DELETE('/messaging/communities/{id}/schedules/{sid}/')
  Future<dynamic> deleteCommunitySchedule(
    @Path('id') String communityId,
    @Path('sid') String scheduleId,
  );
}
