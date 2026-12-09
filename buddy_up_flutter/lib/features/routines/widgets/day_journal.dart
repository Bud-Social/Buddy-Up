import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../../core/theme/app_theme.dart';
import '../../analytics/widgets/activity_capture_sheet.dart';
import '../models/routine_schedule.dart';
import '../providers/routines_provider.dart';

const _moods = [
  (emoji: '😄', label: 'great'),
  (emoji: '🙂', label: 'good'),
  (emoji: '😐', label: 'okay'),
  (emoji: '🙁', label: 'low'),
  (emoji: '😞', label: 'bad'),
];

String? _moodEmojiFor(String? stored) {
  if (stored == null || stored.isEmpty) return null;
  for (final m in _moods) {
    if (m.emoji == stored || m.label == stored) return m.emoji;
  }
  return stored;
}

/// Day journal for the "Logs & notes" segment: date strip + calendar,
/// mood faces, thoughts, capture buttons + media grid, and an adherence
/// ring (done / due that day) with a "day logged" flame once saved.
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
  final FocusNode _textFocus = FocusNode();
  String? _mood;
  DayLogEntry? _log;
  bool _loading = false;
  bool _dirty = false;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    final today = _day(DateTime.now());
    _date = today;
    _stripStart = today.subtract(const Duration(days: 3));
    _textFocus.addListener(() {
      if (!_textFocus.hasFocus && _dirty) _save();
    });
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _textController.dispose();
    _textFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final log = await ref.read(routinesProvider.notifier).getDayLog(_date);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _log = log;
      _mood = _moodEmojiFor(log?.mood);
      _textController.text = log?.text ?? '';
      _dirty = false;
    });
  }

  Future<void> _selectDate(DateTime date) async {
    setState(() {
      _date = _day(date);
      _stripStart = _date.subtract(const Duration(days: 3));
      _mood = null;
      _textController.clear();
      _dirty = false;
      _log = null;
    });
    await _load();
  }

  Future<void> _save() async {
    _dirty = false;
    final log = await ref
        .read(routinesProvider.notifier)
        .upsertDayLog(
          date: _date,
          mood: _mood,
          text: _textController.text.trim(),
        );
    if (!mounted) return;
    setState(() => _log = log ?? _log);
    if (log != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Day logged')));
    }
  }

  Future<void> _capture() async {
    final result = await showActivityCaptureSheet(context);
    if (result == null || !mounted) return;
    var log = _log;
    log ??= await ref
        .read(routinesProvider.notifier)
        .upsertDayLog(
          date: _date,
          mood: _mood,
          text: _textController.text.trim(),
        );
    if (log == null || !mounted) return;
    final ok = await ref
        .read(routinesProvider.notifier)
        .uploadDayLogMedia(
          logId: log.id,
          filePath: result.filePath,
          kind: result.kind,
          durationMs: result.durationMs,
        );
    if (!mounted) return;
    if (ok) await _load();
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final active = widget.state.routines.where((r) => r.isActive).toList();
    final due = active.where((r) => routineDueOn(r, _date)).toList();
    final done = due
        .where((r) => isDoneOn(r, _date, widget.state.checkIns))
        .length;
    final media = _log?.media ?? const <DayMedia>[];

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
            if (_log != null) ...[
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
              final selected =
                  day.year == _date.year &&
                  day.month == _date.month &&
                  day.day == _date.day;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => _selectDate(day),
                  child: Container(
                    width: 52,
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
                          DateFormat('E').format(day),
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
        const Text(
          'How was today?',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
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
          focusNode: _textFocus,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Thoughts',
            hintText: 'How did today go?',
            border: OutlineInputBorder(),
          ),
          onChanged: (_) => _dirty = true,
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(onPressed: _save, child: const Text('Save day')),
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
        if (media.isEmpty)
          Text(
            'No media yet — capture a photo, video or voice note.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: media.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemBuilder: (context, i) => _DayMediaTile(
              media: media[i],
              onDelete: () async {
                final ok = await ref
                    .read(routinesProvider.notifier)
                    .deleteDayLogMedia(_log!.id, media[i].id);
                if (ok && mounted) await _load();
              },
            ),
          ),
      ],
    );
  }
}

class _DayMediaTile extends StatelessWidget {
  final DayMedia media;
  final VoidCallback onDelete;

  const _DayMediaTile({required this.media, required this.onDelete});

  void _open(BuildContext context) {
    final isPhoto = media.kind == 'photo';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        contentPadding: EdgeInsets.zero,
        content: SizedBox(
          width: double.maxFinite,
          child: isPhoto
              ? Image.network(
                  media.fileUrl,
                  errorBuilder: (_, _, _) => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Icon(Icons.broken_image_outlined),
                  ),
                )
              : _DayMediaPlayer(
                  url: media.fileUrl,
                  isAudio: media.kind != 'video',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final thumb = media.thumbnailUrl.isNotEmpty
        ? media.thumbnailUrl
        : media.fileUrl;
    return GestureDetector(
      onTap: () => _open(context),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: media.kind == 'photo' && thumb.isNotEmpty
                ? Image.network(
                    thumb,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const ColoredBox(
                      color: Colors.black12,
                      child: Icon(Icons.image_outlined),
                    ),
                  )
                : ColoredBox(
                    color: Colors.black12,
                    child: Icon(
                      media.kind == 'video'
                          ? Icons.play_circle_outline
                          : Icons.mic_none,
                      size: 36,
                    ),
                  ),
          ),
          if (media.kind == 'video')
            const Center(
              child: Icon(
                Icons.play_circle_fill,
                color: Colors.white,
                size: 32,
              ),
            ),
          Positioned(
            top: 2,
            right: 2,
            child: IconButton(
              tooltip: 'Delete media',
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

/// Minimal media_kit player for video/audio day media.
class _DayMediaPlayer extends StatefulWidget {
  final String url;
  final bool isAudio;

  const _DayMediaPlayer({required this.url, required this.isAudio});

  @override
  State<_DayMediaPlayer> createState() => _DayMediaPlayerState();
}

class _DayMediaPlayerState extends State<_DayMediaPlayer> {
  late final Player _player;
  VideoController? _controller;

  @override
  void initState() {
    super.initState();
    _player = Player();
    if (!widget.isAudio) _controller = VideoController(_player);
    _player.open(Media(widget.url));
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isAudio) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.mic_none, size: 48),
            const SizedBox(height: 12),
            IconButton(
              icon: const Icon(Icons.play_arrow, size: 36),
              onPressed: () => _player.playOrPause(),
            ),
          ],
        ),
      );
    }
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: _controller == null
          ? const SizedBox.shrink()
          : Video(controller: _controller!, controls: NoVideoControls),
    );
  }
}
