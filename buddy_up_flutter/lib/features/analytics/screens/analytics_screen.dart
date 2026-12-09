import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/page_loader.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/button.dart';
import '../providers/analytics_provider.dart';
import 'overview_tab.dart';
import 'workouts_tab.dart';
import 'activity_tab.dart';
import 'body_tab.dart';
import 'report_tab.dart';
import 'countdowns_tab.dart';
import 'gps_tracker_screen.dart';
import '../widgets/activity_queue_banner.dart';
import '../../../shared/navigation/main_header.dart';

const List<({String key, String label})> _periods = [
  (key: 'week', label: 'Week'),
  (key: 'month', label: 'Month'),
  (key: 'quarter', label: 'Quarter'),
  (key: 'half', label: 'Half'),
  (key: 'year', label: 'Year'),
  (key: 'all', label: 'All'),
];

const List<({String key, String label, IconData icon})> _tabs = [
  (key: 'overview', label: 'Overview', icon: LucideIcons.layoutDashboard),
  (key: 'activity', label: 'Activity', icon: LucideIcons.activity),
  (key: 'workouts', label: 'Workouts', icon: LucideIcons.dumbbell),
  (key: 'countdowns', label: 'Countdowns', icon: LucideIcons.timer),
  (key: 'body', label: 'Body', icon: LucideIcons.weight),
  (key: 'report', label: 'Report', icon: LucideIcons.barChart3),
];

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    Future.microtask(() => ref.read(analyticsSummaryProvider.notifier).load());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Widget _periodControl(BuildContext context, String period) {
    final selected = _periods.any((p) => p.key == period) ? period : 'all';
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: SegmentedButton<String>(
        segments: [
          for (final p in _periods)
            ButtonSegment<String>(value: p.key, label: Text(p.label)),
        ],
        selected: {selected},
        showSelectedIcon: false,
        onSelectionChanged: (value) =>
            ref.read(analyticsSummaryProvider.notifier).setPeriod(value.first),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(analyticsSummaryProvider);
    final period = ref.watch(analyticsPeriodProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: MainAppBar(
        title: 'Analytics',
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: BuddyColors.green,
          labelColor: BuddyColors.green,
          unselectedLabelColor: Theme.of(
            context,
          ).colorScheme.onSurface.withValues(alpha: 0.55),
          labelStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          tabs: [
            for (final t in _tabs)
              Tab(
                height: 48,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(t.icon, size: 16),
                    const SizedBox(width: 6),
                    Text(t.label),
                  ],
                ),
              ),
          ],
        ),
      ),
      body: Column(
        children: [
          _periodControl(context, period),
          Expanded(
            child: state.isLoading
                ? const PageLoader()
                : state.error != null && state.summary == null
                ? Column(
                    children: [
                      Expanded(
                        child: ErrorView(
                          message: state.error!,
                          onRetry: () => ref
                              .read(analyticsSummaryProvider.notifier)
                              .refresh(),
                        ),
                      ),
                      // Tracking is on-device and works without the API, so a failed
                      // summary must not take the feature away. Queued sessions
                      // upload automatically once the connection returns.
                      const Padding(
                        padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
                        child: ActivityQueueBanner(),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                        child: BuddyButton(
                          label: 'Track an activity offline',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<bool>(
                              builder: (_) => const GpsTrackerScreen(),
                            ),
                          ),
                          size: BuddyButtonSize.sm,
                        ),
                      ),
                    ],
                  )
                : TabBarView(
                    controller: _tabController,
                    children: [
                      OverviewTab(summary: state.summary),
                      ActivityTab(summary: state.summary?.activity),
                      WorkoutsTab(summary: state.summary?.workouts),
                      CountdownsTab(summary: state.summary?.countdowns),
                      BodyTab(summary: state.summary?.body),
                      ReportTab(period: period),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
