import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/input.dart';
import '../models/routine_schedule.dart';
import '../providers/routines_provider.dart';

/// Create/edit a routine — mirrors the web's routine editor field-for-field:
/// the type picker, the day chips, reminder minutes, tracking source and the
/// target. A blank create is a rare case here; everything else edits.
class RoutineEditorScreen extends ConsumerStatefulWidget {
  final String? routineId;

  /// Prefill type for the create route (`/routines/create?type=walk`),
  /// set by the Routines quick-add picker. Ignored when editing.
  final String? initialType;

  const RoutineEditorScreen({super.key, this.routineId, this.initialType});

  @override
  ConsumerState<RoutineEditorScreen> createState() =>
      _RoutineEditorScreenState();
}

class _RoutineEditorScreenState extends ConsumerState<RoutineEditorScreen> {
  static const _types = [
    ('walk', 'Walk', Icons.directions_walk),
    ('run', 'Run', Icons.directions_run),
    ('cycle', 'Cycle', Icons.directions_bike),
    ('hike', 'Hike', Icons.terrain),
    ('workout', 'Workout', LucideIcons.dumbbell),
    ('gym', 'Gym', Icons.warehouse_outlined),
    ('other', 'Other', Icons.more_horiz),
  ];

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  late final TextEditingController _nameController;
  late final TextEditingController _customNameController;
  late final TextEditingController _targetController;
  late final TextEditingController _unitController;
  String? _timeOfDay; // "HH:mm" from the time picker
  int? _monthOfYear;
  int? _dayOfMonth;
  List<String> _holidayDates = const [];
  List<String> _specialDates = const [];

  String _type = 'walk';
  List<int> _daysSelected = const [0, 2, 4]; // Mon, Wed, Fri
  List<int> _reminders = const [15];
  String _reminderMode = 'ping';
  String _activation = 'week';
  String _tracking = 'app';
  String _visibility = 'private';
  bool _seekingPartner = false;
  int? _targetDay;

  bool get _isEditing => widget.routineId != null;
  bool _prefilled = false;

  /// Sensible target/unit per type for a fresh routine (mirrors the
  /// quick-add picker defaults in routines_screen).
  static const _typeDefaults = <String, (int, String)>{
    'walk': (5000, 'steps'),
    'run': (5, 'km'),
    'cycle': (10, 'km'),
    'hike': (5, 'km'),
    'workout': (30, 'min'),
    'gym': (4, 'sessions'),
    'other': (10, 'min'),
  };

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _customNameController = TextEditingController();
    _targetController = TextEditingController(text: '30');
    _unitController = TextEditingController(text: 'min');
    // canSave depends on the custom-name text (required for 'other');
    // without a listener the Save button never enables while typing.
    _customNameController.addListener(_onCustomNameChanged);

    final initial = widget.initialType;
    if (!_isEditing && initial != null && _types.any((t) => t.$1 == initial)) {
      _type = initial;
      final defaults = _typeDefaults[initial];
      if (defaults != null) {
        _targetController.text = '${defaults.$1}';
        _unitController.text = defaults.$2;
      }
      _daysSelected = List<int>.generate(7, (i) => i);
      _reminders = const [];
    }

    if (_isEditing && ref.read(routinesProvider).routines.isEmpty) {
      Future.microtask(() => ref.read(routinesProvider.notifier).load());
    }
    if (_isEditing && ref.read(routinesProvider).routines.isNotEmpty) {
      _tryPrefill();
    }
  }

  void _onCustomNameChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant RoutineEditorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.routineId != widget.routineId) {
      _prefilled = false;
      _tryPrefill();
    }
  }

  /// Prefill from the loaded routine list. Safe to call repeatedly: it
  /// no-ops until the routine is in the list (e.g. after the async load
  /// kicked off in initState lands on a revisit).
  void _tryPrefill() {
    if (_prefilled || !_isEditing) return;
    final exists = ref
        .read(routinesProvider)
        .routines
        .any((r) => r.id == widget.routineId);
    if (!exists) return;
    _prefill();
    _prefilled = true;
    if (mounted) setState(() {});
  }

  void _prefill() {
    final routine = ref
        .read(routinesProvider)
        .routines
        .firstWhere(
          (r) => r.id == widget.routineId,
          orElse: () => throw StateError('Routine not in list'),
        );
    _type = routine.type;
    _customNameController.text = routine.customName;
    _nameController.text = routine.name;
    _targetController.text = '${routine.target}';
    _unitController.text = routine.unit;
    _daysSelected = List<int>.from(routine.days);
    _reminders = List<int>.from(routine.reminderMinutes);
    _reminderMode = routine.reminderMode;
    _activation = routine.activation;
    _tracking = routine.tracking;
    _visibility = routine.visibility;
    _seekingPartner = routine.seekingPartner;
    _targetDay = routine.targetDay;
    _monthOfYear = routine.monthOfYear;
    _dayOfMonth = routine.dayOfMonth;
    _holidayDates = List<String>.from(routine.holidayDates);
    _specialDates = List<String>.from(routine.specialDates);
    final t = routine.timeOfDay ?? '';
    _timeOfDay = t.length >= 5 ? t.substring(0, 5) : (t.isEmpty ? null : t);
  }

  @override
  void dispose() {
    _customNameController.removeListener(_onCustomNameChanged);
    _nameController.dispose();
    _customNameController.dispose();
    _targetController.dispose();
    _unitController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final target = int.tryParse(_targetController.text.trim()) ?? 30;
    final customName = _customNameController.text.trim();
    final name = _nameController.text.trim();

    final ok = await ref
        .read(routinesProvider.notifier)
        .createOrUpdate(
          existingId: widget.routineId,
          type: _type,
          customName: _type == 'other' ? customName : '',
          name: name,
          target: target,
          unit: _unitController.text.trim().isEmpty
              ? 'min'
              : _unitController.text.trim(),
          days: _daysSelected,
          targetDay: _activation == 'holiday' ? _targetDay : null,
          timeOfDay: _timeOfDay,
          reminderMinutes: _reminders,
          reminderMode: _reminderMode,
          activation: _activation,
          tracking: _tracking,
          visibility: _visibility,
          seekingPartner: _seekingPartner,
          monthOfYear: _monthOfYear,
          dayOfMonth: _dayOfMonth,
          holidayDates: _holidayDates,
          specialDates: _specialDates,
        );
    if (ok && mounted) {
      context.pop();
    } else if (mounted) {
      final message =
          ref.read(routinesProvider).error ?? 'Could not save that routine.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  TimeOfDay _initialTime() {
    final t = _timeOfDay;
    if (t != null) {
      final parts = t.split(':');
      final h = parts.isNotEmpty ? int.tryParse(parts[0]) : null;
      final m = parts.length > 1 ? int.tryParse(parts[1]) : null;
      if (h != null && m != null) return TimeOfDay(hour: h, minute: m);
    }
    return const TimeOfDay(hour: 7, minute: 0);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _initialTime(),
    );
    if (picked == null) return;
    setState(
      () => _timeOfDay =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}',
    );
  }

  Future<void> _addHolidayDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 20),
      lastDate: DateTime(now.year + 20),
      helpText: 'Add holiday date',
    );
    if (picked == null) return;
    final value = routineMonthDay(picked);
    if (!_holidayDates.contains(value)) {
      setState(() {
        _holidayDates = [..._holidayDates, value]..sort();
        _targetDay = null;
      });
    }
  }

  Future<void> _addSpecialDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 20),
      helpText: 'Add special date',
    );
    if (picked == null) return;
    final value = routineIsoDate(picked);
    if (!_specialDates.contains(value)) {
      setState(() => _specialDates = [..._specialDates, value]..sort());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isEditing && !_prefilled) {
      ref.listen(routinesProvider, (_, next) {
        if (next.routines.any((r) => r.id == widget.routineId)) {
          _tryPrefill();
        }
      });
    }
    final activationOk = switch (_activation) {
      'month' => _monthOfYear != null,
      'holiday' => _holidayDates.isNotEmpty || _targetDay != null,
      'special' => _specialDates.isNotEmpty,
      _ => _daysSelected.isNotEmpty,
    };
    final canSave =
        activationOk &&
        (_type == 'other'
            ? _customNameController.text.trim().isNotEmpty
            : true);
    // Singleton rule (mirrors the server): one active routine per built-in
    // type; 'other' is exempt. Disabled only on create.
    final takenTypes = _isEditing
        ? const <String>{}
        : ref
              .watch(routinesProvider)
              .routines
              .where((r) => r.isActive && r.type != 'other')
              .map((r) => r.type)
              .toSet();

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit routine' : 'New routine'),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await ref
                    .read(routinesProvider.notifier)
                    .deleteRoutine(widget.routineId!);
                if (context.mounted) context.pop();
              },
            ),
          TextButton(
            onPressed: canSave ? _save : null,
            child: const Text('Save'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'What kind of session is this?',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 16),
          const Text(
            'Who can discover this routine?',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'private',
                label: Text('Private'),
                icon: Icon(Icons.lock_outline),
              ),
              ButtonSegment(
                value: 'public',
                label: Text('Public'),
                icon: Icon(Icons.public),
              ),
            ],
            selected: {_visibility},
            onSelectionChanged: (value) =>
                setState(() => _visibility = value.first),
          ),
          SwitchListTile.adaptive(
            title: const Text('Looking for a partner'),
            subtitle: const Text(
              'Buddies can find this routine and join as accountability '
              'partners, even when it is private.',
            ),
            value: _seekingPartner,
            onChanged: (v) => setState(() => _seekingPartner = v),
            activeThumbColor: BuddyColors.green,
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (type, label, icon) in _types)
                Builder(
                  builder: (chipContext) {
                    final disabled =
                        type != 'other' && takenTypes.contains(type);
                    final chip = ChoiceChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 16),
                          const SizedBox(width: 6),
                          Text(label),
                          if (disabled) ...[
                            const SizedBox(width: 6),
                            const Text(
                              'Already added',
                              style: TextStyle(fontSize: 11),
                            ),
                          ],
                        ],
                      ),
                      selected: _type == type,
                      onSelected: disabled
                          ? null
                          : (_) => setState(() => _type = type),
                      selectedColor: BuddyColors.green.withValues(alpha: 0.25),
                      labelPadding: EdgeInsets.zero,
                    );
                    return disabled && !_isEditing
                        ? Tooltip(message: 'Already added', child: chip)
                        : chip;
                  },
                ),
            ],
          ),
          const SizedBox(height: 24),
          if (_type == 'other') ...[
            BuddyInput(
              label: 'Name',
              hint: 'e.g. Cold shower',
              controller: _customNameController,
            ),
            const SizedBox(height: 16),
          ] else ...[
            BuddyInput(
              label: 'Custom name (optional)',
              hint: 'Leave blank to use the type label',
              controller: _nameController,
            ),
            const SizedBox(height: 16),
          ],
          Row(
            children: [
              Expanded(
                child: BuddyInput(
                  label: 'Target',
                  controller: _targetController,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: BuddyInput(
                  label: 'Unit',
                  controller: _unitController,
                  hint: 'min / reps / km / sets',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'When should it happen?',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'week', label: Text('Weekly')),
              ButtonSegment(value: 'month', label: Text('Monthly')),
              ButtonSegment(value: 'holiday', label: Text('Holiday')),
              ButtonSegment(value: 'special', label: Text('Special days')),
            ],
            selected: {_activation},
            onSelectionChanged: (value) =>
                setState(() => _activation = value.first),
          ),
          const SizedBox(height: 12),
          if (_activation == 'week') ...[
            const Text(
              'Days',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 8),
            _weekdayChips(),
          ] else if (_activation == 'month') ...[
            DropdownButtonFormField<int?>(
              initialValue: _monthOfYear,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Month',
              ),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Select month'),
                ),
                for (var m = 1; m <= 12; m++)
                  DropdownMenuItem(
                    value: m,
                    child: Text('${_monthNames[m - 1]} ($m)'),
                  ),
              ],
              onChanged: (v) => setState(() => _monthOfYear = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              initialValue: _dayOfMonth,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Day of month',
              ),
              items: [
                const DropdownMenuItem(value: null, child: Text('Every day')),
                for (var d = 1; d <= 31; d++)
                  DropdownMenuItem(value: d, child: Text('Day $d')),
              ],
              onChanged: (v) => setState(() => _dayOfMonth = v),
            ),
            const SizedBox(height: 12),
            Text(
              _monthOfYear != null
                  ? 'on these weekdays in ${_monthNames[_monthOfYear! - 1]}'
                  : 'on these weekdays',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            _weekdayChips(),
          ] else if (_activation == 'holiday') ...[
            OutlinedButton.icon(
              onPressed: _addHolidayDate,
              icon: const Icon(Icons.add),
              label: const Text('Add holiday date'),
            ),
            if (_holidayDates.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in _holidayDates)
                    Chip(
                      label: Text(d),
                      onDeleted: () => setState(
                        () => _holidayDates = _holidayDates
                            .where((e) => e != d)
                            .toList(),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              initialValue: _targetDay,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Day of the month',
              ),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Every holiday'),
                ),
                for (var d = 1; d <= 31; d++)
                  DropdownMenuItem(value: d, child: Text('Day $d')),
              ],
              onChanged: (v) => setState(() => _targetDay = v),
            ),
          ] else if (_activation == 'special') ...[
            OutlinedButton.icon(
              onPressed: _addSpecialDate,
              icon: const Icon(Icons.add),
              label: const Text('Add special date'),
            ),
            if (_specialDates.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in _specialDates)
                    Chip(
                      label: Text(d),
                      onDeleted: () => setState(
                        () => _specialDates = _specialDates
                            .where((e) => e != d)
                            .toList(),
                      ),
                    ),
                ],
              ),
            ],
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule_outlined),
                  title: const Text('Time of day'),
                  subtitle: Text(_timeOfDay ?? 'Not set'),
                  trailing: _timeOfDay == null
                      ? null
                      : IconButton(
                          tooltip: 'Clear time',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setState(() => _timeOfDay = null),
                        ),
                  onTap: _pickTime,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ReminderPicker(
                  selected: _reminders,
                  onChanged: (r) => setState(() => _reminders = r),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'ping',
                label: Text('Quiet ping'),
                icon: Icon(Icons.notifications_none),
              ),
              ButtonSegment(
                value: 'alarm',
                label: Text('Alarm'),
                icon: Icon(Icons.alarm),
              ),
            ],
            selected: {_reminderMode},
            onSelectionChanged: (value) =>
                setState(() => _reminderMode = value.first),
          ),
          const SizedBox(height: 24),
          const Text(
            'How will you track it?',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 8),
          SwitchListTile.adaptive(
            title: const Text('Log manually'),
            subtitle: const Text(
              'For things the app cannot observe — cold showers, mobility, '
              'off-app training. Tap to check in by hand each time.',
            ),
            value: _tracking == 'manual',
            onChanged: (v) => setState(() => _tracking = v ? 'manual' : 'app'),
            activeThumbColor: BuddyColors.green,
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: canSave ? _save : null,
            icon: const Icon(Icons.check_rounded),
            label: Text(_isEditing ? 'Save changes' : 'Create routine'),
            style: FilledButton.styleFrom(
              backgroundColor: BuddyColors.green,
              foregroundColor: Theme.of(context).colorScheme.surface,
              minimumSize: const Size.fromHeight(52),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _weekdayChips() {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (var i = 0; i < 7; i++) ...[
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i == 6 ? 0 : 6),
              child: GestureDetector(
                onTap: () => setState(() {
                  _daysSelected =
                      _daysSelected.contains(i)
                            ? _daysSelected.where((d) => d != i).toList()
                            : [..._daysSelected, i]
                        ..sort();
                }),
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _daysSelected.contains(i)
                        ? BuddyColors.green
                        : cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _days[i],
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _daysSelected.contains(i)
                          ? Theme.of(context).colorScheme.surface
                          : cs.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ReminderPicker extends StatelessWidget {
  final List<int> selected;
  final ValueChanged<List<int>> onChanged;

  const _ReminderPicker({required this.selected, required this.onChanged});

  static const _options = [5, 15, 30, 60, 120];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Reminder',
          style: TextStyle(
            fontSize: 13,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final minutes in _options)
              FilterChip(
                label: Text('${minutes}m'),
                selected: selected.contains(minutes),
                onSelected: (on) {
                  if (on) {
                    onChanged([...selected, minutes]..sort());
                  } else {
                    onChanged(selected.where((m) => m != minutes).toList());
                  }
                },
                selectedColor: BuddyColors.green.withValues(alpha: 0.25),
                labelPadding: EdgeInsets.zero,
                backgroundColor: cs.surfaceContainerHighest,
              ),
          ],
        ),
      ],
    );
  }
}
