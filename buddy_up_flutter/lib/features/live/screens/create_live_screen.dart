import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/live_provider.dart';
import '../../../core/utils/constants.dart';
import '../widgets/start_live_error.dart';
import '../../../shared/widgets/input.dart';
import '../../../shared/navigation/main_header.dart';

class CreateLiveScreen extends ConsumerStatefulWidget {
  /// When set (gym page "New live"), the live is created attached to the gym.
  final String? gymId;
  const CreateLiveScreen({super.key, this.gymId});

  @override
  ConsumerState<CreateLiveScreen> createState() => _CreateLiveScreenState();
}

class _CreateLiveScreenState extends ConsumerState<CreateLiveScreen> {
  final _titleController = TextEditingController();
  final _audienceNoteController = TextEditingController();
  final _feeController = TextEditingController();
  String _liveType = 'open_sweat';
  String _mediaMode = 'host_video';
  String _category = 'strength';
  String _access = 'public';
  String _recordingConsent = 'auto_record';
  bool _isSubmitting = false;
  bool _scheduled = false;
  DateTime? _scheduleDate;
  TimeOfDay? _scheduleTime;

  @override
  void dispose() {
    _titleController.dispose();
    _audienceNoteController.dispose();
    _feeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MainAppBar(
        title: 'Go Live',
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submit,
              child: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_scheduled ? 'Schedule' : 'Start'),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Instant vs planned lives — the backend accepts `scheduled_for`
            // and creates the live with status=scheduled (web parity).
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Text('Start now'),
                    selected: !_scheduled,
                    onSelected: (_) => setState(() => _scheduled = false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    label: const Text('Schedule for later'),
                    selected: _scheduled,
                    onSelected: (_) => setState(() => _scheduled = true),
                  ),
                ),
              ],
            ),
            if (_scheduled) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final now = DateTime.now();
                        final date = await showDatePicker(
                          context: context,
                          initialDate: _scheduleDate ?? now,
                          firstDate: now,
                          lastDate: now.add(const Duration(days: 365)),
                        );
                        if (date != null) setState(() => _scheduleDate = date);
                      },
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text(
                        _scheduleDate == null
                            ? 'Pick date'
                            : '${_scheduleDate!.day}/${_scheduleDate!.month}/${_scheduleDate!.year}',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final time = await showTimePicker(
                          context: context,
                          initialTime: _scheduleTime ?? TimeOfDay.now(),
                        );
                        if (time != null) setState(() => _scheduleTime = time);
                      },
                      icon: const Icon(Icons.access_time, size: 16),
                      label: Text(
                        _scheduleTime == null
                            ? 'Pick time'
                            : _scheduleTime!.format(context),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            BuddyInput(
              label: 'Live title',
              controller: _titleController,
              hint: 'e.g. Evening strength session',
            ),
            const SizedBox(height: 12),
            BuddyInput(
              label: 'Audience prompt (optional)',
              controller: _audienceNoteController,
              hint: 'e.g. Ask questions in the chat or follow along…',
              maxLines: 2,
            ),
            const SizedBox(height: 18),
            Text(
              'Audio and video',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mode in const {
                  'audio_only': 'Audio only',
                  'host_video': 'Host video',
                  'speaker_stage': 'Approved speakers can use mic or camera',
                  'everyone_av': 'Everyone can use mic and camera',
                }.entries)
                  ChoiceChip(
                    label: Text(mode.value),
                    selected: _mediaMode == mode.key,
                    onSelected: (_) => setState(() => _mediaMode = mode.key),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Live Type',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _typeChip('open_sweat', 'Open Sweat'),
                _typeChip('buddy_circle', 'Buddy Circle'),
                _typeChip('gym_live', 'Gym Live'),
                _typeChip('pt_session_live', 'PT Session'),
                _typeChip('random_drop', 'Random Drop'),
                _typeChip('practitioner_live', 'Practitioner'),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Category',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: liveCategories
                  .map(
                    (c) => ChoiceChip(
                      label: Text(
                        c.replaceAll('_', ' ')[0].toUpperCase() +
                            c.replaceAll('_', ' ').substring(1),
                      ),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                      selectedColor: Theme.of(context).colorScheme.primary,
                      labelStyle: TextStyle(
                        color: _category == c
                            ? Theme.of(context).colorScheme.onPrimary
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 20),
            Text(
              'Access',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: ['public', 'buddies', 'private'].map((t) {
                final isActive = _access == t;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(t[0].toUpperCase() + t.substring(1)),
                      selected: isActive,
                      onSelected: (_) => setState(() => _access = t),
                      selectedColor: Theme.of(context).colorScheme.primary,
                      labelStyle: TextStyle(
                        color: isActive
                            ? Theme.of(context).colorScheme.onPrimary
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            Text(
              'Entry Fee (optional)',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _feeController,
                    keyboardType: TextInputType.number,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 13,
                    ),
                    decoration: InputDecoration(
                      hintText: '0',
                      hintStyle: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      labelStyle: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      border: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Dumbbells',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Recording Consent',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            _consentOption(
              'auto_record',
              'Publish the replay',
              'This live is recorded and saved as a replay everyone can watch.',
            ),
            const SizedBox(height: 8),
            _consentOption(
              'opt_out',
              'Private master',
              'No public replay is published. Moderators keep a private recording to review this live — it is never shown to anyone.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _consentOption(String value, String title, String subtitle) {
    final cs = Theme.of(context).colorScheme;
    final isActive = _recordingConsent == value;
    return InkWell(
      onTap: () => setState(() => _recordingConsent = value),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isActive
              ? cs.primary.withValues(alpha: 0.1)
              : cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive ? cs.primary : cs.outlineVariant,
            width: 2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: isActive ? cs.primary : cs.onSurface,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _typeChip(String value, String label) {
    final isActive = _liveType == value;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: isActive,
      onSelected: (_) => setState(() => _liveType = value),
      selectedColor: Theme.of(context).colorScheme.primary,
      labelStyle: TextStyle(
        color: isActive
            ? Theme.of(context).colorScheme.onPrimary
            : Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }

  Future<void> _submit() async {
    if (_titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a title before starting your live.')),
      );
      return;
    }
    DateTime? scheduledFor;
    if (_scheduled) {
      if (_scheduleDate == null || _scheduleTime == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Pick a date and time for your live.'),
            ),
          );
        }
        return;
      }
      final d = _scheduleDate!;
      final t = _scheduleTime!;
      scheduledFor = DateTime(d.year, d.month, d.day, t.hour, t.minute);
      if (scheduledFor.isBefore(DateTime.now())) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pick a time in the future.')),
          );
        }
        return;
      }
    }
    setState(() => _isSubmitting = true);
    try {
      final repo = ref.read(liveRepositoryProvider);
      final fee = int.tryParse(_feeController.text.trim()) ?? 0;
      final data = {
        'title': _titleController.text.trim(),
        if (_audienceNoteController.text.trim().isNotEmpty)
          'audience_note': _audienceNoteController.text.trim(),
        'live_type': _liveType,
        'media_mode': _liveType == 'audio' ? 'audio_only' : _mediaMode,
        'category': _category,
        'access': _access,
        'recording_consent': _recordingConsent,
        if (widget.gymId != null && widget.gymId!.isNotEmpty)
          'gym_id': widget.gymId,
        if (fee > 0) 'artifact_fee': {'dumbbell': fee},
        if (scheduledFor != null)
          'scheduled_for': scheduledFor.toUtc().toIso8601String(),
      };
      final raw = await repo.startLive(data);
      if (mounted) {
        final payload = raw is Map && raw['data'] is Map
            ? Map<String, dynamic>.from(raw['data'] as Map)
            : <String, dynamic>{};
        final live = payload['live'] is Map
            ? Map<String, dynamic>.from(payload['live'] as Map)
            : const <String, dynamic>{};
        final liveId = live['id']?.toString() ?? '';
        if (liveId.isEmpty) {
          throw const FormatException(
            'The server did not return the new live.',
          );
        }
        Navigator.of(context).pop();
        context.push('/lives/$liveId');
      }
    } catch (e) {
      if (mounted) {
        showStartLiveError(context, e, fallback: 'Could not start this live.');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }
}
