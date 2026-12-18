import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/session.dart';
import '../providers/session_provider.dart';

const availabilityActivities = <(String, String)>[
  ('general', 'General'),
  ('yoga', 'Yoga'),
  ('meditation', 'Meditation'),
  ('strength', 'Strength'),
  ('cardio', 'Cardio'),
  ('weight_loss', 'Weight loss'),
  ('nutrition', 'Nutrition'),
  ('physio', 'Physiotherapy'),
  ('therapy', 'Therapy'),
  ('group', 'Group class'),
  ('other', 'Other'),
];

const availabilityModes = <(String, String)>[
  ('online', 'Online'),
  ('in_person', 'In person'),
  ('hybrid', 'Hybrid'),
];

const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Availability phase editor, shared by the trainer (self) and the gym console
/// (staff configuring a roster trainer). [username] null means yourself.
///
/// A phase is a weekly window that repeats between optional dates, carrying
/// the activity offered, session length, mode and optional listed rates. The
/// backend is the authority on who may edit whom.
class AvailabilityEditor extends ConsumerStatefulWidget {
  final String? username;
  final bool showList;

  const AvailabilityEditor({
    super.key,
    this.username,
    this.showList = true,
  });

  @override
  ConsumerState<AvailabilityEditor> createState() => _AvailabilityEditorState();
}

class _AvailabilityEditorState extends ConsumerState<AvailabilityEditor> {
  int _day = DateTime.now().weekday - 1;
  TimeOfDay _start = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 17, minute: 0);
  String _activity = 'general';
  String _mode = 'online';
  int _duration = 60;
  DateTime? _validFrom;
  DateTime? _validTo;
  final _memberRate = TextEditingController();
  final _guestRate = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _memberRate.dispose();
    _guestRate.dispose();
    super.dispose();
  }

  FutureProvider<List<AvailabilitySlot>> get _slotsProvider =>
      widget.username == null
          ? myAvailabilityProvider
          : trainerAvailabilityProvider(widget.username!);

  String _fmt(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime(bool start) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: start ? _start : _end,
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = picked;
      } else {
        _end = picked;
      }
    });
  }

  Future<void> _pickRangeDate(bool start) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (start ? _validFrom : _validTo) ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 730)),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _validFrom = picked;
      } else {
        _validTo = picked;
      }
    });
  }

  Future<void> _add() async {
    setState(() => _saving = true);
    final iso = DateFormat('yyyy-MM-dd');
    final payload = <String, dynamic>{
      'day_of_week': _day,
      'start_time': _fmt(_start),
      'end_time': _fmt(_end),
      'activity': _activity,
      'mode': _mode,
      'duration_minutes': _duration,
      if (_validFrom != null) 'valid_from': iso.format(_validFrom!),
      if (_validTo != null) 'valid_to': iso.format(_validTo!),
      if (_memberRate.text.trim().isNotEmpty)
        'member_rate': _memberRate.text.trim(),
      if (_guestRate.text.trim().isNotEmpty) 'guest_rate': _guestRate.text.trim(),
    };
    try {
      final repo = ref.read(sessionRepositoryProvider);
      if (widget.username == null) {
        await repo.createAvailabilitySlot(payload);
      } else {
        await repo.createTrainerAvailabilitySlot(widget.username!, payload);
      }
      ref.invalidate(_slotsProvider);
      if (!mounted) return;
      _memberRate.clear();
      _guestRate.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Availability added')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleException() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null) return;
    try {
      final repo = ref.read(sessionRepositoryProvider);
      final payload = {'date': DateFormat('yyyy-MM-dd').format(date)};
      final raw = widget.username == null
          ? await repo.toggleAvailabilityException(payload)
          : await repo.toggleTrainerAvailabilityException(
              widget.username!,
              payload,
            );
      ref.invalidate(_slotsProvider);
      if (!mounted) return;
      final active = raw['data'] is Map && raw['data']['active'] == true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            active
                ? '${DateFormat.MMMd().format(date)} marked unavailable'
                : '${DateFormat.MMMd().format(date)} reopened',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    }
  }

  Future<void> _deleteSlot(String slotId) async {
    try {
      await ref.read(sessionRepositoryProvider).deleteAvailabilitySlot(slotId);
      ref.invalidate(_slotsProvider);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final slotsAsync = ref.watch(_slotsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < 7; i++)
              ChoiceChip(
                label: Text(_dayNames[i], style: const TextStyle(fontSize: 11)),
                selected: _day == i,
                onSelected: (_) => setState(() => _day = i),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickTime(true),
                icon: const Icon(Icons.schedule, size: 14),
                label: Text(
                  'From ${_fmt(_start)}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickTime(false),
                icon: const Icon(Icons.schedule, size: 14),
                label: Text(
                  'To ${_fmt(_end)}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _activity,
                isDense: true,
                decoration: const InputDecoration(
                  labelText: 'Activity',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final (value, label) in availabilityActivities)
                    DropdownMenuItem(
                      value: value,
                      child: Text(label, style: const TextStyle(fontSize: 12)),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _activity = value ?? 'general'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _mode,
                isDense: true,
                decoration: const InputDecoration(
                  labelText: 'Mode',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final (value, label) in availabilityModes)
                    DropdownMenuItem(
                      value: value,
                      child: Text(label, style: const TextStyle(fontSize: 12)),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _mode = value ?? 'online'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: _duration,
                isDense: true,
                decoration: const InputDecoration(
                  labelText: 'Session length',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final minutes in const [30, 45, 60, 90, 120])
                    DropdownMenuItem(
                      value: minutes,
                      child: Text(
                        '$minutes min',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _duration = value ?? 60),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickRangeDate(true),
                icon: const Icon(Icons.date_range, size: 14),
                label: Text(
                  _validFrom == null
                      ? 'Phase from'
                      : DateFormat.MMMd().format(_validFrom!),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickRangeDate(false),
                icon: const Icon(Icons.date_range, size: 14),
                label: Text(
                  _validTo == null
                      ? 'Phase to'
                      : DateFormat.MMMd().format(_validTo!),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
        if (_validFrom != null || _validTo != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => setState(() {
                _validFrom = null;
                _validTo = null;
              }),
              child: const Text(
                'Clear date range',
                style: TextStyle(fontSize: 11),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _memberRate,
                keyboardType: TextInputType.number,
                style: const TextStyle(fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'Member rate (optional)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _guestRate,
                keyboardType: TextInputType.number,
                style: const TextStyle(fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'Guest rate (optional)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _saving ? null : _add,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add availability'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: _toggleException,
              child: const Text(
                'Skip a day',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        if (widget.showList) ...[
          const SizedBox(height: 16),
          Text(
            'Current phases',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          slotsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (e, _) => Text(
              'Could not load availability.',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            data: (slots) {
              if (slots.isEmpty) {
                return Text(
                  'No availability set yet.',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                );
              }
              return Column(
                children: [
                  for (final slot in slots)
                    _SlotTile(
                      slot: slot,
                      onDelete:
                          widget.username == null ? () => _deleteSlot(slot.id) : null,
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

class _SlotTile extends StatelessWidget {
  final AvailabilitySlot slot;
  final VoidCallback? onDelete;

  const _SlotTile({required this.slot, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final parts = <String>[
      '${_dayNames[slot.dayOfWeek.clamp(0, 6)]} ${slot.startTime}–${slot.endTime}',
      slot.activityLabel.isNotEmpty ? slot.activityLabel : slot.activity,
      slot.modeLabel.isNotEmpty ? slot.modeLabel : slot.mode,
      '${slot.durationMinutes}m',
      if (slot.validFrom != null || slot.validTo != null)
        '${slot.validFrom ?? '…'} → ${slot.validTo ?? '…'}',
      if (slot.memberRate != null) 'member ${slot.memberRate}',
      if (slot.guestRate != null) 'guest ${slot.guestRate}',
    ];
    return Card(
      color: BuddyColors.surface,
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10),
        title: Text(
          parts.first,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: cs.onSurface,
          ),
        ),
        subtitle: Text(
          parts.skip(1).join(' · '),
          style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
        ),
        trailing: onDelete == null
            ? null
            : IconButton(
                icon: const Icon(Icons.delete_outline, size: 16),
                onPressed: onDelete,
                tooltip: 'Remove',
              ),
      ),
    );
  }
}
