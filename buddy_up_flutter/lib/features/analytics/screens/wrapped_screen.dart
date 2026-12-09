import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../providers/analytics_provider.dart';
import '../widgets/analytics_charts.dart';

/// Story-style Wrapped pages for a period (`week|month|quarter|half|year`).
///
/// Page 1 headline totals, page 2 vs-previous deltas, page 3 highlights,
/// page 4 share CTA. Tap the right/left third to move (swipe also
/// works), progress segments sit on top, and each page lives inside a
/// [RepaintBoundary] so the share button can capture the visible page
/// (external share only — see `showChartShareSheet`).
class WrappedScreen extends ConsumerStatefulWidget {
  /// Wrapped period key; `all` has no Wrapped equivalent and shows the
  /// empty state.
  final String period;

  const WrappedScreen({super.key, required this.period});

  @override
  ConsumerState<WrappedScreen> createState() => _WrappedScreenState();
}

class _WrappedScreenState extends ConsumerState<WrappedScreen> {
  final _pageController = PageController();
  final List<GlobalKey> _keys = List.generate(4, (_) => GlobalKey());
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _go(int delta) {
    final next = (_page + delta).clamp(0, 3);
    if (next == _page) return;
    _pageController.animateToPage(
      next,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  String _summaryText(AnalyticsWrapped w) {
    final distance =
        w.current.firstNum([
          'activity_distance_km',
          'total_distance_km',
          'distance_km',
        ]) ??
        w.highlights.totalDistanceKm;
    final workouts = w.current.firstNum(['workout_count', 'workouts']);
    return 'My ${w.label.isEmpty ? widget.period : w.label} on BuddyUp: '
        '${distance.toStringAsFixed(1)} km · '
        '${workouts?.toStringAsFixed(0) ?? '—'} workouts · '
        '${w.highlights.activeDays} active days.';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final async = ref.watch(wrappedProvider(widget.period));

    return Scaffold(
      backgroundColor: cs.surfaceContainerHighest,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          async.value?.label.isNotEmpty == true
              ? async.value!.label
              : 'Wrapped',
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.share2),
            tooltip: 'Share this page',
            onPressed: async.value == null
                ? null
                : () => showChartShareSheet(
                    context,
                    boundaryKey: _keys[_page],
                    title: 'BuddyUp Wrapped',
                    text: _summaryText(async.value!),
                  ),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _empty(context, 'Could not load your Wrapped.'),
        data: (w) {
          if (w == null) {
            return _empty(
              context,
              widget.period == 'all'
                  ? 'Wrapped is available for Week, Month, Quarter, Half and Year.'
                  : 'No Wrapped data for this period yet.',
            );
          }
          return Stack(
            children: [
              PageView(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  _pageShell(0, _page1(context, w)),
                  _pageShell(1, _page2(context, w)),
                  _pageShell(2, _page3(context, w)),
                  _pageShell(3, _page4(context, w)),
                ],
              ),
              // Progress segments.
              Positioned(
                top: 12,
                left: 16,
                right: 16,
                child: Row(
                  children: [
                    for (var i = 0; i < 4; i++) ...[
                      Expanded(
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: i <= _page
                                ? cs.primary
                                : cs.onSurface.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      if (i < 3) const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              // Tap left/right thirds to navigate.
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: MediaQuery.of(context).size.width / 3,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => _go(-1),
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: MediaQuery.of(context).size.width / 3,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => _go(1),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _empty(BuildContext context, String message) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14),
        ),
      ),
    );
  }

  Widget _pageShell(int index, Widget child) {
    return RepaintBoundary(
      key: _keys[index],
      child: Container(
        color: Theme.of(context).colorScheme.surface,
        padding: const EdgeInsets.fromLTRB(24, 56, 24, 32),
        child: child,
      ),
    );
  }

  Widget _bigStat(BuildContext context, String value, String label) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: cs.primary,
            fontSize: 40,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
      ],
    );
  }

  Widget _page1(BuildContext context, AnalyticsWrapped w) {
    final cs = Theme.of(context).colorScheme;
    final distance =
        w.current.firstNum([
          'activity_distance_km',
          'total_distance_km',
          'distance_km',
        ]) ??
        w.highlights.totalDistanceKm;
    final workouts = w.current.firstNum([
      'workouts',
      'workout_count',
      'workouts_count',
    ]);
    final activeDays = w.highlights.activeDays != 0
        ? w.highlights.activeDays
        : (w.current.firstNum(['active_days'])?.toInt() ?? 0);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          w.label.isEmpty ? w.period : w.label,
          style: TextStyle(
            color: cs.onSurface,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'Your BuddyUp Wrapped',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14),
        ),
        const SizedBox(height: 40),
        _bigStat(context, '${distance.toStringAsFixed(1)} km', 'Distance'),
        const SizedBox(height: 28),
        _bigStat(
          context,
          workouts == null ? '—' : workouts.toStringAsFixed(0),
          'Workouts',
        ),
        const SizedBox(height: 28),
        _bigStat(context, '$activeDays', 'Active days'),
      ],
    );
  }

  Widget _deltaRow(
    BuildContext context,
    String label,
    double? deltaPct,
    String currentText,
  ) {
    final cs = Theme.of(context).colorScheme;
    final up = (deltaPct ?? 0) >= 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Icon(
            deltaPct == null
                ? LucideIcons.minus
                : up
                ? LucideIcons.trendingUp
                : LucideIcons.trendingDown,
            color: deltaPct == null
                ? cs.onSurfaceVariant
                : up
                ? cs.primary
                : cs.error,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: cs.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            deltaPct == null
                ? currentText
                : '${up ? '+' : ''}${deltaPct.toStringAsFixed(0)}% · $currentText',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _page2(BuildContext context, AnalyticsWrapped w) {
    final cs = Theme.of(context).colorScheme;
    final distance = w.current.firstNum([
      'activity_distance_km',
      'total_distance_km',
      'distance_km',
    ]);
    final workouts = w.current.firstNum(['workout_count', 'workouts']);
    final checkins = w.current.firstNum([
      'routine_checkins_done',
      'routine_checkins',
      'checkins',
      'routine_checkins_count',
    ]);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Vs last period',
          style: TextStyle(
            color: cs.onSurface,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 32),
        _deltaRow(
          context,
          'Distance',
          w.deltaFor([
            'activity_distance_km',
            'total_distance_km',
            'distance_km',
          ]),
          distance == null ? '—' : '${distance.toStringAsFixed(1)} km',
        ),
        _deltaRow(
          context,
          'Workouts',
          w.deltaFor(['workout_count', 'workouts']),
          workouts == null ? '—' : workouts.toStringAsFixed(0),
        ),
        _deltaRow(
          context,
          'Routine check-ins',
          w.deltaFor(['routine_checkins_done', 'routine_checkins', 'checkins']),
          checkins == null ? '—' : checkins.toStringAsFixed(0),
        ),
        const SizedBox(height: 8),
        Text(
          'Tap right to continue',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
        ),
      ],
    );
  }

  Widget _highlightRow(String label, String value) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: cs.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _page3(BuildContext context, AnalyticsWrapped w) {
    final cs = Theme.of(context).colorScheme;
    final h = w.highlights;
    final routinePct =
        h.routineCompletionPct ??
        w.current.firstNum(['routine_completion_pct']);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Highlights',
          style: TextStyle(
            color: cs.onSurface,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 32),
        _highlightRow('Best streak', '${h.bestStreakDays} days'),
        _highlightRow(
          'Top exercise',
          h.topExercise.isEmpty ? '—' : h.topExercise,
        ),
        _highlightRow(
          'Top activity',
          h.topActivityType.isEmpty ? '—' : h.topActivityType,
        ),
        _highlightRow(
          'Routine completion',
          routinePct == null ? '—' : '${routinePct.toStringAsFixed(0)}%',
        ),
        _highlightRow('Highlights captured', '${h.highlightsCapturedCount}'),
        _highlightRow('Day logs', '${h.dayLogsCount}'),
        _highlightRow(
          'Meals done',
          h.mealAdherencePct == null
              ? '${h.mealsDone}'
              : '${h.mealsDone} · ${h.mealAdherencePct!.toStringAsFixed(0)}% adherence',
        ),
      ],
    );
  }

  Widget _page4(BuildContext context, AnalyticsWrapped w) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(LucideIcons.sparkles, size: 40, color: BuddyColors.green),
        const SizedBox(height: 16),
        Text(
          'Share your Wrapped',
          style: TextStyle(
            color: cs.onSurface,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'Show your buddies what this period looked like.',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 32),
        FilledButton.icon(
          onPressed: () => showChartShareSheet(
            context,
            boundaryKey: _keys[3],
            title: 'BuddyUp Wrapped',
            text: _summaryText(w),
          ),
          icon: const Icon(LucideIcons.share2, size: 18),
          label: const Text('Share'),
        ),
      ],
    );
  }
}
