import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:buddy_up_flutter/core/analytics/analytics_service.dart';
import 'package:buddy_up_flutter/core/auth/auth_provider.dart';
import 'package:buddy_up_flutter/data/models/post.dart';
import 'package:buddy_up_flutter/data/models/profile.dart';
import 'package:buddy_up_flutter/data/repositories/feed_repository.dart';
import 'package:buddy_up_flutter/features/feed/providers/feed_provider.dart';
import 'package:buddy_up_flutter/features/feed/widgets/post_card.dart';
import 'package:buddy_up_flutter/features/feed/widgets/repost_indicator.dart';
import 'package:buddy_up_flutter/router.dart';

// The analytics singleton's periodic flush timer would trip the
// pending-timer check if first created inside a test body.
void _warmAnalytics() =>
    AnalyticsService.instance.track('test.warmup', surface: 'test');

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this._state);
  final AuthState _state;
  @override
  AuthState build() => _state;
}

AuthState _signedIn() => const AuthState(
  isAuthenticated: true,
  isLoading: false,
  profile: const Profile(
    userId: 'uid-me',
    username: 'me',
    displayName: 'Me',
    avatarUrl: 'https://example.invalid/me.png',
  ),
);

ProviderScope _wrap(Widget child) {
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
      authProvider.overrideWith(() => _TestAuthNotifier(_signedIn())),
      feedRepositoryProvider.overrideWithValue(FeedRepository(dio)),
    ],
    child: MaterialApp(home: Scaffold(body: child)),
  );
}

Post _memberPostWithGym() => Post.fromJson({
  'id': 'post-1',
  'post_type': 'photo',
  'body': 'Morning session done',
  'created_at': '2026-12-01T08:00:00Z',
  'author_data': {
    'user_id': 'user-sam',
    'username': 'sam',
    'display_name': 'Sam Otieno',
    'avatar_url': '',
    'verification_status': 'none',
    'followed_by_viewer': true,
    'gym_context': {
      'id': 'gym-1',
      'name': 'Karura Gym',
      'handle': 'karura-gym',
      'is_verified': true,
      'tier': 'midlevel',
    },
  },
});

void main() {
  setUpAll(_warmAnalytics);
  group('gym byline', () {
    test('author_data parses gym_context alongside the human author', () {
      final post = _memberPostWithGym();
      expect(post.authorData.username, 'sam');
      expect(post.authorData.gymContext?.name, 'Karura Gym');
      expect(post.authorData.isGym, isFalse);
    });

    testWidgets('member post acted as gym still shows the member byline', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrap(
          SingleChildScrollView(child: PostCard(post: _memberPostWithGym())),
        ),
      );
      await tester.pump();

      expect(find.text('Sam Otieno'), findsOneWidget);
      expect(find.text('@sam'), findsOneWidget);
      expect(find.text('· via Karura Gym'), findsOneWidget);
      expect(find.byKey(const ValueKey('post-via-gym-label')), findsOneWidget);

      // Dispose first: PostCard cancels its view-focus timer in dispose.
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('repost ribbon names the member, via gym', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RepostIndicator(
              reposters: [
                ReposterData(
                  userId: 'user-sam',
                  username: 'sam',
                  displayName: 'Sam Otieno',
                  gymContext: GymContextData(
                    id: 'gym-1',
                    name: 'Karura Gym',
                    handle: 'karura-gym',
                    isVerified: true,
                    tier: 'midlevel',
                  ),
                ),
              ],
              username: 'alice',
            ),
          ),
        ),
      );

      final label = tester.widget<Text>(
        find.byKey(const ValueKey('repost-label')),
      );
      expect(label.data, 'Sam Otieno via Karura Gym reposted');
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('bottom nav insets', () {
    Future<double> shellBarHeight(WidgetTester tester, double inset) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewPadding = FakeViewPadding(bottom: inset);
      tester.view.padding = FakeViewPadding(bottom: inset);
      late GoRouter router;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(
              () => _TestAuthNotifier(
                const AuthState(isAuthenticated: true, isLoading: false),
              ),
            ),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              router = buildRouter(ref);
              return MaterialApp.router(routerConfig: router);
            },
          ),
        ),
      );
      // A few frames only: the full shell keeps tickers (banner/stories)
      // alive indefinitely, so pumpAndSettle would time out.
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final size = tester.getSize(find.byKey(const ValueKey('web-bottom-nav')));
      router.dispose();
      await tester.pumpWidget(const SizedBox());
      tester.view.resetViewPadding();
      tester.view.resetPadding();
      return size.height;
    }

    testWidgets('shell bar grows by the system inset', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final zero = await shellBarHeight(tester, 0);
      final inset = await shellBarHeight(tester, 48);
      expect(zero, 68);
      expect(inset, 68 + 48);
    });
  });
}
