import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../core/analytics/analytics_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/post.dart';
import '../../../shared/widgets/caption_overlay.dart';
import '../../../shared/widgets/creative_overlays.dart';
import '../../../shared/widgets/toast.dart';
import '../models/composer_media.dart';
import '../providers/feed_provider.dart';
import '../providers/sounds_provider.dart';

Color _parseColor(dynamic v, [Color fallback = Colors.white]) {
  if (v == null) return fallback;
  var h = v.toString().replaceAll('#', '');
  if (h.length == 6) h = 'FF$h';
  if (h.length != 8) return fallback;
  return Color(int.tryParse(h, radix: 16) ?? 0xFFFFFFFF);
}

Color _parseBgColor(dynamic v) {
  if (v == null || v == 'none') return Colors.transparent;
  return _parseColor(v, Colors.black.withValues(alpha: 0.15));
}

String _fmtMs(int ms) {
  final total = (ms / 1000).round();
  return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
}

/// Deterministic pseudo-random waveform heights (0..1) for a sound lane,
/// seeded by a stable FNV-1a hash of [seedText] so the same sound always
/// draws the same waveform.
List<double> studioWaveformFractions(String seedText, int bars) {
  var hash = 2166136261;
  for (final unit in seedText.codeUnits) {
    hash ^= unit;
    hash = (hash * 16777619) & 0xFFFFFFFF;
  }
  return [
    for (var i = 0; i < bars; i++)
      () {
        var x = (hash + i * 2654435761) & 0xFFFFFFFF;
        x ^= x >> 16;
        x = (x * 2246822519) & 0xFFFFFFFF;
        x ^= x >> 13;
        return 0.25 + 0.75 * ((x & 0xFFFF) / 65535);
      }(),
  ];
}

/// One editable layer in the Bud Press studio: a photo, video, audio clip or
/// styled text block. Layers render in order and each keeps its own trim,
/// captions, overlays, cover offset, sound and edit metadata — exactly what
/// the backend ``media[]`` contract stores.
class StudioLayer {
  final ComposerMedia media;
  StudioLayer({required this.media});
}

/// Result of the studio: the edited layers (in order), visibility and whether
/// comments are enabled. The composer turns these into the publish payload.
class BudPressStudioResult {
  final List<ComposerMedia> layers;
  final String visibility;
  final bool commentsEnabled;

  const BudPressStudioResult({
    required this.layers,
    required this.visibility,
    required this.commentsEnabled,
  });
}

/// Bud Press creation studio — universal, layerable post editor.
///
/// Edits any mix of photos, videos, audio clips and styled text blocks as
/// layers on a strip. Every layer keeps its own trim, captions, overlays,
/// cover offset, sound and edit metadata, so a single post can be a photo
/// carousel, a video with a voice-over, a text-only story card, or any mix.
class BudPressStudioScreen extends ConsumerStatefulWidget {
  final List<ComposerMedia> initialLayers;
  final String initialVisibility;

  /// Story mode: one layer only, 9:16 canvas, photo tools include Sound,
  /// no layer strip/add/cover. The result is published by the caller as a
  /// 24h `moment` — never through the feed composer.
  final bool storyMode;

  const BudPressStudioScreen({
    super.key,
    required this.initialLayers,
    this.initialVisibility = 'public',
    this.storyMode = false,
  });

  @override
  ConsumerState<BudPressStudioScreen> createState() =>
      _BudPressStudioScreenState();
}

class _BudPressStudioScreenState extends ConsumerState<BudPressStudioScreen> {
  late List<ComposerMedia> _layers;
  int _activeIndex = 0;
  String _tab =
      'preview'; // preview | edit | captions | overlays | cover | audience
  String _visibility = 'public';
  bool _commentsEnabled = true;

  // Preview
  Player? _player;
  VideoController? _controller;
  StreamSubscription<Duration>? _positionSub;
  int _durationMs = 0;
  int _previewPositionMs = 0;
  bool _loopPreview = false;
  bool _isPlaying = false;
  bool _compareOriginal = false;

  TextEditingController _textBodyCtrl = TextEditingController(text: '');

  // ── Capture mode (TikTok-style) ──────────────────────────────────────────
  bool _captureMode = false;
  String _captureTab = 'camera'; // camera | create
  String _captureKind = '15s'; // 15s 60s 3m 10m Video Photo Text
  String _captureRatio = '9:16';
  int _captureLayout = 1; // 1 | 2 | 4
  int _timerSeconds = 0; // 0 | 3 | 10
  String _captureFilter = 'none';
  String _retouch = 'natural';
  bool _teleprompterOn = false;
  CameraController? _cameraController;
  List<CameraDescription> _cameras = const [];
  String? _cameraError;
  bool _cameraBusy = false;
  bool _isRecording = false;
  int _recordElapsedSec = 0;
  int? _countdownLeft;
  FlashMode _flashMode = FlashMode.off;
  Timer? _recordTicker;
  Timer? _countdownTimer;
  final TextEditingController _prompterCtrl = TextEditingController();
  final ScrollController _prompterScroll = ScrollController();
  final List<String> _capturedPaths = [];

  // ── Draft auto-save ──────────────────────────────────────────────────────
  static const String _draftKey = 'budpress_studio_draft_v1';
  Timer? _draftSaveTimer;

  /// Last scale/rotation seen during an overlay pinch gesture (details
  /// report cumulative values; edits apply the per-event delta).
  double _gestureLastScale = 1;
  double _gestureLastRotation = 0;

  // ── Preview-mode chrome ──────────────────────────────────────────────────
  bool _railExpanded = true;
  bool _yourStory = false;
  bool _fullscreenPreview = false;

  static const int _maxTrimMs = 180 * 1000;

  ComposerMedia get _active => _layers.isEmpty
      ? ComposerMedia(
          path: '',
          name: 'Untitled',
          type: 'text',
          studioItemId: const Uuid().v4(),
        )
      : _layers[_activeIndex];

  bool get _isVideo => _active.type == 'video';
  bool get _isPhoto => _active.type == 'image';
  bool get _isText => _active.type == 'text';
  bool get _isAudio => _active.type == 'audio';

  @override
  void initState() {
    super.initState();
    _layers = List<ComposerMedia>.from(widget.initialLayers);
    if (widget.storyMode) {
      // Stories are single-frame: keep the first layer, pin 9:16, and
      // never enter the multi-layer capture flow with an empty start.
      if (_layers.length > 1) _layers = [_layers.first];
      if (_layers.isNotEmpty) {
        final first = _layers.first;
        _layers[0] = first.copyWith(
          editMeta: {
            ...(first.editMeta ?? const <String, dynamic>{}),
            'aspect': '9:16',
            'capture_aspect': '9:16',
          },
        );
      }
      _yourStory = true;
    }
    _captureMode = _layers.isEmpty && !widget.storyMode;
    _visibility = widget.initialVisibility;
    if (_layers.isNotEmpty) {
      _textBodyCtrl = TextEditingController(text: _active.textContent ?? '');
      _textBodyCtrl.addListener(() {
        if (_layers.isEmpty) return;
        final layer = _layers[_activeIndex];
        _layers[_activeIndex] = layer.copyWith(
          textContent: _textBodyCtrl.text.trim(),
        );
        _scheduleDraftSave();
      });
    }
    if (_captureMode) {
      _initCamera();
    }
    AnalyticsService.instance.track(
      'create.started',
      surface: 'bud_press_studio',
      objectType: 'mixed',
      objectId: _active.name,
      properties: {'layer_count': _layers.length},
    );
    _setupPreview();
    if (_active.studioItemId != null) {
      _loadSavedCaptions();
    }
    _restoreDraft();
  }

  void _setupPreview() {
    _positionSub?.cancel();
    _player?.dispose();
    if (_isVideo && _active.path.isNotEmpty) {
      final player = Player();
      _player = player;
      _controller = VideoController(player);
      _positionSub = player.stream.position.listen((p) {
        if (!mounted) return;
        setState(() => _previewPositionMs = p.inMilliseconds);
        final end = _active.trimEndMs > _active.trimStartMs
            ? _active.trimEndMs
            : _durationMs;
        if (_loopPreview &&
            end > _active.trimStartMs &&
            p.inMilliseconds >= end) {
          player.seek(Duration(milliseconds: _active.trimStartMs));
        }
      });
      player.stream.duration.listen((d) {
        if (!mounted || d.inMilliseconds <= 0) return;
        setState(() {
          _durationMs = d.inMilliseconds;
          if (_active.trimEndMs == 0 || _active.trimEndMs > d.inMilliseconds) {
            _layers[_activeIndex] = _active.copyWith(
              trimEndMs: d.inMilliseconds,
            );
          }
        });
      });
      unawaited(
        player
            .open(Media(_active.path), play: false)
            .then((_) {
              // Land on the trim start once the (recreated) player has loaded,
              // so trim commits and layer switches preview from the first frame.
              final start = _active.trimStartMs;
              if (start > 0) {
                try {
                  player.seek(Duration(milliseconds: start));
                } catch (_) {}
              }
            })
            .catchError((Object _) {}),
      );
    } else {
      _player = null;
      _controller = null;
    }
  }

  void _seekPreviewTo(int ms) {
    if (!mounted) return;
    final clamped = _durationMs > 0
        ? ms.clamp(0, _durationMs)
        : ms.clamp(0, 1 << 30);
    setState(() => _previewPositionMs = clamped);
    try {
      _player?.seek(Duration(milliseconds: clamped));
    } catch (_) {}
  }

  // ── Draft auto-save / resume ─────────────────────────────────────────────

  Map<String, dynamic>? _layerToDraftJson(ComposerMedia m) {
    final hasFile =
        (m.remoteUrl?.isNotEmpty == true) ||
        (m.path.isNotEmpty && File(m.path).existsSync());
    final bytesB64 = (m.bytes != null && m.bytes!.length <= 2 * 1024 * 1024)
        ? base64Encode(m.bytes!)
        : null;
    if (!hasFile && bytesB64 == null && m.type != 'text') return null;
    return {
      'path': m.path,
      'name': m.name,
      'type': m.type,
      'bytesB64': bytesB64,
      'remoteUrl': m.remoteUrl,
      'trimStartMs': m.trimStartMs,
      'trimEndMs': m.trimEndMs,
      'durationMs': m.durationMs,
      'soundId': m.soundId,
      'soundVolume': m.soundVolume,
      'studioItemId': m.studioItemId,
      'coverOffsetSec': m.coverOffsetSec,
      'editMeta': m.editMeta,
      'textContent': m.textContent,
      'textStyle': m.textStyle,
      'captions': m.captions,
    };
  }

  Future<void> _saveDraftNow() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_layers.isEmpty) {
        await prefs.remove(_draftKey);
        return;
      }
      final items = [for (final m in _layers) ?_layerToDraftJson(m)];
      if (items.isEmpty) {
        await prefs.remove(_draftKey);
        return;
      }
      await prefs.setString(
        _draftKey,
        jsonEncode({
          'savedAt': DateTime.now().toIso8601String(),
          'visibility': _visibility,
          'commentsEnabled': _commentsEnabled,
          'yourStory': _yourStory,
          'layers': items,
        }),
      );
    } catch (_) {}
  }

  void _scheduleDraftSave() {
    _draftSaveTimer?.cancel();
    _draftSaveTimer = Timer(const Duration(milliseconds: 600), _saveDraftNow);
  }

  Future<void> _clearDraft() async {
    _draftSaveTimer?.cancel();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_draftKey);
    } catch (_) {}
  }

  Future<void> _restoreDraft() async {
    if (widget.initialLayers.isNotEmpty || _layers.isNotEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_draftKey);
      if (raw == null || raw.isEmpty) return;
      final doc = jsonDecode(raw) as Map<String, dynamic>;
      final rawLayers = doc['layers'];
      if (rawLayers is! List || rawLayers.isEmpty) return;
      final restored = <ComposerMedia>[];
      for (final e in rawLayers) {
        if (e is! Map) continue;
        final m = e.cast<String, dynamic>();
        final path = (m['path'] ?? '').toString();
        final remote = m['remoteUrl'] as String?;
        final b64 = m['bytesB64'] as String?;
        if (remote == null &&
            path.isNotEmpty &&
            !File(path).existsSync() &&
            b64 == null) {
          continue;
        }
        restored.add(
          ComposerMedia(
            path: path,
            name: (m['name'] ?? 'Untitled').toString(),
            type: (m['type'] ?? 'text').toString(),
            bytes: b64 == null ? null : base64Decode(b64),
            remoteUrl: remote,
            trimStartMs: (m['trimStartMs'] as num?)?.toInt() ?? 0,
            trimEndMs: (m['trimEndMs'] as num?)?.toInt() ?? 0,
            durationMs: (m['durationMs'] as num?)?.toInt(),
            soundId: m['soundId'] as String?,
            soundVolume: (m['soundVolume'] as num?)?.toDouble(),
            studioItemId: m['studioItemId'] as String?,
            coverOffsetSec: (m['coverOffsetSec'] as num?)?.toDouble(),
            editMeta: (m['editMeta'] as Map?)?.cast<String, dynamic>(),
            textContent: m['textContent'] as String?,
            textStyle: (m['textStyle'] as Map?)?.cast<String, dynamic>(),
            captions: [
              for (final c in (m['captions'] as List? ?? const []))
                if (c is Map) c.cast<String, dynamic>(),
            ],
          ),
        );
      }
      if (restored.isEmpty || !mounted) return;
      setState(() {
        _layers = restored;
        _activeIndex = 0;
        _captureMode = false;
        _tab = 'preview';
        _visibility = (doc['visibility'] ?? _visibility).toString();
        _commentsEnabled = doc['commentsEnabled'] == true;
        _yourStory = doc['yourStory'] == true;
        _textBodyCtrl = TextEditingController(text: _active.textContent ?? '');
      });
      _setupPreview();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Studio draft restored.'),
            action: SnackBarAction(label: 'Discard', onPressed: _discardDraft),
          ),
        );
      }
    } catch (_) {}
  }

  void _discardDraft() {
    unawaited(_clearDraft());
    if (!mounted) return;
    setState(() {
      _layers = [];
      _activeIndex = 0;
      _captureMode = true;
    });
    _initCamera();
  }

  @override
  void dispose() {
    _draftSaveTimer?.cancel();
    _recordTicker?.cancel();
    _countdownTimer?.cancel();
    _cameraController?.dispose();
    _prompterScroll.dispose();
    _prompterCtrl.dispose();
    _positionSub?.cancel();
    _player?.dispose();
    _textBodyCtrl.dispose();
    super.dispose();
  }

  // ── In-app camera capture ────────────────────────────────────────────────

  Future<void> _initCamera() async {
    if (_cameraBusy) return;
    _cameraBusy = true;
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) setState(() => _cameraError = 'No camera available');
        return;
      }
      final back = _cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras.first,
      );
      await _startController(back);
    } catch (e) {
      if (mounted) {
        setState(() => _cameraError = 'Camera unavailable: $e');
      }
    } finally {
      _cameraBusy = false;
    }
  }

  Future<void> _startController(CameraDescription desc) async {
    await _cameraController?.dispose();
    final controller = CameraController(
      desc,
      ResolutionPreset.high,
      enableAudio: true,
    );
    _cameraController = controller;
    await controller.initialize();
    try {
      await controller.setFlashMode(_flashMode);
    } catch (_) {}
    if (mounted) setState(() => _cameraError = null);
  }

  Future<void> _flipCamera() async {
    if (_cameras.length < 2 || _cameraBusy) return;
    final current = _cameraController?.description.lensDirection;
    final next = _cameras.firstWhere(
      (c) => c.lensDirection != current,
      orElse: () => _cameras.first,
    );
    _cameraBusy = true;
    try {
      await _startController(next);
    } catch (e) {
      if (mounted) setState(() => _cameraError = 'Could not flip camera');
    } finally {
      _cameraBusy = false;
    }
  }

  Future<void> _cycleFlash() async {
    const order = [
      FlashMode.off,
      FlashMode.always,
      FlashMode.auto,
      FlashMode.torch,
    ];
    final next = order[(order.indexOf(_flashMode) + 1) % order.length];
    setState(() => _flashMode = next);
    try {
      await _cameraController?.setFlashMode(next);
    } catch (_) {
      if (mounted) {
        showToast(
          context,
          'That flash mode is not supported here',
          type: ToastType.info,
        );
      }
    }
  }

  String get _flashLabel => switch (_flashMode) {
    FlashMode.always => 'On',
    FlashMode.auto => 'Auto',
    FlashMode.torch => 'Torch',
    _ => 'Off',
  };

  Map<String, dynamic> _captureMeta() => {
    'capture_aspect': _captureRatio,
    'aspect': _captureRatio,
    'filter': _captureFilter,
    'retouch': _retouch,
    'layout': _captureLayout,
    'capture_mode': _captureKind,
  };

  void _finishCapture(List<ComposerMedia> layers) {
    if (layers.isEmpty) return;
    setState(() {
      _layers = layers;
      _activeIndex = 0;
      _captureMode = false;
      _tab = 'preview';
      _textBodyCtrl = TextEditingController(text: _active.textContent ?? '');
    });
    _setupPreview();
    _scheduleDraftSave();
  }

  Future<void> _capturePhotoNow() async {
    final controller = _cameraController;
    String? path;
    if (controller != null && controller.value.isInitialized) {
      try {
        final shot = await controller.takePicture();
        path = shot.path;
      } catch (_) {}
    }
    if (path == null || path.isEmpty) {
      // Camera unavailable (tests/desktop): fall back to the gallery picker.
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      path = picked?.path;
    }
    if (path == null || path.isEmpty || !mounted) return;
    _capturedPaths.add(path);
    if (_captureLayout > 1 && _capturedPaths.length < _captureLayout) {
      setState(() {});
      showToast(
        context,
        'Captured ${_capturedPaths.length}/$_captureLayout — keep tapping the shutter',
        type: ToastType.info,
      );
      return;
    }
    final assembled = [
      for (final p in _capturedPaths)
        ComposerMedia(
          path: p,
          name: p.split('/').last,
          type: 'image',
          studioItemId: const Uuid().v4(),
          editMeta: {..._captureMeta(), 'layout': _captureLayout},
        ),
    ];
    _capturedPaths.clear();
    _finishCapture(assembled);
  }

  Future<void> _startRecording() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) {
      final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      _finishCapture([
        ComposerMedia(
          path: picked.path,
          name: picked.name,
          type: 'video',
          studioItemId: const Uuid().v4(),
          editMeta: _captureMeta(),
        ),
      ]);
      return;
    }
    try {
      await controller.startVideoRecording();
    } catch (e) {
      if (mounted) showToast(context, 'Could not start recording');
      return;
    }
    if (!mounted) return;
    setState(() {
      _isRecording = true;
      _recordElapsedSec = 0;
    });
    final capMs = captureModeDurationMs(_captureKind);
    _recordTicker?.cancel();
    _recordTicker = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted) return;
      setState(() => _recordElapsedSec++);
      if (_teleprompterOn) {
        try {
          await _prompterScroll.animateTo(
            _prompterScroll.offset + 24,
            duration: const Duration(milliseconds: 900),
            curve: Curves.linear,
          );
        } catch (_) {}
      }
      if (capMs != null && _recordElapsedSec * 1000 >= capMs) {
        await _stopRecording();
      }
    });
  }

  Future<void> _stopRecording() async {
    _recordTicker?.cancel();
    final controller = _cameraController;
    if (controller == null || !_isRecording) return;
    XFile? shot;
    try {
      shot = await controller.stopVideoRecording();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _isRecording = false);
    if (shot == null) return;
    _finishCapture([
      ComposerMedia(
        path: shot.path,
        name: shot.path.split('/').last,
        type: 'video',
        studioItemId: const Uuid().v4(),
        editMeta: _captureMeta(),
      ),
    ]);
  }

  Future<void> _runShutter() async {
    if (_isRecording) {
      await _stopRecording();
      return;
    }
    if (_captureKind == 'Text') {
      await _createTextLayerFromCapture();
      return;
    }
    if (_timerSeconds > 0) {
      setState(() => _countdownLeft = _timerSeconds);
      _countdownTimer?.cancel();
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (
        timer,
      ) async {
        if (!mounted) {
          timer.cancel();
          return;
        }
        final left = (_countdownLeft ?? 1) - 1;
        if (left <= 0) {
          timer.cancel();
          setState(() => _countdownLeft = null);
          await _performCapture();
        } else {
          setState(() => _countdownLeft = left);
        }
      });
      return;
    }
    await _performCapture();
  }

  Future<void> _performCapture() async {
    final isPhoto = _captureKind == 'Photo';
    if (isPhoto) {
      await _capturePhotoNow();
    } else {
      await _startRecording();
    }
  }

  Future<void> _createTextLayerFromCapture() async {
    final ctrl = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Text post'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'Say something bold…'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (text == null || text.isEmpty || !mounted) return;
    _finishCapture([
      ComposerMedia(
        path: '',
        name: 'Text',
        type: 'text',
        studioItemId: const Uuid().v4(),
        textContent: text,
        editMeta: _captureMeta(),
        textStyle: {
          'background': 'none',
          'font': 'classic',
          'color': '#FFFFFF',
          'effect': 'none',
          'size': 1.0,
          'alignment': 'center',
        },
      ),
    ]);
  }

  Future<void> _pickExistingMedia() async {
    final picker = ImagePicker();
    final isVideoKind = _captureKind != 'Photo' && _captureKind != 'Text';
    if (isVideoKind) {
      final f = await picker.pickVideo(source: ImageSource.gallery);
      if (f == null || !mounted) return;
      _finishCapture([
        ComposerMedia(
          path: f.path,
          name: f.name,
          type: 'video',
          studioItemId: const Uuid().v4(),
          editMeta: _captureMeta(),
        ),
      ]);
    } else {
      final files = await picker.pickMultiImage(imageQuality: 85);
      if (files.isEmpty || !mounted) return;
      _finishCapture([
        for (final f in files)
          ComposerMedia(
            path: f.path,
            name: f.name,
            type: 'image',
            studioItemId: const Uuid().v4(),
            editMeta: _captureMeta(),
          ),
      ]);
    }
  }

  Future<void> _editTeleprompter() async {
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final ctrl = TextEditingController(text: _prompterCtrl.text);
        return AlertDialog(
          title: const Text('Teleprompter script'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            maxLines: 8,
            decoration: const InputDecoration(hintText: 'Paste your script…'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: const Text('Use script'),
            ),
          ],
        );
      },
    );
    if (result == null || !mounted) return;
    setState(() {
      _prompterCtrl.text = result;
      _teleprompterOn = result.trim().isNotEmpty;
    });
  }

  // ── layer management ──────────────────────────────────────────────────

  void _addLayer(String type) {
    final id = const Uuid().v4();
    ComposerMedia layer;
    switch (type) {
      case 'video':
      case 'image':
        layer = ComposerMedia(
          path: '',
          name: type == 'video' ? 'Video' : 'Photo',
          type: type,
          studioItemId: id,
        );
        break;
      case 'audio':
        layer = ComposerMedia(
          path: '',
          name: 'Audio',
          type: 'audio',
          studioItemId: id,
        );
        break;
      default: // text
        layer = ComposerMedia(
          path: '',
          name: 'Text',
          type: 'text',
          studioItemId: id,
          textContent: '',
          textStyle: {
            'background': 'none',
            'font': 'classic',
            'color': '#FFFFFF',
            'effect': 'none',
            'size': 1.0,
            'alignment': 'center',
          },
        );
    }
    setState(() {
      _layers.add(layer);
      _activeIndex = _layers.length - 1;
      _textBodyCtrl = TextEditingController(text: _active.textContent ?? '');
      _textBodyCtrl.addListener(() {
        final layer = _layers[_activeIndex];
        _layers[_activeIndex] = layer.copyWith(
          textContent: _textBodyCtrl.text.trim(),
        );
      });
      _setupPreview();
    });
    AnalyticsService.instance.track(
      'studio.layer_added',
      surface: 'bud_press_studio',
      objectType: type,
      properties: {'layer_count': _layers.length},
    );
    showToast(context, '$type layer added', type: ToastType.success);
  }

  void _moveLayer(int from, int to) {
    if (from < 0 || to < 0 || from >= _layers.length || to >= _layers.length) {
      return;
    }
    setState(() {
      final layer = _layers.removeAt(from);
      _layers.insert(to, layer);
      _activeIndex = to;
    });
  }

  void _duplicateLayer(int index) {
    if (index < 0 || index >= _layers.length) return;
    final layer = _layers[index];
    setState(() {
      _layers.insert(
        index + 1,
        layer.copyWith(studioItemId: const Uuid().v4()),
      );
      _activeIndex = index + 1;
      _textBodyCtrl = TextEditingController(text: _active.textContent ?? '');
      _textBodyCtrl.addListener(() {
        final layer = _layers[_activeIndex];
        _layers[_activeIndex] = layer.copyWith(
          textContent: _textBodyCtrl.text.trim(),
        );
      });
      _setupPreview();
    });
    showToast(context, 'Layer duplicated', type: ToastType.success);
  }

  void _deleteLayer(int index) {
    if (_layers.length <= 1) {
      showToast(context, 'Keep at least one layer', type: ToastType.info);
      return;
    }
    setState(() {
      _layers.removeAt(index);
      if (_activeIndex >= _layers.length) _activeIndex = _layers.length - 1;
      _textBodyCtrl = TextEditingController(text: _active.textContent ?? '');
      _textBodyCtrl.addListener(() {
        final layer = _layers[_activeIndex];
        _layers[_activeIndex] = layer.copyWith(
          textContent: _textBodyCtrl.text.trim(),
        );
      });
      _setupPreview();
    });
    showToast(context, 'Layer removed', type: ToastType.info);
  }

  void _selectLayer(int index) {
    setState(() {
      _activeIndex = index;
      _textBodyCtrl = TextEditingController(text: _active.textContent ?? '');
      _textBodyCtrl.addListener(() {
        final layer = _layers[_activeIndex];
        _layers[_activeIndex] = layer.copyWith(
          textContent: _textBodyCtrl.text.trim(),
        );
      });
      _setupPreview();
      if (_active.studioItemId != null) {
        _loadSavedCaptions();
      }
    });
  }

  // ── captions ──────────────────────────────────────────────────────────

  // ignore: unused_element
  List<Map<String, dynamic>> get _captions =>
      List<Map<String, dynamic>>.from(_active.captions);

  Future<void> _loadSavedCaptions() async {
    if (_active.studioItemId == null) return;
    try {
      final raw = await ref
          .read(feedRepositoryProvider)
          .getStudioCaptions(_active.studioItemId!);
      final data = (raw['data'] as Map<String, dynamic>?) ?? {};
      final segments = data['captions'];
      if (segments is List) {
        setState(() {
          final parsed = <Map<String, dynamic>>[];
          for (final s in segments) {
            if (s is Map) {
              parsed.add({
                'start_ms': (s['start_ms'] as num?)?.toInt() ?? 0,
                'end_ms': (s['end_ms'] as num?)?.toInt() ?? 0,
                'text': (s['text'] as String?) ?? '',
              });
            }
          }
          _layers[_activeIndex] = _active.copyWith(captions: parsed);
        });
      }
    } catch (_) {
      // captions optional
    }
  }

  Future<void> _persistCaptions() async {
    if (_active.studioItemId == null) return;
    try {
      await ref.read(feedRepositoryProvider).saveStudioCaptions(
        _active.studioItemId!,
        {'captions': _layers[_activeIndex].captions},
      );
    } catch (_) {
      if (mounted) {
        showToast(
          context,
          'Captions saved locally — they publish with the post.',
          type: ToastType.info,
        );
      }
    }
  }

  // ignore: unused_element
  void _setCaption(int index, String field, dynamic value) {
    if (index < 0 || index >= _active.captions.length) return;
    final cap = Map<String, dynamic>.from(_active.captions[index]);
    cap[field] = value;
    _applyActive(
      (layer) => layer.copyWith(
        captions: [
          for (var i = 0; i < layer.captions.length; i++)
            i == index ? Map<String, dynamic>.from(cap) : layer.captions[i],
        ],
      ),
      coalesceKey: 'captions',
    );
    _persistCaptions();
  }

  void _addCaptionLine() {
    final now = _previewPositionMs.clamp(
      0,
      _durationMs > 0 ? _durationMs : 60000,
    );
    final end = (now + 3000).clamp(
      0,
      _durationMs > 0 ? _durationMs : now + 3000,
    );
    _applyActive(
      (layer) => layer.copyWith(
        captions: [
          ...layer.captions,
          {'start_ms': now, 'end_ms': end, 'text': ''},
        ],
      ),
    );
    _persistCaptions();
    showToast(context, 'Caption line added', type: ToastType.success);
  }

  void _removeCaption(int index) {
    if (index < 0 || index >= _active.captions.length) return;
    _applyActive(
      (layer) => layer.copyWith(captions: [...layer.captions]..removeAt(index)),
    );
    _persistCaptions();
  }

  // ── done ──────────────────────────────────────────────────────────────

  void _done() {
    final layers = _yourStory
        ? [
            for (final m in _layers)
              m.copyWith(
                editMeta: {
                  ...(m.editMeta ?? const <String, dynamic>{}),
                  'your_story': true,
                },
              ),
          ]
        : _layers;
    unawaited(_clearDraft());
    Navigator.of(context).pop(
      BudPressStudioResult(
        layers: layers,
        visibility: _visibility,
        commentsEnabled: _commentsEnabled,
      ),
    );
  }

  // ── preview render ────────────────────────────────────────────────────

  Widget _buildPreview() {
    final active = _active;
    final meta = active.editMeta ?? const <String, dynamic>{};
    final opacity = ((meta['opacity'] as num?)?.toDouble() ?? 1.0).clamp(
      0.1,
      1.0,
    );
    final preview = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: captureRatioValue(
          (meta['capture_aspect'] ?? meta['aspect'] ?? '9:16').toString(),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
            if (_isVideo && _controller != null)
              Video(controller: _controller!, controls: NoVideoControls)
            else if (_isPhoto && active.path.isNotEmpty)
              Image.file(
                File(active.path),
                fit: BoxFit.cover,
                width: double.infinity,
              )
            else if (_isText)
              _TextPreview(
                text: active.textContent ?? '',
                style: active.textStyle ?? const {},
              )
            else if (_isAudio)
              _AudioPreview(
                title: active.name,
                durationMs: active.durationMs ?? 0,
                positionMs: _previewPositionMs,
                onSeek: (ms) => setState(() => _previewPositionMs = ms),
              )
            else
              Center(
                child: Icon(
                  Icons.add_a_photo,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            // Captions overlay (active at preview position). Hidden while
            // hold-to-compare shows the plain media.
            if (!_compareOriginal && _active.captions.isNotEmpty)
              CaptionOverlay(
                captions: [
                  for (final c in _active.captions)
                    CaptionSegment(
                      startMs: (c['start_ms'] as num?)?.toInt() ?? 0,
                      endMs: (c['end_ms'] as num?)?.toInt() ?? 0,
                      text: (c['text'] as String?) ?? '',
                    ),
                ],
                positionMs: _previewPositionMs,
                style:
                    (active.editMeta ?? {})['captions_style']
                        as Map<String, dynamic>?,
              ),
            // Layerable overlays (text overlays + stickers). Drag moves the
            // top overlay, pinch scales it, twist rotates it; double-tap
            // opens the overlay tools.
            if (!_compareOriginal &&
                ((active.editMeta ?? {}).containsKey('text_overlays') ||
                    (active.editMeta ?? {}).containsKey('stickers')))
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onScaleStart: (_) {
                  _gestureLastScale = 1;
                  _gestureLastRotation = 0;
                  _pushUndo();
                },
                onScaleUpdate: _applyOverlayGesture,
                onScaleEnd: (_) => _scheduleDraftSave(),
                onDoubleTap: () => setState(() => _tab = 'overlays'),
                child: CreativeOverlays(
                  meta: active.editMeta,
                  positionMs: _previewPositionMs,
                ),
              ),
          ],
        ),
      ),
    );
    // Filters/Adjust share one reply: ColorFiltered matrix from editMeta.
    // Opacity + mask are preview-only renderings of their meta flags.
    // Hold-to-compare bypasses all three and shows the plain media.
    Widget wrapped = preview;
    if (!_compareOriginal) {
      wrapped = ColorFiltered(
        colorFilter: ColorFilter.matrix(filterMatrixForMeta(active.editMeta)),
        child: preview,
      );
      if (opacity < 1.0) wrapped = Opacity(opacity: opacity, child: wrapped);
      if (meta['mask'] == 'circle') wrapped = ClipOval(child: wrapped);
    }
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPressStart: (_) {
        if (!_compareOriginal) setState(() => _compareOriginal = true);
      },
      onLongPressEnd: (_) {
        if (_compareOriginal) setState(() => _compareOriginal = false);
      },
      onLongPressCancel: () {
        if (_compareOriginal) setState(() => _compareOriginal = false);
      },
      child: Stack(
        children: [
          wrapped,
          Positioned(
            left: 8,
            bottom: 8,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _compareOriginal ? 'Original' : 'Hold to compare',
                  style: const TextStyle(color: Colors.white, fontSize: 10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLayerStrip() {
    return SizedBox(
      height: 96,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _layers.length,
        itemBuilder: (_, i) {
          final layer = _layers[i];
          final selected = i == _activeIndex;
          return GestureDetector(
            onTap: () => _selectLayer(i),
            child: Container(
              width: 76,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: selected
                    ? BuddyColors.green
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: selected ? BuddyColors.green : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: _layerThumb(layer),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    layer.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected
                          ? Theme.of(context).colorScheme.surface
                          : Theme.of(context).colorScheme.onSurface,
                      fontSize: 10,
                      fontWeight: selected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                  if (_active.captions.isNotEmpty && i == _activeIndex)
                    const Icon(
                      Icons.closed_caption,
                      size: 12,
                      color: BuddyColors.green,
                    ),
                  // Compact 18dp tap targets: four default IconButtons
                  // (48dp minimums) overflow the 72dp-wide strip tile.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final (icon, action, enabled) in [
                        (Icons.move_up, () => _moveLayer(i, i - 1), i > 0),
                        (
                          Icons.move_down,
                          () => _moveLayer(i, i + 1),
                          i < _layers.length - 1,
                        ),
                        (Icons.content_copy, () => _duplicateLayer(i), true),
                        (Icons.close, () => _deleteLayer(i), true),
                      ])
                        GestureDetector(
                          onTap: enabled ? action : null,
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              icon,
                              size: 14,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant
                                  .withValues(alpha: enabled ? 1 : 0.35),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _layerThumb(ComposerMedia m) {
    if (m.type == 'image' && m.path.isNotEmpty) {
      return Image.file(File(m.path), width: 40, height: 40, fit: BoxFit.cover);
    }
    if (m.type == 'video' && m.path.isNotEmpty) {
      return SizedBox(
        width: 40,
        height: 40,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.file(File(m.path), width: 40, height: 40, fit: BoxFit.cover),
            const Center(
              child: Icon(
                Icons.play_circle_outline,
                size: 24,
                color: Colors.white70,
              ),
            ),
          ],
        ),
      );
    }
    if (m.type == 'text') {
      return Container(
        width: 40,
        height: 40,
        color: _parseBgColor(m.textStyle?['background']),
        alignment: Alignment.center,
        child: Text(
          (m.textContent ?? '').isNotEmpty
              ? (m.textContent!).substring(0, 1)
              : 'T',
          style: TextStyle(
            color: _parseColor(m.textStyle?['color'], Colors.white),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }
    if (m.type == 'audio') {
      return Center(
        child: Icon(
          Icons.audiotrack,
          size: 24,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );
    }
    return Center(
      child: Icon(
        Icons.image_outlined,
        size: 24,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }

  // ── tabs ──────────────────────────────────────────────────────────────

  List<_Tab> _tabs() {
    final tabs = <_Tab>[
      _Tab('preview', Icons.preview, 'Preview'),
      _Tab('timeline', Icons.movie_outlined, 'Edit'),
    ];
    if (_isVideo) {
      tabs.addAll([
        _Tab('trim', Icons.content_cut, 'Trim'),
        _Tab('sound', Icons.music_note, 'Sound'),
        _Tab('captions', Icons.closed_caption, 'Captions'),
        _Tab('overlays', Icons.sticky_note_2, 'Overlays'),
      ]);
    } else if (_isPhoto) {
      tabs.addAll([
        _Tab('crop', Icons.crop, 'Crop'),
        _Tab('filter', Icons.tune, 'Filter'),
        _Tab('overlays', Icons.sticky_note_2, 'Overlays'),
        // Photos can carry a sound bed (story slides especially).
        _Tab('sound', Icons.music_note, 'Sound'),
      ]);
    } else if (_isText) {
      tabs.addAll([
        _Tab('style', Icons.text_fields, 'Style'),
        _Tab('captions', Icons.closed_caption, 'Captions'),
      ]);
    } else if (_isAudio) {
      tabs.addAll([_Tab('sound', Icons.music_note, 'Sound')]);
    }
    if (!widget.storyMode) {
      tabs.add(_Tab('cover', Icons.image_outlined, 'Cover'));
    }
    tabs.add(_Tab('audience', Icons.visibility, 'Audience'));
    return tabs;
  }

  Widget _tabChip(_Tab tab) {
    final selected = _tab == tab.key;
    return GestureDetector(
      onTap: () => setState(() => _tab = tab.key),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? BuddyColors.green
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              tab.icon,
              size: 14,
              color: selected
                  ? Theme.of(context).colorScheme.surface
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Text(
              tab.label,
              style: TextStyle(
                color: selected
                    ? Theme.of(context).colorScheme.surface
                    : Theme.of(context).colorScheme.onSurface,
                fontSize: 11,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── editor panels ─────────────────────────────────────────────────────

  Widget _buildPanel() {
    switch (_tab) {
      case 'preview':
        return const _EmptyPanel();
      case 'timeline':
        return _buildTimelinePanel();
      case 'trim':
        return _TrimPanel(
          mediaPath: _active.path,
          durationMs: _durationMs > 0
              ? _durationMs
              : (_active.durationMs ?? _active.trimEndMs),
          trimStartMs: _active.trimStartMs,
          trimEndMs: _active.trimEndMs,
          // Stories are short: cap at 60s in story mode (posts keep 180s).
          maxTrimMs: widget.storyMode ? 60 * 1000 : _maxTrimMs,
          onDone: () => setState(() => _tab = 'preview'),
          onPreviewSeek: (ms) => _seekPreviewTo(ms),
          onChangeEnd: (v) => _seekPreviewTo(v.start),
          onChange: (v) {
            _applyActive(
              (layer) => layer.copyWith(trimStartMs: v.start, trimEndMs: v.end),
            );
            _setupPreview();
            _seekPreviewTo(v.start);
          },
        );
      case 'crop':
        return _CropPanel(
          onAspect: (aspect) =>
              _applyMeta({'aspect': aspect, 'capture_aspect': aspect}),
        );
      case 'filter':
        return _FilterPanel(
          onFilter: (f) => _applyMeta({
            'filter': f.filter,
            'filter_strength': f.strength < 100 ? f.strength : null,
          }),
        );
      case 'sound':
        return _SoundPanel(
          selectedSoundId: _active.soundId,
          volume: (_active.soundVolume ?? 100),
          onSelect: (v) {
            final sound = v.sound;
            if (sound != null) {
              ref.read(soundsProvider.notifier).markUsed(sound.id);
            }
            // Built explicitly (not copyWith) so clearing the sound to
            // "Original only" can actually null soundId — copyWith treats
            // null as "keep".
            _applyActive(
              (layer) => ComposerMedia(
                path: layer.path,
                name: layer.name,
                type: layer.type,
                bytes: layer.bytes,
                remoteUrl: layer.remoteUrl,
                trimStartMs: layer.trimStartMs,
                trimEndMs: layer.trimEndMs,
                durationMs: layer.durationMs,
                soundId: sound?.id,
                soundVolume: v.volume,
                studioItemId: layer.studioItemId,
                coverOffsetSec: layer.coverOffsetSec,
                editMeta: layer.editMeta,
                textContent: layer.textContent,
                textStyle: layer.textStyle,
                captions: layer.captions,
              ),
            );
            if (sound != null) {
              showToast(context, 'Sound added', type: ToastType.success);
            }
          },
          onVolume: (v) => _applyActive(
            (layer) => layer.copyWith(soundVolume: v),
            coalesceKey: 'sound_volume',
          ),
        );
      case 'captions':
        return _CaptionsPanel(
          captions: _active.captions,
          durationMs: _durationMs,
          positionMs: _previewPositionMs,
          onChange: (captions) {
            _applyActive(
              (layer) => layer.copyWith(captions: captions),
              coalesceKey: 'captions',
            );
            _persistCaptions();
          },
          onAddLine: _addCaptionLine,
          onRemove: (i) => _removeCaption(i),
        );
      case 'overlays':
        return _OverlaysPanel(
          meta: _active.editMeta ?? {},
          onChange: (meta) =>
              _applyActive((layer) => layer.copyWith(editMeta: meta)),
        );
      case 'style':
        return _TextStylePanel(
          style: _active.textStyle ?? const {},
          onChange: (style) {
            _applyActive(
              (layer) => layer.copyWith(textStyle: style),
              coalesceKey: 'text_style',
            );
            _textBodyCtrl.text = _active.textContent ?? '';
          },
        );
      case 'cover':
        return _CoverPanel(
          durationMs: _durationMs,
          offsetSec: _active.coverOffsetSec ?? 0.0,
          onChange: (sec) => _applyActive(
            (layer) => layer.copyWith(coverOffsetSec: sec),
            coalesceKey: 'cover',
          ),
        );
      case 'audience':
        return _AudiencePanel(
          visibility: _visibility,
          commentsEnabled: _commentsEnabled,
          onChange: (v) {
            setState(() {
              _visibility = v.visibility;
              _commentsEnabled = v.commentsEnabled;
            });
            _scheduleDraftSave();
          },
        );
      default:
        return const _EmptyPanel();
    }
  }

  // ── Capture UI ───────────────────────────────────────────────────────────

  Widget _captureTool({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active
                    ? BuddyColors.green
                    : cs.surface.withValues(alpha: 0.85),
                border: Border.all(color: cs.outlineVariant),
              ),
              child: Icon(
                icon,
                color: active ? cs.onPrimary : cs.onSurface,
                size: 20,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                shadows: [Shadow(color: cs.surface, blurRadius: 4)],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCapture() {
    final cs = Theme.of(context).colorScheme;
    final controller = _cameraController;
    final ready = controller != null && controller.value.isInitialized;
    final capMs = captureModeDurationMs(_captureKind);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: cs.surface),
        // Camera preview with ratio crop mask.
        Center(
          child: AspectRatio(
            aspectRatio: captureRatioValue(_captureRatio),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_captureTab == 'camera' && ready)
                    ColorFiltered(
                      colorFilter: ColorFilter.matrix(
                        filterMatrixForPreset(_captureFilter),
                      ),
                      child: CameraPreview(controller),
                    )
                  else
                    Container(
                      color: cs.surfaceContainerHighest,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _captureTab == 'create'
                                ? Icons.photo_library_outlined
                                : Icons.videocam_outlined,
                            size: 44,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _cameraError ??
                                (_captureTab == 'create'
                                    ? 'Pick existing media to edit'
                                    : 'Camera preview unavailable'),
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 12,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          if (_captureTab == 'create') ...[
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: _pickExistingMedia,
                              icon: const Icon(Icons.photo_library),
                              label: const Text('Pick media'),
                            ),
                          ] else if (_cameraError != null)
                            TextButton(
                              onPressed: _initCamera,
                              child: const Text('Retry camera'),
                            ),
                        ],
                      ),
                    ),
                  // Crop mask border + ratio label.
                  IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.85),
                          width: 2,
                        ),
                      ),
                      alignment: Alignment.bottomLeft,
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        _captureRatio,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                        ),
                      ),
                    ),
                  ),
                  if (_countdownLeft != null)
                    Center(
                      child: Text(
                        '$_countdownLeft',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 72,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(color: Colors.black, blurRadius: 12),
                          ],
                        ),
                      ),
                    ),
                  if (_teleprompterOn && _prompterCtrl.text.isNotEmpty)
                    Positioned(
                      top: 8,
                      left: 40,
                      right: 70,
                      child: Container(
                        height: 110,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: SingleChildScrollView(
                          controller: _prompterScroll,
                          child: Text(
                            _prompterCtrl.text,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (_isRecording)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.circle,
                              color: Colors.red,
                              size: 10,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              capMs == null
                                  ? '0:${_recordElapsedSec.toString().padLeft(2, '0')}'
                                  : '${_recordElapsedSec}s / ${capMs ~/ 1000}s',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        // Top CAMERA / CREATE tabs.
        Positioned(
          top: MediaQuery.paddingOf(context).top + 4,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: cs.surface.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: cs.outlineVariant),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _captureTabChip('camera', 'CAMERA'),
                  _captureTabChip('create', 'CREATE'),
                ],
              ),
            ),
          ),
        ),
        // Right rail of labelled capture tools.
        Positioned(
          right: 10,
          top: MediaQuery.paddingOf(context).top + 70,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _captureTool(
                icon: Icons.cameraswitch_outlined,
                label: 'Flip',
                onTap: _flipCamera,
              ),
              _captureTool(
                icon: _flashMode == FlashMode.off
                    ? Icons.flash_off
                    : Icons.flash_on,
                label: 'Flash $_flashLabel',
                active: _flashMode != FlashMode.off,
                onTap: _cycleFlash,
              ),
              _captureTool(
                icon: Icons.timer_outlined,
                label: _timerSeconds == 0 ? 'Timer' : 'Timer ${_timerSeconds}s',
                active: _timerSeconds > 0,
                onTap: () => setState(
                  () => _timerSeconds = _timerSeconds == 0
                      ? 3
                      : (_timerSeconds == 3 ? 10 : 0),
                ),
              ),
              _captureTool(
                icon: Icons.grid_view,
                label: 'Layout $_captureLayout',
                active: _captureLayout > 1,
                onTap: () => setState(
                  () => _captureLayout = _captureLayout == 1
                      ? 2
                      : (_captureLayout == 2 ? 4 : 1),
                ),
              ),
              _captureTool(
                icon: Icons.aspect_ratio,
                label: 'Ratio $_captureRatio',
                onTap: () {
                  const ratios = ['9:16', '1:1', '4:5', '16:9'];
                  setState(
                    () => _captureRatio =
                        ratios[(ratios.indexOf(_captureRatio) + 1) %
                            ratios.length],
                  );
                },
              ),
              _captureTool(
                icon: Icons.face_retouching_natural_outlined,
                label: 'Retouch',
                active: _retouch != 'natural',
                onTap: () => setState(
                  () => _retouch =
                      studioRetouchPresets[(studioRetouchPresets.indexOf(
                                _retouch,
                              ) +
                              1) %
                          studioRetouchPresets.length],
                ),
              ),
              _captureTool(
                icon: Icons.view_column_outlined,
                label: 'Teleprompter',
                active: _teleprompterOn,
                onTap: _editTeleprompter,
              ),
            ],
          ),
        ),
        // Bottom stack: effects row, mode scroller, shutter row.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              color: cs.surface.withValues(alpha: 0.92),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 58,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: studioFilterPresets.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final preset = studioFilterPresets[i];
                        final selected = preset == _captureFilter;
                        return GestureDetector(
                          onTap: () => setState(() => _captureFilter = preset),
                          child: Column(
                            children: [
                              Container(
                                width: 44,
                                height: 32,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF38BDF8),
                                      Color(0xFFF472B6),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: selected
                                        ? BuddyColors.green
                                        : cs.outlineVariant,
                                    width: selected ? 2.5 : 1,
                                  ),
                                ),
                                child: ColorFiltered(
                                  colorFilter: ColorFilter.matrix(
                                    filterMatrixForPreset(preset),
                                  ),
                                  child: Container(
                                    color: Colors.white.withValues(alpha: 0.25),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                preset,
                                style: TextStyle(
                                  color: selected
                                      ? BuddyColors.green
                                      : cs.onSurfaceVariant,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 34,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        for (final mode in const [
                          '15s',
                          '60s',
                          '3m',
                          '10m',
                          'Video',
                          'Photo',
                          'Text',
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(mode),
                              selected: _captureKind == mode,
                              onSelected: (_) =>
                                  setState(() => _captureKind = mode),
                              selectedColor: BuddyColors.green,
                              labelStyle: TextStyle(
                                color: _captureKind == mode
                                    ? cs.onPrimary
                                    : cs.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                              backgroundColor: cs.surfaceContainerHighest,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        // Gallery thumb (bottom-left): opens the picker.
                        GestureDetector(
                          onTap: _pickExistingMedia,
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: cs.outlineVariant),
                            ),
                            child: _capturedPaths.isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.file(
                                      File(_capturedPaths.last),
                                      fit: BoxFit.cover,
                                    ),
                                  )
                                : Icon(
                                    Icons.photo_library_outlined,
                                    color: cs.onSurfaceVariant,
                                  ),
                          ),
                        ),
                        const Spacer(),
                        // Shutter.
                        GestureDetector(
                          onTap: _captureTab == 'create'
                              ? _pickExistingMedia
                              : _runShutter,
                          child: Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isRecording ? Colors.red : cs.surface,
                              border: Border.all(
                                color: _isRecording
                                    ? Colors.red
                                    : BuddyColors.green,
                                width: 4,
                              ),
                            ),
                            child: Icon(
                              _isRecording
                                  ? Icons.stop
                                  : (_captureKind == 'Photo'
                                        ? Icons.camera_alt
                                        : Icons.videocam),
                              color: _isRecording
                                  ? Colors.white
                                  : BuddyColors.green,
                              size: 28,
                            ),
                          ),
                        ),
                        const Spacer(),
                        SizedBox(
                          width: 48,
                          child: Text(
                            _capturedPaths.isEmpty
                                ? ''
                                : '${_capturedPaths.length}/$_captureLayout',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_retouch != 'natural' || _captureLayout > 1)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        [
                          _retouch,
                          if (_captureLayout > 1) 'Layout $_captureLayout',
                        ].join(' · '),
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _captureTabChip(String key, String label) {
    final cs = Theme.of(context).colorScheme;
    final selected = _captureTab == key;
    return GestureDetector(
      onTap: () => setState(() => _captureTab = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? BuddyColors.green : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? cs.onPrimary : cs.onSurfaceVariant,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
        ),
      ),
    );
  }

  // ── Timeline/trim mode chrome ────────────────────────────────────────────

  /// Slim bar shown while editing: Done returns to the preview tab and
  /// undo/redo mirror the timeline transport row below (play/pause stays
  /// only in that transport row, so it is not duplicated here).
  Widget _buildTimelineTopBar() {
    final cs = Theme.of(context).colorScheme;
    Widget topButton({
      required IconData icon,
      required String tooltip,
      required VoidCallback? onPressed,
    }) => IconButton(
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      icon: Icon(icon, size: 19),
      color: cs.onSurface,
      onPressed: onPressed,
    );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        children: [
          topButton(
            icon: Icons.check,
            tooltip: 'Done',
            onPressed: () => setState(() => _tab = 'preview'),
          ),
          Expanded(
            child: Text(
              _tab == 'trim' ? 'Trimming' : 'Editing timeline',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          topButton(
            icon: Icons.undo,
            tooltip: 'Undo',
            onPressed: _undoStack.isEmpty ? null : _undo,
          ),
          topButton(
            icon: Icons.redo,
            tooltip: 'Redo',
            onPressed: _redoStack.isEmpty ? null : _redo,
          ),
        ],
      ),
    );
  }

  // ── Preview-mode right rail ──────────────────────────────────────────────

  Widget _buildStudioRail() {
    final cs = Theme.of(context).colorScheme;
    Widget tool(IconData icon, String label, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: cs.surface.withValues(alpha: 0.88),
                border: Border.all(color: cs.outlineVariant),
              ),
              child: Icon(icon, color: cs.onSurface, size: 20),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                shadows: [Shadow(color: cs.surface, blurRadius: 4)],
              ),
            ),
          ],
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      decoration: BoxDecoration(
        color: cs.surface.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () => setState(() => _railExpanded = !_railExpanded),
            child: Icon(
              _railExpanded ? Icons.chevron_right : Icons.chevron_left,
              color: cs.onSurfaceVariant,
              size: 18,
            ),
          ),
          if (_railExpanded) ...[
            tool(
              Icons.movie_outlined,
              'Edit',
              () => setState(() => _tab = 'timeline'),
            ),
            tool(Icons.auto_awesome_outlined, 'Templates', _showTemplates),
            tool(
              Icons.text_fields,
              'Text',
              () => setState(() => _tab = 'overlays'),
            ),
            tool(
              Icons.sticky_note_2_outlined,
              'Stickers',
              () => setState(() => _tab = 'overlays'),
            ),
            tool(Icons.tune, 'Filters', () => setState(() => _tab = 'filter')),
            tool(Icons.mic_none, 'Voice', () => setState(() => _tab = 'sound')),
            tool(
              Icons.closed_caption_outlined,
              'Captions',
              () => setState(() => _tab = 'captions'),
            ),
            tool(Icons.save_outlined, 'Save', _done),
          ],
        ],
      ),
    );
  }

  void _showTemplates() {
    final cs = Theme.of(context).colorScheme;
    const templates = [
      ('Clean', 'none', 'natural', '9:16'),
      ('Vivid gym', 'vivid', 'bright', '9:16'),
      ('Warm story', 'warm', 'soft', '4:5'),
      ('Mono focus', 'mono', 'smooth', '1:1'),
      ('Dramatic', 'dramatic', 'natural', '16:9'),
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: cs.surface,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Text(
                'Templates',
                style: TextStyle(
                  color: cs.onSurface,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
            for (final tpl in templates)
              ListTile(
                leading: Icon(Icons.auto_awesome_outlined, color: cs.primary),
                title: Text(tpl.$1, style: TextStyle(color: cs.onSurface)),
                subtitle: Text(
                  '${tpl.$2} · ${tpl.$3} · ${tpl.$4}',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
                onTap: () {
                  _mutateActiveMeta({
                    'filter': tpl.$2,
                    'retouch': tpl.$3,
                    'captions_style': {
                      'placement': 'bottom',
                      'font': 'classic',
                    },
                    'capture_aspect': tpl.$4,
                    'aspect': tpl.$4,
                    'template': tpl.$1,
                  });
                  Navigator.of(sheetContext).pop();
                  showToast(
                    context,
                    'Template applied',
                    type: ToastType.success,
                  );
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ── Undo / redo for layer mutations ──────────────────────────────────────

  final List<List<ComposerMedia>> _undoStack = [];
  final List<List<ComposerMedia>> _redoStack = [];

  dynamic _cloneMetaValue(dynamic v) {
    if (v is Map<String, dynamic>) {
      return {for (final e in v.entries) e.key: _cloneMetaValue(e.value)};
    }
    if (v is Map) {
      return {
        for (final e in v.entries) e.key.toString(): _cloneMetaValue(e.value),
      };
    }
    if (v is List) return [for (final e in v) _cloneMetaValue(e)];
    return v;
  }

  Map<String, dynamic>? _cloneMetaMap(Map<String, dynamic>? m) => m == null
      ? null
      : {for (final e in m.entries) e.key: _cloneMetaValue(e.value)};

  List<ComposerMedia> _cloneLayers() => [
    for (final m in _layers)
      m.copyWith(
        editMeta: _cloneMetaMap(m.editMeta),
        textStyle: _cloneMetaMap(m.textStyle),
        captions: [for (final c in m.captions) Map<String, dynamic>.from(c)],
      ),
  ];

  String? _undoCoalesceKey;
  DateTime? _undoCoalesceAt;

  void _pushUndo({String? coalesceKey}) {
    // Continuous controls (sliders, caption text fields) fire many changes
    // in a row; coalesce bursts under one key into a single undo step whose
    // snapshot predates the burst.
    final now = DateTime.now();
    if (coalesceKey != null &&
        coalesceKey == _undoCoalesceKey &&
        _undoCoalesceAt != null &&
        now.difference(_undoCoalesceAt!) < const Duration(seconds: 1)) {
      return;
    }
    _undoCoalesceKey = coalesceKey;
    _undoCoalesceAt = now;
    _undoStack.add(_cloneLayers());
    if (_undoStack.length > 30) _undoStack.removeAt(0);
    _redoStack.clear();
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    setState(() {
      _redoStack.add(_cloneLayers());
      _layers = _undoStack.removeLast();
      if (_activeIndex >= _layers.length) _activeIndex = _layers.length - 1;
    });
    _setupPreview();
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    setState(() {
      _undoStack.add(_cloneLayers());
      _layers = _redoStack.removeLast();
      if (_activeIndex >= _layers.length) _activeIndex = _layers.length - 1;
    });
    _setupPreview();
  }

  /// Drag/pinch/twist on the preview: edits the topmost overlay (last text
  /// overlay, else last sticker) in place.
  void _applyOverlayGesture(ScaleUpdateDetails d) {
    if (_layers.isEmpty) return;
    final meta = Map<String, dynamic>.from(_active.editMeta ?? {});
    final size = MediaQuery.sizeOf(context);
    final scaleFactor = (d.scale / _gestureLastScale).clamp(0.8, 1.25);
    final rotDeltaDeg = (d.rotation - _gestureLastRotation) * 180 / 3.14159265;
    _gestureLastScale = d.scale;
    _gestureLastRotation = d.rotation;
    final dxPct = d.focalPointDelta.dx / size.width * 100;
    final dyPct = d.focalPointDelta.dy / size.height * 100;

    final overlays = meta['text_overlays'];
    if (overlays is List && overlays.isNotEmpty) {
      final list = [
        for (final e in overlays)
          if (e is Map) Map<String, dynamic>.from(e),
      ];
      if (list.isEmpty) return;
      final t = list.last;
      t['x'] = (((t['x'] as num?)?.toDouble() ?? 50) + dxPct).clamp(0.0, 100.0);
      t['y'] = (((t['y'] as num?)?.toDouble() ?? 0) + dyPct).clamp(0.0, 100.0);
      t['size'] = (((t['size'] as num?)?.toDouble() ?? 1) * scaleFactor).clamp(
        0.0,
        2.0,
      );
      t['rotation'] = (((t['rotation'] as num?)?.toDouble() ?? 0) + rotDeltaDeg)
          .clamp(-180.0, 180.0);
      meta['text_overlays'] = list;
    } else {
      final stickers = meta['stickers'];
      if (stickers is! List || stickers.isEmpty) return;
      final list = [
        for (final e in stickers)
          if (e is Map) Map<String, dynamic>.from(e),
      ];
      if (list.isEmpty) return;
      final t = list.last;
      t['x'] = (((t['x'] as num?)?.toDouble() ?? 50) + dxPct).clamp(0.0, 100.0);
      t['y'] = (((t['y'] as num?)?.toDouble() ?? 50) + dyPct).clamp(0.0, 100.0);
      t['scale'] = (((t['scale'] as num?)?.toDouble() ?? 1) * scaleFactor)
          .clamp(0.5, 2.0);
      t['rotation'] = (((t['rotation'] as num?)?.toDouble() ?? 0) + rotDeltaDeg)
          .clamp(-180.0, 180.0);
      meta['stickers'] = list;
    }
    setState(() => _layers[_activeIndex] = _active.copyWith(editMeta: meta));
  }

  /// Single funnel for editMeta patches: pushes undo, merges [patch] into
  /// the active layer's meta (a null value deletes the key, which is how
  /// e.g. a cleared voice effect / filter strength is represented) and
  /// schedules a draft save. Every panel edit routes through here (or
  /// [_applyActive] for non-meta fields) so nothing mutates silently.
  void _applyMeta(
    Map<String, dynamic> patch, {
    bool pushUndo = true,
    String? coalesceKey,
  }) {
    if (_layers.isEmpty || _activeIndex < 0 || _activeIndex >= _layers.length) {
      return;
    }
    if (pushUndo) _pushUndo(coalesceKey: coalesceKey);
    setState(() {
      final meta = {...(_active.editMeta ?? const <String, dynamic>{})};
      patch.forEach((key, value) {
        if (value == null) {
          meta.remove(key);
        } else {
          meta[key] = value;
        }
      });
      _layers[_activeIndex] = _active.copyWith(editMeta: meta);
    });
    _scheduleDraftSave();
  }

  void _mutateActiveMeta(Map<String, dynamic> patch) => _applyMeta(patch);

  /// Same funnel for whole-layer fields (trim, sound, captions, text style,
  /// cover): push undo, replace the active layer, schedule a draft save.
  void _applyActive(
    ComposerMedia Function(ComposerMedia active) update, {
    bool pushUndo = true,
    String? coalesceKey,
    bool scheduleSave = true,
  }) {
    if (_layers.isEmpty || _activeIndex < 0 || _activeIndex >= _layers.length) {
      return;
    }
    if (pushUndo) _pushUndo(coalesceKey: coalesceKey);
    final updated = update(_active);
    setState(() => _layers[_activeIndex] = updated);
    if (scheduleSave) _scheduleDraftSave();
  }

  void _autoCaption() {
    final start = _previewPositionMs.clamp(
      0,
      _durationMs > 0 ? _durationMs : 60000,
    );
    final end = (start + 3000).clamp(
      start + 1,
      _durationMs > 0 ? _durationMs : start + 3000,
    );
    _applyActive(
      (layer) => layer.copyWith(
        captions: [
          ...layer.captions,
          {
            'start_ms': start,
            'end_ms': end,
            'text': 'Caption at ${_fmtMs(start)}',
          },
        ],
      ),
    );
    showToast(
      context,
      'Caption added at playhead — edit it in Captions',
      type: ToastType.success,
    );
  }

  // ── Timeline edit mode ───────────────────────────────────────────────────

  Widget _timelineTool({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool soon = false,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 40,
              decoration: BoxDecoration(
                color: soon
                    ? cs.surfaceContainerHighest.withValues(alpha: 0.5)
                    : cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: cs.outlineVariant),
              ),
              child: Icon(
                icon,
                color: soon
                    ? cs.onSurfaceVariant.withValues(alpha: 0.5)
                    : cs.onSurface,
                size: 19,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: soon
                    ? cs.onSurfaceVariant.withValues(alpha: 0.6)
                    : cs.onSurfaceVariant,
                fontSize: 10,
              ),
            ),
            if (soon)
              Text(
                'Soon',
                style: TextStyle(
                  color: cs.onSurfaceVariant.withValues(alpha: 0.7),
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _timelineGroupLabel(String label) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 10, 0),
      child: Center(
        child: Text(
          label.toUpperCase(),
          style: TextStyle(
            color: cs.onSurfaceVariant,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }

  Future<void> _showAdjustDialog() async {
    final meta = _active.editMeta ?? const {};
    double b = (meta['adjust_brightness'] as num?)?.toDouble() ?? 0;
    double c = (meta['adjust_contrast'] as num?)?.toDouble() ?? 0;
    double s = (meta['adjust_saturation'] as num?)?.toDouble() ?? 0;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Adjust'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _adjustSlider('Brightness', b, (v) => setLocal(() => b = v)),
              _adjustSlider('Contrast', c, (v) => setLocal(() => c = v)),
              _adjustSlider('Saturation', s, (v) => setLocal(() => s = v)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      _mutateActiveMeta({
        'adjust_brightness': b.round(),
        'adjust_contrast': c.round(),
        'adjust_saturation': s.round(),
      });
    }
  }

  Widget _adjustSlider(
    String label,
    double value,
    ValueChanged<double> onChanged,
  ) {
    return Row(
      children: [
        SizedBox(
          width: 86,
          child: Text(label, style: const TextStyle(fontSize: 12)),
        ),
        Expanded(
          child: Slider(
            value: value,
            min: -100,
            max: 100,
            divisions: 40,
            label: value.round().toString(),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 32,
          child: Text(
            value.round().toString(),
            style: const TextStyle(fontSize: 11),
          ),
        ),
      ],
    );
  }

  Future<void> _showOpacityDialog() async {
    double opacity = ((_active.editMeta?['opacity'] as num?)?.toDouble() ?? 1.0)
        .clamp(0.1, 1.0);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Layer opacity'),
          content: Slider(
            value: opacity,
            min: 0.1,
            max: 1.0,
            divisions: 18,
            label: opacity.toStringAsFixed(1),
            onChanged: (v) => setLocal(() => opacity = v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      _mutateActiveMeta({'opacity': double.parse(opacity.toStringAsFixed(2))});
    }
  }

  Future<void> _showVolumeDialog() async {
    double vol = _active.soundVolume ?? 100;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Sound volume'),
          content: Slider(
            value: vol,
            min: 0,
            max: 100,
            divisions: 20,
            label: vol.round().toString(),
            onChanged: (v) => setLocal(() => vol = v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      _applyActive((layer) => layer.copyWith(soundVolume: vol));
    }
  }

  Widget _buildTimelinePanel() {
    final cs = Theme.of(context).colorScheme;
    final meta = _active.editMeta ?? const <String, dynamic>{};
    final totalMs = _durationMs > 0 ? _durationMs : (_active.durationMs ?? 0);
    final stickers = (meta['stickers'] as List?)?.cast<Map>() ?? const [];
    final overlays = (meta['text_overlays'] as List?)?.cast<Map>() ?? const [];
    Widget laneLabel(String label) => SizedBox(
      width: 52,
      child: Text(
        label,
        style: TextStyle(
          color: cs.onSurfaceVariant,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    Widget laneBar(String text, {VoidCallback? onTap, IconData? icon}) =>
        GestureDetector(
          onTap: onTap,
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 14, color: cs.onSurfaceVariant),
                  const SizedBox(width: 6),
                ],
                Text(text, style: TextStyle(color: cs.onSurface, fontSize: 11)),
              ],
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Transport row.
        Row(
          children: [
            Flexible(
              child: Text(
                '${_fmtMs(_previewPositionMs)} / ${_fmtMs(totalMs)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: cs.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Auto-caption at playhead',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: const Icon(Icons.auto_fix_high, size: 18),
              color: cs.onSurfaceVariant,
              onPressed: _autoCaption,
            ),
            IconButton(
              tooltip: 'Undo',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: const Icon(Icons.undo),
              color: _undoStack.isEmpty
                  ? cs.onSurfaceVariant.withValues(alpha: 0.4)
                  : cs.onSurface,
              onPressed: _undoStack.isEmpty ? null : _undo,
            ),
            IconButton(
              tooltip: 'Redo',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: const Icon(Icons.redo),
              color: _redoStack.isEmpty
                  ? cs.onSurfaceVariant.withValues(alpha: 0.4)
                  : cs.onSurface,
              onPressed: _redoStack.isEmpty ? null : _redo,
            ),
            IconButton(
              tooltip: _fullscreenPreview
                  ? 'Exit fullscreen preview'
                  : 'Fullscreen preview',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: Icon(
                _fullscreenPreview ? Icons.fullscreen_exit : Icons.fullscreen,
                size: 19,
              ),
              color: cs.onSurfaceVariant,
              onPressed: () =>
                  setState(() => _fullscreenPreview = !_fullscreenPreview),
            ),
            IconButton(
              tooltip: _isPlaying ? 'Pause' : 'Play',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: Icon(
                _isPlaying ? Icons.pause_circle : Icons.play_circle,
                size: 26,
              ),
              color: BuddyColors.green,
              onPressed: () async {
                final player = _player;
                if (player == null) return;
                if (_isPlaying) {
                  await player.pause();
                  if (mounted) setState(() => _isPlaying = false);
                } else {
                  await player.seek(Duration(milliseconds: _previewPositionMs));
                  await player.play();
                  if (mounted) setState(() => _isPlaying = true);
                }
              },
            ),
          ],
        ),
        // Ruler ticks + draggable playhead scrub.
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final frac = totalMs > 0
                ? (_previewPositionMs / totalMs).clamp(0.0, 1.0)
                : 0.0;
            return GestureDetector(
              onHorizontalDragUpdate: (d) {
                if (totalMs <= 0) return;
                final box = context.findRenderObject() as RenderBox?;
                if (box == null) return;
                final local = box
                    .globalToLocal(d.globalPosition)
                    .dx
                    .clamp(0.0, w);
                final ms = (local / w * totalMs).round();
                setState(() => _previewPositionMs = ms);
                _player?.seek(Duration(milliseconds: ms));
              },
              child: Container(
                height: 30,
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Stack(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i <= 10; i++)
                          Container(
                            width: 1,
                            height: i % 5 == 0 ? 14 : 8,
                            color: cs.onSurfaceVariant.withValues(alpha: 0.5),
                          ),
                      ],
                    ),
                    Positioned(
                      left: w * frac - 1,
                      top: 0,
                      bottom: 0,
                      child: Container(width: 2, color: BuddyColors.red),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        // Real lanes: layer chips, the active clip segment, a sound
        // waveform, caption markers and text/sticker timing bars, all
        // sharing one playhead line drawn across the stack.
        SizedBox(
          height: 186,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final trackWidth = (constraints.maxWidth - 52).clamp(
                0.0,
                double.infinity,
              );
              final effectiveEnd = _active.trimEndMs > _active.trimStartMs
                  ? _active.trimEndMs
                  : totalMs;
              double fracOf(int ms) =>
                  totalMs > 0 ? (ms / totalMs).clamp(0.0, 1.0) : 0.0;
              double xOf(int ms) => fracOf(ms) * trackWidth;
              var segLeft = xOf(_active.trimStartMs);
              var segWidth = (xOf(effectiveEnd) - segLeft).clamp(
                0.0,
                trackWidth,
              );
              if (trackWidth > 48 && segWidth < 48) segWidth = 48;
              if (segLeft + segWidth > trackWidth) {
                segLeft = (trackWidth - segWidth).clamp(0.0, trackWidth);
              }
              double barWidth(int start, int end) {
                final left = xOf(start);
                final wanted = (xOf(end) - left).clamp(10.0, double.infinity);
                final room = (trackWidth - left).clamp(0.0, double.infinity);
                return wanted > room ? room : wanted;
              }

              void seekTo(int ms) {
                setState(
                  () => _previewPositionMs = totalMs > 0
                      ? ms.clamp(0, totalMs)
                      : ms.clamp(0, 1 << 30),
                );
                try {
                  _player?.seek(Duration(milliseconds: ms));
                } catch (_) {}
              }

              Widget laneRow(String label, Widget track) => Row(
                children: [
                  laneLabel(label),
                  Expanded(child: track),
                ],
              );
              Widget trackShell({
                required double height,
                required Widget child,
                VoidCallback? onTap,
              }) => GestureDetector(
                onTap: onTap,
                child: Container(
                  height: height,
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: child,
                ),
              );

              final wave = studioWaveformFractions(
                '${_active.soundId ?? ''}|${_active.path}|${_active.name}',
                48,
              );
              final timedEntries =
                  <({int start, int end, String label, Color color})>[
                    for (final o in overlays)
                      (
                        start: (o['start_ms'] as num?)?.toInt() ?? 0,
                        end: (o['end_ms'] as num?)?.toInt() ?? 0,
                        label: (o['text'] as String?) ?? '',
                        color: const Color(0xFFFF3CA7),
                      ),
                    for (final s in stickers)
                      (
                        start: (s['start_ms'] as num?)?.toInt() ?? 0,
                        end: (s['end_ms'] as num?)?.toInt() ?? 0,
                        label: (s['content'] as String?) ?? '',
                        color: const Color(0xFFFF9800),
                      ),
                  ];
              return Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Layer chips: tap selects the active layer.
                      SizedBox(
                        height: 30,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (var i = 0; i < _layers.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: GestureDetector(
                                  onTap: () => _selectLayer(i),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: i == _activeIndex
                                          ? BuddyColors.green
                                          : cs.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(15),
                                      border: Border.all(
                                        color: i == _activeIndex
                                            ? BuddyColors.green
                                            : cs.outlineVariant,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          _layers[i].type == 'video'
                                              ? Icons.movie_outlined
                                              : _layers[i].type == 'audio'
                                              ? Icons.audiotrack
                                              : _layers[i].type == 'text'
                                              ? Icons.text_fields
                                              : Icons.image_outlined,
                                          size: 12,
                                          color: i == _activeIndex
                                              ? cs.onPrimary
                                              : cs.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          _layers[i].name,
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: i == _activeIndex
                                                ? cs.onPrimary
                                                : cs.onSurface,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            laneBar(
                              '+ Add clip',
                              icon: Icons.add,
                              onTap: _showAddLayerSheet,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Clip lane: active segment from trimStart% to
                      // trimEnd% with in/out labels and a thumb at start.
                      laneRow(
                        'Clip',
                        trackShell(
                          height: 36,
                          child: Stack(
                            children: [
                              if (totalMs > 0)
                                Positioned(
                                  left: segLeft,
                                  width: segWidth,
                                  top: 2,
                                  bottom: 2,
                                  child: GestureDetector(
                                    onTap: () => seekTo(_active.trimStartMs),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: BuddyColors.green,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: 28,
                                            height: 32,
                                            child: ClipRRect(
                                              borderRadius:
                                                  const BorderRadius.horizontal(
                                                    left: Radius.circular(8),
                                                  ),
                                              child: _layerThumb(_active),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              '${_fmtMs(_active.trimStartMs)}–${_fmtMs(effectiveEnd)}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: cs.onPrimary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          const Icon(
                                            Icons.play_arrow,
                                            size: 14,
                                            color: Colors.white,
                                          ),
                                          const SizedBox(width: 4),
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                              else
                                Positioned(
                                  left: 8,
                                  top: 0,
                                  bottom: 0,
                                  child: Center(
                                    child: Text(
                                      _active.name,
                                      maxLines: 1,
                                      style: TextStyle(
                                        color: cs.onSurface,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Sound lane: deterministic waveform across the
                      // segment range, shaded up to the playhead.
                      laneRow(
                        'Sound',
                        trackShell(
                          height: 32,
                          onTap: _active.soundId == null
                              ? () => setState(() => _tab = 'sound')
                              : null,
                          child: Stack(
                            children: [
                              if (_active.soundId != null && totalMs > 0)
                                Positioned(
                                  left: segLeft,
                                  width: segWidth,
                                  top: 4,
                                  bottom: 4,
                                  child: Row(
                                    children: [
                                      for (var i = 0; i < wave.length; i++)
                                        Expanded(
                                          child: Container(
                                            margin: const EdgeInsets.symmetric(
                                              horizontal: 0.5,
                                            ),
                                            height: 6 + wave[i] * 16,
                                            decoration: BoxDecoration(
                                              color:
                                                  segLeft +
                                                          (i + 0.5) /
                                                              wave.length *
                                                              segWidth <=
                                                      xOf(_previewPositionMs)
                                                  ? BuddyColors.green
                                                  : cs.onSurfaceVariant
                                                        .withValues(alpha: 0.6),
                                              borderRadius:
                                                  BorderRadius.circular(2),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              Positioned(
                                left: 8,
                                right: 8,
                                top: 0,
                                bottom: 0,
                                child: Align(
                                  alignment: _active.soundId == null
                                      ? Alignment.centerLeft
                                      : Alignment.centerRight,
                                  child: Text(
                                    _active.soundId == null
                                        ? 'No sound — tap to add'
                                        : 'vol ${(_active.soundVolume ?? 100).round()}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: cs.onSurface,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Captions lane: a bar per caption; tap seeks to it.
                      laneRow(
                        'Captions',
                        trackShell(
                          height: 32,
                          onTap: _active.captions.isEmpty
                              ? () => setState(() => _tab = 'captions')
                              : null,
                          child: Stack(
                            children: [
                              if (_active.captions.isEmpty)
                                Positioned(
                                  left: 8,
                                  top: 0,
                                  bottom: 0,
                                  child: Center(
                                    child: Text(
                                      'No captions — tap to add',
                                      maxLines: 1,
                                      style: TextStyle(
                                        color: cs.onSurface,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ),
                              for (final c in _active.captions)
                                Positioned(
                                  left: xOf(
                                    (c['start_ms'] as num?)?.toInt() ?? 0,
                                  ),
                                  width: barWidth(
                                    (c['start_ms'] as num?)?.toInt() ?? 0,
                                    (c['end_ms'] as num?)?.toInt() ?? 0,
                                  ),
                                  top: 10,
                                  height: 12,
                                  child: GestureDetector(
                                    onTap: () => seekTo(
                                      (c['start_ms'] as num?)?.toInt() ?? 0,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF38BDF8),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 6,
                                            height: 6,
                                            decoration: const BoxDecoration(
                                              color: Colors.white,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 3),
                                          Expanded(
                                            child: Text(
                                              (c['text'] as String?) ?? '',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 8,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Text/sticker lane: timing bars per overlay.
                      laneRow(
                        'Text',
                        trackShell(
                          height: 32,
                          onTap: timedEntries.isEmpty
                              ? () => setState(() => _tab = 'overlays')
                              : null,
                          child: Stack(
                            children: [
                              if (timedEntries.isEmpty)
                                Positioned(
                                  left: 8,
                                  top: 0,
                                  bottom: 0,
                                  child: Center(
                                    child: Text(
                                      '+ Add text',
                                      maxLines: 1,
                                      style: TextStyle(
                                        color: cs.onSurface,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ),
                              for (var i = 0; i < timedEntries.length; i++)
                                Positioned(
                                  left: xOf(timedEntries[i].start),
                                  width: barWidth(
                                    timedEntries[i].start,
                                    timedEntries[i].end,
                                  ),
                                  top: i.isEven ? 4 : 16,
                                  height: 12,
                                  child: GestureDetector(
                                    onTap: () => seekTo(timedEntries[i].start),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: timedEntries[i].color,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        timedEntries[i].label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 8,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  // Shared playhead line across the lane stack.
                  Positioned(
                    left: 52 + xOf(_previewPositionMs),
                    top: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      child: Container(width: 2, color: BuddyColors.red),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        // Horizontally scrollable grouped tool tray.
        SizedBox(
          height: 74,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _timelineGroupLabel('Clip'),
              _timelineTool(
                icon: Icons.content_cut,
                label: 'Split',
                onTap: () {
                  _pushUndo();
                  setState(() {
                    final playhead = _previewPositionMs;
                    final first = _active.copyWith(
                      trimEndMs: playhead > _active.trimStartMs
                          ? playhead
                          : _active.trimEndMs,
                    );
                    final second = _active.copyWith(
                      studioItemId: const Uuid().v4(),
                      trimStartMs: playhead,
                      name: '${_active.name} (2)',
                    );
                    _layers[_activeIndex] = first;
                    _layers.insert(_activeIndex + 1, second);
                  });
                  _scheduleDraftSave();
                  showToast(
                    context,
                    'Split at playhead',
                    type: ToastType.success,
                  );
                },
              ),
              _timelineTool(
                icon: Icons.swap_horiz,
                label: 'Replace',
                onTap: () async {
                  final picker = ImagePicker();
                  final f = _isVideo
                      ? await picker.pickVideo(source: ImageSource.gallery)
                      : await picker.pickImage(source: ImageSource.gallery);
                  if (f == null || !mounted) return;
                  _pushUndo();
                  setState(() {
                    _layers[_activeIndex] = _active.copyWith(
                      path: f.path,
                      name: f.name,
                    );
                  });
                  _scheduleDraftSave();
                  _setupPreview();
                },
              ),
              _timelineTool(
                icon: Icons.delete_outline,
                label: 'Delete',
                onTap: () {
                  _pushUndo();
                  _deleteLayer(_activeIndex);
                },
              ),
              _timelineTool(
                icon: Icons.speed,
                label: 'Speed ${meta['speed'] ?? 1}x',
                onTap: () {
                  const speeds = [0.5, 1.0, 1.5, 2.0];
                  final cur = (meta['speed'] as num?)?.toDouble() ?? 1.0;
                  final next =
                      speeds[(speeds.indexOf(cur) + 1) % speeds.length];
                  _mutateActiveMeta({'speed': next});
                  try {
                    _player?.setRate(next);
                  } catch (_) {}
                },
              ),
              _timelineTool(
                icon: Icons.crop,
                label: 'Crop',
                onTap: () {
                  const aspects = ['9:16', '1:1', '4:5', '16:9'];
                  final cur = (meta['aspect'] ?? '9:16').toString();
                  final next =
                      aspects[(aspects.indexOf(cur) + 1) % aspects.length];
                  _mutateActiveMeta({'aspect': next, 'capture_aspect': next});
                },
              ),
              _timelineGroupLabel('Style'),
              _timelineTool(
                icon: Icons.face_retouching_natural_outlined,
                label: 'Retouch',
                onTap: () {
                  final cur = (meta['retouch'] ?? 'natural').toString();
                  final next =
                      studioRetouchPresets[(studioRetouchPresets.indexOf(cur) +
                              1) %
                          studioRetouchPresets.length];
                  _mutateActiveMeta({'retouch': next});
                },
              ),
              _timelineTool(
                icon: Icons.tune,
                label: 'Filters',
                onTap: () => setState(() => _tab = 'filter'),
              ),
              _timelineTool(
                icon: Icons.brightness_6_outlined,
                label: 'Adjust',
                onTap: _showAdjustDialog,
              ),
              _timelineTool(
                icon: Icons.content_copy,
                label: 'Copy layer',
                onTap: () {
                  _pushUndo();
                  _duplicateLayer(_activeIndex);
                },
              ),
              _timelineTool(
                icon: Icons.layers_outlined,
                label: 'Overlay add',
                onTap: () => setState(() => _tab = 'overlays'),
              ),
              _timelineGroupLabel('FX'),
              _timelineTool(
                icon: Icons.animation,
                label: 'Anim: ${meta['animation'] ?? 'none'}',
                onTap: () {
                  const anims = ['none', 'fade', 'pop', 'slide'];
                  final cur = (meta['animation'] ?? 'none').toString();
                  final next = anims[(anims.indexOf(cur) + 1) % anims.length];
                  _mutateActiveMeta({'animation': next});
                },
              ),
              _timelineTool(
                icon: Icons.opacity,
                label: 'Opacity',
                onTap: _showOpacityDialog,
              ),
              _timelineTool(
                icon: Icons.pause_circle_outline,
                label: 'Freeze',
                onTap: () => _mutateActiveMeta({
                  'freeze_frame_ms': _previewPositionMs,
                  'freeze_frame': meta['freeze_frame'] != true,
                }),
              ),
              _timelineTool(
                icon: Icons.replay,
                label: 'Reverse',
                onTap: () =>
                    _mutateActiveMeta({'reverse': meta['reverse'] != true}),
              ),
              _timelineTool(
                icon: Icons.circle_outlined,
                label: 'Mask: ${meta['mask'] ?? 'none'}',
                onTap: () {
                  const masks = ['none', 'circle', 'rect'];
                  final cur = (meta['mask'] ?? 'none').toString();
                  final next = masks[(masks.indexOf(cur) + 1) % masks.length];
                  _mutateActiveMeta({'mask': next});
                },
              ),
              _timelineGroupLabel('Audio'),
              _timelineTool(
                icon: Icons.volume_up_outlined,
                label: 'Volume',
                onTap: _showVolumeDialog,
              ),
              _timelineTool(
                icon: Icons.graphic_eq,
                label: 'Voice FX',
                onTap: () {
                  const fx = [null, 'chipmunk', 'deep', 'echo'];
                  final cur = fx.indexOf(meta['voice_effect']);
                  _mutateActiveMeta({
                    'voice_effect': fx[(cur + 1) % fx.length],
                  });
                },
              ),
              _timelineTool(
                icon: Icons.waves_outlined,
                label: 'Reduce noise',
                onTap: () => _mutateActiveMeta({
                  'reduce_noise': meta['reduce_noise'] != true,
                }),
              ),
              _timelineTool(
                icon: Icons.sync_alt,
                label: 'Sound sync',
                onTap: () => _mutateActiveMeta({
                  'sound_placement': {'start_ms': _previewPositionMs},
                }),
              ),
              _timelineGroupLabel('Soon'),
              _timelineTool(
                icon: Icons.cut_outlined,
                label: 'Cutout',
                onTap: null,
                soon: true,
              ),
              _timelineTool(
                icon: Icons.image_outlined,
                label: 'Background',
                onTap: null,
                soon: true,
              ),
              _timelineTool(
                icon: Icons.auto_awesome,
                label: 'Magic',
                onTap: null,
                soon: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_captureMode) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Bud Press Studio'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: _buildCapture(),
      );
    }
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.storyMode ? 'Create story' : 'Bud Press Studio'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          if (!widget.storyMode)
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: () => _showAddLayerSheet(),
              tooltip: 'Add layer',
            ),
          const SizedBox(width: 6),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: BuddyColors.green,
              foregroundColor: Theme.of(context).colorScheme.surface,
            ),
            onPressed: _done,
            child: Text(widget.storyMode ? 'Share' : 'Done'),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              if (!_fullscreenPreview && !widget.storyMode) ...[
                const SizedBox(height: 8),
                Text(
                  '${_layers.length} layer${_layers.length == 1 ? '' : 's'}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                _buildLayerStrip(),
                const SizedBox(height: 8),
              ],
              if (!_fullscreenPreview &&
                  (_tab == 'timeline' || _tab == 'trim')) ...[
                _buildTimelineTopBar(),
                const SizedBox(height: 4),
              ],
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    // Editing tabs get a wider preview (and no rail over it).
                    constraints: BoxConstraints(
                      maxWidth: (_tab == 'timeline' || _tab == 'trim')
                          ? 560
                          : 420,
                    ),
                    child: Column(
                      children: [
                        // Flex so the preview shrinks to the height left by
                        // the editing chrome instead of overflowing small
                        // screens (it centres within the flexible space).
                        Flexible(child: Center(child: _buildPreview())),
                        if (_durationMs > 0)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Slider(
                              min: 0,
                              max: _durationMs.toDouble(),
                              value: _previewPositionMs
                                  .clamp(0.0, _durationMs.toDouble())
                                  .toDouble(),
                              onChanged: (double v) => setState(
                                () => _previewPositionMs = v.round(),
                              ),
                            ),
                          ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${_fmtMs(_previewPositionMs)} / ${_fmtMs(_durationMs)}',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(width: 12),
                            IconButton(
                              icon: Icon(
                                _loopPreview ? Icons.loop : Icons.repeat,
                              ),
                              onPressed: () =>
                                  setState(() => _loopPreview = !_loopPreview),
                              tooltip: 'Loop preview',
                            ),
                            if (_player != null)
                              IconButton(
                                icon: Icon(
                                  _isPlaying ? Icons.pause : Icons.play_arrow,
                                ),
                                onPressed: () async {
                                  if (_isPlaying) {
                                    await _player!.pause();
                                    setState(() => _isPlaying = false);
                                  } else {
                                    await _player!.seek(
                                      Duration(
                                        milliseconds: _active.trimStartMs,
                                      ),
                                    );
                                    await _player!.play();
                                    setState(() => _isPlaying = true);
                                  }
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!_fullscreenPreview)
                Container(
                  padding: const EdgeInsets.all(12),
                  color: cs.surface,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Bottom split CTA: Your Story toggle pill + Next (Done flow).
                      Row(
                        children: [
                          if (!widget.storyMode)
                            GestureDetector(
                              onTap: () =>
                                  setState(() => _yourStory = !_yourStory),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: _yourStory
                                      ? BuddyColors.green
                                      : cs.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: _yourStory
                                        ? BuddyColors.green
                                        : cs.outlineVariant,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.auto_stories_outlined,
                                      size: 15,
                                      color: _yourStory
                                          ? cs.onPrimary
                                          : cs.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Your Story',
                                      style: TextStyle(
                                        color: _yourStory
                                            ? cs.onPrimary
                                            : cs.onSurfaceVariant,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const Spacer(),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: BuddyColors.green,
                              foregroundColor: cs.onPrimary,
                            ),
                            onPressed: _done,
                            child: Text(
                              widget.storyMode ? 'Share story' : 'Next',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: _tabs().map((t) => _tabChip(t)).toList(),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: _tab == 'timeline' ? 360 : 220,
                        child: _buildPanel(),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          // Preview-mode right rail (labelled, collapsible). Hidden while
          // editing (timeline/trim) so the preview gets the full width.
          if (!_fullscreenPreview && _tab != 'timeline' && _tab != 'trim')
            Positioned(right: 8, top: 130, child: _buildStudioRail()),
        ],
      ),
    );
  }

  void _showAddLayerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Add layer',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 12),
              ...[
                ('photo', Icons.add_a_photo, 'Photo'),
                ('video', Icons.videocam, 'Video'),
                ('audio', Icons.audiotrack, 'Audio'),
                ('text', Icons.text_fields, 'Styled text'),
              ].map((entry) {
                return ListTile(
                  leading: Icon(
                    entry.$2,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  title: Text(
                    entry.$3,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    _addLayer(entry.$1);
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  // ── editor panels ─────────────────────────────────────────────────────
}

// ─── Panels (compact) ──────────────────────────────────────────────────

/// Public alias so widget tests can pump the trimmer directly.
typedef StudioTrimPanel = _TrimPanel;

/// Filmstrip trimmer: a row of thumbnails (captured via a throwaway
/// media_kit player, placeholders when unavailable) with drag handles at
/// both edges of the selected range. Dragging updates locally and seeks
/// the preview (throttled); the range commits through [onChange] (and
/// [onChangeEnd]) when the drag ends or a frame-step button is tapped.
class _TrimPanel extends StatefulWidget {
  final int durationMs, trimStartMs, trimEndMs, maxTrimMs;
  final ValueChanged<({int start, int end})> onChange;
  final ValueChanged<({int start, int end})>? onChangeEnd;
  final ValueChanged<int>? onPreviewSeek;
  final String? mediaPath;
  final VoidCallback? onDone;
  const _TrimPanel({
    required this.durationMs,
    required this.trimStartMs,
    required this.trimEndMs,
    required this.maxTrimMs,
    required this.onChange,
    this.onChangeEnd,
    this.onPreviewSeek,
    this.mediaPath,
    this.onDone,
  });

  @override
  State<_TrimPanel> createState() => _TrimPanelState();
}

class _TrimPanelState extends State<_TrimPanel> {
  static const int _thumbCount = 12;
  static const int _frameMs = 42; // one frame at 24fps: 1000 / 24 ≈ 42ms

  final GlobalKey _stripKey = GlobalKey();
  final Map<String, List<Uint8List?>> _thumbCache = {};
  List<Uint8List?> _thumbs = const [];
  String? _thumbKey;
  bool _thumbLoading = false;

  int _startMs = 0;
  int _endMs = 0;
  bool _dragging = false;
  String? _activeHandle;
  int? _lastSeekMs;

  @override
  void initState() {
    super.initState();
    _syncFromWidget();
    _maybeLoadThumbs();
  }

  @override
  void didUpdateWidget(covariant _TrimPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dragging &&
        (oldWidget.trimStartMs != widget.trimStartMs ||
            oldWidget.trimEndMs != widget.trimEndMs ||
            oldWidget.durationMs != widget.durationMs)) {
      _syncFromWidget();
    }
    _maybeLoadThumbs();
  }

  void _syncFromWidget() {
    final end = widget.trimEndMs > widget.trimStartMs
        ? widget.trimEndMs
        : widget.durationMs;
    final range = _clampRange(widget.trimStartMs, end);
    _startMs = range.start;
    _endMs = range.end;
  }

  ({int start, int end}) _clampRange(int s, int e, {bool adjustStart = false}) {
    final dur = widget.durationMs;
    if (dur <= 0) {
      return (start: s.clamp(0, 1 << 30), end: e.clamp(0, 1 << 30));
    }
    s = s.clamp(0, dur);
    e = e.clamp(0, dur);
    if (e - s < _frameMs) {
      if (adjustStart) {
        s = (e - _frameMs).clamp(0, dur);
      } else {
        e = (s + _frameMs).clamp(0, dur);
      }
      if (e - s < _frameMs) {
        if (adjustStart) {
          e = (s + _frameMs).clamp(0, dur);
        } else {
          s = (e - _frameMs).clamp(0, dur);
        }
      }
    }
    if (widget.maxTrimMs > 0 && e - s > widget.maxTrimMs) {
      if (adjustStart) {
        s = e - widget.maxTrimMs;
      } else {
        e = s + widget.maxTrimMs;
      }
    }
    return (start: s, end: e);
  }

  String? get _cacheKey {
    final path = widget.mediaPath;
    if (path == null || path.isEmpty || widget.durationMs <= 0) return null;
    return '$path|${widget.durationMs}';
  }

  void _maybeLoadThumbs() {
    final key = _cacheKey;
    if (key == null) {
      _thumbKey = null;
      _thumbs = const [];
      return;
    }
    if (_thumbKey == key) return;
    final cached = _thumbCache[key];
    _thumbKey = key;
    if (cached != null) {
      _thumbs = cached;
      return;
    }
    _thumbs = List<Uint8List?>.filled(_thumbCount, null);
    _loadThumbs(key, widget.mediaPath!, widget.durationMs);
  }

  Future<void> _loadThumbs(String key, String path, int durationMs) async {
    if (_thumbLoading) return;
    _thumbLoading = true;
    Player? player;
    try {
      if (!File(path).existsSync()) return;
      player = Player();
      await player
          .open(Media(path), play: false)
          .timeout(const Duration(seconds: 5));
      final frames = <Uint8List?>[];
      for (var i = 0; i < _thumbCount; i++) {
        if (!mounted) return;
        final at = ((i + 0.5) * durationMs / _thumbCount).round().clamp(
          0,
          durationMs,
        );
        await player
            .seek(Duration(milliseconds: at))
            .timeout(const Duration(seconds: 5));
        await Future<void>.delayed(const Duration(milliseconds: 120));
        frames.add(
          await player
              .screenshot(format: 'image/jpeg')
              .timeout(const Duration(seconds: 5)),
        );
      }
      _thumbCache[key] = frames;
      if (mounted && _thumbKey == key) setState(() => _thumbs = frames);
    } catch (_) {
      // Failures leave placeholder tiles with timecode labels.
    } finally {
      _thumbLoading = false;
      try {
        await player?.dispose();
      } catch (_) {}
    }
  }

  void _seekThrottled(int ms) {
    final seek = widget.onPreviewSeek;
    if (seek == null) return;
    if (_lastSeekMs != null && (ms - _lastSeekMs!).abs() < 250) return;
    _lastSeekMs = ms;
    seek(ms);
  }

  void _seekNow(int ms) {
    _lastSeekMs = ms;
    widget.onPreviewSeek?.call(ms);
  }

  void _commit() {
    final range = (start: _startMs, end: _endMs);
    widget.onChange(range);
    widget.onChangeEnd?.call(range);
    _seekNow(range.start);
  }

  void _setRange(int s, int e, {bool adjustStart = false, String? handle}) {
    final range = _clampRange(s, e, adjustStart: adjustStart);
    setState(() {
      _startMs = range.start;
      _endMs = range.end;
    });
    _seekThrottled(handle == 'end' ? range.end : range.start);
  }

  void _stepFrame(bool isStart, int direction) {
    final range = _clampRange(
      isStart ? _startMs + direction * _frameMs : _startMs,
      isStart ? _endMs : _endMs + direction * _frameMs,
      adjustStart: isStart,
    );
    setState(() {
      _startMs = range.start;
      _endMs = range.end;
    });
    widget.onChange(range);
    widget.onChangeEnd?.call(range);
    _seekNow(isStart ? range.start : range.end);
  }

  RenderBox? get _stripBox =>
      _stripKey.currentContext?.findRenderObject() as RenderBox?;

  int _msAt(Offset global) {
    final box = _stripBox;
    if (box == null || widget.durationMs <= 0) return _startMs;
    final local = box.globalToLocal(global).dx.clamp(0.0, box.size.width);
    return (local / box.size.width * widget.durationMs).round();
  }

  String? _handleNear(Offset global) {
    final box = _stripBox;
    if (box == null || widget.durationMs <= 0) return null;
    final local = box.globalToLocal(global).dx;
    final startX = _startMs / widget.durationMs * box.size.width;
    final endX = _endMs / widget.durationMs * box.size.width;
    final startDist = (local - startX).abs();
    final endDist = (local - endX).abs();
    if (startDist > 28 && endDist > 28) return null;
    return startDist <= endDist ? 'start' : 'end';
  }

  void _endDrag() {
    final handle = _activeHandle;
    _dragging = false;
    _activeHandle = null;
    if (handle != null) _commit();
  }

  Widget _header(ColorScheme cs) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Trim video',
            style: TextStyle(
              color: cs.onSurface,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
        ),
        if (widget.onDone != null)
          TextButton(onPressed: widget.onDone, child: const Text('Done')),
      ],
    );
  }

  Widget _thumbTile(int i, ColorScheme cs) {
    final bytes = i < _thumbs.length ? _thumbs[i] : null;
    final at = widget.durationMs > 0
        ? (widget.durationMs * i / _thumbCount).round()
        : 0;
    return Container(
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(
            color: Colors.black.withValues(alpha: 0.25),
            width: i == _thumbCount - 1 ? 0 : 1,
          ),
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (bytes != null)
            Image.memory(bytes, fit: BoxFit.cover)
          else
            Container(
              color: cs.surfaceContainerHighest,
              child: Icon(
                Icons.movie_outlined,
                size: 16,
                color: cs.onSurfaceVariant,
              ),
            ),
          Positioned(
            left: 2,
            right: 2,
            bottom: 2,
            child: Text(
              _fmtMs(at),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 8,
                color: Colors.white,
                shadows: [Shadow(color: Colors.black, blurRadius: 3)],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _handleView(String key, ColorScheme cs) {
    return Container(
      key: ValueKey(key),
      width: 20,
      decoration: BoxDecoration(
        color: BuddyColors.green,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: cs.surface, width: 1.5),
      ),
      child: Icon(Icons.drag_handle, size: 14, color: cs.onPrimary),
    );
  }

  Widget _frameButton(String key, String label, VoidCallback onPressed) {
    return TextButton(
      key: ValueKey(key),
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        minimumSize: const Size(36, 32),
      ),
      child: Text(label),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (widget.durationMs <= 0) {
      final start = _startMs.clamp(0, 1000).toDouble();
      final end = _endMs.clamp(0, 1000).toDouble();
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(cs),
          const SizedBox(height: 8),
          RangeSlider(
            min: 0,
            max: 1000,
            values: RangeValues(start, end >= start ? end : start),
            onChanged: null,
            activeColor: BuddyColors.green,
          ),
          Text(
            'Waiting for video duration…',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(cs),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final left = _startMs / widget.durationMs * w;
            final right = _endMs / widget.durationMs * w;
            final rangeWidth = (right - left).clamp(8.0, w);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _seekNow(_msAt(d.globalPosition)),
              onHorizontalDragStart: (d) {
                _dragging = true;
                _activeHandle = _handleNear(d.globalPosition);
                _lastSeekMs = null;
              },
              onHorizontalDragUpdate: (d) {
                final handle = _activeHandle;
                if (handle == null) return;
                final ms = _msAt(d.globalPosition);
                if (handle == 'start') {
                  _setRange(ms, _endMs, adjustStart: true, handle: handle);
                } else {
                  _setRange(_startMs, ms, handle: handle);
                }
              },
              onHorizontalDragEnd: (_) => _endDrag(),
              onHorizontalDragCancel: _endDrag,
              child: Container(
                key: _stripKey,
                height: 64,
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: cs.outlineVariant),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Row(
                        children: [
                          for (var i = 0; i < _thumbCount; i++)
                            Expanded(child: _thumbTile(i, cs)),
                        ],
                      ),
                    ),
                    if (left > 0)
                      Positioned(
                        left: 0,
                        width: left,
                        top: 0,
                        bottom: 0,
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.55),
                        ),
                      ),
                    if (right < w)
                      Positioned(
                        left: right,
                        width: w - right,
                        top: 0,
                        bottom: 0,
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.55),
                        ),
                      ),
                    Positioned(
                      left: left,
                      width: rangeWidth,
                      top: 0,
                      bottom: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: BuddyColors.green,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    Positioned(
                      left: (left - 10).clamp(0.0, w - 20),
                      top: 0,
                      bottom: 0,
                      child: _handleView('trim_start_handle', cs),
                    ),
                    Positioned(
                      left: (right - 10).clamp(0.0, w - 20),
                      top: 0,
                      bottom: 0,
                      child: _handleView('trim_end_handle', cs),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(
              'Start ${_fmtMs(_startMs)}',
              style: TextStyle(color: cs.onSurface, fontSize: 12),
            ),
            Text(
              'End ${_fmtMs(_endMs)}',
              style: TextStyle(color: cs.onSurface, fontSize: 12),
            ),
            Text(
              'Duration ${_fmtMs(_endMs - _startMs)}',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Start',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
            ),
            _frameButton(
              'trim_start_minus_frame',
              '-1f',
              () => _stepFrame(true, -1),
            ),
            _frameButton(
              'trim_start_plus_frame',
              '+1f',
              () => _stepFrame(true, 1),
            ),
            const SizedBox(width: 8),
            Text(
              'End',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
            ),
            _frameButton(
              'trim_end_minus_frame',
              '-1f',
              () => _stepFrame(false, -1),
            ),
            _frameButton(
              'trim_end_plus_frame',
              '+1f',
              () => _stepFrame(false, 1),
            ),
          ],
        ),
      ],
    );
  }
}

class _CropPanel extends StatelessWidget {
  final ValueChanged<String> onAspect;
  const _CropPanel({required this.onAspect});
  @override
  Widget build(BuildContext context) {
    final aspects = ['9:16', '1:1', '4:5', '16:9'];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Aspect ratio',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: aspects
              .map(
                (a) => ChoiceChip(
                  label: Text(a),
                  selected: false,
                  onSelected: (_) => onAspect(a),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _FilterPanel extends StatelessWidget {
  final ValueChanged<({String filter, int strength})> onFilter;
  const _FilterPanel({required this.onFilter});
  final _filters = const ['none', 'vivid', 'muted', 'warm', 'cool', 'dramatic'];
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Filter',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: _filters
              .map(
                (f) => ChoiceChip(
                  label: Text(f[0].toUpperCase() + f.substring(1)),
                  selected: false,
                  onSelected: (_) => onFilter((filter: f, strength: 100)),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _SoundPanel extends ConsumerWidget {
  final String? selectedSoundId;
  final double volume;
  final ValueChanged<({Sound? sound, double volume})> onSelect;
  final ValueChanged<double> onVolume;
  const _SoundPanel({
    required this.selectedSoundId,
    required this.volume,
    required this.onSelect,
    required this.onVolume,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(soundsProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Sound',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        if (state.isLoading)
          const CircularProgressIndicator()
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                leading: const Icon(Icons.volume_off_outlined),
                title: const Text('Original only'),
                trailing: selectedSoundId == null
                    ? const Icon(Icons.check, color: BuddyColors.green)
                    : null,
                onTap: () => onSelect((sound: null, volume: volume)),
              ),
              const Divider(height: 1),
              ...state.items.map(
                (s) => ListTile(
                  leading: const Icon(
                    Icons.play_circle_outline,
                    color: BuddyColors.green,
                  ),
                  title: Text(s.name, style: const TextStyle(fontSize: 13)),
                  subtitle: Text(
                    '${s.artist} · ${s.usageCount} uses',
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: selectedSoundId == s.id
                      ? const Icon(Icons.check_circle, color: BuddyColors.green)
                      : const Icon(
                          Icons.add_circle_outline,
                          color: BuddyColors.green,
                        ),
                  onTap: () => onSelect((sound: s, volume: volume)),
                ),
              ),
              const SizedBox(height: 12),
              Slider(
                value: volume,
                min: 0,
                max: 100,
                divisions: 100,
                label: '${volume.round()}',
                onChanged: (double v) => onVolume(v),
                activeColor: BuddyColors.green,
              ),
            ],
          ),
      ],
    );
  }
}

class _CaptionsPanel extends StatelessWidget {
  final List<Map<String, dynamic>> captions;
  final int durationMs;
  final int positionMs;
  final ValueChanged<List<Map<String, dynamic>>> onChange;
  final VoidCallback onAddLine;
  final ValueChanged<int> onRemove;
  const _CaptionsPanel({
    required this.captions,
    required this.durationMs,
    required this.positionMs,
    required this.onChange,
    required this.onAddLine,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Captions',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.add, size: 16, color: BuddyColors.green),
              onPressed: onAddLine,
              tooltip: 'Add line',
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (captions.isEmpty)
          Text(
            'Generate or add captions — they publish with the video.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          )
        else
          ...List.generate(captions.length, (i) {
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Caption',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                      ),
                      onChanged: (v) => onChange([
                        for (var j = 0; j < captions.length; j++)
                          j == i ? {...captions[j], 'text': v} : captions[j],
                      ]),
                    ),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 56,
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'start',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (v) {
                        final n = int.tryParse(v);
                        if (n == null) return;
                        onChange([
                          for (var j = 0; j < captions.length; j++)
                            j == i
                                ? {...captions[j], 'start_ms': n}
                                : captions[j],
                        ]);
                      },
                    ),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 56,
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'end',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (v) {
                        final n = int.tryParse(v);
                        if (n == null) return;
                        onChange([
                          for (var j = 0; j < captions.length; j++)
                            j == i
                                ? {...captions[j], 'end_ms': n}
                                : captions[j],
                        ]);
                      },
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => onRemove(i),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class _OverlaysPanel extends StatelessWidget {
  final Map<String, dynamic> meta;
  final ValueChanged<Map<String, dynamic>> onChange;
  const _OverlaysPanel({required this.meta, required this.onChange});

  void _addOverlay(BuildContext context) {
    var kind = 'text';
    var content = '';
    var position = 'bottom';
    var size = 1.0;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add overlay'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButton<String>(
              value: kind,
              items: ['text', 'emoji']
                  .map(
                    (e) => DropdownMenuItem(
                      value: e,
                      child: Text(
                        e == 'text' ? 'Text overlay' : 'Emoji/sticker',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => kind = v!,
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(hintText: 'Text / emoji'),
              onChanged: (v) => content = v,
            ),
            const SizedBox(height: 8),
            DropdownButton<String>(
              value: position,
              items: [
                'bottom',
                'center',
                'top',
              ].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
              onChanged: (v) => position = v!,
            ),
            const SizedBox(height: 8),
            DropdownButton<double>(
              value: size,
              items: [0.8, 1.0, 1.3, 1.6]
                  .map(
                    (e) =>
                        DropdownMenuItem(value: e, child: Text(e.toString())),
                  )
                  .toList(),
              onChanged: (v) => size = v!,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: content.trim().isEmpty
                ? null
                : () {
                    final y = {
                      'bottom': 80,
                      'center': 50,
                      'top': 20,
                    }[position]!;
                    final overlay = {
                      'text': content.trim(),
                      'start_ms': 0,
                      'end_ms': 60000,
                      'x': 50,
                      'y': y,
                      'size': size,
                      'color': '#FFFFFF',
                      'effect': 'shadow',
                      'bg': 'block',
                      'font': 'classic',
                    };
                    final overlays = List<Map<String, dynamic>>.from(
                      (meta['text_overlays'] as List?)
                              ?.cast<Map<String, dynamic>>() ??
                          <Map<String, dynamic>>[],
                    );
                    overlays.add(overlay);
                    onChange({...meta, 'text_overlays': overlays});
                    Navigator.of(context).pop();
                  },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final overlays = List<Map<String, dynamic>>.from(
      (meta['text_overlays'] as List?)?.cast<Map<String, dynamic>>() ??
          <Map<String, dynamic>>[],
    );
    final stickers = List<Map<String, dynamic>>.from(
      (meta['stickers'] as List?)?.cast<Map<String, dynamic>>() ??
          <Map<String, dynamic>>[],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Overlays',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.add, size: 16, color: BuddyColors.green),
              onPressed: () => _addOverlay(context),
              tooltip: 'Add overlay',
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (overlays.isEmpty && stickers.isEmpty)
          Text(
            'Add text overlays or stickers — they render relative to the video frame.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          )
        else ...[
          for (final o in overlays)
            ListTile(
              title: Text(
                (o['text'] as String?) ?? '',
                style: const TextStyle(fontSize: 13),
              ),
              subtitle: Text(
                'size=${o['size']} · ${o['placement'] ?? 'bottom'}',
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.close, size: 16),
                onPressed: () {
                  overlays.remove(o);
                  onChange({...meta, 'text_overlays': overlays});
                },
              ),
            ),
          for (final s in stickers)
            ListTile(
              title: Text(
                (s['content'] as String?) ?? '',
                style: const TextStyle(fontSize: 13),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.close, size: 16),
                onPressed: () {
                  stickers.remove(s);
                  onChange({...meta, 'stickers': stickers});
                },
              ),
            ),
        ],
      ],
    );
  }
}

class _TextStylePanel extends StatelessWidget {
  final Map<String, dynamic> style;
  final ValueChanged<Map<String, dynamic>> onChange;
  const _TextStylePanel({required this.style, required this.onChange});

  @override
  Widget build(BuildContext context) {
    var bg = style['background'] as String? ?? 'none';
    var font = style['font'] as String? ?? 'classic';
    var color = style['color'] as String? ?? '#FFFFFF';
    var effect = style['effect'] as String? ?? 'none';
    var size = ((style['size'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 2.0);
    var alignment = style['alignment'] as String? ?? 'center';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Text style',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButton<String>(
          value: bg,
          isExpanded: true,
          items: [
            'none',
            'gradient:sunrise',
            'gradient:midnight',
            'solid:black',
            'solid:white',
          ].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
          onChanged: (v) => onChange({...style, 'background': v}),
        ),
        const SizedBox(height: 6),
        DropdownButton<String>(
          value: font,
          isExpanded: true,
          items: [
            'classic',
            'serif',
            'bangers',
            'marker',
            'soft',
            'typewriter',
          ].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
          onChanged: (v) => onChange({...style, 'font': v}),
        ),
        const SizedBox(height: 6),
        DropdownButton<String>(
          value: color,
          isExpanded: true,
          items: [
            '#FFFFFF',
            '#FFD400',
            '#FF3CA7',
            '#00FF9D',
            '#38E1FF',
            '#111111',
          ].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
          onChanged: (v) => onChange({...style, 'color': v}),
        ),
        const SizedBox(height: 6),
        DropdownButton<String>(
          value: effect,
          isExpanded: true,
          items: [
            'none',
            'pop',
            'glow',
            'neon',
            'bubble',
            'shadow',
            'outline',
          ].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
          onChanged: (v) => onChange({...style, 'effect': v}),
        ),
        const SizedBox(height: 6),
        Slider(
          value: size,
          min: 0.5,
          max: 2.0,
          divisions: 30,
          label: '${(size * 100).round()}%',
          onChanged: (double v) => onChange({...style, 'size': v}),
        ),
        const SizedBox(height: 6),
        DropdownButton<String>(
          value: alignment,
          isExpanded: true,
          items: [
            'center',
            'start',
            'end',
          ].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
          onChanged: (v) => onChange({...style, 'alignment': v}),
        ),
        const SizedBox(height: 10),
        Text(
          'Preview',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 4),
        _TextPreview(text: 'Hello world', style: {...style, 'size': size}),
      ],
    );
  }
}

class _CoverPanel extends StatelessWidget {
  final int durationMs;
  final double offsetSec;
  final ValueChanged<double> onChange;
  const _CoverPanel({
    required this.durationMs,
    required this.offsetSec,
    required this.onChange,
  });
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Cover frame',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        Slider(
          min: 0,
          max: durationMs > 0 ? durationMs.toDouble() : 100,
          value: offsetSec.clamp(
            0.0,
            durationMs > 0 ? durationMs.toDouble() : 100,
          ),
          onChanged: onChange,
          activeColor: BuddyColors.green,
        ),
        Text(
          'Cover at ${_CoverPanelFmt.fmt(offsetSec.round())} / ${_CoverPanelFmt.fmt(durationMs)}',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Sent with the post as the cover hint (Cloudinary ``so_N``).',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

class _CoverPanelFmt {
  static String fmt(int ms) {
    final total = (ms / 1000).round();
    return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
  }
}

class _AudiencePanel extends StatelessWidget {
  final String visibility;
  final bool commentsEnabled;
  final ValueChanged<({String visibility, bool commentsEnabled})> onChange;
  const _AudiencePanel({
    required this.visibility,
    required this.commentsEnabled,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Audience',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        ...['public', 'buddies', 'gym_members', 'private'].map(
          (v) => RadioListTile<String>(
            value: v,
            // ignore: deprecated_member_use
            groupValue: visibility,
            title: Text(_label(v)),
            // ignore: deprecated_member_use
            onChanged: (nv) => onChange((
              visibility: nv ?? visibility,
              commentsEnabled: commentsEnabled,
            )),
          ),
        ),
        const Divider(height: 1),
        SwitchListTile(
          title: const Text('Allow comments'),
          value: commentsEnabled,
          onChanged: (v) =>
              onChange((visibility: visibility, commentsEnabled: v)),
        ),
      ],
    );
  }

  String _label(String k) => switch (k) {
    'public' => 'Public — anyone on BuddyUp Fit',
    'buddies' => 'Buddies — your buddies only',
    'gym_members' => 'Gym members — your gyms',
    _ => 'Private — only you',
  };
}

class _Tab {
  final String key;
  final IconData icon;
  final String label;
  _Tab(this.key, this.icon, this.label);
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel();
  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      'Pick a tool to edit this layer.',
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

// ─── Preview widgets ───────────────────────────────────────────────────

class _TextPreview extends StatelessWidget {
  final String text;
  final Map<String, dynamic> style;
  const _TextPreview({required this.text, required this.style});

  @override
  Widget build(BuildContext context) {
    final size = ((style['size'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 2.0);
    final color = _parseColor(style['color'] as String?, Colors.white);
    final bg = style['background'] as String? ?? 'none';
    final alignment = style['alignment'] as String? ?? 'center';
    return Container(
      alignment: alignment == 'start'
          ? Alignment.centerLeft
          : alignment == 'end'
          ? Alignment.centerRight
          : Alignment.center,
      padding: const EdgeInsets.all(24),
      color: _parseBgColor(bg),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: color,
          fontSize: 20 * size,
          fontWeight: FontWeight.bold,
          shadows: const [
            Shadow(
              color: Color(0x8C000000),
              offset: Offset(0, 2),
              blurRadius: 4,
            ),
          ],
        ),
      ),
    );
  }
}

class _AudioPreview extends StatelessWidget {
  final String title;
  final int durationMs;
  final int positionMs;
  final ValueChanged<int> onSeek;
  const _AudioPreview({
    required this.title,
    required this.durationMs,
    required this.positionMs,
    required this.onSeek,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      color: Theme.of(
        context,
      ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.audiotrack,
            size: 48,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Slider(
            min: 0,
            max: durationMs > 0 ? durationMs.toDouble() : 100,
            value: positionMs
                .clamp(0.0, durationMs > 0 ? durationMs.toDouble() : 100)
                .toDouble(),
            onChanged: (double v) => onSeek(v.round()),
            activeColor: BuddyColors.green,
          ),
          Text(
            '${_fmtMs(positionMs)} / ${_fmtMs(durationMs)}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
