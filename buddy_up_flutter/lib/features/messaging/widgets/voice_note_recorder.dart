import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import '../../../core/theme/app_theme.dart';

class VoiceNoteRecorder extends StatefulWidget {
  final void Function(int durationMs)? onSend;
  final void Function()? onCancel;

  /// Real-recording mode: when provided, the recorder captures microphone
  /// audio to a temp .m4a file and calls this with (filePath, durationMs)
  /// on send. When null, legacy behaviour applies (duration-only onSend,
  /// used by chat) and no audio is captured.
  final Future<void> Function(String filePath, int durationMs)? onRecorded;

  const VoiceNoteRecorder({
    super.key,
    this.onSend,
    this.onCancel,
    this.onRecorded,
  });

  @override
  State<VoiceNoteRecorder> createState() => _VoiceNoteRecorderState();
}

class _VoiceNoteRecorderState extends State<VoiceNoteRecorder>
    with TickerProviderStateMixin {
  int _durationMs = 0;
  Timer? _timer;
  AudioRecorder? _recorder;
  String? _recordedPath;
  bool _recording = false;
  bool _finishing = false;
  String? _recordError;
  late AnimationController _pulseController;
  final List<double> _amplitudes = [];
  Timer? _amplitudeTimer;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _pulseController.repeat(reverse: true);
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      setState(() => _durationMs += 100);
    });
    _amplitudeTimer = Timer.periodic(const Duration(milliseconds: 120), (_) {
      setState(() {
        _amplitudes.add(Random().nextDouble());
        if (_amplitudes.length > 30) _amplitudes.removeAt(0);
      });
    });
    if (widget.onRecorded != null) {
      _startRealRecording();
    }
  }

  Future<void> _startRealRecording() async {
    try {
      final permission = await Permission.microphone.request();
      if (!permission.isGranted) {
        if (mounted) {
          setState(() => _recordError = 'Microphone permission denied');
        }
        return;
      }
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/voice_note_${DateTime.now().millisecondsSinceEpoch}.m4a';
      final recorder = AudioRecorder();
      await recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );
      _recorder = recorder;
      _recordedPath = path;
      if (mounted) setState(() => _recording = true);
    } catch (_) {
      if (mounted) {
        setState(() => _recordError = 'Could not start recording');
      }
    }
  }

  Future<void> _handleSend() async {
    if (_finishing) return;
    _finishing = true;
    final onRecorded = widget.onRecorded;
    if (onRecorded == null) {
      widget.onSend?.call(_durationMs);
      return;
    }
    try {
      final stopped = await _recorder?.stop();
      final path = stopped ?? _recordedPath;
      await _recorder?.dispose();
      _recorder = null;
      if (path == null || !await File(path).exists()) {
        widget.onCancel?.call();
        return;
      }
      await onRecorded(path, _durationMs);
    } catch (_) {
      widget.onCancel?.call();
    }
  }

  Future<void> _handleCancel() async {
    try {
      await _recorder?.cancel();
      await _recorder?.dispose();
      _recorder = null;
      final path = _recordedPath;
      if (path != null && await File(path).exists()) {
        await File(path).delete();
      }
    } catch (_) {}
    widget.onCancel?.call();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _amplitudeTimer?.cancel();
    _pulseController.dispose();
    final recorder = _recorder;
    _recorder = null;
    if (recorder != null) {
      recorder.cancel().catchError((_) {});
      recorder.dispose().catchError((_) {});
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = (_durationMs / 1000).floor();
    final mins = (seconds ~/ 60);
    final secs = seconds % 60;
    final formatted = '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';

    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      child: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            IconButton(
              icon: const Icon(Icons.close, color: BuddyColors.red),
              onPressed: _finishing ? null : _handleCancel,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            ),
            const SizedBox(width: 4),
            AnimatedBuilder(
              animation: _pulseController,
              builder: (_, _) {
                return Container(
                  width: 10, height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: BuddyColors.red.withValues(alpha: 0.5 + _pulseController.value * 0.5),
                  ),
                );
              },
            ),
            const SizedBox(width: 8),
            Text(
              formatted,
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _recordError != null
                  ? Text(
                      _recordError!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: BuddyColors.red,
                        fontSize: 12,
                      ),
                    )
                  : SizedBox(
                      height: 32,
                      child: CustomPaint(
                        painter: _WaveformPainter(amplitudes: _amplitudes),
                        size: const Size(double.infinity, 32),
                      ),
                    ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  color: BuddyColors.green,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.stop, color: BuddyColors.black, size: 16),
              ),
              onPressed:
                  _finishing ||
                      (widget.onRecorded != null && !_recording)
                  ? null
                  : _handleSend,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            ),
          ],
        ),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final List<double> amplitudes;

  _WaveformPainter({required this.amplitudes});

  @override
  void paint(Canvas canvas, Size size) {
    if (amplitudes.isEmpty) return;
    final paint = Paint()
      ..color = BuddyColors.green.withValues(alpha: 0.7)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final midY = size.height / 2;
    final barWidth = size.width / amplitudes.length;
    for (var i = 0; i < amplitudes.length; i++) {
      final barH = amplitudes[i] * size.height * 0.7;
      final x = i * barWidth + barWidth / 2;
      canvas.drawLine(Offset(x, midY - barH / 2), Offset(x, midY + barH / 2), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) => true;
}
