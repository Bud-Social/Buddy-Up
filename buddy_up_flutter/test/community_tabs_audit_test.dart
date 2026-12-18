import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:buddy_up_flutter/core/analytics/analytics_service.dart';
import 'package:buddy_up_flutter/features/community/providers/community_gym_requests_provider.dart';
import 'package:buddy_up_flutter/features/community/screens/community_detail_screen.dart';
import 'package:buddy_up_flutter/features/community/screens/community_members_screen.dart';

import 'support/community_harness.dart';

/// Feed fixtures for `CommunityDetail.fromJson` / `CommunityPost.fromJson`,
/// shaped from `apps/messaging/serializers.py`.
Map<String, dynamic> detail({
  String id = 'c1',
  String name = 'Lift Club',
  String? myRole,
  String? membershipRole,
  bool isPublic = true,
  int memberCount = 10,
  List<Map<String, dynamic>> members = const [],
  String inviteCode = 'FIT99X',
  String coverUrl = '',
}) => {
  'id': id,
  'group_name': name,
  'description': 'We lift together.',
  'is_community': true,
  'is_public': isPublic,
  'my_role': myRole,
  'membership_role': membershipRole,
  'member_count': memberCount,
  'invite_code': inviteCode,
  'cover_url': coverUrl,
  'members': members,
  'created_at': '2026-01-01T00:00:00Z',
};

Map<String, dynamic> member({
  String userId = 'u-1',
  String username = 'sam',
  String displayName = 'Sam',
  String role = 'member',
}) => {
  'user_id': userId,
  'username': username,
  'display_name': displayName,
  'role': role,
  'avatar_url': '',
};

Map<String, dynamic> post({String id = 'p1', String body = 'First post'}) => {
  'id': id,
  'conversation_id': 'c1',
  'author_id': 'u-1',
  'body': body,
  'author_data': {
    'user_id': 'u-1',
    'username': 'sam',
    'display_name': 'Sam',
    'avatar_url': '',
  },
  'like_count': 2,
  'comment_count': 1,
  'created_at': '2026-01-01T00:00:00Z',
};

FakeMessagingRepository repo({
  Map<String, dynamic>? community,
  List<Map<String, dynamic>> posts = const [],
  List<Map<String, dynamic>> events = const [],
  List<Map<String, dynamic>> schedules = const [],
  List<Map<String, dynamic>> lives = const [],
  Object? communityError,
  Object? activitiesError,
  Map<String, dynamic>? joinResult,
}) {
  return FakeMessagingRepository(
    handlers: {
      'getCommunity': (_) async {
        if (communityError != null) throw communityError;
        return {'data': community ?? detail()};
      },
      'getCommunityPosts': (_) async => {'data': posts},
      'getCommunityEvents': (_) async {
        if (activitiesError != null) throw activitiesError;
        return {'data': events};
      },
      'getCommunityLives': (_) async {
        if (activitiesError != null) throw activitiesError;
        return {'data': lives};
      },
      'getCommunitySchedules': (_) async {
        if (activitiesError != null) throw activitiesError;
        return {'data': schedules};
      },
      'joinCommunity': (_) async => {'data': detail(myRole: 'member')},
      'joinCommunityByCode': (_) async => {
        'data': joinResult ?? detail(myRole: 'member'),
      },
      'togglePostLike': (_) async => {'data': <String, dynamic>{}},
      'getCommunities': (_) async => {
        'data': {
          'mine': [
            {
              'id': 'c1',
              'group_name': 'Lift Club',
              'is_community': true,
              'member_count': 10,
            },
          ],
          'discover': <dynamic>[],
        },
      },
    },
  );
}

// The analytics singleton's periodic flush timer would trip the pending-timer
// check if first created inside a test body.
void _warmAnalytics() =>
    AnalyticsService.instance.track('test.warmup', surface: 'test');

class _FakeGymRequestsNotifier extends CommunityGymRequestsNotifier {
  _FakeGymRequestsNotifier(super.communityId, this.requests);

  final List<CommunityGymLinkRequest> requests;
  final List<(int, bool)> decisions = [];

  @override
  Future<List<CommunityGymLinkRequest>> build() async => requests;

  @override
  Future<void> decide(int requestId, bool approve) async {
    decisions.add((requestId, approve));
    state = AsyncValue.data(
      state.value!.where((r) => r.id != requestId).toList(),
    );
  }
}

void main() {
  setUpAll(() {
    dotenv.loadFromString(
      envString: 'API_BASE_URL=https://api.buddyup.app/api/v1',
    );
    _warmAnalytics();
  });

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  void useWideSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('permission gates per role', () {
    testWidgets('a non-member gets Join only — no invite, settings or post', (
      tester,
    ) async {
      useWideSurface(tester);
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: repo(
          community: detail(myRole: null, memberCount: 12, isPublic: true),
        ),
      );

      expect(find.text('Join Community'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byIcon(LucideIcons.share2), findsNothing);
      expect(find.byIcon(LucideIcons.settings), findsNothing);
      expect(find.text('Gym requests'), findsNothing);
    });

    testWidgets('a member can invite and post but cannot manage', (
      tester,
    ) async {
      useWideSurface(tester);
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: repo(community: detail(myRole: 'member', memberCount: 12)),
      );

      expect(find.text('Join Community'), findsNothing);
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.byIcon(LucideIcons.share2), findsOneWidget);
      expect(find.byIcon(LucideIcons.settings), findsNothing);
      expect(find.text('Gym requests'), findsNothing);
    });

    testWidgets('an admin gets settings and the gym-request tab', (
      tester,
    ) async {
      useWideSurface(tester);
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: repo(community: detail(myRole: 'admin')),
      );

      expect(find.byIcon(LucideIcons.settings), findsOneWidget);
      expect(find.text('Gym requests'), findsOneWidget);
    });

    testWidgets('a member-role without my_role still counts as a member', (
      tester,
    ) async {
      // The detail serializer sets my_role on GET, but join/leave responses
      // only carry membership_role; a client reading one and not the other
      // hides the invite button from a member.
      useWideSurface(tester);
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: repo(community: detail(membershipRole: 'member')),
      );

      expect(find.byIcon(LucideIcons.share2), findsOneWidget);
      expect(find.text('Join Community'), findsNothing);
    });
  });

  group('members tab', () {
    testWidgets(
      'a hidden roster is explained from the count, not shown empty',
      (tester) async {
        useWideSurface(tester);
        await pumpCommunity(
          tester,
          const CommunityDetailScreen(communityId: 'c1'),
          repository: repo(
            community: detail(myRole: null, memberCount: 12, isPublic: true),
          ),
        );

        await openTab(tester, 'Members');

        expect(find.text('12 members'), findsOneWidget);
        expect(
          find.text('Join this community to see who is here.'),
          findsOneWidget,
        );
        expect(find.text('Join community'), findsOneWidget);
        expect(find.text('No members yet.'), findsNothing);
      },
    );

    testWidgets('a private roster says why it is hidden and offers no join', (
      tester,
    ) async {
      useWideSurface(tester);
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: repo(
          community: detail(myRole: null, memberCount: 3, isPublic: false),
        ),
      );

      await openTab(tester, 'Members');

      expect(
        find.text(
          'This community is private — members are only visible to members.',
        ),
        findsOneWidget,
      );
      expect(find.text('Join community'), findsNothing);
    });

    testWidgets('a member sees the roster and can filter it', (tester) async {
      useWideSurface(tester);
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: repo(
          community: detail(
            myRole: 'owner',
            memberCount: 2,
            members: [
              member(userId: 'u-1', username: 'sam', displayName: 'Sam'),
              member(userId: 'u-2', username: 'jay', displayName: 'Jay'),
            ],
          ),
        ),
      );

      await openTab(tester, 'Members');
      expect(find.text('Sam'), findsOneWidget);
      expect(find.text('Jay'), findsOneWidget);
      expect(find.text('Manage members'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'jay');
      await tester.pump();

      expect(find.text('Jay'), findsOneWidget);
      expect(find.text('Sam'), findsNothing);
      expect(find.text('No matching members.'), findsNothing);
    });

    testWidgets('an empty roster on a zero-member community is honest', (
      tester,
    ) async {
      useWideSurface(tester);
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: repo(community: detail(myRole: 'member', memberCount: 0)),
      );

      await openTab(tester, 'Members');

      expect(find.text('No members yet.'), findsOneWidget);
    });
  });

  group('activity tabs', () {
    testWidgets('events, schedules and lives each have an empty state', (
      tester,
    ) async {
      useWideSurface(tester);
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: repo(community: detail(myRole: 'member')),
      );

      for (final entry in const [
        ('Events', 'No upcoming events.'),
        ('Schedules', 'No sessions scheduled.'),
        ('Lives', 'No lives scheduled.'),
      ]) {
        await openTab(tester, entry.$1);
        expect(
          find.text(entry.$2),
          findsOneWidget,
          reason: '${entry.$1} lost its empty state',
        );
      }
    });

    testWidgets('a failed activity load is an error with a retry, not empty', (
      tester,
    ) async {
      useWideSurface(tester);
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: repo(
          community: detail(myRole: 'member'),
          activitiesError: Exception('offline'),
        ),
      );

      await openTab(tester, 'Events');

      expect(find.text('Could not load activities'), findsOneWidget);
      expect(find.text('No upcoming events.'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('events render when the server has them', (tester) async {
      useWideSurface(tester);
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: repo(
          community: detail(myRole: 'member'),
          events: [
            {
              'id': 'e1',
              'title': 'Saturday Lift',
              'start_datetime': '2026-01-03T09:00:00Z',
              'end_datetime': '2026-01-03T10:00:00Z',
              'location': 'Westlands',
            },
          ],
        ),
      );

      await openTab(tester, 'Events');

      expect(find.text('Saturday Lift'), findsOneWidget);
      expect(find.text('No upcoming events.'), findsNothing);
    });
  });

  group('feed tab', () {
    testWidgets('a load failure is shown, not a blank feed', (tester) async {
      useWideSurface(tester);
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: repo(communityError: Exception('boom')),
      );

      expect(find.textContaining('boom'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an empty feed names the community', (tester) async {
      useWideSurface(tester);
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: repo(community: detail(myRole: 'member')),
      );

      expect(find.text('No posts yet in Lift Club'), findsOneWidget);
    });

    testWidgets('posts render and liking calls the community endpoint', (
      tester,
    ) async {
      useWideSurface(tester);
      final fake = repo(
        community: detail(myRole: 'member'),
        posts: [post(body: 'First post')],
      );
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: fake,
      );

      expect(find.text('First post'), findsOneWidget);

      // The rail heart is a reaction (💪), not the plain like endpoint.
      await tester.tap(find.byIcon(LucideIcons.heart).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // The card arms a 300ms double-tap timer on pointer up; let it fire.
      await tester.pump(const Duration(milliseconds: 350));

      final call = fake.callsTo('reactCommunityPost').single;
      expect(call.positionalArguments[0], 'c1');
      expect(call.positionalArguments[1], 'p1');
      expect((call.positionalArguments[2] as Map)['reaction_type'], '💪');
    });
  });

  group('join and invite', () {
    testWidgets(
      'joining without a code calls join, with a code calls by code',
      (tester) async {
        useWideSurface(tester);
        final fake = repo(community: detail(myRole: null));
        await pumpCommunity(
          tester,
          const CommunityDetailScreen(communityId: 'c1'),
          repository: fake,
        );

        await tester.tap(find.text('Join Community'));
        await tester.pump();
        expect(find.text('Join Community'), findsWidgets);

        await tester.enterText(find.byType(TextField).last, 'fit99x');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Join'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final call = fake.callsTo('joinCommunityByCode').single;
        expect((call.positionalArguments[0] as Map)['invite_code'], 'fit99x');
        expect(fake.callsTo('joinCommunity'), isEmpty);
      },
    );

    testWidgets('a member sees the invite code and can copy it', (
      tester,
    ) async {
      useWideSurface(tester);
      final fake = repo(community: detail(myRole: 'member'));
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: fake,
      );

      await tester.tap(find.byIcon(LucideIcons.share2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Invite to Community'), findsOneWidget);
      expect(find.text('FIT99X'), findsOneWidget);
      expect(find.text('Copy Code'), findsOneWidget);
      expect(find.text('Share Link'), findsOneWidget);

      await tester.tap(find.text('Copy Code'));
      await tester.pump();
      expect(find.text('Invite code copied to clipboard!'), findsOneWidget);
    });
  });

  group('gym requests tab', () {
    testWidgets('an admin sees a request and approving it decides it', (
      tester,
    ) async {
      useWideSurface(tester);
      final fakeGym = _FakeGymRequestsNotifier('c1', const [
        CommunityGymLinkRequest(
          id: 7,
          gymHandle: 'iron-foundry',
          gymName: 'Iron Foundry',
          gymLogoUrl: '',
          gymCategory: 'strength',
          gymMemberCount: 40,
          communityName: 'Lift Club',
          requestedBy: 'owner',
          createdAt: '',
        ),
      ]);
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: repo(community: detail(myRole: 'admin')),
        overrides: [communityGymRequestsProvider.overrideWith2((_) => fakeGym)],
      );

      await openTab(tester, 'Gym requests');

      expect(find.text('Iron Foundry'), findsOneWidget);
      await tester.tap(find.text('Approve'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(fakeGym.decisions, [(7, true)]);
      expect(find.text('Iron Foundry linked.'), findsOneWidget);

      // The toast owns a timer; let it dismiss before teardown.
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 300));
    });

    testWidgets('declining is recorded as a decline', (tester) async {
      useWideSurface(tester);
      final fakeGym = _FakeGymRequestsNotifier('c1', const [
        CommunityGymLinkRequest(
          id: 8,
          gymHandle: 'iron-foundry',
          gymName: 'Iron Foundry',
          gymLogoUrl: '',
          gymCategory: '',
          gymMemberCount: 0,
          communityName: 'Lift Club',
          requestedBy: '',
          createdAt: '',
        ),
      ]);
      await pumpCommunity(
        tester,
        const CommunityDetailScreen(communityId: 'c1'),
        repository: repo(community: detail(myRole: 'owner')),
        overrides: [communityGymRequestsProvider.overrideWith2((_) => fakeGym)],
      );

      await openTab(tester, 'Gym requests');
      await tester.tap(find.text('Decline'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(fakeGym.decisions, [(8, false)]);
      expect(find.text('Request declined.'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 300));
    });
  });

  group('members screen', () {
    testWidgets('a non-member sees the count, not an empty list', (
      tester,
    ) async {
      await pumpCommunity(
        tester,
        const CommunityMembersScreen(communityId: 'c1'),
        repository: repo(
          community: detail(myRole: null, memberCount: 5, isPublic: true),
        ),
      );

      expect(find.text('5 members'), findsOneWidget);
      expect(
        find.text('Join this community to see who is in it.'),
        findsOneWidget,
      );
    });

    testWidgets('management actions are absent without canManage', (
      tester,
    ) async {
      await pumpCommunity(
        tester,
        const CommunityMembersScreen(communityId: 'c1'),
        repository: repo(
          community: detail(
            myRole: 'member',
            members: [member(role: 'admin')],
          ),
        ),
      );

      expect(find.byIcon(Icons.more_vert), findsNothing);
    });

    testWidgets('a manager can promote a member through the sheet', (
      tester,
    ) async {
      final fake = repo(
        community: detail(
          myRole: 'owner',
          members: [member(userId: 'u-2', displayName: 'Jay')],
        ),
      );
      await pumpCommunity(
        tester,
        const CommunityMembersScreen(communityId: 'c1', canManage: true),
        repository: fake,
      );

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Promote to Admin'), findsOneWidget);

      await tester.tap(find.text('Promote to Admin'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final call = fake.callsTo('setCommunityRole').single;
      expect(call.positionalArguments[0], 'c1');
      expect(call.positionalArguments[1], 'u-2');
      expect((call.positionalArguments[2] as Map)['role'], 'admin');
    });
  });
}
