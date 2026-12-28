import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:pedometer/pedometer.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/auth/auth_provider.dart';
import '../../../core/offline/offline_providers.dart';
import '../../../core/offline/log_sync.dart';
import '../../../core/offline/offline_sync.dart' show isRetryableOutboxError;
import '../../../../core/theme/app_theme.dart';
import '../../../../data/repositories/analytics_repository.dart';
import '../../../../shared/navigation/main_header.dart';
import '../models/workout_session.dart';
import '../providers/analytics_provider.dart';
import '../utils/analytics_share.dart';
import '../utils/share_draft_sheet.dart';
import '../services/activity_checkpoint_service.dart';
import '../services/tracking_service.dart';
import '../widgets/activity_capture_sheet.dart';
import '../widgets/activity_route_map.dart';

/// Hybrid cross-platform activity tracker (Flutter parity with web).
///
/// Keyless by design: uses on-device GPS via geolocator — no API keys, no
/// third-party tracking service. Route points are recorded as [lat, lng, ts]
/// triples and saved through the same `/analytics/activities/` endpoint the
/// web tracker uses, so sessions sync across devices.
class GpsTrackerScreen extends ConsumerStatefulWidget {
  final String initialActivityType;

  const GpsTrackerScreen({super.key, this.initialActivityType = 'run'});

  @override
  ConsumerState<GpsTrackerScreen> createState() => _GpsTrackerScreenState();
}

class _GpsTrackerScreenState extends ConsumerState<GpsTrackerScreen>
    with WidgetsBindingObserver {
  static const List<({String key, String label, IconData icon})> _types = [
    (key: 'walk', label: 'Walk', icon: Icons.directions_walk),
    (key: 'run', label: 'Run', icon: Icons.directions_run),
    (key: 'hike', label: 'Hike', icon: Icons.terrain),
    (key: 'cycle', label: 'Cycle', icon: Icons.directions_bike),
  ];

  final ActivityCheckpointService _checkpoints = ActivityCheckpointService();
  StreamSubscription<Position>? _positionSub;
  StreamSubscription<StepCount>? _stepSub;
  Timer? _timer;
  Timer? _checkpointTimer;

  bool _tracking = false;
  bool _saving = false;
  bool _gpsFix = false;
  double? _accuracyM;
  String _activityType = 'run';

  int _elapsedS = 0;

  /// Moving time: wall-clock seconds minus time spent detected at rest.
  /// Pace / calories / saved duration are computed from this, not _elapsedS.
  int _movingElapsedS = 0;
  double _distanceM = 0;
  // Real device step counter (preferred). Android TYPE_STEP_COUNTER is
  // cumulative since boot, so we keep a session baseline and use the delta.
  int? _stepBaseline;
  int _sensorSteps = 0;
  bool _hasSensorSteps = false;

  // At-rest detection: segment speed below the per-type minimum for >=3
  // consecutive fixes freezes moving time (phone left on a table, waiting at
  // lights). Distance gates below are unchanged.
  int _stillFixCount = 0;
  bool _atRest = false;
  int _restEpisodeS = 0;

  // Rolling median of the last 5 segment speeds -> live pace + type hint.
  final List<double> _speedWindow = [];
  String? _candidateType;
  DateTime? _candidateSince;
  String? _suggestedType;

  double? get _liveMedianSpeed {
    if (_speedWindow.isEmpty) return null;
    final sorted = [..._speedWindow]..sort();
    return sorted[sorted.length ~/ 2];
  }

  final List<List<dynamic>> _route = [];

  /// Highlights captured mid-session; uploaded to the saved activity
  /// best-effort after a successful save (never fail the save for them).
  final List<HighlightDraft> _highlightDrafts = [];
  Position? _lastPosition;
  String? _error;
  String _startedAt = DateTime.now().toIso8601String();
  bool _resumeOffered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _activityType = widget.initialActivityType;
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeOfferResume());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _positionSub?.cancel();
    _stepSub?.cancel();
    _timer?.cancel();
    _checkpointTimer?.cancel();
    if (_tracking) {
      _saveCheckpoint();
      // Keep the foreground service running: the session is checkpointed
      // and can be resumed; stopping it here would kill tracking if the
      // user returns via the notification instead of this screen.
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _saveCheckpoint();
    }
  }

  String? _ownerIdCache;

  String? get _ownerId {
    if (_ownerIdCache != null) return _ownerIdCache;
    try {
      final auth = ref.read(authProvider);
      _ownerIdCache = auth.profile?.userId ?? auth.user?.id;
    } catch (_) {
      // The provider is gone during dispose — keep the last known owner.
    }
    return _ownerIdCache;
  }

  /// Offer to continue a session the OS interrupted (process kill, battery
  /// death, app force-close) instead of silently losing the route.
  Future<void> _maybeOfferResume() async {
    if (_resumeOffered || !mounted) return;
    final ownerId = _ownerId;
    // Auth may still be restoring the profile on a cold start; build() asks
    // again as soon as the owner is known.
    if (ownerId == null) return;
    _resumeOffered = true;
    final checkpoint = await _checkpoints.load(ownerId);
    if (checkpoint == null || !mounted || _tracking) return;
    final resume = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Resume your ${checkpoint.activityType}?'),
        content: Text(
          '${(checkpoint.distanceM / 1000).toStringAsFixed(2)} km · '
          '${checkpoint.elapsedS ~/ 60} min · ${checkpoint.route.length} route points\n'
          'Last checkpoint ${checkpoint.ageLabel()}.',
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
      await _resume(checkpoint);
    } else {
      await _checkpoints.clear(_ownerId);
    }
  }

  Future<void> _resume(ActivityCheckpoint checkpoint) async {
    _activityType = checkpoint.activityType;
    _startedAt = checkpoint.startedAt;
    setState(() {
      _error = null;
      _elapsedS = checkpoint.elapsedS;
      _movingElapsedS = checkpoint.elapsedS;
      _stillFixCount = 0;
      _atRest = false;
      _restEpisodeS = 0;
      _speedWindow.clear();
      _candidateType = null;
      _candidateSince = null;
      _suggestedType = null;
      _distanceM = checkpoint.distanceM;
      _route
        ..clear()
        ..addAll(checkpoint.route);
      _highlightDrafts
        ..clear()
        ..addAll(checkpoint.highlightDrafts);
      _lastPosition = null;
      _gpsFix = false;
    });
    await _beginTracking();
  }

  Future<void> _start() async {
    _startedAt = DateTime.now().toIso8601String();
    setState(() {
      _error = null;
      _elapsedS = 0;
      _movingElapsedS = 0;
      _stillFixCount = 0;
      _atRest = false;
      _restEpisodeS = 0;
      _speedWindow.clear();
      _candidateType = null;
      _candidateSince = null;
      _suggestedType = null;
      _distanceM = 0;
      _route.clear();
      _highlightDrafts.clear();
      _lastPosition = null;
      _gpsFix = false;
      _stepBaseline = null;
      _sensorSteps = 0;
      _hasSensorSteps = false;
    });
    await _beginTracking();
  }

  Future<void> _beginTracking() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      final isPermanent = permission == LocationPermission.deniedForever;
      setState(
        () => _error = isPermanent
            ? 'Location denied forever. Enable it in Settings to track a session.'
            : 'Location permission denied.',
      );
      return;
    }

    // First fix immediately so zero-movement sessions still have a start pin.
    try {
      final first = await Geolocator.getCurrentPosition(
        locationSettings: _currentLocationSettings(),
      ).timeout(const Duration(seconds: 15));
      _onPosition(first);
    } catch (_) {
      // Keep going — the stream may still deliver fixes.
    }

    _positionSub?.cancel();
    _positionSub =
        Geolocator.getPositionStream(
          locationSettings: _streamLocationSettings(),
        ).listen(
          _onPosition,
          onError: (Object e) {
            if (mounted) setState(() => _error = 'GPS error: $e');
          },
        );

    _startStepCounter();

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _elapsedS += 1;
        if (_atRest) {
          _restEpisodeS += 1;
        } else {
          _movingElapsedS += 1;
        }
      });
    });

    // Checkpoint the live session every 10s so an OS kill cannot lose it.
    _checkpointTimer?.cancel();
    _checkpointTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _saveCheckpoint(),
    );

    setState(() => _tracking = true);
    // Keep the process alive with the screen locked / another app in front
    // so the GPS stream and checkpoint timer keep running (Android
    // foreground service; iOS uses its location background mode).
    unawaited(TrackingService.start());
    _saveCheckpoint();
  }

  void _startStepCounter() {
    _stepSub?.cancel();
    if (_activityType == 'cycle') return;
    try {
      _stepSub = Pedometer.stepCountStream.listen(
        (event) {
          if (!mounted || !_tracking) return;
          _stepBaseline ??= event.steps;
          final delta = event.steps - _stepBaseline!;
          if (delta < 0) {
            // Sensor reset/reboot mid-session: re-baseline from current value.
            _stepBaseline = event.steps;
            return;
          }
          setState(() {
            _sensorSteps = delta;
            _hasSensorSteps = true;
          });
        },
        onError: (_) {
          // No sensor/permission — keep distance-estimate fallback.
        },
      );
    } catch (_) {
      // Unsupported platform/sensor.
    }
  }

  void _saveCheckpoint() {
    final ownerId = _ownerId;
    if (ownerId == null || (!_tracking && _elapsedS == 0 && _route.isEmpty)) {
      return;
    }
    _checkpoints.saveNow(
      ActivityCheckpoint(
        ownerId: ownerId,
        activityType: _activityType,
        startedAt: _startedAt,
        elapsedS: _elapsedS,
        distanceM: _distanceM,
        route: List<List<dynamic>>.from(_route),
        lastUpdatedMs: DateTime.now().millisecondsSinceEpoch,
        highlightDrafts: List<HighlightDraft>.from(_highlightDrafts),
      ),
    );
  }

  /// Settings that keep the GPS alive when the screen is off/locked.
  /// Android: foreground service + persistent notification + wake lock.
  /// iOS: background location indicator (user must grant "Always" for
  /// fully-screen-locked tracking; "When In Use" still streams while the
  /// blue bar is lit).
  LocationSettings _currentLocationSettings() {
    if (Platform.isAndroid) {
      return AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 2,
        intervalDuration: const Duration(seconds: 5),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'BuddyUp is tracking your session',
          notificationText: 'Screen can lock — GPS keeps running. Tap to open.',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    if (Platform.isIOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 2,
        activityType: ActivityType.fitness,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
        pauseLocationUpdatesAutomatically: false,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 2,
    );
  }

  LocationSettings _streamLocationSettings() {
    if (Platform.isAndroid) return _currentLocationSettings();
    if (Platform.isIOS) return _currentLocationSettings();
    return const LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 2,
    );
  }

  void _onPosition(Position pos) {
    if (!mounted) return;
    // Do not turn GPS noise into exercise. A fix outside this accuracy is not
    // useful for a walking route; small movements are device jitter, not a
    // meaningful step. A speed cap also rejects impossible jumps between
    // fixes when a phone briefly loses satellite lock.
    if (pos.accuracy > 25) return;
    setState(() {
      _gpsFix = true;
      _accuracyM = pos.accuracy;
      if (_lastPosition != null) {
        final segment = Geolocator.distanceBetween(
          _lastPosition!.latitude,
          _lastPosition!.longitude,
          pos.latitude,
          pos.longitude,
        );
        final elapsed =
            pos.timestamp.difference(_lastPosition!.timestamp).inMilliseconds /
            1000;
        final speed = elapsed > 0 ? segment / elapsed : 0;
        // GPS jitter commonly produces 2–5 m jumps while the phone is on a
        // table. Require a plausible speed for the selected activity before
        // adding distance; this prevents resting sessions from accumulating
        // kilometres while retaining slow walking.
        final minimumSpeed = switch (_activityType) {
          'run' => 0.8,
          'cycle' => 1.0,
          _ => 0.35,
        };
        // Moving-time bookkeeping (independent of the distance gates below):
        // below the per-type minimum for >=3 consecutive fixes = at rest.
        if (elapsed > 0 && segment <= 100) {
          _speedWindow.add(speed.toDouble());
          if (_speedWindow.length > 5) _speedWindow.removeAt(0);
          if (speed < minimumSpeed) {
            _stillFixCount += 1;
            if (_stillFixCount >= 3) _atRest = true;
          } else {
            _stillFixCount = 0;
            if (_atRest) {
              _atRest = false;
              _restEpisodeS = 0;
            }
          }
          _updateTypeSuggestion(pos.timestamp);
        }
        if (segment >= 2 &&
            segment <= 100 &&
            elapsed > 0 &&
            speed >= minimumSpeed &&
            speed <= 12) {
          _distanceM += segment;
          _route.add([
            pos.latitude,
            pos.longitude,
            pos.timestamp.millisecondsSinceEpoch,
          ]);
        }
      } else {
        _route.add([
          pos.latitude,
          pos.longitude,
          pos.timestamp.millisecondsSinceEpoch,
        ]);
      }
      _lastPosition = pos;
    });
  }

  /// Suggest Walk/Run from the rolling-median speed band, sustained for
  /// 10s. Display-only: the locked activity type never auto-switches.
  void _updateTypeSuggestion(DateTime now) {
    final median = _liveMedianSpeed;
    final String? band = median == null
        ? null
        : median < 2.2
        ? 'walk'
        : median >= 2.8
        ? 'run'
        : null; // 2.2–2.8 m/s hysteresis band: keep the previous hint.
    if (band == null) {
      _candidateType = null;
      _candidateSince = null;
      return;
    }
    if (band != _candidateType) {
      _candidateType = band;
      _candidateSince = now;
      return;
    }
    final since = _candidateSince;
    if (since != null && now.difference(since) >= const Duration(seconds: 10)) {
      _suggestedType = band;
    }
  }

  /// Duration that pace/calories are honestly computed from.
  int get _effectiveDurationS =>
      _movingElapsedS > 0 ? _movingElapsedS : _elapsedS;

  /// Captures a highlight mid-session (camera photo/video or mic voice
  /// note) as a local draft stamped with the session elapsed time. Drafts
  /// ride the checkpoint and upload after the activity saves.
  Future<void> _captureHighlight() async {
    if (!_tracking || _saving) return;
    final captured = await showActivityCaptureSheet(context);
    if (captured == null || !mounted) return;
    setState(() {
      _highlightDrafts.add(
        HighlightDraft(
          clientId: const Uuid().v4(),
          kind: captured.kind,
          filePath: captured.filePath,
          durationMs: captured.durationMs,
          elapsedSeconds: _elapsedS,
          capturedAtIso: DateTime.now().toUtc().toIso8601String(),
          syncMode: captured.syncMode,
        ),
      );
    });
    _saveCheckpoint();
  }

  /// Queue one captured draft for upload once the parent activity exists.
  ///
  /// [parentRef] is a server activity id, or `client:<source_event_id>` while
  /// the activity itself is still queued offline; the sync layer rewrites it
  /// to the server id after the activity replays.
  Future<void> _queueHighlightDraft(
    HighlightDraft draft,
    String parentRef,
  ) async {
    await ref
        .read(mediaOutboxQueuerProvider)
        .queue(
          ownerId: _ownerId,
          kind: 'activity.highlight',
          path: '/analytics/activities/$parentRef/highlights/',
          filePath: draft.filePath,
          fields: {
            'kind': draft.kind,
            if (draft.durationMs != null) 'duration_ms': '${draft.durationMs}',
            'captured_at': draft.capturedAtIso,
            if (draft.elapsedSeconds != 0)
              'elapsed_seconds': '${draft.elapsedSeconds}',
            'client_id': draft.clientId,
          },
          clientId: draft.clientId,
          mode: draft.syncMode,
          targetType: 'activity_highlight',
          targetId: parentRef,
          caption: draft.caption ?? '',
          durationMs: draft.durationMs,
          capturedAtIso: draft.capturedAtIso,
        );
  }

  /// Uploads captured highlight drafts to the just-saved activity,
  /// sequentially. A failed (offline) upload is queued rather than dropped,
  /// so mid-session moments survive until the connection returns.
  Future<void> _uploadHighlightDrafts(String activityId) async {
    if (_highlightDrafts.isEmpty || activityId.isEmpty) return;
    final repo = ref.read(analyticsRepositoryProvider);
    final drafts = List<HighlightDraft>.from(_highlightDrafts);
    for (final draft in drafts) {
      if (draft.syncMode == LogSyncMode.offline) {
        final owner = _ownerId;
        if (owner != null) {
          await ref
              .read(mediaOutboxQueuerProvider)
              .saveLocalOnly(
                ownerId: owner,
                targetType: 'activity_highlight',
                targetId: activityId,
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
        final raw = await repo.uploadActivityHighlight(
          activityId,
          draft.filePath,
          draft.kind,
          durationMs: draft.durationMs,
          capturedAt: draft.capturedAtIso,
          elapsedSeconds: draft.elapsedSeconds,
          clientId: draft.clientId,
        );
        if (draft.syncMode == LogSyncMode.hybrid) {
          final owner = _ownerId;
          if (owner != null) {
            final record = await ref
                .read(mediaOutboxQueuerProvider)
                .saveLocalOnly(
                  ownerId: owner,
                  targetType: 'activity_highlight',
                  targetId: activityId,
                  kind: draft.kind,
                  filePath: draft.filePath,
                  clientId: draft.clientId,
                  caption: draft.caption ?? '',
                  durationMs: draft.durationMs,
                  capturedAtIso: draft.capturedAtIso,
                );
            final data = raw is Map ? raw['data'] : null;
            if (record != null && data is Map && data['id'] != null) {
              await ref
                  .read(localMediaLogStoreProvider)
                  .markSynced(draft.clientId, '${data['id']}');
            }
          }
        }
      } catch (e) {
        if (isRetryableOutboxError(e)) {
          await _queueHighlightDraft(draft, activityId);
        }
        // Best-effort otherwise: keep tracking/saving honest.
      }
    }
  }

  Future<void> _stopAndSave({required bool save}) async {
    // Flush the final state before tearing the trackers down.
    unawaited(TrackingService.stop());
    _saveCheckpoint();
    _positionSub?.cancel();
    _stepSub?.cancel();
    _timer?.cancel();
    _checkpointTimer?.cancel();
    setState(() => _tracking = false);

    if (!save || _elapsedS <= 0) {
      _highlightDrafts.clear();
      await _checkpoints.clear(_ownerId);
      if (mounted) Navigator.of(context).pop();
      return;
    }

    setState(() => _saving = true);
    try {
      final distanceKm = _distanceM / 1000.0;
      final durationS = _effectiveDurationS;
      final created = await ref.read(analyticsLogProvider.notifier).logActivity(
        {
          'activity_type': _activityType,
          'source': 'gps',
          'duration_seconds': durationS,
          'distance_meters': _distanceM,
          'avg_pace': distanceKm > 0 ? durationS / distanceKm : null,
          'avg_speed_kmh': durationS > 0
              ? double.parse(
                  (distanceKm / (durationS / 3600)).toStringAsFixed(1),
                )
              : null,
          'calories_burned': _estimateCalories(),
          'steps': _activityType == 'walk' ? _steps : null,
          'route': _route,
          'started_at': _startedAt,
        },
      );
      if (created == null) {
        setState(
          () => _error =
              'Failed to save activity. Your session is still here — try again.',
        );
        return;
      }
      final queued = created['queued'] == true;
      final activityId = created['id'] as String?;
      // Upload mid-session highlights now that the activity row exists.
      // For offline saves there is no server id yet: queue the drafts
      // against the activity's placeholder id and let the sync layer
      // rewrite it when the activity itself replays.
      if (!queued && activityId != null && activityId.isNotEmpty) {
        await _uploadHighlightDrafts(activityId);
      } else if (queued) {
        final placeholder = 'client:${created['client_id'] ?? ''}';
        if (placeholder.length > 'client:'.length) {
          for (final draft in List<HighlightDraft>.from(_highlightDrafts)) {
            if (draft.syncMode == LogSyncMode.offline) {
              final owner = _ownerId;
              if (owner != null) {
                await ref
                    .read(mediaOutboxQueuerProvider)
                    .saveLocalOnly(
                      ownerId: owner,
                      targetType: 'activity_highlight',
                      targetId: placeholder,
                      kind: draft.kind,
                      filePath: draft.filePath,
                      clientId: draft.clientId,
                      caption: draft.caption ?? '',
                      durationMs: draft.durationMs,
                      capturedAtIso: draft.capturedAtIso,
                    );
              }
            } else {
              await _queueHighlightDraft(draft, placeholder);
            }
          }
        }
      }
      await _checkpoints.clear(_ownerId);
      ref.read(analyticsSummaryProvider.notifier).refresh();
      if (mounted) {
        // Capture what the snackbar action needs before the pop below:
        // after this screen is gone its context/ref are unusable, but the
        // repository and router instances stay valid. The action therefore
        // can't present the share-draft *sheet* (a sheet needs a live
        // context on the screen underneath), so the one-tap Share prepares
        // the same kind of draft the activity tab's sheet does (public,
        // metrics caption) and opens the composer on it for the
        // destination pick — falling back to the previous direct
        // shareActivity publish when prepare fails.
        final repository = ref.read(analyticsRepositoryProvider);
        final router = GoRouter.of(context);
        final typeLabel = _types
            .firstWhere(
              (t) => t.key == _activityType,
              orElse: () => (
                key: _activityType,
                label: _activityType,
                icon: Icons.directions_run,
              ),
            )
            .label;
        final shareBody = buildShareText(
          ShareFacts(
            label: typeLabel,
            durationMinutes: (durationS / 60).round(),
            distanceKm: distanceKm,
            calories: _estimateCalories(),
          ),
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              queued
                  ? 'Saved on this device — it uploads when you reconnect.'
                  : 'Activity saved',
            ),
            action: !queued && activityId != null
                ? SnackBarAction(
                    label: 'Share',
                    onPressed: () async {
                      try {
                        final draftId = await prepareShareDraft(
                          repository,
                          kind: 'activity',
                          objId: activityId,
                          visibility: 'public',
                          body: shareBody,
                        );
                        if (draftId != null && draftId.isNotEmpty) {
                          router.go('/create?draft=$draftId');
                          return;
                        }
                        await repository.shareActivity(
                          'activity',
                          activityId,
                          {},
                        );
                      } catch (_) {
                        try {
                          await repository.shareActivity(
                            'activity',
                            activityId,
                            {},
                          );
                        } catch (_) {}
                      }
                    },
                  )
                : null,
          ),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      setState(() => _error = 'Failed to save activity: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  double _estimateCalories() {
    const metPerType = {'walk': 3.5, 'run': 9.8, 'hike': 6.0, 'cycle': 7.5};
    final met = metPerType[_activityType] ?? 6.0;
    // 70 kg reference adult: kcal = MET * hours * kg.
    return met * (_effectiveDurationS / 3600.0) * 70;
  }

  String get _paceText {
    // Live pace from the rolling median of recent segment speeds — responds
    // within a few fixes instead of averaging the whole (rest-inclusive) run.
    final median = _liveMedianSpeed;
    if (median != null && median > 0.35) {
      final secPerKm = 1000 / median;
      final m = (secPerKm / 60).floor();
      final s = (secPerKm % 60).round().toString().padLeft(2, '0');
      return "$m'$s\"";
    }
    final durationS = _effectiveDurationS;
    if (_distanceM < 10 || durationS == 0) return "--'--\"";
    final secPerKm = durationS / (_distanceM / 1000);
    final m = (secPerKm / 60).floor();
    final s = (secPerKm % 60).round().toString().padLeft(2, '0');
    return "$m'$s\"";
  }

  /// Average speed over moving time (the 'Avg speed' stat).
  String get _speedText {
    final durationS = _effectiveDurationS;
    if (durationS == 0) return '0.0';
    final kmh = (_distanceM / 1000) / (durationS / 3600);
    return kmh.toStringAsFixed(1);
  }

  /// Live speed from the rolling median (the headline Pace/Speed stat).
  String get _liveSpeedText {
    final median = _liveMedianSpeed;
    if (median != null && median > 0) return (median * 3.6).toStringAsFixed(1);
    return _speedText;
  }

  static String _mmss(int totalSeconds) {
    final m = totalSeconds ~/ 60;
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  int get _steps {
    if (_activityType == 'cycle') return 0;
    // Prefer the real device step counter (accurate, works while
    // locked/background on supported devices). Fall back to distance estimate.
    if (_hasSensorSteps && _sensorSteps > 0) return _sensorSteps;
    return (_distanceM / (_activityType == 'run' ? 1.05 : 0.76)).round();
  }

  String get _caloriesText => _estimateCalories().round().toString();

  String get _elapsedText {
    final h = _elapsedS ~/ 3600;
    final m = (_elapsedS % 3600) ~/ 60;
    final s = (_elapsedS % 60).toString().padLeft(2, '0');
    if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$s';
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    // Cold starts restore the token before the profile, so retry the resume
    // prompt once the signed-in account is known.
    final auth = ref.watch(authProvider);
    if (!_resumeOffered && (auth.profile?.userId ?? auth.user?.id) != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeOfferResume());
    }
    final isCycle = _activityType == 'cycle';
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: const MainAppBar(title: 'Track Activity'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                segments: [
                  for (final t in _types)
                    ButtonSegment(
                      value: t.key,
                      label: Text(t.label),
                      icon: Icon(t.icon, size: 16),
                    ),
                ],
                selected: {_activityType},
                onSelectionChanged: _tracking
                    ? null
                    : (s) => setState(() => _activityType = s.first),
              ),
              const SizedBox(height: 12),

              // GPS status chip — parity with the web tracker.
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: (_gpsFix ? BuddyColors.green : BuddyColors.gold)
                        .withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _gpsFix ? Icons.gps_fixed : Icons.gps_not_fixed,
                        size: 13,
                        color: _gpsFix ? BuddyColors.green : BuddyColors.gold,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _gpsFix
                            ? 'GPS locked${_accuracyM != null ? ' ±${_accuracyM!.round()}m' : ''}'
                            : 'Acquiring GPS…',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _gpsFix ? BuddyColors.green : BuddyColors.gold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_tracking)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    Platform.isIOS
                        ? 'Lock the screen and GPS keeps working — allow "Always" location for best results.'
                        : 'Screen can lock — GPS keeps running in a pinned notification.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 10.5,
                    ),
                  ),
                ),
              const SizedBox(height: 20),

              // Live elapsed time
              Text(
                _elapsedText,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.displayMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (_tracking && _atRest)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: BuddyColors.gold.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Paused at rest ${_mmss(_restEpisodeS)}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: BuddyColors.gold,
                        ),
                      ),
                    ),
                  ),
                ),
              if (_tracking &&
                  _suggestedType != null &&
                  _suggestedType != _activityType)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: BuddyColors.green.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Looks like a ${_suggestedType == 'run' ? 'Run' : 'Walk'} — '
                        'suggested from your pace',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: BuddyColors.green,
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              Row(
                children: [
                  _stat(
                    'Distance',
                    '${(_distanceM / 1000).toStringAsFixed(2)} km',
                  ),
                  _stat(
                    isCycle ? 'Speed' : 'Pace',
                    isCycle ? '${_liveSpeedText}km/h' : _paceText,
                  ),
                  _stat('Points', '${_route.length}'),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _stat('Steps', _activityType == 'cycle' ? '—' : '$_steps'),
                  _stat('Calories', '$_caloriesText kcal'),
                  _stat('Avg speed', '$_speedText km/h'),
                ],
              ),
              if (_route.isNotEmpty) ...[
                const SizedBox(height: 14),
                ActivityRouteMap(route: _route, height: 190),
              ],

              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: BuddyColors.red,
                      fontSize: 13,
                    ),
                  ),
                ),

              const Spacer(),

              // Mid-session highlight capture (camera/mic only).
              if (_tracking)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Center(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        FilledButton.icon(
                          onPressed: _saving ? null : _captureHighlight,
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: const Text('Capture highlight'),
                        ),
                        if (_highlightDrafts.isNotEmpty)
                          Positioned(
                            top: -8,
                            right: -8,
                            child: Chip(
                              label: Text(
                                '${_highlightDrafts.length}',
                                style: const TextStyle(fontSize: 11),
                              ),
                              avatar: const Icon(Icons.auto_awesome, size: 12),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

              // Controls
              if (!_tracking)
                if (_elapsedS > 0)
                  Column(
                    children: [
                      FilledButton.icon(
                        onPressed: _saving
                            ? null
                            : () => _stopAndSave(save: true),
                        style: FilledButton.styleFrom(
                          backgroundColor: BuddyColors.green,
                        ),
                        icon: _saving
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.save_outlined,
                                color: Colors.black,
                              ),
                        label: const Text(
                          'Save Activity',
                          style: TextStyle(color: Colors.black),
                        ),
                      ),
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () => _stopAndSave(save: false),
                        child: const Text('Discard session'),
                      ),
                    ],
                  )
                else
                  FilledButton.icon(
                    onPressed: _saving ? null : () => _start(),
                    style: FilledButton.styleFrom(
                      backgroundColor: BuddyColors.green,
                    ),
                    icon: const Icon(Icons.play_arrow, color: Colors.black),
                    label: const Text(
                      'Start',
                      style: TextStyle(color: Colors.black),
                    ),
                  )
              else
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _saving
                            ? null
                            : () => _stopAndSave(save: true),
                        style: FilledButton.styleFrom(
                          backgroundColor: BuddyColors.red,
                        ),
                        icon: const Icon(Icons.stop),
                        label: const Text('Stop & save'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: (_saving || _elapsedS <= 0)
                            ? null
                            : () => _stopAndSave(save: true),
                        icon: _saving
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: const Text('Save Activity'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}
