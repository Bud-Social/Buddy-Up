import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../data/models/routine.dart';
import '../models/routine_schedule.dart';

/// Moves [draggedId] to [targetIndex] within [pendingIds] and maps the new
/// pending order back onto the FULL active order: non-pending routines keep
/// their slots, pending routines occupy their original slots in the new
/// relative order. Pure — exposed for tests.
List<String> fullOrderWithPendingReorder({
  required List<String> fullActiveIds,
  required List<String> pendingIds,
  required String draggedId,
  required int targetIndex,
}) {
  final newPending = List<String>.of(pendingIds);
  final from = newPending.indexOf(draggedId);
  if (from < 0) return List<String>.of(fullActiveIds);
  final moved = newPending.removeAt(from);
  final insertAt = targetIndex.clamp(0, newPending.length);
  newPending.insert(insertAt, moved);
  return fullOrderForPendingOrder(
    fullActiveIds: fullActiveIds,
    newPendingIds: newPending,
  );
}

/// The full active-id order whose pending routines appear in
/// [newPendingIds] order (pending slots in the full order are filled by the
/// new pending order, in sequence). Pure — exposed for tests.
List<String> fullOrderForPendingOrder({
  required List<String> fullActiveIds,
  required List<String> newPendingIds,
}) {
  final pendingSet = newPendingIds.toSet();
  final queue = List<String>.of(newPendingIds);
  final result = <String>[];
  for (final id in fullActiveIds) {
    if (pendingSet.contains(id) && queue.isNotEmpty) {
      result.add(queue.removeAt(0));
    } else {
      result.add(id);
    }
  }
  // Defensive: any pending id unknown to the full list still gets sent.
  result.addAll(queue);
  return result;
}

/// The 7-day checklist (today … +6) shown at the top of Active.
///
/// Each day is a custom collapsible section (header tap expands/collapses;
/// Today starts expanded). Pending rows for today can be long-press-dragged
/// to reorder; [onReorder] receives the FULL active-id order (the provider
/// order with the dragged routine moved — pending siblings keep their
/// slots, see [fullOrderWithPendingReorder]).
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
          // Long-press skip is preserved via this ⋮ menu on draggable rows
          // (long-press there is the drag gesture); the drag handle is a
          // separate icon so the two never fight over the same gesture.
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

  /// A draggable Today pending row: a plain (non-scrollable) column entry —
  /// never a nested ReorderableListView inside the page's ListView. The
  /// [ReorderableDragStartListener] wrapper marks the drag handle/row for
  /// reorder semantics; the actual drag is a [LongPressDraggable] whose
  /// drop target is each sibling row, and dropping computes the FULL
  /// active order via [fullOrderWithPendingReorder].
  Widget _draggablePendingTile(Routine r, int index, List<Routine> pending) {
    final tile = _pendingTile(r, isToday: true, draggable: true);
    return ReorderableDragStartListener(
      key: ValueKey(r.id),
      index: index,
      child: DragTarget<String>(
        onWillAcceptWithDetails: (details) => details.data != r.id,
        onAcceptWithDetails: (details) {
          widget.onReorder(
            fullOrderWithPendingReorder(
              fullActiveIds: widget.routines.map((e) => e.id).toList(),
              pendingIds: pending.map((e) => e.id).toList(),
              draggedId: details.data,
              targetIndex: index,
            ),
          );
        },
        builder: (context, candidates, _) {
          final highlighted = candidates.isNotEmpty;
          return Container(
            decoration: highlighted
                ? BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.08),
                  )
                : null,
            child: LongPressDraggable<String>(
              data: r.id,
              feedback: Material(
                elevation: 6,
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: MediaQuery.of(context).size.width - 32,
                  child: _pendingTile(r, isToday: true, draggable: true),
                ),
              ),
              childWhenDragging: Opacity(opacity: 0.4, child: tile),
              child: tile,
            ),
          );
        },
      ),
    );
  }

  Widget _daySection(int index, DateTime date, DateTime today) {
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
    final label = index == 0
        ? 'Today'
        : index == 1
        ? 'Tomorrow'
        : DateFormat('EEEE').format(date);
    final subtitle =
        '${done.length}/${due.length} done'
        '${skipped.isNotEmpty ? ' · ${skipped.length} skipped' : ''}';
    final expanded = _expandedDays.contains(index);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() {
            expanded ? _expandedDays.remove(index) : _expandedDays.add(index);
          }),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$label · ${DateFormat('MMM d').format(date)}'),
                      const SizedBox(height: 2),
                      Text(subtitle),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeInOut,
                  child: const Icon(Icons.expand_more),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: Visibility(
            visible: expanded,
            maintainState: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (due.isEmpty)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Text('Nothing due'),
                  ),
                if (pending.isNotEmpty) ...[
                  _sectionHeader('Pending'),
                  if (isToday)
                    Column(
                      children: [
                        for (var i = 0; i < pending.length; i++)
                          _draggablePendingTile(pending[i], i, pending),
                      ],
                    )
                  else
                    Column(
                      children: [
                        for (final r in pending)
                          _pendingTile(r, isToday: false),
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
            ),
          ),
        ),
        const Divider(height: 1),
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
                _daySection(i, today.add(Duration(days: i)), today),
            ],
          ),
        ),
      ],
    );
  }
}
