import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';

/// "Starts in 2h 15m" style label for a future moment (shared by gym
/// lives/events cards; the live card keeps its coarser variant).
String scheduledStartsInLabel(DateTime at, DateTime now) {
  final diff = at.difference(now);
  if (diff.isNegative || diff == Duration.zero) return 'Starting now';
  if (diff.inMinutes < 1) return 'Starts in <1m';
  if (diff.inMinutes < 60) return 'Starts in ${diff.inMinutes}m';
  if (diff.inHours < 48) {
    final h = diff.inHours;
    final m = diff.inMinutes.remainder(60);
    return m > 0 ? 'Starts in ${h}h ${m}m' : 'Starts in ${h}h';
  }
  return 'Starts in ${(diff.inMinutes / 1440).ceil()}d';
}

/// Ticking countdown text: rebuilds once a minute (and on [target] change),
/// self-cancelling on dispose so list cards never leak timers.
class CountdownLabel extends StatefulWidget {
  final DateTime target;
  final TextStyle? style;
  final bool showAbsolute;

  const CountdownLabel({
    super.key,
    required this.target,
    this.style,
    this.showAbsolute = true,
  });

  @override
  State<CountdownLabel> createState() => _CountdownLabelState();
}

class _CountdownLabelState extends State<CountdownLabel> {
  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void didUpdateWidget(covariant CountdownLabel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.target != widget.target) _now = DateTime.now();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = scheduledStartsInLabel(widget.target, _now);
    final text = widget.showAbsolute
        ? '$label · ${DateFormat.MMMd().add_jm().format(widget.target)}'
        : label;
    return Text(
      text,
      key: const ValueKey('countdown-label'),
      style: widget.style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Reminder toggle button used by scheduled live/event cards.
///
/// [reminderMinutes] null = not reminded; 0 = explicitly off (same visual
/// as unset, since RSVP creation defaults to 30 server-side).
class ReminderButton extends StatelessWidget {
  final bool reminded;
  final int? reminderMinutes;
  final bool busy;
  final VoidCallback? onTap;

  const ReminderButton({
    super.key,
    required this.reminded,
    this.reminderMinutes,
    this.busy = false,
    this.onTap,
  });

  String get _label {
    if (!reminded) return 'Remind me';
    final m = reminderMinutes;
    if (m == null || m == 0) return 'Reminded';
    if (m % (24 * 60) == 0) return 'Reminder ${m ~/ (24 * 60)}d before';
    if (m % 60 == 0) return 'Reminder ${m ~/ 60}h before';
    return 'Reminder ${m}m before';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (busy) {
      return const SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    if (reminded) {
      return Container(
        key: const ValueKey('reminder-button-on'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: cs.primary),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check, size: 12, color: cs.primary),
            const SizedBox(width: 4),
            Text(
              _label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: cs.primary,
              ),
            ),
          ],
        ),
      );
    }
    return GestureDetector(
      key: const ValueKey('reminder-button-off'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: cs.primary,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'Remind me',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: cs.onPrimary,
          ),
        ),
      ),
    );
  }
}

/// Sheets for picking how far before a scheduled item to remind.
/// Returns minutes (0 = off), or null when dismissed.
Future<int?> showReminderPicker(
  BuildContext context, {
  required String title,
  int current = 30,
}) {
  const options = <(int, String)>[
    (30, '30 minutes before'),
    (60, '1 hour before'),
    (1440, '1 day before'),
    (0, 'No reminder'),
  ];
  return showModalBottomSheet<int>(
    context: context,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetCtx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Remind me — $title',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          for (final (minutes, label) in options)
            ListTile(
              leading: Icon(
                minutes == 0 ? Icons.notifications_off_outlined : Icons.notifications_outlined,
                color: buddyGreenText(context),
              ),
              title: Text(label),
              trailing: minutes == current
                  ? Icon(Icons.check, color: buddyGreenText(context))
                  : null,
              onTap: () => Navigator.of(sheetCtx).pop(minutes),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
