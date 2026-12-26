import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/gym.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/badge.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/page_loader.dart';
import '../../../shared/widgets/role_dashboard_shell.dart';
import '../providers/gym_manage_provider.dart';
import '../providers/gym_provider.dart';
import '../widgets/gym_insights_tabs.dart';
import '../widgets/gym_posts_tab.dart';
import '../widgets/gym_service_tabs.dart';
import '../widgets/gym_composer_sheet.dart';
import '../../feed/providers/feed_provider.dart';
import '../../feed/widgets/gym_actor_identity.dart';


/// Gym management.
///
/// Reuses the exact data sources and cards `GymDetailScreen` already renders —
/// same members, schedule posts and reviews, same `gymsApi` calls — and adds the
/// two surfaces an owner needs that the public page has no affordance for:
/// approving join requests and sending invites, plus posting a schedule update
/// and replying to a review.
///
/// There is no dedicated gym-manage endpoint set: every panel below is built on
/// endpoints the app already wraps.
///
/// A non-owner who deep-links here still gets a working screen — the read-only
/// panels render — with an explicit note that the write actions are limited,
/// rather than a wall.
class GymManageScreen extends ConsumerWidget {
  final String slug;

  const GymManageScreen({super.key, required this.slug});

  /// Privileged surfaces. Owners, co-owners and moderators see the full
  /// roster (Overview/Members/Team/Requests/...); a regular member only sees
  /// the read-only panels with an explicit notice.
  /// The console grouped by purpose. The flat [adminTabs] order is derived
  /// from it so chips, panels and deep links cannot drift apart.
  static const tabSections = <String, List<String>>{
    'Overview': ['Overview', 'Analytics', 'Logs'],
    'People': ['Members', 'Team', 'Requests'],
    'Content': ['Posts', 'Schedule', 'Announce', 'Reviews'],
    'Services': ['Sessions', 'Messages', 'Community', 'Coaching'],
    'Commerce': ['Shops', 'Revenue', 'Events', 'Venues'],
    'Setup': ['Setup'],
  };
  static final adminTabs = [
    for (final section in tabSections.values) ...section,
  ];
  static const memberTabs = ['Members', 'Requests', 'Schedule', 'Reviews'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gymAsync = ref.watch(gymDetailProvider(slug));

    return gymAsync.when(
      loading: () => const RoleDashboardShell(
        title: 'Manage gym',
        body: PageLoader(),
      ),
      error: (error, _) => RoleDashboardShell(
        title: 'Manage gym',
        body: ErrorView(
          message: gymManageErrorMessage(error, fallback: 'Could not load this gym.'),
          onRetry: () => ref.invalidate(gymDetailProvider(slug)),
        ),
      ),
      data: (gym) => _ManageBody(
        slug: slug,
        gym: gym,
        initialTab: GoRouterState.of(context).uri.queryParameters['tab'],
      ),
    );
  }
}

class _ManageBody extends ConsumerStatefulWidget {
  final String slug;
  final Gym gym;
  final String? initialTab;

  const _ManageBody({
    required this.slug,
    required this.gym,
    this.initialTab,
  });

  @override
  ConsumerState<_ManageBody> createState() => _ManageBodyState();
}

class _ManageBodyState extends ConsumerState<_ManageBody> {
  int _tabIndex = 0;
  String? _actionError;
  String? _notice;
  String? _busyId;
  String? _pendingTab;
  final TextEditingController _logSearch = TextEditingController();
  String? _logFamily;

  @override
  void initState() {
    super.initState();
    _pendingTab = widget.initialTab;
  }

  @override
  void dispose() {
    _logSearch.dispose();
    super.dispose();
  }

  Gym get gym => widget.gym;

  bool get isAdmin => isGymAdminRole(gym.membershipRole);

  void _clearMessages() {
    if (_actionError != null || _notice != null) {
      setState(() {
        _actionError = null;
        _notice = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final requestsCount = ref
            .watch(gymManageJoinRequestsProvider(widget.slug))
            .value
            ?.length ??
        0;

    // Overview/Team/Logs are privileged surfaces — a regular member deep-linking
    // here gets the traffic they can act on instead of 403 furniture.
    final panelByTab = <String, Widget Function()>{
      'Overview': _overviewTab,
      'Members': _membersTab,
      'Team': _teamTab,
      'Requests': _requestsTab,
      'Schedule': _scheduleTab,
      'Reviews': _reviewsTab,
      'Sessions': () => GymManageSessionsTab(slug: widget.slug),
      'Messages': () => GymMessagesTab(slug: widget.slug),
      'Community': () => GymCommunitiesTab(slug: widget.slug, gymName: gym.name),
      'Posts': () => GymPostsTab(
            slug: widget.slug,
            identity: GymActorIdentity(
              id: gym.id,
              name: gym.name,
              logoUrl: gym.logoUrl,
              isVerified: gym.isVerified,
              tier: gym.tier,
            ),
          ),
      'Shops': _shopsTab,
      'Revenue': _revenueTab,
      'Events': _eventsTab,
      'Venues': _venuesTab,
      'Coaching': _coachingTab,
      'Announce': () => _announceTab(context),
      'Setup': _setupTab,
      'Analytics': () => GymAnalyticsTab(slug: widget.slug, gymName: gym.name),
      'Logs': _logsTab,
    };
    final tabs = isAdmin ? GymManageScreen.adminTabs : GymManageScreen.memberTabs;
    final panels = [for (final tab in tabs) (tab, panelByTab[tab]!)];
    if (_tabIndex >= panels.length) _tabIndex = 0;
    final labels = [for (final panel in panels) panel.$1];
    if (_pendingTab != null) {
      final index = labels.indexOf(_pendingTab!);
      if (index >= 0) _tabIndex = index;
      _pendingTab = null;
    }

    Map<String, List<String>> sectionsFor(List<String> visible) {
      if (!isAdmin) return {'Member tools': visible};
      return {
        for (final entry in GymManageScreen.tabSections.entries)
          entry.key: [
            for (final tab in entry.value)
              if (visible.contains(tab)) tab,
          ],
      }..removeWhere((_, list) => list.isEmpty);
    }

    return RoleDashboardShell(
      title: gym.name,
      subtitle: 'Manage @${gym.handle}',
      actions: [
        IconButton(
          icon: const Icon(Icons.open_in_new, size: 18),
          tooltip: 'View gym',
          onPressed: () => context.pushReplacement('/gyms/${gym.handle}'),
        ),
      ],
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(gymManageMembersProvider),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            if (!isAdmin)
              const RoleNotice(
                message:
                    'You are not an owner or co-owner of this gym, so management '
                    'actions are limited.',
              ),
            if (_actionError != null)
              RoleNotice(message: _actionError!, isError: true),
            if (_notice != null) RoleNotice(message: _notice!),
            // One scrollable row; section names ride along as separators.
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final section in sectionsFor(tabs).entries) ...[
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Text(
                        section.key.toUpperCase(),
                        style: TextStyle(
                          fontSize: 9,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    for (final tab in section.value) ...[
                      ChoiceChip(
                        label: Text(
                          tab == 'Requests' && requestsCount > 0
                              ? '$tab ($requestsCount)'
                              : tab,
                        ),
                        selected: labels[_tabIndex] == tab,
                        onSelected: (_) {
                          _clearMessages();
                          setState(() => _tabIndex = labels.indexOf(tab));
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            const SizedBox(height: 16),
            panels[_tabIndex].$2(),
          ],
        ),
      ),
    );
  }

  /// Real embedded panels for the console sections that used to bounce out
  /// to another surface. Each lists live data and keeps one escape hatch to
  /// its full console, so no tab is a dead end.
  Widget _eventsTab() {
    final eventsAsync = ref.watch(gymEventsProvider(widget.slug));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RoleSectionTitle(
          'Events',
          trailing: TextButton.icon(
            onPressed: () =>
                context.push('/marketplace/events/create?gymId=${gym.id}'),
            icon: const Icon(Icons.add, size: 14),
            label: const Text('New', style: TextStyle(fontSize: 11)),
          ),
        ),
        eventsAsync.when(
          loading: () => const PageLoader(fullScreen: false),
          error: (error, _) => RoleNotice(
            message: gymManageErrorMessage(
              error,
              fallback: 'Could not load events.',
            ),
            isError: true,
          ),
          data: (events) => events.isEmpty
              ? const _PanelEmpty('No events yet. Create one for this gym.')
              : Column(
                  children: [
                    for (final event in events)
                      RoleCard(
                        padding: const EdgeInsets.all(6),
                        child: ListTile(
                          leading: Icon(
                            Icons.event_outlined,
                            color: buddyGreenText(context),
                          ),
                          title: Text(
                            event.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            [
                              if (event.startTime != null)
                                _moment(event.startTime!),
                              if (event.location.isNotEmpty) event.location,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: const Icon(Icons.chevron_right, size: 18),
                          onTap: () => context
                              .push('/marketplace/events/${event.id}'),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _shopsTab() {
    final shopsAsync = ref.watch(gymShopsProvider(widget.slug));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const RoleSectionTitle('Shops'),
        shopsAsync.when(
          loading: () => const PageLoader(fullScreen: false),
          error: (error, _) => RoleNotice(
            message: gymManageErrorMessage(
              error,
              fallback: 'Could not load shops.',
            ),
            isError: true,
          ),
          data: (shops) => shops.isEmpty
              ? const _PanelEmpty(
                  'No shop is linked to this gym yet. Link one from the shop console.',
                )
              : Column(
                  children: [
                    for (final shop in shops)
                      RoleCard(
                        padding: const EdgeInsets.all(6),
                        child: ListTile(
                          leading: Icon(
                            Icons.storefront_outlined,
                            color: buddyGreenText(context),
                          ),
                          title: Text(
                            shop.shopName,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${shop.products.length} products',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: TextButton(
                            onPressed: () => context.push(
                              '/marketplace/shops/${shop.shopHandle}',
                            ),
                            child: const Text(
                              'Open',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _revenueTab() {
    final walletAsync = ref.watch(gymWalletProvider(widget.slug));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RoleSectionTitle(
          'Revenue',
          trailing: TextButton(
            onPressed: () => context.push('/wallet'),
            child: const Text('Open wallet', style: TextStyle(fontSize: 11)),
          ),
        ),
        walletAsync.when(
          loading: () => const PageLoader(fullScreen: false),
          error: (error, _) => RoleNotice(
            message: gymManageErrorMessage(
              error,
              fallback: 'Could not load the wallet.',
            ),
            isError: true,
          ),
          data: (wallet) {
            final balance = (wallet['balance'] as Map?) ?? const {};
            final entries = (wallet['entries'] as List?) ?? const [];
            final usd = wallet['usd_estimate'];
            final donations = wallet['donations_received'];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _ManageStat(
                      'Balance',
                      balance.isEmpty
                          ? '0'
                          : balance.entries
                              .map((e) => '${e.value} ${e.key}')
                              .join(' · '),
                    ),
                    if (usd != null) _ManageStat('≈ USD', '$usd'),
                    if (donations != null)
                      _ManageStat('Donations', '$donations'),
                  ],
                ),
                const SizedBox(height: 12),
                if (entries.isEmpty)
                  const _PanelEmpty(
                    'No wallet activity in the last 30 days.',
                  )
                else
                  for (final raw in entries.take(20))
                    if (raw is Map)
                      _LedgerRow(entry: Map<String, dynamic>.from(raw)),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _venuesTab() {
    final venues = gym.venues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RoleSectionTitle(
          'Venues',
          trailing: TextButton(
            onPressed: () => context.push('/marketplace/stations'),
            child: const Text('Manage', style: TextStyle(fontSize: 11)),
          ),
        ),
        if (venues.isEmpty)
          const _PanelEmpty(
            'No venue on file yet. Add one from the station console.',
          )
        else
          for (final venue in venues)
            RoleCard(
              padding: const EdgeInsets.all(6),
              child: ListTile(
                leading: Icon(
                  Icons.place_outlined,
                  color: buddyGreenText(context),
                ),
                title: Text(
                  venue.name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  [venue.address, venue.city, venue.country]
                      .where((part) => part.isNotEmpty)
                      .join(', '),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
      ],
    );
  }

  Widget _coachingTab() {
    final trainersAsync = ref.watch(gymTrainersProvider(widget.slug));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const RoleSectionTitle('Coaching'),
        trainersAsync.when(
          loading: () => const PageLoader(fullScreen: false),
          error: (error, _) => RoleNotice(
            message: gymManageErrorMessage(
              error,
              fallback: 'Could not load coaches.',
            ),
            isError: true,
          ),
          data: (trainers) => trainers.isEmpty
              ? const _PanelEmpty(
                  'No coaches or practitioners are listed for this gym yet.',
                )
              : Column(
                  children: [
                    for (final trainer in trainers)
                      RoleCard(
                        padding: const EdgeInsets.all(6),
                        child: ListTile(
                          leading: Avatar(
                            src: trainer.avatarUrl,
                            alt: trainer.displayName,
                            size: AvatarSize.md,
                          ),
                          title: Text(
                            trainer.displayName,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            [
                              trainer.professionalRole,
                              if (trainer.specialties.isNotEmpty)
                                trainer.specialties.take(2).join(' · '),
                            ].where((part) => part.isNotEmpty).join(' · '),
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: const Icon(Icons.chevron_right, size: 18),
                          onTap: () =>
                              context.push('/trainers/${trainer.username}'),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _setupTab() {
    final checklistAsync =
        ref.watch(gymOnboardingChecklistProvider(widget.slug));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const RoleSectionTitle('Setup'),
        checklistAsync.when(
          loading: () => const PageLoader(fullScreen: false),
          error: (error, _) => RoleNotice(
            message: gymManageErrorMessage(
              error,
              fallback: 'Could not load the setup checklist.',
            ),
            isError: true,
          ),
          data: (checklist) {
            final completed = ((checklist['completed_steps'] as List?) ?? const [])
                .map((entry) => entry.toString())
                .toSet();
            const steps = <(String, String)>[
              ('profile', 'Complete the gym profile'),
              ('venue', 'Add a venue'),
              ('schedule', 'Publish a schedule'),
              ('invite_members', 'Invite members'),
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (key, label) in steps)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: completed.contains(key),
                    title: Text(label, style: const TextStyle(fontSize: 13)),
                    onChanged: _busyId == 'setup'
                        ? null
                        : (value) => _toggleSetupStep(
                              key,
                              value == true,
                              completed,
                            ),
                  ),
                if (checklist['completed_at'] != null)
                  const RoleNotice(message: 'Setup complete. Nice work.'),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _toggleSetupStep(
    String step,
    bool done,
    Set<String> current,
  ) async {
    final next = {...current};
    if (done) {
      next.add(step);
    } else {
      next.remove(step);
    }
    setState(() => _busyId = 'setup');
    try {
      await ref.read(gymRepositoryProvider).updateOnboardingChecklist(
            widget.slug,
            {'completed_steps': next.toList()},
          );
      ref.invalidate(gymOnboardingChecklistProvider(widget.slug));
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _actionError = gymManageErrorMessage(
          error,
          fallback: 'Could not update the setup checklist.',
        ),
      );
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Widget _announceTab(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const RoleSectionTitle('Gym announcement'),
        Text(
          'Compose an update as ${gym.name}. It will appear on the gym feed and can include the same media, polls, and activity details as a normal post.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => showGymComposer(
            context,
            slug: widget.slug,
            gymId: gym.id,
            gymName: gym.name,
          ),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Compose as gym'),
        ),
      ],
    );
  }

  Widget _overviewTab() {
    if (!isAdmin) {
      return const Column(
        children: [
          RoleSectionTitle('Overview'),
          _PanelEmpty('Gym analytics are available to owners, co-owners and moderators.'),
        ],
      );
    }

    final metricsAsync = ref.watch(gymPartnerMetricsProvider(widget.slug));
    return Column(
      children: [
        const RoleSectionTitle('Overview'),
        metricsAsync.when(
          loading: () => const PageLoader(fullScreen: false),
          error: (error, _) => RoleNotice(
            message: gymManageErrorMessage(
              error,
              fallback: 'Could not load gym analytics.',
            ),
            isError: true,
          ),
          data: (metrics) => Column(
            children: [
              // Each tile names its window. Active members is a gauge and
              // check-ins is a delta; putting them under one bare "Overview"
              // heading is how a dashboard starts lying to whoever reads it.
              Row(
                children: [
                  Expanded(child: _MetricTile(label: 'Active members', value: '${metrics.activeMembers}')),
                  const SizedBox(width: 10),
                  Expanded(child: _MetricTile(label: 'Check-ins (30d)', value: '${metrics.checkIns30d}')),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                      child: _MetricTile(
                          label: 'Attendees (30d)', value: '${metrics.uniqueAttendees30d}')),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _MetricTile(
                          label: 'Activities (30d)', value: '${metrics.scheduledActivities30d}')),
                ],
              ),
              const SizedBox(height: 10),
              _MetricTile(
                label: 'Activation rate (30d)',
                value: '${(metrics.activationRate30d * 100).round()}%',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _membersTab() {
    final membersAsync = ref.watch(gymManageMembersProvider(widget.slug));
    return Column(
      children: [
        RoleSectionTitle(
          'Members',
          trailing: isAdmin
              ? TextButton.icon(
                  onPressed: _openInvite,
                  icon: const Icon(Icons.person_add_alt, size: 14),
                  label: const Text('Invite',
                      style: TextStyle(fontSize: 11)),
                )
              : null,
        ),
        membersAsync.when(
          loading: () => const PageLoader(fullScreen: false),
          error: (error, _) => RoleNotice(
            message: gymManageErrorMessage(
              error,
              fallback: 'Could not load members.',
            ),
            isError: true,
          ),
          data: (members) => members.isEmpty
              ? const _PanelEmpty('No members yet.')
              : Column(
                  children: [
                    for (final membership in members)
                      _MemberCard(
                        membership: membership,
                        slug: widget.slug,
                        // Owner/co-owner rows are out of reach: the endpoint
                        // refuses them and ownership moves by transfer.
                        canManage: isAdmin &&
                            !const {'owner', 'co_owner'}.contains(membership.role),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _requestsTab() {
    final requestsAsync =
        ref.watch(gymManageJoinRequestsProvider(widget.slug));
    return Column(
      children: [
        const RoleSectionTitle('Join requests'),
        requestsAsync.when(
          loading: () => const PageLoader(fullScreen: false),
          error: (error, _) => RoleNotice(
            message: gymManageErrorMessage(
              error,
              fallback: 'Could not load join requests.',
            ),
            isError: true,
          ),
          data: (requests) => requests.isEmpty
              ? const _PanelEmpty('No pending join requests.')
              : Column(
                  children: [
                    for (final request in requests)
                      _JoinRequestCard(
                        request: request,
                        busy: _busyId == request.id,
                        enabled: isAdmin,
                        onDecide: (decision) =>
                            _decide(request, decision),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _scheduleTab() {
    final postsAsync =
        ref.watch(gymManageSchedulePostsProvider(widget.slug));
    return Column(
      children: [
        RoleSectionTitle(
          'Schedule updates',
          trailing: isAdmin
              ? TextButton.icon(
                  onPressed: () => showGymComposer(
                    context,
                    slug: widget.slug,
                    gymId: gym.id,
                    gymName: gym.name,
                    initialType: 'schedule',
                  ),
                  icon: const Icon(Icons.add, size: 14),
                  label: const Text('Post', style: TextStyle(fontSize: 11)),
                )
              : null,
        ),
        postsAsync.when(
          loading: () => const PageLoader(fullScreen: false),
          error: (error, _) => RoleNotice(
            message: gymManageErrorMessage(
              error,
              fallback: 'Could not load schedule updates.',
            ),
            isError: true,
          ),
          data: (posts) => posts.isEmpty
              ? const _PanelEmpty('No schedule updates posted yet.')
              : Column(
                  children: [for (final post in posts) _ScheduleCard(post: post)],
                ),
        ),
      ],
    );
  }

  Widget _reviewsTab() {
    final reviewsAsync = ref.watch(gymManageReviewsProvider(widget.slug));
    return Column(
      children: [
        const RoleSectionTitle('Reviews'),
        reviewsAsync.when(
          loading: () => const PageLoader(fullScreen: false),
          error: (error, _) => RoleNotice(
            message: gymManageErrorMessage(
              error,
              fallback: 'Could not load reviews.',
            ),
            isError: true,
          ),
          data: (reviews) => reviews.isEmpty
              ? const _PanelEmpty('No reviews yet.')
              : Column(
                  children: [
                    for (final review in reviews)
                      _ReviewCard(
                        review: review,
                        canReply: isAdmin && review.replyText.isEmpty,
                        onReply: (text) => _reply(review, text),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _teamTab() {
    final membersAsync = ref.watch(gymManageMembersProvider(widget.slug));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RoleSectionTitle(
          'Team',
          trailing: isAdmin
              ? TextButton.icon(
                  onPressed: _openAddTeamMember,
                  icon: const Icon(Icons.person_add_alt, size: 14),
                  label: const Text('Add', style: TextStyle(fontSize: 11)),
                )
              : null,
        ),
        membersAsync.when(
          loading: () => const PageLoader(fullScreen: false),
          error: (error, _) => RoleNotice(
            message: gymManageErrorMessage(
              error,
              fallback: 'Could not load team.',
            ),
            isError: true,
          ),
          data: (members) {
            const staffRoles = {'owner', 'co_owner', 'moderator', 'trainer'};
            final staff = members
                .where((m) => staffRoles.contains(m.role))
                .toList()
              ..sort((a, b) => _roleRank(a.role).compareTo(_roleRank(b.role)));
            final counts = <String, int>{};
            for (final member in members) {
              counts[member.role] = (counts[member.role] ?? 0) + 1;
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    for (final role in const ['owner', 'co_owner', 'moderator', 'trainer']) ...[
                      Expanded(child: _TeamCountTile(label: _roleLabel(role), count: counts[role] ?? 0)),
                      if (role != 'trainer') const SizedBox(width: 8),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Promote a member to Trainer to post routines under the gym. '
                  'Moderators triage the queue but cannot touch tier, wallet or '
                  'deletion. Only owners and co-owners can change these roles.',
                  style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                if (staff.isEmpty)
                  const _PanelEmpty('No staff yet. Invite someone from the Members tab and promote them here.')
                else
                  for (final membership in staff)
                    _TeamMemberCard(membership: membership, slug: widget.slug),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _logsTab() {
    final logsAsync = ref.watch(gymManageActionLogsProvider(widget.slug));
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RoleSectionTitle(
          'Action log',
          trailing: TextButton.icon(
            onPressed: () => ref.invalidate(gymManageActionLogsProvider(widget.slug)),
            icon: const Icon(Icons.refresh, size: 14),
            label: const Text('Refresh', style: TextStyle(fontSize: 11)),
          ),
        ),
        TextField(
          controller: _logSearch,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Search action, summary or actor',
            prefixIcon: const Icon(Icons.search, size: 18),
            suffixIcon: _logSearch.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => setState(_logSearch.clear),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('All'),
              selected: _logFamily == null,
              onSelected: (_) => setState(() => _logFamily = null),
            ),
            for (final family in const [
              'member', 'venue', 'coach', 'shops', 'tier', 'events', 'announce',
            ])
              ChoiceChip(
                label: Text(family),
                selected: _logFamily == family,
                onSelected: (_) => setState(() => _logFamily = family),
              ),
          ],
        ),
        const SizedBox(height: 10),
        logsAsync.when(
          loading: () => const PageLoader(fullScreen: false),
          error: (error, _) => RoleNotice(
            message: gymManageErrorMessage(
              error,
              fallback: 'Could not load the action log.',
            ),
            isError: true,
          ),
          data: (logs) {
            final query = _logSearch.text.trim().toLowerCase();
            final filtered = logs.where((entry) {
              if (_logFamily != null &&
                  !entry.action.startsWith('gym.$_logFamily')) {
                return false;
              }
              if (query.isEmpty) return true;
              return entry.action.toLowerCase().contains(query) ||
                  entry.summary.toLowerCase().contains(query) ||
                  entry.actor.toLowerCase().contains(query);
            }).toList();
            if (filtered.isEmpty) {
              return _PanelEmpty(
                logs.isEmpty
                    ? 'Nothing logged yet. Role changes, venues, coaches, announcements and events will appear here.'
                    : 'No log entries match those filters.',
              );
            }
            final groups = <String, List<GymActionLogEntry>>{};
            for (final entry in filtered) {
              final key = entry.createdAt == null
                  ? 'Unknown date'
                  : DateFormat.yMMMd().format(entry.createdAt!.toLocal());
              groups.putIfAbsent(key, () => []).add(entry);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${filtered.length} of ${logs.length} entries',
                        style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _copyLogsCsv(filtered),
                      icon: const Icon(Icons.download, size: 14),
                      label: const Text('Copy CSV', style: TextStyle(fontSize: 11)),
                    ),
                  ],
                ),
                for (final group in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 6),
                    child: Text(
                      group.key,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  for (final entry in group.value) _ActionLogTile(entry: entry),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  /// CSV of the currently filtered audit rows, copied to the clipboard so it
  /// pastes into a sheet without needing a file/share plugin.
  Future<void> _copyLogsCsv(List<GymActionLogEntry> logs) async {
    String cell(Object? value) =>
        '"${(value ?? '').toString().replaceAll('"', '""')}"';
    final rows = [
      ['created_at', 'actor', 'action', 'summary'],
      for (final entry in logs)
        [
          entry.createdAt?.toIso8601String() ?? '',
          entry.actor,
          entry.action,
          entry.summary,
        ],
    ];
    final csv = rows.map((row) => row.map(cell).join(',')).join('\n');
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;
    setState(
      () => _notice = 'Log CSV copied to the clipboard (${logs.length} rows).',
    );
  }

  Future<void> _decide(JoinRequest request, String decision) async {
    setState(() {
      _busyId = request.id;
      _actionError = null;
      _notice = null;
    });
    try {
      await ref
          .read(gymJoinRequestActionsProvider)
          .decide(widget.slug, request.id, decision);
      if (!mounted) return;
      setState(() => _notice = 'Join request $decision.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _actionError =
          gymManageErrorMessage(error, fallback: 'Could not update that request.'));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _reply(GymReview review, String text) async {
    setState(() {
      _busyId = review.id;
      _actionError = null;
      _notice = null;
    });
    try {
      await ref
          .read(gymReviewReplyActionsProvider)
          .reply(widget.slug, review.id, text);
      if (!mounted) return;
      setState(() => _notice = 'Reply posted.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _actionError =
          gymManageErrorMessage(error, fallback: 'Could not post that reply.'));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _openInvite() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _InviteSheet(slug: widget.slug),
    );
    if (mounted) ref.invalidate(gymManageInvitesProvider(widget.slug));
  }

  Future<void> _openAddTeamMember() async {
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _AddTeamMemberSheet(slug: widget.slug),
    );
    if (!mounted || message == null) return;
    setState(() => _notice = message);
  }

}

class _PanelEmpty extends StatelessWidget {
  final String message;

  const _PanelEmpty(this.message);

  @override
  Widget build(BuildContext context) {
    return RoleCard(
      padding: const EdgeInsets.all(24),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// One label/value tile in the revenue summary.
class _ManageStat extends StatelessWidget {
  final String label;
  final String value;

  const _ManageStat(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 160,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: BuddyColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: buddyGreenText(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// One wallet ledger line: direction arrow, quantity + artifact, source, date.
class _LedgerRow extends StatelessWidget {
  final Map<String, dynamic> entry;

  const _LedgerRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final incoming = '${entry['direction']}' == 'in';
    return RoleCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        leading: Icon(
          incoming ? Icons.south_west : Icons.north_east,
          size: 16,
          color: incoming ? BuddyColors.green : BuddyColors.red,
        ),
        title: Text(
          '${entry['quantity'] ?? 0} ${entry['artifact_type'] ?? ''} · ${entry['kind'] ?? ''}',
          style: const TextStyle(fontSize: 12),
        ),
        subtitle: Text(
          _moment('${entry['created_at'] ?? ''}'),
          style: const TextStyle(fontSize: 10),
        ),
      ),
    );
  }
}

class _MemberCard extends ConsumerWidget {
  final GymMembership membership;
  final String slug;

  /// Whether the viewer may act on this member at all.
  final bool canManage;

  const _MemberCard(
      {required this.membership, required this.slug, required this.canManage});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _MemberCardBody(
      membership: membership,
      canManage: canManage,
      onRemove: canManage ? () => _remove(context, ref) : null,
      onChangeRole: canManage ? () => _changeRole(context, ref) : null,
    );
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: Text('Remove member',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        content: Text(
          'They lose access to this gym immediately and are notified.',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Cancel',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          TextButton(
            key: const Key('manage-remove-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove', style: TextStyle(color: BuddyColors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    await ref.read(gymRepositoryProvider).removeMember(slug, membership.memberId);
    ref.invalidate(gymManageMembersProvider(slug));
  }

  Future<void> _changeRole(BuildContext context, WidgetRef ref) async {
    final role = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text('Change role',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                      fontSize: 15)),
            ),
            for (final option in const ['member', 'trainer', 'moderator'])
              ListTile(
                key: Key('manage-role-$option'),
                title: Text(option.replaceAll('_', ' '),
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                onTap: () => Navigator.of(sheetContext).pop(option),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (role == null || !context.mounted) return;

    await ref
        .read(gymRepositoryProvider)
        .manageMember(slug, membership.memberId, {'role': role});
    ref.invalidate(gymManageMembersProvider(slug));
  }
}

class _MemberCardBody extends StatelessWidget {
  final GymMembership membership;
  final bool canManage;
  final VoidCallback? onRemove;
  final VoidCallback? onChangeRole;

  const _MemberCardBody(
      {required this.membership,
      required this.canManage,
      this.onRemove,
      this.onChangeRole});

  @override
  Widget build(BuildContext context) {
    final member = membership.memberData;
    return RoleCard(
      padding: const EdgeInsets.all(12),
      onTap: () => context.push('/${member.username}'),
      child: Row(
        children: [
          Avatar(
            src: member.avatarUrl,
            alt: member.displayName,
            size: AvatarSize.sm,
            verificationStatus: member.verificationStatus,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.displayName.isEmpty ? member.username : member.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600),
                ),
                Text(
                  '@${member.username}',
                  style: TextStyle(
                      fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          BuddyBadge(
            label: membership.role.replaceAll('_', ' '),
            color: _roleColor(context, membership.role),
          ),
          if (canManage)
            PopupMenuButton<String>(
              key: Key('manage-member-menu-${membership.memberId}'),
              color: Theme.of(context).colorScheme.surface,
              icon: Icon(Icons.more_horiz,
                  color: Theme.of(context).colorScheme.onSurfaceVariant, size: 18),
              onSelected: (action) {
                if (action == 'remove') onRemove?.call();
                if (action == 'change_role') onChangeRole?.call();
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                    value: 'change_role',
                    child: Text('Change role',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurface))),
                const PopupMenuItem(
                    value: 'remove',
                    child:
                        Text('Remove', style: TextStyle(color: BuddyColors.red))),
              ],
            ),
        ],
      ),
    );
  }
}

/// One figure with the window it covers spelled out on the tile itself.
class _MetricTile extends StatelessWidget {
  final String label;
  final String value;

  const _MetricTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return RoleCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _JoinRequestCard extends StatelessWidget {
  final JoinRequest request;
  final bool busy;
  final bool enabled;
  final ValueChanged<String> onDecide;

  const _JoinRequestCard({
    required this.request,
    required this.busy,
    required this.enabled,
    required this.onDecide,
  });

  @override
  Widget build(BuildContext context) {
    final requester = request.requesterData;
    return RoleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(
                src: requester.avatarUrl,
                alt: requester.displayName,
                size: AvatarSize.sm,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      requester.displayName.isEmpty
                          ? requester.username
                          : requester.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '@${requester.username} · ${_day(request.createdAt)}',
                      style: TextStyle(
                          fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (request.message.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              request.message,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
          if (enabled) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                ElevatedButton(
                  onPressed: busy ? null : () => onDecide('approved'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    textStyle:
                        const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  child: const Text('Approve'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: busy ? null : () => onDecide('rejected'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    foregroundColor: BuddyColors.red,
                    side: const BorderSide(color: BuddyColors.red),
                    textStyle:
                        const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  child: const Text('Reject'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  final GymSchedulePost post;

  const _ScheduleCard({required this.post});

  @override
  Widget build(BuildContext context) {
    return RoleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(
                src: post.authorData.avatarUrl,
                alt: post.authorData.displayName,
                size: AvatarSize.sm,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  post.authorData.displayName.isEmpty
                      ? post.authorData.username
                      : post.authorData.displayName,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              if (post.activityType.isNotEmpty)
                BuddyBadge(
                  label: post.activityType.replaceAll('_', ' '),
                  color: BuddyColors.gold,
                ),
            ],
          ),
          if (post.title.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              post.title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
          if (post.content.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              post.content,
              style: const TextStyle(fontSize: 13, height: 1.45),
            ),
          ],
          if (post.startTime != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.access_time,
                    size: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _moment(post.startTime!),
                    style: TextStyle(
                        fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ),
                if (post.locationMode.isNotEmpty)
                  BuddyBadge(
                    label: post.locationMode.replaceAll('_', ' '),
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ReviewCard extends StatefulWidget {
  final GymReview review;
  final bool canReply;
  final ValueChanged<String> onReply;

  const _ReviewCard({
    required this.review,
    required this.canReply,
    required this.onReply,
  });

  @override
  State<_ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends State<_ReviewCard> {
  final _controller = TextEditingController();
  bool _replying = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final review = widget.review;
    final reviewer = review.reviewerData;

    return RoleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(
                src: reviewer.avatarUrl,
                alt: reviewer.displayName,
                size: AvatarSize.sm,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reviewer.displayName.isEmpty
                          ? reviewer.username
                          : reviewer.displayName,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    Row(
                      children: [
                        Text(
                          '@${reviewer.username}',
                          style: TextStyle(
                              fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                        if (review.rating > 0) ...[
                          Text(' · ',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
                          Row(
                            children: [
                              for (var i = 0; i < review.rating; i++)
                                const Icon(Icons.star,
                                    size: 10, color: BuddyColors.gold),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (review.comment.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(review.comment,
                style: const TextStyle(fontSize: 13, height: 1.45)),
          ],
          if (review.replyText.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(10),
                border: Border(
                    left: BorderSide(color: buddyGreenText(context), width: 2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${review.repliedByData?.displayName ?? 'Gym admin'} replied',
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    review.replyText,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (widget.canReply && !_replying)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() => _replying = true),
                icon: const Icon(Icons.chat_bubble_outline, size: 14),
                label: const Text('Reply', style: TextStyle(fontSize: 12)),
              ),
            ),
          if (_replying) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              maxLines: 3,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                hintText: 'Write your response…',
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => setState(() {
                    _replying = false;
                    _controller.clear();
                  }),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _controller.text.trim().isEmpty
                      ? null
                      : () => widget.onReply(_controller.text),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    textStyle:
                        const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  child: const Text('Post reply'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InviteSheet extends ConsumerStatefulWidget {
  final String slug;

  const _InviteSheet({required this.slug});

  @override
  ConsumerState<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<_InviteSheet> {
  final _controller = TextEditingController();
  final _selected = <String>{};
  List<Map<String, dynamic>> _results = const [];
  List<Map<String, dynamic>> _sendResults = const [];
  bool _searching = false;
  bool _sending = false;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final query = value.trim();
    setState(() {});
    if (query.length < 2 || query.contains('@')) {
      setState(() => _results = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(query));
  }

  Future<void> _search(String query) async {
    setState(() => _searching = true);
    try {
      final raw = await ref
          .read(profileRepositoryProvider)
          .searchProfiles(query, null, 1);
      final data = raw['data'];
      final rows = <Map<String, dynamic>>[];
      if (data is List) {
        for (final row in data.whereType<Map>()) {
          final map = Map<String, dynamic>.from(row);
          final profile = map['profile'] is Map
              ? Map<String, dynamic>.from(map['profile'] as Map)
              : map;
          final username = '${profile['username'] ?? ''}'.trim();
          if (username.isEmpty) continue;
          rows.add({
            'username': username,
            'display_name': '${profile['display_name'] ?? username}',
            'avatar_url': '${profile['avatar_url'] ?? ''}',
          });
          if (rows.length == 6) break;
        }
      }
      if (mounted) setState(() => _results = rows);
    } catch (_) {
      if (mounted) setState(() => _results = const []);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _add(String target) {
    final value = target.trim();
    if (value.isEmpty) return;
    setState(() {
      _selected.add(value);
      _controller.clear();
      _results = const [];
      _sendResults = const [];
    });
  }

  Future<void> _send() async {
    if (_selected.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _sendResults = const [];
    });
    try {
      final results = await ref
          .read(gymInviteActionsProvider)
          .send(widget.slug, _selected.toList());
      if (!mounted) return;
      setState(() {
        _sendResults = results;
        _selected.clear();
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            gymManageErrorMessage(
              error,
              fallback: 'Could not send those invites.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  static Color _statusColor(String status, ColorScheme cs) => switch (status) {
        'accepted' || 'sent' => BuddyColors.green,
        'declined' => BuddyColors.red,
        _ => cs.onSurfaceVariant,
      };

  static IconData _statusIcon(String status) => switch (status) {
        'accepted' => Icons.check_circle_outline,
        'declined' => Icons.cancel_outlined,
        'sent' => Icons.send_outlined,
        _ => Icons.schedule,
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final invitesAsync = ref.watch(gymManageInvitesProvider(widget.slug));
    final query = _controller.text.trim();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Invite members',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text(
            'Search usernames to invite several people, or paste emails.',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            onChanged: _onQueryChanged,
            onSubmitted: _add,
            style: const TextStyle(fontSize: 15),
            decoration: InputDecoration(
              labelText: 'Username or email',
              hintText: 'karen or karen@example.com',
              suffixIcon: _searching
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : IconButton(
                      icon: const Icon(Icons.add, size: 18),
                      onPressed: query.isEmpty ? null : () => _add(query),
                    ),
            ),
          ),
          if (_results.isNotEmpty) ...[
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 180),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final row in _results)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Avatar(
                        src: '${row['avatar_url']}'.isEmpty
                            ? null
                            : '${row['avatar_url']}',
                        alt: '${row['display_name']}',
                        size: AvatarSize.sm,
                      ),
                      title: Text(
                        '${row['display_name']}',
                        style: const TextStyle(fontSize: 13),
                      ),
                      subtitle: Text(
                        '@${row['username']}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: const Icon(Icons.add, size: 16),
                      onTap: () => _add('${row['username']}'),
                    ),
                ],
              ),
            ),
          ],
          if (_selected.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final target in _selected)
                  InputChip(
                    label: Text(target, style: const TextStyle(fontSize: 11)),
                    onDeleted: () => setState(() => _selected.remove(target)),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _selected.isEmpty || _sending ? null : _send,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: _sending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          'Send ${_selected.length} invite${_selected.length == 1 ? '' : 's'}',
                        ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
          if (_sendResults.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final result in _sendResults)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Icon(
                      _statusIcon('${result['status']}'),
                      size: 14,
                      color: _statusColor('${result['status']}', cs),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${result['target']} · ${result['message'] ?? result['status']}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 16),
          Text(
            'Sent invites',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          invitesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(8),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
            error: (_, _) => Text(
              'Could not load sent invites.',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
            data: (invites) => invites.isEmpty
                ? Text(
                    'No invites sent yet.',
                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                  )
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 150),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final invite in invites.take(20))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              _statusIcon(invite.status),
                              size: 16,
                              color: _statusColor(invite.status, cs),
                            ),
                            title: Text(
                              invite.target,
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Text(
                              invite.status,
                              style: TextStyle(
                                fontSize: 10,
                                color: _statusColor(invite.status, cs),
                              ),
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
}

/// Search a user and give them a team role at this gym. Owner/co-owner only
/// (the backend enforces it too).
class _AddTeamMemberSheet extends ConsumerStatefulWidget {
  final String slug;

  const _AddTeamMemberSheet({required this.slug});

  @override
  ConsumerState<_AddTeamMemberSheet> createState() =>
      _AddTeamMemberSheetState();
}

class _AddTeamMemberSheetState extends ConsumerState<_AddTeamMemberSheet> {
  final _controller = TextEditingController();
  List<Map<String, dynamic>> _results = const [];
  String? _selected;
  String _role = 'trainer';
  bool _searching = false;
  bool _saving = false;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final query = value.trim();
    setState(() {});
    if (query.length < 2) {
      setState(() => _results = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(query));
  }

  Future<void> _search(String query) async {
    setState(() => _searching = true);
    try {
      final raw = await ref
          .read(profileRepositoryProvider)
          .searchProfiles(query, null, 1);
      final data = raw['data'];
      final rows = <Map<String, dynamic>>[];
      if (data is List) {
        for (final row in data.whereType<Map>()) {
          final map = Map<String, dynamic>.from(row);
          final profile = map['profile'] is Map
              ? Map<String, dynamic>.from(map['profile'] as Map)
              : map;
          final username = '${profile['username'] ?? ''}'.trim();
          if (username.isEmpty) continue;
          rows.add({
            'username': username,
            'display_name': '${profile['display_name'] ?? username}',
          });
          if (rows.length == 6) break;
        }
      }
      if (mounted) setState(() => _results = rows);
    } catch (_) {
      if (mounted) setState(() => _results = const []);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _submit() async {
    final username = _selected;
    if (username == null || _saving) return;
    setState(() => _saving = true);
    try {
      final raw = await ref.read(gymRepositoryProvider).addTeamMember(
            widget.slug,
            {'username': username, 'role': _role},
          );
      ref.invalidate(gymManageMembersProvider(widget.slug));
      if (!mounted) return;
      Navigator.pop(
        context,
        raw['message']?.toString() ?? '$username → $_role.',
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            gymManageErrorMessage(
              error,
              fallback: 'Could not add that member.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Add to team',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text(
            'Search the person, then pick the role they get at this gym.',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            onChanged: _onQueryChanged,
            decoration: InputDecoration(
              labelText: 'Username',
              suffixIcon: _searching
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : null,
            ),
          ),
          if (_results.isNotEmpty) ...[
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 160),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final row in _results)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${row['display_name']}',
                        style: const TextStyle(fontSize: 13),
                      ),
                      subtitle: Text(
                        '@${row['username']}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: _selected == row['username']
                          ? Icon(
                              Icons.check,
                              size: 16,
                              color: buddyGreenText(context),
                            )
                          : null,
                      onTap: () => setState(() {
                        _selected = '${row['username']}';
                        _results = const [];
                        _controller.text = _selected!;
                      }),
                    ),
                ],
              ),
            ),
          ],
          if (_selected != null) ...[
            const SizedBox(height: 10),
            InputChip(
              label: Text(_selected!),
              onDeleted: () => setState(() {
                _selected = null;
                _controller.clear();
              }),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final (role, label) in const [
                ('trainer', 'Trainer'),
                ('moderator', 'Moderator'),
              ])
                ChoiceChip(
                  label: Text(label, style: const TextStyle(fontSize: 11)),
                  selected: _role == role,
                  onSelected: (_) => setState(() => _role = role),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _selected == null || _saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          'Add as ${_role == 'trainer' ? 'trainer' : 'moderator'}',
                        ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Color _roleColor(BuildContext context, String role) {
  switch (role) {
    case 'owner':
      return BuddyColors.gold;
    case 'co_owner':
      return BuddyColors.green;
    case 'trainer':
      return Theme.of(context).colorScheme.onSurfaceVariant;
    case 'moderator':
      return Theme.of(context).colorScheme.onSurfaceVariant;
    default:
      return Theme.of(context).colorScheme.onSurfaceVariant;
  }
}

String _day(String iso) {
  final parsed = DateTime.tryParse(iso);
  return parsed == null ? '' : DateFormat.yMMMd().format(parsed);
}

String _moment(String iso) {
  final parsed = DateTime.tryParse(iso);
  return parsed == null ? iso : DateFormat.MMMd().add_jm().format(parsed);
}


int _roleRank(String role) {
  switch (role) {
    case 'owner':
      return 0;
    case 'co_owner':
      return 1;
    case 'moderator':
      return 2;
    case 'trainer':
      return 3;
    default:
      return 4;
  }
}

String _roleLabel(String role) {
  switch (role) {
    case 'owner':
      return 'Owners';
    case 'co_owner':
      return 'Co-owners';
    case 'moderator':
      return 'Moderators';
    case 'trainer':
      return 'Trainers';
    default:
      return role.replaceAll('_', ' ');
  }
}

/// Headcount tile for the staff roster — one per privileged role.
class _TeamCountTile extends StatelessWidget {
  final String label;
  final int count;

  const _TeamCountTile({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    return RoleCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Text('$count',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label.toUpperCase(),
              style: TextStyle(
                  fontSize: 9,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  letterSpacing: 0.5)),
        ],
      ),
    );
  }
}

/// One staff row with the same promotion grammar as the members tab:
/// trainer ↔ moderator toggle, demote to member, and remove.
class _TeamMemberCard extends ConsumerWidget {
  final GymMembership membership;
  final String slug;

  const _TeamMemberCard({required this.membership, required this.slug});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = membership.memberData;
    final gymAsync = ref.watch(gymDetailProvider(slug));
    final viewerRole = gymAsync.value?.membershipRole;
    final canManage = viewerRole == 'owner' || viewerRole == 'co_owner';
    final editable = canManage && !const {'owner', 'co_owner'}.contains(membership.role);

    Future<void> changeRole(String role) async {
      await ref
          .read(gymRepositoryProvider)
          .manageMember(slug, membership.memberId, {'role': role});
      ref.invalidate(gymManageMembersProvider(slug));
    }

    Future<void> remove() async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surface,
          title: Text('Remove from the gym?',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
          content: Text(
            '${member.displayName.isEmpty ? member.username : member.displayName} loses access to this gym immediately.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text('Keep', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Remove', style: TextStyle(color: BuddyColors.red)),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      await ref.read(gymRepositoryProvider).removeMember(slug, membership.memberId);
      ref.invalidate(gymManageMembersProvider(slug));
    }

    return RoleCard(
      child: Row(
        children: [
          Avatar(
            src: member.avatarUrl,
            alt: member.displayName,
            size: AvatarSize.sm,
            verificationStatus: member.verificationStatus,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.displayName.isEmpty ? member.username : member.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                Text('@${member.username}',
                    style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          BuddyBadge(label: membership.role.replaceAll('_', ' '), color: _roleColor(context, membership.role)),
          if (editable) ...[
            _TeamActionPill(
              key: Key('team-demote-${membership.memberId}'),
              icon: Icons.remove_circle_outline,
              label: 'Demote',
              tint: BuddyColors.gold,
              onPressed: () => changeRole('member'),
            ),
            _TeamActionPill(
              key: Key('team-toggle-${membership.memberId}'),
              icon: Icons.swap_horiz,
              label: 'Toggle',
              onPressed: () => changeRole(membership.role == 'trainer' ? 'moderator' : 'trainer'),
            ),
            _TeamActionPill(
              key: Key('team-remove-${membership.memberId}'),
              icon: Icons.close,
              label: 'Remove',
              tint: BuddyColors.red,
              onPressed: remove,
            ),
          ],
        ],
      ),
    );
  }
}

/// One audit-trail row — expands to the before/after state delta.
class _ActionLogTile extends StatefulWidget {
  final GymActionLogEntry entry;

  const _ActionLogTile({required this.entry});

  @override
  State<_ActionLogTile> createState() => _ActionLogTileState();
}

class _ActionLogTileState extends State<_ActionLogTile> {
  bool _open = false;

  IconData get _icon {
    final action = widget.entry.action;
    if (action.startsWith('gym.venue')) return Icons.place_outlined;
    if (action.startsWith('gym.coach')) return LucideIcons.dumbbell;
    if (action.startsWith('gym.member')) return Icons.manage_accounts_outlined;
    if (action.startsWith('gym.announce')) return Icons.campaign_outlined;
    if (action.startsWith('gym.events')) return Icons.event_outlined;
    if (action.startsWith('gym.shops')) return Icons.storefront_outlined;
    if (action.startsWith('gym.tier')) return Icons.workspace_premium_outlined;
    if (action.startsWith('gym.registration')) return Icons.description_outlined;
    if (action.startsWith('gym.update')) return Icons.edit_outlined;
    return Icons.receipt_long_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final hasDelta = entry.before != null || entry.after != null;
    return RoleCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: hasDelta ? () => setState(() => _open = !_open) : null,
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: buddyGreenText(context).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(_icon, size: 16, color: buddyGreenText(context)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.action.replaceAll('.', ' · ').toUpperCase(),
                        style: TextStyle(
                            fontSize: 9,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                            letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 2),
                      Text(entry.summary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 2),
                      Text('@${entry.actor}${entry.createdAt != null ? ' · ${_moment(entry.createdAt!.toIso8601String())}' : ''}',
                          style: TextStyle(
                              fontSize: 10, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                if (hasDelta)
                  Icon(_open ? Icons.expand_less : Icons.expand_more,
                      size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ],
            ),
          ),
          if (_open && hasDelta) ...[
            const SizedBox(height: 8),
            _DeltaTable(before: entry.before, after: entry.after),
          ],
        ],
      ),
    );
  }
}

/// Small horizontally-stretched action pill for team rows. Cicular icon-only
/// buttons had to go; these keep the affordance stretched like the organiser
/// activator, with the label spelled out.
class _TeamActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? tint;
  final VoidCallback onPressed;

  const _TeamActionPill({
    super.key,
    required this.icon,
    required this.label,
    this.tint,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final color = tint ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 12, color: color),
        label: Text(label, style: TextStyle(fontSize: 10, color: color)),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color.withValues(alpha: 0.4)),
          backgroundColor: color.withValues(alpha: 0.06),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          minimumSize: const Size(0, 26),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: const StadiumBorder(),
        ),
      ),
    );
  }
}

/// Before/after table for one state delta. Never renders message/content fields.
class _DeltaTable extends StatelessWidget {
  final Map<String, dynamic>? before;
  final Map<String, dynamic>? after;

  const _DeltaTable({this.before, this.after});

  @override
  Widget build(BuildContext context) {
    final keys = <String>{
      ...?before?.keys,
      ...?after?.keys,
    }.toList()
      ..sort();
    Widget cell(dynamic value) =>
        Text(value == null ? '—' : '$value', maxLines: 3, overflow: TextOverflow.ellipsis);
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Table(
        border: TableBorder(
          horizontalInside: BorderSide(color: Theme.of(context).colorScheme.outlineVariant, width: 0.5),
        ),
        columnWidths: const {
          0: FlexColumnWidth(0.9),
          1: FlexColumnWidth(2),
          2: FlexColumnWidth(2),
        },
        children: [
          TableRow(
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest),
            children: [
              Padding(padding: const EdgeInsets.all(6), child: Text('Field', style: TextStyle(fontSize: 9, color: Theme.of(context).colorScheme.onSurfaceVariant))),
              Padding(padding: const EdgeInsets.all(6), child: Text('Before', style: TextStyle(fontSize: 9, color: Theme.of(context).colorScheme.onSurfaceVariant))),
              Padding(padding: const EdgeInsets.all(6), child: Text('After', style: TextStyle(fontSize: 9, color: Theme.of(context).colorScheme.onSurfaceVariant))),
            ],
          ),
          for (final key in keys)
            TableRow(
              children: [
                Padding(
                    padding: const EdgeInsets.all(6),
                    child: Text(key,
                        style: TextStyle(
                            fontSize: 9,
                            fontFamily: 'monospace',
                            color: Theme.of(context).colorScheme.onSurfaceVariant))),
                Padding(padding: const EdgeInsets.all(6), child: cell(before?[key])),
                Padding(padding: const EdgeInsets.all(6), child: cell(after?[key])),
              ],
            ),
        ],
      ),
    );
  }
}
