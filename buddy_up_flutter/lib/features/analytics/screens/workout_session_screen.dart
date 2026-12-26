import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/auth/auth_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/repositories/analytics_repository.dart';
import '../models/workout_session.dart';
import '../providers/analytics_provider.dart';
import '../providers/workout_session_provider.dart';
import '../widgets/activity_capture_sheet.dart';
import '../../../core/offline/log_sync.dart';
import '../../../core/offline/offline_providers.dart';
import '../../../core/offline/offline_sync.dart' show isRetryableOutboxError;

/// Guided workout timer: walk a lineup block-by-block, set-by-set, with
/// automatic rests, mid-session highlight capture and a single WorkoutLog
/// (with folded provenance `set_results`) on finish.
///
/// Highlight drafts captured here can only upload when the session is tied
/// to a GPS activity ([WorkoutSessionConfig.activityId]); a workout-only
/// session keeps the media on-device and records the draft client ids in
/// the workout provenance — the finish summary says so honestly.
class WorkoutSessionScreen extends ConsumerStatefulWidget {
  const WorkoutSessionScreen({
    super.key,
    required this.title,
    required this.lineup,
    this.routineId,
    this.trainingProgrammePurchaseId,
    this.programmeActivityKey,
    this.asyncProgrammeId,
    this.asyncProgrammeWeek,
    this.bookingSessionId,
    this.mealPlanPurchaseId,
    this.togetherSessionId,
    this.programmeId,
    this.activityId,
    this.workoutType = 'strength',
    this.clock,
  });

  final String title;
  final List<LineupBlock> lineup;
  final String? routineId;
  final String? trainingProgrammePurchaseId;
  final String? programmeActivityKey;
  final String? asyncProgrammeId;
  final int? asyncProgrammeWeek;
  final String? bookingSessionId;
  final String? mealPlanPurchaseId;
  final String? togetherSessionId;
  final String? programmeId;
  final String? activityId;
  final String workoutType;

  /// Test seam: injectable clock plumbed into the session machine.
  final DateTime Function()? clock;

  @override
  ConsumerState<WorkoutSessionScreen> createState() =>
      _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends ConsumerState<WorkoutSessionScreen> {
  late final WorkoutSessionConfig _config;
  Timer? _ticker;
  bool _logging = false;
  bool _logged = false;
  bool _progressPatched = false;
  String? _logError;
  bool _checkpointChecked = false;

  WorkoutSessionNotifier get _notifier =>
      ref.read(workoutSessionProvider(_config).notifier);

  @override
  void initState() {
    super.initState();
    _config = WorkoutSessionConfig(
      title: widget.title,
      lineup: widget.lineup,
      routineId: widget.routineId,
      trainingProgrammePurchaseId: widget.trainingProgrammePurchaseId,
      programmeActivityKey: widget.programmeActivityKey,
      asyncProgrammeId: widget.asyncProgrammeId,
      asyncProgrammeWeek: widget.asyncProgrammeWeek,
      bookingSessionId: widget.bookingSessionId,
      mealPlanPurchaseId: widget.mealPlanPurchaseId,
      togetherSessionId: widget.togetherSessionId,
      programmeId: widget.programmeId,
      activityId: widget.activityId,
      workoutType: widget.workoutType,
      clock: widget.clock,
    );
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _notifier.tick();
      _maybeOfferCheckpointResume();
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _maybeOfferCheckpointResume(),
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// Offers to resume an unfinished checkpointed session (process death,
  /// accidental swipe-back). Runs once, and only before this session starts.
  Future<void> _maybeOfferCheckpointResume() async {
    if (_checkpointChecked || !mounted) return;
    final current = ref.read(workoutSessionProvider(_config));
    if (current.phase != WorkoutPhase.ready) {
      _checkpointChecked = true;
      return;
    }
    final checkpoint = await loadWorkoutSessionCheckpoint();
    _checkpointChecked = true;
    if (checkpoint == null || !mounted) return;
    if ((checkpoint['session_id'] ?? '') == current.sessionId) return;
    // Only offer checkpoints for this same workout (title match) — a stale
    // checkpoint from another workout is left for its own entry point.
    if ((checkpoint['title'] ?? '') != widget.title) return;
    final resume = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Resume workout?'),
        content: Text(
          'An unfinished session was saved on this device '
          '(${checkpoint['results'] is List ? (checkpoint['results'] as List).length : 0} sets done).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Resume'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (resume == true) {
      _notifier.restoreFromCheckpointJson(checkpoint);
    } else {
      await clearWorkoutSessionCheckpoint();
    }
  }

  Future<void> _captureHighlight(WorkoutSessionState state) async {
    final captured = await showActivityCaptureSheet(context);
    if (captured == null || !mounted) return;
    final elapsed = _notifier.totalElapsedSec;
    _notifier.addHighlightDraft(
      HighlightDraft(
        clientId: const Uuid().v4(),
        kind: captured.kind,
        filePath: captured.filePath,
        durationMs: captured.durationMs,
        elapsedSeconds: elapsed,
        exercise: state.currentBlock?.title,
        setNumber: state.setIndex + 1,
        capturedAtIso: DateTime.now().toUtc().toIso8601String(),
        syncMode: captured.syncMode,
      ),
    );
  }

  Future<void> _discard() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard workout?'),
        content: const Text(
          'This session and its captured highlights will not be saved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep going'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _notifier.discard();
    if (mounted) Navigator.of(context).pop(false);
  }

  /// Logs the single workout, patches programme progress when linked, then
  /// uploads highlight drafts best-effort (only with an activity id).
  Future<void> _finishAndLog(WorkoutSessionState state) async {
    if (_logging || _logged) return;
    _notifier.finish();
    final finished = ref.read(workoutSessionProvider(_config));
    setState(() {
      _logging = true;
      _logError = null;
    });
    final payload = buildWorkoutLogPayload(finished, _notifier.totalElapsedSec);
    final created = await ref
        .read(analyticsLogProvider.notifier)
        .logWorkout(payload);
    if (!mounted) return;
    if (created == null) {
      setState(() {
        _logging = false;
        _logError = 'Could not save this workout. Try Finish again.';
      });
      return;
    }
    // Programme progress (best-effort; focus screen can re-mark).
    final programmeId = widget.programmeId;
    final activityKey = widget.programmeActivityKey;
    if (programmeId != null &&
        programmeId.isNotEmpty &&
        activityKey != null &&
        activityKey.isNotEmpty &&
        !_progressPatched) {
      try {
        await patchProgrammeProgress(
          ref.read(apiClientProvider12).dio,
          programmeId,
          activityKey,
          'completed',
        );
        _progressPatched = true;
      } catch (_) {
        // The workout itself is saved; progress will be reconciled from
        // the focus screen's toggle.
      }
    }
    // Upload drafts to the GPS activity row when tied to one, otherwise to
    // the workout log just created. Best-effort either way.
    final activityId = widget.activityId;
    final workoutId = '${created['id'] ?? ''}';
    final repo = ref.read(analyticsRepositoryProvider);
    for (final draft in finished.highlightDrafts) {
      final ownerId = ref.read(authProvider).user?.id;
      final parentRef = activityId != null && activityId.isNotEmpty
          ? activityId
          : workoutId.isNotEmpty
          ? workoutId
          : created['queued'] == true
          ? 'client:${created['client_id']}'
          : '';
      if (draft.syncMode == LogSyncMode.offline) {
        if (ownerId != null && parentRef.isNotEmpty) {
          await ref
              .read(mediaOutboxQueuerProvider)
              .saveLocalOnly(
                ownerId: ownerId,
                targetType: activityId != null && activityId.isNotEmpty
                    ? 'activity_highlight'
                    : 'workout_highlight',
                targetId: parentRef,
                kind: draft.kind,
                filePath: draft.filePath,
                clientId: draft.clientId,
                caption: draft.caption ?? '',
                durationMs: draft.durationMs,
                capturedAtIso: draft.capturedAtIso,
              );
        }
        continue;
      }
      try {
        if (activityId != null && activityId.isNotEmpty) {
          await repo.uploadActivityHighlight(
            activityId,
            draft.filePath,
            draft.kind,
            durationMs: draft.durationMs,
            capturedAt: draft.capturedAtIso,
            elapsedSeconds: draft.elapsedSeconds,
            exercise: draft.exercise,
            setNumber: draft.setNumber,
            clientId: draft.clientId,
          );
        } else if (workoutId.isNotEmpty) {
          await repo.uploadWorkoutHighlight(
            workoutId,
            draft.filePath,
            draft.kind,
            durationMs: draft.durationMs,
            capturedAt: draft.capturedAtIso,
            elapsedSeconds: draft.elapsedSeconds,
            exercise: draft.exercise,
            setNumber: draft.setNumber,
            clientId: draft.clientId,
          );
        }
        if (draft.syncMode == LogSyncMode.hybrid &&
            ownerId != null &&
            parentRef.isNotEmpty) {
          await ref
              .read(mediaOutboxQueuerProvider)
              .saveLocalOnly(
                ownerId: ownerId,
                targetType: activityId != null && activityId.isNotEmpty
                    ? 'activity_highlight'
                    : 'workout_highlight',
                targetId: parentRef,
                kind: draft.kind,
                filePath: draft.filePath,
                clientId: draft.clientId,
                caption: draft.caption ?? '',
                durationMs: draft.durationMs,
                capturedAtIso: draft.capturedAtIso,
              );
        }
      } catch (e) {
        // Offline: queue the media instead of losing it. The workout (or
        // its linked activity) already has a server id at this point.
        if (isRetryableOutboxError(e)) {
          final parentPath = activityId != null && activityId.isNotEmpty
              ? '/analytics/activities/$activityId/highlights/'
              : workoutId.isNotEmpty
              ? '/analytics/workouts/$workoutId/highlights/'
              : created['queued'] == true
              ? '/analytics/workouts/client:${created['client_id']}/highlights/'
              : null;
          if (parentPath != null) {
            await ref
                .read(mediaOutboxQueuerProvider)
                .queue(
                  ownerId: ref.read(authProvider).user?.id,
                  kind: activityId != null && activityId.isNotEmpty
                      ? 'activity.highlight'
                      : 'workout.highlight',
                  path: parentPath,
                  filePath: draft.filePath,
                  fields: {
                    'kind': draft.kind,
                    if (draft.durationMs != null)
                      'duration_ms': '${draft.durationMs}',
                    'captured_at': draft.capturedAtIso,
                    'elapsed_seconds': '${draft.elapsedSeconds}',
                    if (draft.exercise != null) 'exercise': draft.exercise,
                    if (draft.setNumber != null)
                      'set_number': '${draft.setNumber}',
                    if (draft.caption != null) 'caption': draft.caption,
                    'client_id': draft.clientId,
                  },
                  clientId: draft.clientId,
                  mode: draft.syncMode,
                  targetType: activityId != null && activityId.isNotEmpty
                      ? 'activity_highlight'
                      : 'workout_highlight',
                  targetId: parentRef,
                  caption: draft.caption ?? '',
                  durationMs: draft.durationMs,
                  capturedAtIso: draft.capturedAtIso,
                );
          }
        }
        // Best-effort otherwise: the workout log is already saved.
      }
    }
    await clearWorkoutSessionCheckpoint();
    if (!mounted) return;
    setState(() {
      _logging = false;
      _logged = true;
    });
    ref.read(analyticsSummaryProvider.notifier).refresh();
  }

  static String _clockText(int totalSeconds) {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final s = totalSeconds % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(workoutSessionProvider(_config));
    final cs = Theme.of(context).colorScheme;
    final now = widget.clock?.call() ?? DateTime.now();
    final totalSec = state.totalElapsedSecAt(now);
    final block = state.currentBlock;
    final target = state.currentTarget;
    final isLastSet = state.nextIndices() == null;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (state.highlightDrafts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Chip(
                avatar: const Icon(Icons.photo_library_outlined, size: 14),
                label: Text('${state.highlightDrafts.length}'),
              ),
            ),
          IconButton(
            tooltip: 'Capture highlight',
            icon: const Icon(Icons.photo_camera_outlined),
            onPressed:
                state.phase == WorkoutPhase.ready ||
                    state.phase == WorkoutPhase.finished
                ? null
                : () => _captureHighlight(state),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Total timer
            Text(
              _clockText(totalSec),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.displayMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: cs.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Center(
              child: Text(
                _phaseLabel(state),
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              ),
            ),
            const SizedBox(height: 16),

            if (state.phase == WorkoutPhase.ready) ...[
              Text(
                'Lineup',
                style: TextStyle(
                  color: cs.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              _lineupList(state, highlightCurrent: false),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: state.lineup.isEmpty ? null : _notifier.start,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Start workout'),
              ),
              if (state.lineup.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Add at least one exercise to begin.',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                ),
            ] else if (state.phase == WorkoutPhase.finished) ...[
              _finishSummary(state, totalSec),
            ] else ...[
              // Current exercise / set
              if (block != null) ...[
                Text(
                  block.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: cs.onSurface,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Set ${state.setIndex + 1}/${block.sets.length} · '
                  'Exercise ${state.blockIndex + 1}/${state.lineup.length}'
                  '${target != null ? ' · ${target.describe()}' : ''}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Text(
                  'Set time ${_clockText(state.currentSetElapsedSecAt(now))}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: cs.onSurface,
                    fontSize: 14,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
              if (state.phase == WorkoutPhase.resting ||
                  (state.phase == WorkoutPhase.paused &&
                      state.pausedFromRest)) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: BuddyColors.gold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: BuddyColors.gold.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Rest ${_clockText(state.restRemainingSecAt(now))}',
                        style: TextStyle(
                          color: cs.onSurface,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (state.upNext != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Up next: ${state.upNext!.blockTitle} · '
                          'Set ${state.upNext!.setNumber}',
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton(
                            onPressed: state.phase == WorkoutPhase.resting
                                ? () => _notifier.adjustRest(-15)
                                : null,
                            child: const Text('-15s'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: state.phase == WorkoutPhase.resting
                                ? () => _notifier.adjustRest(15)
                                : null,
                            child: const Text('+15s'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _notifier.skipRest,
                            child: const Text('Skip rest'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              _controls(state, isLastSet: isLastSet),
              const SizedBox(height: 20),
              _lineupList(state, highlightCurrent: true),
            ],
            if (_logError != null) ...[
              const SizedBox(height: 12),
              Text(
                _logError!,
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.error, fontSize: 12),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  String _phaseLabel(WorkoutSessionState state) => switch (state.phase) {
    WorkoutPhase.ready => 'Ready when you are',
    WorkoutPhase.working => 'Working',
    WorkoutPhase.resting => 'Resting',
    WorkoutPhase.paused => 'Paused',
    WorkoutPhase.finished => _logged ? 'Saved' : 'Finished',
  };

  Widget _controls(WorkoutSessionState state, {required bool isLastSet}) {
    final resting = state.phase == WorkoutPhase.resting;
    final paused = state.phase == WorkoutPhase.paused;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!resting && !paused)
          FilledButton.icon(
            onPressed: _notifier.completeSet,
            icon: const Icon(Icons.check),
            label: Text(isLastSet ? 'Complete set & finish' : 'Complete set'),
          ),
        if (resting)
          const Text(
            'Resting… skip the rest or wait for it to end, '
            'or go Back to redo the set.',
            textAlign: TextAlign.center,
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _notifier.back,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: paused ? _notifier.resume : _notifier.pause,
                icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                label: Text(paused ? 'Resume' : 'Pause'),
              ),
            ),
          ],
        ),
        if (!resting) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: paused ? null : () => _notifier.startRest(),
                  icon: const Icon(Icons.timer_outlined),
                  label: const Text('Rest now'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _logging ? null : () => _finishAndLog(state),
                  icon: _logging
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.flag_outlined),
                  label: const Text('Finish'),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 4),
        TextButton(
          onPressed: _logging ? null : _discard,
          child: const Text('Discard workout'),
        ),
      ],
    );
  }

  Widget _lineupList(
    WorkoutSessionState state, {
    required bool highlightCurrent,
  }) {
    final cs = Theme.of(context).colorScheme;
    final doneByBlock = <int, int>{};
    for (final r in state.results) {
      doneByBlock[r.blockIndex] = (doneByBlock[r.blockIndex] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var b = 0; b < state.lineup.length; b++) ...[
          Card(
            color: cs.surface,
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          state.lineup[b].title,
                          style: TextStyle(
                            color: cs.onSurface,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Text(
                        '${doneByBlock[b] ?? 0}/${state.lineup[b].sets.length} done',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (var s = 0; s < state.lineup[b].sets.length; s++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Row(
                        children: [
                          Icon(
                            _setIcon(state, b, s, doneByBlock),
                            size: 16,
                            color: _setColor(state, b, s),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Set ${s + 1} · ${state.lineup[b].sets[s].describe()}',
                            style: TextStyle(
                              color: cs.onSurface,
                              fontWeight:
                                  highlightCurrent &&
                                      state.blockIndex == b &&
                                      state.setIndex == s &&
                                      state.phase != WorkoutPhase.ready
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  IconData _setIcon(
    WorkoutSessionState state,
    int block,
    int set,
    Map<int, int> doneByBlock,
  ) {
    final doneCount = doneByBlock[block] ?? 0;
    if (set < doneCount) return Icons.check_circle;
    if (state.blockIndex == block && state.setIndex == set) {
      return Icons.radio_button_checked;
    }
    return Icons.circle_outlined;
  }

  Color _setColor(WorkoutSessionState state, int block, int set) {
    if (state.blockIndex == block && state.setIndex == set) {
      return BuddyColors.green;
    }
    return Theme.of(context).colorScheme.onSurfaceVariant;
  }

  Widget _finishSummary(WorkoutSessionState state, int totalSec) {
    final cs = Theme.of(context).colorScheme;
    final drafts = state.highlightDrafts;
    final attached = _logged;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(
          _logged ? Icons.check_circle : LucideIcons.dumbbell,
          size: 48,
          color: BuddyColors.green,
        ),
        const SizedBox(height: 12),
        Text(
          _logged ? 'Workout saved' : 'Workout finished',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: cs.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${state.results.length} sets completed · ${_clockText(totalSec)} active',
          textAlign: TextAlign.center,
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        if (drafts.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            attached
                ? '${drafts.length} highlight${drafts.length == 1 ? '' : 's'} saved to this workout.'
                : '${drafts.length} highlight${drafts.length == 1 ? ' was' : 's were'} captured — they '
                      'upload with the workout when you save it.',
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
          ),
        ],
        const SizedBox(height: 20),
        if (!_logged)
          FilledButton(
            onPressed: _logging ? null : () => _finishAndLog(state),
            child: _logging
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save workout'),
          )
        else
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Done'),
          ),
        const SizedBox(height: 8),
        _lineupList(state, highlightCurrent: false),
      ],
    );
  }
}
