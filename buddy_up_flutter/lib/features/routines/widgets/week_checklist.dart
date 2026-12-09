import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../data/models/routine.dart';
import '../models/routine_schedule.dart';

/// The 7-day checklist (today … +6) shown at the top of Active.
///
/// Each day expands to Pending / Done (/ Skipped) subsections computed from
/// [routineDueOn] + today's check-ins. Pending rows for today can be dragged
/// to reorder ([onReorder] receives the full active-id order).
class WeekChecklist extends StatefulWidget {
  final List<Routine> routines;
  final Map<String, List<RoutineCheckIn>> checkIns;

  /// Circle tap on a pending row (direct check-in, or manual sheet).
  final ValueChanged<Routine> onPendingTap;

  /// Start button — launch by type (GPS / workout setup / manual / check-in).
  final ValueChanged<Routine> onStart;

  /// Long-press / menu skip.
  final ValueChanged<Routine> onSkip;

  /// Undo a done (or skipped) check-in.
  final void Function(Routine routine, RoutineCheckIn checkIn) onUncheck;

  /// Full active-id order after a drag reorder.
  final ValueChanged<List<String>> onReorder;

  const WeekChecklist({
    super.key,
    required this.routines,
    required this.checkIns,
    required this.onPendingTap,
    required this.onStart,
    required this.onSkip,
    required this.onUncheck,
    required this.onReorder,
  });

  @override
  State<WeekChecklist> createState() => _WeekChecklistState();
}

class _WeekChecklistState extends State<WeekChecklist> {
  final Set<int> _expandedDays = {0}; // Today starts expanded

  String _subtitle(Routine r) {
    final time = (r.timeOfDay ?? '').length >= 5
        ? ' · ${r.timeOfDay!.substring(0, 5)}'
        : '';
    return '${r.target} ${r.unit}$time';
  }

  Future<void> _confirmUncheck(Routine r, RoutineCheckIn checkIn) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Undo check-in?'),
        content: Text('Remove the check-in for ${r.displayName}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Undo'),
          ),
        ],
      ),
    );
    if (ok == true) widget.onUncheck(r, checkIn);
  }

  Future<void> _longPressMenu(Routine r, LongPressStartDetails details) async {
    final pos = details.globalPosition;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromPoints(pos, pos),
        Offset.zero & MediaQuery.of(context).size,
      ),
      items: const [PopupMenuItem(value: 'skip', child: Text('Skip check-in'))],
    );
    if (action == 'skip') widget.onSkip(r);
  }

  Widget _sectionHeader(String label) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
    child: Text(
      label,
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );

  Widget _pendingTile(
    Routine r, {
    required bool isToday,
    bool draggable = false,
  }) {
    final tile = ListTile(
      leading: IconButton(
        tooltip: 'Check in',
        icon: const Icon(Icons.circle_outlined),
        onPressed: isToday ? () => widget.onPendingTap(r) : null,
      ),
      title: Text(r.displayName),
      subtitle: Text(_subtitle(r)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: () => widget.onStart(r),
            child: const Text('Start'),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: const Icon(Icons.more_vert, size: 18),
            onSelected: (v) {
              if (v == 'skip') widget.onSkip(r);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'skip', child: Text('Skip check-in')),
            ],
          ),
          if (draggable) const Icon(Icons.drag_indicator, size: 18),
        ],
      ),
    );
    // Long-press skip menu (the ⋮ button offers the same). Skipped for the
    // draggable Today list, where long-press is the drag gesture.
    if (draggable) return tile;
    return GestureDetector(
      onLongPressStart: (d) => _longPressMenu(r, d),
      child: tile,
    );
  }

  Widget _doneTile(Routine r, RoutineCheckIn checkIn, {required bool skipped}) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: skipped ? cs.outline : Colors.green,
        child: Icon(
          skipped ? Icons.remove : Icons.check,
          color: Colors.white,
          size: 16,
        ),
      ),
      title: Text(r.displayName, style: TextStyle(color: cs.onSurfaceVariant)),
      subtitle: Text(_subtitle(r)),
      onTap: () => _confirmUncheck(r, checkIn),
    );
  }

  Widget _dayTile(int index, DateTime date, DateTime today) {
    final due = widget.routines.where((r) => routineDueOn(r, date)).toList();
    final done = <(Routine, RoutineCheckIn)>[];
    final skipped = <(Routine, RoutineCheckIn)>[];
    for (final r in due) {
      final d = doneCheckInOn(r, date, widget.checkIns);
      if (d != null) done.add((r, d));
      final s = skippedCheckInOn(r, date, widget.checkIns);
      if (s != null && d == null) skipped.add((r, s));
    }
    final pending = due
        .where(
          (r) =>
              !done.any((e) => e.$1.id == r.id) &&
              !skipped.any((e) => e.$1.id == r.id),
        )
        .toList();
    final isToday =
        date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
    final label = isToday ? 'Today' : DateFormat('EEEE').format(date);
    final subtitle =
        '${done.length}/${due.length} done'
        '${skipped.isNotEmpty ? ' · ${skipped.length} skipped' : ''}';

    return ExpansionTile(
      key: PageStorageKey('routine-day-$index'),
      initiallyExpanded: _expandedDays.contains(index),
      onExpansionChanged: (expanded) => setState(() {
        expanded ? _expandedDays.add(index) : _expandedDays.remove(index);
      }),
      title: Text('$label · ${DateFormat('MMM d').format(date)}'),
      subtitle: Text(subtitle),
      children: [
        if (due.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text('Nothing due'),
          ),
        if (pending.isNotEmpty) ...[
          _sectionHeader('Pending'),
          if (isToday)
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: pending.length,
              onReorderItem: (oldIndex, newIndex) {
                final ids = pending.map((r) => r.id).toList();
                final moved = ids.removeAt(oldIndex);
                ids.insert(newIndex, moved);
                final pendingIds = ids.toSet();
                widget.onReorder([
                  ...ids,
                  for (final r in widget.routines)
                    if (!pendingIds.contains(r.id)) r.id,
                ]);
              },
              itemBuilder: (context, i) {
                final r = pending[i];
                return Container(
                  key: ValueKey(r.id),
                  child: _pendingTile(r, isToday: true, draggable: true),
                );
              },
            )
          else
            Column(
              children: [
                for (final r in pending) _pendingTile(r, isToday: false),
              ],
            ),
        ],
        if (done.isNotEmpty) ...[
          _sectionHeader('Done'),
          for (final (r, c) in done) _doneTile(r, c, skipped: false),
        ],
        if (skipped.isNotEmpty) ...[
          _sectionHeader('Skipped'),
          for (final (r, c) in skipped) _doneTile(r, c, skipped: true),
        ],
        const SizedBox(height: 6),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '7-day checklist',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < 7; i++)
                _dayTile(i, today.add(Duration(days: i)), today),
            ],
          ),
        ),
      ],
    );
  }
}
