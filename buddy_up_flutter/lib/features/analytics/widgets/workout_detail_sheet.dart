import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/auth/auth_provider.dart';
import '../../../../core/offline/log_sync.dart';
import '../../../../core/offline/offline_providers.dart';
import '../../../../core/offline/offline_sync.dart' show isRetryableOutboxError;
import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/analytics.dart';
import '../../../../data/repositories/analytics_repository.dart';
import '../../../../shared/widgets/post_share_card.dart';
import '../../../../shared/widgets/unified_share_sheet.dart';
import '../../together/buddy_multi_picker.dart';
import '../providers/analytics_provider.dart';
import '../utils/activity_dates.dart';
import '../utils/analytics_format.dart';
import '../utils/analytics_share.dart';
import '../utils/share_draft_sheet.dart';
import 'activity_capture_sheet.dart';
import 'activity_detail_sheet.dart' show provenanceLabels;

/// Opens the workout detail sheet: metrics, provenance chips, captured
/// highlights (photo/video/voice with add + delete), Share and
/// Do-together pings.
///
/// [WorkoutRecent] (summary rows) carries no id, sets or provenance, so
/// callers that resolved a full workout row pass [workoutId] + [raw]
/// (the `GET /analytics/workouts/` row) to unlock highlights, sharing
/// and pings; without them the sheet still renders the summary metrics
/// and explains that highlights need a synced workout id.
Future<void> showWorkoutDetailSheet(
  BuildContext context,
  WorkoutRecent workout, {
  String workoutId = '',
  Map<String, dynamic>? raw,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) =>
        WorkoutDetailSheet(workout: workout, workoutId: workoutId, raw: raw),
  );
}

class WorkoutDetailSheet extends ConsumerStatefulWidget {
  const WorkoutDetailSheet({
    super.key,
    required this.workout,
    this.workoutId = '',
    this.raw,
  });

  final WorkoutRecent workout;
  final String workoutId;
  final Map<String, dynamic>? raw;

  @override
  ConsumerState<WorkoutDetailSheet> createState() => _WorkoutDetailSheetState();
}

class _WorkoutDetailSheetState extends ConsumerState<WorkoutDetailSheet> {
  List<ActivityHighlight> _highlights = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  String get _workoutId {
    if (widget.workoutId.isNotEmpty) return widget.workoutId;
    return (widget.raw?['id'] ?? '').toString();
  }

  bool get _hasId => _workoutId.isNotEmpty;

  Map<String, dynamic> get _payload {
    final raw = widget.raw;
    if (raw != null && raw.isNotEmpty) return raw;
    final w = widget.workout;
    return <String, dynamic>{
      'exercise': w.exercise,
      'workout_type': w.workoutType,
      'duration_minutes': w.durationMinutes,
      'calories_burned': ?w.caloriesBurned,
    };
  }

  String get _title {
    final w = widget.workout;
    if (w.exercise.isNotEmpty) return w.exercise;
    final rawTitle = (widget.raw?['exercise'] ?? widget.raw?['title'] ?? '')
        .toString();
    if (rawTitle.isNotEmpty) return rawTitle;
    if (w.workoutType.isNotEmpty) return titleCase(w.workoutType);
    return 'Workout';
  }

  Map<String, dynamic>? get _provenance {
    final value = widget.raw?['provenance'];
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_hasId) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final raw = await ref
          .read(analyticsRepositoryProvider)
          .getWorkoutHighlights(_workoutId);
      if (!mounted) return;
      final locals = await _localHighlights();
      if (!mounted) return;
      setState(() {
        _highlights = _mergeLocal(parseActivityHighlights(raw), locals);
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      final locals = await _localHighlights();
      if (!mounted) return;
      setState(() {
        _highlights = locals;
        _loading = false;
        _error = locals.isEmpty ? 'Could not load highlights.' : null;
      });
    }
  }

  Future<List<ActivityHighlight>> _localHighlights() async {
    final ownerId = ref.read(authProvider).user?.id;
    if (ownerId == null) return const [];
    final idMap = await ref.read(outboxStoreProvider).idMap();
    final records = await ref
        .read(localMediaLogStoreProvider)
        .recordsFor(ownerId, 'workout_highlight', _workoutId, idMap: idMap);
    return [
      for (final record in records)
        ActivityHighlight(
          id: record.serverId.isNotEmpty
              ? record.serverId
              : 'client:${record.clientId}',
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
    return [
      for (final h in locals)
        if (!serverClientIds.contains(h.clientId)) h,
      ...server,
    ];
  }

  Future<void> _addHighlight() async {
    if (!_hasId || _busy) return;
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
            targetType: 'workout_highlight',
            targetId: _workoutId,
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
          .uploadWorkoutHighlight(
            _workoutId,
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
              targetType: 'workout_highlight',
              targetId: _workoutId,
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
              kind: 'workout.highlight',
              path: '/analytics/workouts/$_workoutId/highlights/',
              filePath: captured.filePath,
              fields: {
                'kind': captured.kind,
                'duration_ms': captured.durationMs?.toString(),
                'captured_at': DateTime.now().toUtc().toIso8601String(),
                'client_id': uploadClientId,
              },
              clientId: uploadClientId,
              mode: captured.syncMode,
              targetType: 'workout_highlight',
              targetId: _workoutId,
              durationMs: captured.durationMs,
              capturedAtIso: DateTime.now().toUtc().toIso8601String(),
            );
        if (mounted && queued) {
          setState(() {
            _highlights = [
              ActivityHighlight(
                id: 'client:$uploadClientId',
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

  Future<void> _deleteHighlight(ActivityHighlight highlight) async {
    if (!_hasId || highlight.id.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(analyticsRepositoryProvider)
          .deleteWorkoutHighlight(_workoutId, highlight.id);
      if (!mounted) return;
      setState(() {
        _highlights = _highlights.where((h) => h.id != highlight.id).toList();
      });
    } catch (e) {
      if (mounted && isRetryableOutboxError(e)) {
        final ownerId = ref.read(authProvider).user?.id;
        if (ownerId != null) {
          await ref
              .read(outboxStoreProvider)
              .add(
                ownerId: ownerId,
                kind: 'workout.highlight_delete',
                method: 'DELETE',
                path:
                    '/analytics/workouts/$_workoutId/highlights/${highlight.id}/',
                dedupeKey: 'highlight.delete:${highlight.id}',
              );
          await ref.read(offlineSyncServiceProvider).refreshCount(ownerId);
          if (!mounted) return;
          setState(() {
            _highlights = _highlights
                .where((h) => h.id != highlight.id)
                .toList();
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Removed on this device — it will sync when you reconnect.',
              ),
            ),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not remove that highlight.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _doTogether() async {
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
            'message': 'Join me for $_title — same again together?',
            'target_type': 'workout',
            'target_id': _workoutId,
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
    final profile = ref.read(authProvider).profile;
    final payload = _payload;
    final preview = buildShareText(
      ShareFacts(
        label: _title,
        category: (payload['category'] ?? '').toString().isEmpty
            ? null
            : titleCase(payload['category'].toString()),
        durationMinutes: widget.workout.durationMinutes > 0
            ? widget.workout.durationMinutes
            : null,
        calories: widget.workout.caloriesBurned,
        detail: widget.workout.workoutType.isEmpty
            ? null
            : titleCase(widget.workout.workoutType),
      ),
    );
    final routeAvailable =
        payload['route'] is List && (payload['route'] as List).length >= 2;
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

    Future<File?> renderCard(
      ShareCardOptions options,
    ) => PostShareCardRenderer().renderShareCard(
      authorName: profile?.displayName ?? '',
      username: profile?.username ?? '',
      avatarUrl: profile?.avatarUrl.isNotEmpty == true
          ? profile!.avatarUrl
          : null,
      body: preview,
      workout: payload,
      postType: 'workout_log',
      fileName:
          'buddyup_workout_${_workoutId.isEmpty ? 'share' : _workoutId}.png',
      options: options,
    );

    await showUnifiedShareSheet(
      context: context,
      title: 'Share workout',
      previewText: preview,
      initialCaption: preview,
      captionHint: 'Say something about this workout…',
      buildCard: () => renderCard(const ShareCardOptions()),
      buildCardWithOptions: renderCard,
      highlightOptions: highlightOptions.isEmpty ? null : highlightOptions,
      routeAvailable: routeAvailable,
      onBuddyUp: ({required visibility, required caption}) {
        if (!_hasId) return Future<String?>.value(null);
        return prepareShareDraft(
          ref.read(analyticsRepositoryProvider),
          kind: 'workout',
          objId: _workoutId,
          visibility: visibility,
          body: caption,
        );
      },
      sharePositionOrigin: shareOriginFor(anchor),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final w = widget.workout;
    final raw = widget.raw ?? const <String, dynamic>{};
    final labels = provenanceLabels(_provenance);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.dumbbell, color: buddyGreenText(context)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _title,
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
                _metric(
                  'Date',
                  formatActivityWhen(
                    w.performedAt,
                    fallbackIso: (raw['performed_at'] ?? raw['created_at'])
                        ?.toString(),
                  ),
                ),
                if (w.workoutType.isNotEmpty)
                  _metric('Type', titleCase(w.workoutType)),
                if (raw['category'] != null && '${raw['category']}'.isNotEmpty)
                  _metric('Category', titleCase('${raw['category']}')),
                if (w.durationMinutes > 0)
                  _metric('Duration', '${w.durationMinutes}m'),
                if (raw['sets'] != null) _metric('Sets', '${raw['sets']}'),
                if (raw['reps'] != null) _metric('Reps', '${raw['reps']}'),
                if (raw['weight_kg'] != null)
                  _metric('Weight', '${raw['weight_kg']} kg'),
                if (raw['distance_meters'] != null)
                  _metric(
                    'Distance',
                    '${formatNumber(((raw['distance_meters'] as num?)?.toDouble() ?? 0) / 1000, decimals: 1)} km',
                  ),
                if (w.caloriesBurned != null)
                  _metric('Calories', '${formatNumber(w.caloriesBurned)} kcal'),
              ],
            ),
            if ((raw['notes'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                '${raw['notes']}',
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
            Wrap(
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
                if (_hasId)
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
            if (!_hasId)
              Text(
                'Highlights are available for saved workouts once they sync.',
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
                itemBuilder: (_, i) => _WorkoutHighlightTile(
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

class _WorkoutHighlightTile extends StatelessWidget {
  const _WorkoutHighlightTile({
    required this.highlight,
    required this.onDelete,
  });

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
            child: switch (highlight.kind) {
              'video' => const Center(
                child: Icon(
                  Icons.play_circle_outline,
                  color: Colors.white70,
                  size: 36,
                ),
              ),
              'voice' ||
              'audio' => const Center(child: Icon(Icons.mic_none, size: 28)),
              _ =>
                highlight.fileUrl.isEmpty
                    ? const Center(
                        child: Icon(Icons.image_not_supported_outlined),
                      )
                    : (highlight.displayUrl.startsWith('/') ||
                              highlight.displayUrl.startsWith('file://'))
                        ? Image.file(
                            File(
                              highlight.displayUrl.startsWith('file://')
                                  ? Uri.parse(
                                      highlight.displayUrl,
                                    ).toFilePath()
                                  : highlight.displayUrl,
                            ),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Center(
                              child: Icon(Icons.broken_image_outlined),
                            ),
                          )
                        : Image.network(
                            highlight.displayUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Center(
                              child: Icon(Icons.broken_image_outlined),
                            ),
                          ),
            },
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
