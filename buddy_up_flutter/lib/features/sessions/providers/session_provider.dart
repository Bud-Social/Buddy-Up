import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/repositories/session_repository.dart';
import '../../../data/models/session.dart';
import '../../../core/api/api_client.dart';
import '../../../core/cache/with_cache.dart';

final sessionRepositoryProvider = Provider<SessionRepository>((ref) {
  final dio = ref.watch(apiClientProvider9).dio;
  return SessionRepository(dio);
});

final apiClientProvider9 = Provider<ApiClient>((_) => ApiClient());

List<TrainerProfile> _parseTrainerList(dynamic data) => (data as List)
    .map((e) => TrainerProfile.fromJson(e as Map<String, dynamic>))
    .toList();

List<BookingSession> _parseBookingList(dynamic data) => (data as List)
    .map((e) => BookingSession.fromJson(e as Map<String, dynamic>))
    .toList();

final trainersProvider = FutureProvider<List<TrainerProfile>>((ref) async {
  return withCache(ref, 'trainers', () async {
    final repo = ref.watch(sessionRepositoryProvider);
    final raw = await repo.getTrainers(0, 50);
    return _parseTrainerList(raw['data']);
  });
});

final trainerProvider = FutureProvider.family<TrainerProfile, String>((
  ref,
  username,
) async {
  final repo = ref.watch(sessionRepositoryProvider);
  final raw = await repo.getTrainer(username);
  return TrainerProfile.fromJson(raw['data'] as Map<String, dynamic>);
});

final trainerAvailabilityProvider =
    FutureProvider.family<List<AvailabilitySlot>, String>((
      ref,
      username,
    ) async {
      final repo = ref.watch(sessionRepositoryProvider);
      final raw = await repo.getTrainerAvailability(username);
      return (raw['data'] as List)
          .map((e) => AvailabilitySlot.fromJson(e as Map<String, dynamic>))
          .toList();
    });

final trainerAnalyticsProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, username) async {
      final repo = ref.watch(sessionRepositoryProvider);
      final raw = await repo.getTrainerAnalytics(username);
      final data = raw['data'];
      return data is Map
          ? Map<String, dynamic>.from(data)
          : const <String, dynamic>{};
    });

final trainerReviewsProvider =
    FutureProvider.family<List<SessionReview>, String>((ref, username) async {
      final repo = ref.watch(sessionRepositoryProvider);
      final raw = await repo.getTrainerReviews(username);
      return (raw['data'] as List)
          .map((e) => SessionReview.fromJson(e as Map<String, dynamic>))
          .toList();
    });

final mySessionsProvider = FutureProvider<List<BookingSession>>((ref) async {
  return withCache(ref, 'my_sessions', () async {
    final repo = ref.watch(sessionRepositoryProvider);
    final raw = await repo.getMySessions(0, 50);
    return _parseBookingList(raw['data']);
  });
});

/// Trainer list tabs. [apiValue] is the backend `tab=` vocabulary
/// (`coach|trainer|practitioner|therapist`).
enum TrainerTab { coach, trainer, practitioner, therapist }

extension TrainerTabX on TrainerTab {
  String get apiValue => name;

  String get pluralLabel => switch (this) {
    TrainerTab.coach => 'Coaches',
    TrainerTab.trainer => 'Trainers',
    TrainerTab.practitioner => 'Medical practitioners',
    TrainerTab.therapist => 'Therapists',
  };

  String get singularLabel => switch (this) {
    TrainerTab.coach => 'coach',
    TrainerTab.trainer => 'trainer',
    TrainerTab.practitioner => 'practitioner',
    TrainerTab.therapist => 'therapist',
  };

  /// Category-application value for "Become a …" on this tab. The backend
  /// accepts `coach`/`trainer`/`practitioner`/`therapist` as distinct
  /// category-application types, so the tab value is the category.
  String get applicationCategory => apiValue;

  String get becomeLabel => 'Become a $singularLabel';
}

/// Pure query builder for `GET /sessions/trainers/` — kept free of Riverpod
/// and geolocator so the tab/filter → params mapping can be unit-tested.
Map<String, dynamic> buildTrainerListQuery({
  TrainerTab tab = TrainerTab.coach,
  bool certified = false,
  bool endorsed = false,
  bool nearby = false,
  double? lat,
  double? lng,
  double radiusKm = 25,
  String? gym,
  int offset = 0,
  int limit = 20,
}) {
  final trimmedGym = gym?.trim();
  return {
    'tab': tab.apiValue,
    if (certified) 'certified': 'true',
    if (endorsed) 'endorsed': 'true',
    if (nearby) ...{
      'nearby': 'true',
      'lat': ?lat,
      'lng': ?lng,
      'radius_km': radiusKm,
    },
    if (trimmedGym != null && trimmedGym.isNotEmpty) 'gym': trimmedGym,
    'offset': offset,
    'limit': limit,
  };
}

class PaginatedTrainerState {
  final List<TrainerProfile> trainers;
  final bool isLoadingMore;
  final bool hasMore;
  final int offset;
  final TrainerTab tab;
  final bool certified;
  final bool endorsed;
  final bool nearby;
  final double? lat;
  final double? lng;
  final double radiusKm;
  final String? gym;

  const PaginatedTrainerState({
    this.trainers = const [],
    this.isLoadingMore = false,
    this.hasMore = true,
    this.offset = 0,
    this.tab = TrainerTab.coach,
    this.certified = false,
    this.endorsed = false,
    this.nearby = false,
    this.lat,
    this.lng,
    this.radiusKm = 25,
    this.gym,
  });

  PaginatedTrainerState copyWith({
    List<TrainerProfile>? trainers,
    bool? isLoadingMore,
    bool? hasMore,
    int? offset,
    TrainerTab? tab,
    bool? certified,
    bool? endorsed,
    bool? nearby,
    double? lat,
    double? lng,
    double? radiusKm,
    String? gym,
    bool clearCoords = false,
    bool clearGym = false,
  }) {
    return PaginatedTrainerState(
      trainers: trainers ?? this.trainers,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      offset: offset ?? this.offset,
      tab: tab ?? this.tab,
      certified: certified ?? this.certified,
      endorsed: endorsed ?? this.endorsed,
      nearby: nearby ?? this.nearby,
      lat: clearCoords ? null : (lat ?? this.lat),
      lng: clearCoords ? null : (lng ?? this.lng),
      radiusKm: radiusKm ?? this.radiusKm,
      gym: clearGym ? null : (gym ?? this.gym),
    );
  }
}

class PaginatedTrainerNotifier extends Notifier<PaginatedTrainerState> {
  int _generation = 0;

  @override
  PaginatedTrainerState build() => const PaginatedTrainerState();

  SessionRepository get _repository => ref.read(sessionRepositoryProvider);

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore) return;
    final generation = _generation;
    final snapshot = state;
    state = state.copyWith(isLoadingMore: true);
    try {
      final query = buildTrainerListQuery(
        tab: snapshot.tab,
        certified: snapshot.certified,
        endorsed: snapshot.endorsed,
        nearby: snapshot.nearby,
        lat: snapshot.lat,
        lng: snapshot.lng,
        radiusKm: snapshot.radiusKm,
        gym: snapshot.gym,
        offset: snapshot.offset,
        limit: 20,
      );
      final raw = await _repository.getTrainers(
        snapshot.offset,
        20,
        tab: query['tab'] as String,
        certified: snapshot.certified ? true : null,
        endorsed: snapshot.endorsed ? true : null,
        nearby: snapshot.nearby ? true : null,
        lat: snapshot.nearby ? snapshot.lat : null,
        lng: snapshot.nearby ? snapshot.lng : null,
        radiusKm: snapshot.nearby ? snapshot.radiusKm : null,
        gym: snapshot.gym,
      );
      if (generation != _generation) return;
      final data = raw['data'] as List;
      final items = data
          .map((e) => TrainerProfile.fromJson(e as Map<String, dynamic>))
          .toList();
      state = state.copyWith(
        trainers: [...state.trainers, ...items],
        isLoadingMore: false,
        hasMore: items.length >= 20,
        offset: state.offset + items.length,
      );
    } catch (_) {
      if (generation != _generation) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }

  /// Reset pagination (keeping the other filters) and load the first page.
  Future<void> _resetAndLoad(PaginatedTrainerState next) async {
    _generation++;
    state = next;
    await loadMore();
  }

  PaginatedTrainerState _base({
    TrainerTab? tab,
    bool? certified,
    bool? endorsed,
    bool? nearby,
    double? lat,
    double? lng,
    double? radiusKm,
    String? gym,
    bool clearGym = false,
  }) {
    return PaginatedTrainerState(
      tab: tab ?? state.tab,
      certified: certified ?? state.certified,
      endorsed: endorsed ?? state.endorsed,
      nearby: nearby ?? state.nearby,
      lat: nearby == false ? null : (lat ?? state.lat),
      lng: nearby == false ? null : (lng ?? state.lng),
      radiusKm: radiusKm ?? state.radiusKm,
      gym: clearGym ? null : (gym ?? state.gym),
    );
  }

  Future<void> setTab(TrainerTab tab) async {
    if (tab == state.tab && state.trainers.isNotEmpty) return;
    await _resetAndLoad(_base(tab: tab));
  }

  Future<void> setCertified(bool certified) async {
    if (certified == state.certified) return;
    await _resetAndLoad(_base(certified: certified));
  }

  Future<void> setEndorsed(bool endorsed) async {
    if (endorsed == state.endorsed) return;
    await _resetAndLoad(_base(endorsed: endorsed));
  }

  /// Enable Nearby with already-resolved coordinates (the screen owns
  /// geolocator permission/position so this stays platform-free).
  Future<void> setNearbyCoords(
    double lat,
    double lng, {
    double radiusKm = 25,
  }) async {
    await _resetAndLoad(
      _base(nearby: true, lat: lat, lng: lng, radiusKm: radiusKm),
    );
  }

  Future<void> clearNearby() async {
    if (!state.nearby) return;
    await _resetAndLoad(_base(nearby: false));
  }

  Future<void> setGym(String? gym) async {
    await _resetAndLoad(_base(gym: gym, clearGym: gym == null));
  }

  Future<void> refresh() async {
    await _resetAndLoad(
      _base(
        tab: state.tab,
        certified: state.certified,
        endorsed: state.endorsed,
        nearby: state.nearby,
        lat: state.lat,
        lng: state.lng,
        radiusKm: state.radiusKm,
        gym: state.gym,
      ),
    );
  }
}

final paginatedTrainersProvider =
    NotifierProvider<PaginatedTrainerNotifier, PaginatedTrainerState>(
      PaginatedTrainerNotifier.new,
    );

class PaginatedSessionState {
  final List<BookingSession> sessions;
  final bool isLoadingMore;
  final bool hasMore;
  final int offset;

  const PaginatedSessionState({
    this.sessions = const [],
    this.isLoadingMore = false,
    this.hasMore = true,
    this.offset = 0,
  });

  PaginatedSessionState copyWith({
    List<BookingSession>? sessions,
    bool? isLoadingMore,
    bool? hasMore,
    int? offset,
  }) {
    return PaginatedSessionState(
      sessions: sessions ?? this.sessions,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      offset: offset ?? this.offset,
    );
  }
}

class PaginatedSessionNotifier extends Notifier<PaginatedSessionState> {
  @override
  PaginatedSessionState build() => const PaginatedSessionState();

  SessionRepository get _repository => ref.read(sessionRepositoryProvider);

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final raw = await _repository.getMySessions(state.offset, 20);
      final data = raw['data'] as List;
      final items = data
          .map((e) => BookingSession.fromJson(e as Map<String, dynamic>))
          .toList();
      state = state.copyWith(
        sessions: [...state.sessions, ...items],
        isLoadingMore: false,
        hasMore: items.length >= 20,
        offset: state.offset + items.length,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<void> refresh() async {
    state = const PaginatedSessionState();
    await loadMore();
  }
}

final paginatedSessionsProvider =
    NotifierProvider<PaginatedSessionNotifier, PaginatedSessionState>(
      PaginatedSessionNotifier.new,
    );

final myAvailabilityProvider = FutureProvider<List<AvailabilitySlot>>((
  ref,
) async {
  final repo = ref.watch(sessionRepositoryProvider);
  final raw = await repo.getMyAvailability();
  return (raw['data'] as List)
      .map((e) => AvailabilitySlot.fromJson(e as Map<String, dynamic>))
      .toList();
});

final programmeWeeksProvider =
    FutureProvider.family<List<ProgrammeWeek>, String>((
      ref,
      programmeId,
    ) async {
      final repo = ref.watch(sessionRepositoryProvider);
      final raw = await repo.getProgrammeWeeks(programmeId);
      return (raw['data'] as List)
          .map((e) => ProgrammeWeek.fromJson(e as Map<String, dynamic>))
          .toList();
    });

final myEnrollmentsProvider = FutureProvider<List<ProgrammeEnrollment>>((
  ref,
) async {
  final repo = ref.watch(sessionRepositoryProvider);
  final raw = await repo.getMyEnrollments();
  return (raw['data'] as List)
      .map((e) => ProgrammeEnrollment.fromJson(e as Map<String, dynamic>))
      .toList();
});
