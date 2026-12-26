import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/offline/log_sync.dart';
import '../../../features/messaging/widgets/voice_note_recorder.dart';

/// Result of a successful capture: media [kind] (`photo` | `video` |
/// `voice`), the local [filePath], the recording length for [durationMs]
/// when the capture mode reports one (voice notes / video), and the chosen
/// log sync [syncMode] for this item.
typedef ActivityCaptureResult = ({
  String kind,
  String filePath,
  int? durationMs,
  LogSyncMode syncMode,
});

/// Camera/mic-only capture options for activity highlights.
///
/// There is deliberately no gallery/photo-library entry: highlights must be
/// moments captured during the activity, not picked after the fact.
class ActivityCaptureSheet extends StatefulWidget {
  const ActivityCaptureSheet({super.key, this.picker});

  /// Injectable for tests; defaults to the platform [ImagePicker].
  final ImagePicker? picker;

  @override
  State<ActivityCaptureSheet> createState() => _ActivityCaptureSheetState();
}

class _ActivityCaptureSheetState extends State<ActivityCaptureSheet> {
  LogSyncMode _syncMode = LogSyncMode.online;

  @override
  void initState() {
    super.initState();
    logSyncMode().then((mode) {
      if (mounted) setState(() => _syncMode = mode);
    });
  }

  ImagePicker get _picker => widget.picker ?? ImagePicker();

  Future<void> _takePhoto(BuildContext context) async {
    final navigator = Navigator.of(context);
    try {
      final picked = await _picker.pickImage(source: ImageSource.camera);
      if (!context.mounted) return;
      final path = picked?.path;
      if (path == null || path.isEmpty) {
        _showMessage(context, 'Camera capture was cancelled.');
        return;
      }
      navigator.pop((
        kind: 'photo',
        filePath: path,
        durationMs: null,
        syncMode: _syncMode,
      ));
    } catch (e) {
      if (!context.mounted) return;
      _showMessage(context, 'Could not take a photo. Check camera permission.');
    }
  }

  Future<void> _recordVideo(BuildContext context) async {
    final navigator = Navigator.of(context);
    try {
      final picked = await _picker.pickVideo(
        source: ImageSource.camera,
        maxDuration: const Duration(seconds: 60),
      );
      if (!context.mounted) return;
      final path = picked?.path;
      if (path == null || path.isEmpty) {
        _showMessage(context, 'Video recording was cancelled.');
        return;
      }
      navigator.pop((
        kind: 'video',
        filePath: path,
        durationMs: null,
        syncMode: _syncMode,
      ));
    } catch (e) {
      if (!context.mounted) return;
      _showMessage(
        context,
        'Could not record video. Check camera and microphone permission.',
      );
    }
  }

  Future<void> _recordAudio(BuildContext context) async {
    final navigator = Navigator.of(context);
    final captured = await showModalBottomSheet<ActivityCaptureResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => VoiceNoteRecorder(
        // Real-recording mode: captures mic audio to a temp .m4a and hands
        // back (filePath, durationMs). Permission denial surfaces inside
        // the recorder ('Microphone permission denied').
        onRecorded: (filePath, durationMs) async {
          navigator.pop((
            kind: 'voice',
            filePath: filePath,
            durationMs: durationMs,
            syncMode: _syncMode,
          ));
        },
        onCancel: () => navigator.pop(null),
      ),
    );
    if (captured != null && context.mounted) {
      navigator.pop(captured);
    }
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Capture highlight',
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Capture a moment right now — during this activity.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 12),
            SegmentedButton<LogSyncMode>(
              segments: const [
                ButtonSegment(
                  value: LogSyncMode.online,
                  icon: Icon(Icons.cloud_upload_outlined, size: 16),
                  label: Text('Sync'),
                ),
                ButtonSegment(
                  value: LogSyncMode.offline,
                  icon: Icon(Icons.phone_android_outlined, size: 16),
                  label: Text('This device'),
                ),
                ButtonSegment(
                  value: LogSyncMode.hybrid,
                  icon: Icon(
                    logSyncPremiumEnabled
                        ? Icons.cloud_done_outlined
                        : Icons.lock_outlined,
                    size: 16,
                  ),
                  label: Text('Both'),
                ),
              ],
              selected: {_syncMode},
              onSelectionChanged: (selection) {
                final mode = selection.first;
                if (mode == LogSyncMode.hybrid && !logSyncPremiumEnabled) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Both (online + device) is a premium option.',
                      ),
                    ),
                  );
                  return;
                }
                setState(() => _syncMode = mode);
              },
            ),
            const SizedBox(height: 4),
            Text(switch (_syncMode) {
              LogSyncMode.online => 'Uploads now, or when you reconnect.',
              LogSyncMode.offline =>
                'Stays on this device only — never uploaded.',
              LogSyncMode.hybrid =>
                'Uploads online and keeps a copy on this device.',
            }, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11)),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take photo'),
              subtitle: const Text('Camera'),
              onTap: () => _takePhoto(context),
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: const Text('Record video'),
              subtitle: const Text('Camera · up to 60 seconds'),
              onTap: () => _recordVideo(context),
            ),
            ListTile(
              leading: const Icon(Icons.mic_none),
              title: const Text('Record audio'),
              subtitle: const Text('Microphone voice note'),
              onTap: () => _recordAudio(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the camera/mic capture sheet and resolves with the captured media
/// (kind, file path, duration) or null when dismissed/failed.
Future<ActivityCaptureResult?> showActivityCaptureSheet(
  BuildContext context, {
  ImagePicker? picker,
}) {
  return showModalBottomSheet<ActivityCaptureResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => ActivityCaptureSheet(picker: picker),
  );
}
