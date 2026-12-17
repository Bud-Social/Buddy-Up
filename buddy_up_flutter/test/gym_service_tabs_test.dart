import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/cache/cache_provider.dart';
import 'package:buddy_up_flutter/core/cache/cache_service.dart';
import 'package:buddy_up_flutter/core/theme/app_theme.dart';
import 'package:buddy_up_flutter/data/models/gym.dart';
import 'package:buddy_up_flutter/data/repositories/gym_repository.dart';
import 'package:buddy_up_flutter/data/repositories/marketplace_repository.dart';
import 'package:buddy_up_flutter/data/repositories/session_repository.dart';
import 'package:buddy_up_flutter/features/gym/providers/gym_provider.dart';
import 'package:buddy_up_flutter/features/gym/widgets/gym_service_tabs.dart';
import 'package:buddy_up_flutter/features/marketplace/providers/marketplace_provider.dart';
import 'package:buddy_up_flutter/features/sessions/providers/session_provider.dart';

/// Memory-only cache: the real CacheService writes files through
/// path_provider, which has no implementation under flutter_test.
class _MemoryCache extends CacheService {
  _MemoryCache() : super('unused');

  @override
  Future<void> set(String key, dynamic data, {Duration? ttl}) async {}

  @override
  Future<T?> get<T>(String key, {T Function(dynamic)? fromJson}) async => null;

  @override
  bool isExpired(String key, {Duration ttl = const Duration(minutes: 5)}) =>
      true;

  @override
  Future<void> invalidate(String key) async {}
}

Gym _gym() => Gym.fromJson({
      'id': 'g1',
      'name': 'Karura Fitness',
      'handle': 'karura',
      'category': 'fitness',
      'member_count': 120,
      'is_member': true,
      'created_at': '2026-01-01T00:00:00Z',
    });

Map<String, dynamic> _trainerJson({
  String username = 'coach-ann',
  String displayName = 'Ann Coach',
  String role = 'coach',
}) =>
    {
      'username': username,
      'display_name': displayName,
      'avatar_url': '',
      'specialties': ['strength'],
      'professional_role': role,
      'endorsed_by_gyms': [
        {'id': 'g1', 'name': 'Karura Fitness', 'handle': 'karura'},
      ],
    };

Map<String, dynamic> _bookingJson() => {
      'id': 'b1',
      'trainer_username': 'coach-ann',
      'trainer_name': 'Ann Coach',
      'trainer_avatar': '',
      'student_username': 'me',
      'scheduled_date': '2026-12-20',
      'scheduled_time': '10:00',
      'status': 'confirmed',
      'duration_minutes': 60,
      'session_type': 'one_on_one',
      'created_at': '2026-12-01T00:00:00Z',
    };

Map<String, dynamic> _mealPlanJson() => {
      'id': 'mp1',
      'creator_id': 'c1',
      'title': 'Lean Bulk',
      'description': 'desc',
      'diet_type': 'high-protein',
      'duration_weeks': 12,
      'calorie_range': '2200-2500',
      'price_artifacts': {'burpee': 30},
      'preview_day': <String, dynamic>{},
      'creator_data': {
        'username': 'chef',
        'display_name': 'Chef',
        'avatar_url': '',
      },
      'created_at': '2026-01-01T00:00:00Z',
    };

Map<String, dynamic> _programmeJson() => {
      'id': 'tp1',
      'creator_id': 'c1',
      'title': 'Power Start',
      'description': 'desc',
      'category': 'strength',
      'duration_weeks': 8,
      'price_artifacts': {'burpee': 20},
      'creator_data': {
        'username': 'coach',
        'display_name': 'Coach',
        'avatar_url': '',
      },
      'created_at': '2026-01-01T00:00:00Z',
    };

/// One Dio answering every endpoint the tabs call, so each test only
/// overrides providers with real repository instances.
Dio _dio({int availabilityDay = 0}) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final path = options.path;
        dynamic body;
        if (path.startsWith('/sessions/trainers/') &&
            path.endsWith('/availability/')) {
          body = {
            'data': [
              {
                'id': 'slot-1',
                'day_of_week': availabilityDay,
                'start_time': '09:00',
                'end_time': '10:00',
                'is_booked': false,
              },
            ],
          };
        } else if (path == '/sessions/trainers/') {
          body = {
            'data': [
              _trainerJson(),
              _trainerJson(
                username: 'therapist-b',
                displayName: 'Bea Therapist',
                role: 'therapist',
              ),
            ],
          };
        } else if (path == '/sessions/my/') {
          body = {
            'data': [_bookingJson()],
          };
        } else if (path == '/marketplace/meal-plans/') {
          body = {
            'data': [_mealPlanJson()],
          };
        } else if (path == '/marketplace/programmes/') {
          body = {
            'data': [_programmeJson()],
          };
        } else if (path == '/gyms/karura/shops/') {
          body = {
            'data': [
              {
                'shop': {
                  'id': 's1',
                  'name': 'Karura Store',
                  'handle': 'karura-store',
                },
                'is_primary': true,
                'products': [
                  {
                    'id': 'p1',
                    'name': 'Chalk',
                    'price_artifacts': {'burpee': 40},
                  },
                ],
              },
            ],
          };
        } else {
          body = {'data': <String, dynamic>{}};
        }
        handler.resolve(
          Response(requestOptions: options, statusCode: 200, data: body),
        );
      },
    ),
  );
  return dio;
}

Widget _app(Widget child, {int availabilityDay = 0}) {
  final dio = _dio(availabilityDay: availabilityDay);
  return ProviderScope(
    overrides: [
      gymRepositoryProvider.overrideWithValue(GymRepository(dio)),
      sessionRepositoryProvider.overrideWithValue(SessionRepository(dio)),
      marketplaceRepositoryProvider
          .overrideWithValue(MarketplaceRepository(dio)),
      cacheServiceProvider.overrideWith((ref) async => _MemoryCache()),
    ],
    child: MaterialApp(
      theme: buildBuddyTheme(),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('sessions tab shows my bookings and open trainers', (tester) async {
    await tester.pumpWidget(
      _app(GymSessionsTab(slug: 'karura', gym: _gym())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your bookings at Karura Fitness'), findsOneWidget);
    expect(find.text('one_on_one with coach-ann'), findsOneWidget);
    expect(find.text('2026-12-20 10:00'), findsOneWidget);
    expect(find.text('Open sessions at Karura Fitness'), findsOneWidget);
    expect(find.text('Ann Coach'), findsOneWidget);
  });

  testWidgets('coaches tab filters by role and books from the calendar',
      (tester) async {
    // The calendar sits below the default 600px viewport, and the nested
    // (non-scrollable) grid swallows ensureVisible, so give the test a tall view.
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final today = DateTime.now();
    await tester.pumpWidget(
      _app(
        GymCoachesTab(slug: 'karura', gym: _gym()),
        // Backend vocabulary: 0 = Monday … 6 = Sunday.
        availabilityDay: today.weekday - 1,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Coaches'), findsOneWidget);
    expect(find.text('Ann Coach'), findsOneWidget);

    await tester.tap(find.text('Therapists'));
    await tester.pumpAndSettle();
    expect(find.text('Bea Therapist'), findsOneWidget);

    // Expand the calendar and open today's slots.
    await tester.tap(find.text('Bea Therapist'));
    await tester.pumpAndSettle();
    final dayCell = find.byKey(ValueKey('cal-day-${today.day}'));
    await tester.ensureVisible(dayCell);
    await tester.tap(dayCell);
    await tester.pumpAndSettle();

    expect(find.textContaining('Member rate'), findsOneWidget);
    expect(find.textContaining('Non-member'), findsOneWidget);
    expect(find.text('09:00 – 10:00'), findsOneWidget);
  });

  testWidgets('offerings tab lists this gym\'s meal plans and programmes',
      (tester) async {
    await tester.pumpWidget(
      _app(GymOfferingsTab(slug: 'karura', gym: _gym())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Meal plans'), findsOneWidget);
    expect(find.text('Lean Bulk'), findsOneWidget);
    expect(find.text('high-protein · 12 weeks'), findsOneWidget);
    expect(find.text('Programmes'), findsOneWidget);
    expect(find.text('Power Start'), findsOneWidget);
    expect(find.text('strength · 8 weeks'), findsOneWidget);
  });

  testWidgets('shop tab renders linked shops and their products',
      (tester) async {
    await tester.pumpWidget(_app(GymShopTab(slug: 'karura', gym: _gym())));
    await tester.pumpAndSettle();

    expect(find.text('Karura Store'), findsOneWidget);
    expect(find.text('Chalk'), findsOneWidget);
    expect(find.text('40 burpee'), findsOneWidget);
  });
}
