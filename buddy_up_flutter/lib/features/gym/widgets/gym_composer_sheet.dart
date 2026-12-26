import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../feed/screens/post_composer_screen.dart';
import '../providers/gym_manage_provider.dart';

/// The activity types the schedule-post endpoint accepts.
const List<String> _activityTypes = [
  'yoga',
  'hiit',
  'strength',
  'cardio',
  'live_stream',
  'workshop',
  'event',
  'session',
  'other',
];

/// One gym composer for every post type: feed post, schedule update, event or
/// live. Replaces the per-surface sheets and the inline composer hack in the
/// gym console.
Future<void> showGymComposer(
  BuildContext context, {
  required String slug,
  required String gymId,
  required String gymName,
  String initialType = 'post',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => GymComposerSheet(
      slug: slug,
      gymId: gymId,
      gymName: gymName,
      initialType: initialType,
    ),
  );
}

class GymComposerSheet extends ConsumerStatefulWidget {
  final String slug;
  final String gymId;
  final String gymName;
  final String initialType;

  const GymComposerSheet({
    super.key,
    required this.slug,
    required this.gymId,
    required this.gymName,
    this.initialType = 'post',
  });

  @override
  ConsumerState<GymComposerSheet> createState() => _GymComposerSheetState();
}

class _GymComposerSheetState extends ConsumerState<GymComposerSheet> {
  late String _type = widget.initialType;

  static const _types = <(String, String, IconData)>[
    ('post', 'Post', Icons.edit_outlined),
    ('schedule', 'Schedule', Icons.event_note_outlined),
    ('event', 'Event', Icons.event_outlined),
    ('live', 'Live', Icons.sensors_outlined),
  ];

  Future<void> _createSchedule(Map<String, dynamic> payload) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await ref
          .read(gymSchedulePostActionsProvider)
          .create(widget.slug, payload);
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Schedule update posted.')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not post that update.')),
      );
    }
  }

  void _openRoute(String route) {
    Navigator.of(context).pop();
    context.push(route);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: cs.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final (value, label, icon) in _types) ...[
                    ChoiceChip(
                      avatar: Icon(icon, size: 14),
                      label: Text(label, style: const TextStyle(fontSize: 11)),
                      selected: _type == value,
                      onSelected: (_) => setState(() => _type = value),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (_type == 'post')
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.7,
                child: PostComposerScreen(
                  gymId: widget.gymId,
                  gymName: widget.gymName,
                  onPostCreated: () => Navigator.of(context).pop(),
                ),
              )
            else if (_type == 'schedule')
              SizedBox(
                height: 460,
                child: _SchedulePostForm(onSubmit: _createSchedule),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      _type == 'event'
                          ? Icons.event_outlined
                          : Icons.sensors_outlined,
                      size: 36,
                      color: buddyGreenText(context),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _type == 'event'
                          ? 'Create an event for ${widget.gymName}'
                          : 'Go live for ${widget.gymName}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: cs.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _type == 'event'
                          ? 'The event wizard opens with this gym preselected.'
                          : 'The live room opens with this gym preselected.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _openRoute(
                        _type == 'event'
                            ? '/marketplace/events/create?gymId=${widget.gymId}'
                            : '/lives/create?gymId=${widget.gymId}',
                      ),
                      icon: Icon(
                        _type == 'event' ? Icons.add : Icons.sensors,
                      ),
                      label: Text(
                        _type == 'event'
                            ? 'Open event wizard'
                            : 'Open live setup',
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

/// The schedule-post form. Pops with its payload by default; hosted inside
/// [GymComposerSheet] it calls [onSubmit] instead so the sheet owns the request.
class _SchedulePostForm extends StatefulWidget {
  final void Function(Map<String, dynamic>)? onSubmit;

  const _SchedulePostForm({this.onSubmit});

  @override
  State<_SchedulePostForm> createState() => _SchedulePostFormState();
}

class _SchedulePostFormState extends State<_SchedulePostForm> {
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  String _activity = 'other';
  DateTime? _start;
  DateTime? _end;

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pick(bool isStart) async {
    final base = isStart ? _start : _end;
    final date = await showDatePicker(
      context: context,
      initialDate: base ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
    );
    if (!mounted) return;
    final picked = DateTime(
      date.year,
      date.month,
      date.day,
      time?.hour ?? 8,
      time?.minute ?? 0,
    );
    setState(() {
      if (isStart) {
        _start = picked;
      } else {
        _end = picked;
      }
    });
  }

  void _submit() {
    final payload = <String, dynamic>{
      if (_titleController.text.trim().isNotEmpty)
        'title': _titleController.text.trim(),
      'content': _contentController.text.trim(),
      'activity_type': _activity,
      'location_mode': 'in_house',
      // Local time is sent as a UTC instant; the backend stores whatever it is
      // given and the gym's timezone is a property of the gym, not this form.
      if (_start != null) 'start_time': _start!.toUtc().toIso8601String(),
      if (_end != null) 'end_time': _end!.toUtc().toIso8601String(),
    };
    if (widget.onSubmit != null) {
      widget.onSubmit!(payload);
    } else {
      Navigator.pop(context, payload);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        const Text(
          'Post schedule update',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _titleController,
          style: const TextStyle(fontSize: 15),
          decoration: const InputDecoration(labelText: 'Title (optional)'),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _activity,
          decoration: const InputDecoration(labelText: 'Activity type'),
          items: [
            for (final type in _activityTypes)
              DropdownMenuItem(
                value: type,
                child: Text(
                  type.replaceAll('_', ' '),
                  style: const TextStyle(fontSize: 14),
                ),
              ),
          ],
          onChanged: (value) => setState(() => _activity = value ?? 'other'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pick(true),
                icon: const Icon(Icons.schedule, size: 14),
                label: Text(
                  _start == null
                      ? 'Start'
                      : DateFormat.MMMd().add_jm().format(_start!),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pick(false),
                icon: const Icon(Icons.schedule, size: 14),
                label: Text(
                  _end == null ? 'End' : DateFormat.MMMd().add_jm().format(_end!),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _contentController,
          maxLines: 3,
          style: const TextStyle(fontSize: 15),
          decoration: const InputDecoration(
            labelText: "What's the schedule update?",
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('Post'),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ],
    );
  }
}
