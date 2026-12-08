import 'dart:async';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import '../../../data/models/post.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../core/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CommentTile extends StatelessWidget {
  final Comment comment;
  final void Function(Comment)? onReply;
  final void Function(Comment, String)? onReact;
  final void Function(String)? onDelete;
  final bool isThreaded;

  /// Inline replies rendered in a threaded view when expanded.
  final List<Comment>? replies;
  final bool isRepliesExpanded;
  final void Function(Comment)? onViewReplies;

  const CommentTile({
    super.key,
    required this.comment,
    this.onReply,
    this.onReact,
    this.onDelete,
    this.isThreaded = false,
    this.replies,
    this.isRepliesExpanded = false,
    this.onViewReplies,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: isThreaded ? 16 : 0),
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
                Container(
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
                              crossAxisAlignment: CrossAxisAlignment.start,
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
                              (comment.mediaUrl?.isNotEmpty ?? false)) ...[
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
                            style: const TextStyle(
                              color: BuddyColors.textSecondary,
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      _formatTime(comment.createdAt),
                      style: const TextStyle(
                        color: BuddyColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    if (comment.replyCount > 0) ...[
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: () => onViewReplies?.call(comment),
                        child: Text(
                          '${comment.replyCount} ${comment.replyCount == 1 ? 'reply' : 'replies'}',
                          style: const TextStyle(
                            color: BuddyColors.green,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () => onReply?.call(comment),
                      child: const Text(
                        'Reply',
                        style: TextStyle(
                          color: BuddyColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (comment.reactionCounts.isNotEmpty ||
                        comment.userReaction != null) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          final next = comment.userReaction != null ? '' : '💪';
                          onReact?.call(comment, next);
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ...comment.reactionCounts.entries.map(
                              (e) => Padding(
                                padding: const EdgeInsets.only(left: 4),
                                child: Text(
                                  '${e.key} ${e.value}',
                                  style: const TextStyle(
                                    color: BuddyColors.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (comment.reactionCounts.isEmpty &&
                        comment.userReaction == null) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => onReact?.call(comment, '💪'),
                        child: const Text(
                          '💪 Like',
                          style: TextStyle(
                            color: BuddyColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                // Inline threaded replies.
                if (isRepliesExpanded && replies != null) ...[
                  const SizedBox(height: 4),
                  for (final r in replies!)
                    CommentTile(
                      comment: r,
                      isThreaded: true,
                      onReply: onReply,
                      onReact: onReact,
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
        color: BuddyColors.surfaceRaised,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isSticker
              ? BuddyColors.green.withValues(alpha: 0.3)
              : BuddyColors.border,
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
            color: BuddyColors.surfaceRaised,
            child: Icon(
              isGif ? Icons.gif : LucideIcons.image,
              size: 20,
              color: BuddyColors.textSecondary,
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
    if (diff.inMinutes < 1) return 'now';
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: BuddyColors.surfaceRaised,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: BuddyColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: _toggle,
            child: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: BuddyColors.green,
                    ),
                  )
                : Icon(
                    _playing
                        ? Icons.pause_circle_filled
                        : Icons.play_circle_filled,
                    size: 22,
                    color: BuddyColors.green,
                  ),
          ),
          const SizedBox(width: 6),
          const Text(
            'Voice note',
            style: TextStyle(color: BuddyColors.textPrimary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
