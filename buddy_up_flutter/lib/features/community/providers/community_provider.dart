import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/messaging.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/offline/offline_providers.dart';
import '../../../core/offline/offline_sync.dart' show isRetryableOutboxError;
import '../../../data/models/post.dart';
import '../../messaging/providers/messaging_provider.dart'
    show messagingRepositoryProvider;

final communityRepositoryProvider = messagingRepositoryProvider;

/// One aggregated community post with the community it came from, for the
/// feed's "All" tab ribbon.
class CommunityFeedEntry {
  final Post post;
  final String communityId;
  final String communityName;
  final String communityCoverUrl;

  const CommunityFeedEntry({
    required this.post,
    required this.communityId,
    required this.communityName,
    required this.communityCoverUrl,
  });
}

/// Aggregated community feed (All tab). Uses the single
/// `/communities/posts/` endpoint, matching the web `/feed/communities`
/// client instead of looping one request per joined community.
final allCommunityPostsProvider = FutureProvider<List<CommunityFeedEntry>>((
  ref,
) async {
  final raw = await ref
      .read(communityRepositoryProvider)
      .getAllCommunityPosts();
  final data = raw['data'] as List? ?? const <dynamic>[];
  return <CommunityFeedEntry>[
    for (final e in data)
      if (e is Map<String, dynamic>)
        CommunityFeedEntry(
          post: Post.fromJson(e),
          communityId: e['community_id'] as String? ?? '',
          communityName: e['community_name'] as String? ?? '',
          communityCoverUrl: e['community_cover_url'] as String? ?? '',
        ),
  ];
});

List<Conversation> _parseConvList(dynamic data) => (data as List)
    .map((e) => Conversation.fromJson(e as Map<String, dynamic>))
    .toList();

List<CommunityPost> _parsePostList(dynamic data) => (data as List)
    .map((e) => CommunityPost.fromJson(e as Map<String, dynamic>))
    .toList();

/// A CommunityPost tagged with the community it belongs to, for the "All"
/// tab which aggregates posts across every community the user is in.
class CommunityPostEntry {
  final CommunityPost post;
  final String communityId;
  final String communityName;
  final String communityCoverUrl;

  CommunityPostEntry({
    required this.post,
    required this.communityId,
    required this.communityName,
    required this.communityCoverUrl,
  });

  CommunityPostEntry copyWith({
    CommunityPost? post,
    String? communityId,
    String? communityName,
    String? communityCoverUrl,
  }) => CommunityPostEntry(
    post: post ?? this.post,
    communityId: communityId ?? this.communityId,
    communityName: communityName ?? this.communityName,
    communityCoverUrl: communityCoverUrl ?? this.communityCoverUrl,
  );
}

class CommunitiesListState {
  final List<Conversation> mine;
  final List<Conversation> discover;
  final bool isLoading;
  final String? error;

  const CommunitiesListState({
    this.mine = const [],
    this.discover = const [],
    this.isLoading = false,
    this.error,
  });

  CommunitiesListState copyWith({
    List<Conversation>? mine,
    List<Conversation>? discover,
    bool? isLoading,
    String? error,
  }) {
    return CommunitiesListState(
      mine: mine ?? this.mine,
      discover: discover ?? this.discover,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

class CommunitiesListNotifier extends AsyncNotifier<CommunitiesListState> {
  @override
  Future<CommunitiesListState> build() async {
    final raw = await ref.read(communityRepositoryProvider).getCommunities();
    final data = raw['data'] as Map<String, dynamic>;
    return CommunitiesListState(
      mine: _parseConvList(data['mine']),
      discover: _parseConvList(data['discover']),
      isLoading: false,
    );
  }

  Future<void> refresh() async {
    try {
      final raw = await ref.read(communityRepositoryProvider).getCommunities();
      final data = raw['data'] as Map<String, dynamic>;
      state = AsyncValue.data(
        CommunitiesListState(
          mine: _parseConvList(data['mine']),
          discover: _parseConvList(data['discover']),
          isLoading: false,
        ),
      );
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  Future<CommunityDetail?> joinByCode(String inviteCode) async {
    final raw = await ref.read(communityRepositoryProvider).joinCommunityByCode(
      {'invite_code': inviteCode},
    );
    await refresh();
    return CommunityDetail.fromJson(raw['data'] as Map<String, dynamic>);
  }

  Future<CommunityDetail?> create(
    String name, {
    String description = '',
    bool isPublic = true,
    String? groupAvatarUrl,
    Iterable<String> gymIds = const [],
  }) async {
    final raw = await ref.read(communityRepositoryProvider).createCommunity({
      'name': name,
      'description': description,
      'is_public': isPublic,
      if (groupAvatarUrl != null && groupAvatarUrl.isNotEmpty)
        'group_avatar_url': groupAvatarUrl,
      if (gymIds.isNotEmpty)
        'gym_ids': gymIds
            .map((id) => int.tryParse(id) ?? id)
            .toList(growable: false),
    });
    await refresh();
    return CommunityDetail.fromJson(raw['data'] as Map<String, dynamic>);
  }
}

final communitiesListProvider =
    AsyncNotifierProvider<CommunitiesListNotifier, CommunitiesListState>(
      CommunitiesListNotifier.new,
    );

class CommunityFeedState {
  final CommunityDetail? detail;
  final List<CommunityPost> posts;
  final List<CommunityPostEntry> allPosts;
  final bool isLoading;
  final String? error;

  const CommunityFeedState({
    this.detail,
    this.posts = const [],
    this.allPosts = const [],
    this.isLoading = false,
    this.error,
  });

  CommunityFeedState copyWith({
    CommunityDetail? detail,
    List<CommunityPost>? posts,
    List<CommunityPostEntry>? allPosts,
    bool? isLoading,
    String? error,
  }) {
    return CommunityFeedState(
      detail: detail ?? this.detail,
      posts: posts ?? this.posts,
      allPosts: allPosts ?? this.allPosts,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

class CommunityFeedNotifier extends AsyncNotifier<CommunityFeedState> {
  final String communityId;

  CommunityFeedNotifier(this.communityId);

  @override
  Future<CommunityFeedState> build() async {
    final raw = await ref
        .read(communityRepositoryProvider)
        .getCommunity(communityId);
    final detail = CommunityDetail.fromJson(
      raw['data'] as Map<String, dynamic>,
    );
    return CommunityFeedState(detail: detail);
  }

  Future<void> refresh() async {
    final raw = await ref
        .read(communityRepositoryProvider)
        .getCommunity(communityId);
    final detail = CommunityDetail.fromJson(
      raw['data'] as Map<String, dynamic>,
    );
    state = AsyncValue.data(CommunityFeedState(detail: detail));
  }

  Future<void> loadPosts() async {
    try {
      final raw = await ref
          .read(communityRepositoryProvider)
          .getCommunityPosts(communityId);
      state = AsyncValue.data(
        (state.value ?? const CommunityFeedState()).copyWith(
          posts: _parsePostList(raw['data']),
        ),
      );
    } catch (e) {
      // Never turn a failed detail load into a data state with a null detail:
      // that renders as "Community not found" and hides the real error.
      if (state.hasError) return;
      state = AsyncValue.data(
        (state.value ?? const CommunityFeedState()).copyWith(
          error: e.toString(),
        ),
      );
    }
  }

  /// Aggregate posts from ALL communities the user belongs to, tagging each
  /// with its community name + cover so the "All" tab can show a per-community
  /// ribbon. Posts are merged newest-first.
  Future<void> loadAllPosts() async {
    try {
      final raw = await ref.read(communityRepositoryProvider).getCommunities();
      final data = raw['data'] as Map<String, dynamic>?;
      final mine = _parseConvList(data?['mine'] ?? []);
      final entries = <CommunityPostEntry>[];
      for (final conv in mine) {
        if (!conv.isCommunity) continue;
        final postsRaw = await ref
            .read(communityRepositoryProvider)
            .getCommunityPosts(conv.id);
        final posts = _parsePostList(postsRaw['data'] as List);
        for (final p in posts) {
          entries.add(
            CommunityPostEntry(
              post: p,
              communityId: conv.id,
              communityName: conv.groupName,
              communityCoverUrl: conv.coverUrl,
            ),
          );
        }
      }
      entries.sort((a, b) => b.post.createdAt.compareTo(a.post.createdAt));
      state = AsyncValue.data(
        (state.value ?? const CommunityFeedState()).copyWith(allPosts: entries),
      );
    } catch (e) {
      state = AsyncValue.data(
        (state.value ?? const CommunityFeedState()).copyWith(
          allPosts: const [],
          error: e.toString(),
        ),
      );
    }
  }

  /// Creates a community post. Returns true when it was queued offline
  /// instead of posting (the composer tells the user it will sync).
  Future<bool> createPost(
    String body, {
    String mediaUrl = '',
    bool isPersonalExperience = false,
    List<String> evidenceLinks = const [],
  }) async {
    final payload = <String, dynamic>{'body': body};
    // Only remote URLs can ride along in a queued payload; a local path
    // would be sent verbatim by the online path too, so drop it here.
    if (mediaUrl.startsWith('http')) payload['media_url'] = mediaUrl;
    if (isPersonalExperience) payload['is_personal_experience'] = true;
    if (evidenceLinks.isNotEmpty) payload['evidence_links'] = evidenceLinks;
    try {
      await ref
          .read(communityRepositoryProvider)
          .createCommunityPost(communityId, payload);
      await loadPosts();
      return false;
    } catch (e) {
      final ownerId = ref.read(authProvider).user?.id;
      if (ownerId != null && isRetryableOutboxError(e)) {
        final key = 'flutter-${DateTime.now().microsecondsSinceEpoch}';
        await ref
            .read(outboxStoreProvider)
            .add(
              ownerId: ownerId,
              kind: 'community.post_create',
              method: 'POST',
              path: '/messaging/communities/$communityId/posts/',
              body: payload,
              dedupeKey: 'community.post_create:$key',
            );
        await ref.read(offlineSyncServiceProvider).refreshCount(ownerId);
        return true;
      }
      rethrow;
    }
  }

  Future<void> updatePost(String postId, Map<String, dynamic> body) async {
    await ref
        .read(communityRepositoryProvider)
        .updateCommunityPost(communityId, postId, body);
    await loadPosts();
  }

  Future<void> deletePost(String postId) async {
    await ref
        .read(communityRepositoryProvider)
        .deleteCommunityPost(communityId, postId);
    await loadPosts();
  }

  Future<void> updateSettings(
    String name,
    String description,
    bool isPublic, {
    String? groupAvatarUrl,
  }) async {
    await ref.read(communityRepositoryProvider).updateCommunity(communityId, {
      'name': name,
      'description': description,
      'is_public': isPublic,
      if (groupAvatarUrl != null && groupAvatarUrl.isNotEmpty)
        'group_avatar_url': groupAvatarUrl,
    });
    await refresh();
  }

  Future<void> rotateInvite() async {
    await ref.read(communityRepositoryProvider).rotateInviteCode(communityId);
    await refresh();
  }

  Future<void> toggleLike(String postId) async {
    await ref
        .read(communityRepositoryProvider)
        .togglePostLike(communityId, postId);
    await loadPosts();
  }

  Future<void> addComment(String postId, String body) async {
    await ref.read(communityRepositoryProvider).addPostComment(
      communityId,
      postId,
      {'body': body},
    );
    await loadPosts();
  }

  /// Repost a community post — mirrors the feed repost API.
  Future<void> repost(String postId) async {
    final repo = ref.read(communityRepositoryProvider);
    await repo.repostCommunityPost(communityId, postId);
    await loadPosts();
  }

  /// Save/unsave a community post.
  Future<void> save(String postId) async {
    final repo = ref.read(communityRepositoryProvider);
    await repo.saveCommunityPost(communityId, postId);
    await loadPosts();
  }

  /// React to a community post (fire reaction type).
  Future<void> react(String postId, String reaction) async {
    final repo = ref.read(communityRepositoryProvider);
    await repo.reactCommunityPost(communityId, postId, {
      'reaction_type': reaction,
    });
    await loadPosts();
  }

  /// Share a community post.
  Future<void> share(String postId) async {
    await loadPosts();
  }

  Future<void> join() async {
    await ref.read(communityRepositoryProvider).joinCommunity(communityId, {});
    await refresh();
  }

  Future<void> leave() async {
    await ref.read(communityRepositoryProvider).leaveCommunity(communityId);
  }

  Future<void> setRole(String userId, String role) async {
    await ref.read(communityRepositoryProvider).setCommunityRole(
      communityId,
      userId,
      {'role': role},
    );
    await refresh();
  }

  Future<void> transferOwnership(String userId) async {
    await ref.read(communityRepositoryProvider).transferCommunityOwnership(
      communityId,
      {'user_id': userId},
    );
    await refresh();
  }

  Future<void> removeMember(String userId) async {
    await ref
        .read(communityRepositoryProvider)
        .removeCommunityMember(communityId, userId);
    await refresh();
  }

  bool get canManage {
    final role =
        state.value?.detail?.myRole ?? state.value?.detail?.membershipRole;
    return role == 'owner' || role == 'admin';
  }
}

final communityFeedProvider =
    AsyncNotifierProvider.family<
      CommunityFeedNotifier,
      CommunityFeedState,
      String
    >(CommunityFeedNotifier.new);
