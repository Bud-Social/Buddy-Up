import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:media_kit/media_kit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../../core/analytics/analytics_service.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/post.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/caption_overlay.dart';
import '../../../shared/widgets/creative_overlays.dart';
import '../../../shared/widgets/track_audio_mixer.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/page_loader.dart';
import '../../../shared/widgets/toast.dart';
import '../providers/feed_provider.dart';
import '../widgets/comment_tile.dart';
import 'bud_press_studio_screen.dart';
import '../../../shared/widgets/emoji_picker_sheet.dart';
import '../widgets/repost_indicator.dart';
import '../widgets/share_sheet.dart';

/// Full-screen vertical video feed (Bud Press) over the `videos` tab posts.
///
/// The active page auto-plays muted + looped; tap toggles play/pause, an
/// unmute button lives top-right, right-rail carries like/save/comment and
/// the bottom shows author + caption. Photo posts (multi-item or image
/// media) render as a horizontal swipeable carousel instead.
class BudPressFeedScreen extends ConsumerStatefulWidget {
  /// Optional post to land on (deep link from inline video players).
  final String? initialPostId;

  const BudPressFeedScreen({super.key, this.initialPostId});

  @override
  ConsumerState<BudPressFeedScreen> createState() => _BudPressFeedScreenState();
}


/// Opens the Bud Press studio (capture-first when no layers are passed).
void _openStudio(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => const BudPressStudioScreen(
        initialLayers: [],
        initialVisibility: 'public',
      ),
    ),
  );
}

Widget _studioPlusButton(BuildContext context) {
  return IconButton(
    tooltip: 'Create',
    icon: Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1.6),
      ),
      child: const Icon(LucideIcons.plus, color: Colors.white, size: 20),
    ),
    onPressed: () => _openStudio(context),
  );
}

class _BudPressFeedScreenState extends ConsumerState<BudPressFeedScreen> {
  final PageController _pageController = PageController();
  int _index = 0;
  bool _muted = true;
  bool _jumpedToInitialPost = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      final state = ref.read(feedProvider);
      if (state.activeTab != 'videos' || state.posts.isEmpty) {
        ref.read(feedProvider.notifier).loadFeed(tab: 'videos');
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _maybeJumpToInitialPost(List<Post> posts) {
    if (_jumpedToInitialPost || widget.initialPostId == null) return;
    final target = posts.indexWhere((p) => p.id == widget.initialPostId);
    if (target < 0) return;
    _jumpedToInitialPost = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageController.hasClients) return;
      _pageController.jumpToPage(target);
      setState(() => _index = target);
    });
  }

  void _onPageChanged(int i, int itemCount, bool hasMore) {
    setState(() => _index = i);
    if (i >= itemCount - 1 && hasMore) {
      ref.read(feedProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(feedProvider);
    final notifier = ref.read(feedProvider.notifier);

    if (state.isLoading && state.posts.isEmpty) {
      return const Scaffold(backgroundColor: Colors.black, body: PageLoader());
    }
    if (state.error != null && state.posts.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: ErrorView(
          message: state.error!,
          onRetry: () => notifier.loadFeed(tab: 'videos'),
        ),
      );
    }
    if (state.posts.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          leading: _studioPlusButton(context),
          title: const Text('Bud Press'),
        ),
        body: Center(
          child: Text(
            'No videos yet',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
      );
    }

    final posts = state.posts;
    _maybeJumpToInitialPost(posts);

    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: _studioPlusButton(context),
        title: const Text(
          'Bud Press',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: PageView.builder(
        scrollDirection: Axis.vertical,
        controller: _pageController,
        itemCount: posts.length,
        onPageChanged: (i) => _onPageChanged(i, posts.length, state.hasMore),
        itemBuilder: (context, i) {
          final post = posts[i];
          return _isVideoPost(post)
              ? _BudPressVideoPage(
                  post: post,
                  active: i == _index,
                  muted: _muted,
                  onToggleMute: () => setState(() => _muted = !_muted),
                )
              : _BudPressPhotoPage(post: post, active: i == _index);
        },
      ),
    );
  }

  /// Single-video posts play inline; everything else (multi-item or image
  /// media, or legacy url-only posts) uses the photo carousel.
  bool _isVideoPost(Post post) {
    if (post.media.isNotEmpty) {
      return post.media.length == 1 && post.media.first.isVideo;
    }
    return post.mediaUrls.length == 1 && _looksLikeVideo(post.mediaUrls.first);
  }

  static bool _looksLikeVideo(String url) {
    final lower = url.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.webm') ||
        lower.contains('/video/upload');
  }
}

/// Bottom overlay shared by video and photo pages.
class _PostMeta extends ConsumerStatefulWidget {
  final Post post;
  final VoidCallback onProfileTap;

  const _PostMeta({required this.post, required this.onProfileTap});

  @override
  ConsumerState<_PostMeta> createState() => _PostMetaState();
}

class _PostMetaState extends ConsumerState<_PostMeta> {
  bool _following = false;
  bool _pending = false;

  Post get _post => widget.post;

  static String _count(int n) {
    if (n < 1000) return '$n';
    if (n < 1000000) return '${(n / 1000).toStringAsFixed(1)}k';
    return '${(n / 1000000).toStringAsFixed(1)}m';
  }

  Future<void> _toggleFollow() async {
    if (_pending) return;
    setState(() {
      _pending = true;
      _following = !_following;
    });
    AnalyticsService.instance.track(
      'feed.post_interaction',
      surface: 'bud_press',
      objectType: 'post',
      objectId: _post.id,
      properties: {'action': _following ? 'follow' : 'unfollow'},
    );
    try {
      final repo = ProfileRepository(ApiClient().dio);
      if (_following) {
        await repo.followUser(_post.authorData.username);
      } else {
        await repo.unfollowUser(_post.authorData.username);
      }
    } catch (_) {
      if (mounted) setState(() => _following = !_following);
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  void _trackProfileTap() {
    AnalyticsService.instance.track(
      'feed.post_interaction',
      surface: 'bud_press',
      objectType: 'post',
      objectId: _post.id,
      properties: {'action': 'profile'},
    );
    widget.onProfileTap();
  }

  @override
  Widget build(BuildContext context) {
    final post = _post;
    final viewer = ref.watch(authProvider).profile;
    // Engagement reflects the ORIGINAL on repost rows so counts never zero out.
    final viewCount = post.isRepost && post.originalPostData != null
        ? post.originalPostData!.viewCount
        : post.viewCount;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (post.isRepostedByMe)
              RepostIndicator(
                reposters: post.reposters,
                username: 'You',
                viewerReposted: true,
                viewerAvatarUrl: viewer?.avatarUrl,
                viewerDisplayName: viewer?.displayName,
              ),
            Row(
              children: [
                GestureDetector(
                  onTap: _trackProfileTap,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Avatar(
                        src: post.authorData.avatarUrl,
                        alt: post.authorData.displayName,
                        size: AvatarSize.sm,
                        verificationStatus: post.authorData.verificationStatus,
                        isLive: post.isLive,
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            post.authorData.displayName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            '@${post.authorData.username}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.eye,
                      color: Colors.white70,
                      size: 13,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      _count(viewCount),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _pending ? null : _toggleFollow,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _following
                        ? Colors.white70
                        : BuddyColors.green,
                    side: BorderSide(
                      color: _following ? Colors.white38 : BuddyColors.green,
                    ),
                    minimumSize: const Size(0, 30),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: Text(_following ? 'Following' : 'Follow'),
                ),
              ],
            ),
            if (post.body.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                post.body,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.35,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Right-rail action buttons (like / repost / save / comment / share / views).
class _ActionRail extends StatelessWidget {
  final Post post;
  final String? viewerAvatarUrl;
  final VoidCallback onLike;
  final VoidCallback onRepost;
  final VoidCallback onSave;
  final VoidCallback onComment;
  final VoidCallback onShare;

  const _ActionRail({
    required this.post,
    this.viewerAvatarUrl,
    required this.onLike,
    required this.onRepost,
    required this.onSave,
    required this.onComment,
    required this.onShare,
  });

  static String _count(int n) {
    if (n < 1000) return '$n';
    if (n < 1000000) return '${(n / 1000).toStringAsFixed(1)}k';
    return '${(n / 1000000).toStringAsFixed(1)}m';
  }

  @override
  Widget build(BuildContext context) {
    final likes = post.reactionCounts.values.fold(0, (a, b) => a + b);
    final showRepostBadge = (viewerAvatarUrl ?? '').isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _RailButton(
          icon: LucideIcons.heart,
          color: post.userReaction != null ? BuddyColors.red : Colors.white,
          label: _count(likes),
          onTap: onLike,
        ),
        const SizedBox(height: 18),
        _RailButton(
          icon: LucideIcons.messageCircle,
          color: Colors.white,
          label: _count(post.commentCount),
          onTap: onComment,
        ),
        const SizedBox(height: 18),
        Stack(
          clipBehavior: Clip.none,
          children: [
            _RailButton(
              icon: LucideIcons.repeat2,
              color: post.isRepostedByMe ? BuddyColors.green : Colors.white,
              label: _count(post.repostCount),
              onTap: onRepost,
            ),
            // Viewer avatar pops in on repost, animates out on unrepost.
            if (showRepostBadge)
              Positioned(
                right: -4,
                top: -6,
                child: AnimatedScale(
                  scale: post.isRepostedByMe ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutBack,
                  child: AnimatedOpacity(
                    opacity: post.isRepostedByMe ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      key: const ValueKey('bud-press-repost-avatar'),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: BuddyColors.green,
                          width: 1.5,
                        ),
                      ),
                      child: Avatar(
                        src: viewerAvatarUrl,
                        alt: '?',
                        size: AvatarSize.xs,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        _RailButton(
          icon: LucideIcons.bookmark,
          color: post.isSaved ? BuddyColors.green : Colors.white,
          label: _count(post.saveCount),
          onTap: onSave,
        ),
        const SizedBox(height: 18),
        _RailButton(
          icon: LucideIcons.share2,
          color: Colors.white,
          label: _count(post.shareCount),
          onTap: onShare,
        ),
        const SizedBox(height: 18),
        _RailButton(
          icon: LucideIcons.eye,
          color: Colors.white,
          label: _count(post.viewCount),
        ),
      ],
    );
  }
}

class _RailButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String? label;
  final VoidCallback? onTap;

  const _RailButton({
    required this.icon,
    required this.color,
    this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 26),
        if (label != null) ...[
          const SizedBox(height: 2),
          Text(
            label!,
            style: const TextStyle(color: Colors.white, fontSize: 11),
          ),
        ],
      ],
    );
    if (onTap == null) return content;
    return GestureDetector(onTap: onTap, child: content);
  }
}

/// Comments open as an in-feed scaled sheet (see [_BudPressCommentsSheet]).
void _trackCommentOpen(Post post) {
  AnalyticsService.instance.track(
    'feed.post_opened',
    surface: 'bud_press',
    objectType: 'post',
    objectId: post.id,
    properties: {'feed_tab': 'videos'},
  );
  AnalyticsService.instance.track(
    'feed.post_interaction',
    surface: 'bud_press',
    objectType: 'post',
    objectId: post.id,
    properties: {'action': 'comment'},
  );
  AnalyticsService.instance.track(
    'feed.comment_focus',
    surface: 'bud_press',
    objectType: 'post',
    objectId: post.id,
  );
}

void _trackRailInteraction(Post post, String action) {
  AnalyticsService.instance.track(
    'feed.post_interaction',
    surface: 'bud_press',
    objectType: 'post',
    objectId: post.id,
    properties: {'action': action},
  );
}

Future<void> _reactToPost(WidgetRef ref, Post post) async {
  if (post.userReaction != null) return;
  _trackRailInteraction(post, 'like');
  // The react endpoint returns reaction_counts (not a Post); the provider
  // applies the optimistic update and rolls back on failure.
  await ref.read(feedProvider.notifier).reactTo(post.id, '💪');
}

Future<void> _savePost(WidgetRef ref, Post post) async {
  final repo = ref.read(feedRepositoryProvider);
  _trackRailInteraction(post, post.isSaved ? 'unsave' : 'save');
  try {
    if (post.isSaved) {
      await repo.unsave(post.id);
    } else {
      await repo.save(post.id, const SavePayload());
    }
    ref
        .read(feedProvider.notifier)
        .updatePostInList(post.copyWith(isSaved: !post.isSaved));
  } catch (_) {}
}

/// In-feed threaded comments sheet: opened over the (shrunk) video with a
/// DraggableScrollableSheet (initial .65 / min .35 / max .92), comments list
/// scrolling inside and the composer pinned to the bottom.
class _BudPressCommentsSheet extends ConsumerStatefulWidget {
  final String postId;
  final VoidCallback onClose;
  const _BudPressCommentsSheet({required this.postId, required this.onClose});

  @override
  ConsumerState<_BudPressCommentsSheet> createState() =>
      _BudPressCommentsSheetState();
}

class _BudPressCommentsSheetState extends ConsumerState<_BudPressCommentsSheet> {
  final TextEditingController _controller = TextEditingController();
  final Set<String> _expanded = {};
  String? _replyToId;
  String? _replyToName;
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final body = _controller.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final repo = ref.read(feedRepositoryProvider);
      await repo.addComment(
        widget.postId,
        CommentCreateInput(body: body, parentId: _replyToId),
      );
      _controller.clear();
      final parent = _replyToId;
      setState(() {
        _replyToId = null;
        _replyToName = null;
      });
      ref.invalidate(commentsProvider(widget.postId));
      if (parent != null) {
        ref.invalidate(commentRepliesProvider((widget.postId, parent)));
      }
      AnalyticsService.instance.track(
        'feed.comment_submitted',
        surface: 'bud_press',
        objectType: 'post',
        objectId: widget.postId,
      );
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          apiErrorMessage(e, fallback: 'Could not post your comment.'),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _handleCommentReact(Comment comment) async {
    final repo = ref.read(feedRepositoryProvider);
    try {
      if (comment.userReaction != null) {
        await repo.unreactToComment(widget.postId, comment.id);
      } else {
        await repo.reactToComment(
          widget.postId,
          comment.id,
          const ReactionInput(reactionType: '💪'),
        );
      }
      ref.invalidate(commentsProvider(widget.postId));
      if (_expanded.contains(comment.rootId)) {
        ref.invalidate(commentRepliesProvider((widget.postId, comment.rootId)));
      }
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          apiErrorMessage(e, fallback: 'Could not update the comment reaction.'),
        );
      }
    }
  }

  Future<void> _handleCommentReport(Comment comment, String reason) async {
    final repo = ref.read(feedRepositoryProvider);
    try {
      await repo.reportComment(widget.postId, comment.id, {'reason': reason});
      if (mounted) showToast(context, 'Reported — our team will review');
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          apiErrorMessage(e, fallback: 'Could not report this comment.'),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final commentsAsync = ref.watch(commentsProvider(widget.postId));
    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.35,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) => Container(
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: const [
            BoxShadow(color: Colors.black45, blurRadius: 24, spreadRadius: 2),
          ],
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Center(
                      child: Text(
                        'Comments',
                        style: TextStyle(
                          color: cs.onSurface,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(LucideIcons.x, color: cs.onSurfaceVariant),
                    onPressed: widget.onClose,
                  ),
                ],
              ),
            ),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Expanded(
              child: commentsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(
                  child: Text(
                    apiErrorMessage(e, fallback: 'Could not load comments.'),
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ),
                data: (comments) {
                  if (comments.isEmpty) {
                    return ListView(
                      controller: scrollController,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(32),
                          child: Center(
                            child: Text(
                              'No comments yet. Be the first!',
                              style: TextStyle(color: cs.onSurfaceVariant),
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  return ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    itemCount: comments.length,
                    itemBuilder: (_, i) {
                      final c = comments[i];
                      final isExpanded = _expanded.contains(c.id);
                      final repliesAsync = isExpanded
                          ? ref.watch(commentRepliesProvider((widget.postId, c.id)))
                          : null;
                      return CommentTile(
                        comment: c,
                        onReply: (comment) => setState(() {
                          // Flatten: reply target is the thread ROOT.
                          _replyToId = comment.rootId;
                          _replyToName = comment.authorData.displayName;
                        }),
                        onReact: (comment, reaction) => _handleCommentReact(comment),
                        onReport: (comment, reason) =>
                            _handleCommentReport(comment, reason),
                        onViewReplies: (comment) => setState(() {
                          if (_expanded.contains(comment.id)) {
                            _expanded.remove(comment.id);
                          } else {
                            _expanded.add(comment.id);
                          }
                        }),
                        isRepliesExpanded: isExpanded,
                        replies: isExpanded
                            ? repliesAsync?.maybeWhen(data: (d) => d, orElse: () => null)
                            : null,
                      );
                    },
                  );
                },
              ),
            ),
            if (_replyToId != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Row(
                  children: [
                    Text(
                      'Replying to @${_replyToName ?? ''}',
                      style: const TextStyle(color: BuddyColors.green, fontSize: 12),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => setState(() {
                        _replyToId = null;
                        _replyToName = null;
                      }),
                      child: Icon(LucideIcons.x, size: 16, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: BoxDecoration(
                  color: cs.surface,
                  border: Border(top: BorderSide(color: cs.outlineVariant)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        maxLines: 3,
                        minLines: 1,
                        style: TextStyle(color: cs.onSurface),
                        decoration: InputDecoration(
                          hintText: _replyToId != null ? 'Reply…' : 'Add a comment…',
                          hintStyle: TextStyle(color: cs.onSurfaceVariant),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(color: cs.outlineVariant),
                          ),
                          filled: true,
                          fillColor: cs.surfaceContainerHighest,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                        onSubmitted: (_) => _submit(),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Add emoji',
                      icon: Icon(LucideIcons.smile, color: cs.onSurfaceVariant),
                      onPressed: () async {
                        final emoji = await showEmojiPickerSheet(context);
                        if (emoji == null) return;
                        final text = _controller.text;
                        final sel = _controller.selection;
                        final start = sel.start < 0 ? text.length : sel.start;
                        final end = sel.end < 0 ? text.length : sel.end;
                        _controller.text = '${text.substring(0, start)}$emoji${text.substring(end)}';
                        _controller.selection = TextSelection.collapsed(offset: start + emoji.length);
                      },
                    ),
                    IconButton(
                      tooltip: 'Send',
                      icon: _sending
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(LucideIcons.send, color: BuddyColors.green),
                      onPressed: _sending ? null : _submit,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One full-screen video page. The player is created per page and disposed
/// when the page scrolls out of the PageView cache; [active] gates playback.
class _BudPressVideoPage extends ConsumerStatefulWidget {
  final Post post;
  final bool active;
  final bool muted;
  final VoidCallback onToggleMute;

  const _BudPressVideoPage({
    required this.post,
    required this.active,
    required this.muted,
    required this.onToggleMute,
  });

  @override
  ConsumerState<_BudPressVideoPage> createState() => _BudPressVideoPageState();
}

class _BudPressVideoPageState extends ConsumerState<_BudPressVideoPage> {
  Player? _player;
  VideoController? _controller;
  StreamSubscription<Duration>? _positionSub;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false;
  bool _opened = false;
  bool _viewRecorded = false;
  int _activePlayMs = 0;
  int _lastTickMs = 0;
  Offset? _dragStart;
  final TrackAudioMixer _mixer = TrackAudioMixer();
  bool _commentsOpen = false;
  bool _showHeartBurst = false;
  Offset _heartPosition = const Offset(0.5, 0.5);
  Timer? _heartTimer;
  bool _repostBusy = false;
  DateTime? _focusStart;
  String? _focusPostId;

  // ── Playback-heartbeat watch time (feed.video_watch) ────────────────────────
  // Accumulates real playback time (active page AND player actually playing)
  // in 1s ticks and emits an event every 5s, plus a partial flush on pause /
  // page change / dispose so short watches are not lost.
  static const int _watchHeartbeatIntervalMs = 5000;
  Timer? _watchTicker;
  int _watchBufferMs = 0;

  Post get _post => widget.post;
  PostMedia get _media => _post.media.isNotEmpty
      ? _post.media.first
      : PostMedia(url: _post.mediaUrls.first, mediaType: 'video');

  int get _trimStartMs => _media.trimStartMs ?? 0;
  int? get _trimEndMs => _media.trimEndMs;

  @override
  void initState() {
    super.initState();
    _setupPlayer();
    if (widget.active) _beginFocus();
    _watchTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!widget.active || !_playing) return;
      _watchBufferMs += 1000;
      if (_watchBufferMs >= _watchHeartbeatIntervalMs) _flushWatch();
    });
  }

  void _setupPlayer() {
    final player = Player();
    _player = player;
    _controller = VideoController(player);
    _positionSub = player.stream.position.listen(_onPosition);
    player.stream.duration.listen((d) {
      if (mounted) setState(() => _duration = d);
    });
    player.stream.playing.listen((p) {
      if (!mounted) return;
      // Pause flushes any buffered playback time so short watches count.
      if (!p && _playing) _flushWatch();
      setState(() => _playing = p);
    });
    player.setVolume(widget.muted ? 0 : _soundVolume);
    _syncMixerTracks();
    if (widget.active) _startPlayback();
  }

  /// Parametric studio mix for this clip: added tracks + attached sound.
  void _syncMixerTracks() {
    final meta = _media.editMeta;
    final tracks = <TrackCue>[];
    final rawTracks = meta?['audio_tracks'];
    if (rawTracks is List) {
      var i = 0;
      for (final raw in rawTracks) {
        if (raw is! Map) continue;
        final url = raw['url'] as String?;
        if (url == null || url.isEmpty) continue;
        tracks.add(
          TrackCue(
            id: 'track-$i',
            url: url,
            volume: ((raw['volume'] as num?)?.toDouble() ?? 100),
            startMs: (raw['start_ms'] as num?)?.toInt() ?? 0,
            durationMs: (raw['duration_ms'] as num?)?.toInt(),
            fadeInMs: (raw['fade_in_ms'] as num?)?.toInt() ?? 0,
            fadeOutMs: (raw['fade_out_ms'] as num?)?.toInt() ?? 0,
            ducking: raw['ducking'] == true,
          ),
        );
        i++;
      }
    }
    final soundUrl = _media.soundAudioUrl;
    if (soundUrl != null && soundUrl.isNotEmpty) {
      final placement = meta?['sound_placement'];
      final asMap = placement is Map ? placement : <String, dynamic>{};
      tracks.add(
        TrackCue(
          id: 'attached-sound',
          url: soundUrl,
          volume: _soundVolume,
          offsetMs: (asMap['start_ms'] as num?)?.toInt() ?? 0,
          fadeInMs: (asMap['fade_in_ms'] as num?)?.toInt() ?? 0,
          fadeOutMs: (asMap['fade_out_ms'] as num?)?.toInt() ?? 0,
        ),
      );
    }
    _mixer.setTracks(tracks);
  }

  double get _soundVolume {
    final v = _media.soundVolume;
    if (v == null) return 100;
    return (v <= 1.0 ? v * 100 : v).clamp(0, 100).toDouble();
  }

  Future<void> _startPlayback() async {
    final player = _player;
    if (player == null) return;
    if (_media.url.isEmpty) return;
    if (!_opened) {
      await player.open(Media(_media.url), play: true);
      _opened = true;
    } else if (!player.state.playing) {
      await player.play();
    }
    setState(() => _playing = true);
  }

  void _onPosition(Duration position) {
    if (!mounted) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (widget.active && _playing && _lastTickMs > 0) {
      _activePlayMs += nowMs - _lastTickMs;
      if (!_viewRecorded && _activePlayMs >= 2000) {
        _viewRecorded = true;
        ref.read(feedProvider.notifier).recordViewById(_post.id);
      }
    }
    _lastTickMs = nowMs;
    setState(() => _position = position);
    // Keep the parametric mix glued to the video clock.
    unawaited(
      _mixer.sync(
        position.inMilliseconds,
        widget.active && _playing && !widget.muted,
      ),
    );
    // Trim loop: jump back to the in-point when the out-point is crossed.
    final endMs = _trimEndMs;
    if (endMs != null && endMs > _trimStartMs) {
      if (position.inMilliseconds >= endMs) {
        _player?.seek(Duration(milliseconds: _trimStartMs));
      }
    }
  }

  void _togglePlayPause() {
    final player = _player;
    if (player == null) return;
    if (_playing) {
      player.pause();
      setState(() => _playing = false);
    } else {
      player.play();
      setState(() => _playing = true);
    }
  }

  /// Engagement targets the ORIGINAL on repost rows so counts never zero out.
  String get _engagementId => _post.isRepost && _post.originalPostData != null
      ? _post.originalPostData!.id
      : _post.id;

  Map<String, int> get _engagementCounts =>
      _post.isRepost && _post.originalPostData != null
      ? _post.originalPostData!.reactionCounts
      : _post.reactionCounts;

  String? get _engagementReaction =>
      _post.isRepost && _post.originalPostData != null
      ? _post.originalPostData!.userReaction
      : _post.userReaction;

  void _patchEngagement({String? userReaction, Map<String, int>? counts}) {
    final orig = _post.originalPostData;
    final updated = _post.copyWith(
      userReaction: userReaction,
      reactionCounts: counts ?? _post.reactionCounts,
      originalPostData: orig == null
          ? null
          : orig.copyWith(
              userReaction: userReaction,
              reactionCounts: counts ?? orig.reactionCounts,
            ),
    );
    ref.read(feedProvider.notifier).updatePostInList(updated);
  }

  Future<void> _handleReact() async {
    const emoji = '💪';
    _trackRailInteraction(
      _post,
      _engagementReaction == emoji ? 'unlike' : 'like',
    );
    final counts = Map<String, int>.from(_engagementCounts);
    final prevReaction = _engagementReaction;
    final prevCounts = Map<String, int>.from(counts);
    if (prevReaction == emoji) {
      counts[emoji] = (counts[emoji] ?? 1) - 1;
      if (counts[emoji]! <= 0) counts.remove(emoji);
      _patchEngagement(userReaction: null, counts: counts);
      try {
        await ref.read(feedRepositoryProvider).unreact(_engagementId);
      } catch (_) {
        _patchEngagement(userReaction: prevReaction, counts: prevCounts);
      }
      return;
    }
    if (prevReaction != null) {
      counts[prevReaction] = (counts[prevReaction] ?? 1) - 1;
      if (counts[prevReaction]! <= 0) counts.remove(prevReaction);
    }
    counts[emoji] = (counts[emoji] ?? 0) + 1;
    _patchEngagement(userReaction: emoji, counts: counts);
    try {
      await ref
          .read(feedRepositoryProvider)
          .react(_engagementId, const ReactionInput(reactionType: emoji));
    } catch (_) {
      _patchEngagement(userReaction: prevReaction, counts: prevCounts);
    }
  }

  void _handleSave() {
    _trackRailInteraction(_post, _post.isSaved ? 'unsave' : 'save');
    _savePost(ref, _post);
  }

  void _handleRepost() {
    if (_repostBusy) return;
    _repostBusy = true;
    HapticFeedback.lightImpact();
    _trackRailInteraction(_post, _post.isRepostedByMe ? 'unrepost' : 'repost');
    ref.read(feedProvider.notifier).toggleRepost(_post.id);
    Future.delayed(const Duration(milliseconds: 450), () => _repostBusy = false);
  }

  void _onDoubleTapVideo(Offset localPosition) {
    final size = context.size;
    _heartTimer?.cancel();
    setState(() {
      _heartPosition = size == null
          ? const Offset(0.5, 0.5)
          : Offset(localPosition.dx / size.width, localPosition.dy / size.height);
      _showHeartBurst = true;
    });
    HapticFeedback.mediumImpact();
    _handleReact();
    _heartTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _showHeartBurst = false);
    });
  }

  void _handleShare() {
    _trackRailInteraction(_post, 'share');
    ShareSheet.show(context, _post);
  }

  void _handleComment() {
    if (_post.commentsDisabled) {
      showToast(context, 'Comments are turned off for this post');
      return;
    }
    _trackCommentOpen(_post);
    setState(() => _commentsOpen = true);
  }

  /// Visibility-based focus time for the active page, reported when the page
  /// loses focus or is disposed. Single track call, no per-frame work.
  void _beginFocus() {
    _focusStart = DateTime.now();
    _focusPostId = widget.post.id;
  }

  void _reportFocus() {
    final start = _focusStart;
    _focusStart = null;
    if (start == null) return;
    final ms = DateTime.now().difference(start).inMilliseconds;
    if (ms < 250) return;
    AnalyticsService.instance.track(
      'feed.post_focus',
      surface: 'bud_press',
      objectType: 'post',
      objectId: _focusPostId ?? widget.post.id,
      properties: {
        // Web contract parity: duration_ms + low-cardinality bucket.
        'duration_ms': ms,
        'duration_bucket': _bucketFocusDuration(ms),
        'focus_ms': ms, // legacy alias, kept for old dashboards
        'view_recorded': _viewRecorded,
      },
    );
  }

  /// Buckets a focus duration (keeps the event low-cardinality). Mirrors the
  /// web PostCard.bucketFocusDuration thresholds.
  static String _bucketFocusDuration(int ms) {
    if (ms < 1000) return '<1s';
    if (ms < 3000) return '1-3s';
    if (ms < 10000) return '3-10s';
    return '10s+';
  }

  /// Emit a `feed.video_watch` heartbeat with the buffered playback time.
  /// Never throws — analytics must not break playback.
  void _flushWatch() {
    final pending = _watchBufferMs;
    _watchBufferMs = 0;
    if (pending < 1000) return;
    AnalyticsService.instance.track(
      'feed.video_watch',
      surface: 'bud_press',
      objectType: 'post',
      objectId: widget.post.id,
      properties: {
        'delta_ms': pending,
        'position_ms': _position.inMilliseconds,
      },
    );
  }

  @override
  void didUpdateWidget(covariant _BudPressVideoPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) {
      if (widget.active) {
        _beginFocus();
        _startPlayback();
      } else {
        _reportFocus();
        _flushWatch();
        _player?.pause();
        setState(() => _playing = false);
      }
    }
    if (widget.post.id != oldWidget.post.id && widget.active) {
      _reportFocus();
      _flushWatch();
      _beginFocus();
    }
    if (widget.muted != oldWidget.muted) {
      _player?.setVolume(widget.muted ? 0 : _soundVolume);
      if (widget.muted) unawaited(_mixer.silence());
    }
    if (widget.post.id != oldWidget.post.id) _syncMixerTracks();
  }

  @override
  void deactivate() {
    _player?.pause();
    unawaited(_mixer.silence());
    super.deactivate();
  }

  @override
  void dispose() {
    _heartTimer?.cancel();
    _watchTicker?.cancel();
    _reportFocus();
    _flushWatch();
    _positionSub?.cancel();
    _player?.dispose();
    unawaited(_mixer.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final duration = _duration.inMilliseconds > 0
        ? _duration.inMilliseconds
        : (_media.durationMs ?? 0);
    final progress = duration > 0
        ? (_position.inMilliseconds / duration).clamp(0.0, 1.0)
        : 0.0;
    // Engagement reflects the ORIGINAL on repost rows.
    final orig = _post.originalPostData;
    final engagement = _post.isRepost && orig != null
        ? _post.copyWith(
            reactionCounts: orig.reactionCounts,
            userReaction: orig.userReaction,
            commentCount: orig.commentCount,
            repostCount: orig.repostCount,
            saveCount: orig.saveCount,
            shareCount: orig.shareCount,
          )
        : _post;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (controller != null)
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: _commentsOpen ? 0.35 : 1.0),
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeInOut,
            builder: (context, fraction, child) {
              final h = MediaQuery.sizeOf(context).height;
              return Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: h * fraction,
                child: child!,
              );
            },
            child: GestureDetector(
            onTap: _togglePlayPause,
            onDoubleTapDown: (d) => _onDoubleTapVideo(d.localPosition),
            onHorizontalDragStart: (d) => _dragStart = d.globalPosition,
            onHorizontalDragEnd: (d) {
              final start = _dragStart;
              _dragStart = null;
              if (start == null) return;
              final dx = d.globalPosition.dx - start.dx;
              final dy = (d.globalPosition.dy - start.dy).abs();
              // Deliberate left swipe opens the creator's profile.
              if (dx < -80 && dx.abs() > dy * 1.5) {
                _trackRailInteraction(_post, 'profile');
                context.push('/${_post.authorData.username}');
              }
            },
            child: ColorFiltered(
              // Replay the studio look (filter preset + adjustments stored
              // in edit_meta) exactly as the studio preview and web show it.
              colorFilter: ColorFilter.matrix(
                filterMatrixForMeta(_media.editMeta),
              ),
              child: Video(
                controller: controller,
                fit: BoxFit.cover,
                controls: NoVideoControls,
                wakelock: true,
              ),
            ),
            ),
          )
        else
          const ColoredBox(color: Colors.black),
        // Poster while the stream buffers.
        if (!_playing)
          IgnorePointer(
            child: Container(color: Colors.black, child: _buildPoster()),
          ),
        if (!_playing)
          const Center(
            child: Icon(LucideIcons.play, color: Colors.white70, size: 72),
          ),
        // Right rail.
        Positioned(
          right: 12,
          bottom: 120,
          child: _ActionRail(
            post: engagement,
            viewerAvatarUrl: ref.watch(authProvider).profile?.avatarUrl,
            onLike: _handleReact,
            onRepost: _handleRepost,
            onSave: _handleSave,
            onComment: _handleComment,
            onShare: _handleShare,
          ),
        ),
        // Unmute button.
        Positioned(
          top: MediaQuery.paddingOf(context).top + 8,
          right: 12,
          child: IconButton(
            style: IconButton.styleFrom(backgroundColor: Colors.black38),
            icon: Icon(
              widget.muted ? LucideIcons.volumeX : LucideIcons.volume2,
              color: Colors.white,
            ),
            tooltip: widget.muted ? 'Unmute' : 'Mute',
            onPressed: widget.onToggleMute,
          ),
        ),
        // Captions + meta.
        Builder(
          builder: (context) {
            final rawStyle = _media.editMeta?['captions_style'];
            final style = rawStyle is Map<String, dynamic>
                ? rawStyle
                : rawStyle is Map
                ? Map<String, dynamic>.from(rawStyle)
                : null;
            final placement = captionPlacement(style);
            return Positioned(
              left: 0,
              right: 0,
              bottom: placement == 'top' ? null : 96,
              top: placement == 'top' ? 96 : null,
              child: CaptionOverlay(
                captions: _media.captions,
                positionMs: _position.inMilliseconds,
                style: style,
              ),
            );
          },
        ),
        CreativeOverlays(
          meta: _media.editMeta,
          positionMs: _position.inMilliseconds,
        ),
        Positioned(
          left: 0,
          right: 64,
          bottom: 0,
          child: _PostMeta(
            post: _post,
            onProfileTap: () {
              _trackRailInteraction(_post, 'profile');
              context.push('/${_post.authorData.username}');
            },
          ),
        ),
        // Heart burst at double-tap point (sparkles included).
        if (_showHeartBurst)
          Positioned(
            left: _heartPosition.dx * MediaQuery.sizeOf(context).width - 40,
            top: _heartPosition.dy * MediaQuery.sizeOf(context).height - 40,
            child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.4, end: 1.25),
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                builder: (context, scale, _) => Transform.scale(
                  scale: scale,
                  child: const Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(LucideIcons.heart, color: BuddyColors.red, size: 80),
                      Positioned(top: -16, left: -14, child: Icon(LucideIcons.sparkles, color: Colors.amber, size: 20)),
                      Positioned(top: -10, right: -16, child: Icon(LucideIcons.sparkles, color: Colors.white, size: 16)),
                      Positioned(bottom: -8, right: -12, child: Icon(LucideIcons.sparkles, color: Colors.pinkAccent, size: 14)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        // Centre-right floating like, synced with the rail reaction state.
        if (!_commentsOpen)
          Positioned(
            right: 12,
            top: MediaQuery.sizeOf(context).height * 0.42,
            child: GestureDetector(
              onTap: _handleReact,
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.38),
                  border: Border.all(color: Colors.white24),
                ),
                child: Icon(
                  LucideIcons.heart,
                  color: _engagementReaction != null ? BuddyColors.red : Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),
        if (_commentsOpen)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            top: MediaQuery.sizeOf(context).height * 0.35,
            child: _BudPressCommentsSheet(
              postId: _engagementId,
              onClose: () => setState(() => _commentsOpen = false),
            ),
          ),
        // Progress bar.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: LinearProgressIndicator(
            value: progress > 0 ? progress : null,
            minHeight: 2,
            backgroundColor: Colors.white24,
            valueColor: const AlwaysStoppedAnimation(BuddyColors.green),
          ),
        ),
      ],
    );
  }

  Widget _buildPoster() {
    final poster = _media.posterUrl;
    if (poster != null && poster.isNotEmpty) {
      return ColorFiltered(
        colorFilter: ColorFilter.matrix(filterMatrixForMeta(_media.editMeta)),
        child: Image.network(
          poster,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black),
        ),
      );
    }
    return const ColoredBox(color: Colors.black);
  }
}

/// Photo-mode page: horizontal swipe through media items with an 'n/N'
/// counter. No inline video here — video posts take the player path.
class _BudPressPhotoPage extends ConsumerStatefulWidget {
  final Post post;
  final bool active;

  const _BudPressPhotoPage({required this.post, this.active = false});

  @override
  ConsumerState<_BudPressPhotoPage> createState() => _BudPressPhotoPageState();
}

class _BudPressPhotoPageState extends ConsumerState<_BudPressPhotoPage> {
  bool _commentsOpen = false;
  bool _repostBusy = false;
  final PageController _pageController = PageController();
  int _page = 0;
  Timer? _viewTimer;
  DateTime? _focusStart;
  String? _focusPostId;
  bool _viewRecorded = false;

  Post get _post => widget.post;

  List<PostMedia> get _items {
    if (_post.media.isNotEmpty) return _post.media;
    return _post.mediaUrls
        .map((url) => PostMedia(url: url, mediaType: 'image'))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    if (widget.active) _beginFocus();
  }

  @override
  void didUpdateWidget(covariant _BudPressPhotoPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _beginFocus();
    } else if (!widget.active && oldWidget.active) {
      _reportFocus();
    }
    if (widget.post.id != oldWidget.post.id && widget.active) {
      _reportFocus();
      _beginFocus();
    }
  }

  /// Same 2s qualified-view gate as video pages and feed cards.
  void _beginFocus() {
    _viewTimer?.cancel();
    _viewRecorded = false;
    _focusStart = DateTime.now();
    _focusPostId = widget.post.id;
    _viewTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted || !widget.active) return;
      _viewRecorded = true;
      ref.read(feedProvider.notifier).recordViewById(widget.post.id);
    });
  }

  void _reportFocus() {
    _viewTimer?.cancel();
    final start = _focusStart;
    _focusStart = null;
    if (start == null) return;
    final ms = DateTime.now().difference(start).inMilliseconds;
    if (ms < 250) return;
    AnalyticsService.instance.track(
      'feed.post_focus',
      surface: 'bud_press',
      objectType: 'post',
      objectId: _focusPostId ?? widget.post.id,
      properties: {'focus_ms': ms, 'view_recorded': _viewRecorded},
    );
  }

  @override
  void dispose() {
    _viewTimer?.cancel();
    _reportFocus();
    _pageController.dispose();
    super.dispose();
  }

  void _handleRepost() {
    if (_repostBusy) return;
    _repostBusy = true;
    HapticFeedback.lightImpact();
    _trackRailInteraction(_post, _post.isRepostedByMe ? 'unrepost' : 'repost');
    ref.read(feedProvider.notifier).toggleRepost(_post.id);
    Future.delayed(const Duration(milliseconds: 450), () => _repostBusy = false);
  }

  void _handleShare() {
    _trackRailInteraction(_post, 'share');
    ShareSheet.show(context, _post);
  }

  void _handleComment() {
    if (_post.commentsDisabled) {
      showToast(context, 'Comments are turned off for this post');
      return;
    }
    _trackCommentOpen(_post);
    setState(() => _commentsOpen = true);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final post = _post;
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _pageController,
          itemCount: items.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) {
            final item = items[i];
            final src = item.posterUrl?.isNotEmpty == true && item.isVideo
                ? item.posterUrl!
                : item.url;
            return ColorFiltered(
              colorFilter: ColorFilter.matrix(
                filterMatrixForMeta(item.editMeta),
              ),
              child: Image.network(
                src,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const ColoredBox(
                  color: BuddyColors.surface,
                  child: Center(
                    child: Icon(
                      Icons.broken_image,
                      color: Colors.white38,
                      size: 48,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        if (items.length > 1)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 56,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black38,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${_page + 1}/${items.length}',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
        Positioned(
          right: 12,
          bottom: 120,
          child: _ActionRail(
            post: post,
            viewerAvatarUrl: ref.watch(authProvider).profile?.avatarUrl,
            onLike: () => _reactToPost(ref, post),
            onRepost: _handleRepost,
            onSave: () => _savePost(ref, post),
            onComment: _handleComment,
            onShare: _handleShare,
          ),
        ),
        if (_commentsOpen)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            top: MediaQuery.sizeOf(context).height * 0.35,
            child: _BudPressCommentsSheet(
              postId: post.id,
              onClose: () => setState(() => _commentsOpen = false),
            ),
          ),
        Positioned(
          left: 0,
          right: 64,
          bottom: 0,
          child: _PostMeta(
            post: post,
            onProfileTap: () {
              _trackRailInteraction(post, 'profile');
              context.push('/${post.authorData.username}');
            },
          ),
        ),
      ],
    );
  }
}
