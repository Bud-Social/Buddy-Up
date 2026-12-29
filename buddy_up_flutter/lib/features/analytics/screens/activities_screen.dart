import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/auth/auth_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/analytics.dart';
import '../../../../shared/navigation/main_header.dart';
import '../../../../shared/widgets/post_share_card.dart';
import '../../../../shared/widgets/unified_share_sheet.dart';
import '../providers/analytics_provider.dart';
import '../services/activity_checkpoint_service.dart';
import '../utils/activity_dates.dart';
import '../utils/activity_share_card.dart';
import '../utils/analytics_format.dart';
import '../utils/analytics_share.dart';
import '../utils/share_draft_sheet.dart';
import '../widgets/activity_detail_sheet.dart';
import '../widgets/log_weight_sheet.dart';
import '../widgets/activity_queue_banner.dart';
import '../widgets/activity_tile.dart';
import '../widgets/analytics_widgets.dart';
import '../widgets/workout_detail_sheet.dart';
import 'gps_tracker_screen.dart';
import 'workout_setup_screen.dart';

/// Dedicated Activities home: header stats, the two ways to train (guided
/// workout timer / GPS tracking), today's due items, a resumable GPS
/// checkpoint, recent + saved activities and recent highlights.
///
/// Tapping a recent activity opens the detail sheet with its highlights.
class ActivitiesScreen extends ConsumerStatefulWidget {
  const ActivitiesScreen({super.key});

  @override
  ConsumerState<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends ConsumerState<ActivitiesScreen> {
  ActivityCheckpoint? _checkpoint;
  Set<String> _savedIds = {};
  bool _checkpointLoaded = false;
  String _recentFilter = 'all';
  VoidCallback? _syncListener;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(analyticsSummaryProvider.notifier).load();
      // Full workout rows (id/sets/provenance) enrich summary recents for
      // the workout detail sheet + share flows.
      ref.read(analyticsLogProvider.notifier).loadWorkouts();
      _loadLocal();
      final svc = ref.read(activityQueueServiceProvider);
      _syncListener = () {
        if (mounted) setState(() {});
      };
      svc.syncing.addListener(_syncListener!);
    });
  }

  @override
  void dispose() {
    final l = _syncListener;
    if (l != null) {
      ref.read(activityQueueServiceProvider).syncing.removeListener(l);
    }
    super.dispose();
  }

  String _activityId(ActivityRecent a) => a.id.isNotEmpty
      ? a.id
      : '${a.activityType}:${a.startedAt ?? a.durationSeconds}';

  Future<void> _loadLocal() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _savedIds = (prefs.getStringList('activity_saved_ids') ?? []).toSet();
    });
    await _loadCheckpoint();
  }

  Future<void> _loadCheckpoint() async {
    final auth = ref.read(authProvider);
    final ownerId = auth.profile?.userId ?? auth.user?.id;
    final checkpoint = await ActivityCheckpointService().load(ownerId);
    if (!mounted) return;
    setState(() {
      _checkpoint = checkpoint;
      _checkpointLoaded = true;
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

  Future<void> _refresh() async {
    await Future.wait([
      ref.read(analyticsSummaryProvider.notifier).refresh(),
      _loadCheckpoint(),
    ]);
    ref.invalidate(analyticsTodayProvider);
    ref.invalidate(recentActivityHighlightsProvider);
    ref.invalidate(pendingActivityIdsProvider);
  }

  void _openDetail(ActivityRecent a) => showActivityDetailSheet(context, a);

  /// Resolves a summary [WorkoutRecent] (no id/sets/provenance) to its full
  /// history row by performed-at + exercise (+ duration) when available.
  Map<String, dynamic>? _resolveWorkoutRaw(
    WorkoutRecent w,
    List<Map<String, dynamic>> items,
  ) {
    final when = DateTime.tryParse(w.performedAt ?? '');
    for (final item in items) {
      if ((item['exercise'] ?? '').toString() != w.exercise) continue;
      if ((item['workout_type'] ?? '').toString() != w.workoutType &&
          w.workoutType.isNotEmpty) {
        continue;
      }
      final itemWhen = DateTime.tryParse(
        (item['performed_at'] ?? '').toString(),
      );
      if (when != null && itemWhen != null) {
        if (itemWhen.millisecondsSinceEpoch == when.millisecondsSinceEpoch) {
          return item;
        }
        continue;
      }
      final duration = (item['duration_minutes'] as num?)?.toInt();
      if (duration == w.durationMinutes) return item;
    }
    return null;
  }

  String _workoutId(Map<String, dynamic>? raw) => (raw?['id'] ?? '').toString();

  Future<void> _shareActivity(ActivityRecent a, BuildContext anchor) async {
    final label = activityTypeLabel(a.activityType);
    final profile = ref.read(authProvider).profile;
    final preview = buildShareText(
      ShareFacts(
        label: label,
        durationMinutes: (a.durationSeconds / 60).round(),
        distanceKm: a.distanceKm,
        calories: a.caloriesBurned,
      ),
    );
    Future<File?> renderCard(ShareCardOptions options) =>
        ActivityShareCardRenderer().render(
          a,
          label,
          options: options,
          authorName: profile?.displayName ?? '',
          username: profile?.username ?? '',
          avatarUrl: profile?.avatarUrl.isNotEmpty == true
              ? profile!.avatarUrl
              : null,
        );
    await showUnifiedShareSheet(
      context: context,
      title: 'Share activity',
      previewText: preview,
      initialCaption: preview,
      captionHint: 'Say something about this activity…',
      buildCard: () => renderCard(const ShareCardOptions()),
      buildCardWithOptions: renderCard,
      routeAvailable: a.route.length >= 2,
      onBuddyUp: ({required visibility, required caption}) {
        if (a.id.isEmpty) return Future<String?>.value(null);
        return prepareShareDraft(
          ref.read(analyticsRepositoryProvider),
          kind: 'activity',
          objId: a.id,
          visibility: visibility,
          body: caption,
        );
      },
      sharePositionOrigin: shareOriginFor(anchor),
    );
  }

  Future<void> _shareWorkout(
    WorkoutRecent w,
    Map<String, dynamic>? raw,
    BuildContext anchor,
  ) async {
    final profile = ref.read(authProvider).profile;
    final payload =
        raw ??
        <String, dynamic>{
          'exercise': w.exercise,
          'workout_type': w.workoutType,
          'duration_minutes': w.durationMinutes,
          'calories_burned': ?w.caloriesBurned,
        };
    final title = w.exercise.isNotEmpty
        ? w.exercise
        : (w.workoutType.isNotEmpty ? titleCase(w.workoutType) : 'Workout');
    final preview = buildShareText(
      ShareFacts(
        label: title,
        durationMinutes: w.durationMinutes > 0 ? w.durationMinutes : null,
        calories: w.caloriesBurned,
        detail: w.workoutType.isEmpty ? null : titleCase(w.workoutType),
      ),
    );
    final id = _workoutId(raw);
    Future<File?> renderCard(ShareCardOptions options) =>
        PostShareCardRenderer().renderShareCard(
          authorName: profile?.displayName ?? '',
          username: profile?.username ?? '',
          avatarUrl: profile?.avatarUrl.isNotEmpty == true
              ? profile!.avatarUrl
              : null,
          body: preview,
          workout: payload,
          postType: 'workout_log',
          fileName: 'buddyup_workout_${id.isEmpty ? 'share' : id}.png',
          options: options,
        );
    await showUnifiedShareSheet(
      context: context,
      title: 'Share workout',
      previewText: preview,
      initialCaption: preview,
      captionHint: 'Say something about this workout…',
      buildCard: () => renderCard(const ShareCardOptions()),
      buildCardWithOptions: renderCard,
      routeAvailable:
          payload['route'] is List && (payload['route'] as List).length >= 2,
      onBuddyUp: ({required visibility, required caption}) {
        if (id.isEmpty) return Future<String?>.value(null);
        return prepareShareDraft(
          ref.read(analyticsRepositoryProvider),
          kind: 'workout',
          objId: id,
          visibility: visibility,
          body: caption,
        );
      },
      sharePositionOrigin: shareOriginFor(anchor),
    );
  }

  void _openWorkoutDetail(WorkoutRecent w, Map<String, dynamic>? raw) =>
      showWorkoutDetailSheet(context, w, workoutId: _workoutId(raw), raw: raw);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final summaryState = ref.watch(analyticsSummaryProvider);
    final activity = summaryState.summary?.activity;
    final workoutRecents =
        summaryState.summary?.workouts.recent ?? const <WorkoutRecent>[];
    final workoutHistory = ref.watch(analyticsLogProvider).items;
    final today = ref.watch(analyticsTodayProvider);
    final highlights = ref.watch(recentActivityHighlightsProvider);
    final pendingIds =
        ref.watch(pendingActivityIdsProvider).asData?.value ?? const <String>{};
    final queue = ref.watch(activityQueueServiceProvider);

    return Scaffold(
      appBar: MainAppBar(
        title: 'Activities',
        actions: [
          IconButton(
            tooltip: 'Track outdoors',
            icon: const Icon(LucideIcons.navigation),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const GpsTrackerScreen()),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const ActivityQueueBanner(),
            if (summaryState.fromCache) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.cloud_off_outlined,
                      size: 16,
                      color: cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'You\'re offline — showing saved activities. New '
                        'recordings save on this device and sync when you\'re back.',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Header stats row.
            if (activity != null)
              Row(
                children: [
                  Expanded(
                    child: _miniStat(
                      cs,
                      'Distance',
                      '${formatNumber(activity.totalDistanceKm, decimals: 1)} km',
                      Icons.route,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _miniStat(
                      cs,
                      'Time active',
                      formatDuration(activity.totalDurationSeconds),
                      Icons.timer_outlined,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _miniStat(
                      cs,
                      'Calories',
                      formatNumber(activity.totalCaloriesBurned),
                      Icons.local_fire_department,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _miniStat(
                      cs,
                      'Steps',
                      formatNumber(activity.totalSteps.toDouble()),
                      Icons.directions_walk,
                    ),
                  ),
                ],
              )
            else if (summaryState.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              ),

            const SizedBox(height: 16),

            // Primary actions.
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const WorkoutSetupScreen(),
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: BuddyColors.green,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(LucideIcons.dumbbell, size: 18),
                    label: const Text(
                      'Start workout',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const GpsTrackerScreen(),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.gps_fixed, size: 18),
                    label: const Text(
                      'Track outdoors',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),

            // Body weigh-in lives here (moved out of Analytics): one tap,
            // latest value shown when we have one.
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => showLogWeightSheet(context, ref),
                icon: const Icon(LucideIcons.weight, size: 18),
                label: Text(
                  summaryState.summary?.body.latestWeightKg != null
                      ? 'Log weight · latest ${formatNumber(summaryState.summary!.body.latestWeightKg!, decimals: 1)} kg'
                      : 'Log weight',
                ),
              ),
            ),

            // Continue checkpoint.
            if (_checkpointLoaded && _checkpoint != null) ...[
              const SizedBox(height: 16),
              _checkpointCard(cs),
            ],

            // Today.
            const SizedBox(height: 20),
            const SectionHeader(title: 'Today', icon: Icons.today_outlined),
            const SizedBox(height: 8),
            today.when(
              data: (data) => _todayCards(context, data),
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Text(
                'Today could not be loaded.',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              ),
            ),

            // Recent (merged activities + workouts, newest first).
            if ((activity != null && activity.recent.isNotEmpty) ||
                workoutRecents.isNotEmpty) ...[
              const SizedBox(height: 20),
              const SectionHeader(title: 'Recent', icon: Icons.history),
              const SizedBox(height: 8),
              _recentList(
                cs,
                activity?.recent ?? const <ActivityRecent>[],
                workoutRecents,
                workoutHistory,
                pendingIds,
                queue.syncing.value,
              ),
            ],

            // Saved (local collections).
            if (activity != null) ...[
              const SizedBox(height: 20),
              const SectionHeader(title: 'Saved', icon: Icons.bookmark_outline),
              const SizedBox(height: 8),
              if (activity.recent
                  .where((a) => _savedIds.contains(_activityId(a)))
                  .isEmpty)
                Text(
                  'Nothing saved yet — use the menu on any activity to save it here.',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                )
              else
                for (final a in activity.recent)
                  if (_savedIds.contains(_activityId(a)))
                    ActivityTile(
                      activity: a,
                      saved: true,
                      onToggleSaved: () => _toggleSaved(a),
                      onTap: () => _openDetail(a),
                      syncStatus: pendingIds.contains(a.id)
                          ? (queue.syncing.value ? 'syncing' : 'pending')
                          : null,
                    ),
            ],

            // Recent highlights across activities.
            const SizedBox(height: 20),
            const SectionHeader(
              title: 'Highlights',
              icon: Icons.auto_awesome_outlined,
            ),
            const SizedBox(height: 8),
            highlights.when(
              data: (items) => items.isEmpty
                  ? Text(
                      'No highlights yet. Capture a photo, video or voice '
                      'note during an activity and it shows up here.',
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    )
                  : SizedBox(
                      height: 132,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (_, i) => _highlightCard(cs, items[i]),
                      ),
                    ),
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Text(
                'Highlights could not be loaded.',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _recentList(
    ColorScheme cs,
    List<ActivityRecent> activities,
    List<WorkoutRecent> workouts,
    List<Map<String, dynamic>> historyItems,
    Set<String> pendingIds,
    bool isSyncing,
  ) {
    // Merge newest-first. Workout dates fall back to the resolved raw
    // history row's performed_at/created_at (WorkoutRecent carries no
    // createdAt); equal/null dates tiebreak on id for a stable order.
    final entries =
        <
          ({
            DateTime? date,
            String id,
            ActivityRecent? activity,
            WorkoutRecent? workout,
            Map<String, dynamic>? raw,
          })
        >[];
    for (final a in activities) {
      entries.add((
        date: parseActivityWhen(a.startedAt, null),
        id: a.id,
        activity: a,
        workout: null,
        raw: null,
      ));
    }
    for (final w in workouts) {
      final raw = _resolveWorkoutRaw(w, historyItems);
      entries.add((
        date: parseActivityWhen(
          w.performedAt,
          (raw?['performed_at'] ?? raw?['created_at'])?.toString(),
        ),
        id: (raw?['id'] ?? w.id).toString(),
        activity: null,
        workout: w,
        raw: raw,
      ));
    }
    entries.sort((a, b) => compareActivityWhenDesc(a.date, a.id, b.date, b.id));

    final filtered = [
      for (final e in entries)
        if (_recentFilter == 'all' ||
            (_recentFilter == 'activities' && e.activity != null) ||
            (_recentFilter == 'workouts' && e.workout != null))
          e,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'all', label: Text('All')),
            ButtonSegment(value: 'activities', label: Text('Activities')),
            ButtonSegment(value: 'workouts', label: Text('Workouts')),
          ],
          selected: {_recentFilter},
          onSelectionChanged: (value) =>
              setState(() => _recentFilter = value.first),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          Text(switch (_recentFilter) {
            'activities' => 'No recent activities yet.',
            'workouts' => 'No recent workouts yet.',
            _ => 'Nothing recent yet.',
          }, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12))
        else
          for (final e in filtered)
            if (e.activity != null)
              ActivityTile(
                activity: e.activity!,
                saved: _savedIds.contains(_activityId(e.activity!)),
                onToggleSaved: () => _toggleSaved(e.activity!),
                onShare: (anchor) => _shareActivity(e.activity!, anchor),
                onTap: () => _openDetail(e.activity!),
                syncStatus: pendingIds.contains(e.activity!.id)
                    ? (isSyncing ? 'syncing' : 'pending')
                    : null,
              )
            else
              _workoutTile(cs, e.workout!, e.raw),
      ],
    );
  }

  Widget _workoutTile(
    ColorScheme cs,
    WorkoutRecent w,
    Map<String, dynamic>? raw,
  ) {
    final title = w.exercise.isNotEmpty
        ? w.exercise
        : (w.workoutType.isNotEmpty ? titleCase(w.workoutType) : 'Workout');
    final bits = <String>[
      if (w.exercise.isNotEmpty && w.workoutType.isNotEmpty)
        titleCase(w.workoutType),
      if (w.durationMinutes > 0) '${w.durationMinutes}m',
      if (w.caloriesBurned != null) '${formatNumber(w.caloriesBurned)} kcal',
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openWorkoutDetail(w, raw),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              const Icon(
                LucideIcons.dumbbell,
                size: 18,
                color: BuddyColors.green,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: cs.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    if (bits.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        bits.join(' · '),
                        style: TextStyle(
                          color: cs.onSurface.withValues(alpha: 0.6),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                formatActivityWhen(
                  w.performedAt,
                  fallbackIso: (raw?['performed_at'] ?? raw?['created_at'])
                      ?.toString(),
                ),
                style: TextStyle(
                  color: cs.onSurface.withValues(alpha: 0.6),
                  fontSize: 12,
                ),
              ),
              Builder(
                builder: (anchor) => IconButton(
                  icon: const Icon(Icons.share_outlined, size: 18),
                  tooltip: 'Share workout',
                  color: BuddyColors.green,
                  onPressed: () => _shareWorkout(w, raw, anchor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniStat(ColorScheme cs, String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: BuddyColors.green),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.bold,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _checkpointCard(ColorScheme cs) {
    final checkpoint = _checkpoint!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BuddyColors.gold.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BuddyColors.gold.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.gps_fixed, color: BuddyColors.gold),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Continue ${activityTypeLabel(checkpoint.activityType)}',
                  style: TextStyle(
                    color: cs.onSurface,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${(checkpoint.distanceM / 1000).toStringAsFixed(2)} km · '
                  '${formatDuration(checkpoint.elapsedS)} · '
                  'saved ${checkpoint.ageLabel()}',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const GpsTrackerScreen()),
            ),
            child: const Text('Resume'),
          ),
          TextButton(
            onPressed: () async {
              await ActivityCheckpointService().clear(_checkpoint!.ownerId);
              if (!mounted) return;
              setState(() => _checkpoint = null);
            },
            child: const Text('Discard'),
          ),
        ],
      ),
    );
  }

  String _rowName(Map<String, dynamic> row, List<String> keys) {
    for (final key in keys) {
      final value = row[key];
      if (value != null && value.toString().isNotEmpty) return value.toString();
    }
    return '';
  }

  Widget _todayCards(BuildContext context, AnalyticsToday data) {
    final cs = Theme.of(context).colorScheme;
    final cards = <Widget>[];

    void addCard({
      required IconData icon,
      required String title,
      required String subtitle,
      VoidCallback? onTap,
    }) {
      cards.add(
        Card(
          color: cs.surface,
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: BuddyColors.green.withValues(alpha: 0.14),
              child: Icon(icon, color: BuddyColors.green, size: 18),
            ),
            title: Text(
              title,
              style: TextStyle(
                color: cs.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              subtitle,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: onTap == null
                ? null
                : const Icon(Icons.chevron_right, size: 18),
            onTap: onTap,
          ),
        ),
      );
    }

    if (data.routinesDue.isNotEmpty) {
      final firstName = _rowName(data.routinesDue.first, [
        'display_name',
        'custom_name',
        'name',
        'title',
      ]);
      addCard(
        icon: Icons.repeat,
        title:
            '${data.routinesDue.length} routine${data.routinesDue.length == 1 ? '' : 's'} due',
        subtitle: firstName.isEmpty
            ? 'Tap to open your routines'
            : 'Next: $firstName',
        onTap: () => context.push('/routines'),
      );
    }
    if (data.countdownsReady.isNotEmpty) {
      final firstName = _rowName(data.countdownsReady.first, [
        'reason',
        'title',
        'name',
      ]);
      addCard(
        icon: Icons.hourglass_bottom,
        title:
            '${data.countdownsReady.length} countdown${data.countdownsReady.length == 1 ? '' : 's'} ready',
        subtitle: firstName.isEmpty
            ? 'Ready for a check-in'
            : 'Next: $firstName',
        onTap: () => context.push('/countdowns'),
      );
    }
    if (data.programmeToday.isNotEmpty) {
      final first = data.programmeToday.first;
      final programmeName = _rowName(first, ['title', 'programme_title']);
      final activityName = _rowName(first, ['activity_title', 'activity_name']);
      final programmeId = _rowName(first, ['programme_id', 'programmeId']);
      addCard(
        icon: Icons.view_week_outlined,
        title: programmeName.isEmpty ? 'Programme today' : programmeName,
        subtitle: activityName.isEmpty
            ? '${data.programmeToday.length} activit${data.programmeToday.length == 1 ? 'y' : 'ies'} scheduled today'
            : activityName,
        onTap: programmeId.isEmpty
            ? null
            : () => context.push('/programmes/$programmeId/weeks'),
      );
    }
    if (data.nextBooking != null) {
      final booking = data.nextBooking!;
      final trainer = booking['trainer'];
      final trainerName = trainer is Map
          ? (trainer['display_name'] ?? trainer['username'] ?? '').toString()
          : '';
      final when = formatDate(
        booking['scheduled_at']?.toString(),
        includeTime: true,
      );
      addCard(
        icon: Icons.event_outlined,
        title: 'Next session',
        subtitle: [
          if (trainerName.isNotEmpty) 'with $trainerName',
          if (when != '—') when,
        ].join(' · '),
        onTap: () {
          final id = (booking['id'] ?? '').toString();
          context.push(id.isEmpty ? '/sessions' : '/sessions/$id');
        },
      );
    }
    if (data.mealPlanToday != null) {
      final plan = data.mealPlanToday!;
      final planName = _rowName(plan, ['title', 'name']);
      final planId = _rowName(plan, ['meal_plan_id', 'mealPlanId', 'id']);
      addCard(
        icon: Icons.restaurant_outlined,
        title: planName.isEmpty ? "Today's meal plan" : planName,
        subtitle: 'Week ${plan['week'] ?? ''} · ${plan['day'] ?? ''}'.trim(),
        onTap: planId.isEmpty
            ? null
            : () => context.push('/marketplace/meal-plans/$planId'),
      );
    }
    if (data.pendingPingCount > 0) {
      addCard(
        icon: Icons.notifications_outlined,
        title:
            '${data.pendingPingCount} pending ping${data.pendingPingCount == 1 ? '' : 's'}',
        subtitle: 'Someone is waiting on your reply',
        onTap: () => context.push('/together'),
      );
    }

    if (cards.isEmpty) {
      return Text(
        'Nothing due today. Enjoy the rest day — or start a workout anyway.',
        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
      );
    }
    return Column(children: cards);
  }

  Widget _highlightCard(ColorScheme cs, ActivityHighlight highlight) {
    final summary = highlight.activitySummary;
    final type = (summary?['activity_type'] ?? '').toString();
    final startedAt = (summary?['started_at'] ?? '').toString();
    final label = type.isEmpty
        ? 'Highlight'
        : '${activityTypeLabel(type)} · ${formatActivityWhen(startedAt.isEmpty ? null : startedAt)}';
    return SizedBox(
      width: 116,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: highlight.activityId.isEmpty
            ? null
            : () => _openDetail(
                ActivityRecent(
                  id: highlight.activityId,
                  activityType: type,
                  startedAt: startedAt.isEmpty ? null : startedAt,
                  durationSeconds:
                      (summary?['duration_seconds'] as num?)?.toInt() ?? 0,
                  distanceMeters:
                      (summary?['distance_meters'] as num?)?.toDouble() ?? 0,
                ),
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 116,
                height: 92,
                color: cs.surfaceContainerHighest,
                child: switch (highlight.kind) {
                  'video' => const Center(
                    child: Icon(
                      Icons.play_circle_outline,
                      size: 32,
                      color: Colors.white70,
                    ),
                  ),
                  'voice' || 'audio' => const Center(
                    child: Icon(Icons.mic_none, size: 28),
                  ),
                  _ =>
                    highlight.fileUrl.isEmpty
                        ? const Center(child: Icon(Icons.image_outlined))
                        : Image.network(
                            highlight.displayUrl,
                            fit: BoxFit.cover,
                            width: 116,
                            height: 92,
                            errorBuilder: (_, _, _) => const Center(
                              child: Icon(Icons.broken_image_outlined),
                            ),
                          ),
                },
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: cs.onSurface, fontSize: 11),
            ),
            if (highlight.exercise.isNotEmpty)
              Text(
                highlight.exercise,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 10),
              ),
          ],
        ),
      ),
    );
  }
}
