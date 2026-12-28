import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/gym_provider.dart';
import '../widgets/gym_tab_bar.dart';
import '../widgets/schedule_post_card.dart';
import '../widgets/review_card.dart';
import '../widgets/verified_gym_badge.dart';
import '../widgets/gym_contact_sheet.dart';
import '../widgets/gym_service_tabs.dart';
import '../widgets/member_tile.dart';
import '../widgets/gym_checkin_sheet.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/badge.dart';
import '../../../shared/widgets/page_loader.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/input.dart';
import '../../../shared/widgets/scheduled_card.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/emoji_utils.dart';
import '../../live/providers/live_provider.dart';
import '../../live/widgets/live_card.dart';
import '../../feed/providers/feed_provider.dart';
import '../../feed/widgets/share_sheet.dart';
import '../../feed/widgets/post_card.dart';
import '../../../data/models/gym.dart';
import '../../../data/models/post.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class GymDetailScreen extends ConsumerStatefulWidget {
  final String slug;
  const GymDetailScreen({super.key, required this.slug});

  @override
  ConsumerState<GymDetailScreen> createState() => _GymDetailScreenState();
}

/// Roles the server treats as gym partner staff (`PARTNER_ROLES` in
/// `backend/apps/gyms/views.py`). Mirrored rather than imported so the client
/// can hide controls it knows would be refused.
const _partnerRoles = {'owner', 'co_owner', 'moderator'};

/// Roles nobody may edit in place -- ownership changes go through transfer,
/// and the endpoint refuses them outright.
const _unmanageableRoles = {'owner', 'co_owner'};

/// The roles a member can be moved between.
const _assignableRoles = ['member', 'trainer', 'moderator'];

Future<String?> _pickRole(BuildContext context, String current) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Change role',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
          for (final role in _assignableRoles)
            ListTile(
              key: Key('gym-role-$role'),
              // The current role stays selectable but is marked, so the sheet
              // does not silently discard the member's existing assignment.
              trailing: role == current
                  ? Icon(
                      LucideIcons.check,
                      size: 18,
                      color: buddyGreenText(context),
                    )
                  : null,
              title: Text(
                role.replaceAll('_', ' '),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              onTap: () => Navigator.of(sheetContext).pop(role),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

Future<bool?> _confirmRemove(BuildContext context, String userId) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: Theme.of(context).colorScheme.surface,
      title: Text(
        'Remove member',
        style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
      ),
      content: Text(
        'They lose access to this gym immediately and are notified.',
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(
            'Cancel',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        TextButton(
          key: const Key('gym-remove-confirm'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Remove', style: TextStyle(color: BuddyColors.red)),
        ),
      ],
    ),
  );
}

class _GymDetailScreenState extends ConsumerState<GymDetailScreen> {
  // Keyed by tab label (not index) so toggling Reviews never shifts the
  // user's place across the 11-tab strip.
  String _tabKey = GymTabBar.feedTab;
  final _reviewController = TextEditingController();
  double _reviewRating = 0;
  Future<List<Post>>? _gymFeedFuture;
  List<Post>? _gymFeedPosts;

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<List<Post>> _loadGymFeed() {
    return _gymFeedFuture ??= ref
        .read(gymRepositoryProvider)
        .getGymFeed(widget.slug)
        .then(
          (raw) => (raw['data'] as List? ?? [])
              .whereType<Map>()
              .map((e) => Post.fromJson(Map<String, dynamic>.from(e)))
              .toList(),
        );
  }

  void _updateGymPost(Post updated) {
    setState(() {
      _gymFeedPosts = [
        for (final p in _gymFeedPosts ?? const <Post>[])
          p.id == updated.id ? updated : p,
      ];
    });
  }

  Future<void> _handleGymReact(String postId, String reaction) async {
    final posts = _gymFeedPosts;
    if (posts == null) return;
    final post = posts.where((p) => p.id == postId).firstOrNull;
    if (post == null) return;

    final repo = ref.read(feedRepositoryProvider);
    final prev = post.userReaction == null
        ? null
        : toReactionEmoji(post.userReaction!);
    final emoji = reaction.isEmpty ? null : toReactionEmoji(reaction);
    final counts = Map<String, int>.from(post.reactionCounts);

    // Empty reaction (or tapping the current one) removes the reaction. The
    // react endpoint returns reaction_counts, not a Post, so update the gym
    // row optimistically and roll back on failure (same as the web client).
    if (emoji == null || emoji == prev) {
      if (prev != null) {
        counts[prev] = (counts[prev] ?? 1) - 1;
        if (counts[prev]! <= 0) counts.remove(prev);
      }
      _updateGymPost(post.copyWith(userReaction: null, reactionCounts: counts));
      try {
        await repo.unreact(postId);
      } catch (_) {
        _updateGymPost(post);
      }
      return;
    }

    if (prev != null) {
      counts[prev] = (counts[prev] ?? 1) - 1;
      if (counts[prev]! <= 0) counts.remove(prev);
    }
    counts[emoji] = (counts[emoji] ?? 0) + 1;
    _updateGymPost(post.copyWith(userReaction: emoji, reactionCounts: counts));
    try {
      await repo.react(postId, ReactionInput(reactionType: emoji));
    } catch (_) {
      _updateGymPost(post);
    }
  }

  Future<void> _handleGymSave(String postId) async {
    final posts = _gymFeedPosts;
    if (posts == null || !posts.any((p) => p.id == postId)) return;
    final post = posts.firstWhere((p) => p.id == postId);
    final repo = ref.read(feedRepositoryProvider);
    try {
      if (post.isSaved) {
        await repo.unsave(postId);
      } else {
        await repo.save(postId, const SavePayload());
      }
      _updateGymPost(post.copyWith(isSaved: !post.isSaved));
    } catch (_) {}
  }

  /// Pin or unpin a post on this gym's feed.
  ///
  /// The widget supported `onPin` all along but this tab never passed it, so
  /// the moderation control existed on community feeds and was absent here.
  Future<void> _handleGymPin(String postId) async {
    final posts = _gymFeedPosts;
    if (posts == null || !posts.any((p) => p.id == postId)) return;
    final post = posts.firstWhere((p) => p.id == postId);
    try {
      final raw = await ref.read(feedRepositoryProvider).pin(postId);
      // Pin returns {'is_pinned': bool}, not the full post.
      final data = raw['data'];
      final pinned = data is Map<String, dynamic>
          ? data['is_pinned'] as bool?
          : null;
      if (pinned != null) {
        _updateGymPost(post.copyWith(isPinned: pinned));
      }
    } catch (_) {
      // Leave the row as it was; a failed pin is not worth an error dialog.
    }
  }

  /// Remove a post from this gym's feed.
  ///
  /// Gym owners, co-owners and moderators can do this to anybody's post; every
  /// other user can only do it to their own, which the server decides.
  Future<void> _handleGymDelete(String postId) async {
    try {
      await ref.read(feedRepositoryProvider).deletePost(postId);
      final remaining = (_gymFeedPosts ?? const <Post>[])
          .where((p) => p.id != postId)
          .toList();
      _gymFeedPosts = remaining;
      if (mounted) setState(() {});
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final gymAsync = ref.watch(gymDetailProvider(widget.slug));

    return Scaffold(
      body: gymAsync.when(
        loading: () => const Scaffold(body: PageLoader()),
        error: (e, _) => Scaffold(
          body: ErrorView(
            message: apiErrorMessage(
              e,
              fallback: 'Could not load this section.',
            ),
            onRetry: () => ref.invalidate(gymDetailProvider(widget.slug)),
          ),
        ),
        data: (gym) => NestedScrollView(
          headerSliverBuilder: (_, _) => [
            SliverAppBar(
              expandedHeight: 200,
              pinned: true,
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (gym.coverUrl.isNotEmpty)
                      Image.network(
                        gym.coverUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _coverPlaceholder(),
                      )
                    else
                      _coverPlaceholder(),
                    // Always-dark scrim so the back button and any overlaid
                    // text stay legible on bright covers.
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black54,
                            Color(0x33000000),
                            Colors.black87,
                          ],
                          stops: [0.0, 0.5, 1.0],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                if ((gym.locationSummary?.hasPhysical ?? false) || gym.isMember)
                  IconButton(
                    tooltip: 'Check in',
                    icon: const Icon(Icons.qr_code_scanner),
                    onPressed: () {
                      final canManage = gym.membershipRole == 'owner' ||
                          gym.membershipRole == 'co_owner' ||
                          gym.membershipRole == 'admin' ||
                          gym.membershipRole == 'moderator';
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => SizedBox(
                          height: MediaQuery.of(context).size.height * 0.75,
                          child: GymCheckinSheet(
                            gymSlug: widget.slug,
                            gymName: gym.name,
                            canManage: canManage,
                            isMember: gym.isMember,
                          ),
                        ),
                      );
                    },
                  ),
                if (gym.isMember)
                  PopupMenuButton<String>(
                    color: Theme.of(context).colorScheme.surface,
                    icon: const Icon(LucideIcons.ellipsis),
                    onSelected: (v) async {
                      if (v == 'leave') {
                        final repo = ref.read(gymRepositoryProvider);
                        await repo.leaveGym(widget.slug);
                        ref.invalidate(gymDetailProvider(widget.slug));
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'leave',
                        child: Text(
                          'Leave Gym',
                          style: TextStyle(color: BuddyColors.red),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            SliverToBoxAdapter(child: _buildHeader(gym)),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabBarDelegate(
                GymTabBar.tabsFor(gym.isReviewsEnabled).contains(_tabKey)
                    ? GymTabBar.tabsFor(gym.isReviewsEnabled).indexOf(_tabKey)
                    : 0,
                gym.isReviewsEnabled,
                (i) => setState(
                  () => _tabKey = GymTabBar.tabsFor(gym.isReviewsEnabled)[i],
                ),
              ),
            ),
          ],
          body: _buildTabContent(gym),
        ),
      ),
    );
  }

  Widget _coverPlaceholder() {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          LucideIcons.dumbbell,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          size: 64,
        ),
      ),
    );
  }

  Widget _buildHeader(Gym gym) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(
                src: gym.logoUrl.isNotEmpty ? gym.logoUrl : null,
                alt: gym.name,
                size: AvatarSize.xl,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            gym.name,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (gym.isVerified)
                          VerifiedGymBadge(
                            verified: true,
                            tier: gym.tier,
                            size: 20,
                            capacity: GymTierCapacity(
                              cap: gym.tier == 'regular'
                                  ? 50
                                  : gym.tier == 'midlevel'
                                  ? 500
                                  : null,
                              current: gym.memberCount,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '@${gym.handle}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _statItem('${gym.memberCount}', 'members'),
                        const SizedBox(width: 16),
                        if (gym.averageRating != null)
                          _statItem(
                            gym.averageRating!.toStringAsFixed(1),
                            'rating',
                          ),
                        const SizedBox(width: 16),
                        _statItem('${gym.activeToday}', 'active'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (gym.description.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              gym.description,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 14,
              ),
            ),
          ],
          if (gym.locationCity.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  LucideIcons.mapPin,
                  size: 14,
                  color: buddyGreenText(context),
                ),
                const SizedBox(width: 4),
                Text(
                  '${gym.locationCity}${gym.locationCountry.isNotEmpty ? ', ${gym.locationCountry}' : ''}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              if (!gym.isMember)
                ElevatedButton(
                  onPressed: () async {
                    final repo = ref.read(gymRepositoryProvider);
                    await repo.joinGym(widget.slug, {});
                    ref.invalidate(gymDetailProvider(widget.slug));
                  },
                  child: const Text('Join Gym'),
                ),
              // The management surface exists for anyone, but only an owner,
              // co-owner or moderator is offered it — same rule as the web.
              if (isGymAdminRole(gym.membershipRole)) ...[
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => context.push('/gyms/${gym.handle}/manage'),
                  icon: const Icon(LucideIcons.shieldCheck, size: 16),
                  label: const Text('Manage'),
                ),
              ],
              // Members may post to the gym feed when the server allows it
              // (`can_post`); fall back to active membership + the gym's
              // allow-member-posts flag when the serializer omits it.
              if (gym.canPost ??
                  (gym.isMember &&
                      (gym.allowMemberPosts ||
                          isGymAdminRole(gym.membershipRole)))) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: ElevatedButton.icon(
                    key: const Key('gym-post-button'),
                    onPressed: () => context.push(
                      '/create?gymId=${gym.id}&gymSlug=${gym.handle}&gymName=${Uri.encodeQueryComponent(gym.name)}',
                    ),
                    icon: const Icon(LucideIcons.pencilLine, size: 16),
                    label: const Text(
                      'Post to gym',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              // Message the gym — creates a gym-owned conversation, not a DM
              // to the owner; the owner/team answer from their side.
              const SizedBox(width: 8),
              Flexible(
                child: OutlinedButton.icon(
                  onPressed: () => showDialog(
                    context: context,
                    builder: (_) => GymContactSheet(
                      gymName: gym.name,
                      gymLogo: gym.logoUrl,
                      gymSlug: widget.slug,
                    ),
                  ),
                  icon: const Icon(LucideIcons.messagesSquare, size: 16),
                  label: const Text(
                    'Message gym',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (gym.isDonationsEnabled) ...[
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => _showDonateDialog(gym),
                  icon: const Icon(LucideIcons.heart, size: 16),
                  label: const Text('Donate'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _statItem(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.bold,
            fontSize: 16,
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
  }

  Widget _buildTabContent(Gym gym) {
    switch (_tabKey) {
      case GymTabBar.feedTab:
        return _buildFeedTab(gym);
      case GymTabBar.scheduleTab:
        return _buildScheduleTab(gym);
      case GymTabBar.eventsTab:
        return _buildEventsTab(gym);
      case GymTabBar.livesTab:
        return _buildLivesTab(gym);
      case GymTabBar.sessionsTab:
        return GymSessionsTab(slug: widget.slug, gym: gym);
      case GymTabBar.coachesTab:
        return GymCoachesTab(slug: widget.slug, gym: gym);
      case GymTabBar.offeringsTab:
        return GymOfferingsTab(slug: widget.slug, gym: gym);
      case GymTabBar.shopTab:
        return GymShopTab(slug: widget.slug, gym: gym);
      case GymTabBar.membersTab:
        return _buildMembersTab(gym);
      case GymTabBar.reviewsTab:
        return _buildReviewsTab(gym);
      case GymTabBar.aboutTab:
        return _buildAboutTab(gym);
      default:
        return _buildFeedTab(gym);
    }
  }

  bool get _canCreateGymContent {
    final role = _gymMembershipRole;
    return role == 'owner' || role == 'co_owner' || role == 'trainer';
  }

  String? get _gymMembershipRole => _currentGym()?.membershipRole;

  Gym? _currentGym() {
    final async = ref.read(gymDetailProvider(widget.slug));
    return async.value;
  }

  Widget _tabCreateBar(String label, VoidCallback onCreate) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Create'),
            style: FilledButton.styleFrom(
              backgroundColor: BuddyColors.green,
              foregroundColor: Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedTab(Gym gym) {
    return FutureBuilder<List<Post>>(
      future: _loadGymFeed(),
      builder: (_, snap) {
        if (snap.connectionState == ConnectionState.waiting &&
            _gymFeedPosts == null) {
          return const PageLoader();
        }
        if (snap.hasError && _gymFeedPosts == null) {
          return ErrorView(
            message: apiErrorMessage(
              snap.error!,
              fallback: 'Could not load gym posts.',
            ),
            onRetry: () => setState(() {
              _gymFeedFuture = null;
              _gymFeedPosts = null;
            }),
          );
        }
        final posts = _gymFeedPosts ?? snap.data ?? const <Post>[];
        if (posts.isEmpty) {
          return Center(
            child: Text(
              'No gym posts yet',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.only(top: 8),
          itemCount: posts.length,
          itemBuilder: (_, i) => PostCard(
            post: posts[i],
            onComment: (id) => context.push('/feed/$id'),
            onShare: (id) => ShareSheet.show(context, posts[i]),
            onReact: _handleGymReact,
            onSave: _handleGymSave,
            // Gated on the same partner roles the server accepts, so the
            // control is offered exactly where it would succeed.
            onPin: isGymAdminRole(gym.membershipRole)
                ? (id) => _handleGymPin(id)
                : null,
            // Managers only, matching the community feed: a member removes
            // their own post from the post detail screen instead.
            onDelete: isGymAdminRole(gym.membershipRole)
                ? (id) => _handleGymDelete(id)
                : null,
          ),
        );
      },
    );
  }

  Widget _openCreateSchedule(Gym gym) {
    // Deep-links into the manage console's schedule composer (the same
    // wizard staff use everywhere); returns via the pinned tab bar.
    context.push('/gyms/${widget.slug}/manage?tab=Schedule');
    return const SizedBox.shrink();
  }

  Widget _buildScheduleTab(Gym gym) {
    final schedule = ref.watch(schedulePostsProvider(widget.slug));
    return Column(
      children: [
        if (_canCreateGymContent)
          _tabCreateBar('Schedule', () => _openCreateSchedule(gym)),
        Expanded(
          child: schedule.when(
            loading: () => const PageLoader(),
            error: (e, _) => ErrorView(
              message: apiErrorMessage(e, fallback: 'Could not load this section.'),
              onRetry: () => ref.invalidate(schedulePostsProvider(widget.slug)),
            ),
            data: (posts) {
              if (posts.isEmpty) {
                return Center(
                  child: Text(
                    'No schedule posts',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }
              final enrolled = posts.where((p) => p.isEnrolled).toList();
              return ListView.builder(
                padding: const EdgeInsets.only(top: 8),
                itemCount: posts.length + (enrolled.isNotEmpty ? 1 : 0),
                itemBuilder: (_, i) {
                  if (enrolled.isNotEmpty && i == 0) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(
                        'You\'re enrolled in ${enrolled.length} scheduled session${enrolled.length == 1 ? '' : 's'} below.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    );
                  }
                  final post = posts[enrolled.isNotEmpty ? i - 1 : i];
                  return SchedulePostCard(
                    post: post,
                    onEnroll: () async {
                      final repo = ref.read(gymRepositoryProvider);
                      await repo.enrollSlot(widget.slug, post.id);
                      ref.invalidate(schedulePostsProvider(widget.slug));
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLivesTab(Gym gym) {
    final livesAsync = ref.watch(gymScheduleLivesProvider(gym.id));
    return Column(
      children: [
        if (_canCreateGymContent)
          _tabCreateBar(
            'Lives',
            () async {
              await context.push('/lives/create?gymId=${gym.id}');
              ref.invalidate(gymScheduleLivesProvider(gym.id));
            },
          ),
        Expanded(
          child: livesAsync.when(
            loading: () => const PageLoader(),
            error: (e, _) => ErrorView(
              message: apiErrorMessage(e, fallback: 'Could not load this section.'),
              onRetry: () => ref.invalidate(gymScheduleLivesProvider(gym.id)),
            ),
            data: (lives) {
              if (lives.isEmpty) {
                return Center(
                  child: Text(
                    'No scheduled lives',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.only(top: 8),
                itemCount: lives.length,
                itemBuilder: (_, i) {
                  final live = lives[i];
                  return LiveCard(
                    key: ValueKey('gym-live-${live.id}'),
                    live: live,
                    onTap: () => context.push('/lives/${live.id}'),
                    onRsvp: (id) async {
                      if (live.hasRsvped) {
                        await rsvpLiveWithReminder(ref, live, gymId: gym.id);
                        return;
                      }
                      final minutes = await showReminderPicker(
                        context,
                        title: live.title.isEmpty ? 'this live' : live.title,
                        current: live.rsvpReminderMinutes ?? 30,
                      );
                      if (minutes == null || !mounted) return;
                      final result = await rsvpLiveWithReminder(
                        ref,
                        live,
                        gymId: gym.id,
                        reminderMinutes: minutes,
                      );
                      if (mounted && result.message != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(result.message!)),
                        );
                      }
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMembersTab(Gym gym) {
    final members = ref.watch(membersProvider(widget.slug));
    // `owner_data` / `recent_reviewers` are member-only on a non-public gym and
    // `members/` answers 403 there, so an error is a legitimate state, not a
    // failure to report: show the count the server *does* expose and say what
    // unlocks the rest.
    final rosterHidden = gym.accessType != 'public' && !gym.isMember;
    if (rosterHidden) return _rosterGate(gym);
    return members.when(
      loading: () => const PageLoader(),
      error: (e, _) {
        if (apiStatusCode(e) == 403) return _rosterGate(gym);
        return ErrorView(
          message: apiErrorMessage(e, fallback: 'Could not load this section.'),
          onRetry: () => ref.invalidate(membersProvider(widget.slug)),
        );
      },
      data: (list) {
        if (list.isEmpty) {
          return Center(
            child: Text(
              gym.memberCount > 0
                  ? 'No members to show yet.'
                  : 'No members yet.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.only(top: 8),
          itemCount: list.length,
          itemBuilder: (_, i) => MemberTile(
            membership: list[i],
            // Partner staff, not "owner": the server lets co-owners and
            // moderators manage members too, and gating the UI to owners
            // hid actions that would have succeeded.
            canManage:
                _partnerRoles.contains(gym.membershipRole) &&
                !_unmanageableRoles.contains(list[i].role),
            onManage: (uid, action) async {
              final repo = ref.read(gymRepositoryProvider);
              if (action == 'remove') {
                final ok = await _confirmRemove(context, uid);
                if (ok != true) return;
                await repo.removeMember(widget.slug, uid);
                ref.invalidate(membersProvider(widget.slug));
                return;
              }
              if (action == 'change_role') {
                // This branch used to be missing: the menu offered "Change
                // role" and the handler fell through it, so tapping it did
                // nothing at all.
                final role = await _pickRole(context, list[i].role);
                if (role == null) return;
                await repo.manageMember(widget.slug, uid, {'role': role});
                ref.invalidate(membersProvider(widget.slug));
              }
            },
          ),
        );
      },
    );
  }

  /// Count-only state for a private gym the viewer has not joined.
  Widget _rosterGate(Gym gym) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.lock, size: 40, color: cs.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(
              '${gym.memberCount} member${gym.memberCount == 1 ? '' : 's'}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'This gym is ${gym.accessType}. Join to see who is in it.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewsTab(Gym gym) {
    final reviews = ref.watch(reviewsProvider(widget.slug));
    return Column(
      children: [
        Expanded(
          child: reviews.when(
            loading: () => const PageLoader(),
            error: (e, _) => ErrorView(
              message: apiErrorMessage(
                e,
                fallback: 'Could not load this section.',
              ),
              onRetry: () => ref.invalidate(reviewsProvider(widget.slug)),
            ),
            data: (list) {
              if (list.isEmpty) {
                return Center(
                  child: Text(
                    'No reviews',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.only(top: 8),
                itemCount: list.length,
                itemBuilder: (_, i) => ReviewCard(review: list[i]),
              );
            },
          ),
        ),
        if (gym.isReviewsEnabled)
          Container(
            // Sit above the shell's bottom navigation / home indicator.
            padding: EdgeInsets.fromLTRB(
              12,
              12,
              12,
              12 + MediaQuery.of(context).viewPadding.bottom,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                top: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
            child: Row(
              children: [
                Row(
                  children: List.generate(
                    5,
                    (i) => IconButton(
                      key: Key('gym-review-star-$i'),
                      icon: Icon(
                        i < _reviewRating ? Icons.star : Icons.star_border,
                        color: i < _reviewRating
                            ? BuddyColors.green
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _reviewRating = i + 1),
                    ),
                  ),
                ),
                Expanded(
                  child: BuddyInput(
                    controller: _reviewController,
                    hint: 'Write a review...',
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                IconButton(
                  key: const Key('gym-review-send'),
                  icon: Icon(
                    LucideIcons.send,
                    color:
                        _reviewRating > 0 &&
                            _reviewController.text.trim().isNotEmpty
                        ? BuddyColors.green
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  // Disabled until a star rating is chosen (and there is
                  // text to send) — a 0-star review is never submitted.
                  onPressed:
                      _reviewRating > 0 &&
                          _reviewController.text.trim().isNotEmpty
                      ? () async {
                          final repo = ref.read(gymRepositoryProvider);
                          try {
                            await repo.createReview(widget.slug, {
                              'rating': _reviewRating.toInt(),
                              'comment': _reviewController.text.trim(),
                            });
                            _reviewController.clear();
                            if (mounted) {
                              setState(() => _reviewRating = 0);
                            }
                            ref.invalidate(reviewsProvider(widget.slug));
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    apiErrorMessage(
                                      e,
                                      fallback: 'Could not post your review.',
                                    ),
                                  ),
                                ),
                              );
                            }
                          }
                        }
                      : null,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildAboutTab(Gym gym) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Roster-backed blocks are member-only on a non-public gym, so they are
        // rendered only when the server actually sent them — an absent list is
        // never rendered as "no owners" / "no reviews".
        if (gym.ownerData.isNotEmpty) ...[
          Text(
            'Ownership',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          ...gym.ownerData.map(
            (owner) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Avatar(
                    src: owner.avatarUrl.isEmpty ? null : owner.avatarUrl,
                    alt: owner.displayName,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          owner.displayName.isEmpty
                              ? owner.username
                              : owner.displayName,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          '@${owner.username} · ${owner.role.replaceAll('_', ' ')}',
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
          ),
          const SizedBox(height: 16),
        ],
        if (gym.recentReviewers.isNotEmpty) ...[
          Text(
            'Reviewed by',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: gym.recentReviewers
                .map(
                  (reviewer) => SizedBox(
                    width: 72,
                    child: Column(
                      children: [
                        Avatar(
                          src: reviewer.avatarUrl.isEmpty
                              ? null
                              : reviewer.avatarUrl,
                          alt: reviewer.displayName,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          reviewer.displayName.isEmpty
                              ? reviewer.username
                              : reviewer.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
        ],
        if (gym.rules.isNotEmpty) ...[
          Text(
            'Rules',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          ...gym.rules.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ', style: TextStyle(color: buddyGreenText(context))),
                  Expanded(
                    child: Text(
                      r,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (gym.tags.isNotEmpty) ...[
          Text(
            'Tags',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: gym.tags
                .map(
                  (t) => Chip(
                    label: Text(
                      t,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 12,
                      ),
                    ),
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    side: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                )
                .toList(),
          ),
        ],
        if (gym.services.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Services',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          ...gym.services.map(
            (s) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Text('• ', style: TextStyle(color: buddyGreenText(context))),
                  Expanded(
                    child: Text(
                      s.name,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    s.priceCurrency == 'KES' && s.priceAmountMinor != null
                        ? '${s.priceCurrency} ${((s.priceAmountMinor!) / 100).toStringAsFixed(2)}'
                        : s.priceArtifacts.entries
                              .map((e) => '${e.value} ${e.key}')
                              .join(', '),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        _infoRow('Access', gym.accessType),
        _infoRow('Type', gym.gymType == 'buddy' ? 'Buddy Gym' : 'Standard gym'),
        if (gym.memberLimit != null)
          _infoRow('Member cap', '${gym.memberLimit}'),
        if (gym.pickupStationStatus != null)
          _infoRow('Pickup station', gym.pickupStationStatus!),
        _infoRow('Subscription', gym.subscriptionType.replaceAll('_', ' ')),
        _infoRow('Created', gym.createdAt.split('T')[0]),
      ],
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ],
      ),
    );
  }

  Widget _buildEventsTab(Gym gym) {
    final events = ref.watch(gymEventsProvider(widget.slug));
    return Column(
      children: [
        if (_canCreateGymContent)
          _tabCreateBar('Events', () async {
            await context.push(
              '/marketplace/events/create?gymId=${gym.id}&shopHandle=${gym.handle}',
            );
            ref.invalidate(gymEventsProvider(widget.slug));
          }),
        Expanded(
          child: _buildEventsBody(gym, events),
        ),
      ],
    );
  }

  Widget _buildEventsBody(Gym gym, AsyncValue<List<GymEvent>> events) {
    return events.when(
      loading: () => const PageLoader(),
      error: (e, _) => ErrorView(
        message: apiErrorMessage(e, fallback: 'Could not load this section.'),
        onRetry: () => ref.invalidate(gymEventsProvider(widget.slug)),
      ),
      data: (list) {
        if (list.isEmpty) {
          return Center(
            child: Text(
              'No events',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }

        // Members-only roll: the server only sends media URLs for active members,
        // so `gymPhotoRoll` being populated is the member gate itself.
        final roll = list
            .map((e) => e.gymPhotoRoll)
            .expand((urls) => urls)
            .toList();
        final deduped = {
          for (final url in roll)
            if (url.isNotEmpty) url,
        }.toList();

        return ListView(
          padding: const EdgeInsets.only(top: 8),
          children: [
            if (deduped.isNotEmpty) ...[
              Container(
                margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 110,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: deduped.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) => ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            deduped[i],
                            width: 150,
                            height: 110,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              width: 150,
                              height: 110,
                              color: Theme.of(
                                context,
                              ).colorScheme.surfaceContainerHighest,
                              alignment: Alignment.center,
                              child: Icon(
                                LucideIcons.image,
                                size: 22,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          LucideIcons.badgeCheck,
                          size: 11,
                          color: buddyGreenText(context),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Members-only roll — visible because you\'re an active member.',
                            style: TextStyle(
                              fontSize: 10,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            for (final event in list)
              _GymEventCard(event: event, slug: widget.slug),
          ],
        );
      },
    );
  }

  void _showDonateDialog(Gym gym) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: Text(
          'Donate',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        content: BuddyInput(
          controller: controller,
          hint: 'Amount',
          keyboardType: TextInputType.number,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final amount = double.tryParse(controller.text);
              if (amount == null) return;
              final repo = ref.read(gymRepositoryProvider);
              await repo.donate(widget.slug, {'amount': amount});
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Donate'),
          ),
        ],
      ),
    );
  }
}

/// One gym event card — mirrors the web's GymDetail events tab card:
/// cover chip, badges, price split, capacity bar and a direct maps link,
/// plus a countdown/reminder footer and a checkout shortcut.
class _GymEventCard extends ConsumerStatefulWidget {
  final GymEvent event;
  final String slug;

  const _GymEventCard({required this.event, required this.slug});

  @override
  ConsumerState<_GymEventCard> createState() => _GymEventCardState();
}

class _GymEventCardState extends ConsumerState<_GymEventCard> {
  GymEvent get event => widget.event;
  bool _busy = false;

  static const _artifactLabel = {
    'dumbbell': 'dumbbells',
    'barbell': 'barbells',
    'burpee': 'burpees',
    'squat': 'squats',
    'sprint': 'sprints',
    'pr': 'PRs',
    'champion': 'champions',
  };

  String _fmtSplit(Map<String, int>? m) {
    if (m == null || m.isEmpty) return 'Free';
    return m.entries
        .map((e) => '${e.value} ${_artifactLabel[e.key] ?? e.key}')
        .join(', ');
  }

  Future<void> _toggleReminder() async {
    if (_busy) return;
    final minutes = await showReminderPicker(
      context,
      title: event.title,
      current: 30,
    );
    if (minutes == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(gymRepositoryProvider);
      await repo.remindEvent(event.id, {'reminder_minutes': minutes});
      ref.invalidate(gymEventsProvider(widget.slug));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(apiErrorMessage(e, fallback: 'Could not set your reminder.'))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final start = event.startTime == null
        ? null
        : DateTime.tryParse(event.startTime!)?.toLocal();
    final formatter = DateFormat('EEE, MMM d · HH:mm');
    final capacity = event.capacity;
    final attending = event.attendeeCount;
    final pct = capacity > 0 ? (attending / capacity).clamp(0.0, 1.0) : 0.0;
    final spotsLeft = capacity > 0
        ? (capacity - attending).clamp(0, capacity)
        : null;
    final memberSplit = event.memberPriceArtifacts;
    final nonMemberSplit = event.nonMemberPriceArtifacts;
    final hasSplit = memberSplit != null || nonMemberSplit != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
          InkWell(
            onTap: () => context.push('/marketplace/events/${event.id}'),
            child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cover chip — same muted fallback as web when there is no cover.
              Container(
                width: 88,
                height: 88,
                margin: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                  image: event.coverImageUrl.isNotEmpty
                      ? DecorationImage(
                          image: NetworkImage(event.coverImageUrl),
                          fit: BoxFit.cover,
                          onError: (_, _) {},
                        )
                      : null,
                ),
                alignment: Alignment.center,
                child: event.coverImageUrl.isNotEmpty
                    ? null
                    : Icon(
                        LucideIcons.calendarDays,
                        size: 28,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 10, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Badge row — members-only goes in blue, type in gold, same
                      // hierarchy as the web card.
                      Wrap(
                        spacing: 4,
                        runSpacing: 2,
                        children: [
                          BuddyBadge(
                            label: event.eventType.replaceAll('_', ' '),
                            color: BuddyColors.gold,
                          ),
                          if (event.visibility == 'gym_members')
                            const BuddyBadge(
                              label: 'Members only',
                              color: BuddyColors.blue,
                            ),
                          if (event.category.isNotEmpty)
                            BuddyBadge(
                              label: event.category,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        event.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      if (event.description.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            event.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      const SizedBox(height: 4),
                      if (start != null)
                        Row(
                          children: [
                            Icon(
                              LucideIcons.calendarDays,
                              size: 11,
                              color: buddyGreenText(context),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              formatter.format(start),
                              style: TextStyle(
                                fontSize: 10,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      if (event.location.isNotEmpty)
                        InkWell(
                          onTap:
                              event.locationLat != null &&
                                  event.locationLng != null
                              ? () => launchUrl(
                                  Uri.parse(
                                    'https://maps.google.com/?q=${event.locationLat},${event.locationLng}',
                                  ),
                                )
                              : null,
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.mapPin,
                                size: 11,
                                color: BuddyColors.blue,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  event.location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color:
                                        event.locationLat != null &&
                                            event.locationLng != null
                                        ? BuddyColors.blue
                                        : Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                    decoration:
                                        event.locationLat != null &&
                                            event.locationLng != null
                                        ? TextDecoration.underline
                                        : TextDecoration.none,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 6),
                      // Capacity — the spec asks for the pin-point alongside the count.
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: capacity > 0 ? pct : null,
                                minHeight: 4,
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerHighest,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  pct >= 1
                                      ? BuddyColors.red
                                      : BuddyColors.green,
                                ),
                              ),
                            ),
                          ),
                          if (capacity > 0) ...[
                            const SizedBox(width: 6),
                            Text(
                              '$attending/$capacity · $spotsLeft left',
                              style: TextStyle(
                                fontSize: 9,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Persona prices — member vs everyone else.
                      if (hasSplit)
                        Wrap(
                          spacing: 6,
                          runSpacing: 2,
                          children: [
                            Text(
                              'Member: ${_fmtSplit(memberSplit)}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: buddyGreenText(context),
                              ),
                            ),
                            Text(
                              'Others: ${_fmtSplit(nonMemberSplit)}',
                              style: TextStyle(
                                fontSize: 10,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        )
                      else if (event.isFree)
                        Text(
                          'Free',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: buddyGreenText(context),
                          ),
                        )
                      else
                        Text(
                          'Paid',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: buddyGreenText(context),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          ),
          // Countdown + reminder + checkout footer.
          Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Row(
              children: [
                if (start != null) ...[
                  Icon(
                    LucideIcons.timer,
                    size: 14,
                    color: buddyGreenText(context),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: CountdownLabel(
                      target: start,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ] else
                  const Spacer(),
                ReminderButton(
                  reminded: event.isRegistered,
                  busy: _busy,
                  onTap: _toggleReminder,
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: ValueKey('gym-event-checkout-${event.id}'),
                  onPressed: () =>
                      context.push('/marketplace/events/${event.id}?checkout=1'),
                  style: FilledButton.styleFrom(
                    backgroundColor: BuddyColors.green,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 34),
                    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  child: Text(event.isRegistered ? 'View ticket' : 'Get tickets'),
                ),
              ],
            ),
          ),
          ],
        ),
      ),
    );
  }
}

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final int tabIndex;
  final bool showReviews;
  final ValueChanged<int> onTabChanged;

  _TabBarDelegate(this.tabIndex, this.showReviews, this.onTabChanged);

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: Theme.of(context).colorScheme.surface,
      child: GymTabBar(
        activeIndex: tabIndex,
        showReviews: showReviews,
        onTabChanged: onTabChanged,
      ),
    );
  }

  @override
  double get maxExtent => 44;

  @override
  double get minExtent => 44;

  @override
  bool shouldRebuild(_TabBarDelegate old) =>
      old.tabIndex != tabIndex || old.showReviews != showReviews;
}
