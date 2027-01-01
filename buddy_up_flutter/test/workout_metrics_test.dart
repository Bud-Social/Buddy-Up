import 'package:buddy_up_flutter/core/analytics/analytics_service.dart';
import 'package:buddy_up_flutter/core/auth/auth_provider.dart';
import 'package:buddy_up_flutter/data/models/post.dart';
import 'package:buddy_up_flutter/data/models/profile.dart';
import 'package:buddy_up_flutter/data/repositories/feed_repository.dart';
import 'package:buddy_up_flutter/features/feed/providers/feed_provider.dart';
import 'package:buddy_up_flutter/features/feed/widgets/post_card.dart';
import 'package:buddy_up_flutter/features/feed/widgets/workout_metrics.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseWorkoutMetricsResult', () {
    test('strength payload formats sets/reps/kg and ignores source', () {
      final result = parseWorkoutMetricsResult({
        'exercise': 'Bench Press',
        'sets': 4,
        'reps': 10,
        'weight_kg': 60,
        'source': 'timer',
      }, 'workout_log');

      expect(result, isNotNull);
      expect(result!.title, 'Bench Press');
      expect(result.metrics, [
        (label: 'Sets', value: '4', orange: false),
        (label: 'Reps', value: '10', orange: false),
        (label: 'kg', value: '60', orange: true),
      ]);
      expect(result.routePoints, isEmpty);
    });

    test('activity payload formats distance/time/pace/steps/calories', () {
      final result = parseWorkoutMetricsResult({
        'activity_type': 'run',
        'distance_meters': 5000,
        'duration_seconds': 1500,
        'steps': 1234,
        'calories_burned': 320,
        'source': 'gps',
        'route': [
          [51.5, -0.12],
          [51.51, -0.11],
        ],
      }, 'workout_log');

      expect(result, isNotNull);
      expect(result!.title, 'Run');
      expect(result.metrics, [
        (label: 'Distance', value: '5 km', orange: false),
        (label: 'Time', value: '25m', orange: false),
        (label: 'Pace', value: '5:00/km', orange: false),
        (label: 'Steps', value: '1,234', orange: false),
        (label: 'Calories', value: '320', orange: true),
        (label: 'Avg speed', value: '12 km/h', orange: false),
      ]);
      // Route points are Offset(lng, lat).
      expect(result.routePoints, [
        const Offset(-0.12, 51.5),
        const Offset(-0.11, 51.51),
      ]);
    });

    test('countdown payload formats count/target', () {
      final result = parseWorkoutMetricsResult({
        'countdown_reason': 'No Sugar',
        'count': 12,
        'target_count': 30,
        'unit': 'days',
        'elapsed_units': 12,
        'source': 'manual',
      }, 'countdown');

      expect(result, isNotNull);
      expect(result!.title, 'No Sugar');
      expect(result.metrics, [
        (label: 'days / 30', value: '12', orange: false),
      ]);
    });

    test('returns null for missing/unknown payloads', () {
      expect(parseWorkoutMetricsResult(null, 'workout_log'), isNull);
      expect(
        parseWorkoutMetricsResult({'source': 'gps'}, 'workout_log'),
        isNull,
      );
      expect(extractWorkoutRoutePoints({'route': 'nope'}), isEmpty);
    });
  });

  group('PostCard workout log', () {
    setUpAll(() {
      AnalyticsService.instance.track('test.warmup', surface: 'test');
    });

    Map<String, dynamic> postJson(
      String id,
      Map<String, dynamic> workout, {
      String postType = 'workout_log',
    }) => {
      'id': id,
      'post_type': postType,
      'author_data': {
        'user_id': 'uid-alice',
        'username': 'alice',
        'display_name': 'Alice',
        'avatar_url': '',
        'verification_status': 'none',
      },
      'workout_log_data': workout,
      'created_at': '2026-01-01T00:00:00Z',
    };

    ProviderScope wrap(Widget child) {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: {'data': <String, dynamic>{}},
            ),
          ),
        ),
      );
      return ProviderScope(
        overrides: [
          authProvider.overrideWith(
            () => _TestAuthNotifier(
              const AuthState(
                isAuthenticated: true,
                profile: Profile(
                  userId: 'uid-me',
                  username: 'me',
                  displayName: 'Me',
                  avatarUrl: '',
                ),
              ),
            ),
          ),
          feedRepositoryProvider.overrideWithValue(FeedRepository(dio)),
        ],
        child: MaterialApp(home: Scaffold(body: child)),
      );
    }

    Future<void> settleTree(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
    }

    testWidgets('strength payload shows formatted metrics, no raw chips', (
      tester,
    ) async {
      final post = Post.fromJson(
        postJson('p-strength', {
          'exercise': 'Bench Press',
          'sets': 4,
          'reps': 10,
          'weight_kg': 60,
          'source': 'timer',
        }),
      );
      await tester.pumpWidget(wrap(PostCard(post: post)));
      await tester.pump();

      expect(find.text('Bench Press'), findsOneWidget);
      expect(find.text('Sets'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('Reps'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
      expect(find.text('kg'), findsOneWidget);
      expect(find.text('60'), findsOneWidget);
      expect(find.textContaining('source'), findsNothing);
      await settleTree(tester);
    });

    testWidgets('activity payload shows formatted metrics and route', (
      tester,
    ) async {
      final post = Post.fromJson(
        postJson('p-activity', {
          'activity_type': 'run',
          'distance_meters': 5000,
          'duration_seconds': 1500,
          'steps': 1234,
          'calories_burned': 320,
          'source': 'gps',
          'route': [
            [51.5, -0.12],
            [51.51, -0.11],
          ],
        }),
      );
      await tester.pumpWidget(wrap(PostCard(post: post)));
      await tester.pump();

      expect(find.text('Run'), findsOneWidget);
      expect(find.text('5 km'), findsOneWidget);
      expect(find.text('25m'), findsOneWidget);
      expect(find.text('5:00/km'), findsOneWidget);
      expect(find.text('1,234'), findsOneWidget);
      expect(find.text('320'), findsOneWidget);
      expect(find.textContaining('source'), findsNothing);
      await settleTree(tester);
    });

    testWidgets('countdown payload shows formatted metrics, no raw chips', (
      tester,
    ) async {
      final post = Post.fromJson(
        postJson('p-countdown', {
          'countdown_reason': 'No Sugar',
          'count': 12,
          'target_count': 30,
          'unit': 'days',
          'elapsed_units': 12,
          'source': 'manual',
        }, postType: 'countdown'),
      );
      await tester.pumpWidget(wrap(PostCard(post: post)));
      await tester.pump();

      expect(find.text('No Sugar'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('days / 30'), findsOneWidget);
      expect(find.textContaining('source'), findsNothing);
      await settleTree(tester);
    });
  });
}

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this._state);

  final AuthState _state;

  @override
  AuthState build() => _state;
}
