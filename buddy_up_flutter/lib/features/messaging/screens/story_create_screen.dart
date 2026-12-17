import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/upload/cloudinary_uploader.dart';
import '../../../shared/widgets/toast.dart';
import '../../feed/models/composer_media.dart';
import '../../feed/providers/feed_provider.dart';
import '../../feed/screens/bud_press_studio_screen.dart';
import '../providers/inbox_providers.dart';

/// Post a story (an Instagram-style fullscreen moment) from the device.
///
/// Flow: pick/capture → Bud Press studio in story mode (filter, adjust,
/// crop 9:16, text/sticker overlays, sound, trim) → publish as a
/// ``moment``. No drawing tool (by product decision). Stories are never
/// feed posts: the payload goes through ``media[]`` with
/// ``post_type=moment``, and the backend excludes moments from every feed.
class StoryCreateScreen extends ConsumerStatefulWidget {
  const StoryCreateScreen({super.key});

  @override
  ConsumerState<StoryCreateScreen> createState() => _StoryCreateScreenState();
}

class _StoryCreateScreenState extends ConsumerState<StoryCreateScreen> {
  final ImagePicker _picker = ImagePicker();
  ComposerMedia? _layer;
  bool _busy = false;
  String? _error;
  String _visibility = 'public';

  static const _visibilityOptions = <String, String>{
    'public': 'Everyone',
    'buddies': 'Buddies only',
    'gym_members': 'Gym members',
    'private': 'Only me',
  };

  String get _typeLabel => switch (_layer?.type) {
    'video' => 'Video',
    'image' => 'Photo',
    _ => 'Media',
  };

  Future<void> _pickAndEdit(ImageSource source) async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final picked = source == ImageSource.camera
          ? await _picker.pickImage(
              source: ImageSource.camera,
              maxWidth: 1440,
              maxHeight: 1440,
              imageQuality: 82,
            )
          : await _picker.pickMedia();
      if (picked == null || !mounted) return;
      final isVideo =
          picked.mimeType?.startsWith('video/') == true ||
          picked.path.toLowerCase().endsWith('.mp4') ||
          picked.path.toLowerCase().endsWith('.mov');
      final item = ComposerMedia(
        path: picked.path,
        name: picked.name,
        type: isVideo ? 'video' : 'image',
        studioItemId: const Uuid().v4(),
        editMeta: const {
          'aspect': '9:16',
          'capture_aspect': '9:16',
          'your_story': true,
        },
      );
      if (!mounted) return;
      final result = await Navigator.of(context).push<BudPressStudioResult>(
        MaterialPageRoute(
          builder: (_) => BudPressStudioScreen(
            initialLayers: [item],
            initialVisibility: _visibility,
            storyMode: true,
          ),
        ),
      );
      if (!mounted) return;
      if (result != null && result.layers.isNotEmpty) {
        setState(() {
          _layer = result.layers.first;
          _visibility = result.visibility;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not capture that media.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Uploads the edited layer and returns its media-JSON entry, mirroring
  /// the post composer's contract (Cloudinary direct, messaging-upload
  /// fallback so metadata-only edits still publish).
  Future<Map<String, dynamic>> _mediaEntry(ComposerMedia layer) async {
    final meta = <String, dynamic>{
      ...(layer.editMeta ?? const <String, dynamic>{}),
      'your_story': true,
    };
    String? url;
    int? width;
    int? height;
    int? durationMs;
    try {
      final uploader = CloudinaryUploader(ref.read(apiClientProvider).dio);
      final sign = await uploader.sign(
        resourceType: layer.type == 'video' ? 'video' : 'image',
        filename: layer.name,
      );
      if (sign != null) {
        final res = await uploader.upload(file: File(layer.path), sign: sign);
        url = res.url;
        width = res.width;
        height = res.height;
        durationMs = res.durationMs;
      }
    } catch (_) {
      url = null;
    }
    if (url == null || url.isEmpty) {
      final dio = ref.read(apiClientProvider).dio;
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(layer.path, filename: layer.name),
      });
      final upload = await dio.post('/messaging/upload/', data: formData);
      final data = upload.data is Map ? upload.data['data'] : null;
      url = (data is Map ? data['url'] : null)?.toString();
      if (url == null || url.isEmpty) {
        throw StateError('Upload returned no url');
      }
    }
    return <String, dynamic>{
      'url': url,
      'media_type': layer.type == 'video' ? 'video' : 'image',
      'width': ?width,
      'height': ?height,
      'duration_ms': ?durationMs,
      if (layer.trimStartMs > 0) 'trim_start_ms': layer.trimStartMs,
      if (layer.trimEndMs > 0) 'trim_end_ms': layer.trimEndMs,
      'sound_id': layer.soundId,
      'sound_volume': layer.soundVolume,
      if (layer.coverOffsetSec != null)
        'cover_offset_sec': layer.coverOffsetSec,
      'edit_meta': meta,
      if (layer.type == 'video' && layer.captions.isNotEmpty)
        'captions': layer.captions,
    };
  }

  Future<void> _postStory() async {
    final layer = _layer;
    if (layer == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final entry = await _mediaEntry(layer);
      final feedRepo = ref.read(feedRepositoryProvider);
      await feedRepo.createPost({
        'post_type': 'moment',
        'body': '',
        'visibility': _visibility,
        'media': jsonEncode([entry]),
        'comments_disabled': 'false',
      });
      ref.read(storiesProvider.notifier).load();
      if (!mounted) return;
      showToast(context, 'Story posted!', type: ToastType.success);
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/messages');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not post your story. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showVisibilityPicker() {
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: cs.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Who can see this story?',
                style: TextStyle(
                  color: cs.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            for (final entry in _visibilityOptions.entries)
              ListTile(
                leading: Icon(
                  entry.key == 'private'
                      ? Icons.lock_outline
                      : Icons.visibility_outlined,
                  color: BuddyColors.green,
                ),
                title: Text(entry.value, style: TextStyle(color: cs.onSurface)),
                trailing: _visibility == entry.key
                    ? const Icon(Icons.check, color: BuddyColors.green)
                    : null,
                onTap: () {
                  setState(() => _visibility = entry.key);
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final layer = _layer;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        title: const Text('Create story'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (layer != null)
            Center(
              child: AspectRatio(
                aspectRatio: 9 / 16,
                child: layer.type == 'video'
                    ? _VideoPreview(path: layer.path)
                    : Image.file(
                        File(layer.path),
                        fit: BoxFit.contain,
                        width: double.infinity,
                        height: double.infinity,
                      ),
              ),
            )
          else
            _EmptyState(
              busy: _busy,
              onPickCamera: () => _pickAndEdit(ImageSource.camera),
              onPickGallery: () => _pickAndEdit(ImageSource.gallery),
            ),
          if (_error != null)
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12, left: 24, right: 24),
                  child: Material(
                    color: Colors.red.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (layer != null)
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.visibility_outlined,
                            color: Colors.white70,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'Who can see this story',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: _busy ? null : _showVisibilityPicker,
                            child: Text(
                              _visibilityOptions[_visibility] ?? 'Everyone',
                              style: const TextStyle(
                                color: BuddyColors.green,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            '$_typeLabel ready · ',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _pickAndEdit(ImageSource.gallery),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text(
                              'Edit again',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          const Spacer(),
                          FilledButton.icon(
                            key: const ValueKey('story-publish'),
                            onPressed: _busy ? null : _postStory,
                            style: FilledButton.styleFrom(
                              backgroundColor: BuddyColors.green,
                              foregroundColor: cs.onPrimary,
                            ),
                            icon: _busy
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: cs.onPrimary,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded, size: 18),
                            label: Text(_busy ? 'Posting…' : 'Post story'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onPickCamera;
  final VoidCallback onPickGallery;
  final bool busy;
  const _EmptyState({
    required this.onPickCamera,
    required this.onPickGallery,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.camera_alt_outlined,
            size: 64,
            color: cs.onSurfaceVariant.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            'Share a moment',
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Your story disappears after 24 hours. Edit it first — filters, crop, overlays and sound included.',
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 28),
          ElevatedButton.icon(
            onPressed: busy ? null : onPickCamera,
            icon: const Icon(Icons.camera_alt),
            label: const Text('Take photo / video'),
            style: ElevatedButton.styleFrom(
              backgroundColor: BuddyColors.green,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              minimumSize: const Size(0, 48),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: busy ? null : onPickGallery,
            icon: const Icon(Icons.photo_library),
            label: const Text('Pick from gallery'),
            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 48)),
          ),
        ],
      ),
    );
  }
}

class _VideoPreview extends StatelessWidget {
  final String path;
  const _VideoPreview({required this.path});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(color: Colors.black),
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.play_circle_outline,
                size: 64,
                color: Colors.white54,
              ),
              const SizedBox(height: 12),
              Text(
                path.split('/').last,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
