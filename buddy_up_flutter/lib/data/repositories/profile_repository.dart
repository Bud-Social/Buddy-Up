import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../../core/api/envelope.dart';
import '../models/post.dart';
import '../models/profile.dart';
import '../models/buddy.dart';
import '../models/onboarding.dart';

part 'profile_repository.g.dart';

@RestApi()
abstract class ProfileRepository {
  factory ProfileRepository(Dio dio, {String baseUrl}) = _ProfileRepository;

  @GET('/profiles/me/')
  Future<Profile> getMyProfile();

  @PATCH('/profiles/me/')
  Future<dynamic> updateProfile(@Body() ProfileUpdatePayload payload);

  @POST('/profiles/me/avatar/')
  Future<dynamic> uploadAvatar(@Body() FormData formData);

  @POST('/profiles/me/cover/')
  Future<dynamic> uploadCover(@Body() FormData formData);

  @GET('/profiles/search/')
  Future<dynamic> searchProfiles(
    @Query('q') String query,
    @Query('role') String? role,
    @Query('page') int? page, {
    @Query('location') String? location,
  });

  @GET('/profiles/onboarding/')
  Future<OnboardingData> getOnboarding();

  @POST('/profiles/onboarding/')
  Future<dynamic> saveOnboarding(@Body() OnboardingPayload payload);

  @GET('/profiles/{username}/')
  Future<Profile> getProfile(@Path('username') String username);

  /// Envelope `{data: [...posts], pagination: {count, page, page_size,
  /// has_next, has_previous}}` — parse with [parseProfilePosts] and page
  /// with [hasNextPage].
  @GET('/profiles/{username}/posts/')
  Future<dynamic> getUserPosts(
    @Path('username') String username,
    @Query('page') int? page, {
    @Query('limit') int? limit,
  });

  /// Posts this user reposted, same envelope. Rows are serialized posts
  /// plus `reposted_by{username,display_name,avatar_url,user_id}`,
  /// `reposted_at` and `gym{id,name}|null` (see [Post.repostedByUsername]).
  @GET('/profiles/{username}/reposts/')
  Future<dynamic> getUserReposts(
    @Path('username') String username,
    @Query('page') int? page, {
    @Query('limit') int? limit,
  });

  @POST('/profiles/{username}/buddy/')
  Future<void> sendBuddyRequest(@Path('username') String username);

  @POST('/profiles/{username}/buddy/accept/')
  Future<void> acceptBuddyRequest(@Path('username') String username);

  @POST('/profiles/{username}/buddy/decline/')
  Future<void> declineBuddyRequest(@Path('username') String username);

  @POST('/profiles/{username}/follow/')
  Future<void> followUser(@Path('username') String username);

  @DELETE('/profiles/{username}/follow/')
  Future<void> unfollowUser(@Path('username') String username);

  @POST('/profiles/{username}/block/')
  Future<void> blockUser(@Path('username') String username);

  @DELETE('/profiles/{username}/block/')
  Future<void> unblockUser(@Path('username') String username);

  @POST('/profiles/{username}/ping/')
  Future<void> pingUser(
    @Path('username') String username,
    @Body() PingPayload payload,
  );

  @GET('/profiles/{username}/buddies/')
  Future<dynamic> getBuddies(@Path('username') String username);

  @GET('/profiles/{username}/followers/')
  Future<dynamic> getFollowers(
    @Path('username') String username,
    @Query('page') int? page,
  );

  @GET('/profiles/{username}/following/')
  Future<dynamic> getFollowing(
    @Path('username') String username,
    @Query('page') int? page,
  );

  @GET('/profiles/blocked/')
  Future<dynamic> getBlockedList();

  @GET('/profiles/pending-requests/')
  Future<dynamic> getPendingBuddyRequests();

  @GET('/profiles/recommendations/')
  Future<dynamic> getBuddyRecommendations();

  @GET('/profiles/discover/trending/')
  Future<dynamic> getDiscoverTrending();

  @GET('/profiles/me/search-profile/')
  Future<dynamic> getSearchProfile();

  /// Buddy-search card for someone else. [lat]/[lng] are the *viewer's*
  /// coordinates — the server never discloses another user's location, it
  /// only bands a `distance_km` when both are passed.
  @GET('/profiles/{username}/search-profile/')
  Future<dynamic> getUserSearchProfile(
    @Path('username') String username, {
    @Query('lat') double? lat,
    @Query('lng') double? lng,
  });

  /// One-way buddy interest ("like"). POST creates, DELETE removes; both
  /// answer `{liked, username, liked_me}` — `liked_me` is the back-signal
  /// (has the target already liked me?). 400 on self-like, a block either
  /// way, or a target with no open search profile.
  @POST('/profiles/{username}/interest/')
  Future<dynamic> likeInterest(@Path('username') String username);

  @DELETE('/profiles/{username}/interest/')
  Future<dynamic> unlikeInterest(@Path('username') String username);

  /// Everyone who liked me (`received`) and everyone I liked (`sent`).
  @GET('/profiles/interests/')
  Future<dynamic> getInterests();

  /// Moderation report. [reason] must be one of the backend
  /// ModerationReport.REPORT_REASONS values (spam, harassment, hate_speech,
  /// nudity, adult_ungated, violence, misinformation, impersonation, other).
  @POST('/moderation/reports/')
  Future<dynamic> submitModerationReport(@Body() Map<String, dynamic> body);

  @PUT('/profiles/me/search-profile/')
  Future<dynamic> updateSearchProfile(@Body() Map<String, dynamic> body);

  @GET('/profiles/buddies/nearby/')
  Future<dynamic> getNearbyBuddies({
    @Query('intent') String? intent,
    @Query('mode') String? mode,
    @Query('lat') double? lat,
    @Query('lng') double? lng,
    @Query('radius_km') double? radiusKm,
    @Query('now') bool? now,
    @Query('online') bool? online,
    @Query('has_photo') bool? hasPhoto,
    @Query('goal') String? goal,
    @Query('pace') String? pace,
    @Query('sort') String? sort,
  });
}

/// Parses a profile posts/reposts payload into [Post]s.
///
/// Accepts the `{success, data: [...]}` envelope, a bare list, and legacy
/// DRF `{results}` pages (via `envelope.dart`). Rows are parsed one by one:
/// a malformed legacy row (or a tombstone stub with no author) is skipped
/// or default-filled instead of blanking the whole tab — the previous
/// parsers only read `results` and threw the entire list away on any row
/// error. Reposts rows keep their `reposted_by`/`reposted_at`/`gym` extras
/// on the resulting [Post].
List<Post> parseProfilePosts(dynamic raw) {
  final posts = <Post>[];
  for (final item in dataItems(raw)) {
    if (item is! Map) continue;
    try {
      final json = Map<String, dynamic>.from(item);
      json['id'] = json['id']?.toString() ?? '';
      if ((json['id'] as String).isEmpty) continue;
      json['author_data'] ??= <String, dynamic>{};
      json['created_at'] ??= '';
      final gym = json['gym'];
      if (gym is Map && json['gym_tag_name'] == null) {
        json['gym_tag_name'] = gym['name']?.toString();
      }
      posts.add(Post.fromJson(json));
    } catch (_) {
      // One bad row must never hide the valid ones.
      continue;
    }
  }
  return posts;
}
