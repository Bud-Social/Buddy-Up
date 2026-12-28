import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/envelope.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/buddy.dart';
import '../../data/models/post.dart';
import '../../data/models/profile.dart';
import '../../data/repositories/profile_repository.dart';
import '../messaging/widgets/story_strip.dart';
import '../messaging/widgets/story_viewer.dart';
import '../messaging/providers/messaging_provider.dart';
import '../../data/models/messaging.dart';
import '../../shared/widgets/avatar.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/page_loader.dart';
import '../../shared/widgets/toast.dart';
import '../../shared/widgets/button.dart';
import '../feed/providers/feed_provider.dart';
import '../feed/widgets/post_card.dart';
import '../feed/widgets/share_sheet.dart';
import '../../core/utils/emoji_utils.dart';
import 'widgets/buddy_search_card.dart';
import 'widgets/profile_header.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

// ---------------------------------------------------------------------------
// Animated Action Button with Spring & Morph Animation
// ---------------------------------------------------------------------------

class AnimatedProfileButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isHighlighted;

  const AnimatedProfileButton({
    super.key,
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    this.borderColor,
    this.onPressed,
    this.isLoading = false,
    this.isHighlighted = false,
  });

  @override
  State<AnimatedProfileButton> createState() => _AnimatedProfileButtonState();
}

class _AnimatedProfileButtonState extends State<AnimatedProfileButton>
    with TickerProviderStateMixin {
  late final AnimationController _scaleController;
  late final Animation<double> _scaleAnimation;
  late final AnimationController _highlightController;
  late final Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
      lowerBound: 0.0,
      upperBound: 1.0,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.92).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeOutCubic),
    );

    _highlightController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _highlightController, curve: Curves.easeInOut),
    );

    if (widget.isHighlighted) {
      _highlightController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedProfileButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isHighlighted != oldWidget.isHighlighted) {
      if (widget.isHighlighted) {
        _highlightController.repeat(reverse: true);
      } else {
        _highlightController.stop();
        _highlightController.reset();
      }
    }
  }

  @override
  void dispose() {
    _scaleController.dispose();
    _highlightController.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    if (widget.onPressed == null || widget.isLoading) return;
    HapticFeedback.mediumImpact();
    await _scaleController.forward();
    await _scaleController.reverse();
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final hasBorder = widget.borderColor != null;

    return GestureDetector(
      onTap: _handleTap,
      onTapDown: (_) => _scaleController.forward(),
      onTapCancel: () => _scaleController.reverse(),
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: AnimatedBuilder(
          animation: _pulseAnimation,
          builder: (context, child) {
            final scale = widget.isHighlighted ? _pulseAnimation.value : 1.0;
            return Transform.scale(scale: scale, child: child);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: widget.backgroundColor,
              borderRadius: BorderRadius.circular(20),
              border: hasBorder
                  ? Border.all(color: widget.borderColor!, width: 1.5)
                  : null,
              boxShadow: widget.isHighlighted
                  ? [
                      BoxShadow(
                        color: buddyGreenText(context).withValues(alpha: 0.35),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (child, anim) => ScaleTransition(
                  scale: anim,
                  child: FadeTransition(opacity: anim, child: child),
                ),
                child: widget.isLoading
                    ? SizedBox(
                        key: const ValueKey('loading'),
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: widget.foregroundColor,
                        ),
                      )
                    : Row(
                        key: ValueKey(
                          '${widget.label}_${widget.icon.codePoint}',
                        ),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            widget.icon,
                            size: 16,
                            color: widget.foregroundColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            widget.label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: widget.foregroundColor,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Main Screen
// ---------------------------------------------------------------------------

class UserProfileScreen extends ConsumerStatefulWidget {
  final String username;
  const UserProfileScreen({super.key, required this.username});

  @override
  ConsumerState<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends ConsumerState<UserProfileScreen>
    with SingleTickerProviderStateMixin {
  Profile? _profile;
  bool _isLoading = true;
  bool _profileLocked = false;
  String? _error;

  // Action loading states
  bool _followLoading = false;
  bool _buddyLoading = false;

  // Post lists per tab
  List<Post> _posts = [];
  List<Post> _reposts = [];
  bool _postsLoading = true;
  bool _repostsLoading = true;
  String? _postsError;
  String? _repostsError;
  int _postsPage = 1;
  int _repostsPage = 1;
  bool _postsHasNext = false;
  bool _repostsHasNext = false;
  bool _postsLoadingMore = false;
  bool _repostsLoadingMore = false;

  // Shared-content tabs (Activities / Countdowns / Routines), loaded from
  // GET /profiles/{username}/shared/?kind=… into raw rows per kind. On
  // endpoint failure the kind falls back to classifying [_posts] locally.
  final Map<String, List<Map<String, dynamic>>> _sharedRows = {};
  final Set<String> _sharedLoading = {};
  final Set<String> _sharedFallback = {};

  late final TabController _tabController;
  late final ProfileRepository _profileRepo;

  static const _kCoverHeight = 180.0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _tabController.addListener(_onTabChanged);
    _profileRepo = ProfileRepository(ApiClient().dio);
    _load();
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  /// Shared-content tabs load lazily on first selection (and eagerly after
  /// the profile loads, see [_load]); [_loadShared] guards re-entry.
  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    final kind = switch (_tabController.index) {
      2 => 'activity',
      3 => 'countdown',
      4 => 'routine',
      _ => null,
    };
    if (kind != null) _loadShared(kind);
  }

  // ── Data loading ──────────────────────────────────────────────────────────

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      // Raw envelope read — the locked payload for private accounts is
      // recognisable by its message, which the typed model drops.
      final raw = await ref
          .read(apiClientProvider4)
          .dio
          .get('/profiles/${widget.username}/');
      final envelope = raw.data is Map<String, dynamic>
          ? raw.data as Map<String, dynamic>
          : <String, dynamic>{};
      final locked = envelope['message'] == 'This profile is private.';
      final data = envelope['data'];
      final profile = Profile.fromJson(Map<String, dynamic>.from(data as Map));
      setState(() {
        _profileLocked = locked;
        _profile = profile;
        _isLoading = false;
      });
      if (!locked) {
        _loadPosts();
        _loadReposts();
        _loadShared('activity');
        _loadShared('countdown');
        _loadShared('routine');
      }
    } catch (_) {
      setState(() {
        _error = 'User not found';
        _isLoading = false;
      });
    }
  }

  /// Page 1 replaces; later pages append. Failures surface in [_postsError]
  /// instead of being swallowed into an empty tab.
  Future<void> _loadPosts({bool reset = true}) async {
    final page = reset ? 1 : _postsPage + 1;
    if (!reset && (_postsLoadingMore || !_postsHasNext)) return;
    setState(() {
      if (reset) {
        _postsLoading = true;
        _postsError = null;
      } else {
        _postsLoadingMore = true;
      }
    });
    try {
      final raw = await _profileRepo.getUserPosts(
        widget.username,
        page,
        limit: 20,
      );
      final list = parseProfilePosts(raw).where((p) => !p.isRepost).toList();
      if (!mounted) return;
      setState(() {
        _posts = reset ? list : [..._posts, ...list];
        _postsPage = page;
        _postsHasNext = hasNextPage(raw);
        _postsLoading = false;
        _postsLoadingMore = false;
        _postsError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _postsLoading = false;
        _postsLoadingMore = false;
        _postsError = apiErrorMessage(e, fallback: 'Could not load posts.');
      });
    }
  }

  /// Reposts from their own endpoint (`…/reposts/`); rows keep their
  /// `reposted_by`/`reposted_at`/`gym` extras on the [Post]s.
  Future<void> _loadReposts({bool reset = true}) async {
    final page = reset ? 1 : _repostsPage + 1;
    if (!reset && (_repostsLoadingMore || !_repostsHasNext)) return;
    setState(() {
      if (reset) {
        _repostsLoading = true;
        _repostsError = null;
      } else {
        _repostsLoadingMore = true;
      }
    });
    try {
      final raw = await _profileRepo.getUserReposts(
        widget.username,
        page,
        limit: 20,
      );
      final list = parseProfilePosts(raw);
      if (!mounted) return;
      setState(() {
        _reposts = reset ? list : [..._reposts, ...list];
        _repostsPage = page;
        _repostsHasNext = hasNextPage(raw);
        _repostsLoading = false;
        _repostsLoadingMore = false;
        _repostsError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _repostsLoading = false;
        _repostsLoadingMore = false;
        _repostsError = apiErrorMessage(e, fallback: 'Could not load reposts.');
      });
    }
  }

  /// Loads one shared-content kind from the backend endpoint, which
  /// enforces per-object visibility server-side. Any failure marks the
  /// kind for local classification fallback (see [_buildSharedContentTab]).
  Future<void> _loadShared(String kind) async {
    if (_sharedRows.containsKey(kind) || _sharedLoading.contains(kind)) {
      return;
    }
    if (_profileLocked) return;
    setState(() => _sharedLoading.add(kind));
    try {
      final plural = switch (kind) {
        'activity' => 'activities',
        'countdown' => 'countdowns',
        _ => 'routines',
      };
      final response = await ref
          .read(apiClientProvider4)
          .dio
          .get(
            '/profiles/${widget.username}/shared/',
            queryParameters: {'kind': plural},
          );
      final rows = dataList(response.data);
      if (!mounted) return;
      setState(() {
        _sharedRows[kind] = rows;
        _sharedLoading.remove(kind);
        _sharedFallback.remove(kind);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sharedLoading.remove(kind);
        _sharedFallback.add(kind);
      });
    }
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _handleFollow() async {
    if (_profile == null || _followLoading) return;
    setState(() => _followLoading = true);
    try {
      if (_profile!.isFollowing) {
        await _profileRepo.unfollowUser(widget.username);
        setState(() {
          _profile = _profile!.copyWith(
            isFollowing: false,
            followerCount: (_profile!.followerCount - 1).clamp(0, 9999999),
          );
        });
        if (mounted) {
          showToast(
            context,
            'Unfollowed @${widget.username}',
            type: ToastType.info,
          );
        }
      } else {
        await _profileRepo.followUser(widget.username);
        setState(() {
          _profile = _profile!.copyWith(
            isFollowing: true,
            followerCount: _profile!.followerCount + 1,
          );
        });
        if (mounted) {
          showToast(
            context,
            'Following @${widget.username}! 🎉',
            type: ToastType.success,
          );
        }
      }
    } catch (_) {
      if (mounted) {
        showToast(
          context,
          'Action failed. Please try again.',
          type: ToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _followLoading = false);
    }
  }

  Future<void> _handleBuddy() async {
    if (_profile == null || _buddyLoading) return;
    setState(() => _buddyLoading = true);
    try {
      final status = _profile!.buddyStatus;
      if (_profile!.isBuddy) {
        if (mounted) {
          showToast(
            context,
            'You are workout buddies with @${widget.username}!',
            type: ToastType.info,
          );
        }
      } else if (status == 'pending_sent') {
        if (mounted) {
          showToast(
            context,
            'Buddy request already pending.',
            type: ToastType.info,
          );
        }
      } else if (status == 'pending_received') {
        await _profileRepo.acceptBuddyRequest(widget.username);
        setState(() {
          _profile = _profile!.copyWith(
            isBuddy: true,
            buddyStatus: 'accepted',
            buddyCount: _profile!.buddyCount + 1,
          );
        });
        if (mounted) {
          showToast(
            context,
            'Buddy request accepted! 🎉 You are now workout buddies!',
            type: ToastType.success,
          );
        }
      } else {
        await _profileRepo.sendBuddyRequest(widget.username);
        setState(() {
          _profile = _profile!.copyWith(buddyStatus: 'pending_sent');
        });
        if (mounted) {
          showToast(
            context,
            'Buddy request sent to @${widget.username}! 💪',
            type: ToastType.success,
          );
        }
      }
    } catch (_) {
      if (mounted) {
        showToast(
          context,
          'Action failed. Please try again.',
          type: ToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _buddyLoading = false);
    }
  }

  Future<void> _handlePing() async {
    if (_profile == null) return;
    try {
      await _profileRepo.pingUser(
        widget.username,
        const PingPayload(message: '👋'),
      );
      if (mounted) {
        showToast(
          context,
          'Ping sent to @${widget.username}! 👋',
          type: ToastType.success,
        );
      }
    } catch (_) {
      if (mounted) {
        showToast(
          context,
          'Failed to ping. Try again later.',
          type: ToastType.error,
        );
      }
    }
  }

  void _openMessage() => context.push('/messages/${widget.username}');

  // ── UI helpers ────────────────────────────────────────────────────────────

  ({
    String label,
    IconData icon,
    Color bg,
    Color fg,
    Color? border,
    bool isHighlighted,
  })
  _buddyButtonProps(Profile p) {
    if (p.isBuddy) {
      return (
        label: 'Buddies',
        icon: LucideIcons.handshake,
        bg: BuddyColors.green.withValues(alpha: 0.15),
        fg: BuddyColors.green,
        border: BuddyColors.green,
        isHighlighted: false,
      );
    }
    if (p.buddyStatus == 'pending_sent') {
      return (
        label: 'Pending',
        icon: LucideIcons.hourglass,
        bg: Theme.of(context).colorScheme.surfaceContainerHighest,
        fg: Theme.of(context).colorScheme.onSurfaceVariant,
        border: Theme.of(context).colorScheme.outlineVariant,
        isHighlighted: false,
      );
    }
    if (p.buddyStatus == 'pending_received') {
      return (
        label: 'Accept Buddy',
        icon: LucideIcons.circleCheck,
        bg: BuddyColors.green,
        fg: Theme.of(context).colorScheme.onPrimary,
        border: null,
        isHighlighted: true,
      );
    }
    return (
      label: 'Buddy Up',
      icon: LucideIcons.userRoundPlus,
      bg: BuddyColors.green,
      fg: Theme.of(context).colorScheme.onPrimary,
      border: null,
      isHighlighted: false,
    );
  }

  Widget _buildLockedCard(Profile p) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: buddyGreenText(context).withValues(alpha: 0.4),
                  width: 2,
                ),
              ),
              child: Avatar(
                src: p.avatarUrl,
                alt: p.displayName,
                size: AvatarSize.xl,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              p.displayName,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '@${p.username}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              margin: const EdgeInsets.symmetric(horizontal: 32),
              decoration: BoxDecoration(
                color: buddyGreenText(context).withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: buddyGreenText(context).withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.lock,
                    color: buddyGreenText(context),
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'This account is private',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          'Only buddies can see @${p.username}\'s posts and stories.',
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            BuddyButton(
              label: 'Send buddy request',
              icon: LucideIcons.userRoundPlus,
              onPressed: _handleBuddy,
              variant: BuddyButtonVariant.primary,
              size: BuddyButtonSize.md,
              isLoading: _buddyLoading,
            ),
          ],
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const PageLoader();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (_profile == null) return const ErrorView(message: 'Profile not found');
    if (_profileLocked) return _buildLockedCard(_profile!);

    final p = _profile!;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxScrolled) => [
          _buildSliverAppBar(p),
          SliverToBoxAdapter(child: _buildProfileInfo(p)),
          SliverToBoxAdapter(child: _buildStats(p)),
          SliverToBoxAdapter(child: _buildActions(p)),
          if (p.bio.isNotEmpty) SliverToBoxAdapter(child: _buildBio(p)),
          SliverToBoxAdapter(child: _buildDetails(p)),
          SliverToBoxAdapter(child: BuddySearchCard(username: p.username)),
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyTabBar(
              TabBar(
                controller: _tabController,
                labelColor: Theme.of(context).colorScheme.primary,
                unselectedLabelColor: Theme.of(
                  context,
                ).colorScheme.onSurfaceVariant,
                indicatorColor: Theme.of(context).colorScheme.primary,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelPadding: const EdgeInsets.symmetric(horizontal: 14),
                indicatorSize: TabBarIndicatorSize.label,
                tabs: const [
                  Tab(text: 'Posts'),
                  Tab(text: 'Reposts'),
                  Tab(text: 'Activities'),
                  Tab(text: 'Countdowns'),
                  Tab(text: 'Routines'),
                  Tab(text: 'Interests & Info'),
                ],
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildPostsTab(_posts),
            _buildPostsTab(_reposts, isReposts: true),
            _buildSharedContentTab('activity'),
            _buildSharedContentTab('countdown'),
            _buildSharedContentTab('routine'),
            _buildInterestsTab(p),
          ],
        ),
      ),
    );
  }

  // ── Sliver App Bar with Cover Photo ────────────────────────────────────────

  Widget _buildSliverAppBar(Profile p) {
    return SliverAppBar(
      // Cover photo is _kCoverHeight tall; the bar expands a further
      // kProfileCoverOverlap so the 96dp avatar can straddle the cover's
      // bottom edge by layout (no transform, no sliver-overflow clipping).
      expandedHeight: _kCoverHeight + kProfileCoverOverlap,
      pinned: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      leading: IconButton(
        icon: const Icon(LucideIcons.arrowLeft, size: 20),
        onPressed: () => context.pop(),
      ),
      actions: [
        IconButton(
          icon: const Icon(LucideIcons.ellipsisVertical),
          onPressed: () => _showMoreOptions(p),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: LayoutBuilder(
          builder: (context, constraints) {
            final fade = ((constraints.maxHeight - 120) / 80).clamp(0.0, 1.0);
            return Stack(
              fit: StackFit.expand,
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    height: _kCoverHeight,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (p.coverUrl.isNotEmpty)
                          CachedNetworkImage(
                            imageUrl: p.coverUrl,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => _coverGradient(),
                            errorWidget: (_, _, _) => _coverGradient(),
                          )
                        else
                          _coverGradient(),
                        Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Colors.black87],
                              stops: [0.55, 1.0],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (fade > 0)
                  Positioned(
                    left: 20,
                    bottom: 0,
                    child: Opacity(
                      opacity: fade,
                      child: ProfileAvatar96(
                        key: const ValueKey('profile-avatar'),
                        src: p.avatarUrl,
                        name: p.displayName,
                        verificationStatus: p.verificationStatus,
                        onTap: _viewStory,
                        semanticLabel: 'View story',
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _coverGradient() => Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [
          const Color(0xFF1a3a2a),
          Theme.of(context).colorScheme.surface,
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
  );

  // ── Profile Info ──────────────────────────────────────────────────────────

  Widget _buildProfileInfo(Profile p) {
    return ProfileHeaderBlock(profile: p);
  }

  // ── Stats Row ─────────────────────────────────────────────────────────────

  Widget _buildStats(Profile p) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _statItem('${p.postCount}', 'Posts', null),
          _divider(),
          _statItem(
            '${p.buddyCount}',
            'Buddies',
            () => context.push('/profile/${p.username}/buddies'),
          ),
          _divider(),
          _statItem(
            '${p.followerCount}',
            'Followers',
            () => context.push('/profile/${p.username}/followers'),
          ),
          _divider(),
          _statItem(
            '${p.followingCount}',
            'Following',
            () => context.push('/profile/${p.username}/following'),
          ),
          _divider(),
          _statItem('${p.streakDays}🔥', 'Streak', null),
        ],
      ),
    );
  }

  Widget _divider() => Container(
    height: 28,
    width: 1,
    color: Theme.of(context).colorScheme.outlineVariant,
  );

  Widget _statItem(String value, String label, VoidCallback? onTap) {
    final col = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 11,
          ),
        ),
      ],
    );
    if (onTap == null) return col;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: col,
      ),
    );
  }

  // ── Action Buttons ────────────────────────────────────────────────────────

  Future<void> _viewStory() async {
    final repo = ref.read(messagingRepositoryProvider);
    try {
      final res = await repo.getStories();
      final parsed = dataList(res).map(StoryReel.fromJson).toList();
      final match = parsed.where(
        (r) => r.user.username == widget.username && r.stories.isNotEmpty,
      );
      if (match.isEmpty) {
        if (!mounted) return;
        showToast(context, 'No story in the last 24h', type: ToastType.info);
        return;
      }
      final index = parsed.indexWhere(
        (r) => r.user.username == widget.username,
      );
      if (index < 0) return;
      if (!mounted) return;
      final nav = Navigator.of(context);
      final ids = await loadSeenStories();
      nav.push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) =>
              StoryViewer(reels: parsed, initialReelIndex: index, seenIds: ids),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      showToast(context, 'Could not load story', type: ToastType.error);
    }
  }

  Widget _buildActions(Profile p) {
    final buddy = _buddyButtonProps(p);
    final cs = Theme.of(context).colorScheme;
    final followButton = AnimatedProfileButton(
      label: p.isFollowing ? 'Following' : 'Follow',
      icon: p.isFollowing ? LucideIcons.check : LucideIcons.userRoundPlus,
      backgroundColor: p.isFollowing
          ? cs.surfaceContainerHighest
          : BuddyColors.green,
      foregroundColor: p.isFollowing ? cs.onSurface : cs.onPrimary,
      borderColor: p.isFollowing ? cs.outlineVariant : null,
      onPressed: _handleFollow,
      isLoading: _followLoading,
    );
    final buddyButton = AnimatedProfileButton(
      label: buddy.label,
      icon: buddy.icon,
      backgroundColor: buddy.bg,
      foregroundColor: buddy.fg,
      borderColor: buddy.label == 'Pending' ? cs.outlineVariant : buddy.border,
      onPressed: _handleBuddy,
      isLoading: _buddyLoading,
      isHighlighted: buddy.isHighlighted,
    );
    final messageButton = AnimatedProfileButton(
      label: 'Message',
      icon: LucideIcons.messageCircle,
      backgroundColor: cs.surfaceContainerHighest,
      foregroundColor: cs.onSurface,
      borderColor: cs.outlineVariant,
      onPressed: _openMessage,
    );
    final storyButton = AnimatedProfileButton(
      label: 'Story',
      icon: LucideIcons.sparkles,
      backgroundColor: cs.surfaceContainerHighest,
      foregroundColor: buddyGreenText(context),
      borderColor: cs.outlineVariant,
      onPressed: _viewStory,
    );
    final pingButton = _squareButton(
      icon: LucideIcons.hand,
      onTap: _handlePing,
      tooltip: 'Ping @${p.username}',
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      // Wide screens keep the single stretched Row; narrow screens reflow
      // into a Wrap instead of overflowing (the old Row squeezed the
      // Follow/Buddy Expanded buttons past their labels on small phones).
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 420) {
            return Row(
              children: [
                Expanded(child: followButton),
                const SizedBox(width: 8),
                Expanded(child: buddyButton),
                const SizedBox(width: 8),
                messageButton,
                const SizedBox(width: 8),
                storyButton,
                const SizedBox(width: 8),
                pingButton,
              ],
            );
          }
          final half = (constraints.maxWidth - 8) / 2;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SizedBox(width: half, child: followButton),
              SizedBox(width: half, child: buddyButton),
              messageButton,
              storyButton,
              pingButton,
            ],
          );
        },
      ),
    );
  }

  Widget _squareButton({
    required IconData icon,
    required VoidCallback onTap,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Icon(icon, size: 18, color: BuddyColors.gold),
        ),
      ),
    );
  }

  // ── Bio ───────────────────────────────────────────────────────────────────

  Widget _buildBio(Profile p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Text(
        p.bio,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 14,
          height: 1.5,
        ),
      ),
    );
  }

  // ── Details (Location, Link, Joined, Gyms) ────────────────────────────────

  Widget _buildDetails(Profile p) {
    final items = <Widget>[];

    if (p.locationCity.isNotEmpty) {
      items.add(
        _detailChip(
          icon: LucideIcons.mapPin,
          label: [
            p.locationCity,
            p.locationCountry,
          ].where((s) => s.isNotEmpty).join(', '),
        ),
      );
    }

    if (p.externalLink != null && p.externalLink!.isNotEmpty) {
      items.add(
        _detailChip(
          icon: LucideIcons.link,
          label: p.externalLink!
              .replaceFirst(RegExp(r'https?://'), '')
              .split('/')
              .first,
          onTap: () async {
            final uri = Uri.tryParse(p.externalLink!);
            if (uri != null && await canLaunchUrl(uri)) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            }
          },
          color: buddyGreenText(context),
        ),
      );
    }

    if (p.gymCount > 0) {
      items.add(
        _detailChip(
          icon: LucideIcons.dumbbell,
          label: '${p.gymCount} gym${p.gymCount > 1 ? 's' : ''}',
        ),
      );
    }

    if (p.createdAt != null) {
      try {
        final dt = DateTime.parse(p.createdAt!);
        final months = [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'May',
          'Jun',
          'Jul',
          'Aug',
          'Sep',
          'Oct',
          'Nov',
          'Dec',
        ];
        items.add(
          _detailChip(
            icon: LucideIcons.calendarDays,
            label: 'Joined ${months[dt.month - 1]} ${dt.year}',
          ),
        );
      } catch (_) {}
    }

    final prefs = p.preferences ?? const <String, dynamic>{};
    final workoutSchedule = (prefs['workout_schedule'] ?? prefs['workoutSchedule'])?.toString().trim() ?? '';
    if (workoutSchedule.isNotEmpty) {
      items.add(_detailChip(icon: LucideIcons.calendarClock, label: workoutSchedule));
    }
    void addPref(String key, IconData icon, String prefix) {
      final v = prefs[key];
      if (v is String && v.trim().isNotEmpty) {
        items.add(_detailChip(icon: icon, label: '$prefix${v.trim()}'));
      } else if (v is List) {
        final vals = v.whereType<String>().map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
        if (vals.isNotEmpty) {
          items.add(_detailChip(icon: icon, label: '$prefix${vals.take(3).join(', ')}'));
        }
      }
    }
    addPref('primary_sport', LucideIcons.activity, '');
    addPref('fitness_level', LucideIcons.gauge, 'Level: ');
    addPref('primary_goal', LucideIcons.target, 'Goal: ');
    addPref('interests', LucideIcons.heart, 'Interests: ');
    addPref('custom_interests', LucideIcons.sparkles, '');

    if (items.isEmpty) return const SizedBox(height: 8);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Wrap(spacing: 8, runSpacing: 6, children: items),
    );
  }

  Widget _detailChip({
    required IconData icon,
    required String label,
    VoidCallback? onTap,
    Color? color,
  }) {
    final cs = Theme.of(context).colorScheme;
    final fg = color ?? cs.onSurfaceVariant;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(color: fg, fontSize: 12)),
        ],
      ),
    );
    if (onTap == null) return chip;
    return GestureDetector(onTap: onTap, child: chip);
  }

  // ── More Options Sheet ────────────────────────────────────────────────────

  void _showMoreOptions(Profile p) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            _sheetTile(
              LucideIcons.ban,
              'Block @${p.username}',
              BuddyColors.red,
              () async {
                Navigator.pop(context);
                await _profileRepo.blockUser(p.username);
                if (mounted) {
                  showToast(
                    context,
                    '@${p.username} blocked',
                    type: ToastType.info,
                  );
                }
              },
            ),
            _sheetTile(
              LucideIcons.flag,
              'Report profile',
              Theme.of(context).colorScheme.onSurfaceVariant,
              () => Navigator.pop(context),
            ),
            _sheetTile(
              LucideIcons.share2,
              'Share profile',
              Theme.of(context).colorScheme.onSurfaceVariant,
              () {
                Navigator.pop(context);
                Clipboard.setData(
                  ClipboardData(text: 'https://buddyup.app/@${p.username}'),
                );
                if (mounted) {
                  showToast(
                    context,
                    'Profile link copied to clipboard!',
                    type: ToastType.info,
                  );
                }
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _sheetTile(
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(label, style: TextStyle(color: color)),
      onTap: onTap,
    );
  }

  // ── Post interactions from profile lists ──────────────────────────────────
  // PostCard's buttons are no-ops without callbacks, and the feed
  // notifier's id-based methods only touch feed-state posts — profile
  // posts need the snapshot variants + a local list update.

  void _replaceLocalPost(Post updated) {
    if (!mounted) return;
    setState(() {
      final i = _posts.indexWhere((p) => p.id == updated.id);
      if (i >= 0) _posts[i] = updated;
      final j = _reposts.indexWhere((p) => p.id == updated.id);
      if (j >= 0) _reposts[j] = updated;
    });
  }

  Future<void> _handlePostReact(Post post, String reaction) async {
    final emoji = reaction.isEmpty
        ? (post.userReaction != null
              ? toReactionEmoji(post.userReaction!)
              : '💪')
        : reaction;
    final updated = await ref
        .read(feedProvider.notifier)
        .reactToPost(post, emoji);
    _replaceLocalPost(updated);
  }

  Future<void> _handlePostSave(Post post) async {
    final updated = await ref.read(feedProvider.notifier).toggleSavePost(post);
    _replaceLocalPost(updated);
    ref.invalidate(savedPostsProvider);
  }

  Future<void> _handlePostRepost(Post post) async {
    final updated = await ref
        .read(feedProvider.notifier)
        .toggleRepostPost(post);
    _replaceLocalPost(updated);
  }

  Future<void> _handlePostPollVote(Post post, List<String> optionIds) async {
    if (optionIds.isEmpty) return;
    try {
      final raw = await ref.read(feedRepositoryProvider).voteOnPoll(post.id, {
        'option_ids': optionIds,
      });
      final data = raw['data'];
      if (data is Map<String, dynamic>) {
        _replaceLocalPost(post.copyWith(poll: Poll.fromJson(data)));
      }
    } catch (_) {}
  }

  // ── Posts Tab ─────────────────────────────────────────────────────────────

  Widget _buildPostsTab(List<Post> posts, {bool isReposts = false}) {
    final loading = isReposts ? _repostsLoading : _postsLoading;
    final error = isReposts ? _repostsError : _postsError;
    final hasNext = isReposts ? _repostsHasNext : _postsHasNext;
    final loadingMore = isReposts ? _repostsLoadingMore : _postsLoadingMore;
    Future<void> reload({bool reset = true}) =>
        isReposts ? _loadReposts(reset: reset) : _loadPosts(reset: reset);

    if (loading) {
      return Center(
        child: CircularProgressIndicator(color: buddyGreenText(context)),
      );
    }
    if (error != null && posts.isEmpty) {
      return ErrorView(message: error, onRetry: () => reload());
    }
    if (posts.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => reload(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.55,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isReposts ? LucideIcons.repeat2 : LucideIcons.rss,
                      size: 48,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurfaceVariant.withValues(alpha: 0.25),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isReposts ? 'No reposts yet' : 'No posts yet',
                      style: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => reload(),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: posts.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 2),
        itemBuilder: (ctx, i) {
          if (i < posts.length) {
            final post = posts[i];
            return PostCard(
              post: post,
              // Optional on PostCard and the handler ends in `?.call()` -- without
              // these the comment/reaction/save buttons on someone else's
              // profile are dead controls.
              onComment: (id) {
                if (id.isNotEmpty) context.push('/feed/$id');
              },
              onReact: (_, reaction) => _handlePostReact(post, reaction),
              onSave: (_) => _handlePostSave(post),
              onRepost: (_) => _handlePostRepost(post),
              onShare: (_) => ShareSheet.show(context, post),
              onPollVote: (_, optionIds) =>
                  _handlePostPollVote(post, optionIds),
              onProfileTap: (username) {
                if (username != null) context.push('/$username');
              },
            );
          }
          if (loadingMore) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          if (error != null) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: [
                  Text(
                    error,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => reload(reset: false),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          if (!hasNext) return const SizedBox(height: 8);
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: TextButton(
                onPressed: () => reload(reset: false),
                child: const Text('Load more'),
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Shared activity / countdown / routine tabs ───────────────────────────
  // Primary source is GET /profiles/{username}/shared/?kind=… (visibility
  // enforced per object server-side), loaded into [_sharedRows]. When that
  // endpoint fails, fall back to classifying [_posts] locally — the same
  // classifier as the own-profile tabs in profile_screen.

  Widget _buildSharedContentTab(String kind) {
    if (_sharedFallback.contains(kind)) {
      return _buildLocalSharedContentTab(kind);
    }
    final label = switch (kind) {
      'activity' => 'Activities',
      'countdown' => 'Countdowns',
      _ => 'Routines',
    };
    final rows = _sharedRows[kind];
    if (rows == null) {
      return Center(
        child: CircularProgressIndicator(color: buddyGreenText(context)),
      );
    }
    if (rows.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              kind == 'activity'
                  ? LucideIcons.activity
                  : kind == 'countdown'
                  ? LucideIcons.timer
                  : LucideIcons.repeat2,
              size: 48,
              color: Theme.of(
                context,
              ).colorScheme.onSurfaceVariant.withValues(alpha: 0.25),
            ),
            const SizedBox(height: 12),
            Text(
              'No shared $label yet',
              style: TextStyle(
                color: Theme.of(
                  context,
                ).colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                fontSize: 15,
              ),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 2),
      itemBuilder: (_, i) => _buildSharedCard(kind, rows[i]),
    );
  }

  /// Simple card for one shared-content row (countdown / routine /
  /// activity serializer payloads share no single model).
  Widget _buildSharedCard(String kind, Map<String, dynamic> row) {
    String textOf(List<String> keys, String fallback) {
      for (final key in keys) {
        final value = row[key];
        if (value != null && '$value'.trim().isNotEmpty) return '$value';
      }
      return fallback;
    }

    final (icon, title, subtitle) = switch (kind) {
      'activity' => (
        LucideIcons.activity,
        textOf(['activity_type', 'type', 'source'], 'Activity'),
        [
          if (row['started_at'] != null)
            '${row['started_at']}'.split('T').first,
          if (row['distance_meters'] != null) '${row['distance_meters']} m',
          if (row['duration_seconds'] != null) '${row['duration_seconds']}s',
          if (row['steps'] != null) '${row['steps']} steps',
        ].join(' · '),
      ),
      'countdown' => (
        LucideIcons.timer,
        textOf(['display_reason', 'custom_reason', 'title'], 'Countdown'),
        [
          if (row['current_count'] != null)
            '${row['current_count']} ${row['unit'] ?? ''}'.trim(),
          if (row['target_count'] != null && '${row['target_count']}' != '0')
            'of ${row['target_count']}',
          if (row['is_active'] == false) 'Completed',
        ].join(' · '),
      ),
      _ => (
        LucideIcons.repeat2,
        textOf(['display_name', 'name', 'type_label', 'type'], 'Routine'),
        [
          textOf(['type_label', 'type'], ''),
          if (row['target'] != null)
            '${row['target']} ${row['unit'] ?? ''}'.trim(),
          if (row['streak'] != null) '${row['streak']} streak',
        ].where((s) => s.isNotEmpty).join(' · '),
      ),
    };
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: BuddyColors.green.withValues(alpha: 0.15),
        child: Icon(icon, color: buddyGreenText(context), size: 18),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w600),
      ),
      subtitle: subtitle.isEmpty
          ? null
          : Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
    );
  }

  Widget _buildLocalSharedContentTab(String kind) {
    final matches = _posts.where((post) {
      final data = post.workoutLogData ?? const <String, dynamic>{};
      final source = '${data['source_kind'] ?? data['source'] ?? ''}'
          .toLowerCase();
      final postType = post.postType.toLowerCase();
      return switch (kind) {
        'activity' =>
          data.isNotEmpty &&
              (source.contains('activity') ||
                  source.contains('gps') ||
                  data.containsKey('distance_meters') ||
                  data.containsKey('route')),
        'countdown' =>
          postType.contains('countdown') || source.contains('countdown'),
        _ => postType.contains('routine') || source.contains('routine'),
      };
    }).toList();
    if (_postsLoading) {
      return Center(
        child: CircularProgressIndicator(color: buddyGreenText(context)),
      );
    }
    if (matches.isEmpty) {
      final label = switch (kind) {
        'activity' => 'Activities',
        'countdown' => 'Countdowns',
        _ => 'Routines',
      };
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              kind == 'activity'
                  ? LucideIcons.activity
                  : kind == 'countdown'
                  ? LucideIcons.timer
                  : LucideIcons.repeat2,
              size: 48,
              color: Theme.of(
                context,
              ).colorScheme.onSurfaceVariant.withValues(alpha: 0.25),
            ),
            const SizedBox(height: 12),
            Text(
              'No shared $label yet',
              style: TextStyle(
                color: Theme.of(
                  context,
                ).colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                fontSize: 15,
              ),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: matches.length,
      separatorBuilder: (_, _) => const SizedBox(height: 2),
      itemBuilder: (_, i) {
        final post = matches[i];
        return PostCard(
          post: post,
          onComment: (id) {
            if (id.isNotEmpty) context.push('/feed/$id');
          },
          onReact: (_, reaction) => _handlePostReact(post, reaction),
          onSave: (_) => _handlePostSave(post),
          onRepost: (_) => _handlePostRepost(post),
          onShare: (_) => ShareSheet.show(context, post),
          onPollVote: (_, optionIds) => _handlePostPollVote(post, optionIds),
          onProfileTap: (username) {
            if (username != null) context.push('/$username');
          },
        );
      },
    );
  }

  // ── Interests & Info Tab ──────────────────────────────────────────────────

  Widget _buildInterestsTab(Profile p) {
    final allTags = _posts.expand((post) => post.tags).toSet().toList()..sort();

    final workoutTypes = _posts
        .where((post) => post.workoutLogData != null)
        .map((post) => post.workoutLogData!['workout_type'] as String?)
        .whereType<String>()
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();

    final gymNames = _posts
        .where((post) => post.gymTagName != null && post.gymTagName!.isNotEmpty)
        .map((post) => post.gymTagName!)
        .toSet()
        .toList();

    final hasAnyData =
        allTags.isNotEmpty ||
        workoutTypes.isNotEmpty ||
        gymNames.isNotEmpty ||
        p.role != 'user' ||
        p.streakDays > 0;

    if (!hasAnyData) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              LucideIcons.puzzle,
              size: 48,
              color: Theme.of(
                context,
              ).colorScheme.onSurfaceVariant.withValues(alpha: 0.25),
            ),
            const SizedBox(height: 12),
            Text(
              'No fitness interests or tags found yet',
              style: TextStyle(
                color: Theme.of(
                  context,
                ).colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (p.streakDays > 0) ...[
          _interestSection('Activity & Streak', [
            _statBadge(
              LucideIcons.flame,
              '${p.streakDays} Day Workout Streak',
              BuddyColors.gold,
            ),
          ]),
          const SizedBox(height: 20),
        ],
        if (p.role != 'user') ...[
          _interestSection('Community Role', [_rolePill(p.role)]),
          const SizedBox(height: 20),
        ],
        if (workoutTypes.isNotEmpty) ...[
          _interestSection(
            'Favorite Workouts',
            workoutTypes
                .map(
                  (t) => _interestPill(
                    LucideIcons.dumbbell,
                    _prettify(t),
                    BuddyColors.green,
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 20),
        ],
        if (gymNames.isNotEmpty) ...[
          _interestSection(
            'Tagged Gyms',
            gymNames
                .map(
                  (g) =>
                      _interestPill(LucideIcons.building2, g, BuddyColors.gold),
                )
                .toList(),
          ),
          const SizedBox(height: 20),
        ],
        if (allTags.isNotEmpty) ...[
          _interestSection(
            'Tags & Interests',
            allTags
                .map(
                  (t) => _interestPill(
                    LucideIcons.tag,
                    t,
                    Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }

  Widget _interestSection(String title, List<Widget> chips) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: chips),
      ],
    );
  }

  Widget _statBadge(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _rolePill(String role) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: buddyGreenText(context).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: buddyGreenText(context).withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.star, size: 14, color: buddyGreenText(context)),
          const SizedBox(width: 6),
          Text(
            _prettify(role),
            style: TextStyle(
              color: buddyGreenText(context),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _interestPill(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  String _prettify(String raw) {
    return raw
        .replaceAll('_', ' ')
        .split(' ')
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }
}

// ---------------------------------------------------------------------------
// Sticky Tab Bar Delegate
// ---------------------------------------------------------------------------

class _StickyTabBar extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  const _StickyTabBar(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height + 1;
  @override
  double get maxExtent => tabBar.preferredSize.height + 1;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          tabBar,
          Divider(
            color: Theme.of(context).colorScheme.outlineVariant,
            height: 1,
            thickness: 1,
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_StickyTabBar oldDelegate) => tabBar != oldDelegate.tabBar;
}
