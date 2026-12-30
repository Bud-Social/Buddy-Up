import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/analytics/analytics_service.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/emoji_utils.dart';
import '../../../core/utils/profanity.dart';
import '../../../data/models/post.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/media_gallery.dart';
import '../../../shared/widgets/verification_badge.dart';
import '../../../shared/widgets/toast.dart';
import '../providers/feed_provider.dart';
import '../../settings/providers/settings_providers.dart';
import 'repost_indicator.dart';
import 'gym_actor_identity.dart';
import '../../../features/gym/widgets/verified_gym_badge.dart';
import 'poll_widget.dart';
import 'ai_analysis_card.dart';
import 'workout_metrics.dart';

/// How long a card must stay mounted before it counts as a real view.
///
/// Mirrors the Bud Press 2000ms active-play gate. Without a
/// visibility-detector dependency the proxy is mount duration: ListView only
/// builds near-viewport cards, and disposal cancels the timer.
const _kViewFocusThreshold = Duration(seconds: 2);

/// Human labels for the backend ModerationReport.REPORT_REASONS values.
const _reportReasonLabels = <String, String>{
  'spam': 'Spam or scam',
  'harassment': 'Harassment or bullying',
  'hate_speech': 'Hate speech',
  'nudity': 'Nudity or sexual content',
  'adult_ungated': 'Adult content outside mature areas',
  'violence': 'Violence or danger',
  'misinformation': 'Misinformation',
  'impersonation': 'Impersonation',
  'other': 'Something else',
};

class PostCard extends ConsumerStatefulWidget {
  final Post post;
  final void Function(String postId)? onLike;
  final void Function(String postId)? onComment;
  final void Function(String postId)? onRepost;
  final void Function(String postId)? onSave;
  final void Function(String postId)? onShare;
  final void Function(String postId)? onDelete;
  final void Function(String postId)? onPin;
  final void Function(String postId, String reaction)? onReact;
  final void Function(String? username)? onProfileTap;
  final void Function(String postId, List<String> optionIds)? onPollVote;

  /// When the console acts as a gym, the repost ribbon renders the gym
  /// identity instead of the acting staff member's.
  final GymActorIdentity? gymActor;

  /// Optional context tag rendered inside the card header (e.g. the source
  /// community of a community post). Kept as a widget so the feed card stays
  /// unaware of every surface that tags it.
  final Widget? sourceTag;

  /// Whether mounting this card should record view/focus analytics for the
  /// post. Surfaces that re-render a post as a *preview* (creator insights)
  /// must pass `false`, otherwise opening the preview inflates the very
  /// numbers it is reporting.
  final bool trackViews;

  const PostCard({
    super.key,
    required this.post,
    this.onLike,
    this.onComment,
    this.onRepost,
    this.onSave,
    this.onShare,
    this.onDelete,
    this.onPin,
    this.onReact,
    this.onProfileTap,
    this.onPollVote,
    this.gymActor,
    this.sourceTag,
    this.trackViews = true,
  });

  @override
  ConsumerState<PostCard> createState() => _PostCardState();
}

class _PostCardState extends ConsumerState<PostCard> {
  Timer? _viewTimer;
  Timer? _likeTapTimer;
  DateTime? _focusStart;
  String? _trackedPostId;
  DateTime? _lastLikeTap;
  bool _viewRecorded = false;
  bool _showLikeBurst = false;

  Post get _post => widget.post;

  /// Engagement reflects the post itself; reposts are logged properties on the
  /// original post, not separate rows.
  Map<String, int> get _reactionCounts =>
      normalizeReactionCounts(_post.reactionCounts);
  String? get _userReaction =>
      _post.userReaction == null ? null : toReactionEmoji(_post.userReaction!);
  int get _commentCount => _post.commentCount;
  int get _repostCount => _post.repostCount;
  int get _saveCount => _post.saveCount;
  int get _shareCount => _post.shareCount;
  int get _viewCount => _post.viewCount;

  /// Content always comes from the post itself (no separate repost rows).
  AuthorData get _displayAuthor => _post.authorData;
  String get _displayBody => _post.body;
  List<String> get _displayMediaUrls => _post.mediaUrls;
  List<PostMedia> get _displayMedia => _post.media;
  String get _displayCreatedAt => _post.createdAt;
  Poll? get _displayPoll => _post.poll;
  Map<String, dynamic>? get _displayWorkoutLogData => _post.workoutLogData;
  String? get _displayGymTagName => _post.gymTagName;
  // ignore: unused_element
  bool get _displayCommentsDisabled => _post.commentsDisabled;

  @override
  void initState() {
    super.initState();
    _beginFocus();
  }

  @override
  void didUpdateWidget(covariant PostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post.id != widget.post.id) {
      _reportFocus();
      _beginFocus();
    }
  }

  @override
  void dispose() {
    _viewTimer?.cancel();
    _likeTapTimer?.cancel();
    _reportFocus();
    super.dispose();
  }

  void _beginFocus() {
    _viewTimer?.cancel();
    if (!widget.trackViews) return; // preview surfaces never record views
    _viewRecorded = false;
    _focusStart = DateTime.now();
    _trackedPostId = widget.post.id;
    _viewTimer = Timer(_kViewFocusThreshold, () {
      if (!mounted) return;
      _viewRecorded = true;
      ref.read(feedProvider.notifier).recordViewById(widget.post.id);
    });
  }

  /// Visibility-based focus time, reported on dispose/hide. Lightweight: a
  /// single track call, no per-frame work.
  void _reportFocus() {
    if (!widget.trackViews) return;
    final start = _focusStart;
    _focusStart = null;
    if (start == null) return;
    final ms = DateTime.now().difference(start).inMilliseconds;
    if (ms < 250) return; // Ignore transient builds/recycled rows.
    AnalyticsService.instance.track(
      'feed.post_focus',
      surface: 'feed',
      objectType: 'post',
      objectId: _trackedPostId ?? widget.post.id,
      properties: {'focus_ms': ms, 'view_recorded': _viewRecorded},
    );
  }

  void _trackPostInteraction(String action) {
    AnalyticsService.instance.track(
      'feed.post_interaction',
      surface: 'feed',
      objectType: 'post',
      objectId: _post.id,
      properties: {'action': action},
    );
  }

  void _doubleTapLike() {
    if (_userReaction == null) {
      widget.onReact?.call(_post.id, '💪');
    }
    setState(() => _showLikeBurst = true);
    Future<void>.delayed(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _showLikeBurst = false);
    });
  }

  /// Detects a double tap without putting a parent gesture recognizer into
  /// competition with buttons inside the card (menu, follow, and reactions).
  void _handleCardPointerUp(PointerUpEvent event) {
    final now = DateTime.now();
    final previous = _lastLikeTap;
    if (previous != null &&
        now.difference(previous) <= const Duration(milliseconds: 300)) {
      _likeTapTimer?.cancel();
      _lastLikeTap = null;
      _doubleTapLike();
      return;
    }
    _lastLikeTap = now;
    _likeTapTimer?.cancel();
    _likeTapTimer = Timer(const Duration(milliseconds: 300), () {
      _lastLikeTap = null;
    });
  }

  void _openPostMenu() {
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(feedProvider.notifier);
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => _PostMenuSheet(
        post: _post,
        targetId: _post.id,
        messenger: messenger,
        notifier: notifier,
        onSave: widget.onSave,
        onPin: widget.onPin,
        onDelete: widget.onDelete,
        onOpenReport: () => _openReportSheet(_post),
      ),
    );
  }

  void _openReportSheet(Post post) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _ReportSheet(post: post),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewer = ref.watch(authProvider).profile;
    final viewerUserId = viewer?.userId ?? ref.read(authProvider).user?.id;
    return Listener(
      onPointerUp: _handleCardPointerUp,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
                width: 1,
              ),
            ),
            child: Row(
              textDirection: ref.watch(handednessProvider)
                  ? ui.TextDirection.rtl
                  : ui.TextDirection.ltr,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_post.isRepostedByMe)
                        RepostIndicator(
                          reposters: _post.reposters,
                          username: 'You',
                          viewerReposted: true,
                          viewerAvatarUrl: viewer?.avatarUrl,
                          viewerDisplayName: viewer?.displayName,
                          viewerUserId: viewerUserId,
                          gymActor: widget.gymActor,
                        ),

                      if (_post.isPinned) ...[
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Text('📌', style: TextStyle(fontSize: 12)),
                              SizedBox(width: 6),
                              Text(
                                'Pinned post',
                                style: TextStyle(
                                  color: BuddyColors.gold,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      _buildHeader(context),
                      if (_displayBody.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _buildBody(context),
                      ],
                      if (_displayMediaUrls.isNotEmpty ||
                          _displayMedia.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        MediaGallery(
                          urls: _displayMediaUrls,
                          media: _displayMedia.isEmpty ? null : _displayMedia,
                          postId: _post.id,
                          onFullscreenLike: () {
                            final liked = _userReaction != null;
                            _trackPostInteraction(liked ? 'unlike' : 'like');
                            widget.onReact?.call(_post.id, liked ? '' : '💪');
                          },
                          fullscreenLiked: _userReaction != null,
                          fullscreenLikeLabel: _formatCount(
                            _reactionCounts.values.fold(0, (a, b) => a + b),
                          ),
                          onFullscreenComment: () => _handleCommentTap(context),
                          fullscreenCommentLabel: _formatCount(_commentCount),
                          onFullscreenShare: () {
                            _trackPostInteraction('share');
                            widget.onShare?.call(_post.id);
                          },
                          fullscreenShareLabel: _formatCount(_shareCount),
                          onFullscreenSave: widget.onSave == null
                              ? null
                              : () {
                                  _trackPostInteraction(
                                    _post.isSaved ? 'unsave' : 'save',
                                  );
                                  widget.onSave!.call(_post.id);
                                },
                          fullscreenSaveLabel: _formatCount(_saveCount),
                          fullscreenViewsLabel: _formatCount(_viewCount),
                        ),
                      ],
                      if (_displayPoll != null) ...[
                        const SizedBox(height: 8),
                        PollWidget(
                          poll: _displayPoll!,
                          postId: _post.id,
                          onVote: widget.onPollVote,
                        ),
                      ],
                      if (_displayWorkoutLogData != null) ...[
                        const SizedBox(height: 8),
                        _buildWorkoutLog(context),
                      ],
                      AiAnalysisCard(analysis: _post.aiAnalysis),
                      if (_displayGymTagName != null) ...[
                        const SizedBox(height: 6),
                        _buildGymTag(),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _buildActionBar(context, viewer),
              ],
            ),
          ),
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: _showLikeBurst ? 1 : 0,
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOut,
              child: AnimatedScale(
                scale: _showLikeBurst ? 1 : 0.45,
                duration: const Duration(milliseconds: 420),
                curve: Curves.elasticOut,
                child: Icon(
                  Icons.favorite,
                  color: Theme.of(context).colorScheme.onSurface,
                  size: 86,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    // Own-post check must accept either id form: on a cold start only the
    // profile userId may be loaded (auth.user still null), and comparing
    // against user.id alone leaked a Follow button onto your own posts.
    final auth = ref.watch(authProvider);
    final myIds = <String>{
      if (auth.user?.id != null) auth.user!.id.toLowerCase(),
      if (auth.profile?.userId != null) auth.profile!.userId.toLowerCase(),
    };
    final displayAuthorId = (_displayAuthor.userId ?? '').toLowerCase();
    final isOwnPost =
        displayAuthorId.isNotEmpty && myIds.contains(displayAuthorId);
    return Row(
      children: [
        GestureDetector(
          onTap: () {
            _trackPostInteraction('profile');
            widget.onProfileTap?.call(_displayAuthor.username);
          },
          child: Avatar(
            src: _displayAuthor.avatarUrl,
            alt: _displayAuthor.displayName,
            size: AvatarSize.md,
            verificationStatus: _displayAuthor.verificationStatus,
            isLive: widget.post.isLive,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: GestureDetector(
            onTap: () {
              _trackPostInteraction('profile');
              widget.onProfileTap?.call(_displayAuthor.username);
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        _displayAuthor.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    if (_displayAuthor.isVerified &&
                        _displayAuthor.gymContext == null) ...[
                      const SizedBox(width: 5),
                      Icon(
                        Icons.verified,
                        size: 14,
                        color: verificationBadgeColor(
                          _displayAuthor.verificationStatus,
                        ),
                      ),
                    ],
                    if (_displayAuthor.gymContext != null) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '· via ${_displayAuthor.gymContext!.name}',
                          key: const ValueKey('post-via-gym-label'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (_displayAuthor.gymContext!.isVerified) ...[
                        const SizedBox(width: 4),
                        VerifiedGymBadge(
                          verified: true,
                          tier: _displayAuthor.gymContext!.tier,
                          size: 13,
                        ),
                      ],
                    ],
                  ],
                ),
                Text(
                  '@${_displayAuthor.username}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                if (widget.sourceTag != null) ...[
                  const SizedBox(height: 3),
                  widget.sourceTag!,
                ],
              ],
            ),
          ),
        ),
        if (_post.id.startsWith('client:')) ...[
          Icon(
            Icons.schedule,
            size: 13,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 3),
        ],
        Text(
          _formatTime(_displayCreatedAt),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 11,
          ),
        ),
        const SizedBox(width: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.eye,
              size: 14,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 3),
            Text(
              _formatCount(_viewCount),
              key: const ValueKey('post-header-view-count'),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        if (!isOwnPost && !_displayAuthor.followedByViewer) ...[
          const SizedBox(width: 6),
          _HeaderFollowButton(
            following: _displayAuthor.followedByViewer,
            onTap: () =>
                ref.read(feedProvider.notifier).toggleFollowById(_post.id),
          ),
        ],
        Semantics(
          button: true,
          label: 'Post options',
          child: IconButton(
            onPressed: _openPostMenu,
            tooltip: 'Post options',
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: Icon(
              LucideIcons.ellipsis,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: 20,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    final mask = ref.watch(profanityFilterProvider);
    return Text(
      mask ? maskProfanity(_displayBody) : _displayBody,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 15,
        height: 1.4,
      ),
    );
  }

  /// Web parity: tap the rail heart for 💪, long-press for the full picker.
  void _showReactionPicker(BuildContext context) {
    final current = _userReaction == null
        ? null
        : toReactionEmoji(_userReaction!);
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'React',
                style: TextStyle(
                  color: Theme.of(ctx).colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final emoji in reactionEmojis)
                    GestureDetector(
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _trackPostInteraction(
                          current == emoji ? 'unlike' : 'like',
                        );
                        widget.onReact?.call(
                          _post.id,
                          current == emoji ? '' : emoji,
                        );
                      },
                      child: Container(
                        width: 52,
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: current == emoji
                              ? BuddyColors.green.withValues(alpha: 0.15)
                              : Theme.of(
                                  ctx,
                                ).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: current == emoji
                                ? BuddyColors.green
                                : Colors.transparent,
                          ),
                        ),
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 24),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionBar(BuildContext context, final viewer) {
    final idle = Theme.of(context).colorScheme.onSurfaceVariant;
    return SizedBox(
      width: 52,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ActionButton(
            icon: LucideIcons.heart,
            color: _userReaction != null ? BuddyColors.red : idle,
            label: _formatCount(
              _reactionCounts.values.fold(0, (a, b) => a + b),
            ),
            onTap: () {
              final liked = _userReaction != null;
              _trackPostInteraction(liked ? 'unlike' : 'like');
              widget.onReact?.call(_post.id, liked ? '' : '💪');
            },
            onLongPress: () => _showReactionPicker(context),
          ),
          const SizedBox(height: 12),
          _ActionButton(
            icon: LucideIcons.messageCircle,
            label: _formatCount(_commentCount),
            onTap: () => _handleCommentTap(context),
          ),
          const SizedBox(height: 12),
          _ActionButton(
            icon: LucideIcons.repeat2,
            color: _post.isRepostedByMe ? BuddyColors.green : idle,
            label: _formatCount(_repostCount),
            onTap: () {
              _trackPostInteraction(
                _post.isRepostedByMe ? 'unrepost' : 'repost',
              );
              widget.onRepost?.call(_post.id);
            },
          ),
          const SizedBox(height: 12),
          _ActionButton(
            icon: LucideIcons.bookmark,
            color: _post.isSaved ? BuddyColors.green : idle,
            label: _formatCount(_saveCount),
            onTap: () {
              _trackPostInteraction(_post.isSaved ? 'unsave' : 'save');
              widget.onSave?.call(_post.id);
            },
          ),
          const SizedBox(height: 12),
          _ActionButton(
            icon: LucideIcons.share2,
            label: _formatCount(_shareCount),
            onTap: () {
              _trackPostInteraction('share');
              widget.onShare?.call(_post.id);
            },
          ),
        ],
      ),
    );
  }

  void _handleCommentTap(BuildContext context) {
    if (_post.commentsDisabled) {
      showToast(context, 'Comments are turned off for this post');
      return;
    }
    _trackPostInteraction('comment');
    AnalyticsService.instance.track(
      'feed.comment_focus',
      surface: 'feed',
      objectType: 'post',
      objectId: _post.id,
    );
    widget.onComment?.call(_post.id);
  }

  Widget _buildWorkoutLog(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final data = _displayWorkoutLogData!;
    final parsed = parseWorkoutMetricsResult(data, _post.postType);
    final routePoints = parsed?.routePoints ?? extractWorkoutRoutePoints(data);
    final shown = (parsed?.metrics ?? const []).take(6).toList();
    final fallbackTitle =
        (data['exercise'] ??
                data['title'] ??
                data['activity_type'] ??
                'Workout')
            .toString();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        // Web `buddy-surface-raised` parity.
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.dumbbell,
                color: buddyGreenText(context),
                size: 18,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  parsed?.title ?? fallbackTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: cs.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (shown.isNotEmpty) ...[
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 12,
                mainAxisSpacing: 10,
                childAspectRatio: 2.2,
              ),
              itemCount: shown.length,
              itemBuilder: (_, i) {
                final metric = shown[i];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      metric.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: metric.orange
                            ? BuddyColors.orange
                            : BuddyColors.green,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'JetBrains Mono',
                        fontFamilyFallback: const ['monospace'],
                      ),
                    ),
                    Text(
                      metric.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
          if (routePoints.length >= 2) ...[
            const SizedBox(height: 12),
            Container(
              height: 120,
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              clipBehavior: Clip.antiAlias,
              child: CustomPaint(
                painter: _RoutePainter(routePoints, BuddyColors.green),
                size: Size.infinite,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGymTag() {
    return Row(
      children: [
        Icon(LucideIcons.dumbbell, size: 14, color: buddyGreenText(context)),
        const SizedBox(width: 4),
        Text(
          _displayGymTagName!,
          style: TextStyle(color: buddyGreenText(context), fontSize: 12),
        ),
      ],
    );
  }

  String _formatTime(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '';
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return DateFormat.MMMd().format(dt);
  }

  String _formatCount(int count) {
    if (count < 1000) return count.toString();
    if (count < 1000000) return '${(count / 1000).toStringAsFixed(1)}k';
    return '${(count / 1000000).toStringAsFixed(1)}m';
  }
}

/// Mobile-native post options sheet: engagement + moderation rows.
///
/// Legacy owner rows (save/pin/delete) render only when the host screen
/// passes those callbacks, preserving PostCard's previous popup behaviour.
class _PostMenuSheet extends ConsumerWidget {
  final Post post;
  final String targetId;
  final ScaffoldMessengerState messenger;
  final FeedNotifier notifier;
  final void Function(String postId)? onSave;
  final void Function(String postId)? onPin;
  final void Function(String postId)? onDelete;
  final VoidCallback onOpenReport;

  const _PostMenuSheet({
    required this.post,
    required this.targetId,
    required this.messenger,
    required this.notifier,
    this.onSave,
    this.onPin,
    this.onDelete,
    required this.onOpenReport,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The card's widget input is the authoritative snapshot. Reading a second
    // provider list here can resurrect a stale reaction when a recycled feed
    // row opens its menu.
    final live = post;
    final orig = live.isRepost ? live.originalPostData : null;
    final rawReaction = orig?.userReaction ?? live.userReaction;
    final currentEmoji = rawReaction == null
        ? null
        : toReactionEmoji(rawReaction);
    final isLiked = currentEmoji != null;
    final username = live.authorData.username;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: SizedBox(
                width: 40,
                height: 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    borderRadius: const BorderRadius.all(Radius.circular(2)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _MenuRow(
              icon: LucideIcons.heart,
              iconColor: isLiked ? BuddyColors.red : null,
              label: 'Like',
              subtitle: isLiked ? 'Remove your current reaction' : null,
              onTap: () {
                Navigator.of(context).pop();
                notifier.toggleReactionForRow(
                  rowId: post.id,
                  targetId: targetId,
                  emoji: isLiked ? currentEmoji : '💪',
                );
              },
            ),
            _MenuRow(
              icon: LucideIcons.eyeOff,
              label: 'Not interested',
              subtitle: 'See fewer posts like this',
              onTap: () => _hidePost(context),
            ),
            _MenuRow(
              icon: LucideIcons.flag,
              label: 'Report',
              subtitle: 'Report this post to moderators',
              onTap: () {
                Navigator.of(context).pop();
                onOpenReport();
              },
            ),
            _MenuRow(
              icon: LucideIcons.ban,
              label: 'Block @$username',
              subtitle: 'They won\'t be able to find or contact you',
              onTap: () => _confirmBlock(context, username),
            ),
            _MenuRow(
              icon: LucideIcons.userMinus,
              label: 'Don\'t suggest this creator',
              subtitle: 'Hide all posts from @$username',
              onTap: () => _muteAuthor(context, username),
            ),
            if (onSave != null)
              _MenuRow(
                icon: LucideIcons.bookmark,
                label: live.isSaved ? 'Unsave' : 'Save',
                onTap: () {
                  Navigator.of(context).pop();
                  onSave!(targetId);
                },
              ),
            if (onPin != null)
              _MenuRow(
                icon: LucideIcons.pin,
                label: live.isPinned ? 'Unpin' : 'Pin',
                onTap: () {
                  Navigator.of(context).pop();
                  onPin!(post.id);
                },
              ),
            if (onDelete != null)
              _MenuRow(
                icon: LucideIcons.trash2,
                iconColor: BuddyColors.red,
                label: 'Delete',
                destructive: true,
                onTap: () {
                  Navigator.of(context).pop();
                  onDelete!(post.id);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _hidePost(BuildContext context) async {
    Navigator.of(context).pop();
    final err = await notifier.hidePostById(post.id);
    if (err != null) {
      // Defensive path (e.g. 404 while the backend rolls out): the provider
      // restored the card, so only surface the server message.
      messenger.showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Post hidden. You\'ll see fewer like this.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            final undoErr = await notifier.unhidePost(post);
            if (undoErr != null) {
              messenger.showSnackBar(SnackBar(content: Text(undoErr)));
            }
          },
        ),
      ),
    );
  }

  Future<void> _confirmBlock(BuildContext context, String username) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(dialogContext).colorScheme.surface,
        title: Text(
          'Block @$username?',
          style: TextStyle(
            color: Theme.of(dialogContext).colorScheme.onSurface,
          ),
        ),
        content: Text(
          'They won\'t be able to find your profile or contact you. '
          'Their posts will be removed from your feed.',
          style: TextStyle(
            color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Block',
              style: TextStyle(color: BuddyColors.red),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!context.mounted) return;
    Navigator.of(context).pop();
    final err = await notifier.blockAuthor(username);
    messenger.showSnackBar(
      SnackBar(content: Text(err ?? '@$username blocked.')),
    );
  }

  Future<void> _muteAuthor(BuildContext context, String username) async {
    Navigator.of(context).pop();
    final err = await notifier.muteAuthor(username);
    messenger.showSnackBar(
      SnackBar(
        content: Text(err ?? 'You won\'t see posts from @$username anymore.'),
      ),
    );
  }
}

/// Report flow: reason picker (backend REPORT_REASONS values) + optional
/// details, submitted to POST /moderation/reports/.
class _ReportSheet extends ConsumerStatefulWidget {
  final Post post;

  const _ReportSheet({required this.post});

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  String _reason = 'spam';
  final TextEditingController _details = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final notifier = ref.read(feedProvider.notifier);
    // target_user is a user PK server-side; fall back to the username when
    // the row didn't carry an id.
    final target = widget.post.authorData.userId?.isNotEmpty == true
        ? widget.post.authorData.userId!
        : widget.post.authorData.username;
    final err = await notifier.submitReport(
      targetUser: target,
      reason: _reason,
      description: _details.text.trim(),
      contentUrl: '/feed/${widget.post.id}',
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err ?? 'Thanks — our moderators will take a look.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final username = widget.post.authorData.username;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: SizedBox(
                width: 40,
                height: 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    borderRadius: const BorderRadius.all(Radius.circular(2)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Report @$username\'s post',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Why are you reporting this?',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: RadioGroup<String>(
                  groupValue: _reason,
                  onChanged: (v) {
                    if (_submitting) return;
                    setState(() => _reason = v ?? _reason);
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final reason in FeedNotifier.reportReasons)
                        RadioListTile<String>(
                          value: reason,
                          title: Text(
                            _reportReasonLabels[reason] ?? reason,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 14,
                            ),
                          ),
                          activeColor: BuddyColors.green,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _details,
              enabled: !_submitting,
              maxLines: 2,
              maxLength: 1000,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
              decoration: InputDecoration(
                hintText: 'Add details (optional)',
                hintStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: buddyGreenText(context)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: BuddyColors.green,
                  foregroundColor: BuddyColors.black,
                ),
                onPressed: _submitting ? null : _submit,
                child: Text(_submitting ? 'Submitting…' : 'Submit report'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String label;
  final String? subtitle;
  final bool destructive;
  final VoidCallback? onTap;

  const _MenuRow({
    required this.icon,
    required this.label,
    this.iconColor,
    this.subtitle,
    this.destructive = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(icon, color: iconColor ?? BuddyColors.green),
      title: Text(
        label,
        style: TextStyle(
          color: destructive
              ? BuddyColors.red
              : Theme.of(context).colorScheme.onSurface,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
      onTap: onTap,
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final String? label;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const _ActionButton({
    required this.icon,
    this.color,
    this.label,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final tint = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22, color: tint),
          if (label != null && int.tryParse(label!) != 0) ...[
            const SizedBox(height: 2),
            Text(
              label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: tint, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeaderFollowButton extends StatelessWidget {
  const _HeaderFollowButton({required this.following, required this.onTap});

  final bool following;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: following
              ? BuddyColors.green.withValues(alpha: 0.14)
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          following ? 'Following' : 'Follow',
          style: TextStyle(
            color: following
                ? BuddyColors.green
                : Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _RoutePainter extends CustomPainter {
  const _RoutePainter(this.points, this.color);

  /// `Offset(lng, lat)` route points (see [extractWorkoutRoutePoints]).
  final List<Offset> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2 || size.isEmpty) return;
    // Grid lines.
    final gridPaint = Paint()
      ..color = color.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    for (double x = 0; x <= size.width; x += 28) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y <= size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    var minX = points.first.dx, maxX = points.first.dx;
    var minY = points.first.dy, maxY = points.first.dy;
    for (final p in points) {
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
    }
    const padding = 14.0;
    final spanX = maxX - minX;
    final spanY = maxY - minY;
    final availW = size.width - padding * 2;
    final availH = size.height - padding * 2;
    final scale = (spanX == 0 && spanY == 0)
        ? 0.0
        : [
            if (spanX > 0) availW / spanX,
            if (spanY > 0) availH / spanY,
          ].reduce((a, b) => a < b ? a : b);
    final drawnW = spanX * scale;
    final drawnH = spanY * scale;
    final offX = (size.width - drawnW) / 2;
    final offY = (size.height - drawnH) / 2;
    final projected = points
        .map(
          (p) => Offset(
            offX + (p.dx - minX) * scale,
            offY + (maxY - p.dy) * scale,
          ),
        )
        .toList();

    final path = Path()..moveTo(projected.first.dx, projected.first.dy);
    for (final p in projected.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    // Polyline shadow, then the green stroke.
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    // Start dot (dark fill, green ring) and end dot (green fill).
    canvas.drawCircle(
      projected.first,
      5,
      Paint()..color = const Color(0xFF0E1712),
    );
    canvas.drawCircle(
      projected.first,
      5,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(projected.last, 5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _RoutePainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.color != color;
}
