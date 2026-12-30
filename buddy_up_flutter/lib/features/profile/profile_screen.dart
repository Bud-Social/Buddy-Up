import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/envelope.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/post.dart';
import '../../data/models/profile.dart';
import '../../data/models/session.dart';
import '../../data/models/live.dart';
import '../../data/models/messaging.dart';
import '../../data/models/gym.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/repositories/live_repository.dart';
import '../../data/repositories/gym_repository.dart';
import '../../shared/navigation/app_nav.dart';
import '../../shared/navigation/main_header.dart';
import 'widgets/buddy_search_card.dart';
import 'widgets/achievements_tab.dart';
import 'widgets/profile_header.dart';
import '../../shared/widgets/button.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/page_loader.dart';
import '../../shared/widgets/toast.dart';
import '../feed/providers/feed_provider.dart';
import '../feed/widgets/post_card.dart';
import '../feed/widgets/share_sheet.dart';
import '../../core/utils/emoji_utils.dart';
import '../messaging/providers/messaging_provider.dart';
import '../gym/providers/gym_provider.dart';
import '../messaging/widgets/story_strip.dart';
import '../messaging/widgets/story_viewer.dart';
import '../sessions/providers/session_provider.dart';
import 'edit_profile_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen>
    with SingleTickerProviderStateMixin {
  Profile? _profile;
  bool _isLoading = true;
  String? _error;
  late ProfileRepository _profileRepo;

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

  bool _hasOwnStory = false;
  bool _coverUploading = false;
  final ImagePicker _picker = ImagePicker();

  List<BuddyLive> _lives = [];
  List<Gym> _gyms = [];
  bool _livesLoading = false;
  bool _gymsLoading = false;
  bool _livesLoaded = false;
  bool _gymsLoaded = false;
  late LiveRepository _liveRepo;
  late GymRepository _gymRepo;

  late final TabController _tabController;

  static const _kCoverHeight = 180.0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _tabController.addListener(_onTabChanged);
    _profileRepo = ProfileRepository(ApiClient().dio);
    _liveRepo = LiveRepository(ApiClient().dio);
    _gymRepo = GymRepository(ApiClient().dio);
    _loadProfile();
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  /// Lazy-load the Lives and Gyms tabs the first time they are selected,
  /// mirroring the web profile's `activeTab` effects.
  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    final index = _tabController.index;
    if (index == 3 && !_livesLoaded) _loadLives();
    if (index == 4 && !_gymsLoaded) _loadGyms();
  }

  List<dynamic> _asList(dynamic raw) => dataItems(raw);

  Future<void> _loadLives() async {
    final p = _profile;
    if (p == null) return;
    setState(() => _livesLoading = true);
    try {
      final raw = await _liveRepo.getUserLives(p.username, tab: 'all');
      final list = _asList(raw)
          .whereType<Map<String, dynamic>>()
          .map((j) => BuddyLive.fromJson(j))
          .toList();
      if (!mounted) return;
      setState(() {
        _lives = list;
        _livesLoading = false;
        _livesLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _livesLoading = false;
        _livesLoaded = true;
      });
    }
  }

  Future<void> _loadGyms() async {
    setState(() => _gymsLoading = true);
    try {
      final raw = await _gymRepo.getGyms(my: true);
      final list = _asList(
        raw,
      ).whereType<Map<String, dynamic>>().map((j) => Gym.fromJson(j)).toList();
      if (!mounted) return;
      setState(() {
        _gyms = list;
        _gymsLoading = false;
        _gymsLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _gymsLoading = false;
        _gymsLoaded = true;
      });
    }
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);
    try {
      final profile = await _profileRepo.getMyProfile();
      await ref.read(authProvider.notifier).updateProfile(profile);
      setState(() {
        _profile = profile;
        _isLoading = false;
      });
      _loadPosts(profile.username);
      _loadReposts(profile.username);
      _loadOwnStoryFlag();
    } catch (e) {
      setState(() {
        _error = 'Failed to load profile';
        _isLoading = false;
      });
    }
  }

  // ── Own story / cover ─────────────────────────────────────────────────────

  Future<List<StoryReel>> _fetchStoryReels() async {
    final res = await ref.read(messagingRepositoryProvider).getStories();
    return dataList(res).map(StoryReel.fromJson).toList();
  }

  Future<void> _loadOwnStoryFlag() async {
    final username = _profile?.username;
    if (username == null || username.isEmpty) return;
    try {
      final reels = await _fetchStoryReels();
      final has = reels.any(
        (r) => r.user.username == username && r.stories.isNotEmpty,
      );
      if (!mounted || has == _hasOwnStory) return;
      setState(() => _hasOwnStory = has);
    } catch (_) {
      // No ring on failure; avatar tap falls back to story create.
    }
  }

  Future<void> _onOwnAvatarTap() async {
    if (_hasOwnStory) {
      await _viewOwnStory();
    } else if (mounted) {
      context.push('/messages/story/create');
    }
  }

  Future<void> _viewOwnStory() async {
    final username = _profile?.username;
    if (username == null) return;
    try {
      final reels = await _fetchStoryReels();
      final index = reels.indexWhere(
        (r) => r.user.username == username && r.stories.isNotEmpty,
      );
      if (!mounted) return;
      if (index < 0) {
        context.push('/messages/story/create');
        return;
      }
      final nav = Navigator.of(context);
      final ids = await loadSeenStories();
      nav.push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) =>
              StoryViewer(reels: reels, initialReelIndex: index, seenIds: ids),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      showToast(context, 'Could not load story', type: ToastType.error);
    }
  }

  Future<void> _pickCoverImage() async {
    if (_coverUploading) return;
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
    );
    if (file == null) return;
    setState(() => _coverUploading = true);
    try {
      final res = await _profileRepo.uploadCover(
        FormData.fromMap({
          'cover': await MultipartFile.fromFile(
            file.path,
            filename: 'cover.jpg',
          ),
        }),
      );
      final url = dataMap(res)?['cover_url'] as String? ?? '';
      if (url.isNotEmpty && _profile != null) {
        setState(() => _profile = _profile!.copyWith(coverUrl: url));
      } else {
        await _loadProfile();
      }
      if (mounted) {
        showToast(context, 'Cover updated!', type: ToastType.success);
      }
    } catch (_) {
      if (mounted) {
        showToast(context, 'Failed to upload cover.', type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _coverUploading = false);
    }
  }

  /// Page 1 replaces the list; later pages append. [reset] is also the
  /// pull-to-refresh / retry path. Failures surface in [_postsError] —
  /// previously they were swallowed and looked like "no posts yet".
  Future<void> _loadPosts(String username, {bool reset = true}) async {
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
      final raw = await _profileRepo.getUserPosts(username, page, limit: 20);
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
        _postsError = apiErrorMessage(
          e,
          fallback: 'Could not load your posts.',
        );
      });
    }
  }

  /// Reposts come from their own endpoint now (`…/reposts/`), not from
  /// filtering the posts page — rows are the original posts plus
  /// `reposted_by`/`reposted_at`, kept on the [Post]s.
  Future<void> _loadReposts(String username, {bool reset = true}) async {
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
      final raw = await _profileRepo.getUserReposts(username, page, limit: 20);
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
        _repostsError = apiErrorMessage(
          e,
          fallback: 'Could not load your reposts.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const PageLoader();
    if (_error != null) {
      return ErrorView(message: _error!, onRetry: _loadProfile);
    }
    if (_profile == null) return const ErrorView(message: 'Profile not found');

    final p = _profile!;
    final moreSections = _moreSections(p);
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxScrolled) => [
          _buildAppBar(p),
          SliverToBoxAdapter(child: _buildProfileHeader(p)),
          SliverToBoxAdapter(child: _buildProfessionalBand(p)),
          const SliverToBoxAdapter(child: _PendingGymInvites()),
          SliverToBoxAdapter(child: _buildStats(p)),
          if (p.bio.isNotEmpty) SliverToBoxAdapter(child: _buildBio(p)),
          SliverToBoxAdapter(child: _buildDetails(p)),
          const SliverToBoxAdapter(child: BuddySearchCard()),
          SliverPersistentHeader(
            pinned: true,
            delegate: _ProfileStickyTabBar(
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
                  Tab(text: 'Saved'),
                  Tab(text: 'Lives'),
                  Tab(text: 'Gyms'),
                  Tab(text: 'More'),
                ],
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildPostsList(_posts, isReposts: false),
            _buildPostsList(_reposts, isReposts: true),
            _buildSavedTab(),
            _buildLivesTab(),
            _buildGymsTab(),
            _buildMoreTab(moreSections),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(Profile p) {
    final cs = Theme.of(context).colorScheme;
    return SliverAppBar(
      // Cover photo is _kCoverHeight tall; the bar expands a further
      // kProfileCoverOverlap so the 96dp avatar can straddle the cover's
      // bottom edge by layout (no transform, no sliver-overflow clipping).
      expandedHeight: _kCoverHeight + kProfileCoverOverlap,
      pinned: true,
      backgroundColor: cs.surface,
      leading: IconButton(
        icon: const Icon(LucideIcons.menu),
        tooltip: 'Menu',
        onPressed: () => AppNav.open(context),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: LayoutBuilder(
          builder: (context, constraints) {
            // Fade the avatar / cover-edit affordances out as the pinned
            // bar collapses so no half-clipped avatar lingers in the toolbar.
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
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Opacity(
                      opacity: fade,
                      child: Center(
                        child: ProfileAvatar96(
                          key: const ValueKey('profile-avatar'),
                          src: p.avatarUrl,
                          name: p.displayName,
                          verificationStatus: p.verificationStatus,
                          hasStory: _hasOwnStory,
                          isLive: p.isLive,
                          onTap: _onOwnAvatarTap,
                          onCameraTap: () =>
                              context.push('/messages/story/create'),
                          semanticLabel: _hasOwnStory
                              ? 'View your story'
                              : 'Add a story',
                        ),
                      ),
                    ),
                  ),
                if (fade > 0)
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: Opacity(
                      opacity: fade,
                      child: Semantics(
                        button: true,
                        label: 'Edit cover photo',
                        child: Material(
                          color: cs.surface.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            onTap: _coverUploading ? null : _pickCoverImage,
                            borderRadius: BorderRadius.circular(14),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.camera,
                                    size: 14,
                                    color: cs.onSurface,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _coverUploading
                                        ? 'Uploading…'
                                        : 'Edit cover',
                                    style: TextStyle(
                                      color: cs.onSurface,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(LucideIcons.search),
          tooltip: 'Search',
          onPressed: () => context.go('/discover'),
        ),
        const NotificationBellButton(),
        IconButton(
          icon: const Icon(LucideIcons.settings),
          tooltip: 'Settings',
          onPressed: () => context.push('/settings'),
        ),
      ],
    );
  }

  Widget _coverGradient() => Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [
          const Color(0xFF132e20),
          Theme.of(context).colorScheme.surface,
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
  );

  Widget _buildProfileHeader(Profile p) {
    return ProfileHeaderBlock(
      profile: p,
      centerAlign: true,
      actions: OwnProfileActions(
        onAddStory: () => context.push('/messages/story/create'),
        onEditProfile: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => EditProfileScreen(profile: p)),
          );
          _loadProfile();
        },
        onNewPost: () => context.push('/create'),
      ),
    );
  }

  /// The professional identity band: shown only while the account holds a
  /// certified professional status, so demotion back to 'user' restores the
  /// regular profile automatically (nothing is stored separately).
  static const _professionalStatuses = {
    'trainer', 'coach', 'practitioner', 'therapist',
  };

  Widget _buildProfessionalBand(Profile p) {
    if (!_professionalStatuses.contains(p.verificationStatus)) {
      return const SizedBox.shrink();
    }
    final cs = Theme.of(context).colorScheme;
    final trainer = ref.watch(trainerProvider(p.username)).value;
    final roleLabel =
        p.verificationStatus[0].toUpperCase() + p.verificationStatus.substring(1);
    return Container(
      key: const ValueKey('professional-profile-band'),
      margin: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            BuddyColors.green.withValues(alpha: 0.18),
            cs.surface,
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: buddyGreenText(context).withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified, size: 16, color: buddyGreenText(context)),
              const SizedBox(width: 6),
              Text(
                'Verified $roleLabel',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: buddyGreenText(context),
                ),
              ),
              const Spacer(),
              if (trainer != null && trainer.averageRating > 0)
                Text(
                  '★ ${trainer.averageRating.toStringAsFixed(1)}'
                  ' (${trainer.reviewCount})',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                ),
            ],
          ),
          if (trainer != null) ...[
            const SizedBox(height: 6),
            Text(
              [
                if (trainer.specialties.isNotEmpty)
                  trainer.specialties.take(3).join(' · '),
                if (trainer.servingLabel != null) 'at ${trainer.servingLabel}',
              ].join(' · '),
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              TextButton.icon(
                onPressed: () => context.push('/trainers/${p.username}'),
                icon: const Icon(Icons.calendar_month_outlined, size: 14),
                label: const Text(
                  'Slots & booking',
                  style: TextStyle(fontSize: 11),
                ),
              ),
              TextButton.icon(
                onPressed: () => context.push('/sessions/availability'),
                icon: const Icon(Icons.edit_calendar_outlined, size: 14),
                label: const Text(
                  'Manage availability',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStats(Profile p) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _statItem('${p.streakDays}🔥', 'Day Streak', null),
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
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
      ],
    );
    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: content,
      ),
    );
  }

  Widget _buildBio(Profile p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Text(
        p.bio,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 14,
          height: 1.4,
        ),
      ),
    );
  }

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

    if (items.isEmpty) return const SizedBox(height: 4);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: Center(
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: items,
        ),
      ),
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

  // ── Posts & Reposts Lists ─────────────────────────────────────────────────

  Widget _buildPostsList(List<Post> posts, {required bool isReposts}) {
    final loading = isReposts ? _repostsLoading : _postsLoading;
    final error = isReposts ? _repostsError : _postsError;
    final hasNext = isReposts ? _repostsHasNext : _postsHasNext;
    final loadingMore = isReposts ? _repostsLoadingMore : _postsLoadingMore;
    final username = _profile?.username;
    Future<void> reload({bool reset = true}) async {
      if (username == null) return;
      if (isReposts) {
        await _loadReposts(username, reset: reset);
      } else {
        await _loadPosts(username, reset: reset);
      }
    }

    if (loading) {
      return Center(
        child: CircularProgressIndicator(color: buddyGreenText(context)),
      );
    }
    // Load failures surface with a retry — never swallowed into "empty".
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
                      isReposts
                          ? 'You haven\'t reposted anything yet'
                          : 'You haven\'t posted anything yet',
                      style: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                        fontSize: 15,
                      ),
                    ),
                    if (!isReposts) ...[
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () => context.push('/create'),
                        icon: const Icon(LucideIcons.plus, size: 18),
                        label: const Text('Create First Post'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: BuddyColors.green,
                          foregroundColor: Theme.of(
                            context,
                          ).colorScheme.onPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ],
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
              // Both are optional on PostCard and their handlers end in `?.call()`.
              // Without these the comment and bookmark buttons fire analytics and do
              // nothing at all.
              onComment: (id) => _openPostDetail(id),
              onReact: (_, reaction) => _handlePostReact(post, reaction),
              onSave: (_) => _handlePostSave(post),
              onRepost: (_) => _handlePostRepost(post),
              onShare: (_) => ShareSheet.show(context, post),
              onPollVote: (_, optionIds) =>
                  _handlePostPollVote(post, optionIds),
              onProfileTap: (username) {
                if (username != null && username != _profile?.username) {
                  context.push('/$username');
                }
              },
            );
          }
          // Footer: pagination (backend `has_next`) or a load-more retry.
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

  /// Posts matching a shared-content [kind] (`activity` / `countdown` /
  /// `routine`). Extracted from [_buildSharedContentTab] so the More list
  /// can show the same count the pushed page will list, without duplicating
  /// the matching logic.
  List<Post> _sharedContentPosts(String kind) {
    return _posts.where((post) {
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
  }

  Widget _buildSharedContentTab(String kind) {
    final matches = _sharedContentPosts(kind);
    final title = switch (kind) {
      'activity' => 'Activities',
      'countdown' => 'Countdowns',
      _ => 'Routines',
    };
    if (_postsLoading) return const Center(child: CircularProgressIndicator());
    if (matches.isEmpty) {
      return Center(
        child: EmptyState(
          icon: kind == 'activity'
              ? LucideIcons.activity
              : kind == 'countdown'
              ? LucideIcons.timer
              : LucideIcons.repeat2,
          title: 'No shared $title yet',
          subtitle: 'Public $title posts from this profile will appear here.',
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: matches.length,
      separatorBuilder: (_, _) => const SizedBox(height: 2),
      itemBuilder: (context, index) {
        final post = matches[index];
        return PostCard(
          post: post,
          onComment: (id) => _openPostDetail(id),
          onReact: (_, reaction) => _handlePostReact(post, reaction),
          onSave: (_) => _handlePostSave(post),
          onRepost: (_) => _handlePostRepost(post),
          onShare: (_) => ShareSheet.show(context, post),
          onPollVote: (_, optionIds) => _handlePostPollVote(post, optionIds),
          onProfileTap: (username) {
            if (username != null && username != _profile?.username) {
              context.push('/$username');
            }
          },
        );
      },
    );
  }

  // ── Interests Tab ─────────────────────────────────────────────────────────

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

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (p.streakDays > 0) ...[
          _interestSection('Workout Streak', [
            _interestBadge(
              LucideIcons.flame,
              '${p.streakDays} Day Active Streak',
              BuddyColors.gold,
            ),
          ]),
          const SizedBox(height: 20),
        ],
        if (workoutTypes.isNotEmpty) ...[
          _interestSection(
            'Your Activities & Workouts',
            workoutTypes
                .map(
                  (t) => _interestBadge(
                    LucideIcons.dumbbell,
                    t.replaceAll('_', ' ').toUpperCase(),
                    BuddyColors.green,
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 20),
        ],
        if (gymNames.isNotEmpty) ...[
          _interestSection(
            'Your Gyms',
            gymNames
                .map(
                  (g) => _interestBadge(
                    LucideIcons.building2,
                    g,
                    BuddyColors.gold,
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 20),
        ],
        if (allTags.isNotEmpty) ...[
          _interestSection(
            'Frequent Topics & Tags',
            allTags
                .map(
                  (t) => _interestBadge(
                    LucideIcons.tag,
                    t,
                    Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 20),
        ],
        _interestSection('Profile Privacy & Content', [
          _interestBadge(
            LucideIcons.shield,
            'Privacy: ${p.privacyLevel.toUpperCase()}',
            Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          _interestBadge(
            LucideIcons.eye,
            'Content Rating: ${p.contentRating.toUpperCase()}',
            Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ]),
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

  Widget _interestBadge(IconData icon, String label, Color color) {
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
          Icon(icon, size: 14, color: color),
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

  // ── Quick Links Tab ───────────────────────────────────────────────────────

  void _openPostDetail(String postId) {
    if (postId.isEmpty) return;
    context.push('/feed/$postId');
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

  /// Lives the profile owner has hosted. Mirrors the web profile's Lives tab.
  Widget _buildLivesTab() {
    if (_livesLoading) return const PageLoader();
    if (_lives.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.radio,
              size: 36,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 10),
            Text(
              'No lives yet',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            BuddyButton(
              label: 'Start a Live',
              variant: BuddyButtonVariant.outline,
              size: BuddyButtonSize.sm,
              onPressed: () => context.push('/lives'),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _lives.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final live = _lives[i];
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => context.push('/lives/${live.id}'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.radio, color: buddyGreenText(context)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        live.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${live.liveType.replaceAll('_', ' ')} · ${live.status}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Gyms the profile owner belongs to. Mirrors the web profile's Gyms tab.
  Widget _buildGymsTab() {
    if (_gymsLoading) return const PageLoader();
    if (_gyms.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.dumbbell,
              size: 36,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 10),
            Text(
              'No gyms joined yet',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            BuddyButton(
              label: 'Browse Gyms',
              variant: BuddyButtonVariant.outline,
              size: BuddyButtonSize.sm,
              onPressed: () => context.push('/gyms'),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _gyms.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final gym = _gyms[i];
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => context.push('/gyms/${gym.handle}'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: BuddyColors.green.withValues(alpha: 0.15),
                  backgroundImage: gym.logoUrl.isNotEmpty
                      ? CachedNetworkImageProvider(gym.logoUrl)
                      : null,
                  child: gym.logoUrl.isEmpty
                      ? Icon(
                          LucideIcons.dumbbell,
                          color: buddyGreenText(context),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        gym.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          gym.locationCity,
                          gym.locationCountry,
                        ].where((s) => s.isNotEmpty).join(', '),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Saved posts. Reads the endpoint that has always existed but was never
  /// called, so the Saved set could be written and never surfaced.
  Widget _buildSavedTab() {
    final async = ref.watch(savedPostsProvider);
    return async.when(
      loading: () => const Center(child: PageLoader()),
      error: (_, _) => const Center(
        child: ErrorView(message: 'Could not load saved posts.'),
      ),
      data: (posts) {
        if (posts.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.bookmark,
                    size: 40,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No saved posts yet',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap the bookmark on any post to keep it here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: posts.length,
          separatorBuilder: (_, _) => const SizedBox(height: 2),
          itemBuilder: (_, i) {
            final post = posts[i];
            return PostCard(
              post: post,
              onComment: (id) => _openPostDetail(id),
              onReact: (_, reaction) async {
                await _handlePostReact(post, reaction);
                ref.invalidate(savedPostsProvider);
              },
              onSave: (_) => _handlePostSave(post),
              onRepost: (_) async {
                await _handlePostRepost(post);
                ref.invalidate(savedPostsProvider);
              },
              onShare: (_) => ShareSheet.show(context, post),
              onPollVote: (_, optionIds) async {
                await _handlePostPollVote(post, optionIds);
                ref.invalidate(savedPostsProvider);
              },
              onProfileTap: (username) {
                if (username != null && username != _profile?.username) {
                  context.push('/$username');
                }
              },
            );
          },
        );
      },
    );
  }

  // ── More Tab ──────────────────────────────────────────────────────────────

  /// Secondary sections behind the More tab. Each entry reuses the exact
  /// builder that used to back its own tab; [_openMoreSection] hosts that
  /// builder on a pushed page instead of a TabBarView child.
  List<_MoreSection> _moreSections(Profile p) {
    return [
      _MoreSection(
        title: 'Activities',
        icon: LucideIcons.activity,
        subtitle: 'Shared activities from this profile',
        builder: (_) => _buildSharedContentTab('activity'),
      ),
      _MoreSection(
        title: 'Countdowns',
        icon: LucideIcons.timer,
        subtitle: 'Shared countdowns from this profile',
        builder: (_) => _buildSharedContentTab('countdown'),
      ),
      _MoreSection(
        title: 'Routines',
        icon: LucideIcons.repeat2,
        subtitle: 'Shared routines from this profile',
        builder: (_) => _buildSharedContentTab('routine'),
      ),
      _MoreSection(
        title: 'Achievements',
        icon: LucideIcons.trophy,
        // No count is held in this screen (it lives inside AchievementsTab),
        // so use a descriptor rather than inventing a number.
        subtitle: 'Earned and locked achievements',
        builder: (_) => const AchievementsTab(),
      ),
      _MoreSection(
        title: 'Interests',
        icon: LucideIcons.tag,
        subtitle: 'Workout topics, gyms and profile preferences',
        builder: (_) => _buildInterestsTab(p),
      ),
      _MoreSection(
        title: 'Shortcuts',
        icon: LucideIcons.link,
        subtitle: 'Shop, wallet, stats and community links',
        builder: (_) => _buildQuickLinks(),
      ),
    ];
  }

  Widget _buildMoreTab(List<_MoreSection> sections) {
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: sections.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final section = sections[i];
        // ConstrainedBox guarantees the >=56dp tap target; _linkTile's
        // title + subtitle already renders taller than that.
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: _linkTile(
            section.icon,
            section.title,
            section.subtitle,
            () => _openMoreSection(section),
          ),
        );
      },
    );
  }

  void _openMoreSection(_MoreSection section) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (pageContext) => Scaffold(
          backgroundColor: Theme.of(pageContext).colorScheme.surface,
          appBar: AppBar(title: Text(section.title)),
          body: section.builder(pageContext),
        ),
      ),
    );
  }

  Widget _buildQuickLinks() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _linkTile(
          LucideIcons.store,
          'Marketplace',
          'Explore shop items & programmes',
          () => context.push('/marketplace'),
        ),
        const SizedBox(height: 8),
        _linkTile(
          LucideIcons.wallet,
          'Wallet',
          'Manage payments, earnings & balance',
          () => context.push('/wallet'),
        ),
        const SizedBox(height: 8),
        _linkTile(
          LucideIcons.chartNoAxesCombined,
          'Analytics',
          'View your activity and engagement stats',
          () => context.push('/analytics'),
        ),
        const SizedBox(height: 8),
        _linkTile(
          LucideIcons.chartNoAxesColumnIncreasing,
          'Content Insights',
          'Analyze post performance and reach',
          () => context.push('/insights'),
        ),
        const SizedBox(height: 8),
        _linkTile(
          LucideIcons.usersRound,
          'Buddies & Community',
          'Manage your workout connections',
          () => context.push('/buddies'),
        ),
      ],
    );
  }

  Widget _linkTile(
    IconData icon,
    String label,
    String subtitle,
    VoidCallback onTap,
  ) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: buddyGreenText(context).withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: buddyGreenText(context), size: 20),
        ),
        title: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        trailing: Icon(
          LucideIcons.chevronRight,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
    );
  }
}

/// One entry in the profile More tab: a label, an icon, a count/descriptor
/// subtitle, and the builder for its full page (the former tab content).
class _MoreSection {
  const _MoreSection({
    required this.title,
    required this.icon,
    required this.subtitle,
    required this.builder,
  });

  final String title;
  final IconData icon;
  final String subtitle;
  final WidgetBuilder builder;
}

class _ProfileStickyTabBar extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  const _ProfileStickyTabBar(this.tabBar);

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
  bool shouldRebuild(_ProfileStickyTabBar oldDelegate) =>
      tabBar != oldDelegate.tabBar;
}


/// Pending gym invites for this account (profile-targeted or emailed to its
/// address), with the accept/decline actions the invite endpoint exposes.
class _PendingGymInvites extends ConsumerWidget {
  const _PendingGymInvites();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final invites = ref.watch(myGymInvitesProvider).value ?? const [];
    if (invites.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('pending-gym-invites'),
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BuddyColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Gym invites',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          for (final invite in invites)
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${invite['gym_name']} · invited by ${invite['invited_by']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                  ),
                ),
                TextButton(
                  onPressed: () => _respond(ref, invite, 'accept'),
                  child: const Text('Accept', style: TextStyle(fontSize: 11)),
                ),
                TextButton(
                  onPressed: () => _respond(ref, invite, 'decline'),
                  child: const Text('Decline', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _respond(
    WidgetRef ref,
    Map<String, dynamic> invite,
    String action,
  ) async {
    try {
      await ref.read(gymRepositoryProvider).respondToInvite(
            '${invite['gym_handle']}',
            '${invite['id']}',
            action,
          );
    } catch (_) {}
    ref.invalidate(myGymInvitesProvider);
    ref.invalidate(gymListProvider);
  }
}
