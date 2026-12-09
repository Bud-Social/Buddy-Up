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

/// Body tab — data-only. Weight logging moved out entirely to
/// `showLogWeightSheet` (entry point on the Activities home); this tab
/// keeps the stats, the weight trend chart and progress snaps.
class BodyTab extends ConsumerStatefulWidget {
  final BodySummary? summary;

  const BodyTab({super.key, this.summary});

  @override
  ConsumerState<BodyTab> createState() => _BodyTabState();
}

class _BodyTabState extends ConsumerState<BodyTab> {
  final GlobalKey _weightKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    if (s == null) {
      return const EmptyState(icon: LucideIcons.weight, title: 'No body data');
    }

    final change = s.weightChangeKg;
    return RefreshIndicator(
      onRefresh: () => ref.read(analyticsSummaryProvider.notifier).refresh(),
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
                label: 'Check-ins',
                value: '${s.count}',
                icon: LucideIcons.calendarCheck,
              ),
              StatCard(
                label: 'Current',
                value: s.latestWeightKg != null
                    ? '${formatNumber(s.latestWeightKg!, decimals: 1)} kg'
                    : '—',
                icon: LucideIcons.weight,
              ),
              StatCard(
                label: 'Change',
                value: change != null
                    ? '${change >= 0 ? '+' : ''}${formatNumber(change, decimals: 1)} kg'
                    : '—',
                icon: change != null && change < 0
                    ? LucideIcons.trendingDown
                    : LucideIcons.trendingUp,
                accent: change != null && change < 0
                    ? BuddyColors.green
                    : BuddyColors.gold,
              ),
            ],
          ),
          if (s.latestBodyFatPct != null) ...[
            const SizedBox(height: 12),
            StatCard(
              label: 'Body Fat',
              value: '${formatNumber(s.latestBodyFatPct!, decimals: 1)}%',
              icon: LucideIcons.percent,
            ),
          ],
          if (s.series.isNotEmpty) ...[
            const SizedBox(height: 16),
            RepaintBoundary(
              key: _weightKey,
              child: AnalyticsLineCard(
                title: 'Weight trend',
                values: [for (final p in s.series) p.weightKg],
                labels: [
                  formatDate(s.series.first.measuredAt, includeTime: false),
                  formatDate(s.series.last.measuredAt, includeTime: false),
                ],
                unit: 'kg',
                boundaryKey: _weightKey,
                shareText:
                    'Weight: ${s.latestWeightKg == null ? '—' : '${formatNumber(s.latestWeightKg!, decimals: 1)} kg'}'
                    '${change == null ? '' : ' (${change >= 0 ? '+' : ''}${formatNumber(change, decimals: 1)} kg)'}',
              ),
            ),
          ],
          if (s.series.length > 1) ...[
            const SizedBox(height: 16),
            const SectionHeader(
              title: 'Progress Snaps',
              icon: LucideIcons.images,
            ),
            const SizedBox(height: 8),
            _buildSnaps(context, s.series),
          ],
        ],
      ),
    );
  }

  Widget _buildSnaps(BuildContext context, List<BodySeriesPoint> series) {
    final cs = Theme.of(context).colorScheme;
    final snaps = series.reversed.toList();
    return SizedBox(
      height: 120,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: snaps.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final p = snaps[index];
          return Column(
            children: [
              SizedBox(
                height: 90,
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: p.photoUrl.isEmpty
                          ? Container(
                              width: 60,
                              height: 90,
                              color: cs.surfaceContainerHighest,
                              child: Center(
                                child: Icon(
                                  Icons.person_outline,
                                  color: cs.onSurface.withValues(alpha: 0.6),
                                  size: 20,
                                ),
                              ),
                            )
                          : Image.network(
                              p.photoUrl,
                              width: 60,
                              height: 90,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 60,
                                height: 90,
                                color: cs.surfaceContainerHighest,
                                child: Icon(
                                  Icons.broken_image,
                                  color: cs.onSurface.withValues(alpha: 0.6),
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(width: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: p.scalePhotoUrl.isEmpty
                          ? Container(
                              width: 60,
                              height: 90,
                              color: cs.surfaceContainerHighest,
                              child: Center(
                                child: Icon(
                                  LucideIcons.scale,
                                  color: cs.onSurface.withValues(alpha: 0.6),
                                  size: 20,
                                ),
                              ),
                            )
                          : Image.network(
                              p.scalePhotoUrl,
                              width: 60,
                              height: 90,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 60,
                                height: 90,
                                color: cs.surfaceContainerHighest,
                                child: Icon(
                                  Icons.broken_image,
                                  color: cs.onSurface.withValues(alpha: 0.6),
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${p.weightKg.toStringAsFixed(1)}kg',
                style: TextStyle(
                  color: cs.onSurface.withValues(alpha: 0.6),
                  fontSize: 11,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
