import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/routine.dart';
import '../../analytics/widgets/activity_capture_sheet.dart';
import '../models/routine_schedule.dart';
import '../providers/routines_provider.dart';
import '../../../core/offline/local_notes.dart';
import '../../../core/offline/log_sync.dart';

const _moods = [
  (emoji: '😄', label: 'great'),
  (emoji: '🙂', label: 'good'),
  (emoji: '😐', label: 'okay'),
  (emoji: '🙁', label: 'low'),
  (emoji: '😞', label: 'bad'),
];

String? _moodLabelForEmoji(String? emoji) {
  if (emoji == null) return null;
  for (final m in _moods) {
    if (m.emoji == emoji) return m.label;
  }
  return emoji;
}

Color _moodColorFor(String label) => switch (label) {
  'great' => BuddyColors.green,
  'good' => const Color(0xFF009688),
  'okay' => const Color(0xFFFFB300),
  'low' => const Color(0xFFFF7043),
  'bad' => const Color(0xFFE53935),
  _ => Colors.grey,
};

({String emoji, String label, Color color}) _moodInfoFor(String? stored) {
  final value = stored?.trim() ?? '';
  if (value.isEmpty) {
    return (emoji: '😐', label: 'no mood', color: Colors.grey);
  }
  for (final m in _moods) {
    if (m.emoji == value || m.label == value.toLowerCase()) {
      return (emoji: m.emoji, label: m.label, color: _moodColorFor(m.label));
    }
  }
  return (emoji: '😐', label: value, color: Colors.grey);
}

/// Captured-but-not-yet-uploaded media queued in the composer.
typedef _PendingMedia =
    ({String kind, String filePath, int? durationMs, LogSyncMode syncMode});

/// Day journal for the "Logs & notes" segment: date strip + calendar,
/// mood faces, thoughts, capture buttons, saved entry cards (one entry per
/// save — a day can hold several), and a "Logs" section listing the
/// routine check-ins logged on the selected day.
class DayJournal extends ConsumerStatefulWidget {
  final RoutinesState state;

  const DayJournal({super.key, required this.state});

  @override
  ConsumerState<DayJournal> createState() => _DayJournalState();
}

class _DayJournalState extends ConsumerState<DayJournal> {
  late DateTime _date;
  late DateTime _stripStart;
  final TextEditingController _textController = TextEditingController();
  String? _mood;
  List<DayLogEntry> _entries = const [];
  List<LocalNote> _localNotes = const [];
  final List<_PendingMedia> _pendingMedia = [];
  bool _loading = false;
  bool _saving = false;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    final today = _day(DateTime.now());
    _date = today;
    _stripStart = today;
    Future.microtask(_loadEntries);
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  List<DayLogEntry> _sortedEntries(List<DayLogEntry> entries) {
    final decorated = [
      for (var i = 0; i < entries.length; i++) (i, entries[i]),
    ];
    DateTime? stamp(DayLogEntry e) =>
        DateTime.tryParse(e.createdAt ?? '')?.toLocal() ??
        DateTime.tryParse(e.updatedAt ?? '')?.toLocal();
    decorated.sort((a, b) {
      final sa = stamp(a.$2);
      final sb = stamp(b.$2);
      if (sa != null && sb != null) {
        final byTime = sb.compareTo(sa);
        if (byTime != 0) return byTime;
      }
      return a.$1.compareTo(b.$1);
    });
    return [for (final d in decorated) d.$2];
  }

  Future<void> _loadEntries() async {
    setState(() => _loading = true);
    final notifier = ref.read(routinesProvider.notifier);
    final entries = await notifier.getDayLogEntries(_date);
    final localNotes = await notifier.localNotesForDate(_date);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _entries = _sortedEntries(entries);
      _localNotes = localNotes;
    });
  }

  Future<void> _selectDate(DateTime date) async {
    final selected = _day(date);
    final today = _day(DateTime.now());
    final stripEnd = _stripStart.add(const Duration(days: 6));
    final insideStrip =
        !selected.isBefore(_stripStart) && !selected.isAfter(stripEnd);
    setState(() {
      _date = selected;
      if (!insideStrip) _stripStart = journalStripStartFor(selected, today);
      _mood = null;
      _textController.clear();
      _pendingMedia.clear();
      _entries = const [];
      _localNotes = const [];
    });
    await _loadEntries();
  }

  /// Save the composer as ONE new entry, then upload queued media against
  /// the returned entry id. Mood stays prefilled for the next entry.
  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final pending = List<_PendingMedia>.of(_pendingMedia);
    final entry = await ref
        .read(routinesProvider.notifier)
        .createDayLogEntry(
          date: _date,
          mood: _moodLabelForEmoji(_mood),
          text: _textController.text.trim(),
        );
    if (!mounted) return;
    if (entry == null) {
      setState(() => _saving = false);
      final error = ref.read(routinesProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error ?? 'Could not save your day log')),
      );
      return;
    }
    for (final media in pending) {
      final ok = await ref
          .read(routinesProvider.notifier)
          .uploadDayLogMedia(
            logId: entry.id,
            filePath: media.filePath,
            kind: media.kind,
            durationMs: media.durationMs,
            syncMode: media.syncMode,
          );
      if (!mounted) return;
      if (!ok) break;
    }
    await _loadEntries();
    if (!mounted) return;
    setState(() {
      _saving = false;
      _textController.clear();
      _pendingMedia.clear();
      // _mood intentionally kept: the next entry starts from the same mood.
    });
    final providerError = ref.read(routinesProvider).error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          (providerError ?? '').startsWith('Saved offline')
              ? providerError!
              : 'Day logged',
        ),
      ),
    );
  }

  /// Clears the composer for another entry on the same day; the selected
  /// date and mood stay prefilled.
  void _addAnotherEntry() {
    setState(() {
      _textController.clear();
      _pendingMedia.clear();
    });
  }

  Future<void> _capture() async {
    final result = await showActivityCaptureSheet(context);
    if (result == null || !mounted) return;
    setState(
      () => _pendingMedia.add((
        kind: result.kind,
        filePath: result.filePath,
        durationMs: result.durationMs,
        syncMode: result.syncMode,
      )),
    );
  }

  Future<void> _deleteEntry(DayLogEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: const Text(
          'This journal entry and its media will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final deleted = await ref
        .read(routinesProvider.notifier)
        .deleteDayLogEntry(entry.id);
    if (!mounted || !deleted) return;
    await _loadEntries();
  }

  Future<void> _deleteEntryMedia(DayLogEntry entry, DayMedia media) async {
    final ok = await ref
        .read(routinesProvider.notifier)
        .deleteDayLogMedia(entry.id, media.id);
    if (!mounted) return;
    if (ok) await _loadEntries();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) await _selectDate(picked);
  }

  /// "New log" composer for the Logs section (manual routine check-in).
  Future<void> _addLog() async {
    final routines = widget.state.routines;
    if (routines.isEmpty) return;
    var selected = routines.first;
    final valueController = TextEditingController();
    final noteController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Add routine log'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<Routine>(
                  initialValue: selected,
                  decoration: const InputDecoration(labelText: 'Routine'),
                  items: [
                    for (final routine in routines)
                      DropdownMenuItem(
                        value: routine,
                        child: Text(routine.displayName),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setDialogState(() => selected = value);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: valueController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Value (${selected.unit})',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Note',
                    hintText: 'How did it go?',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save log'),
            ),
          ],
        ),
      ),
    );
    final value = int.tryParse(valueController.text.trim());
    final note = noteController.text.trim();
    valueController.dispose();
    noteController.dispose();
    if (result == true && mounted) {
      await ref
          .read(routinesProvider.notifier)
          .checkIn(selected.id, value: value, note: note);
    }
  }

  Widget _pendingMediaPreview() {
    if (_pendingMedia.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _pendingMedia.length; i++)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: _pendingMedia[i].kind == 'photo'
                ? Image.file(
                    File(_pendingMedia[i].filePath),
                    width: 36,
                    height: 36,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.photo_camera_outlined),
                  )
                : Icon(
                    _pendingMedia[i].kind == 'video'
                        ? Icons.videocam_outlined
                        : Icons.mic_none,
                  ),
            title: Text(
              _pendingMedia[i].filePath.split('/').last,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: _pendingMedia[i].durationMs == null
                ? null
                : Text(
                    mediaTimeLabel(
                      Duration(milliseconds: _pendingMedia[i].durationMs!),
                    ),
                  ),
            trailing: IconButton(
              tooltip: 'Remove',
              icon: const Icon(Icons.close, size: 18),
              onPressed: () => setState(() => _pendingMedia.removeAt(i)),
            ),
          ),
      ],
    );
  }

  Widget _logsSection(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final today = _day(DateTime.now());
    final isToday = _date == today;
    final headerLabel = isToday ? 'Today' : DateFormat('MMM d').format(_date);
    final rows = filterLogsForDate(
      routines: widget.state.routines,
      checkIns: widget.state.checkIns,
      date: _date,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Logs · $headerLabel',
                style: TextStyle(
                  color: cs.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: widget.state.routines.isEmpty ? null : _addLog,
              icon: const Icon(Icons.add, size: 17),
              label: const Text('New log'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (rows.isEmpty && _localNotes.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'No routine logs for this day.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
          )
        else
          for (final row in rows)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: row.log.status == 'skipped'
                      ? cs.outline
                      : cs.primary,
                  child: Icon(
                    row.log.status == 'skipped' ? Icons.remove : Icons.check,
                    color: row.log.status == 'skipped'
                        ? cs.surface
                        : cs.onPrimary,
                  ),
                ),
                title: Text(row.routine.displayName),
                subtitle: Text(
                  [
                    if (row.log.value != null)
                      '${row.log.value} ${row.routine.unit}',
                    if (row.log.note.isNotEmpty) row.log.note,
                    if (row.log.status == 'skipped') 'Skipped',
                    _formatLogClock(row.log.occurredAt),
                  ].where((s) => s.isNotEmpty).join(' · '),
                ),
              ),
            ),
        if (_localNotes.isNotEmpty) ...[
          const SizedBox(height: 4),
          for (final note in _localNotes)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: cs.surfaceContainerHighest,
                  child: Icon(
                    Icons.lock_outline,
                    size: 16,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                title: Text(
                  widget.state.routines
                      .where((r) => r.id == note.targetId)
                      .firstOrNull
                      ?.displayName ??
                      'Routine note',
                ),
                subtitle: Text('${note.text} · on this device only'),
              ),
            ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final today = _day(DateTime.now());
    final active = widget.state.routines.where((r) => r.isActive).toList();
    final due = active.where((r) => routineDueOn(r, _date)).toList();
    final done = due
        .where((r) => isDoneOn(r, _date, widget.state.checkIns))
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Day journal · ${DateFormat('EEE, MMM d').format(_date)}',
                style: TextStyle(
                  color: cs.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (_entries.isNotEmpty) ...[
              const Icon(
                Icons.local_fire_department_outlined,
                color: BuddyColors.gold,
                size: 18,
              ),
              const SizedBox(width: 4),
              const Text('Day logged'),
              const SizedBox(width: 8),
            ],
            IconButton(
              tooltip: 'Pick date',
              icon: const Icon(Icons.calendar_month_outlined),
              onPressed: _pickDate,
            ),
          ],
        ),
        SizedBox(
          height: 64,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: 7,
            itemBuilder: (context, i) {
              final day = _stripStart.add(Duration(days: i));
              final selected = isSameLocalDay(day, _date);
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => _selectDate(day),
                  child: Container(
                    width: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? BuddyColors.green
                          : cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          journalStripLabel(day, today),
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? cs.surface
                                : cs.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                        Text(
                          '${day.day}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? cs.surface
                                : cs.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            SizedBox(
              width: 72,
              height: 72,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: due.isEmpty ? 0 : done / due.length,
                    strokeWidth: 8,
                    color: BuddyColors.green,
                  ),
                  Text(
                    '$done/${due.length}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                due.isEmpty
                    ? 'No routines due this day.'
                    : '$done of ${due.length} due routines done this day.',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          _date == today ? 'How was today?' : 'How was this day?',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 8),
        if (_loading) const LinearProgressIndicator(),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final m in _moods)
              Tooltip(
                message: m.label,
                child: GestureDetector(
                  onTap: () =>
                      setState(() => _mood = _mood == m.emoji ? null : m.emoji),
                  child: Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _mood == m.emoji
                          ? BuddyColors.green.withValues(alpha: 0.2)
                          : cs.surfaceContainerHighest,
                      border: Border.all(
                        color: _mood == m.emoji
                            ? BuddyColors.green
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Text(m.emoji, style: const TextStyle(fontSize: 28)),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _textController,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Thoughts',
            hintText: 'How did today go?',
            border: OutlineInputBorder(),
          ),
        ),
        _pendingMediaPreview(),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save day'),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Capture the day',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _capture,
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: const Text('Photo'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _capture,
                icon: const Icon(Icons.videocam_outlined, size: 18),
                label: const Text('Video'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _capture,
                icon: const Icon(Icons.mic_none, size: 18),
                label: const Text('Audio'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_entries.isEmpty)
          Text(
            'No entries yet for this day — pick a mood, write a thought or capture a moment, then Save day.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
          )
        else ...[
          for (final entry in _entries)
            _EntryCard(
              entry: entry,
              onDeleteMedia: (media) => _deleteEntryMedia(entry, media),
              onDeleteEntry: () => _deleteEntry(entry),
            ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _addAnotherEntry,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add another entry'),
            ),
          ),
        ],
        const SizedBox(height: 24),
        _logsSection(context),
      ],
    );
  }
}

String _formatLogClock(String iso) {
  final dt = DateTime.tryParse(iso)?.toLocal();
  return dt == null ? '' : DateFormat('HH:mm').format(dt);
}

/// One saved journal entry: LEFT glowing mood pill, thoughts + time, and
/// its media (inline players for video/audio, tap-to-zoom photos).
class _EntryCard extends StatelessWidget {
  final DayLogEntry entry;
  final ValueChanged<DayMedia> onDeleteMedia;
  final VoidCallback onDeleteEntry;

  const _EntryCard({
    required this.entry,
    required this.onDeleteMedia,
    required this.onDeleteEntry,
  });

  @override
  Widget build(BuildContext context) {
    final mood = _moodInfoFor(entry.mood);
    final time =
        _formatLogClock(entry.createdAt ?? '') +
        (_formatLogClock(entry.createdAt ?? '').isEmpty
            ? _formatLogClock(entry.updatedAt ?? '')
            : '');
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: mood.color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: mood.color.withValues(alpha: 0.6)),
                boxShadow: [
                  BoxShadow(
                    color: mood.color.withValues(alpha: 0.55),
                    blurRadius: 12,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Text(
                '${mood.emoji} ${mood.label}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.text.trim().isEmpty
                              ? 'No thoughts recorded'
                              : entry.text,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete entry',
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: onDeleteEntry,
                      ),
                    ],
                  ),
                  if (time.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      time,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (entry.media.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final media in entry.media)
                          media.kind == 'photo'
                              ? _PhotoTile(
                                  media: media,
                                  onDelete: () => onDeleteMedia(media),
                                )
                              : SizedBox(
                                  width: 280,
                                  child: _MediaPlayerTile(
                                    media: media,
                                    isVideo: media.kind == 'video',
                                    onDelete: () => onDeleteMedia(media),
                                  ),
                                ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  final DayMedia media;
  final VoidCallback onDelete;

  const _PhotoTile({required this.media, required this.onDelete});

  void _zoom(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: InteractiveViewer(
                child: (media.fileUrl.startsWith('/') ||
                        media.fileUrl.startsWith('file://'))
                    ? Image.file(
                        File(
                          media.fileUrl.startsWith('file://')
                              ? Uri.parse(media.fileUrl).toFilePath()
                              : media.fileUrl,
                        ),
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Padding(
                          padding: EdgeInsets.all(24),
                          child: Icon(Icons.broken_image_outlined),
                        ),
                      )
                    : Image.network(
                        media.fileUrl,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Padding(
                          padding: EdgeInsets.all(24),
                          child: Icon(Icons.broken_image_outlined),
                        ),
                      ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final thumb = media.thumbnailUrl.isNotEmpty
        ? media.thumbnailUrl
        : media.fileUrl;
    return GestureDetector(
      onTap: () => _zoom(context),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 96,
              height: 96,
              child: thumb.isNotEmpty
                  ? (thumb.startsWith('/') || thumb.startsWith('file://'))
                        ? Image.file(
                            File(
                              thumb.startsWith('file://')
                                  ? Uri.parse(thumb).toFilePath()
                                  : thumb,
                            ),
                            width: 96,
                            height: 96,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const ColoredBox(
                              color: Colors.black12,
                              child: Icon(Icons.image_outlined),
                            ),
                          )
                        : Image.network(
                            thumb,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const ColoredBox(
                              color: Colors.black12,
                              child: Icon(Icons.image_outlined),
                            ),
                          )
                  : const ColoredBox(
                      color: Colors.black12,
                      child: Icon(Icons.image_outlined),
                    ),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: IconButton(
              tooltip: 'Delete media',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: const Icon(Icons.close, size: 16, color: Colors.white),
              onPressed: onDelete,
            ),
          ),
          if (media.caption.isNotEmpty)
            Positioned(
              left: 6,
              bottom: 4,
              right: 6,
              child: Text(
                media.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}

/// Inline video/audio tile player (media_kit, lazy-started like the
/// activity detail sheet): play/pause, seek slider, and `m:ss / m:ss`
/// time labels. The native player is only created on first play tap, so
/// rendering entry cards never touches the media engine.
class _MediaPlayerTile extends StatefulWidget {
  final DayMedia media;
  final bool isVideo;
  final VoidCallback onDelete;

  const _MediaPlayerTile({
    required this.media,
    required this.isVideo,
    required this.onDelete,
  });

  @override
  State<_MediaPlayerTile> createState() => _MediaPlayerTileState();
}

class _MediaPlayerTileState extends State<_MediaPlayerTile> {
  Player? _player;
  VideoController? _controller;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  Duration get _effectiveDuration {
    if (_duration > Duration.zero) return _duration;
    final ms = widget.media.durationMs;
    return ms == null ? Duration.zero : Duration(milliseconds: ms);
  }

  @override
  void dispose() {
    _playingSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    final existing = _player;
    if (existing != null) {
      if (_playing) {
        await existing.pause();
      } else {
        await existing.play();
      }
      return;
    }
    if (widget.media.fileUrl.isEmpty) return;
    final player = Player();
    _player = player;
    if (widget.isVideo) _controller = VideoController(player);
    _playingSub = player.stream.playing.listen((playing) {
      if (mounted) setState(() => _playing = playing);
    });
    _positionSub = player.stream.position.listen((position) {
      if (mounted) setState(() => _position = position);
    });
    _durationSub = player.stream.duration.listen((duration) {
      if (mounted) setState(() => _duration = duration);
    });
    await player.open(Media(widget.media.fileUrl), play: true);
    if (mounted) setState(() {});
  }

  void _seek(double milliseconds) {
    final player = _player;
    if (player == null) return;
    final target = Duration(milliseconds: milliseconds.toInt());
    player.seek(target);
    setState(() => _position = target);
  }

  Widget _controlsRow() {
    final duration = _effectiveDuration;
    final maxMs = duration.inMilliseconds.toDouble();
    final value = _position.inMilliseconds.toDouble().clamp(
      0.0,
      maxMs > 0 ? maxMs : 0.0,
    );
    return Row(
      children: [
        IconButton(
          tooltip: _playing ? 'Pause' : 'Play',
          icon: Icon(
            _playing ? Icons.pause_circle_filled : Icons.play_circle_filled,
            size: 32,
          ),
          onPressed: _toggle,
        ),
        Expanded(
          child: Slider(
            value: value,
            max: maxMs > 0 ? maxMs : 1,
            onChanged: _player == null ? null : _seek,
          ),
        ),
        Text(
          '${mediaTimeLabel(_position)} / ${mediaTimeLabel(duration)}',
          style: const TextStyle(fontSize: 10),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final deleteButton = Positioned(
      top: 2,
      right: 2,
      child: IconButton(
        tooltip: 'Delete media',
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
        icon: const Icon(Icons.close, size: 16, color: Colors.white),
        onPressed: widget.onDelete,
      ),
    );
    if (widget.isVideo) {
      final controller = _controller;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: controller == null
                    ? GestureDetector(
                        onTap: _toggle,
                        child: ColoredBox(
                          color: Colors.black12,
                          child: Center(
                            child: Icon(
                              Icons.play_circle_outline,
                              size: 40,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ),
                      )
                    : GestureDetector(
                        onTap: _toggle,
                        child: Video(
                          controller: controller,
                          controls: NoVideoControls,
                        ),
                      ),
              ),
              deleteButton,
            ],
          ),
          _controlsRow(),
        ],
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            child: Row(
              children: [
                const Icon(Icons.mic_none, size: 20),
                const SizedBox(width: 4),
                Expanded(child: _controlsRow()),
              ],
            ),
          ),
          deleteButton,
        ],
      ),
    );
  }
}
