import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/auth/auth_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/analytics.dart';
import '../../../../shared/widgets/post_share_card.dart';
import '../../../../shared/widgets/unified_share_sheet.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../providers/analytics_provider.dart';
import '../utils/analytics_format.dart';
import '../utils/analytics_share.dart';
import '../utils/share_draft_sheet.dart';
import '../utils/workout_types.dart';
import '../widgets/analytics_charts.dart';
import '../widgets/analytics_widgets.dart';

/// A history row, from either the full workouts endpoint (preferred — carries
/// the category and distance a share needs) or the summary's recent list.
class _WorkoutRow {
  final String id;
  final String workoutType;
  final String category;
  final String exercise;
  final int durationMinutes;
  final double? distanceKm;
  final double? calories;
  final String? performedAt;

  const _WorkoutRow({
    required this.id,
    required this.workoutType,
    required this.category,
    required this.exercise,
    required this.durationMinutes,
    this.distanceKm,
    this.calories,
    this.performedAt,
  });

  factory _WorkoutRow.fromJson(Map<String, dynamic> json) {
    final meters = (json['distance_meters'] as num?)?.toDouble();
    final km =
        (json['distance_km'] as num?)?.toDouble() ??
        (meters != null && meters > 0 ? meters / 1000 : null);
    return _WorkoutRow(
      id: json['id'] as String? ?? '',
      workoutType: json['workout_type'] as String? ?? '',
      category: json['category'] as String? ?? '',
      exercise: json['exercise'] as String? ?? '',
      durationMinutes: (json['duration_minutes'] as num?)?.round() ?? 0,
      distanceKm: km,
      calories: (json['calories_burned'] as num?)?.toDouble(),
      performedAt: json['performed_at'] as String?,
    );
  }

  factory _WorkoutRow.fromSummary(WorkoutRecent w) => _WorkoutRow(
    id: '',
    workoutType: w.workoutType,
    category: '',
    exercise: w.exercise,
    durationMinutes: w.durationMinutes,
    calories: w.caloriesBurned,
    performedAt: w.performedAt,
  );
}

/// Workouts tab — data-only. Logging and recording live on the workout
/// flow / Activities home; this tab shows stats, charts, most-trained,
/// by-type and the recent list (rows keep their share action).
class WorkoutsTab extends ConsumerStatefulWidget {
  final WorkoutSummary? summary;

  const WorkoutsTab({super.key, this.summary});

  @override
  ConsumerState<WorkoutsTab> createState() => _WorkoutsTabState();
}

class _WorkoutsTabState extends ConsumerState<WorkoutsTab> {
  final GlobalKey _workoutsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadHistory);
  }

  Future<void> _loadHistory() {
    return ref.read(analyticsLogProvider.notifier).loadWorkouts();
  }

  /// In-app share sheet (countdown pattern): preview the metrics, pick a
  /// visibility/caption, prepare a server draft (`kind: 'workout'`, obj_id
  /// from `_WorkoutRow.id` — the workouts endpoint's `id`) and finish it in
  /// the composer. Rows built from the summary recent list carry no id to
  /// prepare from, so they keep the previous OS text share directly; it is
  /// also the sheet's secondary action when a prepare fails.
  Future<void> _share(
    _WorkoutRow r,
    BuildContext anchor,
    WorkoutTypeSpecs specs,
  ) async {
    final origin = shareOriginFor(anchor);
    final label = specs.specFor(r.workoutType).label;
    final text = buildShareText(
      ShareFacts(
        label: label,
        category: r.category,
        durationMinutes: r.durationMinutes,
        distanceKm: r.distanceKm,
        calories: r.calories,
        detail: r.exercise.isEmpty ? null : r.exercise,
      ),
    );
    Future<void> shareExternally() => shareAnalyticsItem(
      context: context,
      sharePositionOrigin: shareOriginFor(anchor),
      title: '$label on BuddyUp',
      text: text,
    );
    if (r.id.isEmpty) {
      await shareExternally();
      return;
    }
    final profile = ref.read(authProvider).profile;
    Future<File> buildWith(ShareCardOptions options) =>
        PostShareCardRenderer().renderShareCard(
          authorName: profile?.displayName ?? '',
          username: profile?.username ?? '',
          avatarUrl: profile?.avatarUrl.isNotEmpty == true
              ? profile!.avatarUrl
              : null,
          body: text,
          workout: {
            'exercise': r.exercise,
            'duration_minutes': r.durationMinutes,
            'distance_km': ?r.distanceKm,
            'calories_burned': ?r.calories,
            'workout_type': r.workoutType,
            'category': r.category,
          },
          postType: 'workout_log',
          fileName: 'buddyup_workout_${r.id}.png',
          options: options,
        );
    List<ShareHighlightOption> highlightOptions = const [];
    try {
      final raw = await ref
          .read(analyticsRepositoryProvider)
          .getWorkoutHighlights(r.id);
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
      title: 'Share workout',
      previewText: text,
      initialCaption: text,
      captionHint: 'Say something about this workout…',
      buildCard: () => buildWith(const ShareCardOptions()),
      buildCardWithOptions: buildWith,
      highlightOptions: highlightOptions,
      routeAvailable: false,
      onBuddyUp: ({required visibility, required caption}) => prepareShareDraft(
        ref.read(analyticsRepositoryProvider),
        kind: 'workout',
        objId: r.id,
        visibility: visibility,
        body: caption,
      ),
      sharePositionOrigin: origin,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    if (s == null) {
      return const EmptyState(
        icon: LucideIcons.dumbbell,
        title: 'No workout data',
      );
    }

    final cs = Theme.of(context).colorScheme;
    final specs = workoutTypesOrLocal(ref.watch(workoutTypesProvider));
    final history = ref.watch(analyticsLogProvider).items;
    final series = ref.watch(analyticsSummaryProvider).series;
    // The workouts endpoint is unpaginated — keep the list to a screenful of
    // recent sessions rather than rendering a whole training archive.
    final rows = [for (final j in history.take(50)) _WorkoutRow.fromJson(j)];
    final recent = rows.isEmpty
        ? s.recent.map(_WorkoutRow.fromSummary).toList()
        : rows;

    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(analyticsSummaryProvider.notifier).refresh();
        await _loadHistory();
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.25,
            children: [
              StatCard(
                label: 'Workouts',
                value: '${s.count}',
                icon: LucideIcons.dumbbell,
              ),
              StatCard(
                label: 'Calories',
                value: formatNumber(s.totalCaloriesBurned),
                icon: LucideIcons.flame,
                accent: BuddyColors.red,
              ),
              StatCard(
                label: 'Volume',
                value: formatNumber(s.totalVolume, decimals: 0),
                icon: LucideIcons.chartNoAxesColumnIncreasing,
                accent: BuddyColors.gold,
              ),
            ],
          ),
          const SizedBox(height: 16),
          RepaintBoundary(
            key: _workoutsKey,
            child: AnalyticsBarCard(
              title: 'Workouts per period',
              values: series?.values((b) => b.workouts.toDouble()) ?? const [],
              labels: series?.labels ?? const [],
              boundaryKey: _workoutsKey,
              shareText:
                  '${s.count} workouts · ${formatNumber(s.totalCaloriesBurned)} kcal burned',
            ),
          ),
          if (s.mostTrained != null) ...[
            const SizedBox(height: 16),
            const SectionHeader(title: 'Most Trained', icon: LucideIcons.star),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cs.outlineVariant),
              ),
              child: Text(
                s.mostTrained!,
                style: TextStyle(
                  color: cs.onSurface,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (s.byType.isNotEmpty) ...[
            const SizedBox(height: 16),
            AnalyticsDonutCard(
              title: 'By type',
              slices: [
                for (final t in s.byType)
                  ChartSlice(
                    label: titleCase(t.label),
                    value: t.count.toDouble(),
                  ),
              ],
            ),
          ],
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 16),
            const SectionHeader(title: 'Recent', icon: LucideIcons.history),
            const SizedBox(height: 8),
            for (final r in recent) _workoutTile(r, cs, specs),
          ],
        ],
      ),
    );
  }

  Widget _workoutTile(_WorkoutRow r, ColorScheme cs, WorkoutTypeSpecs specs) {
    final spec = specs.specFor(r.workoutType);
    final title = r.exercise.isNotEmpty ? r.exercise : spec.label;
    final bits = <String>[
      if (r.durationMinutes > 0) '${r.durationMinutes}m',
      if (r.distanceKm != null && r.distanceKm! > 0)
        '${formatNumber(r.distanceKm, decimals: 1)} km',
      if (r.calories != null) '${formatNumber(r.calories!)} kcal',
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.dumbbell, size: 18, color: BuddyColors.green),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: cs.onSurface,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (r.category.isNotEmpty) titleCase(r.category),
                    bits.join(' · '),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: cs.onSurface.withValues(alpha: 0.6),
                    fontSize: 12,
                  ),
                ),
                if (!spec.measured) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Not measured — time and distance only',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: cs.onSurface.withValues(alpha: 0.45),
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            formatDate(r.performedAt),
            style: TextStyle(
              color: cs.onSurface.withValues(alpha: 0.6),
              fontSize: 12,
            ),
          ),
          Builder(
            builder: (anchor) => IconButton(
              icon: const Icon(LucideIcons.share2, size: 18),
              tooltip: 'Share workout',
              color: BuddyColors.green,
              onPressed: () => _share(r, anchor, specs),
            ),
          ),
        ],
      ),
    );
  }
}
