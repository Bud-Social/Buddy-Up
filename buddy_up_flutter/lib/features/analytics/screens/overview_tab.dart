import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/analytics.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../providers/analytics_provider.dart';
import '../utils/analytics_format.dart';
import '../widgets/analytics_charts.dart';
import '../widgets/analytics_widgets.dart';
import 'wrapped_screen.dart';

class OverviewTab extends ConsumerStatefulWidget {
  final AnalyticsSummaryData? summary;

  const OverviewTab({super.key, this.summary});

  @override
  ConsumerState<OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends ConsumerState<OverviewTab> {
  final GlobalKey _activityKey = GlobalKey();

  String _periodLabel(String period) => switch (period) {
    'week' => 'Week',
    'month' => 'Month',
    'quarter' => 'Quarter',
    'half' => 'Half',
    'year' => 'Year',
    _ => 'All',
  };

  String _deltaText(double? delta) {
    if (delta == null) return '';
    final sign = delta >= 0 ? '+' : '';
    return ' $sign${delta.toStringAsFixed(0)}% vs last period';
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    if (s == null) {
      return const EmptyState(icon: Icons.insights, title: 'No analytics yet');
    }

    final cs = Theme.of(context).colorScheme;
    final period = ref.watch(analyticsPeriodProvider);
    final series = ref.watch(analyticsSummaryProvider).series;
    final wrapped = period == 'all'
        ? null
        : ref.watch(wrappedProvider(period)).value;

    final distance = s.activity.totalDistanceKm;
    final workoutCal = s.workouts.totalCaloriesBurned;
    final activeCal = s.activity.totalCaloriesBurned;
    final weight = s.body.latestWeightKg;

    return RefreshIndicator(
      onRefresh: () => ref.read(analyticsSummaryProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (period != 'all') ...[
            Card(
              margin: EdgeInsets.zero,
              color: cs.surface,
              child: ListTile(
                leading: const Icon(
                  LucideIcons.sparkles,
                  color: BuddyColors.green,
                ),
                title: Text('Your ${_periodLabel(period)} Wrapped'),
                subtitle: Text(
                  wrapped == null
                      ? 'See your period story'
                      : '${wrapped.current.firstNum(['activity_distance_km', 'total_distance_km', 'distance_km'])?.toStringAsFixed(1) ?? '—'} km · ${wrapped.current.firstNum(['workout_count', 'workouts'])?.toStringAsFixed(0) ?? '—'} workouts${_deltaText(wrapped.deltaFor(['activity_distance_km', 'total_distance_km', 'distance_km']))}',
                ),
                trailing: const Icon(LucideIcons.chevronRight),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => WrappedScreen(period: period),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              _userCard(s.user, context),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  label: 'Streak',
                  value: '${s.user.streakDays} days',
                  icon: LucideIcons.flame,
                  accent: BuddyColors.gold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.5,
            children: [
              StatCard(
                label:
                    'Distance${_deltaText(wrapped?.deltaFor(['activity_distance_km', 'total_distance_km', 'distance_km']))}',
                value: '${formatNumber(distance, decimals: 1)} km',
                icon: LucideIcons.route,
              ),
              StatCard(
                label:
                    'Workouts${_deltaText(wrapped?.deltaFor(['workout_count', 'workouts']))}',
                value: '${s.workouts.count}',
                icon: LucideIcons.dumbbell,
                accent: BuddyColors.gold,
              ),
              StatCard(
                label: 'Weight',
                value: weight != null
                    ? '${formatNumber(weight, decimals: 1)} kg'
                    : '—',
                icon: LucideIcons.weight,
              ),
              StatCard(
                label:
                    'Routine check-ins${_deltaText(wrapped?.deltaFor(['routine_checkins_done', 'routine_checkins', 'checkins']))}',
                value: '${s.routines.totalCheckins}',
                icon: LucideIcons.checkCheck,
                accent: BuddyColors.gold,
              ),
            ],
          ),
          const SizedBox(height: 16),
          RepaintBoundary(
            key: _activityKey,
            child: AnalyticsBarCard(
              title: 'Activity minutes',
              subtitle: series?.bucketUnit.isNotEmpty == true
                  ? 'Per ${series!.bucketUnit}'
                  : null,
              values: series?.values((b) => b.activityMinutes) ?? const [],
              labels: series?.labels ?? const [],
              unit: 'min',
              boundaryKey: _activityKey,
              shareText:
                  'Activity: ${formatNumber(distance, decimals: 1)} km · ${formatDuration(s.activity.totalDurationSeconds)} active · ${s.workouts.count} workouts this ${_periodLabel(period).toLowerCase()}',
            ),
          ),
          const SizedBox(height: 16),
          AnalyticsDonutCard(
            title: 'Workout types',
            slices: [
              for (final t in s.workouts.byType)
                ChartSlice(
                  label: titleCase(t.label),
                  value: t.count.toDouble(),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const SectionHeader(
            title: 'Also this period',
            icon: LucideIcons.moreHorizontal,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Active Calories',
                  value: formatNumber(activeCal),
                  icon: LucideIcons.zap,
                  accent: BuddyColors.gold,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  label: 'Time Active',
                  value: formatDuration(s.activity.totalDurationSeconds),
                  icon: LucideIcons.timer,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Workout Burn',
                  value: formatNumber(workoutCal),
                  icon: LucideIcons.flame,
                  accent: BuddyColors.red,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  label: 'Spent',
                  value: '${s.spending.totalArtifactsSpent}',
                  icon: LucideIcons.coins,
                  accent: BuddyColors.gold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Lives Joined',
                  value: '${s.lives.joinedCount}',
                  icon: LucideIcons.video,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  label: 'Programmes',
                  value: '${s.programmes.programmesPurchased}',
                  icon: LucideIcons.graduationCap,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Routines',
                  value: '${s.routines.activeRoutines}',
                  icon: LucideIcons.repeat,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(child: SizedBox.shrink()),
            ],
          ),
          if (s.nutrition.done > 0 || s.nutrition.skipped > 0) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: StatCard(
                    label: 'Meal adherence',
                    value: s.nutrition.adherencePct == null
                        ? '—'
                        : '${s.nutrition.adherencePct!.toStringAsFixed(0)}%',
                    icon: LucideIcons.utensils,
                    accent: BuddyColors.green,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StatCard(
                    label: 'Meals done',
                    value: '${s.nutrition.done}',
                    icon: LucideIcons.check,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _userCard(AnalyticsUserInfo user, BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Row(
          children: [
            ClipOval(
              child: SizedBox(
                width: 44,
                height: 44,
                child: user.avatarUrl.isNotEmpty
                    ? Image.network(
                        user.avatarUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Icon(
                          Icons.person,
                          color: cs.onSurface.withValues(alpha: 0.6),
                        ),
                      )
                    : Icon(
                        Icons.person,
                        color: cs.onSurface.withValues(alpha: 0.6),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.displayName.isEmpty ? user.username : user.displayName,
                    style: TextStyle(
                      color: cs.onSurface,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Your progress',
                    style: TextStyle(
                      color: cs.onSurface.withValues(alpha: 0.6),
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
  }
}
