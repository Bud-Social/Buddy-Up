import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart' as dio;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api/api_error.dart';
import '../../countdowns/providers/countdown_provider.dart';
import '../../routines/providers/routines_provider.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../../core/analytics/analytics_service.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/offline/offline_providers.dart';
import '../../../core/offline/offline_sync.dart' show isRetryableOutboxError;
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
  final String? gymSlug;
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
    this.gymSlug,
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
  // Community-only disclosures: personal-experience flag and one evidence URL.
  bool _personalExperience = false;
  String _evidenceUrl = '';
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

  /// Prepared share draft (countdown/activity/routine) attached in-composer.
  /// Mutable copy of `widget.initialDraftId` so attaching from the paperclip
  /// menu and detaching both work; publish uses this when non-null.
  String? _attachedDraftId;
  String? _attachedLabel;
  String? _attachedKind;
  String? _publishedPostId;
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
    _attachedDraftId = widget.initialDraftId;
    // Preselected gym (e.g. the gym detail "Post to gym" button): tag the
    // post upfront so submit sends `gym=<id>` without opening the picker.
    _gymTag = widget.gymId;
    _gymTagName = widget.gymName ?? widget.gymSlug;
    _restoreServerDraftIfAny();
    // Per-account draft sync (mirrors the web composer).
    _bodyController.addListener(_scheduleDraftSave);
    // Live rebuild so the "Fix grammar" button appears as soon as text exists.
    _bodyController.addListener(_onBodyChanged);
    _pollQuestionController.addListener(_scheduleDraftSave);
  }

  void _onBodyChanged() {
    if (mounted) setState(() {});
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
    _bodyController.removeListener(_onBodyChanged);
    _bodyController.dispose();
    _pollQuestionController.dispose();
    for (final c in _pollOptionControllers) {
      c.dispose();
    }
    _remoteVideoPlayer?.dispose();
    super.dispose();
  }

  String? get _preselectedGymName => widget.gymName ?? widget.gymSlug;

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

  static const Map<String, ({IconData icon, Color color, String label})>
  _visibilityMeta = {
    'public': (
      icon: LucideIcons.globe,
      color: Color(0xFF22C55E),
      label: 'Public',
    ),
    'followers': (
      icon: LucideIcons.users,
      color: Color(0xFF3B82F6),
      label: 'Followers',
    ),
    'buddies': (
      icon: LucideIcons.handshake,
      color: Color(0xFFA78BFA),
      label: 'Buddies',
    ),
    'gym_members': (
      icon: LucideIcons.dumbbell,
      color: Color(0xFFF97316),
      label: 'Gym members',
    ),
    'private': (
      icon: LucideIcons.lock,
      color: Color(0xFF9CA3AF),
      label: 'Private',
    ),
  };

  void _pickVisibility() {
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      backgroundColor: cs.surface,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: visibilityOptions.map((opt) {
            final meta = _visibilityMeta[opt];
            final color = meta?.color ?? cs.primary;
            return ListTile(
              leading: Icon(meta?.icon ?? LucideIcons.eye, color: color),
              title: Text(
                meta?.label ?? opt,
                style: TextStyle(color: cs.onSurface),
              ),
              trailing: _visibility == opt
                  ? Icon(LucideIcons.check, color: color)
                  : null,
              onTap: () {
                setState(() => _visibility = opt);
                Navigator.of(sheetContext).pop();
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  // ── Attach: activity / countdown / routine, GIF, sticker ───────────────

  Future<void> _detachAttached() async {
    final draftId = _attachedDraftId;
    setState(() {
      _attachedDraftId = null;
      _attachedLabel = null;
      _attachedKind = null;
    });
    if (draftId != null && draftId != widget.initialDraftId) {
      try {
        await ref.read(feedRepositoryProvider).deleteDraft(draftId);
      } catch (_) {}
    }
  }

  Future<void> _attachShareDraft({
    required String kind,
    required String objId,
    required String label,
  }) async {
    try {
      final prepared = await ref
          .read(analyticsRepositoryProvider)
          .sharePrepare({
            'kind': kind,
            'obj_id': objId,
            'visibility': _visibility,
            'body': _bodyController.text.trim(),
          });
      final data = prepared is Map ? prepared['data'] : null;
      final draftId = data is Map
          ? (data['draft_id'] ?? data['id'])?.toString()
          : (prepared is Map
                ? (prepared['draft_id'] ?? prepared['id'])?.toString()
                : null);
      if (!mounted) return;
      if (draftId == null || draftId.isEmpty) {
        _snack('Could not attach that item. Please try again.');
        return;
      }
      setState(() {
        _attachedDraftId = draftId;
        _attachedLabel = label;
        _attachedKind = kind;
      });
    } catch (e) {
      if (mounted) {
        _snack(apiErrorMessage(e, fallback: 'Could not attach that item.'));
      }
    }
  }

  Future<void> _showAttachPicker() async {
    // Kick loads so the sheet has data to list (providers fail soft to empty).
    unawaited(ref.read(analyticsSummaryProvider.notifier).load());
    unawaited(ref.read(analyticsLogProvider.notifier).loadWorkouts());
    unawaited(ref.read(countdownsProvider.notifier).load());
    unawaited(ref.read(routinesProvider.notifier).load());
    if (!mounted) return;
    final cs = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surface,
      builder: (sheetContext) => Consumer(
        builder: (context, ref, _) {
          final summary = ref.watch(analyticsSummaryProvider).summary;
          final logItems = ref.watch(analyticsLogProvider).items;
          final countdowns = ref.watch(countdownsProvider).countdowns;
          final routines = ref.watch(routinesProvider).routines;
          Widget header(String text) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Text(
              text,
              style: TextStyle(
                color: cs.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          );
          Widget empty(String text) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              text,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
          );
          return SafeArea(
            child: DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.75,
              minChildSize: 0.4,
              maxChildSize: 0.92,
              builder: (_, scrollController) => ListView(
                controller: scrollController,
                children: [
                  header('Recent activities'),
                  if (summary == null || summary.activity.recent.isEmpty)
                    empty('No recent activities yet')
                  else
                    for (final a in summary.activity.recent.take(8))
                      if (a.id.isNotEmpty)
                        ListTile(
                          leading: const Icon(
                            LucideIcons.activity,
                            color: Color(0xFF38BDF8),
                          ),
                          title: Text(
                            a.activityType.isEmpty
                                ? 'Activity'
                                : a.activityType,
                            style: TextStyle(color: cs.onSurface),
                          ),
                          subtitle: Text(
                            '${a.distanceKm.toStringAsFixed(1)} km · ${a.durationSeconds}s',
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            _attachShareDraft(
                              kind: 'activity',
                              objId: a.id,
                              label: a.activityType.isEmpty
                                  ? 'Activity'
                                  : a.activityType,
                            );
                          },
                        ),
                  header('Recent workouts'),
                  if (summary?.workouts.recent.isEmpty ?? true)
                    if (logItems.isEmpty) empty('No recent workouts yet'),
                  for (final w in (summary?.workouts.recent ?? const []).take(
                    8,
                  ))
                    if (w.id.isNotEmpty)
                      ListTile(
                        leading: const Icon(
                          LucideIcons.dumbbell,
                          color: Color(0xFFA78BFA),
                        ),
                        title: Text(
                          w.workoutType.isEmpty
                              ? (w.category.isEmpty ? 'Workout' : w.category)
                              : w.workoutType,
                          style: TextStyle(color: cs.onSurface),
                        ),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          _attachShareDraft(
                            kind: 'workout',
                            objId: w.id,
                            label: w.workoutType.isEmpty
                                ? 'Workout'
                                : w.workoutType,
                          );
                        },
                      ),
                  for (final w in logItems.take(8))
                    if (((w['id'] ?? '').toString().isNotEmpty) &&
                        !(summary?.workouts.recent.any(
                              (r) => r.id == w['id']?.toString(),
                            ) ??
                            false))
                      ListTile(
                        leading: const Icon(
                          LucideIcons.dumbbell,
                          color: Color(0xFFA78BFA),
                        ),
                        title: Text(
                          (w['workout_type'] ?? w['category'] ?? 'Workout')
                              .toString(),
                          style: TextStyle(color: cs.onSurface),
                        ),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          _attachShareDraft(
                            kind: 'workout',
                            objId: w['id'].toString(),
                            label: (w['workout_type'] ?? 'Workout').toString(),
                          );
                        },
                      ),
                  header('Countdowns'),
                  if (countdowns.isEmpty)
                    empty('No countdowns yet')
                  else
                    for (final c in countdowns.take(8))
                      if (c.id.isNotEmpty)
                        ListTile(
                          leading: const Icon(
                            LucideIcons.timer,
                            color: Color(0xFFF59E0B),
                          ),
                          title: Text(
                            c.displayReason.isEmpty
                                ? (c.customReason.isEmpty
                                      ? 'Countdown'
                                      : c.customReason)
                                : c.displayReason,
                            style: TextStyle(color: cs.onSurface),
                          ),
                          subtitle: Text(
                            '${c.currentCount}/${c.targetCount} ${c.unit}',
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            _attachShareDraft(
                              kind: 'countdown',
                              objId: c.id,
                              label: c.displayReason.isEmpty
                                  ? 'Countdown'
                                  : c.displayReason,
                            );
                          },
                        ),
                  header('Routines'),
                  if (routines.isEmpty)
                    empty('No routines yet')
                  else
                    for (final r in routines.take(8))
                      ListTile(
                        leading: const Icon(
                          LucideIcons.repeat,
                          color: Color(0xFFF472B6),
                        ),
                        title: Text(
                          r.displayName.isNotEmpty
                              ? r.displayName
                              : (r.customName.isNotEmpty
                                    ? r.customName
                                    : (r.name.isNotEmpty
                                          ? r.name
                                          : r.typeLabel)),
                          style: TextStyle(color: cs.onSurface),
                        ),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          _attachShareDraft(
                            kind: 'routine',
                            objId: r.id,
                            label: r.typeLabel,
                          );
                        },
                      ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showAttachMenu() async {
    final cs = Theme.of(context).colorScheme;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: cs.surface,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                LucideIcons.paperclip,
                color: Color(0xFF38BDF8),
              ),
              title: Text(
                'Attach activity, countdown or routine',
                style: TextStyle(color: cs.onSurface),
              ),
              onTap: () => Navigator.of(sheetContext).pop('share'),
            ),
            ListTile(
              leading: const Icon(LucideIcons.image, color: Color(0xFFF472B6)),
              title: Text('GIF', style: TextStyle(color: cs.onSurface)),
              onTap: () => Navigator.of(sheetContext).pop('gif'),
            ),
            ListTile(
              leading: const Icon(LucideIcons.video, color: Color(0xFFA78BFA)),
              title: Text(
                'Sticker from video',
                style: TextStyle(color: cs.onSurface),
              ),
              onTap: () => Navigator.of(sheetContext).pop('sticker'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'share':
        await _showAttachPicker();
      case 'gif':
        await _pickGif();
      case 'sticker':
        await _pickStickerFromVideo();
    }
  }

  /// GIF attach: search the backend proxy; when unconfigured (or the search
  /// fails) fall back to a local .gif picked from the gallery.
  Future<void> _pickGif() async {
    final queryCtrl = TextEditingController();
    var configured = true;
    var results = <Map<String, dynamic>>[];
    var loading = false;
    String? error;
    if (!mounted) return;
    final cs = Theme.of(context).colorScheme;
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surface,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          Future<void> search() async {
            final q = queryCtrl.text.trim();
            setSheetState(() {
              loading = true;
              error = null;
            });
            try {
              final res = await ref
                  .read(apiClientProvider2)
                  .dio
                  .get('/feed/comments/gif-search/', queryParameters: {'q': q});
              final raw = res.data;
              final data = raw is Map ? raw['data'] : null;
              configured = data is Map
                  ? data['configured'] != false
                  : (raw is Map ? raw['configured'] != false : true);
              final list = data is Map
                  ? (data['results'] as List? ?? const [])
                  : (raw is Map
                        ? raw['results'] as List? ?? const []
                        : const []);
              results = [
                for (final e in list)
                  if (e is Map) Map<String, dynamic>.from(e),
              ];
            } catch (e) {
              error = apiErrorMessage(e, fallback: 'GIF search failed.');
              configured = false;
            } finally {
              if (context.mounted) {
                setSheetState(() => loading = false);
              }
            }
          }

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                12 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Search GIFs',
                    style: TextStyle(
                      color: cs.onSurface,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: queryCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(hintText: 'Search GIFs…'),
                    onSubmitted: (_) => search(),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: loading ? null : search,
                      child: const Text('Search'),
                    ),
                  ),
                  if (loading) const Center(child: CircularProgressIndicator()),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        error!,
                        style: TextStyle(color: cs.error, fontSize: 12),
                      ),
                    ),
                  if (!loading && !configured)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: OutlinedButton.icon(
                        icon: const Icon(LucideIcons.image),
                        label: const Text('Upload a GIF from your gallery'),
                        onPressed: () =>
                            Navigator.of(sheetContext).pop({'__local__': true}),
                      ),
                    ),
                  if (results.isNotEmpty)
                    SizedBox(
                      height: 180,
                      child: GridView.builder(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 6,
                              mainAxisSpacing: 6,
                            ),
                        itemCount: results.length,
                        itemBuilder: (_, i) {
                          final r = results[i];
                          final url =
                              (r['url'] ??
                                      r['gif_url'] ??
                                      r['preview_url'] ??
                                      '')
                                  .toString();
                          return GestureDetector(
                            onTap: url.isEmpty
                                ? null
                                : () => Navigator.of(sheetContext).pop(r),
                            child: url.isEmpty
                                ? const ColoredBox(color: Colors.black12)
                                : Image.network(
                                    url,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        const ColoredBox(color: Colors.black12),
                                  ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
    queryCtrl.dispose();
    if (!mounted || picked == null) return;
    if (picked['__local__'] == true) {
      await _pickLocalGif();
      return;
    }
    final url =
        (picked['url'] ?? picked['gif_url'] ?? picked['preview_url'] ?? '')
            .toString();
    if (url.isEmpty) return;
    setState(() {
      _media.add(
        ComposerMedia(
          path: '',
          name: 'gif.gif',
          type: 'image',
          remoteUrl: url,
          studioItemId: const Uuid().v4(),
          editMeta: {'gif': true},
        ),
      );
      if (_postType == 'text') _postType = 'photo';
    });
  }

  Future<void> _pickLocalGif() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['gif'],
    );
    final f = result.firstOrNull;
    if (f == null || !mounted) return;
    final bytes = f.path == null ? await f.xFile.readAsBytes() : null;
    if (!mounted) return;
    setState(() {
      _media.add(
        ComposerMedia(
          path: f.path ?? '',
          name: f.name,
          type: 'image',
          bytes: bytes,
          studioItemId: const Uuid().v4(),
          editMeta: {'gif': true},
        ),
      );
      if (_postType == 'text') _postType = 'photo';
    });
  }

  /// Sticker from video: pick a clip, POST it to the sticker endpoint via
  /// the feed repository multipart binding, attach the returned remote URL.
  Future<void> _pickStickerFromVideo() async {
    final file = await _picker.pickVideo(source: ImageSource.gallery);
    if (file == null || !mounted) return;
    try {
      final result = await ref
          .read(feedRepositoryProvider)
          .stickerFromVideo(File(file.path), '0', '3000');
      final data = result is Map ? result['data'] : null;
      final url = data is Map
          ? (data['media_url'] ?? data['url'] ?? '').toString()
          : (result is Map
                ? (result['media_url'] ?? result['url'] ?? '').toString()
                : '');
      if (!mounted) return;
      if (url.isEmpty) {
        _snack('Could not create a sticker from that video.');
        return;
      }
      setState(() {
        _media.add(
          ComposerMedia(
            path: '',
            name: 'sticker.webp',
            type: 'image',
            remoteUrl: url,
            studioItemId: const Uuid().v4(),
            editMeta: {'sticker': true},
          ),
        );
        if (_postType == 'text') _postType = 'photo';
      });
    } catch (e) {
      if (mounted) {
        _snack(
          apiErrorMessage(
            e,
            fallback: 'Could not create a sticker from that video.',
          ),
        );
      }
    }
  }

  // ── Destination (share drafts only) ──────────────────────────────────────

  Future<void> _pickEvidenceUrl() async {
    final controller = TextEditingController(text: _evidenceUrl);
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Evidence link'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.url,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'https://…'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value != null && mounted) setState(() => _evidenceUrl = value);
  }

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
            leading: const Icon(LucideIcons.home, color: Color(0xFF22C55E)),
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
                  color: Color(0xFFF97316),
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
                  color: Color(0xFFA78BFA),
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

  /// Reads a post id out of createPost / sharePublish envelopes defensively:
  /// canonical `{data:{id}}`, share drafts may use `{data:{post_id}}`.
  static String? _extractPostId(dynamic raw) {
    if (raw is! Map) return null;
    final data = raw['data'];
    if (data is Map) {
      final v = data['post_id'] ?? data['id'];
      if (v != null && v.toString().isNotEmpty) return v.toString();
    }
    final v = raw['post_id'] ?? raw['id'];
    return (v != null && v.toString().isNotEmpty) ? v.toString() : null;
  }

  void _resetComposer() {
    setState(() {
      _bodyController.clear();
      _pollQuestionController.clear();
      for (final c in _pollOptionControllers) {
        c.clear();
      }
      _media.clear();
      _uploadProgress.clear();
      _correctedCaption = null;
      _publishedPostId = null;
      _attachedDraftId = null;
      _attachedLabel = null;
      _attachedKind = null;
      _isSubmitting = false;
      _publishStage = '';
      _overallProgress = 0;
      _uploadStatus = '';
      _idempotencyKey = null;
      _postType = 'text';
      _mediaKind = 'image';
    });
  }

  /// Success sheet shown after a publish: animated check, View post and
  /// New post (reset) actions. View post routes to `/feed/{postId}` when an
  /// id was captured from the publish response.
  Future<void> _showPublishSuccess(String? postId) async {
    if (!mounted) return;
    setState(() {
      _publishedPostId = postId;
      _isSubmitting = false;
      _publishStage = 'done';
    });
    final cs = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: cs.surface,
      isDismissible: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 550),
                curve: Curves.elasticOut,
                builder: (_, t, child) =>
                    Transform.scale(scale: t.clamp(0.0, 1.2), child: child),
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: BuddyColors.green.withValues(alpha: 0.18),
                  ),
                  child: const Icon(
                    LucideIcons.check,
                    color: BuddyColors.green,
                    size: 36,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Post published',
                style: TextStyle(
                  color: cs.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: BuddyColors.green,
                  foregroundColor: cs.onPrimary,
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  if (postId != null && postId.isNotEmpty) {
                    context.go('/feed/$postId');
                  } else if (mounted) {
                    Navigator.of(context).pop();
                  }
                },
                child: const Text('View post'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  _resetComposer();
                },
                child: const Text('New post'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitPost() async {
    if (!_canPost || _isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _publishedPostId = null;
      _publishStage = '';
    });

    final body = _bodyController.text.trim();
    final data = <String, dynamic>{
      'post_type': _postType,
      'body': body,
      'visibility': _visibility,
      'content_rating': 'general',
    };
    int publishedMediaCount = 0;
    String? publishedSoundId;
    var queueLocalMedia = <ComposerMedia>[];
    if (_gymTag != null) {
      data['gym_tag'] = _gymTag;
      data['gym'] = _gymTag;
    }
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
      // text / photo / video. Remote items (GIF search results, stickers
      // cut server-side) never touch local upload: they travel as plain
      // media_urls like the long_video branch, or as structured entries
      // appended to the uploaded media JSON when locals also exist.
      final remoteItems = _media
          .where(
            (m) =>
                m.remoteUrl != null &&
                m.remoteUrl!.isNotEmpty &&
                m.path.isEmpty,
          )
          .toList();
      final localItems = _media.where((m) => !remoteItems.contains(m)).toList();
      queueLocalMedia = localItems;
      final uploadable =
          localItems.isNotEmpty &&
          !localItems.any((m) => m.type == 'file' || m.type == 'document');
      data['comments_disabled'] = '${!_commentsEnabled}';
      if (remoteItems.isNotEmpty && localItems.isEmpty) {
        data['media_urls'] = remoteItems.map((m) => m.remoteUrl!).toList();
        publishedMediaCount = remoteItems.length;
      }
      var mediaJson = const <Map<String, dynamic>>[];
      if (uploadable) {
        mediaJson = await _uploadMediaViaCloudinary();
        if (!mounted) return;
      }
      if (mediaJson.isNotEmpty) {
        // Direct Cloudinary upload succeeded — submit the media JSON,
        // with remote GIF/sticker entries appended as plain-url items.
        final entries = <Map<String, dynamic>>[
          ...mediaJson,
          for (final m in remoteItems)
            <String, dynamic>{
              'url': m.remoteUrl,
              'media_type': m.type == 'video' ? 'video' : 'image',
              if (m.editMeta != null && m.editMeta!.isNotEmpty)
                'edit_meta': m.editMeta,
            },
        ];
        data['media'] = jsonEncode(entries);
        publishedMediaCount = entries.length;
        publishedSoundId = _media
            .map((m) => m.soundId)
            .firstWhere((s) => s != null, orElse: () => null);
      } else if (localItems.isNotEmpty) {
        // Legacy multipart fallback (sign unavailable / upload failed) for
        // locals only; remote urls ride along as media_urls.
        data['media'] = localItems.map(_fileToMultipart).toList();
        if (remoteItems.isNotEmpty) {
          data['media_urls'] = remoteItems.map((m) => m.remoteUrl!).toList();
        }
      }
    }

    try {
      if (widget.communityId != null && widget.communityId!.isNotEmpty) {
        String mediaUrl = '';
        if (_media.isNotEmpty) {
          mediaUrl = _media.first.path;
        }
        final queued = await ref
            .read(communityFeedProvider(widget.communityId!).notifier)
            .createPost(
              body,
              mediaUrl: mediaUrl,
              isPersonalExperience: _personalExperience,
              evidenceLinks: _evidenceUrl.trim().isEmpty
                  ? const []
                  : [_evidenceUrl.trim()],
            );
        widget.onPostCreated?.call();
        if (mounted) {
          if (queued) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Saved offline — your post will publish when you reconnect.',
                ),
              ),
            );
          }
          Navigator.of(context).pop();
        }
        return;
      }

      final repo = ref.read(feedRepositoryProvider);
      // Prepared share drafts (countdown/activity/routine) publish through
      // the share endpoint so the post carries the live source link and
      // real metrics — the generic create path would lose both.
      if (_attachedDraftId != null) {
        final shareRaw = await ref
            .read(analyticsRepositoryProvider)
            .sharePublish(_attachedDraftId!, {
              'body': body,
              'visibility': _visibility,
              'gym_id': _gymTag ?? '',
              'community_slug': _communitySlug ?? '',
              'tags': const <String>[],
            });
        final sharePostId = _extractPostId(shareRaw);
        try {
          await repo.deleteDraft(_attachedDraftId!);
        } catch (_) {}
        _attachedDraftId = null;
        ref.invalidate(feedProvider);
        widget.onPostCreated?.call();
        await _showPublishSuccess(sharePostId);
        return;
      }
      // Same key on every retry: the backend returns the original post instead
      // of duplicating it if the first request succeeded but the response was lost.
      _idempotencyKey ??= 'flutter-${DateTime.now().microsecondsSinceEpoch}';
      final raw = await repo.createPost(data, idempotencyKey: _idempotencyKey);
      final createdPostId = _extractPostId(raw);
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
      await _showPublishSuccess(createdPostId ?? post.id);
    } catch (e) {
      // Offline: park the post in the outbox (files copied to owned storage)
      // and show it pending in the feed with a clock. The generic create
      // path only — community posts and prepared share drafts post through
      // their own endpoints and keep their inline errors.
      if (_attachedDraftId != null &&
          e is dio.DioException &&
          isRetryableOutboxError(e) &&
          await _queueShareOffline(body)) {
        if (!mounted) return;
        setState(() {
          _isSubmitting = false;
          _publishStage = '';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Saved offline — your post will publish when you reconnect.',
            ),
          ),
        );
        widget.onPostCreated?.call();
        Navigator.of(context).pop();
        return;
      }
      final genericPath =
          (widget.communityId == null || widget.communityId!.isEmpty) &&
          _attachedDraftId == null;
      if (genericPath &&
          e is dio.DioException &&
          isRetryableOutboxError(e) &&
          await _queuePostOffline(data, queueLocalMedia)) {
        if (!mounted) return;
        setState(() {
          _isSubmitting = false;
          _publishStage = '';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Saved offline — your post will publish when you reconnect.',
            ),
          ),
        );
        widget.onPostCreated?.call();
        Navigator.of(context).pop();
        return;
      }
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _publishStage = '';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(apiErrorMessage(e, fallback: 'Failed to create post.')),
        ),
      );
    }
  }

  /// Persist a failed-offline post to the outbox and insert its pending
  /// (clock) copy at the top of the feed.
  Future<bool> _queuePostOffline(
    Map<String, dynamic> data,
    List<ComposerMedia> localMedia,
  ) async {
    try {
      return await _queuePostOfflineInner(data, localMedia);
    } catch (_) {
      // Storage refused too — fall back to the inline publish error.
      return false;
    }
  }

  Future<bool> _queuePostOfflineInner(
    Map<String, dynamic> data,
    List<ComposerMedia> localMedia,
  ) async {
    final ownerId = ref.read(authProvider).user?.id;
    if (ownerId == null) return false;
    _idempotencyKey ??= 'flutter-${DateTime.now().microsecondsSinceEpoch}';
    final body = <String, dynamic>{
      for (final entry in data.entries)
        if (entry.key != 'media' || entry.value is String)
          entry.key: entry.value,
      'client_request_id': _idempotencyKey,
    };
    final mediaStore = ref.read(offlineMediaStoreProvider);
    final paths = <String>[];
    // Files only ride along on the legacy multipart path. When Cloudinary
    // already uploaded them, the media JSON in the body carries the URLs.
    final localToQueue = data['media'] is List
        ? localMedia
        : const <ComposerMedia>[];
    for (final item in localToQueue) {
      if (item.path.isNotEmpty) {
        paths.add(await mediaStore.persist(item.path, filename: item.name));
      } else if (item.bytes != null && item.bytes!.isNotEmpty) {
        paths.add(await mediaStore.persistBytes(item.bytes!, item.name));
      }
    }
    if (paths.isNotEmpty) body['_file_field'] = 'media';
    await ref
        .read(outboxStoreProvider)
        .add(
          ownerId: ownerId,
          kind: 'post.create',
          method: 'POST',
          path: '/feed/create/',
          body: body,
          filePaths: paths,
          dedupeKey: 'post.create:$_idempotencyKey',
        );
    await ref.read(offlineSyncServiceProvider).refreshCount(ownerId);
    _insertPendingPost(
      key: _idempotencyKey!,
      bodyText: '${body['body'] ?? ''}',
      mediaUrls: [
        if (body['media_urls'] is List)
          for (final u in body['media_urls'] as List) '$u',
      ],
    );
    return true;
  }

  /// Insert the pending (clock) copy of a queued post at the top of the feed.
  void _insertPendingPost({
    required String key,
    required String bodyText,
    List<String> mediaUrls = const [],
  }) {
    final auth = ref.read(authProvider);
    final optimistic = Post.fromJson({
      'id': 'client:$key',
      'post_type': _postType,
      'body': bodyText,
      'author_data': {
        'user_id': auth.user?.id ?? '',
        'username': auth.profile?.username ?? '',
        'display_name': auth.profile?.displayName ?? 'You',
        'avatar_url': auth.profile?.avatarUrl ?? '',
      },
      'media_urls': mediaUrls,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
    ref.read(feedProvider.notifier).addPostToTop(optimistic);
  }

  /// Queue a prepared share draft's publish (plus its draft cleanup) for
  /// replay when connectivity returns.
  Future<bool> _queueShareOffline(String body) async {
    try {
      final draftId = _attachedDraftId;
      final ownerId = ref.read(authProvider).user?.id;
      if (draftId == null || ownerId == null) return false;
      final store = ref.read(outboxStoreProvider);
      await store.add(
        ownerId: ownerId,
        kind: 'share.publish',
        method: 'POST',
        path: '/analytics/share/draft/$draftId/publish/',
        body: {
          'body': body,
          'visibility': _visibility,
          'gym_id': _gymTag ?? '',
          'community_slug': _communitySlug ?? '',
          'tags': const <String>[],
        },
        dedupeKey: 'share.publish:$draftId',
      );
      await store.add(
        ownerId: ownerId,
        kind: 'share.draft_delete',
        method: 'DELETE',
        path: '/feed/drafts/$draftId/',
        dedupeKey: 'share.draft_delete:$draftId',
      );
      await ref.read(offlineSyncServiceProvider).refreshCount(ownerId);
      _insertPendingPost(key: 'share-$draftId', bodyText: body);
      _attachedDraftId = null;
      return true;
    } catch (_) {
      return false;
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
          content: Text(
            apiErrorMessage(e, fallback: 'Caption correction failed.'),
          ),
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
        // Remote GIF/sticker items are appended by the caller as plain-url
        // media entries — never sent through the local uploader.
        if (m.remoteUrl != null && m.remoteUrl!.isNotEmpty && m.path.isEmpty) {
          continue;
        }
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
          _preselectedGymName != null
              ? 'Post as $_preselectedGymName'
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
      bottomNavigationBar: _buildPublishStepper(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_preselectedGymName != null) ...[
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
                      _preselectedGymName!,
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
            if (_attachedDraftId != null) ...[
              _buildAttachedChip(),
              const SizedBox(height: 8),
            ],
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
            if (_attachedDraftId != null)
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
            if (_communitySlug != null ||
                (widget.communityId ?? '').isNotEmpty) ...[
              _buildOptionTile(
                Icons.favorite_border,
                _personalExperience
                    ? 'Personal experience: disclosed'
                    : 'Disclose personal experience',
                _personalExperience ? LucideIcons.checkCircle : null,
                () =>
                    setState(() => _personalExperience = !_personalExperience),
              ),
              _buildOptionTile(
                Icons.link,
                _evidenceUrl.isEmpty
                    ? 'Add evidence link'
                    : 'Evidence: $_evidenceUrl',
                null,
                _pickEvidenceUrl,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 4-step publish timeline pinned in the footer: Details → Media →
  /// Uploading (with %) → Done. Completed steps show a check.
  Widget _buildPublishStepper() {
    final cs = Theme.of(context).colorScheme;
    final int currentStep;
    if (_publishedPostId != null || _publishStage == 'done') {
      currentStep = 3;
    } else if (_isSubmitting && _publishStage == 'uploading') {
      currentStep = 2;
    } else if (_isSubmitting) {
      currentStep = 1;
    } else {
      currentStep = 0;
    }
    const labels = ['Details', 'Media', 'Uploading', 'Done'];
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        decoration: BoxDecoration(
          color: cs.surface,
          border: Border(top: BorderSide(color: cs.outlineVariant)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                for (var i = 0; i < labels.length; i++) ...[
                  if (i > 0)
                    Expanded(
                      child: Container(
                        height: 2,
                        color: i <= currentStep
                            ? BuddyColors.green
                            : cs.outlineVariant,
                      ),
                    ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < currentStep || currentStep == 3 && i == 3
                              ? BuddyColors.green
                              : i == currentStep
                              ? BuddyColors.green.withValues(alpha: 0.25)
                              : cs.surfaceContainerHighest,
                          border: Border.all(
                            color: i <= currentStep
                                ? BuddyColors.green
                                : cs.outlineVariant,
                          ),
                        ),
                        child: i < currentStep || (currentStep == 3 && i == 3)
                            ? const Icon(
                                LucideIcons.check,
                                size: 14,
                                color: Colors.white,
                              )
                            : Center(
                                child: Text(
                                  '${i + 1}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: i == currentStep
                                        ? BuddyColors.green
                                        : cs.onSurfaceVariant,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        labels[i],
                        style: TextStyle(
                          fontSize: 10,
                          color: i == currentStep
                              ? cs.onSurface
                              : cs.onSurfaceVariant,
                          fontWeight: i == currentStep
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
            if (_isSubmitting && _publishStage == 'uploading')
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _overallProgress,
                          minHeight: 4,
                          backgroundColor: cs.surfaceContainerHighest,
                          color: BuddyColors.green,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${(_overallProgress * 100).round()}%',
                      style: const TextStyle(
                        color: BuddyColors.green,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttachedChip() {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            _attachedKind == 'countdown'
                ? LucideIcons.timer
                : _attachedKind == 'routine'
                ? LucideIcons.repeat
                : LucideIcons.activity,
            color: BuddyColors.green,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Attached: ${_attachedLabel ?? _attachedKind ?? 'item'}',
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: 'Detach',
            icon: Icon(LucideIcons.x, color: cs.onSurfaceVariant, size: 18),
            onPressed: _detachAttached,
          ),
        ],
      ),
    );
  }

  /// Grammar diff preview: original struck-through grey vs corrected
  /// green-tinted, with Apply / Dismiss.
  Widget _buildCorrectionCard() {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BuddyColors.green.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Suggested correction',
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _bodyController.text.trim(),
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontSize: 14,
              decoration: TextDecoration.lineThrough,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: BuddyColors.green.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _correctedCaption!,
              style: TextStyle(color: cs.onSurface, fontSize: 14),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => setState(() => _correctedCaption = null),
                child: const Text('Dismiss'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: BuddyColors.green,
                  foregroundColor: cs.onPrimary,
                ),
                onPressed: _applyCorrectedCaption,
                child: const Text('Apply'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTypeSelector() {
    final types = [
      ('text', LucideIcons.type, 'Text', const Color(0xFF38BDF8)),
      ('photo', LucideIcons.image, 'Photo', const Color(0xFFA78BFA)),
      ('video', LucideIcons.video, 'Video', const Color(0xFFF472B6)),
      ('poll', LucideIcons.barChart3, 'Poll', const Color(0xFFF59E0B)),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: types.map((t) {
          final isActive = _postType == t.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              avatar: Icon(
                t.$2,
                size: 16,
                color: isActive ? Colors.white : t.$4,
              ),
              label: Text(t.$3),
              selected: isActive,
              onSelected: (_) => setState(() {
                _postType = t.$1;
                if (t.$1 == 'photo') _mediaKind = 'image';
                if (t.$1 == 'video') _mediaKind = 'video';
              }),
              selectedColor: t.$4,
              backgroundColor: BuddyColors.surfaceRaised,
              labelStyle: TextStyle(
                color: isActive
                    ? Colors.white
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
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
              tooltip: 'Attach activity, countdown, routine, GIF or sticker',
              icon: Icon(
                LucideIcons.paperclip,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                size: 20,
              ),
              onPressed: _showAttachMenu,
            ),
            IconButton(
              tooltip: 'Add emoji',
              icon: const Icon(
                Icons.emoji_emotions_outlined,
                color: BuddyColors.green,
                size: 20,
              ),
              onPressed: () async {
                final emoji = await showEmojiMultiPickerSheet(context);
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
          ],
        ),
        if (_correctedCaption != null && _correctedCaption!.isNotEmpty) ...[
          const SizedBox(height: 10),
          _buildCorrectionCard(),
        ],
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
    if (m.remoteUrl != null && m.remoteUrl!.isNotEmpty && m.path.isEmpty) {
      preview = Image.network(
        m.remoteUrl!,
        width: 100,
        height: 100,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fileThumb(m),
      );
    } else if (m.type == 'image') {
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
