import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/repositories/gym_repository.dart';
import '../../../data/models/gym.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/models/geo_notice.dart';

final gymRepositoryProvider = Provider<GymRepository>((ref) {
  final dio = ref.watch(apiClientProvider2).dio;
  return GymRepository(dio);
});

final apiClientProvider2 = Provider<ApiClient>((_) => ApiClient());

Map<String, dynamic> _asMap(dynamic e) =>
    e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e as Map);

List<dynamic> _asRows(dynamic data) {
  if (data is List) return data;
  if (data is Map && data['results'] is List) return data['results'] as List;
  return const [];
}

List<Gym> _parseGymList(dynamic data) =>
    _asRows(data).map((e) => Gym.fromJson(_asMap(e))).toList();
List<GymMembership> _parseMemberList(dynamic data) =>
    _asRows(data).map((e) => GymMembership.fromJson(_asMap(e))).toList();
List<GymSchedulePost> _parseScheduleList(dynamic data) =>
    _asRows(data).map((e) => GymSchedulePost.fromJson(_asMap(e))).toList();
List<GymReview> _parseReviewList(dynamic data) =>
    _asRows(data).map((e) => GymReview.fromJson(_asMap(e))).toList();
List<JoinRequest> _parseJoinRequestList(dynamic data) =>
    _asRows(data).map((e) => JoinRequest.fromJson(_asMap(e))).toList();
List<GymEvent> _parseEventList(dynamic data) =>
    _asRows(data).map((e) => GymEvent.fromJson(_asMap(e))).toList();
List<GymCategory> _parseCategoryList(dynamic data) =>
    _asRows(data).map((e) => GymCategory.fromJson(_asMap(e))).toList();

class GymListState {
  final List<Gym> gyms;
  final bool isLoading;
  final String? error;
  final String? query;
  final String? categoryFilter;
  final String formatFilter;
  final bool myGyms;
  final String? city;
  final bool verifiedOnly;
  final String ordering;
  final double? lat;
  final double? lng;
  final double? radiusKm;
  final GeoNotice? geo;

  const GymListState({
    this.gyms = const [],
    this.isLoading = false,
    this.error,
    this.query,
    this.categoryFilter,
    this.formatFilter = 'all',
    this.myGyms = false,
    this.city,
    this.verifiedOnly = false,
    this.ordering = 'members',
    this.lat,
    this.lng,
    this.radiusKm,
    this.geo,
  });

  GymListState copyWith({
    List<Gym>? gyms,
    bool? isLoading,
    String? error,
    bool clearError = false,
    String? query,
    bool clearQuery = false,
    String? categoryFilter,
    bool clearCategory = false,
    String? formatFilter,
    bool? myGyms,
    String? city,
    bool clearCity = false,
    bool? verifiedOnly,
    String? ordering,
    double? lat,
    double? lng,
    double? radiusKm,
    bool clearRadius = false,
    GeoNotice? geo,
    bool clearGeo = false,
    bool clearCoords = false,
  }) {
    return GymListState(
      gyms: gyms ?? this.gyms,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      query: clearQuery ? null : (query ?? this.query),
      categoryFilter: clearCategory
          ? null
          : (categoryFilter ?? this.categoryFilter),
      formatFilter: formatFilter ?? this.formatFilter,
      myGyms: myGyms ?? this.myGyms,
      city: clearCity ? null : (city ?? this.city),
      verifiedOnly: verifiedOnly ?? this.verifiedOnly,
      ordering: ordering ?? this.ordering,
      lat: clearCoords ? null : (lat ?? this.lat),
      lng: clearCoords ? null : (lng ?? this.lng),
      radiusKm: clearRadius ? null : (radiusKm ?? this.radiusKm),
      geo: clearGeo ? null : (geo ?? this.geo),
    );
  }
}

class GymListNotifier extends Notifier<GymListState> {
  @override
  GymListState build() => const GymListState();

  GymRepository get _repository => ref.read(gymRepositoryProvider);

  Future<void> loadGyms({
    String? query,
    bool clearQuery = false,
    String? category,
    bool clearCategory = false,
    String? format,
    bool? my,
    String? city,
    bool clearCity = false,
    bool? verified,
    String? ordering,
    double? lat,
    double? lng,
    double? radiusKm,
    bool clearRadius = false,
  }) async {
    final fmt = format ?? state.formatFilter;
    final useLat = lat ?? state.lat;
    final useLng = lng ?? state.lng;
    final useGeo = useLat != null && useLng != null && fmt != 'virtual';
    final useRadius = clearRadius ? null : (radiusKm ?? state.radiusKm);
    final nextMy = my ?? state.myGyms;
    final nextCity = clearCity ? null : (city ?? state.city);
    final nextVerified = verified ?? state.verifiedOnly;
    final nextOrdering = ordering ?? state.ordering;
    final effectiveOrdering = useGeo && nextOrdering == 'members'
        ? 'nearest'
        : nextOrdering;
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      query: query,
      clearQuery: clearQuery,
      categoryFilter: category,
      clearCategory: clearCategory,
      formatFilter: fmt,
      myGyms: nextMy,
      city: nextCity,
      clearCity: clearCity,
      verifiedOnly: nextVerified,
      ordering: ordering,
      lat: useLat,
      lng: useLng,
      radiusKm: useRadius,
      clearRadius: clearRadius,
      clearGeo: !useGeo,
    );
    try {
      final raw = await _repository.getGyms(
        query: clearQuery ? null : (query ?? state.query),
        category: clearCategory ? null : (category ?? state.categoryFilter),
        my: nextMy ? true : null,
        city: nextCity,
        verified: nextVerified ? true : null,
        delivery: fmt == 'all' ? null : fmt,
        lat: useGeo ? useLat : null,
        lng: useGeo ? useLng : null,
        radiusKm: useGeo ? useRadius : null,
        ordering: effectiveOrdering,
      );
      final gyms = _parseGymList(raw['data']);
      if (useGeo) {
        gyms.sort(
          (a, b) => (a.distanceKm ?? double.infinity).compareTo(
            b.distanceKm ?? double.infinity,
          ),
        );
      }
      GeoNotice? geo;
      final geoJson = raw['geo'];
      if (geoJson is Map<String, dynamic>) geo = GeoNotice.fromJson(geoJson);
      state = state.copyWith(
        gyms: gyms,
        isLoading: false,
        clearError: true,
        geo: geo,
        clearGeo: geo == null,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: apiErrorMessage(e, fallback: 'Could not load gyms.'),
      );
    }
  }

  void setCoords(double? lat, double? lng) {
    if (lat == null || lng == null) {
      state = state.copyWith(clearCoords: true);
    } else {
      state = state.copyWith(lat: lat, lng: lng);
    }
  }

  void setRadius(double? radiusKm) {
    state = state.copyWith(radiusKm: radiusKm, clearRadius: radiusKm == null);
  }
}

final gymListProvider = NotifierProvider<GymListNotifier, GymListState>(
  GymListNotifier.new,
);

final gymDetailProvider = FutureProvider.family<Gym, String>((ref, slug) async {
  final repo = ref.watch(gymRepositoryProvider);
  final raw = await repo.getGym(slug);
  return Gym.fromJson(_asMap(raw['data']));
});

/// Pending gym invites addressed to me (by profile or email).
final myGymInvitesProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final repo = ref.watch(gymRepositoryProvider);
  final raw = await repo.getMyGymInvites();
  final data = raw['data'];
  if (data is List) {
    return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }
  return const [];
});

final membersProvider = FutureProvider.family<List<GymMembership>, String>((
  ref,
  slug,
) async {
  final repo = ref.watch(gymRepositoryProvider);
  final raw = await repo.getMembers(slug);
  return _parseMemberList(raw['data']);
});

final schedulePostsProvider =
    FutureProvider.family<List<GymSchedulePost>, String>((ref, slug) async {
      final repo = ref.watch(gymRepositoryProvider);
      final raw = await repo.getSchedulePosts(slug);
      return _parseScheduleList(raw['data']);
    });

final reviewsProvider = FutureProvider.family<List<GymReview>, String>((
  ref,
  slug,
) async {
  final repo = ref.watch(gymRepositoryProvider);
  final raw = await repo.getReviews(slug);
  return _parseReviewList(raw['data']);
});

final joinRequestsProvider = FutureProvider.family<List<JoinRequest>, String>((
  ref,
  slug,
) async {
  final repo = ref.watch(gymRepositoryProvider);
  final raw = await repo.getJoinRequests(slug);
  return _parseJoinRequestList(raw['data']);
});

final gymEventsProvider = FutureProvider.family<List<GymEvent>, String>((
  ref,
  slug,
) async {
  final repo = ref.watch(gymRepositoryProvider);
  final raw = await repo.getEvents(slug);
  return _parseEventList(raw['data']);
});

/// Revenue tab: raw wallet payload (balance artifacts, ledger, donations).
/// Kept as a map because the shape is a ledger summary, not a domain model.
final gymWalletProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, slug) async {
  final repo = ref.watch(gymRepositoryProvider);
  final raw = await repo.getGymWallet(slug);
  return Map<String, dynamic>.from(raw['data'] as Map? ?? const {});
});

/// Setup tab: completed onboarding steps, notes and completion time.
final gymOnboardingChecklistProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, slug) async {
  final repo = ref.watch(gymRepositoryProvider);
  final raw = await repo.getOnboardingChecklist(slug);
  return Map<String, dynamic>.from(raw['data'] as Map? ?? const {});
});

final gymCategoriesProvider = FutureProvider<List<GymCategory>>((ref) async {
  final repo = ref.watch(gymRepositoryProvider);
  final raw = await repo.getCategories();
  return _parseCategoryList(raw['data']);
});

// ── Ownership ───────────────────────────────────────────────────────────────
//
// Gym memberships that may *edit the business*, as opposed to merely being in
// it. Mirrors `GYM_STATION_ROLES` in `backend/apps/marketplace/views.py` and
// the owner/co-owner check in `GymManage.tsx`: a `staff` or `trainer`
// membership manages people, not the gym itself.

const Set<String> kGymOwnerRoles = {'owner', 'co_owner'};

/// Roles that may approve join requests. A moderator can, which is why this is
/// deliberately wider than [kGymOwnerRoles].
const Set<String> kGymAdminRoles = {'owner', 'co_owner', 'moderator'};

bool isGymOwnerRole(String? role) => kGymOwnerRoles.contains(role);

bool isGymAdminRole(String? role) => kGymAdminRoles.contains(role);

/// A gym the caller owns or co-owns.
///
/// `isVerified` and `hasVerifiedPractitioner` come from the gym list payload
/// and let the app offer the right next step ("verify your gym" vs "invite a
/// practitioner") instead of a create button the server will refuse.
class OwnedGym {
  final String id;
  final String handle;
  final String name;
  final bool isVerified;
  final bool hasVerifiedPractitioner;

  const OwnedGym({
    required this.id,
    required this.handle,
    required this.name,
    this.isVerified = false,
    this.hasVerifiedPractitioner = false,
  });
}

/// The gyms the caller owns, derived from `GET /gyms/?my=true`.
///
/// `my: true` returns every gym the caller *belongs to* — membership alone is
/// not ownership — so the `membership_role` the caller already holds is the
/// filter. There is no "gyms I own" endpoint, so this is a derivation rather
/// than a separate call.
final ownedGymsProvider = FutureProvider<List<OwnedGym>>((ref) async {
  final repo = ref.watch(gymRepositoryProvider);
  final raw = await repo.getGyms(my: true);
  final data = raw['data'];
  final rows = <Map<String, dynamic>>[];
  if (data is List) {
    rows.addAll(data.whereType<Map<String, dynamic>>());
  } else if (data is Map) {
    final results = data['results'];
    if (results is List) rows.addAll(results.whereType<Map<String, dynamic>>());
  }

  final owned = <OwnedGym>[];
  for (final row in rows) {
    final role = '${row['membership_role'] ?? ''}'.trim();
    if (!kGymOwnerRoles.contains(role)) continue;
    final id = '${row['id'] ?? ''}'.trim();
    final handle = '${row['handle'] ?? ''}'.trim();
    if (id.isEmpty || handle.isEmpty) continue;
    final name = '${row['name'] ?? ''}'.trim();
    owned.add(OwnedGym(
      id: id,
      handle: handle,
      name: name.isEmpty ? handle : name,
      isVerified: row['is_verified'] == true,
      hasVerifiedPractitioner: row['has_verified_practitioner'] == true,
    ));
  }
  return owned;
});
