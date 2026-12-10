import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:buddy_up_flutter/data/models/profile.dart';
import 'package:buddy_up_flutter/data/repositories/profile_repository.dart';
import 'package:buddy_up_flutter/features/feed/providers/feed_provider.dart';
import 'package:buddy_up_flutter/features/profile/buddy_list_screen.dart';

/// Records which username each connections endpoint was asked for, and
/// serves canned rows — enough to prove the screen keys off the profile
/// in the route instead of falling back to the signed-in user.
class _FakeProfileRepository extends Fake implements ProfileRepository {
  final requested = <String, String?>{};
  int myProfileCalls = 0;

  Map<String, dynamic> _row(String username, String name) => {
    'username': username,
    'display_name': name,
    'avatar_url': '',
  };

  @override
  Future<Profile> getMyProfile() async {
    myProfileCalls++;
    throw StateError('must not be called for another user\'s profile');
  }

  @override
  Future<dynamic> getBuddies(String username) async {
    requested['buddies'] = username;
    return {
      'results': [_row('buddya', 'Buddy A')],
    };
  }

  @override
  Future<dynamic> getFollowers(String username, int? page) async {
    requested['followers'] = username;
    return {
      'results': [_row('followerx', 'Follower X')],
    };
  }

  @override
  Future<dynamic> getFollowing(String username, int? page) async {
    requested['following'] = username;
    return {
      'results': [_row('followeeY', 'Followee Y')],
    };
  }
}

void main() {
  testWidgets(
    'connections screen loads the named user\'s lists, not the viewer\'s',
    (tester) async {
      final fake = _FakeProfileRepository();
      final router = GoRouter(
        initialLocation: '/profile/owner1/followers',
        routes: [
          GoRoute(
            path: '/profile/:username/followers',
            builder: (_, state) => BuddyListScreen(
              username: state.pathParameters['username'] ?? 'me',
              initialTab: 'followers',
            ),
          ),
          GoRoute(
            path: '/profile/:username/buddies',
            builder: (_, state) => BuddyListScreen(
              username: state.pathParameters['username'] ?? 'me',
            ),
          ),
          GoRoute(
            path: '/:username',
            builder: (_, state) => Scaffold(
              body: Text('PROFILE @${state.pathParameters['username']}'),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [profileRepositoryProvider.overrideWithValue(fake)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // All three lists were requested for the profile in the route...
      expect(fake.requested, {
        'buddies': 'owner1',
        'followers': 'owner1',
        'following': 'owner1',
      });
      // ...without resolving the viewer's own profile.
      expect(fake.myProfileCalls, 0);
      expect(find.text('@owner1'), findsOneWidget);
      expect(find.text('Follower X'), findsOneWidget);

      // Other tabs show the same user's data.
      await tester.tap(find.text('Buddies'));
      await tester.pumpAndSettle();
      expect(find.text('Buddy A'), findsOneWidget);
      await tester.tap(find.text('Following'));
      await tester.pumpAndSettle();
      expect(find.text('Followee Y'), findsOneWidget);

      // Tapping a row opens that connection's profile.
      await tester.tap(find.text('Followee Y'));
      await tester.pumpAndSettle();
      expect(find.text('PROFILE @followeeY'), findsOneWidget);
    },
  );
}
