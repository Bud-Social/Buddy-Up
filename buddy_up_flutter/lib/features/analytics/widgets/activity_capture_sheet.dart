import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../features/messaging/widgets/voice_note_recorder.dart';

/// Result of a successful capture: media [kind] (`photo` | `video` |
/// `voice`), the local [filePath], and the recording length for
/// [durationMs] when the capture mode reports one (voice notes / video).
typedef ActivityCaptureResult =
    ({String kind, String filePath, int? durationMs});

/// Camera/mic-only capture options for activity highlights.
///
/// There is deliberately no gallery/photo-library entry: highlights must be
/// moments captured during the activity, not picked after the fact.
class ActivityCaptureSheet extends StatelessWidget {
  const ActivityCaptureSheet({super.key, this.picker});

  /// Injectable for tests; defaults to the platform [ImagePicker].
  final ImagePicker? picker;

  ImagePicker get _picker => picker ?? ImagePicker();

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
      navigator.pop((kind: 'photo', filePath: path, durationMs: null));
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
      navigator.pop((kind: 'video', filePath: path, durationMs: null));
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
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
