import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/analytics.dart';
import '../utils/activity_dates.dart';
import '../utils/analytics_format.dart';
import 'activity_route_map.dart';

/// Icon for an activity-type key (`walk`, `run`, …), shared by the activity
/// tab, the activities home and the detail sheet.
IconData activityTypeIcon(String type) => switch (type) {
  'walk' || 'walking' => Icons.directions_walk,
  'run' || 'running' => Icons.directions_run,
  'cycle' || 'cycling' => Icons.directions_bike,
  'hike' || 'hiking' => Icons.terrain,
  _ => LucideIcons.dumbbell,
};

/// Human label for an activity-type key.
String activityTypeLabel(String type) => switch (type) {
  'walk' || 'walking' => 'Walk',
  'run' || 'running' => 'Run',
  'cycle' || 'cycling' => 'Cycle',
  'hike' || 'hiking' => 'Hike',
  _ => type.isEmpty ? 'Activity' : titleCase(type),
};

/// Slim activity row shared by the Activities home and the activity tab.
/// Tapping opens the detail sheet (wired by the caller); the overflow menu
/// carries the local Saved toggle only — highlights are real captured
/// media now, not a local flag.
class ActivityTile extends StatelessWidget {
  const ActivityTile({
    super.key,
    required this.activity,
    this.saved = false,
    this.onToggleSaved,
    this.onShare,
    this.onTap,
    this.showRoute = false,
    this.syncStatus,
  });

  final ActivityRecent activity;
  final bool saved;
  final VoidCallback? onToggleSaved;

  /// Anchor-aware share hook (the tab passes its share-sheet launcher).
  final void Function(BuildContext anchor)? onShare;
  final VoidCallback? onTap;
  final bool showRoute;
  /// null = synced/unknown, 'pending' = saved locally not synced, 'syncing'
  final String? syncStatus;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final a = activity;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    activityTypeIcon(a.activityType),
                    size: 18,
                    color: buddyGreenText(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activityTypeLabel(a.activityType),
                          style: TextStyle(
                            color: cs.onSurface,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatNumber(a.distanceKm, decimals: 1)} km · '
                          '${a.highlightsCount > 0 ? '${a.highlightsCount} highlights · ' : ''}'
                          '${formatDuration(a.durationSeconds)}'
                          '${a.steps > 0 ? ' · ${a.steps} steps' : ''}'
                          '${a.avgPace != null ? ' · ${formatPace(a.avgPace)}' : ''}',
                          style: TextStyle(
                            color: cs.onSurface.withValues(alpha: 0.6),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (syncStatus == 'pending' || syncStatus == 'syncing') ...[
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Tooltip(
                        message: syncStatus == 'syncing' ? 'Syncing…' : 'Saved on device — will sync when online',
                        child: syncStatus == 'syncing'
                            ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: buddyGreenText(context)))
                            : Icon(LucideIcons.cloudOff, size: 14, color: cs.onSurface.withValues(alpha: 0.55)),
                      ),
                    ),
                  ] else if (syncStatus == 'synced') ...[
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Icon(LucideIcons.cloudCheck, size: 14, color: buddyGreenText(context).withValues(alpha: 0.8)),
                    ),
                  ],
                  Text(
                    formatActivityWhen(a.startedAt),
                    style: TextStyle(
                      color: cs.onSurface.withValues(alpha: 0.6),
                      fontSize: 12,
                    ),
                  ),
                  if (onShare != null)
                    Builder(
                      builder: (anchor) => IconButton(
                        icon: const Icon(Icons.share_outlined, size: 18),
                        tooltip: 'Share activity',
                        color: buddyGreenText(context),
                        onPressed: () => onShare!(anchor),
                      ),
                    ),
                  if (onToggleSaved != null)
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_horiz, size: 18),
                      onSelected: (_) => onToggleSaved!(),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'saved',
                          child: Text(
                            saved ? 'Remove from saved' : 'Save activity',
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              if (showRoute && a.route.isNotEmpty) ...[
                const SizedBox(height: 10),
                ActivityRouteMap(route: a.route, height: 140),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
