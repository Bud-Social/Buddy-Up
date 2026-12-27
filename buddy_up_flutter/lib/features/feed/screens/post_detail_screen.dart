import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gallery_media_picker/gallery_media_picker.dart';
import 'package:image_picker/image_picker.dart';
import '../providers/feed_provider.dart';
import '../widgets/post_card.dart';
import '../widgets/share_sheet.dart';
import '../widgets/comment_tile.dart';
import '../../messaging/widgets/voice_note_recorder.dart';
import '../../../shared/widgets/page_loader.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/input.dart';
import '../../../shared/widgets/toast.dart';
import '../../../shared/widgets/emoji_picker_sheet.dart';
import '../../../core/api/api_error.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/emoji_utils.dart';
import '../../../data/models/post.dart';
import '../../../data/repositories/feed_repository.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../shared/navigation/main_header.dart';

/// Single send guard for text + media comments: either non-empty text or
/// staged media may send.
bool canSendComment({required String text, bool hasStagedMedia = false}) =>
    text.trim().isNotEmpty || hasStagedMedia;

/// Unified comment creation. [parentRootId] is the thread ROOT id (see
/// `CommentThreadRoot.rootId`) — text AND media replies carry it, so a
/// media reply never drops its parent and a reply-to-a-reply attaches to
/// the visible root thread.
Future<dynamic> createComment(
  FeedRepository repo,
  String postId, {
  String body = '',
  String mediaType = 'text',
  String? mediaUrl,
  String? stickerPack,
  String? parentRootId,
}) => repo.addComment(
  postId,
  CommentCreateInput(
    body: body,
    mediaType: mediaType,
    mediaUrl: mediaUrl,
    stickerPack: stickerPack,
    parentId: parentRootId,
  ),
);

class PostDetailScreen extends ConsumerStatefulWidget {
  final String postId;

  const PostDetailScreen({super.key, required this.postId});

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  final TextEditingController _commentController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  /// When set, the composer is in "reply" mode. Holds the thread ROOT id
  /// (not the tapped comment's id) so replies-to-replies flatten onto the
  /// visible root thread.
  String? _replyToCommentId;
  String? _replyToDisplayName;

  static const _builtInStickers = [
    '💪',
    '🔥',
    '🏃',
    '🏋️',
    '🚴',
    '🧘',
    '🥇',
    '⚡',
    '🙌',
    '👏',
    '✅',
    '❤️',
    '🎯',
    '💯',
    '😎',
    '🤝',
  ];

  /// Comment IDs whose reply threads are expanded inline.
  final Set<String> _expandedReplies = {};

  /// Optimistically appended top-level comments (temp ids), replaced by the
  /// server copy on success and removed on failure.
  final List<Comment> _pendingComments = [];

  /// Temp ids of optimistic comments still in flight. Their row renders
  /// "Sending…" until the server copy lands.
  final Set<String> _sendingCommentIds = {};

  /// Optimistically inserted replies, keyed by thread root id, merged into
  /// the expanded thread view until the server copy replaces them.
  final Map<String, List<Comment>> _pendingReplies = {};

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final postAsync = ref.watch(postDetailProvider(widget.postId));
    final commentsAsync = ref.watch(commentsProvider(widget.postId));

    return Scaffold(
      appBar: const MainAppBar(title: 'Post'),
      body: postAsync.when(
        loading: () => const PageLoader(),
        error: (e, _) => ErrorView(
          message: apiErrorMessage(e, fallback: 'Could not load this post.'),
          onRetry: () => ref.invalidate(postDetailProvider(widget.postId)),
        ),
        data: (post) => Column(
          children: [
            // A taken-down post used to 410 with no body and no explanation.
            // The creator could not read why their post was gone, and staff
            // could not review what they had just hidden.
            if (post.tombstone != null)
              _TombstoneBanner(tombstone: post.tombstone!),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    PostCard(
                      post: post,
                      onReact: (id, reaction) => _handleReact(post, reaction),
                      onSave: (id) => _handleSave(post),
                      onShare: (_) => ShareSheet.show(context, post),
                      onDelete: (id) => _handleDelete(post.id),
                    ),
                    _TopReactions(counts: post.reactionCounts),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: commentsAsync.when(
                        loading: () => const PageLoader(),
                        error: (e, _) => ErrorView(
                          message: apiErrorMessage(
                            e,
                            fallback: 'Could not load comments.',
                          ),
                          onRetry: () =>
                              ref.invalidate(commentsProvider(widget.postId)),
                        ),
                        data: (comments) {
                          final serverIds = comments.map((c) => c.id).toSet();
                          // Drop a pending row once the server copy is in:
                          // by id normally, or by body+parent for an
                          // optimistic row whose create response never
                          // parsed into a Comment.
                          bool served(Comment p) =>
                              serverIds.contains(p.id) ||
                              (p.body.isNotEmpty &&
                                  comments.any(
                                    (s) =>
                                        s.parentId == p.parentId &&
                                        s.body == p.body,
                                  ));
                          final visible = [
                            ...comments,
                            ..._pendingComments.where((c) => !served(c)),
                          ];
                          if (visible.isEmpty) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.all(32),
                                child: Text(
                                  'No comments yet. Be the first!',
                                  style: TextStyle(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            );
                          }
                          return Column(
                            children: visible.map((c) {
                              final isExpanded = _expandedReplies.contains(
                                c.id,
                              );
                              final repliesAsync = isExpanded
                                  ? ref.watch(
                                      commentRepliesProvider((
                                        widget.postId,
                                        c.id,
                                      )),
                                    )
                                  : null;
                              final serverReplies = isExpanded
                                  ? repliesAsync?.maybeWhen(
                                      data: (d) => d,
                                      orElse: () => null,
                                    )
                                  : null;
                              final pendingReplies = _pendingReplies[c.id]
                                  ?.where(
                                    (p) =>
                                        !(serverReplies?.any(
                                              (s) => s.id == p.id,
                                            ) ??
                                            false) &&
                                        !(serverReplies?.any(
                                              (s) =>
                                                  s.body == p.body &&
                                                  p.body.isNotEmpty,
                                            ) ??
                                            false),
                                  )
                                  .toList();
                              return CommentTile(
                                comment: c,
                                isSending: _sendingCommentIds.contains(c.id),
                                onReply: (comment) => setState(() {
                                  // Flatten: reply target is the thread root.
                                  _replyToCommentId = comment.rootId;
                                  _replyToDisplayName =
                                      comment.authorData.displayName;
                                }),
                                onReact: (comment, reaction) =>
                                    _handleCommentReact(comment, reaction),
                                onReport: (comment, reason) =>
                                    _handleCommentReport(comment, reason),
                                onViewReplies: (comment) => setState(() {
                                  if (_expandedReplies.contains(
                                    comment.rootId,
                                  )) {
                                    _expandedReplies.remove(comment.rootId);
                                  } else {
                                    _expandedReplies.add(comment.rootId);
                                  }
                                }),
                                isRepliesExpanded: isExpanded,
                                repliesLoading:
                                    isExpanded &&
                                    (repliesAsync?.isLoading ?? false),
                                repliesFailed:
                                    isExpanded &&
                                    (repliesAsync?.hasError ?? false),
                                onRetryReplies: () => ref.invalidate(
                                  commentRepliesProvider((
                                    widget.postId,
                                    c.id,
                                  )),
                                ),
                                replies: (serverReplies == null &&
                                        pendingReplies == null)
                                    ? null
                                    : [
                                        ...?serverReplies,
                                        ...?pendingReplies,
                                      ],
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: const Border(
                  top: BorderSide(color: BuddyColors.border),
                ),
              ),
              child: post.commentsDisabled
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          LucideIcons.messagesSquare,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Comments are turned off for this post',
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_replyToCommentId != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: BuddyColors.surfaceRaised,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      Text(
                                        'Replying to @${_replyToDisplayName ?? ''}',
                                        style: const TextStyle(
                                          color: BuddyColors.green,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      GestureDetector(
                                        onTap: () => setState(() {
                                          _replyToCommentId = null;
                                          _replyToDisplayName = null;
                                        }),
                                        child: Icon(
                                          LucideIcons.x,
                                          size: 16,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Row(
                          children: [
                            Expanded(
                              child: BuddyInput(
                                controller: _commentController,
                                hint: _replyToCommentId != null
                                    ? 'Reply...'
                                    : 'Write a comment...',
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              icon: const Icon(
                                LucideIcons.send,
                                color: BuddyColors.green,
                              ),
                              onPressed: () => _submitTextComment(post.id),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              icon: Icon(
                                LucideIcons.smile,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                              onPressed: () async {
                                final emoji = await showEmojiPickerSheet(
                                  context,
                                );
                                if (emoji == null) return;
                                final text = _commentController.text;
                                final sel = _commentController.selection;
                                final start = sel.start < 0
                                    ? text.length
                                    : sel.start;
                                final end = sel.end < 0 ? text.length : sel.end;
                                _commentController.text =
                                    '${text.substring(0, start)}$emoji${text.substring(end)}';
                                _commentController.selection =
                                    TextSelection.collapsed(
                                      offset: start + emoji.length,
                                    );
                              },
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              icon: Icon(
                                LucideIcons.image,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                              tooltip: 'Add media',
                              onPressed: () => _showCommentMediaSheet(post.id),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              icon: Icon(
                                LucideIcons.mic,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                              tooltip: 'Voice note',
                              onPressed: () => _showVoiceNoteRecorder(post.id),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleReact(Post post, String reaction) async {
    final repo = ref.read(feedRepositoryProvider);
    try {
      if (reaction.isEmpty) {
        // Empty means "remove" — the chip strip's un-react path.
        if (post.userReaction == null) return;
        await repo.unreact(post.id);
      } else {
        await repo.react(
          post.id,
          ReactionInput(reactionType: toReactionEmoji(reaction)),
        );
      }
      ref.invalidate(postDetailProvider(widget.postId));
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          _serverMessage(e, 'Could not update the reaction'),
        );
      }
    }
  }

  void _handleSave(Post post) async {
    final repo = ref.read(feedRepositoryProvider);
    try {
      if (post.isSaved) {
        await repo.unsave(post.id);
      } else {
        await repo.save(post.id, const SavePayload());
      }
      ref.invalidate(postDetailProvider(widget.postId));
    } catch (e) {
      if (mounted) {
        showToast(context, _serverMessage(e, 'Could not update the saved post'));
      }
    }
  }

  void _handleCommentReact(Comment comment, String reaction) async {
    final repo = ref.read(feedRepositoryProvider);
    try {
      if (reaction.isEmpty) {
        await repo.unreactToComment(widget.postId, comment.id);
      } else {
        await repo.reactToComment(
          widget.postId,
          comment.id,
          ReactionInput(reactionType: toReactionEmoji(reaction)),
        );
      }
      ref.invalidate(commentsProvider(widget.postId));
      // If the comment's thread is expanded, refresh the replies too.
      if (_expandedReplies.contains(comment.rootId)) {
        ref.invalidate(commentRepliesProvider((widget.postId, comment.rootId)));
      }
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          _serverMessage(e, 'Could not update the comment reaction'),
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
          _serverMessage(e, 'Could not report this comment'),
        );
      }
    }
  }

  void _handleDelete(String postId) async {
    final repo = ref.read(feedRepositoryProvider);
    try {
      await repo.deletePost(postId);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        showToast(context, _serverMessage(e, 'Could not delete that post'));
      }
    }
  }

  /// The server's own wording for a failed call (envelope message/detail/
  /// errors), falling back to [fallback] when the server said nothing.
  String _serverMessage(Object e, String fallback) =>
      apiErrorMessage(e, fallback: fallback);

  AuthorData _viewerAuthor() {
    final auth = ref.read(authProvider);
    final profile = auth.profile;
    return AuthorData(
      userId: profile?.userId.isNotEmpty == true
          ? profile!.userId
          : auth.user?.id,
      username: profile?.username ?? '',
      displayName: profile?.displayName ?? '',
      avatarUrl: profile?.avatarUrl ?? '',
      verificationStatus: profile?.verificationStatus ?? 'none',
    );
  }

  /// Parse a created comment out of an addComment response envelope.
  Comment? _parseCreatedComment(dynamic raw) {
    try {
      dynamic data = raw is Map ? (raw['data'] ?? raw) : raw;
      if (data is Map && data['comment'] is Map) data = data['comment'];
      if (data is Map && data['id'] != null) {
        return Comment.fromJson(Map<String, dynamic>.from(data));
      }
    } catch (_) {}
    return null;
  }

  /// Media URL out of an upload response ({url} or {data:{url}}).
  String _mediaUrlFrom(dynamic raw) {
    if (raw is Map) {
      final direct = raw['url'];
      if (direct is String && direct.isNotEmpty) return direct;
      final data = raw['data'];
      if (data is Map && data['url'] is String) return data['url'] as String;
      if (data is String && data.isNotEmpty) return data;
    }
    if (raw is String && raw.isNotEmpty) return raw;
    throw const FormatException('Upload returned no media URL');
  }

  Comment _tempComment({
    required String body,
    required String mediaType,
    String? mediaUrl,
    String? stickerPack,
    String? parentId,
  }) => Comment(
    id: 'temp_${DateTime.now().microsecondsSinceEpoch}',
    postId: widget.postId,
    authorData: _viewerAuthor(),
    body: body,
    mediaType: mediaType,
    mediaUrl: mediaUrl,
    stickerPack: stickerPack,
    parentId: parentId,
    createdAt: DateTime.now().toUtc().toIso8601String(),
  );

  /// Route an optimistic comment: top-level → pending list; reply →
  /// pending-replies for its root (expanding that thread so it shows).
  String _addOptimistic(Comment comment) {
    if (!mounted) return comment.id;
    setState(() {
      _sendingCommentIds.add(comment.id);
      final root = comment.parentId;
      if (root == null) {
        _pendingComments.add(comment);
      } else {
        (_pendingReplies[root] ??= []).add(comment);
        _expandedReplies.add(root);
      }
    });
    return comment.id;
  }

  void _replaceOptimistic(String tempId, Comment? server) {
    if (!mounted) return;
    setState(() {
      _sendingCommentIds.remove(tempId);
      if (server == null) {
        // The create call succeeded but the response did not parse into a
        // Comment. Keep the optimistic row (now marked posted) instead of
        // deleting what the user just typed — the refreshed list carries the
        // server copy, and the body/parent dedupe drops this row then.
        return;
      }
      _pendingComments.removeWhere((c) => c.id == tempId);
      for (final list in _pendingReplies.values) {
        list.removeWhere((c) => c.id == tempId);
      }
      final root = server.parentId;
      if (root == null) {
        _pendingComments.add(server);
      } else {
        (_pendingReplies[root] ??= []).add(server);
      }
    });
  }

  void _removeOptimistic(String tempId) {
    if (!mounted) return;
    setState(() {
      _sendingCommentIds.remove(tempId);
      _pendingComments.removeWhere((c) => c.id == tempId);
      for (final list in _pendingReplies.values) {
        list.removeWhere((c) => c.id == tempId);
      }
    });
  }

  /// After a successful root reply: release reply mode and refresh the
  /// root thread so the server copy replaces the optimistic row.
  void _finishReplySubmit(String? rootId) {
    if (rootId == null) return;
    if (mounted) {
      setState(() {
        _replyToCommentId = null;
        _replyToDisplayName = null;
        _expandedReplies.add(rootId);
      });
    }
    ref.invalidate(commentRepliesProvider((widget.postId, rootId)));
  }

  /// Voice-note recorder sheet: records real audio to a temp .m4a via
  /// VoiceNoteRecorder's onRecorded mode, then uploads it as a voice
  /// comment (media_type 'voice').
  void _showVoiceNoteRecorder(String postId) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) => VoiceNoteRecorder(
        onRecorded: (filePath, durationMs) async {
          Navigator.of(sheetCtx).pop();
          await _submitMediaComment(postId, 'voice', filePath);
        },
        onCancel: () => Navigator.of(sheetCtx).pop(),
      ),
    );
  }

  void _submitTextComment(String postId) async {
    if (!canSendComment(text: _commentController.text)) return;
    final body = _commentController.text.trim();
    final post = ref.read(postDetailProvider(postId)).value;
    if (post?.commentsDisabled ?? false) {
      showToast(context, 'Comments are turned off for this post');
      return;
    }
    // _replyToCommentId already holds the thread ROOT (flattened in
    // onReply); optimistic insert routes top-level vs reply thread. The
    // composer clears immediately so the comment sends instantly — the row
    // shows "Sending…" until the server copy replaces it.
    final parentRootId = _replyToCommentId;
    final tempId = _addOptimistic(
      _tempComment(body: body, mediaType: 'text', parentId: parentRootId),
    );
    _commentController.clear();
    final repo = ref.read(feedRepositoryProvider);
    try {
      final raw = await createComment(
        repo,
        postId,
        body: body,
        parentRootId: parentRootId,
      );
      _replaceOptimistic(tempId, _parseCreatedComment(raw));
      _finishReplySubmit(parentRootId);
      ref.invalidate(commentsProvider(widget.postId));
      ref.invalidate(postDetailProvider(widget.postId));
    } catch (e) {
      _removeOptimistic(tempId);
      if (mounted) {
        // Hand the draft back so a failed send never loses the text.
        _commentController.text = body;
        showToast(context, _serverMessage(e, 'Could not post your comment'));
      }
    }
  }

  void _showCommentMediaSheet(String postId) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Add to comment',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _MediaSheetOption(
                  icon: LucideIcons.image,
                  label: 'Upload GIF',
                  color: BuddyColors.green,
                  onTap: () => _showStickerGifPicker(postId, 'gif'),
                ),
                _MediaSheetOption(
                  icon: LucideIcons.smile,
                  label: 'Sticker',
                  color: BuddyColors.red,
                  onTap: () => _showStickerGifPicker(postId, 'sticker'),
                ),
                _MediaSheetOption(
                  icon: LucideIcons.image,
                  label: 'Photo',
                  color: BuddyColors.green,
                  onTap: () => _pickImageComment(postId),
                ),
                _MediaSheetOption(
                  icon: LucideIcons.clapperboard,
                  label: 'Sticker from video',
                  color: BuddyColors.orange,
                  onTap: () => _pickStickerFromVideo(postId),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showStickerGifPicker(String postId, String type) async {
    Navigator.of(context).pop();
    if (type == 'sticker') {
      final selected = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: Theme.of(context).colorScheme.surface,
        builder: (sheetContext) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'BuddyUp stickers',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 8,
                  shrinkWrap: true,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  children: [
                    for (final sticker in _builtInStickers)
                      InkWell(
                        onTap: () => Navigator.pop(sheetContext, sticker),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Theme.of(
                              sheetContext,
                            ).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            sticker,
                            style: const TextStyle(fontSize: 24),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => Navigator.pop(sheetContext, '__custom__'),
                  icon: const Icon(LucideIcons.image),
                  label: const Text('Make a sticker from a photo'),
                ),
              ],
            ),
          ),
        ),
      );
      if (selected == null) return;
      if (selected == '__custom__') {
        final picked = await _picker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 85,
          maxWidth: 1024,
        );
        if (picked != null) {
          await _submitMediaComment(postId, 'sticker', picked.path);
        }
        return;
      }
      try {
        final parentRootId = _replyToCommentId;
        await createComment(
          ref.read(feedRepositoryProvider),
          postId,
          body: selected,
          mediaType: 'sticker',
          stickerPack: 'BuddyUp',
          parentRootId: parentRootId,
        );
        _finishReplySubmit(parentRootId);
        ref.invalidate(commentsProvider(widget.postId));
      } catch (e) {
        if (mounted) {
          showToast(context, _serverMessage(e, 'Could not send sticker'));
        }
      }
      return;
    }
    // Use the Instagram-style device gallery for GIFs. It includes animated
    // GIFs in the image view and gives the upload endpoint the original file,
    // so animation is preserved rather than reduced to a still frame.
    await _pickGifComment(postId);
  }

  Future<void> _pickGifComment(String postId) async {
    var submitted = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (pickerContext) => Dialog.fullscreen(
        child: GalleryMediaPicker(
          appBarLeadingWidget: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(pickerContext).pop(),
          ),
          pathList: (paths) async {
            if (submitted || paths.isEmpty) return;
            final asset = paths.first;
            final path = asset.path.isNotEmpty ? asset.path : asset.file?.path;
            if (path == null || path.isEmpty) return;
            submitted = true;
            Navigator.of(pickerContext).pop();
            await _submitMediaComment(postId, 'gif', path);
          },
          mediaPickerParams: MediaPickerParamsModel(
            singlePick: true,
            maxPickImages: 1,
            mediaType: GalleryMediaType.image,
            thumbnailQuality: ThumbnailQuality.high,
            appBarColor: Theme.of(context).colorScheme.surface,
            gridViewBgColor: Theme.of(context).colorScheme.surface,
            thumbnailBgColor: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest,
            albumTextColor: Theme.of(context).colorScheme.onSurface,
            albumSelectTextColor: Theme.of(context).colorScheme.onSurface,
            albumSelectIconColor: Theme.of(context).colorScheme.onSurface,
            selectedCheckColor: Theme.of(context).colorScheme.onPrimary,
            selectedCheckBgColor: Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    );
  }

  Future<void> _pickImageComment(String postId) async {
    Navigator.of(context).pop();
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1024,
    );
    if (picked == null) return;
    await _submitMediaComment(postId, 'image', picked.path);
  }

  Future<void> _submitMediaComment(
    String postId,
    String mediaType,
    String filePath,
  ) async {
    final repo = ref.read(feedRepositoryProvider);
    String? tempId;
    try {
      final uploadResult = await repo.uploadCommentMedia(
        File(filePath),
        mediaType,
      );
      final mediaUrl = _mediaUrlFrom(uploadResult);
      final stickerPack = mediaType == 'sticker' ? 'default' : null;
      // Media replies carry the thread ROOT parent id (root cause: media
      // submits dropped parent_id entirely).
      final parentRootId = _replyToCommentId;
      tempId = _addOptimistic(
        _tempComment(
          body: '',
          mediaType: mediaType,
          mediaUrl: mediaUrl,
          stickerPack: stickerPack,
          parentId: parentRootId,
        ),
      );

      final raw = await createComment(
        repo,
        postId,
        mediaType: mediaType,
        mediaUrl: mediaUrl,
        stickerPack: stickerPack,
        parentRootId: parentRootId,
      );
      _replaceOptimistic(tempId, _parseCreatedComment(raw));
      _finishReplySubmit(parentRootId);
      ref.invalidate(commentsProvider(widget.postId));
      ref.invalidate(postDetailProvider(widget.postId));
    } catch (e) {
      if (tempId != null) _removeOptimistic(tempId);
      if (mounted) {
        showToast(
          context,
          _serverMessage(e, 'Failed to upload comment media'),
        );
      }
    }
  }

  /// Pick a video, ask the backend to cut a 3s sticker from the start
  /// (POST /feed/comments/sticker-from-video/), then post it as a sticker
  /// comment. Every failure surfaces the server message.
  Future<void> _pickStickerFromVideo(String postId) async {
    Navigator.of(context).pop();
    try {
      final path = await _pickVideoPath();
      if (path == null || path.isEmpty || !mounted) return;
      final repo = ref.read(feedRepositoryProvider);
      final result = await repo.stickerFromVideo(File(path), '0', '3000');
      final url = _mediaUrlFrom(result);
      final parentRootId = _replyToCommentId;
      final tempId = _addOptimistic(
        _tempComment(
          body: '',
          mediaType: 'sticker',
          mediaUrl: url,
          stickerPack: 'video',
          parentId: parentRootId,
        ),
      );
      try {
        final raw = await createComment(
          repo,
          postId,
          mediaType: 'sticker',
          mediaUrl: url,
          stickerPack: 'video',
          parentRootId: parentRootId,
        );
        _replaceOptimistic(tempId, _parseCreatedComment(raw));
        _finishReplySubmit(parentRootId);
        ref.invalidate(commentsProvider(widget.postId));
        ref.invalidate(postDetailProvider(widget.postId));
      } catch (e) {
        _removeOptimistic(tempId);
        if (mounted) {
          showToast(
            context,
            _serverMessage(e, 'Could not post that sticker'),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          _serverMessage(e, 'Could not make a sticker from that video'),
        );
      }
    }
  }

  /// Device-gallery video picker (single pick) reusing the GIF picker's
  /// GalleryMediaPicker chrome. Returns the file path or null.
  Future<String?> _pickVideoPath() async {
    String? pickedPath;
    var submitted = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (pickerContext) => Dialog.fullscreen(
        child: GalleryMediaPicker(
          appBarLeadingWidget: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(pickerContext).pop(),
          ),
          pathList: (paths) async {
            if (submitted || paths.isEmpty) return;
            final asset = paths.first;
            final path = asset.path.isNotEmpty ? asset.path : asset.file?.path;
            if (path == null || path.isEmpty) return;
            submitted = true;
            pickedPath = path;
            Navigator.of(pickerContext).pop();
          },
          mediaPickerParams: MediaPickerParamsModel(
            singlePick: true,
            maxPickImages: 1,
            mediaType: GalleryMediaType.video,
            thumbnailQuality: ThumbnailQuality.high,
            appBarColor: Theme.of(context).colorScheme.surface,
            gridViewBgColor: Theme.of(context).colorScheme.surface,
            thumbnailBgColor: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest,
            albumTextColor: Theme.of(context).colorScheme.onSurface,
            albumSelectTextColor: Theme.of(context).colorScheme.onSurface,
            albumSelectIconColor: Theme.of(context).colorScheme.onSurface,
            selectedCheckColor: Theme.of(context).colorScheme.onPrimary,
            selectedCheckBgColor: Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    );
    return pickedPath;
  }
}

/// Why something is hidden, and how long it can still be appealed.
class _TombstoneBanner extends StatelessWidget {
  final PostTombstone tombstone;

  const _TombstoneBanner({required this.tombstone});

  @override
  Widget build(BuildContext context) {
    final days = tombstone.appealWindowDays;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BuddyColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BuddyColors.gold.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.eyeOff, size: 16, color: BuddyColors.gold),
              SizedBox(width: 8),
              Text(
                'Taken down by moderators',
                style: TextStyle(
                  color: BuddyColors.gold,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          if (tombstone.reason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Reason: ${tombstone.reason.replaceAll('_', ' ')}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ],
          if (tombstone.note.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              tombstone.note,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 12,
              ),
            ),
          ],
          if (days != null) ...[
            const SizedBox(height: 4),
            Text(
              days > 0
                  ? 'You can appeal this for another $days days.'
                  : 'The appeal window has closed.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Web `PostDetailModal` reaction summary: the top three emoji glyphs followed
/// by the total count (and how many reactions are hidden behind them).
class _TopReactions extends StatelessWidget {
  final Map<String, int> counts;

  const _TopReactions({required this.counts});

  @override
  Widget build(BuildContext context) {
    final normalized = normalizeReactionCounts(counts);
    final sorted = normalized.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (sorted.isEmpty) return const SizedBox.shrink();

    final total = sorted.fold<int>(0, (sum, e) => sum + e.value);
    final remaining = sorted.skip(3).fold<int>(0, (sum, e) => sum + e.value);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          // Reactions are summarized as the love/heart icon; the per-type
          // emoji glyphs used to sit in a bubble stack.
          Icon(
            LucideIcons.heart,
            size: 14,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$total reaction${total == 1 ? '' : 's'}'
              '${remaining > 0 ? ' (+$remaining more)' : ''}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A single option in the comment media bottom sheet.
class _MediaSheetOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _MediaSheetOption({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
