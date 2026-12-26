import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/auth/auth_provider.dart';
import '../../../../core/offline/log_sync.dart';
import '../../../../core/offline/offline_providers.dart';
import '../../../../core/offline/offline_sync.dart' show isRetryableOutboxError;
import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/analytics.dart';
import '../../../../data/repositories/analytics_repository.dart';
import '../../../../shared/widgets/unified_share_sheet.dart';
import '../providers/analytics_provider.dart';
import '../utils/activity_dates.dart';
import '../utils/activity_share_card.dart';
import '../utils/analytics_format.dart';
import '../utils/analytics_share.dart';
import '../utils/share_draft_sheet.dart';
import 'package:buddy_up_flutter/features/together/buddy_multi_picker.dart';
import 'activity_capture_sheet.dart';
import 'activity_route_map.dart';
import 'activity_tile.dart';

/// Provenance link keys -> chip labels. Labels only: the detail sheet does
/// not resolve/navigate the linked rows.
const Map<String, String> _provenanceLabels = {
  'routine_id': 'Routine',
  'training_programme_purchase_id': 'Programme',
  'programme_activity_key': 'Programme activity',
  'async_programme_id': 'Async programme',
  'async_programme_week': 'Async programme week',
  'booking_session_id': 'Booking session',
  'meal_plan_purchase_id': 'Meal plan',
  'together_session_id': 'Together session',
  'programme_id': 'Programme',
};

List<String> provenanceLabels(Map<String, dynamic>? provenance) {
  if (provenance == null || provenance.isEmpty) return const [];
  final labels = <String>[];
  void collect(Map<dynamic, dynamic> map) {
    for (final key in _provenanceLabels.keys) {
      if (map.containsKey(key) &&
          map[key] != null &&
          '${map[key]}'.isNotEmpty) {
        labels.add(_provenanceLabels[key]!);
      }
    }
  }

  collect(provenance);
  final links = provenance['links'];
  if (links is Map) collect(links);
  return labels.toSet().toList();
}

/// Opens the activity detail sheet: metrics, route map, provenance chips
/// and the captured highlights grid (photo / video / voice playback,
/// add + delete own highlights).
Future<void> showActivityDetailSheet(
  BuildContext context,
  ActivityRecent activity,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => ActivityDetailSheet(activity: activity),
  );
}

class ActivityDetailSheet extends ConsumerStatefulWidget {
  const ActivityDetailSheet({super.key, required this.activity});

  final ActivityRecent activity;

  @override
  ConsumerState<ActivityDetailSheet> createState() =>
      _ActivityDetailSheetState();
}

class _ActivityDetailSheetState extends ConsumerState<ActivityDetailSheet> {
  List<ActivityHighlight> _highlights = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<ActivityHighlight>> _localHighlights(String activityId) async {
    final ownerId = ref.read(authProvider).user?.id;
    if (ownerId == null) return const [];
    final idMap = await ref.read(outboxStoreProvider).idMap();
    final records = await ref
        .read(localMediaLogStoreProvider)
        .recordsFor(
          ownerId,
          'activity_highlight',
          activityId,
          idMap: idMap,
        );
    return [
      for (final record in records)
        ActivityHighlight(
          id: record.serverId.isNotEmpty
              ? record.serverId
              : 'client:${record.clientId}',
          activityId: activityId,
          kind: record.kind,
          fileUrl: record.filePath,
          caption: record.caption,
          durationMs: record.durationMs,
          capturedAt: record.capturedAtIso,
          clientId: record.clientId,
        ),
    ];
  }

  List<ActivityHighlight> _mergeLocal(
    List<ActivityHighlight> server,
    List<ActivityHighlight> locals,
  ) {
    final serverClientIds = {
      for (final h in server)
        if (h.clientId.isNotEmpty) h.clientId,
    };
    final fresh = [
      for (final h in locals)
        if (!serverClientIds.contains(h.clientId)) h,
    ];
    return [...fresh, ...server];
  }

  Future<void> _load() async {
    final id = widget.activity.id;
    if (id.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final raw = await ref
          .read(analyticsRepositoryProvider)
          .getActivityHighlights(id);
      if (!mounted) return;
      final locals = await _localHighlights(id);
      if (!mounted) return;
      setState(() {
        _highlights = _mergeLocal(parseActivityHighlights(raw), locals);
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      final locals = await _localHighlights(id);
      if (!mounted) return;
      setState(() {
        _highlights = locals;
        _loading = false;
        _error = locals.isEmpty ? 'Could not load highlights.' : null;
      });
    }
  }

  Future<void> _addHighlight() async {
    final id = widget.activity.id;
    if (id.isEmpty || _busy) return;
    final captured = await showActivityCaptureSheet(context);
    if (captured == null || !mounted) return;
    setState(() => _busy = true);
    final uploadClientId = const Uuid().v4();
    final ownerId = ref.read(authProvider).user?.id;
    if (captured.syncMode == LogSyncMode.offline && ownerId != null) {
      final record = await ref
          .read(mediaOutboxQueuerProvider)
          .saveLocalOnly(
            ownerId: ownerId,
            targetType: 'activity_highlight',
            targetId: id,
            kind: captured.kind,
            filePath: captured.filePath,
            clientId: uploadClientId,
            durationMs: captured.durationMs,
            capturedAtIso: DateTime.now().toUtc().toIso8601String(),
          );
      if (!mounted) return;
      if (record != null) {
        setState(() {
          _highlights = [
            ActivityHighlight(
              id: 'client:$uploadClientId',
              activityId: id,
              kind: captured.kind,
              fileUrl: record.filePath,
              durationMs: captured.durationMs,
              clientId: uploadClientId,
            ),
            ..._highlights,
          ];
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Saved on this device only — it never uploads.'),
          ),
        );
      }
      setState(() => _busy = false);
      return;
    }
    try {
      final raw = await ref
          .read(analyticsRepositoryProvider)
          .uploadActivityHighlight(
            id,
            captured.filePath,
            captured.kind,
            durationMs: captured.durationMs,
            capturedAt: DateTime.now().toUtc().toIso8601String(),
            clientId: uploadClientId,
          );
      if (captured.syncMode == LogSyncMode.hybrid && ownerId != null) {
        final record = await ref
            .read(mediaOutboxQueuerProvider)
            .saveLocalOnly(
              ownerId: ownerId,
              targetType: 'activity_highlight',
              targetId: id,
              kind: captured.kind,
              filePath: captured.filePath,
              clientId: uploadClientId,
              durationMs: captured.durationMs,
              capturedAtIso: DateTime.now().toUtc().toIso8601String(),
              mode: LogSyncMode.hybrid,
            );
        final data = raw is Map ? raw['data'] : null;
        if (record != null && data is Map && data['id'] != null) {
          await ref
              .read(localMediaLogStoreProvider)
              .markSynced(uploadClientId, '${data['id']}');
        }
      }
      await _load();
    } catch (e) {
      if (mounted && isRetryableOutboxError(e)) {
        final queued = await ref
            .read(mediaOutboxQueuerProvider)
            .queue(
              ownerId: ref.read(authProvider).user?.id,
              kind: 'activity.highlight',
              path: '/analytics/activities/$id/highlights/',
              filePath: captured.filePath,
              fields: {
                'kind': captured.kind,
                'duration_ms': captured.durationMs?.toString(),
                'captured_at': DateTime.now().toUtc().toIso8601String(),
                'client_id': uploadClientId,
              },
              clientId: uploadClientId,
              mode: captured.syncMode,
              targetType: 'activity_highlight',
              targetId: id,
              durationMs: captured.durationMs,
              capturedAtIso: DateTime.now().toUtc().toIso8601String(),
            );
        if (mounted && queued) {
          setState(() {
            _highlights = [
              ActivityHighlight(
                id: 'client:$uploadClientId',
                activityId: id,
                kind: captured.kind,
                fileUrl: captured.filePath,
                durationMs: captured.durationMs,
                clientId: uploadClientId,
              ),
              ..._highlights,
            ];
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Saved offline — it will upload when you reconnect.',
              ),
            ),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save that highlight.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _doTogether() async {
    final a = widget.activity;
    final picked = await showBuddyMultiPicker(
      context: context,
      ref: ref,
      title: 'Do this together',
    );
    if (picked.isEmpty || !mounted) return;
    final dio = ref.read(apiClientProvider12).dio;
    var sent = 0;
    for (final username in picked) {
      try {
        await dio.post(
          '/profiles/$username/ping/',
          data: {
            'message':
                'Join me for ${activityTypeLabel(a.activityType).toLowerCase()} — same again together?',
            'target_type': 'activity',
            'target_id': a.id,
          },
        );
        sent++;
      } catch (_) {
        // Per-buddy failures (throttle/not buddies) surface in the summary.
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent > 0
              ? 'Pinged $sent ${sent == 1 ? 'buddy' : 'buddies'} — replies land in Together.'
              : 'Could not ping those buddies.',
        ),
      ),
    );
  }

  Future<void> _share(BuildContext anchor) async {
    final a = widget.activity;
    final label = activityTypeLabel(a.activityType);
    final profile = ref.read(authProvider).profile;
    final preview = buildShareText(
      ShareFacts(
        label: label,
        durationMinutes: (a.durationSeconds / 60).round(),
        distanceKm: a.distanceKm,
        calories: a.caloriesBurned,
      ),
    );
    final highlightOptions = [
      for (final h in _highlights.where(
        (h) => h.kind == 'photo' && h.fileUrl.isNotEmpty,
      ))
        ShareHighlightOption(
          label: h.caption.isNotEmpty
              ? h.caption
              : (h.exercise.isNotEmpty ? h.exercise : 'Highlight'),
          filePath: h.fileUrl,
          thumbnail: h.displayUrl,
        ),
    ];

    Future<File?> renderCard(ShareCardOptions options) =>
        ActivityShareCardRenderer().render(
          a,
          label,
          options: options,
          authorName: profile?.displayName ?? '',
          username: profile?.username ?? '',
          avatarUrl: profile?.avatarUrl.isNotEmpty == true
              ? profile!.avatarUrl
              : null,
        );

    await showUnifiedShareSheet(
      context: context,
      title: 'Share activity',
      previewText: preview,
      initialCaption: preview,
      captionHint: 'Say something about this activity…',
      buildCard: () => renderCard(const ShareCardOptions()),
      buildCardWithOptions: renderCard,
      highlightOptions: highlightOptions.isEmpty ? null : highlightOptions,
      routeAvailable: a.route.length >= 2,
      onBuddyUp: ({required visibility, required caption}) {
        if (a.id.isEmpty) return Future<String?>.value(null);
        return prepareShareDraft(
          ref.read(analyticsRepositoryProvider),
          kind: 'activity',
          objId: a.id,
          visibility: visibility,
          body: caption,
        );
      },
      sharePositionOrigin: shareOriginFor(anchor),
    );
  }

  Future<void> _deleteHighlight(ActivityHighlight highlight) async {
    final id = widget.activity.id;
    if (id.isEmpty || highlight.id.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(analyticsRepositoryProvider)
          .deleteActivityHighlight(id, highlight.id);
      if (!mounted) return;
      setState(() {
        _highlights = _highlights.where((h) => h.id != highlight.id).toList();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not remove that highlight.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final a = widget.activity;
    final labels = provenanceLabels(a.provenance);
    final hasId = a.id.isNotEmpty;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  activityTypeIcon(a.activityType),
                  color: buddyGreenText(context),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    activityTypeLabel(a.activityType),
                    style: TextStyle(
                      color: cs.onSurface,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                _metric('Date', formatActivityWhen(a.startedAt)),
                _metric(
                  'Distance',
                  '${formatNumber(a.distanceKm, decimals: 2)} km',
                ),
                _metric('Duration', formatDuration(a.durationSeconds)),
                if (a.avgPace != null)
                  _metric('Avg pace', formatPace(a.avgPace)),
                if (a.caloriesBurned != null)
                  _metric('Calories', '${formatNumber(a.caloriesBurned)} kcal'),
                if (a.steps > 0)
                  _metric('Steps', formatNumber(a.steps.toDouble())),
                if (a.highlightsCount > 0)
                  _metric('Highlights', '${a.highlightsCount}'),
                if (a.source.isNotEmpty) _metric('Source', titleCase(a.source)),
              ],
            ),
            if (a.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                a.notes,
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
              ),
            ],
            if (labels.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final label in labels)
                    Chip(
                      label: Text(label, style: const TextStyle(fontSize: 11)),
                      avatar: const Icon(Icons.link, size: 14),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _doTogether,
                    icon: const Icon(Icons.handshake_outlined, size: 18),
                    label: const Text('Do together'),
                  ),
                  Builder(
                    builder: (anchor) => FilledButton.tonalIcon(
                      onPressed: _busy ? null : () => _share(anchor),
                      icon: const Icon(Icons.share_outlined, size: 18),
                      label: const Text('Share'),
                    ),
                  ),
                ],
              ),
            ),
            if (a.route.isNotEmpty) ...[
              const SizedBox(height: 16),
              ActivityRouteMap(route: a.route, height: 180),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Highlights',
                    style: TextStyle(
                      color: cs.onSurface,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (hasId)
                  FilledButton.icon(
                    onPressed: _busy ? null : _addHighlight,
                    icon: _busy
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.add_a_photo_outlined, size: 16),
                    label: const Text('Add highlight'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (!hasId)
              Text(
                'Highlights are available for saved activities once they sync.',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              )
            else if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (_error != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _error!,
                    style: TextStyle(color: cs.error, fontSize: 12),
                  ),
                  TextButton(onPressed: _load, child: const Text('Retry')),
                ],
              )
            else if (_highlights.isEmpty)
              Text(
                'No highlights yet. Capture the first moment with Add highlight.',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 0.85,
                ),
                itemCount: _highlights.length,
                itemBuilder: (_, i) => _HighlightTile(
                  highlight: _highlights[i],
                  onDelete: () => _deleteHighlight(_highlights[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11)),
        Text(
          value,
          style: TextStyle(
            color: cs.onSurface,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _HighlightTile extends StatelessWidget {
  const _HighlightTile({required this.highlight, required this.onDelete});

  final ActivityHighlight highlight;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ColoredBox(
            color: cs.surfaceContainerHighest,
            child: _HighlightMedia(highlight: highlight),
          ),
        ),
        Positioned(
          top: 2,
          right: 2,
          child: IconButton(
            icon: const Icon(Icons.delete_outline, size: 18),
            tooltip: 'Remove highlight',
            color: Colors.white,
            style: IconButton.styleFrom(
              backgroundColor: Colors.black.withValues(alpha: 0.45),
            ),
            onPressed: onDelete,
          ),
        ),
        if (highlight.caption.isNotEmpty)
          Positioned(
            left: 6,
            right: 6,
            bottom: 6,
            child: Text(
              highlight.caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                shadows: [Shadow(color: Colors.black, blurRadius: 4)],
              ),
            ),
          ),
      ],
    );
  }
}

class _HighlightMedia extends StatelessWidget {
  const _HighlightMedia({required this.highlight});

  final ActivityHighlight highlight;

  @override
  Widget build(BuildContext context) {
    switch (highlight.kind) {
      case 'video':
        return _HighlightVideo(url: highlight.fileUrl);
      case 'voice':
      case 'audio':
        return _HighlightAudio(highlight: highlight);
      case 'photo':
      default:
        if (highlight.fileUrl.isEmpty) {
          return const Center(child: Icon(Icons.image_not_supported_outlined));
        }
        final url = highlight.displayUrl;
        final isLocalPath =
            url.startsWith('/') || url.startsWith('file://');
        if (isLocalPath) {
          return Image.file(
            File(url.startsWith('file://') ? Uri.parse(url).toFilePath() : url),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                const Center(child: Icon(Icons.broken_image_outlined)),
          );
        }
        return Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              const Center(child: Icon(Icons.broken_image_outlined)),
        );
    }
  }
}

/// Lazy inline video (media_kit, same engine as the feed): poster/play
/// affordance until tapped, then plays.
class _HighlightVideo extends StatefulWidget {
  const _HighlightVideo({required this.url});

  final String url;

  @override
  State<_HighlightVideo> createState() => _HighlightVideoState();
}

class _HighlightVideoState extends State<_HighlightVideo> {
  Player? _player;
  VideoController? _controller;
  bool _started = false;
  bool _playing = false;
  StreamSubscription<bool>? _playingSub;

  @override
  void dispose() {
    _playingSub?.cancel();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_started || widget.url.isEmpty) return;
    final player = Player();
    _player = player;
    _controller = VideoController(player);
    _playingSub = player.stream.playing.listen((playing) {
      if (mounted) setState(() => _playing = playing);
    });
    await player.open(Media(widget.url), play: true);
    if (mounted) setState(() => _started = true);
  }

  void _toggle() {
    final player = _player;
    if (player == null) {
      _start();
    } else if (_playing) {
      player.pause();
    } else {
      player.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_started && controller != null) {
      return GestureDetector(
        onTap: _toggle,
        child: Video(controller: controller, controls: NoVideoControls),
      );
    }
    return GestureDetector(
      onTap: _start,
      child: const Center(
        child: Icon(Icons.play_circle_outline, color: Colors.white70, size: 40),
      ),
    );
  }
}

/// Voice-note playback (media_kit Player, mirroring the chat voice bubble).
class _HighlightAudio extends StatefulWidget {
  const _HighlightAudio({required this.highlight});

  final ActivityHighlight highlight;

  @override
  State<_HighlightAudio> createState() => _HighlightAudioState();
}

class _HighlightAudioState extends State<_HighlightAudio> {
  Player? _player;
  bool _playing = false;
  bool _loading = false;
  StreamSubscription<bool>? _playingSub;

  @override
  void dispose() {
    _playingSub?.cancel();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_loading || widget.highlight.fileUrl.isEmpty) return;
    if (_player != null) {
      if (_playing) {
        await _player!.pause();
      } else {
        await _player!.play();
      }
      return;
    }
    setState(() => _loading = true);
    final player = Player();
    _playingSub = player.stream.playing.listen((playing) {
      if (mounted) setState(() => _playing = playing);
    });
    await player.setVolume(100);
    await player.open(Media(widget.highlight.fileUrl), play: true);
    if (!mounted) {
      await player.dispose();
      return;
    }
    setState(() {
      _player = player;
      _loading = false;
    });
  }

  String get _durationLabel {
    final ms = widget.highlight.durationMs;
    if (ms == null) return '';
    final secs = ms ~/ 1000;
    return '${(secs ~/ 60).toString().padLeft(2, '0')}:${(secs % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _toggle,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_loading)
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(
                _playing ? Icons.pause_circle_filled : Icons.play_circle_filled,
                size: 36,
                color: buddyGreenText(context),
              ),
            if (_durationLabel.isNotEmpty)
              Text(_durationLabel, style: const TextStyle(fontSize: 10)),
          ],
        ),
      ),
    );
  }
}
