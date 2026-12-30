import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/api/api_error.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../data/models/live.dart';
import '../providers/live_provider.dart';
import '../widgets/instant_live_sheet.dart';
import '../widgets/live_card.dart';
import '../widgets/live_card_preview.dart';
import '../widgets/live_prejoin_sheet.dart';
import '../../../shared/widgets/page_loader.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/navigation/main_header.dart';

class LiveBrowserScreen extends ConsumerStatefulWidget {
  final String? initialCategory;

  const LiveBrowserScreen({super.key, this.initialCategory});

  @override
  ConsumerState<LiveBrowserScreen> createState() => _LiveBrowserScreenState();
}

class _LiveBrowserScreenState extends ConsumerState<LiveBrowserScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    Future.microtask(
      () => ref
          .read(liveBrowserProvider.notifier)
          .browse(category: widget.initialCategory),
    );
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(liveBrowserProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveBrowserProvider);
    final notifier = ref.read(liveBrowserProvider.notifier);

    return Scaffold(
      appBar: MainAppBar(
        title: 'Lives',
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.video),
            onPressed: () => showInstantLiveSheet(context),
            tooltip: 'Go live instantly',
          ),
          IconButton(
            icon: const Icon(LucideIcons.shuffle),
            onPressed: () => context.push('/lives/random-drop'),
            tooltip: 'Random Drop',
          ),
        ],
      ),
      body: Column(
        children: [
          _buildInstantCard(context),
          _buildTabBar(state, notifier),
          if (state.activeTab == 'replays')
            _buildReplayScopeSwitcher(state, notifier),
          _buildCategoryChips(state, notifier),
          Expanded(child: _buildBody(state)),
        ],
      ),
    );
  }

  Widget _buildInstantCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: Material(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => showInstantLiveSheet(context),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(LucideIcons.video, color: cs.onPrimary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Go live instantly',
                        style: TextStyle(
                          color: cs.onSurface,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'No title needed — camera, mic and you are on.',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(LucideIcons.chevronRight, color: cs.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReplayScopeSwitcher(
    LiveBrowserState state,
    LiveBrowserNotifier notifier,
  ) {
    if (state.activeTab != 'replays') return const SizedBox.shrink();
    final scope = state.replayScope;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          _replayScopeChip(
            'All',
            null,
            scope != 'mine',
            () => notifier.setReplayScope(null),
          ),
          _replayScopeChip(
            'My Replays',
            'mine',
            scope == 'mine',
            () => notifier.setReplayScope('mine'),
          ),
        ],
      ),
    );
  }

  Widget _replayScopeChip(
    String label,
    String? value,
    bool isActive,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isActive
                ? Theme.of(context).colorScheme.primary
                : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isActive
                  ? Theme.of(context).colorScheme.onPrimary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChips(
    LiveBrowserState state,
    LiveBrowserNotifier notifier,
  ) {
    final categories =
        ref.watch(liveCategoriesProvider).value ?? fallbackLiveCategories();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: LiveCategoryChips(
        categories: categories,
        selected: state.category,
        onSelected: notifier.setCategory,
      ),
    );
  }

  Widget _buildTabBar(LiveBrowserState state, LiveBrowserNotifier notifier) {
    const tabs = <({String key, String label, IconData icon})>[
      (key: 'live', label: 'Live Now', icon: LucideIcons.radio),
      (key: 'scheduled', label: 'Upcoming', icon: LucideIcons.calendar),
      (key: 'replays', label: 'Replays', icon: LucideIcons.play),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: List.generate(tabs.length, (i) {
          final isActive = state.activeTab == tabs[i].key;
          return Expanded(
            child: GestureDetector(
              onTap: () => notifier.setTab(tabs[i].key),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: isActive
                          ? Theme.of(context).colorScheme.primary
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      tabs[i].icon,
                      size: 14,
                      color: isActive
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      tabs[i].label,
                      style: TextStyle(
                        color: isActive
                            ? Theme.of(context).colorScheme.onSurface
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: isActive
                            ? FontWeight.w600
                            : FontWeight.normal,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildBody(LiveBrowserState state) {
    if (state.isLoading && state.lives.isEmpty) return const PageLoader();
    // Full-screen error only when there is nothing to show; with a loaded
    // list the error surfaces as a banner above it instead.
    if (state.error != null && state.lives.isEmpty) {
      return ErrorView(
        message: state.error!,
        onRetry: () => ref.read(liveBrowserProvider.notifier).browse(),
      );
    }
    if (state.lives.isEmpty) {
      final emptyText = switch (state.activeTab) {
        'live' => 'No live sessions right now',
        'scheduled' => 'No upcoming lives',
        'replays' =>
          state.replayScope == 'mine'
              ? 'No replays saved by you yet'
              : 'No replays yet',
        _ => 'No replays yet',
      };
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.videocam_off,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              emptyText,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              state.activeTab == 'live'
                  ? 'Be the first to start a Buddy Live!'
                  : state.activeTab == 'scheduled'
                  ? 'Schedule a live session for your community.'
                  : 'End a live with "Save Replay" to create one.',
              style: TextStyle(
                color: Theme.of(
                  context,
                ).colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        if (state.error != null) _buildErrorBanner(state),
        Expanded(
          child: RefreshIndicator(
            color: Theme.of(context).colorScheme.primary,
            onRefresh: () => ref.read(liveBrowserProvider.notifier).browse(),
            child: ListView.builder(
              controller: _scrollController,
              itemCount: state.lives.length + (state.cursor != null ? 1 : 0),
              itemBuilder: (ctx, i) {
                if (i == state.lives.length) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final live = state.lives[i];
                if (isReplayProcessing(live)) {
                  // Tap stays disabled only while the replay processes; the
                  // notifier polls the detail endpoint meanwhile.
                  return _hostCard(live, onTap: null);
                }
                if (live.status == 'ended') {
                  // Ready replay: straight to the room/replay player.
                  return _hostCard(
                    live,
                    onTap: () => ctx.push('/lives/${live.id}'),
                  );
                }
                // Live / scheduled: pre-join sheet first.
                return _hostCard(
                  live,
                  onTap: () {
                    final auth = ref.read(authProvider);
                    final myId = auth.profile?.userId ?? auth.user?.id ?? '';
                    showLivePreJoinSheet(
                      ctx,
                      live,
                      onRsvp: _handleRsvp,
                      isHost: myId.isNotEmpty && myId == live.host.userId,
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorBanner(LiveBrowserState state) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.circleAlert, size: 16, color: cs.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              state.error!,
              style: TextStyle(color: cs.onErrorContainer, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: () => ref.read(liveBrowserProvider.notifier).browse(),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  bool _isMine(BuddyLive live) {
    final auth = ref.read(authProvider);
    final myId = auth.user?.id ?? auth.profile?.userId ?? '';
    return myId.isNotEmpty && live.host.userId == myId;
  }

  /// A live card with host long-press wiring when the viewer hosts it.
  Widget _hostCard(BuddyLive live, {required VoidCallback? onTap}) {
    final mine = _isMine(live) && live.status == 'live';
    return LiveCard(
      live: live,
      onTap: onTap,
      onRsvp: _handleRsvp,
      isHost: mine,
      onEndWithReplay: mine ? () => _confirmEndLive(live, saveReplay: true) : null,
      onEndWithoutReplay:
          mine ? () => _confirmEndLive(live, saveReplay: false) : null,
      onShareLive: mine ? () => _shareLive(live) : null,
      onCopyLiveLink: mine ? () => _copyLiveLink(live) : null,
      fetchPreview: (liveId) async {
        final repository = ref.read(liveRepositoryProvider);
        final response = await repository.getLivePreview(liveId);
        return parsePreviewCredentials(response);
      },
    );
  }

  Future<void> _confirmEndLive(
    BuddyLive live, {
    required bool saveReplay,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(saveReplay ? 'End live with replay?' : 'End live without replay?'),
        content: Text(
          saveReplay
              ? 'Your live ends now and the replay is saved.'
              : 'Your live ends now and no replay is saved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(saveReplay ? 'End with replay' : 'End without replay'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(liveRepositoryProvider).endLive(live.id, {
        'save_replay': saveReplay,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saveReplay ? 'Live ended — replay saved' : 'Live ended',
          ),
        ),
      );
      ref.read(liveBrowserProvider.notifier).browse();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(apiErrorMessage(e, fallback: 'Could not end this live.')),
        ),
      );
    }
  }

  void _shareLive(BuddyLive live) {
    SharePlus.instance.share(
      ShareParams(
        text: 'Watch "${live.title}" live on BuddyUp: /lives/${live.id}',
      ),
    );
  }

  Future<void> _copyLiveLink(BuddyLive live) async {
    await Clipboard.setData(ClipboardData(text: '/lives/${live.id}'));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Link copied')));
  }

  Future<void> _handleRsvp(String liveId) async {
    final repo = ref.read(liveRepositoryProvider);
    try {
      await repo.rsvp(liveId);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('RSVP confirmed!')));
      ref.read(liveBrowserProvider.notifier).browse();
    } on DioException catch (e) {
      final message = apiErrorMessage(e, fallback: 'Failed to RSVP.');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Failed to RSVP.')));
    }
  }
}

/// Category filter row. Colors come ONLY from [ColorScheme] tokens so the
/// chips stay legible in light and dark themes: selected = primary/
/// onPrimary, unselected = surfaceContainerHighest with an outlineVariant
/// border and onSurfaceVariant text.
class LiveCategoryChips extends StatelessWidget {
  final List<LiveCategory> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;

  const LiveCategoryChips({
    super.key,
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        _chip(context, cs, 'All', null, selected == null),
        for (final c in categories)
          _chip(
            context,
            cs,
            c.label.isNotEmpty ? c.label : liveCategoryLabel(c.value),
            c.value,
            selected == c.value,
          ),
      ],
    );
  }

  Widget _chip(
    BuildContext context,
    ColorScheme cs,
    String label,
    String? value,
    bool isActive,
  ) {
    final display = label.isEmpty
        ? label
        : label[0].toUpperCase() + label.substring(1);
    return ChoiceChip(
      label: Text(
        display,
        style: TextStyle(
          fontSize: 12,
          color: isActive ? cs.onPrimary : cs.onSurfaceVariant,
          fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      selected: isActive,
      onSelected: (_) => onSelected(value),
      selectedColor: cs.primary,
      backgroundColor: cs.surfaceContainerHighest,
      side: BorderSide(color: isActive ? cs.primary : cs.outlineVariant),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}
