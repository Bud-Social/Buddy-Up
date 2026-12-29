import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/cache/cache_provider.dart';
import '../../../core/offline/offline_providers.dart';
import '../../../core/offline/offline_sync.dart' show isRetryableOutboxError;
import '../../../core/offline/local_notes.dart';
import '../../../data/models/analytics.dart';
import '../../../data/repositories/analytics_repository.dart';
import '../services/activity_queue_service.dart';

final apiClientProvider12 = Provider<ApiClient>((_) => ApiClient());

final analyticsRepositoryProvider = Provider<AnalyticsRepository>((ref) {
  final dio = ref.watch(apiClientProvider12).dio;
  return AnalyticsRepository(dio);
});

final activityQueueServiceProvider = Provider<ActivityQueueService>((ref) {
  return ActivityQueueService(
    ref.watch(analyticsRepositoryProvider),
    idStore: ref.watch(outboxStoreProvider),
  );
});

/// Pending (not-yet-synced) offline activity source IDs for the current user.
final pendingActivityIdsProvider = FutureProvider<Set<String>>((ref) async {
  final ownerId = ref.watch(authProvider).user?.id;
  if (ownerId == null) return <String>{};
  final pending = await ref.watch(activityQueueServiceProvider).pending(ownerId);
  return pending.map((e) => e.clientId).toSet();
});

final analyticsPeriodProvider =
    NotifierProvider<AnalyticsPeriodNotifier, String>(
      AnalyticsPeriodNotifier.new,
    );

class AnalyticsPeriodNotifier extends Notifier<String> {
  @override
  String build() => 'all';

  void set(String period) => state = period;
}

class AnalyticsSummaryState {
  final AnalyticsSummaryData? summary;
  final bool isLoading;
  final String? error;

  /// True when [summary] came from the on-device cache because the
  /// network fetch failed (offline cold start) — UI shows an offline hint.
  final bool fromCache;

  /// Time-bucketed series from the summary payload (`series` key). Parsed
  /// here, outside the freezed summary model, so the charts can use the
  /// parallel backend contract without a model/codegen change. Null on
  /// older payloads — tabs hide their charts then.
  final AnalyticsSeries? series;

  const AnalyticsSummaryState({
    this.summary,
    this.isLoading = false,
    this.error,
    this.series,
    this.fromCache = false,
  });

  AnalyticsSummaryState copyWith({
    AnalyticsSummaryData? summary,
    bool? isLoading,
    String? error,
    AnalyticsSeries? series,
    bool? fromCache,
    bool clearSummary = false,
  }) {
    return AnalyticsSummaryState(
      summary: clearSummary ? null : (summary ?? this.summary),
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      series: series ?? this.series,
      fromCache: fromCache ?? this.fromCache,
    );
  }
}

class AnalyticsSummaryNotifier extends Notifier<AnalyticsSummaryState> {
  @override
  AnalyticsSummaryState build() => const AnalyticsSummaryState();

  AnalyticsRepository get _repository => ref.read(analyticsRepositoryProvider);

  String _cacheKey(String period) {
    final auth = ref.read(authProvider);
    final owner = auth.user?.id ?? auth.profile?.userId ?? 'anon';
    return 'analytics_summary_${period}_$owner';
  }

  Future<void> load({String? period}) async {
    final p = period ?? ref.read(analyticsPeriodProvider);
    if (p != null) {
      ref.read(analyticsPeriodProvider.notifier).set(p);
      // Keep the last summary visible while reloading, and on failure: an
      // offline device should still show what it already knows.
      final previous = state.summary;
      final ownerId = ref.read(authProvider).user?.id;
      final localActivity = await ref
          .read(activityQueueServiceProvider)
          .localSummary(ownerId);
      final local = localActivity == null
          ? null
          : AnalyticsSummaryData(activity: localActivity);
      state = AnalyticsSummaryState(
        summary: previous,
        isLoading: true,
        series: state.series,
        fromCache: state.fromCache,
      );
      try {
        final raw = await _repository.getSummary(period: p);
        final data = raw is Map ? raw['data'] : null;
        final map = data is Map
            ? Map<String, dynamic>.from(data)
            : <String, dynamic>{};
        // Merge device-pending/offline-local recent activities so they remain
        // visible in the log after reconnect/refresh until the server has them.
        if (localActivity != null && localActivity.recent.isNotEmpty) {
          final activity = Map<String, dynamic>.from((map['activity'] as Map?) ?? const {});
          final recent = <Map<String, dynamic>>[
            for (final row in (activity['recent'] as List? ?? const []))
              if (row is Map) Map<String, dynamic>.from(row),
          ];
          final seen = <String>{for (final row in recent) '${row['id'] ?? ''}', for (final row in recent) '${row['source_event_id'] ?? ''}'};
          for (final r in localActivity.recent) {
            final id = r.id;
            if (id.isEmpty || seen.contains(id)) continue;
            seen.add(id);
            recent.insert(0, {
              'id': id,
              'source_event_id': id,
              'activity_type': r.activityType,
              'started_at': r.startedAt?.toIso8601String(),
              'duration_seconds': r.durationSeconds,
              'distance_meters': r.distanceMeters,
              'distance_km': r.distanceKm,
              'avg_pace': r.avgPace,
              'avg_speed_kmh': r.avgSpeedKmh,
              'calories_burned': r.caloriesBurned,
              'steps': r.steps,
              'elevation_gain_m': r.elevationGainM,
              'route': r.route,
              'highlights_count': r.highlightsCount,
            });
          }
          activity['recent'] = recent;
          map['activity'] = activity;
        }
        state = AnalyticsSummaryState(
          summary: AnalyticsSummaryData.fromJson(map),
          series: AnalyticsSeries.tryParse(map['series']),
        );
        // Persist for offline cold starts: the next launch without a
        // connection reads this instead of an empty screen.
        try {
          final cache = await ref.read(cacheServiceProvider.future);
          await cache.set(_cacheKey(p), map);
        } catch (_) {}
      } catch (e) {
        // Offline cold start: serve the last successful payload from disk.
        Map<String, dynamic>? cached;
        try {
          final cache = await ref.read(cacheServiceProvider.future);
          final hit = await cache.get<Map<String, dynamic>>(_cacheKey(p));
          if (hit != null) cached = Map<String, dynamic>.from(hit);
        } catch (_) {}
        if (cached != null) {
          state = AnalyticsSummaryState(
            summary: AnalyticsSummaryData.fromJson(cached),
            series: AnalyticsSeries.tryParse(cached['series']),
            fromCache: true,
          );
        } else {
          state = AnalyticsSummaryState(
            summary: local ?? previous,
            error: e.toString(),
            series: state.series,
            fromCache: local != null,
          );
        }
      }
    }
  }

  Future<void> setPeriod(String period) async {
    if (period != ref.read(analyticsPeriodProvider)) {
      await load(period: period);
    }
  }

  Future<void> refresh() => load();
}

final analyticsSummaryProvider =
    NotifierProvider<AnalyticsSummaryNotifier, AnalyticsSummaryState>(
      AnalyticsSummaryNotifier.new,
    );

class AnalyticsHistoryState {
  final List<Map<String, dynamic>> items;
  final bool isLoading;
  final String? error;

  const AnalyticsHistoryState({
    this.items = const [],
    this.isLoading = false,
    this.error,
  });

  AnalyticsHistoryState copyWith({
    List<Map<String, dynamic>>? items,
    bool? isLoading,
    String? error,
  }) {
    return AnalyticsHistoryState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

class AnalyticsLogNotifier extends Notifier<AnalyticsHistoryState> {
  @override
  AnalyticsHistoryState build() => const AnalyticsHistoryState();

  AnalyticsRepository get _repository => ref.read(analyticsRepositoryProvider);

  /// Full workout history — the summary's recent list omits the category and
  /// distance a share needs, so the rows read from here when it resolves.
  Future<void> loadWorkouts() async {
    final auth = ref.read(authProvider);
    final owner = auth.user?.id ?? auth.profile?.userId ?? 'anon';
    final cacheKey = 'analytics_workouts_$owner';
    List<Map<String, dynamic>> parseRows(dynamic data) => [
      if (data is List)
        for (final entry in data)
          if (entry is Map) Map<String, dynamic>.from(entry),
    ];
    try {
      final raw = await _repository.getWorkouts();
      final items = parseRows(raw['data']);
      state = state.copyWith(items: items);
      try {
        final cache = await ref.read(cacheServiceProvider.future);
        await cache.set(cacheKey, raw['data']);
      } catch (_) {}
    } catch (e) {
      // Offline: serve the last fetched workout rows from disk.
      List<Map<String, dynamic>>? cached;
      try {
        final cache = await ref.read(cacheServiceProvider.future);
        cached = parseRows(await cache.get<dynamic>(cacheKey));
      } catch (_) {}
      if (cached != null && cached.isNotEmpty) {
        state = state.copyWith(items: cached);
      } else {
        state = state.copyWith(error: e.toString());
      }
    }
  }

  Future<Map<String, dynamic>?> logWorkout(Map<String, dynamic> data) async {
    final ownerId = ref.read(authProvider).user?.id;
    final payload = <String, dynamic>{
      ...data,
      'source_event_id':
          data['source_event_id'] ?? ActivityQueueService.newClientId(),
    };
    try {
      final raw = await _repository.createWorkout(payload);
      return raw['data'] as Map<String, dynamic>?;
    } catch (e) {
      // Offline: queue the workout itself (the backend dedupes on
      // source_event_id) so the session finish does not lose the log.
      if (ownerId != null && isRetryableOutboxError(e)) {
        final clientId = '${payload['source_event_id']}';
        await ref
            .read(outboxStoreProvider)
            .add(
              ownerId: ownerId,
              kind: 'workout.create',
              method: 'POST',
              path: '/analytics/workouts/',
              body: payload,
              clientId: clientId,
              tempId: 'client:$clientId',
              dedupeKey: 'workout.create:$clientId',
            );
        await ref.read(offlineSyncServiceProvider).refreshCount(ownerId);
        state = state.copyWith(
          error: 'Saved offline — it will sync when you reconnect.',
        );
        return {'queued': true, 'client_id': clientId};
      }
      state = state.copyWith(error: e.toString());
      return null;
    }
  }

  Future<Map<String, dynamic>?> logBodyMetric(Map<String, dynamic> data) async {
    try {
      final raw = await _repository.createBodyMetric(data);
      return raw['data'] as Map<String, dynamic>?;
    } catch (e) {
      final ownerId = ref.read(authProvider).user?.id;
      if (ownerId != null && isRetryableOutboxError(e)) {
        // The endpoint is multipart-only; _multipart keeps the replay
        // in that encoding even when no photo rides along.
        await ref
            .read(outboxStoreProvider)
            .add(
              ownerId: ownerId,
              kind: 'body_metric.create',
              method: 'POST',
              path: '/analytics/body/',
              body: {...data, '_multipart': true},
              dedupeKey:
                  'body_metric.create:${ActivityQueueService.newClientId()}',
            );
        await ref.read(offlineSyncServiceProvider).refreshCount(ownerId);
        state = state.copyWith(
          error: 'Saved offline — it will sync when you reconnect.',
        );
        return {'queued': true};
      }
      state = state.copyWith(error: e.toString());
      return null;
    }
  }

  Future<Map<String, dynamic>?> readBodyWeight(
    Map<String, dynamic> data,
  ) async {
    try {
      final raw = await _repository.readBodyWeight(data);
      return raw['data'] as Map<String, dynamic>?;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return null;
    }
  }

  Future<Map<String, dynamic>?> logActivity(Map<String, dynamic> data) async {
    final queue = ref.read(activityQueueServiceProvider);
    final auth = ref.read(authProvider);
    final ownerId = auth.user?.id ?? auth.profile?.userId;
    final payload = <String, dynamic>{
      ...data,
      'source_event_id':
          data['source_event_id'] ?? ActivityQueueService.newClientId(),
    };
    // Privacy choice: an activity note stays on this device.
    final rawNote = payload['notes'];
    if (rawNote is String &&
        rawNote.trim().isNotEmpty &&
        ownerId != null &&
        await keepNotesLocalEnabled()) {
      payload.remove('notes');
      await ref
          .read(localNotesStoreProvider)
          .addNote(
            ownerId: ownerId,
            targetType: 'activity',
            targetId: '${payload['source_event_id']}',
            text: rawNote.trim(),
          );
    }
    try {
      final raw = await _repository.createActivity(payload);
      if (ownerId != null) {
        await queue.recordLocalActivity(payload, ownerId: ownerId);
      }
      return raw['data'] as Map<String, dynamic>?;
    } catch (e) {
      // An unreachable or failing API should not cost the user their session:
      // keep it on the device and replay it when the server is healthy.
      final shouldQueue = ownerId != null &&
          (ActivityQueueService.isRetryable(e) || isRetryableOutboxError(e));
      if (shouldQueue) {
        try {
          final record = await queue.enqueue(payload, ownerId: ownerId);
          await queue.recordLocalActivity(payload, ownerId: ownerId);
          ref.invalidate(pendingActivityIdsProvider);
          return {'queued': true, 'client_id': record.clientId};
        } catch (_) {
          // Local storage refused too — surface the original failure.
        }
      }
      // Last resort: if we know the owner, persist locally so the session is
      // never lost even when the error type was unexpected.
      if (ownerId != null) {
        try {
          final record = await queue.enqueue(payload, ownerId: ownerId);
          await queue.recordLocalActivity(payload, ownerId: ownerId);
          ref.invalidate(pendingActivityIdsProvider);
          return {'queued': true, 'client_id': record.clientId};
        } catch (_) {}
      }
      state = state.copyWith(error: e.toString());
      return null;
    }
  }
}

final analyticsLogProvider =
    NotifierProvider<AnalyticsLogNotifier, AnalyticsHistoryState>(
      AnalyticsLogNotifier.new,
    );

// ---------------------------------------------------------------------------
// Activities home: today dashboard + recent highlights
// ---------------------------------------------------------------------------

/// `GET /analytics/today/` — routines due, countdowns ready, programme
/// today, next booking, today's meal plan and pending pings. Fails soft to
/// an empty payload so one section never blanks the Activities home.
final analyticsTodayProvider = FutureProvider<AnalyticsToday>((ref) async {
  final auth = ref.read(authProvider);
  final owner = auth.user?.id ?? auth.profile?.userId ?? 'anon';
  final cacheKey = 'analytics_today_$owner';
  try {
    final raw = await ref.read(analyticsRepositoryProvider).getToday();
    final data = raw is Map ? raw['data'] : null;
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      try {
        final cache = await ref.read(cacheServiceProvider.future);
        await cache.set(cacheKey, map);
      } catch (_) {}
      return AnalyticsToday.fromJson(map);
    }
    return const AnalyticsToday();
  } catch (_) {
    try {
      final cache = await ref.read(cacheServiceProvider.future);
      final cached = await cache.get<Map<String, dynamic>>(cacheKey);
      if (cached != null) {
        return AnalyticsToday.fromJson(Map<String, dynamic>.from(cached));
      }
    } catch (_) {}
    return const AnalyticsToday();
  }
});

/// The caller's most recent activity highlights (`GET /analytics/highlights/`).
final recentActivityHighlightsProvider =
    FutureProvider<List<ActivityHighlight>>((ref) async {
      try {
        final raw = await ref
            .read(analyticsRepositoryProvider)
            .getRecentHighlights(limit: 12);
        return parseActivityHighlights(raw);
      } catch (_) {
        return const [];
      }
    });

/// One activity's highlights by activity id.
final activityHighlightsProvider =
    FutureProvider.family<List<ActivityHighlight>, String>((
      ref,
      activityId,
    ) async {
      final raw = await ref
          .read(analyticsRepositoryProvider)
          .getActivityHighlights(activityId);
      return parseActivityHighlights(raw);
    });

// ---------------------------------------------------------------------------
// Series buckets + Wrapped (parallel backend contracts, parsed defensively)
// ---------------------------------------------------------------------------

double? _num(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse('${v ?? ''}');
}

int? _int(dynamic v) {
  if (v is num) return v.toInt();
  return int.tryParse('${v ?? ''}') ?? _num(v)?.toInt();
}

/// One bucket of `series.buckets[]` from the summary payload:
/// `{label,start,end,activity_minutes,distance_km,calories,workouts,
/// routine_checkins,countdown_advances,body_weight}`.
class AnalyticsSeriesBucket {
  final String label;
  final String start;
  final String end;
  final double activityMinutes;
  final double distanceKm;
  final double calories;
  final int workouts;
  final int routineCheckins;
  final int countdownAdvances;
  final double? bodyWeight;

  const AnalyticsSeriesBucket({
    this.label = '',
    this.start = '',
    this.end = '',
    this.activityMinutes = 0,
    this.distanceKm = 0,
    this.calories = 0,
    this.workouts = 0,
    this.routineCheckins = 0,
    this.countdownAdvances = 0,
    this.bodyWeight,
  });

  factory AnalyticsSeriesBucket.fromJson(Map<String, dynamic> json) {
    return AnalyticsSeriesBucket(
      label: '${json['label'] ?? ''}',
      start: '${json['start'] ?? ''}',
      end: '${json['end'] ?? ''}',
      activityMinutes: _num(json['activity_minutes']) ?? 0,
      distanceKm: _num(json['distance_km']) ?? 0,
      calories: _num(json['calories']) ?? 0,
      workouts: _int(json['workouts']) ?? 0,
      routineCheckins: _int(json['routine_checkins']) ?? 0,
      countdownAdvances: _int(json['countdown_advances']) ?? 0,
      // Landed backend sends body_weight_avg; spec draft said body_weight.
      bodyWeight: _num(
        json['body_weight_avg'] ??
            json['body_weight'] ??
            json['body_weight_kg'],
      ),
    );
  }
}

/// The `series` block of the summary payload. [bucketUnit] is whatever the
/// server used for the selected period (`day`/`week`/`month`/…).
class AnalyticsSeries {
  final String bucketUnit;
  final List<AnalyticsSeriesBucket> buckets;

  const AnalyticsSeries({this.bucketUnit = '', this.buckets = const []});

  static AnalyticsSeries? tryParse(dynamic raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final rawBuckets = map['buckets'];
    if (rawBuckets is! List) return null;
    return AnalyticsSeries(
      bucketUnit: '${map['bucket_unit'] ?? ''}',
      buckets: [
        for (final b in rawBuckets)
          if (b is Map)
            AnalyticsSeriesBucket.fromJson(Map<String, dynamic>.from(b)),
      ],
    );
  }

  List<double> values(double Function(AnalyticsSeriesBucket b) pick) => [
    for (final b in buckets) pick(b),
  ];

  List<String> get labels => [for (final b in buckets) b.label];
}

/// One period block (`current` / `previous`) of the Wrapped payload. The
/// server sends a flat metric map whose exact keys are still settling, so
/// reads go through [num]/[text] with alias fallbacks instead of casts.
class WrappedPeriod {
  final Map<String, dynamic> raw;

  const WrappedPeriod([this.raw = const {}]);

  double? num(String key, [String? alias]) {
    final v = _num(raw[key]) ?? (alias == null ? null : _num(raw[alias]));
    return v;
  }

  /// First present numeric value among [keys].
  double? firstNum(List<String> keys) {
    for (final k in keys) {
      final v = _num(raw[k]);
      if (v != null) return v;
    }
    return null;
  }

  String text(String key, [String? alias]) {
    final v = raw[key] ?? (alias == null ? null : raw[alias]);
    return v?.toString() ?? '';
  }

  String firstText(List<String> keys) {
    for (final k in keys) {
      final v = raw[k]?.toString();
      if (v != null && v.isNotEmpty) return v;
    }
    return '';
  }

  factory WrappedPeriod.fromJson(dynamic raw) {
    if (raw is Map) return WrappedPeriod(Map<String, dynamic>.from(raw));
    return const WrappedPeriod();
  }
}

/// Highlights block of the Wrapped payload.
class WrappedHighlights {
  final Map<String, dynamic> raw;

  const WrappedHighlights([this.raw = const {}]);

  int get activeDays =>
      _int(raw['active_days']) ??
      WrappedPeriod(raw).firstNum(['active_days'])?.toInt() ??
      0;
  int get bestStreakDays => _int(raw['best_streak_days']) ?? 0;
  double get totalDistanceKm =>
      _num(raw['total_distance_km'] ?? raw['distance_km']) ?? 0;
  String get topExercise => '${raw['top_exercise'] ?? ''}';
  String get topActivityType => '${raw['top_activity_type'] ?? ''}';
  int get highlightsCapturedCount =>
      _int(raw['highlights_captured_count']) ?? 0;
  int get dayLogsCount => _int(raw['day_logs_count']) ?? 0;
  double? get routineCompletionPct => _num(raw['routine_completion_pct']);
  int get mealsDone => _int(raw['meals_done']) ?? 0;
  double? get mealAdherencePct => _num(raw['meal_adherence_pct']);

  factory WrappedHighlights.fromJson(dynamic raw) {
    if (raw is Map) return WrappedHighlights(Map<String, dynamic>.from(raw));
    return const WrappedHighlights();
  }
}

/// `GET /analytics/wrapped/?period=week|month|quarter|half|year` →
/// `{period,label,current,previous,delta_pct,highlights}`.
class AnalyticsWrapped {
  final String period;
  final String label;
  final WrappedPeriod current;
  final WrappedPeriod previous;
  final Map<String, double> deltaPct;
  final WrappedHighlights highlights;

  const AnalyticsWrapped({
    this.period = '',
    this.label = '',
    this.current = const WrappedPeriod(),
    this.previous = const WrappedPeriod(),
    this.deltaPct = const {},
    this.highlights = const WrappedHighlights(),
  });

  factory AnalyticsWrapped.fromJson(Map<String, dynamic> json) {
    final rawDelta = json['delta_pct'];
    final delta = <String, double>{};
    if (rawDelta is Map) {
      rawDelta.forEach((k, v) {
        final n = _num(v);
        if (n != null) delta['$k'] = n;
      });
    }
    return AnalyticsWrapped(
      period: '${json['period'] ?? ''}',
      label: '${json['label'] ?? ''}',
      current: WrappedPeriod.fromJson(json['current']),
      previous: WrappedPeriod.fromJson(json['previous']),
      deltaPct: delta,
      highlights: WrappedHighlights.fromJson(json['highlights']),
    );
  }

  /// Delta for a metric: server `delta_pct` first, otherwise computed from
  /// current vs previous (null when there is no previous-period baseline).
  double? deltaFor(List<String> keys) {
    for (final k in keys) {
      final d = deltaPct[k];
      if (d != null) return d;
    }
    final cur = current.firstNum(keys);
    final prev = previous.firstNum(keys);
    if (cur != null && prev != null && prev != 0) {
      return (cur - prev) / prev.abs() * 100;
    }
    return null;
  }
}

/// Fetches Wrapped for [period]. `all` has no Wrapped equivalent and
/// resolves null (callers hide deltas / the Wrapped entry). Any failure
/// also resolves null — Wrapped is an enhancement, never a blocker.
final wrappedProvider = FutureProvider.family<AnalyticsWrapped?, String>((
  ref,
  period,
) async {
  if (period == 'all' || period.isEmpty) return null;
  try {
    final dio = ref.watch(apiClientProvider12).dio;
    final res = await dio.get<dynamic>(
      '/analytics/wrapped/',
      queryParameters: {'period': period},
    );
    dynamic data = res.data;
    if (data is Map && data['data'] != null) data = data['data'];
    if (data is Map) {
      return AnalyticsWrapped.fromJson(Map<String, dynamic>.from(data));
    }
    return null;
  } catch (_) {
    return null;
  }
});

// ---------------------------------------------------------------------------
// Programme progress (called via the shared dio — the marketplace
// repository is owned by another slice and has no progress binding yet)
// ---------------------------------------------------------------------------

/// Reads all progress rows for a purchased programme
/// (`GET /marketplace/programmes/{id}/progress/`).
Future<List<Map<String, dynamic>>> getProgrammeProgress(
  Dio dio,
  String programmeId,
) async {
  final res = await dio.get<dynamic>(
    '/marketplace/programmes/$programmeId/progress/',
  );
  final body = res.data;
  dynamic data = body is Map ? body['data'] : body;
  if (data is! List) return const [];
  return [
    for (final row in data)
      if (row is Map) Map<String, dynamic>.from(row),
  ];
}

/// Updates one activity's progress
/// (`PATCH /marketplace/programmes/{id}/progress/`).
Future<Map<String, dynamic>> patchProgrammeProgress(
  Dio dio,
  String programmeId,
  String activityKey,
  String status, {
  String notes = '',
}) async {
  final res = await dio.patch<dynamic>(
    '/marketplace/programmes/$programmeId/progress/',
    data: <String, dynamic>{
      'activity_key': activityKey,
      'status': status,
      'notes': notes,
    },
  );
  final body = res.data;
  final data = body is Map ? body['data'] : null;
  return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
}
