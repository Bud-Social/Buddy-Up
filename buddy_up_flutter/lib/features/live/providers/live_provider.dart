import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/repositories/live_repository.dart';
import '../../../data/models/live.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/api/envelope.dart';
import '../../../core/analytics/analytics_service.dart';
import 'live_parse.dart';

export 'live_parse.dart';

/// A participant's explicit pre-join media choice. The LiveKit token remains
/// authoritative for whether either track may be published.
class LiveJoinMediaChoice {
  final bool microphone;
  final bool camera;
  const LiveJoinMediaChoice({required this.microphone, required this.camera});
}

final Map<String, LiveJoinMediaChoice> liveJoinMediaChoices = {};

final liveRepositoryProvider = Provider<LiveRepository>((ref) {
  final dio = ref.watch(apiClientProvider3).dio;
  return LiveRepository(dio);
});

final apiClientProvider3 = Provider<ApiClient>((_) => ApiClient());

class LiveBrowserState {
  final List<BuddyLive> lives;
  final String activeTab;
  final String? category;
  final String? replayScope;
  final bool isLoading;
  final String? cursor;
  final bool hasMore;
  final String? error;

  const LiveBrowserState({
    this.lives = const [],
    this.activeTab = 'live',
    this.category,
    this.replayScope = 'all',
    this.isLoading = false,
    this.cursor,
    this.hasMore = true,
    this.error,
  });

  LiveBrowserState copyWith({
    List<BuddyLive>? lives,
    String? activeTab,
    String? category,
    String? replayScope,
    bool? isLoading,
    String? cursor,
    bool? hasMore,
    String? error,
    bool clearError = false,
    bool clearCursor = false,
  }) {
    return LiveBrowserState(
      lives: lives ?? this.lives,
      activeTab: activeTab ?? this.activeTab,
      category: category ?? this.category,
      replayScope: replayScope ?? this.replayScope,
      isLoading: isLoading ?? this.isLoading,
      cursor: clearCursor ? null : (cursor ?? this.cursor),
      hasMore: hasMore ?? this.hasMore,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class LiveBrowserNotifier extends Notifier<LiveBrowserState> {
  Timer? _replayTimer;
  int _replayPollAttempts = 0;

  /// ~2 minutes at one poll every 5s.
  static const _maxReplayPolls = 24;

  @override
  LiveBrowserState build() {
    ref.onDispose(() {
      _replayTimer?.cancel();
      _replayTimer = null;
    });
    return const LiveBrowserState();
  }

  LiveRepository get _repository => ref.read(liveRepositoryProvider);

  Future<void> browse({String? tab, String? category}) async {
    final t = tab ?? state.activeTab;
    final c = category ?? state.category;
    final mine = t == 'replays' && state.replayScope == 'mine';
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      activeTab: t,
      category: c,
    );
    try {
      final raw = await _repository.browse(tab: t, category: c, mine: mine);
      final pagination = envelopePagination(raw);
      final cursor = _extractCursor(pagination?['next'] as String?);
      state = state.copyWith(
        lives: parseLiveList(raw),
        isLoading: false,
        clearError: true,
        cursor: cursor,
        clearCursor: cursor == null,
        hasMore: hasNextPage(raw),
      );
      _scheduleReplayPolling();
    } catch (e) {
      _replayTimer?.cancel();
      _replayTimer = null;
      state = state.copyWith(
        isLoading: false,
        error: apiErrorMessage(e, fallback: 'Could not load lives.'),
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || !state.hasMore) return;
    try {
      final raw = await _repository.browse(
        tab: state.activeTab,
        category: state.category,
        cursor: state.cursor,
        mine: state.activeTab == 'replays' && state.replayScope == 'mine',
      );
      final pagination = envelopePagination(raw);
      final cursor = _extractCursor(pagination?['next'] as String?);
      state = state.copyWith(
        lives: [...state.lives, ...parseLiveList(raw)],
        clearError: true,
        cursor: cursor,
        clearCursor: cursor == null,
        hasMore: hasNextPage(raw),
      );
      _scheduleReplayPolling();
    } catch (e) {
      // Keep the loaded list and cursor so scrolling can retry; surface the
      // failure instead of swallowing it.
      state = state.copyWith(
        error: apiErrorMessage(e, fallback: 'Could not load more lives.'),
      );
    }
  }

  void setTab(String tab) {
    if (tab != state.activeTab) {
      _replayTimer?.cancel();
      _replayTimer = null;
      state = state.copyWith(
        lives: [],
        clearCursor: true,
        clearError: true,
        hasMore: true,
        replayScope: tab == 'replays' ? state.replayScope : 'all',
      );
      browse(tab: tab);
    }
  }

  void setReplayScope(String? scope) {
    state = state.copyWith(replayScope: scope ?? 'all');
    if (state.activeTab != 'replays') {
      state = state.copyWith(activeTab: 'replays');
    }
    browse(tab: state.activeTab, category: state.category);
  }

  void setCategory(String? category) {
    if (category != state.category) {
      // `copyWith` intentionally preserves nullable values when omitted, so
      // reset the whole browser state here to make the All chip actually
      // clear the server-side category filter.
      state = LiveBrowserState(
        activeTab: state.activeTab,
        replayScope: state.replayScope,
        hasMore: true,
        category: category,
      );
      browse(category: category);
    }
  }

  String? _extractCursor(String? next) {
    if (next == null || next.isEmpty) return null;
    final uri = Uri.tryParse(next);
    final cursor = uri?.queryParameters['cursor'];
    if (cursor != null && cursor.isNotEmpty) return cursor;
    // A bare cursor value (not a URL) is returned as-is; a URL without a
    // cursor param has no usable cursor.
    if (uri != null && uri.hasScheme) return null;
    return next;
  }

  // ── Replay processing polling ────────────────────────────────────────────

  void _scheduleReplayPolling() {
    _replayTimer?.cancel();
    _replayTimer = null;
    _replayPollAttempts = 0;
    final ids = state.lives.where(isReplayProcessing).map((l) => l.id).toList();
    if (ids.isEmpty) return;
    _replayTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _pollProcessingReplays(ids),
    );
  }

  Future<void> _pollProcessingReplays(List<String> ids) async {
    if (_replayPollAttempts >= _maxReplayPolls) {
      _replayTimer?.cancel();
      _replayTimer = null;
      return;
    }
    _replayPollAttempts++;
    final updated = [...state.lives];
    var changed = false;
    for (final id in ids) {
      final idx = updated.indexWhere((l) => l.id == id);
      if (idx < 0 || !isReplayProcessing(updated[idx])) continue;
      try {
        final raw = await _repository.getLive(id);
        final fresh = parseLiveDetail(raw);
        final j = updated.indexWhere((l) => l.id == id);
        if (j < 0) continue;
        updated[j] = fresh;
        changed = true;
      } catch (_) {
        // Keep polling; a failed detail fetch must not kill the timer.
      }
    }
    if (changed) state = state.copyWith(lives: updated);
    final remaining = state.lives.where(isReplayProcessing).toList();
    if (remaining.isEmpty || _replayPollAttempts >= _maxReplayPolls) {
      _replayTimer?.cancel();
      _replayTimer = null;
    }
  }
}

final liveBrowserProvider =
    NotifierProvider<LiveBrowserNotifier, LiveBrowserState>(
      LiveBrowserNotifier.new,
    );

final liveDetailProvider = FutureProvider.family<BuddyLive, String>((
  ref,
  liveId,
) async {
  final repo = ref.watch(liveRepositoryProvider);
  final raw = await repo.getLive(liveId);
  return parseLiveDetail(raw);
});

final userLivesProvider = FutureProvider.family<List<BuddyLive>, String>((
  ref,
  username,
) async {
  final repo = ref.watch(liveRepositoryProvider);
  final raw = await repo.getUserLives(username);
  return parseLiveList(raw);
});

/// Canonical live categories from `GET /lives/categories/`. Any failure (or
/// an empty list) falls back to the bundled const list so pickers and the
/// browser chips keep working offline.
final liveCategoriesProvider = FutureProvider<List<LiveCategory>>((ref) async {
  try {
    final repo = ref.watch(liveRepositoryProvider);
    final raw = await repo.getCategories();
    final parsed = parseLiveCategories(raw);
    if (parsed.isNotEmpty) return parsed;
  } catch (_) {
    // Offline / older server: fall through to the bundled fallback.
  }
  return fallbackLiveCategories();
});

final gymScheduleLivesProvider = FutureProvider.family<List<BuddyLive>, String>(
  (ref, gymId) async {
    final repo = ref.watch(liveRepositoryProvider);
    final raw = await repo.getGymSchedule(gymId);
    return parseLiveList(raw);
  },
);

/// Toggle an RSVP (creating one accepts an optional reminder preference,
/// in minutes; 0 = no reminder). The backend toggles on re-POST, and a
/// paid gym live may 400 with an insufficient-balance message — callers
/// surface [message] verbatim. Following refreshes the gym schedule and
/// the live detail/browser lists.
Future<({bool reminded, int? reminderMinutes, String? message})>
rsvpLiveWithReminder(
  WidgetRef ref,
  BuddyLive live, {
  int? reminderMinutes,
  String? gymId,
}) async {
  final repo = ref.read(liveRepositoryProvider);
  final body = reminderMinutes == null
      ? null
      : <String, dynamic>{'reminder_minutes': reminderMinutes};
  try {
    await repo.rsvp(live.id, body: body);
  } on DioException catch (e) {
    final msg =
        (e.response?.data is Map ? (e.response!.data as Map)['message'] : null)
            ?.toString();
    return (
      reminded: live.hasRsvped,
      reminderMinutes: live.rsvpReminderMinutes,
      message: msg,
    );
  }
  if (gymId != null) ref.invalidate(gymScheduleLivesProvider(gymId));
  ref.invalidate(liveDetailProvider(live.id));
  ref.invalidate(liveBrowserProvider);
  final nowReminded = !live.hasRsvped;
  return (
    reminded: nowReminded,
    reminderMinutes: nowReminded ? (reminderMinutes ?? 30) : null,
    message: null,
  );
}

final randomDropStatusProvider = FutureProvider<RandomDropStatus?>((ref) async {
  final repo = ref.watch(liveRepositoryProvider);
  try {
    final raw = await repo.getRandomDropStatus();
    final map = dataMap(raw);
    return map == null ? null : RandomDropStatus.fromJson(map);
  } catch (_) {
    return null;
  }
});

final liveRoomProvider = FutureProvider.family<LiveRoomData, String>((
  ref,
  liveId,
) async {
  final repo = ref.watch(liveRepositoryProvider);
  final raw = await repo.joinLive(liveId);
  AnalyticsService.instance.track(
    'live.joined',
    surface: 'live_room',
    objectType: 'live',
    objectId: liveId,
  );
  return LiveRoomData.fromJson(_parseLiveDetailMap(raw));
});

Map<String, dynamic> _parseLiveDetailMap(dynamic raw) {
  final map = dataMap(raw);
  if (map == null) throw const FormatException('Live room payload missing');
  return map;
}
