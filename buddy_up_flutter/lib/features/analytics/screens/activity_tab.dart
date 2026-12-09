import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/auth/auth_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/analytics.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../providers/analytics_provider.dart';
import '../utils/analytics_format.dart';
import '../utils/analytics_share.dart';
import '../utils/activity_share_card.dart';
import '../utils/share_draft_sheet.dart';
import '../../../../shared/widgets/unified_share_sheet.dart';
import '../widgets/analytics_widgets.dart';
import '../widgets/analytics_charts.dart';
import '../widgets/activity_detail_sheet.dart';
import '../widgets/activity_tile.dart';
import '../widgets/activity_queue_banner.dart';

/// Activity overview tab: summary stats, series charts, per-type metrics
/// and recent/saved/highlighted activities. (GPS tracking entry lives on
/// the Activities home now — this tab is data-only.)
///
/// Manual logging lives in the guided workout timer now — this tab no
/// longer carries a log form. Highlights are real captured media
/// (`highlights_count > 0` from the server), not a local toggle; tapping
/// an activity opens its detail sheet with the highlights grid.
class ActivityTab extends ConsumerStatefulWidget {
  final ActivitySummary? summary;

  const ActivityTab({super.key, this.summary});

  @override
  ConsumerState<ActivityTab> createState() => _ActivityTabState();
}

class _ActivityTabState extends ConsumerState<ActivityTab> {
  final GlobalKey _minutesKey = GlobalKey();
  Set<String> _savedIds = {};
  String _activityView = 'recent';

  String _activityId(ActivityRecent a) => a.id.isNotEmpty
      ? a.id
      : '${a.activityType}:${a.startedAt ?? a.durationSeconds}';

  @override
  void initState() {
    super.initState();
    _loadSavedIds();
    if (widget.summary == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(analyticsSummaryProvider.notifier).load();
      });
    }
  }

  Future<void> _loadSavedIds() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _savedIds = (prefs.getStringList('activity_saved_ids') ?? []).toSet();
    });
  }

  Future<void> _toggleSaved(ActivityRecent a) async {
    final prefs = await SharedPreferences.getInstance();
    final id = _activityId(a);
    final next = Set<String>.from(_savedIds);
    next.contains(id) ? next.remove(id) : next.add(id);
    await prefs.setStringList('activity_saved_ids', next.toList());
    if (!mounted) return;
    setState(() => _savedIds = next);
  }

  bool _matchesView(ActivityRecent a) => switch (_activityView) {
    'saved' => _savedIds.contains(_activityId(a)),
    'highlights' => a.highlightsCount > 0,
    _ => true,
  };

  @override
  Widget build(BuildContext context) {
    final summaryState = ref.watch(analyticsSummaryProvider);
    final s = widget.summary ?? summaryState.summary?.activity;
    if (s == null) {
      return summaryState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const EmptyState(
                    icon: Icons.directions_run,
                    title: 'No activity data',
                  ),
                  if (summaryState.error != null)
                    FilledButton(
                      onPressed: () =>
                          ref.read(analyticsSummaryProvider.notifier).refresh(),
                      child: const Text('Retry'),
                    ),
                ],
              ),
            );
    }

    final cs = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: () => ref.read(analyticsSummaryProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const ActivityQueueBanner(),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'recent',
                  label: Text('Recent'),
                  icon: Icon(Icons.history),
                ),
                ButtonSegment(
                  value: 'saved',
                  label: Text('Saved'),
                  icon: Icon(Icons.bookmark_outline),
                ),
                ButtonSegment(
                  value: 'highlights',
                  label: Text('Highlights'),
                  icon: Icon(Icons.auto_awesome_outlined),
                ),
              ],
              selected: {_activityView},
              onSelectionChanged: (value) =>
                  setState(() => _activityView = value.first),
            ),
          ),
          const SizedBox(height: 12),
          RepaintBoundary(
            key: _minutesKey,
            child: AnalyticsBarCard(
              title: 'Activity minutes',
              values:
                  ref
                      .watch(analyticsSummaryProvider)
                      .series
                      ?.values((b) => b.activityMinutes) ??
                  const [],
              labels:
                  ref.watch(analyticsSummaryProvider).series?.labels ??
                  const [],
              unit: 'min',
              boundaryKey: _minutesKey,
              shareText:
                  'Activity: ${formatNumber(s.totalDistanceKm, decimals: 1)} km · ${formatDuration(s.totalDurationSeconds)} · ${formatNumber(s.totalCaloriesBurned)} kcal',
            ),
          ),
          const SizedBox(height: 12),
          AnalyticsDonutCard(
            title: 'By activity type',
            slices: [
              for (final t in s.byType)
                ChartSlice(label: t.label, value: t.count.toDouble()),
            ],
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.6,
            children: [
              StatCard(
                label: 'Distance',
                value: '${formatNumber(s.totalDistanceKm, decimals: 1)} km',
                icon: Icons.route,
              ),
              StatCard(
                label: 'Time Active',
                value: formatDuration(s.totalDurationSeconds),
                icon: Icons.timer_outlined,
              ),
              StatCard(
                label: 'Calories',
                value: formatNumber(s.totalCaloriesBurned),
                icon: Icons.local_fire_department,
                accent: BuddyColors.red,
              ),
              StatCard(
                label: 'Steps',
                value: formatNumber(s.totalSteps.toDouble()),
                icon: Icons.directions_walk,
                accent: BuddyColors.gold,
              ),
            ],
          ),
          if (s.avgPace != null) ...[
            const SizedBox(height: 12),
            StatCard(
              label: 'Avg Pace',
              value: formatPace(s.avgPace),
              icon: Icons.speed,
            ),
          ],
          if (s.byType.isNotEmpty) ...[
            const SizedBox(height: 16),
            const SectionHeader(
              title: 'Activity metrics',
              icon: Icons.pie_chart_outline,
            ),
            const SizedBox(height: 8),
            for (final t in s.byType) _typeMetricCard(t, s),
          ],
          if (s.recent.isNotEmpty) ...[
            const SizedBox(height: 16),
            SectionHeader(
              title: switch (_activityView) {
                'saved' => 'Saved activities',
                'highlights' => 'Activity highlights',
                _ => 'Recent',
              },
              icon: switch (_activityView) {
                'saved' => Icons.bookmark,
                'highlights' => Icons.auto_awesome,
                _ => Icons.history,
              },
            ),
            const SizedBox(height: 8),
            for (final a in s.recent)
              if (_matchesView(a))
                ActivityTile(
                  activity: a,
                  saved: _savedIds.contains(_activityId(a)),
                  onToggleSaved: () => _toggleSaved(a),
                  onShare: (anchor) =>
                      _share(a, activityTypeLabel(a.activityType), anchor),
                  onTap: () => showActivityDetailSheet(context, a),
                  showRoute: true,
                ),
            if (s.recent.where(_matchesView).isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(switch (_activityView) {
                  'saved' =>
                    'No saved activities yet — save one from its menu.',
                  'highlights' =>
                    'No highlighted activities yet — capture a moment during an activity.',
                  _ => 'No activities yet.',
                }, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
              ),
          ],
        ],
      ),
    );
  }

  Widget _typeMetricCard(ActivityTypeBreakdown metric, ActivitySummary s) {
    final cs = Theme.of(context).colorScheme;
    final key = metric.label.toLowerCase();
    final detail = switch (key) {
      'walk' || 'walking' =>
        '${formatNumber(metric.distanceKm, decimals: 1)} km · ${formatDuration(metric.duration.round() * 60)} · ${s.totalSteps} steps total',
      'run' || 'running' =>
        '${formatNumber(metric.distanceKm, decimals: 1)} km · ${formatDuration(metric.duration.round() * 60)} · ${s.avgPace == null ? 'pace unavailable' : formatPace(s.avgPace)}',
      'cycle' || 'cycling' =>
        '${formatNumber(metric.distanceKm, decimals: 1)} km · ${formatDuration(metric.duration.round() * 60)} · ${metric.duration > 0 ? (metric.distanceKm / (metric.duration / 60)).toStringAsFixed(1) : '0.0'} km/h',
      'hike' || 'hiking' =>
        '${formatNumber(metric.distanceKm, decimals: 1)} km · ${formatDuration(metric.duration.round() * 60)} · ${metric.calories.round()} kcal',
      _ =>
        '${metric.count} sessions · ${formatDuration(metric.duration.round() * 60)} · ${metric.calories.round()} kcal',
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: cs.surface,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: BuddyColors.green.withValues(alpha: 0.14),
          child: Icon(activityTypeIcon(key), color: BuddyColors.green),
        ),
        title: Text(
          metric.label,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(detail, style: TextStyle(color: cs.onSurfaceVariant)),
        trailing: Text(
          '${metric.count}×',
          style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  /// In-app share sheet (countdown pattern): preview the metrics, pick a
  /// visibility/caption, prepare a server draft and finish it in the
  /// composer. The previous OS card share is kept as the sheet's secondary
  /// "Save/Share image" action — and used directly when this row has no
  /// server id to prepare a draft from (summary rows can carry `id == ''`).
  Future<void> _share(
    ActivityRecent a,
    String label,
    BuildContext anchor,
  ) async {
    final origin = shareOriginFor(anchor);
    final preview = buildShareText(
      ShareFacts(
        label: label,
        durationMinutes: (a.durationSeconds / 60).round(),
        distanceKm: a.distanceKm,
        calories: a.caloriesBurned,
      ),
    );
    if (a.id.isEmpty) {
      await _shareExternally(a, label, anchor, preview);
      return;
    }
    final profile = ref.read(authProvider).profile;
    List<ShareHighlightOption> highlightOptions = const [];
    try {
      final raw = await ref
          .read(analyticsRepositoryProvider)
          .getActivityHighlights(a.id);
      highlightOptions = [
        for (final h in parseActivityHighlights(raw))
          if (h.kind == 'photo' && h.fileUrl.isNotEmpty)
            ShareHighlightOption(
              label: h.caption.isNotEmpty ? h.caption : 'Highlight',
              filePath: h.fileUrl,
              thumbnail: h.displayUrl,
            ),
      ];
    } catch (_) {
      highlightOptions = const [];
    }
    if (!mounted) return;
    await showUnifiedShareSheet(
      context: context,
      title: 'Share activity',
      previewText: preview,
      initialCaption: preview,
      captionHint: 'Say something about this activity…',
      buildCard: () => ActivityShareCardRenderer().render(a, label),
      buildCardWithOptions: (options) => ActivityShareCardRenderer().render(
        a,
        label,
        options: options,
        authorName: profile?.displayName ?? '',
        username: profile?.username ?? '',
        avatarUrl: profile?.avatarUrl.isNotEmpty == true
            ? profile!.avatarUrl
            : null,
      ),
      highlightOptions: highlightOptions,
      routeAvailable: a.route.length >= 2,
      onBuddyUp: ({required visibility, required caption}) => prepareShareDraft(
        ref.read(analyticsRepositoryProvider),
        kind: 'activity',
        objId: a.id,
        visibility: visibility,
        body: caption,
      ),
      sharePositionOrigin: origin,
    );
  }

  /// Previous OS share sheet (card image, falling back to copying the
  /// link) — never throws. Secondary action in [_share]'s sheet.
  Future<void> _shareExternally(
    ActivityRecent a,
    String label,
    BuildContext anchor,
    String preview,
  ) async {
    try {
      final card = await ActivityShareCardRenderer().render(a, label);
      if (!mounted || !anchor.mounted) return;
      final link = '$buddyUpWebOrigin/app/analytics?activity=${a.id}';
      await SharePlus.instance.share(
        ShareParams(
          subject: '$label on BuddyUp Fit',
          text: '$preview\n$link',
          files: [XFile(card.path)],
          sharePositionOrigin: shareOriginFor(anchor),
        ),
      );
    } catch (_) {
      if (!mounted || !anchor.mounted) return;
      await shareAnalyticsItem(
        context: context,
        sharePositionOrigin: shareOriginFor(anchor),
        title: '$label on BuddyUp Fit',
        text: preview,
      );
    }
  }
}
