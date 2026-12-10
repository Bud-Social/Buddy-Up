import 'dart:async';

import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/messaging.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/toast.dart';
import '../providers/inbox_providers.dart';
import 'story_strip.dart';

/// Fullscreen story viewer for the messages surface. Auto-advances every
/// 5s per story; tap zones navigate; marks stories seen on view.
/// Bottom bar: reply (DM to the author), like (💪 toggle), and reshare
/// (external share or repost to your own story) — the same interactions
/// available on feed posts, in the app's dark on-media chrome.
class StoryViewer extends ConsumerStatefulWidget {
  final List<StoryReel> reels;
  final int initialReelIndex;
  final Set<String> seenIds;

  /// Test seams: replace the network like/reply effects.
  final Future<void> Function(String storyId)? onLikeStory;
  final Future<void> Function(String username, String text, String storyId)?
  onReplyStory;

  const StoryViewer({
    super.key,
    required this.reels,
    required this.initialReelIndex,
    required this.seenIds,
    this.onLikeStory,
    this.onReplyStory,
  });

  @override
  ConsumerState<StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends ConsumerState<StoryViewer>
    with SingleTickerProviderStateMixin {
  late int _reelIndex;
  late int _storyIndex;
  Timer? _advanceTimer;
  late AnimationController _segmentController;
  Player? _player;
  VideoController? _videoController;

  final TextEditingController _replyController = TextEditingController();
  final FocusNode _replyFocus = FocusNode();
  final Map<String, bool> _likedById = {};
  final Map<String, int> _likeCounts = {};
  bool _replySending = false;

  bool get _isMine {
    final auth = ref.read(authProvider);
    final myIds = {
      auth.user?.id,
      auth.profile?.userId,
    }.whereType<String>().map((s) => s.toLowerCase()).toSet();
    return myIds.contains(_reel.user.userId.toLowerCase());
  }

  bool get _liked => _likedById[_story.id] ?? _story.likedByMe;
  int get _likeCount => _likeCounts[_story.id] ?? _story.likeCount;

  StoryReel get _reel => widget.reels[_reelIndex];
  Story get _story => _reel.stories[_storyIndex];

  @override
  void initState() {
    super.initState();
    _reelIndex = widget.initialReelIndex.clamp(0, widget.reels.length - 1);
    _storyIndex = 0;
    _segmentController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..forward();
    _replyFocus.addListener(() {
      if (!mounted) return;
      if (_replyFocus.hasFocus) {
        _advanceTimer?.cancel();
        _segmentController.stop();
      } else if (_replyController.text.isEmpty) {
        _resumeAdvance();
      }
    });
    _openCurrent();
  }

  void _resumeAdvance() {
    if (!mounted) return;
    _segmentController.forward();
    _advanceTimer?.cancel();
    _advanceTimer = Timer(const Duration(seconds: 5), _next);
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _replyController.dispose();
    _replyFocus.dispose();
    _segmentController.dispose();
    _disposeVideo();
    super.dispose();
  }

  Future<void> _disposeVideo() async {
    _advanceTimer?.cancel();
    final player = _player;
    _player = null;
    _videoController = null;
    await player?.dispose();
  }

  void _openCurrent() {
    _advanceTimer?.cancel();
    widget.seenIds.add(_story.id);
    saveSeenStories(widget.seenIds);
    _maybeLoadVideo();
    if (!_replyFocus.hasFocus) {
      _segmentController
        ..reset()
        ..forward();
      _advanceTimer = Timer(const Duration(seconds: 5), _next);
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggleLike() async {
    final storyId = _story.id;
    final wasLiked = _liked;
    final previousCount = _likeCount;
    setState(() {
      _likedById[storyId] = !wasLiked;
      _likeCounts[storyId] = (previousCount + (wasLiked ? -1 : 1)).clamp(
        0,
        1 << 30,
      );
    });
    try {
      if (widget.onLikeStory != null) {
        await widget.onLikeStory!(storyId);
      } else {
        final res = await ApiClient().dio.post(
          '/messaging/stories/$storyId/like/',
        );
        final data = res.data is Map ? res.data['data'] : null;
        if (data is Map) {
          if (mounted) {
            setState(() {
              _likedById[storyId] = data['liked'] == true;
              _likeCounts[storyId] =
                  (data['like_count'] as num?)?.toInt() ??
                  _likeCounts[storyId] ??
                  previousCount;
            });
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _likedById[storyId] = wasLiked;
          _likeCounts[storyId] = previousCount;
        });
        showToast(
          context,
          apiErrorMessage(e, fallback: 'Could not update your like.'),
          type: ToastType.error,
        );
      }
    }
  }

  Future<void> _sendReply() async {
    final text = _replyController.text.trim();
    if (text.isEmpty || _replySending) return;
    setState(() => _replySending = true);
    try {
      if (widget.onReplyStory != null) {
        await widget.onReplyStory!(_reel.user.username, text, _story.id);
      } else {
        final dio = ApiClient().dio;
        final started = await dio.post(
          '/messaging/conversations/start/',
          data: {
            'participants': [_reel.user.username],
          },
        );
        final convData = started.data is Map ? started.data['data'] : null;
        final conversationId =
            (convData is Map ? convData['id'] : null)?.toString() ?? '';
        if (conversationId.isEmpty) throw StateError('No conversation');
        await dio.post(
          '/messaging/conversations/$conversationId/messages/',
          data: {
            'body': text,
            'message_type': 'text',
            'metadata': {'story_id': _story.id},
          },
        );
      }
      _replyController.clear();
      _replyFocus.unfocus();
      if (mounted) {
        showToast(context, 'Reply sent to ${_reel.user.displayName}');
      }
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          apiErrorMessage(e, fallback: 'Could not send your reply.'),
          type: ToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _replySending = false);
    }
  }

  Future<void> _reshareStory() async {
    final story = _story;
    final mediaUrl = story.mediaUrls.isNotEmpty ? story.mediaUrls.first : '';
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.black87,
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.share_outlined, color: Colors.white),
              title: const Text(
                'Share externally',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () async {
                Navigator.of(sheetCtx).pop();
                await SharePlus.instance.share(
                  ShareParams(
                    text: story.body.isNotEmpty
                        ? '${story.body}\n— @${_reel.user.username} on BuddyUp Fit'
                        : '@${_reel.user.username} on BuddyUp Fit${mediaUrl.isNotEmpty ? '\n$mediaUrl' : ''}',
                    subject: 'BuddyUp Fit story',
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.restart_alt, color: BuddyColors.green),
              title: const Text(
                'Reshare to my story',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: const Text(
                'It stays a story for 24 hours — not a feed post.',
                style: TextStyle(color: Colors.white70),
              ),
              onTap: mediaUrl.isEmpty
                  ? null
                  : () async {
                      Navigator.of(sheetCtx).pop();
                      try {
                        await ApiClient().dio.post(
                          '/feed/create/',
                          data: {
                            'post_type': 'moment',
                            'body':
                                '@${_reel.user.username} story${story.body.isNotEmpty ? ' · ${story.body}' : ''}',
                            'media_urls': jsonEncode([mediaUrl]),
                            'visibility': story.visibility,
                          },
                        );
                        ref.read(storiesProvider.notifier).load();
                        if (mounted) {
                          showToast(
                            context,
                            'Added to your story',
                            type: ToastType.success,
                          );
                        }
                      } catch (e) {
                        if (mounted) {
                          showToast(
                            context,
                            apiErrorMessage(
                              e,
                              fallback: 'Could not reshare this story.',
                            ),
                            type: ToastType.error,
                          );
                        }
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }

  void _maybeLoadVideo() {
    final url = _story.mediaUrls.isNotEmpty ? _story.mediaUrls.first : '';
    if (!_isVideo(url)) {
      _disposeVideo();
      return;
    }
    _player = Player();
    _videoController = VideoController(_player!);
    _player!.setVolume(100);
    _player!.open(Media(url), play: true);
  }

  bool _isVideo(String url) {
    final path = url.split('?').first.toLowerCase();
    return path.endsWith('.mp4') ||
        path.endsWith('.mov') ||
        path.endsWith('.webm') ||
        path.endsWith('.m4v');
  }

  void _next() {
    if (_storyIndex + 1 < _reel.stories.length) {
      setState(() => _storyIndex++);
      _openCurrent();
      return;
    }
    if (_reelIndex + 1 < widget.reels.length) {
      setState(() {
        _reelIndex++;
        _storyIndex = 0;
      });
      _openCurrent();
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _previous() {
    if (_storyIndex > 0) {
      setState(() => _storyIndex--);
      _openCurrent();
      return;
    }
    if (_reelIndex > 0) {
      setState(() {
        _reelIndex--;
        _storyIndex = _reel.stories.length - 1;
      });
      _openCurrent();
    }
  }

  @override
  Widget build(BuildContext context) {
    final story = _story;
    final mediaUrl = story.mediaUrls.isNotEmpty ? story.mediaUrls.first : '';
    final isVideo = _isVideo(mediaUrl);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // Media sits in a 9:16 phone card and is contained, never cover-
            // cropped. A portrait story taken on a phone therefore shows the
            // whole frame instead of a zoomed centre slice.
            Positioned.fill(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: ColoredBox(
                    color: Colors.black,
                    child: mediaUrl.isEmpty
                        ? _buildTextCard(story)
                        : isVideo && _videoController != null
                        ? Video(controller: _videoController!)
                        : CachedNetworkImage(
                            imageUrl: mediaUrl,
                            fit: BoxFit.contain,
                            placeholder: (_, _) => const Center(
                              child: CircularProgressIndicator(
                                color: BuddyColors.green,
                              ),
                            ),
                            errorWidget: (_, _, _) => _buildTextCard(story),
                          ),
                  ),
                ),
              ),
            ),
            // Soft top/bottom scrims so chrome text stays legible.
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 110,
              child: _TopScrim(),
            ),
            if (story.body.isNotEmpty)
              const Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                height: 140,
                child: _BottomScrim(),
              ),
            // Tap zones: left third = previous, right third = next.
            Positioned.fill(
              child: Row(
                children: [
                  Expanded(
                    flex: 1,
                    child: Semantics(
                      button: true,
                      label: 'Previous story',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _previous,
                      ),
                    ),
                  ),
                  const Expanded(flex: 1, child: SizedBox()),
                  Expanded(
                    flex: 1,
                    child: Semantics(
                      button: true,
                      label: 'Next story',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _next,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Progress segments — the current one sweeps left→right over 5s.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: List<Widget>.generate(_reel.stories.length, (i) {
                  final filled = i < _storyIndex;
                  final current = i == _storyIndex;
                  return Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      height: 3,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: AnimatedBuilder(
                        animation: _segmentController,
                        builder: (_, _) {
                          final factor = filled
                              ? 1.0
                              : current
                              ? _segmentController.value
                              : 0.0;
                          return FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: factor,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  );
                }),
              ),
            ),
            // Header: avatar, name, time, close.
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 22, 8, 0),
              child: Row(
                children: [
                  Avatar(
                    src: _reel.user.avatarUrl,
                    alt: _reel.user.displayName,
                    size: AvatarSize.sm,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _reel.user.displayName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (_story.createdAt.isNotEmpty)
                          Text(
                            _timeAgo(_story.createdAt),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.75),
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),
            // Caption.
            if (story.body.isNotEmpty)
              Positioned(
                left: 16,
                right: 16,
                bottom: 96,
                child: Text(
                  story.body,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    height: 1.35,
                  ),
                ),
              ),
            // Actions: reply (DM), like, reshare — same interactions as a
            // feed post, in the dark on-media chrome. Own stories show the
            // like count instead of a reply box.
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: SafeArea(
                top: false,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: _isMine
                          ? Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(28),
                              ),
                              child: Text(
                                _likeCount > 0
                                    ? '$_likeCount likes on your story'
                                    : 'Your story',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            )
                          : TextField(
                              controller: _replyController,
                              focusNode: _replyFocus,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                hintText: 'Reply to ${_reel.user.displayName}…',
                                hintStyle: const TextStyle(
                                  color: Colors.white54,
                                ),
                                filled: true,
                                fillColor: Colors.black54,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(28),
                                  borderSide: BorderSide.none,
                                ),
                                suffixIcon: IconButton(
                                  key: const ValueKey('story-reply-send'),
                                  tooltip: 'Send reply',
                                  icon: _replySending
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: BuddyColors.green,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.send_rounded,
                                          color: BuddyColors.green,
                                          size: 20,
                                        ),
                                  onPressed: _replySending ? null : _sendReply,
                                ),
                              ),
                              onSubmitted: (_) => _sendReply(),
                            ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: const ValueKey('story-like-button'),
                          tooltip: _liked ? 'Unlike' : 'Like',
                          icon: Icon(
                            _liked ? Icons.favorite : Icons.favorite_border,
                            color: _liked ? Colors.redAccent : Colors.white,
                            size: 30,
                          ),
                          onPressed: _toggleLike,
                        ),
                        if (_likeCount > 0)
                          Text(
                            '$_likeCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                    IconButton(
                      key: const ValueKey('story-reshare-button'),
                      tooltip: 'Reshare story',
                      icon: const Icon(
                        Icons.share_outlined,
                        color: Colors.white,
                        size: 28,
                      ),
                      onPressed: _reshareStory,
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

  Widget _buildTextCard(Story story) {
    final cs = Theme.of(context).colorScheme;
    if (story.body.isEmpty) {
      return Center(
        child: Icon(
          Icons.auto_stories_outlined,
          color: cs.onSurfaceVariant,
          size: 56,
        ),
      );
    }
    return Container(
      color: cs.surface,
      padding: const EdgeInsets.all(28),
      alignment: Alignment.center,
      child: Text(
        story.body,
        textAlign: TextAlign.center,
        style: TextStyle(color: cs.onSurface, fontSize: 22, height: 1.4),
      ),
    );
  }

  String _timeAgo(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return DateFormat.MMMd().format(dt);
  }
}

class _TopScrim extends StatelessWidget {
  const _TopScrim();
  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.black54, Colors.transparent],
      ),
    ),
  );
}

class _BottomScrim extends StatelessWidget {
  const _BottomScrim();
  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [Colors.black54, Colors.transparent],
      ),
    ),
  );
}
