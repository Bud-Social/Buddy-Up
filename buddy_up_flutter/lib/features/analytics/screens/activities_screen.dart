import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/auth/auth_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/analytics.dart';
import '../../../../shared/navigation/main_header.dart';
import '../providers/analytics_provider.dart';
import '../services/activity_checkpoint_service.dart';
import '../utils/analytics_format.dart';
import '../widgets/activity_detail_sheet.dart';
import '../widgets/activity_queue_banner.dart';
import '../widgets/activity_tile.dart';
import '../widgets/analytics_widgets.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(analyticsSummaryProvider.notifier).load();
      _loadLocal();
    });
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
  }

  void _openDetail(ActivityRecent a) => showActivityDetailSheet(context, a);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final summaryState = ref.watch(analyticsSummaryProvider);
    final activity = summaryState.summary?.activity;
    final today = ref.watch(analyticsTodayProvider);
    final highlights = ref.watch(recentActivityHighlightsProvider);

    return Scaffold(
      appBar: MainAppBar(
        title: 'Activities',
        actions: [
          IconButton(
            tooltip: 'Track outdoors',
            icon: const Icon(LucideIcons.navigation),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const GpsTrackerScreen(),
              ),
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
                    icon: const Icon(Icons.fitness_center, size: 18),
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

            // Recent.
            if (activity != null && activity.recent.isNotEmpty) ...[
              const SizedBox(height: 20),
              const SectionHeader(title: 'Recent', icon: Icons.history),
              const SizedBox(height: 8),
              for (final a in activity.recent)
                ActivityTile(
                  activity: a,
                  saved: _savedIds.contains(_activityId(a)),
                  onToggleSaved: () => _toggleSaved(a),
                  onTap: () => _openDetail(a),
                ),
            ],

            // Saved (local collections).
            if (activity != null) ...[
              const SizedBox(height: 20),
              const SectionHeader(
                title: 'Saved',
                icon: Icons.bookmark_outline,
              ),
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
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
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
      final activityName = _rowName(first, [
        'activity_title',
        'activity_name',
      ]);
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
        onTap: () => context.push('/notifications'),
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
        : '${activityTypeLabel(type)} · ${formatDate(startedAt.isEmpty ? null : startedAt)}';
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
                  _ => highlight.fileUrl.isEmpty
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
