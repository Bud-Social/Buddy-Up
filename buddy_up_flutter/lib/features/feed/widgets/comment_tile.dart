import 'dart:async';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import '../../../data/models/post.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../core/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Thread-root resolution for replies. Replies always attach to the ROOT
/// comment (the thread query only renders roots), so a reply-to-a-reply
/// must carry the root's id as its parent — never the intermediate reply,
/// which would attach invisibly outside the rendered thread.
extension CommentThreadRoot on Comment {
  /// The root comment id for this comment's thread: a top-level comment is
  /// its own root; a reply's parent IS the root by construction.
  String get rootId => parentId ?? id;
}

/// Report reasons offered by the flag picker: (label, wire value).
const commentReportReasons = <(String, String)>[
  ('Spam', 'spam'),
  ('Harassment', 'harassment'),
  ('Sexual', 'sexual'),
  ('Violence', 'violence'),
  ('Other', 'other'),
];

/// Reason picker for comment reporting. Returns the wire reason value, or
/// null when dismissed.
Future<String?> showCommentReportReasonPicker(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Report this comment'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (label, value) in commentReportReasons)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(label),
              onTap: () => Navigator.of(ctx).pop(value),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );
}

class CommentTile extends StatefulWidget {
  final Comment comment;
  final void Function(Comment)? onReply;
  final void Function(Comment, String)? onReact;
  final void Function(Comment, String)? onReport;
  final void Function(String)? onDelete;
  final bool isThreaded;

  /// Inline replies rendered in a threaded view when expanded.
  final List<Comment>? replies;
  final bool isRepliesExpanded;
  final void Function(Comment)? onViewReplies;

  /// True while an optimistic comment is still in flight: the timestamp row
  /// shows "Sending…" instead of a time so the row reads as pending, posted.
  final bool isSending;

  /// Reply-thread load states for the expanded thread (the parent watches
  /// `commentRepliesProvider`): a bare expanded row with no spinner looked
  /// broken whenever the fetch was slow or failed.
  final bool repliesLoading;
  final bool repliesFailed;
  final VoidCallback? onRetryReplies;

  const CommentTile({
    super.key,
    required this.comment,
    this.onReply,
    this.onReact,
    this.onReport,
    this.onDelete,
    this.isThreaded = false,
    this.replies,
    this.isRepliesExpanded = false,
    this.onViewReplies,
    this.isSending = false,
    this.repliesLoading = false,
    this.repliesFailed = false,
    this.onRetryReplies,
  });

  @override
  State<CommentTile> createState() => _CommentTileState();
}

class _CommentTileState extends State<CommentTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _burst;

  Comment get comment => widget.comment;

  @override
  void initState() {
    super.initState();
    _burst = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
  }

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  void _toggleLike() {
    // `''` unreacts (the endpoint deletes the viewer's row); any non-empty
    // value is a reaction glyph. The like is the heart on every client.
    final next = comment.userReaction != null ? '' : '❤️';
    widget.onReact?.call(comment, next);
  }

  void _doubleTapBubble() {
    _toggleLike();
    _burst.forward(from: 0);
  }

  Future<void> _report() async {
    final reason = await showCommentReportReasonPicker(context);
    if (reason == null || !mounted) return;
    widget.onReport?.call(comment, reason);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final reacted = comment.userReaction != null;
    // The like is rendered as a heart everywhere; older rows still carry the
    // legacy 💪 key, so both count towards the same total until they age out.
    final likeCount =
        (comment.reactionCounts['❤️'] ?? 0) +
        (comment.reactionCounts['💪'] ?? 0);
    return Padding(
      padding: EdgeInsets.only(left: widget.isThreaded ? 16 : 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Avatar(
            src: comment.authorData.avatarUrl,
            alt: comment.authorData.displayName,
            size: AvatarSize.sm,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    GestureDetector(
                      onDoubleTap: _doubleTapBubble,
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        comment.authorData.displayName,
                                        style: TextStyle(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurface,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      if (comment.mediaType == 'text' &&
                                          comment.body.isNotEmpty)
                                        Text(
                                          comment.body,
                                          style: TextStyle(
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.onSurface,
                                            fontSize: 14,
                                          ),
                                        ),
                                      if (comment.mediaType == 'sticker' &&
                                          comment.body.isNotEmpty)
                                        Text(
                                          comment.body,
                                          style: const TextStyle(fontSize: 30),
                                        ),
                                    ],
                                  ),
                                ),
                                if (comment.mediaType != 'text' &&
                                    (comment.mediaUrl?.isNotEmpty ??
                                        false)) ...[
                                  const SizedBox(width: 8),
                                  _buildMediaPreview(context),
                                ],
                              ],
                            ),
                            if (comment.mediaType == 'sticker' &&
                                comment.stickerPack != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  comment.stickerPack!,
                                  style: TextStyle(
                                    color: cs.onSurfaceVariant,
                                    fontSize: 11,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    // Double-tap heart burst over the bubble's top-right.
                    Positioned(
                      top: -14,
                      right: 6,
                      child: AnimatedBuilder(
                        animation: _burst,
                        builder: (context, child) {
                          final t = _burst.value;
                          if (t == 0) return const SizedBox.shrink();
                          return Opacity(
                            opacity: (1 - t).clamp(0.0, 1.0),
                            child: Transform.scale(
                              scale: 0.7 + 0.9 * t,
                              child: child,
                            ),
                          );
                        },
                        child: const Text(
                          '❤️',
                          key: ValueKey('comment-like-burst'),
                          style: TextStyle(fontSize: 26),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      // An in-flight optimistic comment has no server time
                      // yet; say so instead of flashing a bogus timestamp.
                      widget.isSending
                          ? 'Sending…'
                          : _formatTime(comment.createdAt),
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 11,
                        fontStyle: widget.isSending
                            ? FontStyle.italic
                            : FontStyle.normal,
                      ),
                    ),
                    if (comment.replyCount > 0) ...[
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: () => widget.onViewReplies?.call(comment),
                        child: Text(
                          '${comment.replyCount} ${comment.replyCount == 1 ? 'reply' : 'replies'}',
                          style: TextStyle(
                            color: buddyGreenText(context),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () => widget.onReply?.call(comment),
                      child: Text(
                        'Reply',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    // Always-visible heart like: green-tinted pill when the
                    // viewer has reacted, with the count when present.
                    IconButton(
                      key: const ValueKey('comment-like-button'),
                      tooltip: 'Like comment',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      onPressed: _toggleLike,
                      icon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: reacted
                                  ? BuddyColors.green.withValues(alpha: 0.2)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: reacted
                                    ? BuddyColors.green
                                    : Colors.transparent,
                              ),
                            ),
                            child: Icon(
                              LucideIcons.heart,
                              size: 14,
                              color: reacted
                                  ? BuddyColors.green
                                  : BuddyColors.textSecondary,
                            ),
                          ),
                          if (likeCount > 0) ...[
                            const SizedBox(width: 2),
                            Text(
                              '$likeCount',
                              style: TextStyle(
                                color: reacted
                                    ? BuddyColors.green
                                    : BuddyColors.textSecondary,
                                fontSize: 11,
                                fontWeight: reacted
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Other (non-like) reaction counts stay readable; the
                    // like keys are folded into the heart pill above.
                    ...comment.reactionCounts.entries
                        .where(
                          (e) =>
                              e.key != '❤️' &&
                              e.key != '💪' &&
                              e.value > 0,
                        )
                        .map(
                          (e) => Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Text(
                              '${e.key} ${e.value}',
                              style: TextStyle(
                                color: cs.onSurfaceVariant,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                    IconButton(
                      key: const ValueKey('comment-report-button'),
                      tooltip: 'Report comment',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      onPressed: _report,
                      icon: Icon(
                        Icons.flag_outlined,
                        size: 16,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                // Inline threaded replies, with explicit load states: an
                // expanded thread used to render nothing at all while the
                // fetch was in flight (or after it failed).
                if (widget.isRepliesExpanded) ...[
                  const SizedBox(height: 4),
                  if (widget.repliesLoading)
                    Padding(
                      padding: const EdgeInsets.only(left: 16, bottom: 4),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.5,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Loading replies…',
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (widget.repliesFailed)
                    Padding(
                      padding: const EdgeInsets.only(left: 16, bottom: 4),
                      child: Row(
                        children: [
                          Text(
                            'Could not load replies.',
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            key: const ValueKey('replies-retry'),
                            onTap: widget.onRetryReplies,
                            child: Text(
                              'Retry',
                              style: TextStyle(
                                color: buddyGreenText(context),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (widget.replies != null)
                    for (final r in widget.replies!)
                      CommentTile(
                        comment: r,
                        isThreaded: true,
                        onReply: widget.onReply,
                        onReact: widget.onReact,
                        onReport: widget.onReport,
                        onDelete: widget.onDelete,
                        key: ValueKey(r.id),
                      ),
                ],
                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaPreview(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final url = comment.mediaUrl;
    if (url == null || url.isEmpty) return const SizedBox.shrink();

    if (comment.mediaType == 'voice' || comment.mediaType == 'audio') {
      return _VoiceCommentPreview(url: url);
    }

    final isGif = comment.mediaType == 'gif';
    final isSticker = comment.mediaType == 'sticker';
    final size = isSticker ? 40.0 : 56.0;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isSticker
              ? BuddyColors.green.withValues(alpha: 0.3)
              : cs.outlineVariant,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => Container(
            color: cs.surfaceContainerHighest,
            child: Icon(
              isGif ? Icons.gif : LucideIcons.image,
              size: 20,
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  String _formatTime(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '';
    final now = DateTime.now();
    final diff = now.difference(dt);
    // A fresh comment should read as fresh: "just now", not "now".
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${dt.month}/${dt.day}';
  }
}

/// Playable voice-note preview (media_kit, same engine as chat voice bubbles).
class _VoiceCommentPreview extends StatefulWidget {
  final String url;
  const _VoiceCommentPreview({required this.url});

  @override
  State<_VoiceCommentPreview> createState() => _VoiceCommentPreviewState();
}

class _VoiceCommentPreviewState extends State<_VoiceCommentPreview> {
  Player? _player;
  bool _playing = false;
  bool _loading = false;
  StreamSubscription<bool>? _playingSub;

  @override
  void dispose() {
    _playingSub?.cancel();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_loading) return;
    if (_player != null) {
      if (_playing) {
        await _player!.pause();
      } else {
        await _player!.play();
      }
      return;
    }
    setState(() => _loading = true);
    final player = Player();
    _playingSub = player.stream.playing.listen((playing) {
      if (mounted) setState(() => _playing = playing);
    });
    await player.setVolume(100);
    await player.open(Media(widget.url), play: true);
    if (!mounted) {
      await player.dispose();
      return;
    }
    setState(() {
      _player = player;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: _toggle,
            child: _loading
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: buddyGreenText(context),
                    ),
                  )
                : Icon(
                    _playing
                        ? Icons.pause_circle_filled
                        : Icons.play_circle_filled,
                    size: 22,
                    color: buddyGreenText(context),
                  ),
          ),
          const SizedBox(width: 6),
          Text(
            'Voice note',
            style: TextStyle(color: cs.onSurface, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
