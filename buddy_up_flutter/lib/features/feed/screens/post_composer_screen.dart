import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart' as dio;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:uuid/uuid.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../../core/analytics/analytics_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/upload/cloudinary_uploader.dart';
import '../../../core/utils/constants.dart';
import '../../../shared/widgets/emoji_picker_sheet.dart';
import '../../../data/models/post.dart';
import '../../../data/models/gym.dart';
import '../../../features/analytics/providers/analytics_provider.dart';
import '../../gym/providers/gym_provider.dart';
import '../../community/providers/community_provider.dart';
import '../providers/feed_provider.dart';
import 'location_picker_screen.dart';
import 'bud_press_studio_screen.dart';
import '../models/composer_media.dart';

const List<String> _docExtensions = [
  'pdf',
  'doc',
  'docx',
  'xls',
  'xlsx',
  'ppt',
  'pptx',
  'txt',
  'csv',
  'md',
  'zip',
];

class PostComposerScreen extends ConsumerStatefulWidget {
  final String? communityId;
  final String? communityName;

  /// When set, the post is authored *as* the gym (backend gates on the
  /// caller holding an owner/co-owner membership — the feed/create path
  /// mirrors the web gym console composer).
  final String? gymId;
  final String? gymName;
  final VoidCallback? onPostCreated;

  /// A prepared share draft (countdown/activity/routine) to open directly:
  /// restored without the generic "restore latest draft?" prompt and
  /// published through the share-publish endpoint with a destination choice.
  final String? initialDraftId;

  const PostComposerScreen({
    super.key,
    this.communityId,
    this.communityName,
    this.gymId,
    this.gymName,
    this.onPostCreated,
    this.initialDraftId,
  });

  @override
  ConsumerState<PostComposerScreen> createState() => _PostComposerScreenState();
}

class _PostComposerScreenState extends ConsumerState<PostComposerScreen> {
  final TextEditingController _bodyController = TextEditingController();
  final TextEditingController _pollQuestionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final List<TextEditingController> _pollOptionControllers = [];
  bool _pollAllowMultiple = false;
  int _pollMinSelections = 1;
  int _pollMaxSelections = 2;

  static const int _maxMedia = 12;

  String _postType = 'text';
  String _visibility = 'public';
  String? _gymTag;
  String? _gymTagName;
  String? _communitySlug;
  String? _communityName;

  // Location (label + coordinates are all submitted together).
  String _locationLabel = '';
  String? _locationLat;
  String? _locationLng;

  // Media attachments (text / photo / video kinds)
  String _mediaKind = 'image';
  final List<ComposerMedia> _media = [];

  // Direct-upload state (Cloudinary) — per-item progress for the UI.
  final Map<int, double> _uploadProgress = {};
  String _uploadStatus = '';

  // Studio audience result.
  bool _commentsEnabled = true;

  bool _isSubmitting = false;
  String? _idempotencyKey;
  bool _isCorrectingCaption = false;
  String? _correctedCaption;
  // TikTok-style publish stages: Finalizing → Uploading (overall %) → Creating.
  String _publishStage = '';
  double _overallProgress = 0;

  String? _serverDraftId;
  Timer? _draftDebounce;
  Player? _remoteVideoPlayer;
  VideoController? _remoteVideoController;

  @override
  void initState() {
    super.initState();
    _pollOptionControllers.addAll([
      TextEditingController(),
      TextEditingController(),
    ]);
    _restoreServerDraftIfAny();
    // Per-account draft sync (mirrors the web composer).
    _bodyController.addListener(_scheduleDraftSave);
    _pollQuestionController.addListener(_scheduleDraftSave);
  }

  Future<void> _restoreServerDraftIfAny() async {
    try {
      final repo = ref.read(feedRepositoryProvider);
      final raw = await repo.getDrafts();
      final drafts = (raw['data'] as List? ?? []);
      if (drafts.isEmpty) return;
      final allDrafts = drafts
          .map((e) => Draft.fromJson(e as Map<String, dynamic>))
          .toList();
      final requestedId = widget.initialDraftId;
      final latest = requestedId != null
          ? allDrafts.firstWhere(
              (d) => d.id == requestedId,
              orElse: () => allDrafts.first,
            )
          : allDrafts.first;
      final isRequestedDraft = requestedId != null && latest.id == requestedId;
      if (!mounted) return;
      final hasContent =
          (latest.body.trim()).isNotEmpty ||
          latest.pollQuestion.trim().isNotEmpty ||
          latest.locationLabel.trim().isNotEmpty ||
          latest.mediaUrls.isNotEmpty;
      if (!hasContent && !isRequestedDraft) return;
      final restore = isRequestedDraft
          ? true
          : await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                backgroundColor: BuddyColors.surface,
                title: const Text('Restore draft?'),
                content: Text(
                  'You have an unfinished ${latest.postType == 'poll' ? 'poll' : latest.postType} post'
                  '${latest.body.isNotEmpty ? ': "${latest.body.characters.take(60)}"' : '.'}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Discard'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: BuddyColors.green,
                      foregroundColor: Theme.of(context).colorScheme.surface,
                    ),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Restore'),
                  ),
                ],
              ),
            );
      if (restore != true || !mounted) {
        if (latest.id != null) await repo.deleteDraft(latest.id!);
        return;
      }
      _serverDraftId = latest.id;
      // Restore studio media whose local files still exist.
      final restoredMedia = <ComposerMedia>[];
      for (final entry in latest.mediaUrls) {
        if (!entry.trim().startsWith('{')) {
          // Plain URL media — a replay share draft carries the remote file.
          final url = entry.trim();
          final name = Uri.tryParse(url)?.pathSegments.lastOrNull;
          _media.add(
            ComposerMedia(
              path: '',
              name: name?.isNotEmpty == true ? name! : 'replay.mp4',
              type: 'video',
              remoteUrl: url,
            ),
          );
          continue;
        }
        try {
          final decoded = jsonDecode(entry) as Map<String, dynamic>;
          final list = decoded['buddyup_media'] as List? ?? [];
          for (final raw in list) {
            final map = raw as Map<String, dynamic>;
            final path = (map['path'] ?? '') as String;
            if (path.isEmpty || !File(path).existsSync()) continue;
            restoredMedia.add(
              ComposerMedia(
                path: path,
                name: (map['name'] ?? '') as String,
                type: (map['type'] ?? 'image') as String,
                trimStartMs: (map['trim_start_ms'] ?? 0) as int,
                trimEndMs: (map['trim_end_ms'] ?? 0) as int,
                soundId: map['sound_id'] as String?,
                soundVolume: (map['sound_volume'] as num?)?.toDouble(),
                studioItemId:
                    (map['studio_item_id'] as String?) ?? const Uuid().v4(),
                coverOffsetSec: (map['cover_offset_sec'] as num?)?.toDouble(),
                editMeta: (map['edit_meta'] as Map<String, dynamic>?),
                textContent: map['text_content'] as String?,
                textStyle: (map['text_style'] as Map<String, dynamic>?),
                captions: [
                  for (final c in (map['captions'] as List? ?? []))
                    if (c is Map)
                      {
                        'start_ms': (c['start_ms'] as num?)?.toInt() ?? 0,
                        'end_ms': (c['end_ms'] as num?)?.toInt() ?? 0,
                        'text': (c['text'] as String?) ?? '',
                      },
                ],
              ),
            );
          }
        } catch (_) {}
      }
      setState(() {
        if (restoredMedia.isNotEmpty) _media.addAll(restoredMedia);
        _postType = latest.postType;
        _bodyController.text = latest.body;
        _visibility = latest.visibility;
        _locationLabel = latest.locationLabel;
        _locationLat = latest.locationLat?.toString();
        _locationLng = latest.locationLng?.toString();
        _pollAllowMultiple = latest.pollAllowMultiple;
        _pollMinSelections = latest.pollMinSelections;
        _pollMaxSelections = latest.pollMaxSelections < 2
            ? 2
            : latest.pollMaxSelections;
        if (latest.pollQuestion.isNotEmpty) {
          _pollQuestionController.text = latest.pollQuestion;
        }
        // Rebuild option controllers to match the saved poll shape.
        for (final c in _pollOptionControllers) {
          c.dispose();
        }
        _pollOptionControllers
          ..clear()
          ..addAll(
            latest.pollOptions.map((t) => TextEditingController(text: t)),
          );
        while (_pollOptionControllers.length < 2) {
          _pollOptionControllers.add(TextEditingController());
        }
      });
      if (_postType == 'long_video') {
        final remote = _media.where((m) => m.remoteUrl != null).firstOrNull;
        if (remote != null && mounted) {
          _remoteVideoPlayer = Player();
          _remoteVideoController = VideoController(_remoteVideoPlayer!);
          _remoteVideoPlayer!
            ..setVolume(90)
            ..open(Media(remote.remoteUrl!), play: true);
        }
      }
    } catch (_) {}
  }

  void _scheduleDraftSave() {
    _draftDebounce?.cancel();
    _draftDebounce = Timer(const Duration(seconds: 2), () async {
      try {
        final filledOptions = _pollOptionControllers
            .where((c) => c.text.trim().isNotEmpty)
            .map((c) => c.text.trim())
            .toList();
        final hasContent =
            _bodyController.text.trim().isNotEmpty ||
            _pollQuestionController.text.trim().isNotEmpty;
        if (!hasContent) return;
        final repo = ref.read(feedRepositoryProvider);
        final res = await repo.saveDraft(
          Draft(
            id: _serverDraftId,
            postType: _postType,
            body: _bodyController.text.trim(),
            visibility: _visibility,
            locationLabel: _locationLabel,
            locationLat: double.tryParse(_locationLat ?? ''),
            locationLng: double.tryParse(_locationLng ?? ''),
            pollQuestion: _pollQuestionController.text.trim(),
            pollOptions: filledOptions,
            pollAllowMultiple: _pollAllowMultiple,
            pollMinSelections: _pollMinSelections,
            pollMaxSelections: _pollMaxSelections,
            // Persist studio media (paths + trim/sound metadata) as a JSON
            // entry inside mediaUrls so the draft survives app restarts.
            mediaUrls: _media.isEmpty
                ? const <String>[]
                : <String>[
                    jsonEncode({
                      'buddyup_media': _media
                          .map(
                            (m) => {
                              'path': m.path,
                              'name': m.name,
                              'type': m.type,
                              'trim_start_ms': m.trimStartMs,
                              'trim_end_ms': m.trimEndMs,
                              'sound_id': m.soundId,
                              'sound_volume': m.soundVolume,
                              'studio_item_id': m.studioItemId,
                              'cover_offset_sec': m.coverOffsetSec,
                              'edit_meta': m.editMeta,
                              'text_content': m.textContent,
                              'text_style': m.textStyle,
                              'captions': m.captions,
                            },
                          )
                          .toList(),
                    }),
                  ],
          ),
        );
        final savedId =
            (res['data'] as Map<String, dynamic>?)?['id'] as String?;
        if (savedId != null) _serverDraftId = savedId;
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _draftDebounce?.cancel();
    _bodyController.removeListener(_scheduleDraftSave);
    _bodyController.dispose();
    _pollQuestionController.dispose();
    for (final c in _pollOptionControllers) {
      c.dispose();
    }
    _remoteVideoPlayer?.dispose();
    super.dispose();
  }

  bool get _canPost {
    switch (_postType) {
      case 'poll':
        return _pollQuestionController.text.trim().isNotEmpty &&
            _pollOptionControllers
                    .where((c) => c.text.trim().isNotEmpty)
                    .length >=
                2;
      default:
        return _bodyController.text.trim().isNotEmpty ||
            _media.isNotEmpty ||
            _locationLabel.isNotEmpty;
    }
  }

  // ── Media picking ────────────────────────────────────────────────────────

  Future<void> _addMedia() async {
    final remaining = _maxMedia - _media.length;
    if (remaining <= 0) {
      _snack('You can attach up to $_maxMedia files.');
      return;
    }
    switch (_mediaKind) {
      case 'video':
        final file = await _picker.pickVideo(source: ImageSource.gallery);
        if (file != null) {
          final item = ComposerMedia(
            path: file.path,
            name: file.name,
            type: 'video',
            studioItemId: const Uuid().v4(),
          );
          if (!mounted) return;
          // Route through the studio for trim → captions → overlays → audience steps.
          final result = await Navigator.of(context).push<BudPressStudioResult>(
            MaterialPageRoute(
              builder: (_) => BudPressStudioScreen(
                initialLayers: [item],
                initialVisibility: _visibility,
              ),
            ),
          );
          if (!mounted || result == null) return;
          setState(() {
            _media.add(result.layers.first);
            _visibility = result.visibility;
            _commentsEnabled = result.commentsEnabled;
          });
        }
        break;
      case 'audio':
        final item = ComposerMedia(
          name: 'Audio track',
          type: 'audio',
          studioItemId: const Uuid().v4(),
        );
        if (!mounted) return;
        // Open the studio so the user can pick/trim the audio and set volume.
        final result = await Navigator.of(context).push<BudPressStudioResult>(
          MaterialPageRoute(
            builder: (_) => BudPressStudioScreen(
              initialLayers: [item],
              initialVisibility: _visibility,
            ),
          ),
        );
        if (!mounted || result == null) return;
        setState(() {
          _media.add(result.layers.first);
          _visibility = result.visibility;
          _commentsEnabled = result.commentsEnabled;
        });
        break;
      case 'text':
        if (!mounted) return;
        final controller = TextEditingController();
        final result = await showDialog<String>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Add styled text'),
            content: TextField(
              controller: controller,
              maxLines: 4,
              maxLength: 200,
              decoration: const InputDecoration(
                hintText: 'What’s on your mind?',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: controller.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(context, controller.text.trim()),
                child: const Text('Add'),
              ),
            ],
          ),
        );
        if (!mounted || result == null) return;
        setState(() {
          _media.add(
            ComposerMedia(
              name: 'Text',
              type: 'text',
              studioItemId: const Uuid().v4(),
              textContent: result.trim(),
              textStyle: {
                'background': 'none',
                'font': 'classic',
                'color': '#FFFFFF',
                'effect': 'none',
                'size': 1.0,
                'alignment': 'center',
              },
            ),
          );
        });
        break;
      case 'file':
      case 'document':
        final result = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: _docExtensions,
        );
        for (final f in result.take(remaining)) {
          // file_picker v3 platform interface exposes content via xFile.
          final bytes = await f.xFile.readAsBytes();
          if (!mounted) return;
          setState(() {
            _media.add(
              ComposerMedia(
                path: f.path ?? '',
                name: f.name,
                type: f.path == null ? 'document' : _mediaKind,
                bytes: bytes,
              ),
            );
          });
        }
        break;
      default: // image
        final files = await _picker.pickMultiImage(imageQuality: 85);
        for (final f in files.take(remaining)) {
          setState(
            () => _media.add(
              ComposerMedia(path: f.path, name: f.name, type: 'image'),
            ),
          );
        }
    }
  }

  // ── Location ─────────────────────────────────────────────────────────────

  Future<void> _pickLocation() async {
    final result = await Navigator.of(context).push<LocationResult>(
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );
    if (result == null) return;
    setState(() {
      _locationLabel = result.label;
      _locationLat = result.lat?.toString();
      _locationLng = result.lng?.toString();
    });
  }

  // ── Visibility ───────────────────────────────────────────────────────────

  void _pickVisibility() {
    showModalBottomSheet(
      context: context,
      backgroundColor: BuddyColors.surface,
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        children: visibilityOptions.map((opt) {
          return ListTile(
            title: Text(
              opt,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
            ),
            trailing: _visibility == opt
                ? const Icon(LucideIcons.check, color: BuddyColors.green)
                : null,
            onTap: () {
              setState(() => _visibility = opt);
              Navigator.of(context).pop();
            },
          );
        }).toList(),
      ),
    );
  }

  // ── Destination (share drafts only) ──────────────────────────────────────

  Future<void> _pickDestination() async {
    var gyms = <Gym>[];
    try {
      final raw = await ref.read(gymRepositoryProvider).getGyms(my: true);
      final list = (raw is Map ? raw['data'] : raw) as List? ?? const [];
      gyms = list
          .whereType<Map>()
          .map((e) => Gym.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      gyms = [];
    }
    // Feed communities (slug-addressed hubs the publish endpoint attaches
    // to), restricted to ones the user belongs to.
    final communities = <({String slug, String name})>[];
    try {
      final response = await ref
          .read(apiClientProvider2)
          .dio
          .get('/communities/');
      final raw = response.data;
      final list = (raw is Map ? raw['data'] : raw) as List? ?? const [];
      for (final entry in list) {
        if (entry is! Map) continue;
        final isMember = entry['is_member'] == true;
        final slug = '${entry['slug'] ?? ''}';
        final name = '${entry['name'] ?? ''}';
        if (isMember && slug.isNotEmpty) {
          communities.add((slug: slug, name: name.isEmpty ? slug : name));
        }
      }
    } catch (_) {
      // Communities are optional destinations; gyms/feed still work.
    }
    if (!mounted) return;
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: BuddyColors.surface,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(LucideIcons.home, color: BuddyColors.green),
            title: Text('My feed', style: TextStyle(color: cs.onSurface)),
            subtitle: Text(
              'Post to your normal audience',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            trailing: _gymTag == null && _communitySlug == null
                ? const Icon(LucideIcons.check, color: BuddyColors.green)
                : null,
            onTap: () {
              setState(() {
                _gymTag = null;
                _gymTagName = null;
                _communitySlug = null;
                _communityName = null;
              });
              Navigator.of(sheetContext).pop();
            },
          ),
          if (gyms.isEmpty)
            ListTile(
              leading: const Icon(LucideIcons.dumbbell),
              title: Text('Gym feed', style: TextStyle(color: cs.onSurface)),
              subtitle: Text(
                'Join a gym to post there',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
              enabled: false,
            )
          else
            for (final gym in gyms)
              ListTile(
                leading: const Icon(
                  LucideIcons.dumbbell,
                  color: BuddyColors.green,
                ),
                title: Text(gym.name, style: TextStyle(color: cs.onSurface)),
                subtitle: Text(
                  'Post to this gym feed',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
                trailing: _gymTag == gym.id
                    ? const Icon(LucideIcons.check, color: BuddyColors.green)
                    : null,
                onTap: () {
                  setState(() {
                    _gymTag = gym.id;
                    _gymTagName = gym.name;
                    _communitySlug = null;
                    _communityName = null;
                  });
                  Navigator.of(sheetContext).pop();
                },
              ),
          const Divider(),
          ListTile(
            title: Text(
              'Communities',
              style: TextStyle(
                color: cs.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            enabled: false,
          ),
          if (communities.isEmpty)
            ListTile(
              leading: const Icon(LucideIcons.users),
              title: Text('Community', style: TextStyle(color: cs.onSurface)),
              subtitle: Text(
                'Join a community to post there',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
              enabled: false,
            )
          else
            for (final community in communities)
              ListTile(
                leading: const Icon(
                  LucideIcons.users,
                  color: BuddyColors.green,
                ),
                title: Text(
                  community.name,
                  style: TextStyle(color: cs.onSurface),
                ),
                subtitle: Text(
                  'Post to this community',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
                trailing: _communitySlug == community.slug
                    ? const Icon(LucideIcons.check, color: BuddyColors.green)
                    : null,
                onTap: () {
                  setState(() {
                    _communitySlug = community.slug;
                    _communityName = community.name;
                    _gymTag = null;
                    _gymTagName = null;
                  });
                  Navigator.of(sheetContext).pop();
                },
              ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  // ── Submit ───────────────────────────────────────────────────────────────

  dio.MultipartFile _fileToMultipart(ComposerMedia m) {
    if (m.path.isNotEmpty) {
      return dio.MultipartFile.fromFileSync(m.path, filename: m.name);
    }
    return dio.MultipartFile.fromBytes(m.bytes ?? const [], filename: m.name);
  }

  Future<void> _submitPost() async {
    if (!_canPost || _isSubmitting) return;
    setState(() => _isSubmitting = true);

    final body = _bodyController.text.trim();
    final data = <String, dynamic>{
      'post_type': _postType,
      'body': body,
      'visibility': _visibility,
      'content_rating': 'general',
    };
    int publishedMediaCount = 0;
    String? publishedSoundId;
    if (_gymTag != null) data['gym_tag'] = _gymTag;
    if (widget.gymId != null) {
      data['gym'] = widget.gymId;
      data['gym_tag'] = widget.gymId;
    }
    if (_locationLabel.isNotEmpty) {
      data['location_label'] = _locationLabel;
      if (_locationLat != null) data['location_lat'] = _locationLat;
      if (_locationLng != null) data['location_lng'] = _locationLng;
    }

    if (_postType == 'poll') {
      final filled = _pollOptionControllers
          .where((c) => c.text.trim().isNotEmpty)
          .length;
      data['poll_question'] = _pollQuestionController.text.trim();
      data['poll_options'] = _pollOptionControllers
          .where((c) => c.text.trim().isNotEmpty)
          .map((c) => c.text.trim())
          .toList();
      data['poll_allow_multiple'] = '$_pollAllowMultiple';
      if (_pollAllowMultiple) {
        final maxSel = _pollMaxSelections < 2
            ? 2
            : (_pollMaxSelections > filled ? filled : _pollMaxSelections);
        data['poll_min_selections'] =
            '${_pollMinSelections < 1 ? 1 : (_pollMinSelections > maxSel ? maxSel : _pollMinSelections)}';
        data['poll_max_selections'] = '$maxSel';
      }
    } else if (_postType == 'long_video') {
      // Replay drafts are already remote — publish straight from the URL.
      data['media_urls'] = _media
          .map((m) => m.remoteUrl ?? m.path)
          .where((e) => e.isNotEmpty)
          .toList();
      data['comments_disabled'] = '${!_commentsEnabled}';
    } else {
      // text / photo / video
      final uploadable =
          _media.isNotEmpty &&
          !_media.any((m) => m.type == 'file' || m.type == 'document');
      data['comments_disabled'] = '${!_commentsEnabled}';
      var mediaJson = const <Map<String, dynamic>>[];
      if (uploadable) {
        mediaJson = await _uploadMediaViaCloudinary();
        if (!mounted) return;
      }
      if (mediaJson.isNotEmpty) {
        // Direct Cloudinary upload succeeded — submit the media JSON.
        data['media'] = jsonEncode(mediaJson);
        publishedMediaCount = mediaJson.length;
        publishedSoundId = _media
            .map((m) => m.soundId)
            .firstWhere((s) => s != null, orElse: () => null);
      } else {
        // Legacy multipart fallback (sign unavailable / upload failed).
        data['media'] = _media.map(_fileToMultipart).toList();
      }
    }

    try {
      if (widget.communityId != null && widget.communityId!.isNotEmpty) {
        String mediaUrl = '';
        if (_media.isNotEmpty) {
          mediaUrl = _media.first.path;
        }
        await ref
            .read(communityFeedProvider(widget.communityId!).notifier)
            .createPost(body, mediaUrl: mediaUrl);
        widget.onPostCreated?.call();
        if (mounted) Navigator.of(context).pop();
        return;
      }

      final repo = ref.read(feedRepositoryProvider);
      // Prepared share drafts (countdown/activity/routine) publish through
      // the share endpoint so the post carries the live source link and
      // real metrics — the generic create path would lose both.
      if (widget.initialDraftId != null) {
        await ref
            .read(analyticsRepositoryProvider)
            .sharePublish(widget.initialDraftId!, {
              'body': body,
              'visibility': _visibility,
              'gym_id': _gymTag ?? '',
              'community_slug': _communitySlug ?? '',
              'tags': const <String>[],
            });
        try {
          await repo.deleteDraft(widget.initialDraftId!);
        } catch (_) {}
        ref.invalidate(feedProvider);
        widget.onPostCreated?.call();
        if (mounted) Navigator.of(context).pop();
        return;
      }
      // Same key on every retry: the backend returns the original post instead
      // of duplicating it if the first request succeeded but the response was lost.
      _idempotencyKey ??= 'flutter-${DateTime.now().microsecondsSinceEpoch}';
      final raw = await repo.createPost(data, idempotencyKey: _idempotencyKey);
      final post = Post.fromJson(raw['data'] as Map<String, dynamic>);
      ref.read(feedProvider.notifier).addPostToTop(post);
      AnalyticsService.instance.track(
        'create.published',
        surface: 'composer_studio',
        objectType: 'post',
        objectId: post.id,
        properties: {
          'post_type': _postType,
          'media_count': publishedMediaCount,
          'sound_id': publishedSoundId,
        },
      );
      widget.onPostCreated?.call();
      if (_serverDraftId != null) {
        try {
          await repo.deleteDraft(_serverDraftId!);
        } catch (_) {}
        _serverDraftId = null;
        _idempotencyKey = null;
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to create post: $e')));
    }
  }

  /// Correct grammar in the current caption via the AI microservice.
  Future<void> _correctCaption() async {
    final original = _bodyController.text.trim();
    if (original.isEmpty) return;
    setState(() {
      _isCorrectingCaption = true;
      _correctedCaption = null;
    });
    try {
      final raw = await ref.read(analyticsRepositoryProvider).correctCaption({
        'caption': original,
        'context': 'post_composer',
      });
      final data = raw['data'] as Map<String, dynamic>?;
      if (data != null && mounted) {
        setState(() {
          _correctedCaption = data['corrected'] as String?;
          final changes = (data['changes'] as List?) ?? [];
          if (changes.isNotEmpty) {
            _snack('Grammar fixes: ${changes.join(', ')}', error: false);
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Caption correction failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isCorrectingCaption = false);
    }
  }

  /// Apply the corrected caption to the text field.
  void _applyCorrectedCaption() {
    if (_correctedCaption == null) return;
    _bodyController.text = _correctedCaption!;
    setState(() => _correctedCaption = null);
  }

  /// TikTok-style publish pipeline:
  /// 1. *Finalizing* — video compression runs once here, before any upload.
  /// 2. *Uploading* — signed Cloudinary uploads with a byte-weighted overall
  ///    percentage across all items.
  /// Returns the media JSON entries, or an empty list when signing is
  /// unavailable (503) or anything fails — callers fall back to multipart.
  Future<List<Map<String, dynamic>>> _uploadMediaViaCloudinary() async {
    final uploader = CloudinaryUploader(ref.read(apiClientProvider).dio);
    final uploaded = <Map<String, dynamic>>[];
    try {
      // ── Stage 1: Finalizing (compression, before any upload) ─────────────
      if (mounted) {
        setState(() {
          _publishStage = 'finalizing';
          _uploadStatus = 'Finalizing your edits…';
        });
      }
      final prepared =
          <({ComposerMedia m, File file, int? width, int? height})>[];
      var totalBytes = 0;
      for (final m in _media) {
        final isVideo = m.type == 'video';
        var file = File(m.path);
        int? width;
        int? height;
        if (isVideo) {
          final prep = await uploader.prepareVideo(file);
          file = prep.file;
          width = prep.width;
          height = prep.height;
        }
        if (m.type == 'text') {
          // Text media has no file — add its media JSON entry directly.
          uploaded.add(<String, dynamic>{
            'url': '',
            'media_type': 'text',
            'text_content': m.textContent ?? '',
            'text_style': m.textStyle ?? const {},
            if (m.editMeta != null && m.editMeta!.isNotEmpty)
              'edit_meta': m.editMeta,
          });
          continue;
        }
        if (file.existsSync()) totalBytes += file.lengthSync();
        prepared.add((m: m, file: file, width: width, height: height));
      }

      // ── Stage 2: Uploading (byte-weighted overall percentage) ────────────
      if (mounted) {
        setState(() {
          _publishStage = 'uploading';
          _overallProgress = 0;
        });
      }
      var sentBefore = 0;
      for (var i = 0; i < prepared.length; i++) {
        final (:m, :file, width: finalWidth, height: finalHeight) = prepared[i];
        var width = finalWidth;
        var height = finalHeight;
        // Text media was added directly in stage 1 — nothing to upload.
        if (m.type == 'text') continue;
        if (mounted) {
          setState(
            () => _uploadStatus =
                'Uploading ${m.name}… (${i + 1}/${prepared.length})',
          );
        }
        final sign = await uploader.sign(
          resourceType: m.type == 'video' ? 'video' : 'image',
          filename: m.name,
        );
        if (sign == null) {
          if (mounted) {
            _snack(
              'Direct upload unavailable — using standard upload instead',
              error: false,
            );
          }
          return const [];
        }

        final res = await uploader.upload(
          file: file,
          sign: sign,
          onProgress: (sent, total) {
            if (!mounted || total <= 0) return;
            setState(() => _uploadProgress[i] = sent / total);
            if (totalBytes > 0) {
              setState(
                () => _overallProgress =
                    (sentBefore + sent).clamp(0, totalBytes) / totalBytes,
              );
            }
          },
        );
        sentBefore += file.existsSync() ? file.lengthSync() : 0;
        if (m.type == 'video') {
          width = res.width ?? width;
          height = res.height ?? height;
        }

        uploaded.add(<String, dynamic>{
          'url': res.url,
          'media_type': m.type == 'video' ? 'video' : 'image',
          'width': width,
          'height': height,
          if (res.durationMs != null) 'duration_ms': res.durationMs,
          'poster_url': res.posterUrl,
          if (m.type == 'video' && m.trimStartMs > 0)
            'trim_start_ms': m.trimStartMs,
          if (m.type == 'video' && m.trimEndMs > 0) 'trim_end_ms': m.trimEndMs,
          'sound_id': m.soundId,
          'sound_volume': m.soundVolume,
          if (m.coverOffsetSec != null) 'cover_offset_sec': m.coverOffsetSec,
          if (m.editMeta != null && m.editMeta!.isNotEmpty)
            'edit_meta': m.editMeta,
          if (m.type == 'video' && m.captions.isNotEmpty)
            'captions': m.captions,
        });
        AnalyticsService.instance.track(
          'upload.completed',
          surface: 'composer_studio',
          objectType: 'media',
          objectId: m.name,
          properties: {
            'media_type': m.type == 'video' ? 'video' : 'image',
            if (res.durationMs != null) 'duration_ms': res.durationMs,
          },
        );
      }
      return uploaded;
    } catch (e) {
      debugPrint('direct upload failed, falling back to multipart: $e');
      return const [];
    } finally {
      if (mounted) {
        setState(() {
          _uploadStatus = '';
          _publishStage = '';
          _overallProgress = 0;
        });
      }
    }
  }

  void _snack(String message, {bool error = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? null : BuddyColors.green,
      ),
    );
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.gymName != null
              ? 'Post as ${widget.gymName}'
              : widget.communityName != null
              ? 'Post to ${widget.communityName}'
              : 'Create Post',
        ),
        leading: IconButton(
          icon: const Icon(LucideIcons.x),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton(
              onPressed: _canPost && !_isSubmitting ? _submitPost : null,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              child: Text(_isSubmitting ? 'Posting…' : 'Post'),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.gymName != null) ...[
              Row(
                children: [
                  const Icon(
                    LucideIcons.dumbbell,
                    size: 15,
                    color: BuddyColors.green,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Posting to ',
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.75),
                    ),
                  ),
                  Flexible(
                    child: Text(
                      widget.gymName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: BuddyColors.green,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            _buildTypeSelector(),
            const SizedBox(height: 16),
            if (_postType == 'poll') _buildPollBuilder(),
            if (_postType != 'poll') _buildTextPost(),
            const SizedBox(height: 16),
            const Divider(),
            _buildOptionTile(
              LucideIcons.pin,
              _locationLabel.isNotEmpty
                  ? 'Location: $_locationLabel'
                  : 'Add location',
              LucideIcons.checkCircle,
              () => _pickLocation(),
            ),
            _buildOptionTile(
              LucideIcons.eye,
              'Visibility: $_visibility',
              null,
              _pickVisibility,
            ),
            if (widget.initialDraftId != null)
              _buildOptionTile(
                LucideIcons.send,
                _communitySlug != null
                    ? 'Post to: Community — $_communityName'
                    : _gymTag == null
                    ? 'Post to: My feed'
                    : 'Post to: Gym — $_gymTagName',
                null,
                _pickDestination,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeSelector() {
    final types = [
      ('text', LucideIcons.type, 'Text'),
      ('photo', LucideIcons.image, 'Photo'),
      ('video', LucideIcons.video, 'Video'),
      ('poll', LucideIcons.barChart3, 'Poll'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: types.map((t) {
          final isActive = _postType == t.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(t.$3),
              selected: isActive,
              onSelected: (_) => setState(() {
                _postType = t.$1;
                if (t.$1 == 'photo') _mediaKind = 'image';
                if (t.$1 == 'video') _mediaKind = 'video';
              }),
              selectedColor: BuddyColors.green.withValues(alpha: 0.2),
              labelStyle: TextStyle(
                color: isActive
                    ? BuddyColors.green
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // Text / photo / video post with a media file-type selector and multi-file
  // gallery.
  Widget _buildTextPost() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_postType == 'long_video') _buildLongVideoPreview(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _bodyController,
                maxLines: 8,
                maxLength: maxPostBodyLength,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 16,
                ),
                decoration: InputDecoration(
                  hintText: "What's on your mind?",
                  hintStyle: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  border: InputBorder.none,
                  counterStyle: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (_bodyController.text.trim().isNotEmpty)
              _isCorrectingCaption
                  ? const SizedBox(
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : OutlinedButton.icon(
                      onPressed: _correctCaption,
                      icon: const Icon(Icons.auto_fix_high, size: 16),
                      label: const Text(
                        'Fix grammar',
                        style: TextStyle(fontSize: 12),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: BuddyColors.green,
                        side: const BorderSide(color: BuddyColors.green),
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
            const SizedBox(width: 6),
            IconButton(
              tooltip: 'Add emoji',
              icon: const Icon(
                Icons.emoji_emotions_outlined,
                color: BuddyColors.green,
                size: 20,
              ),
              onPressed: () async {
                final emoji = await showEmojiPickerSheet(context);
                if (emoji == null) return;
                final text = _bodyController.text;
                final selection = _bodyController.selection;
                final start = selection.start < 0
                    ? text.length
                    : selection.start;
                final end = selection.end < 0 ? text.length : selection.end;
                _bodyController.text =
                    '${text.substring(0, start)}$emoji${text.substring(end)}';
                _bodyController.selection = TextSelection.collapsed(
                  offset: start + emoji.length,
                );
              },
            ),
            if (_correctedCaption != null && _correctedCaption!.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(left: 8),
                child: OutlinedButton.icon(
                  onPressed: _applyCorrectedCaption,
                  icon: const Icon(LucideIcons.checkCircle, size: 16),
                  label: const Text('Apply', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: BuddyColors.green,
                    side: const BorderSide(color: BuddyColors.green),
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
          ],
        ),
        if (_media.isNotEmpty) ...[
          const SizedBox(height: 12),
          _buildMediaGallery(_media, (i) => setState(() => _media.removeAt(i))),
        ],
        const SizedBox(height: 12),
        _buildMediaKindPills(),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _addMedia,
          icon: const Icon(LucideIcons.image, size: 18),
          label: const Text('Add media'),
        ),
      ],
    );
  }

  Widget _buildMediaKindPills() {
    final kinds = [
      ('image', LucideIcons.image, 'Photo'),
      ('video', LucideIcons.video, 'Video'),
      ('audio', Icons.audiotrack_outlined, 'Audio'),
      ('text', LucideIcons.type, 'Styled text'),
      ('file', LucideIcons.fileText, 'File'),
      ('document', Icons.description_outlined, 'Doc'),
    ];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: kinds.map((k) {
        final isActive = _mediaKind == k.$1;
        return ChoiceChip(
          avatar: Icon(
            k.$2,
            size: 16,
            color: isActive
                ? BuddyColors.green
                : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          label: Text(k.$3),
          selected: isActive,
          onSelected: (_) => setState(() => _mediaKind = k.$1),
          selectedColor: BuddyColors.green.withValues(alpha: 0.2),
          labelStyle: TextStyle(
            color: isActive
                ? BuddyColors.green
                : Theme.of(context).colorScheme.onSurface,
            fontSize: 12,
          ),
          backgroundColor: BuddyColors.surfaceRaised,
          side: const BorderSide(color: BuddyColors.surfaceRaised),
        );
      }).toList(),
    );
  }

  /// The replay the user is about to publish — media_kit player pinned
  /// above the caption, only for the long_video path from a share draft.
  Widget _buildLongVideoPreview() {
    if (_remoteVideoController == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Container(
            color: Colors.black,
            child: Video(controller: _remoteVideoController!),
          ),
        ),
      ),
    );
  }

  Widget _buildPollBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _pollQuestionController,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          decoration: const InputDecoration(hintText: 'Ask a question...'),
        ),
        const SizedBox(height: 12),
        ...List.generate(_pollOptionControllers.length, (i) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _pollOptionControllers[i],
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(hintText: 'Option ${i + 1}'),
                  ),
                ),
                if (_pollOptionControllers.length > 2)
                  IconButton(
                    icon: const Icon(
                      LucideIcons.minus,
                      color: BuddyColors.red,
                      size: 20,
                    ),
                    onPressed: () {
                      final c = _pollOptionControllers.removeAt(i);
                      c.dispose();
                      setState(() {});
                    },
                  ),
              ],
            ),
          );
        }),
        if (_pollOptionControllers.length < maxPollOptions)
          TextButton.icon(
            onPressed: () {
              final c = TextEditingController();
              setState(() => _pollOptionControllers.add(c));
            },
            icon: const Icon(LucideIcons.plus),
            label: const Text('Add option'),
          ),
        CheckboxListTile(
          value: _pollAllowMultiple,
          activeColor: BuddyColors.green,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          dense: true,
          title: Text(
            'Allow multiple selections',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 14,
            ),
          ),
          onChanged: (on) {
            setState(() {
              _pollAllowMultiple = on ?? false;
              if (_pollAllowMultiple) {
                if (_pollMaxSelections < 2) _pollMaxSelections = 2;
                _pollMinSelections = 1;
              }
            });
          },
        ),
        if (_pollAllowMultiple) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: BuddyColors.surfaceRaised.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                _buildPollBoundStepper(
                  'Minimum choices',
                  _pollMinSelections,
                  1,
                  (v) => setState(() => _pollMinSelections = v),
                ),
                const SizedBox(height: 8),
                _buildPollBoundStepper(
                  'Maximum choices',
                  _pollMaxSelections,
                  2,
                  (v) => setState(() => _pollMaxSelections = v),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPollBoundStepper(
    String label,
    int value,
    int floor,
    void Function(int) onChanged,
  ) {
    final filled = _pollOptionControllers
        .where((c) => c.text.trim().isNotEmpty)
        .length;
    final ceiling = filled > floor ? filled : floor;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 13,
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.remove_circle_outline, size: 20),
          color: value <= floor
              ? Theme.of(context).colorScheme.onSurfaceVariant
              : BuddyColors.green,
          onPressed: value <= floor ? null : () => onChanged(value - 1),
        ),
        Text(
          '$value',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        IconButton(
          icon: const Icon(LucideIcons.plus, size: 20),
          color: value >= ceiling
              ? Theme.of(context).colorScheme.onSurfaceVariant
              : BuddyColors.green,
          onPressed: value >= ceiling ? null : () => onChanged(value + 1),
        ),
      ],
    );
  }

  Widget _buildMediaGallery(
    List<ComposerMedia> items,
    void Function(int) onRemove,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 120,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => _buildSmallThumb(
              items[i],
              () => onRemove(i),
              progress: _uploadProgress[i],
            ),
          ),
        ),
        if (_uploadStatus.isNotEmpty) ...[
          const SizedBox(height: 6),
          if (_publishStage == 'uploading') ...[
            // Overall percentage across all items (byte-weighted).
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: _overallProgress,
                      minHeight: 5,
                      backgroundColor: BuddyColors.surfaceRaised,
                      color: BuddyColors.green,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${(_overallProgress * 100).round()}%',
                  style: const TextStyle(
                    color: BuddyColors.green,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          Row(
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _uploadStatus,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildSmallThumb(
    ComposerMedia m,
    VoidCallback onRemove, {
    double? progress,
  }) {
    Widget preview;
    if (m.type == 'image') {
      preview = m.path.isNotEmpty
          ? Image.file(File(m.path), width: 100, height: 100, fit: BoxFit.cover)
          : (m.bytes != null
                ? Image.memory(
                    m.bytes!,
                    width: 100,
                    height: 100,
                    fit: BoxFit.cover,
                  )
                : _fileThumb(m));
    } else if (m.type == 'video') {
      preview = Container(
        width: 100,
        height: 100,
        color: BuddyColors.surfaceRaised,
        child: Center(
          child: Icon(
            LucideIcons.play,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            size: 36,
          ),
        ),
      );
    } else {
      preview = _fileThumb(m);
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(width: 100, height: 100, child: preview),
        ),
        if (progress != null)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black38,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(
                  '${(progress * 100).round()}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          top: -6,
          right: -6,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black87,
              ),
              padding: const EdgeInsets.all(3),
              child: const Icon(LucideIcons.x, size: 14, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _fileThumb(ComposerMedia m) {
    return Container(
      width: 100,
      height: 100,
      padding: const EdgeInsets.all(8),
      color: BuddyColors.surfaceRaised,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            m.type == 'document' ? LucideIcons.fileText : LucideIcons.file,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            size: 28,
          ),
          const SizedBox(height: 6),
          Text(
            m.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionTile(
    IconData icon,
    String label,
    IconData? trailingIcon,
    VoidCallback onTap,
  ) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        icon,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        size: 22,
      ),
      title: Text(
        label,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: 14,
        ),
      ),
      trailing: Icon(
        trailingIcon ?? LucideIcons.chevronRight,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        size: 20,
      ),
      onTap: onTap,
    );
  }
}
