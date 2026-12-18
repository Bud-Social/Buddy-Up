import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:buddy_up_flutter/features/community/screens/communities_screen.dart';
import 'package:buddy_up_flutter/features/community/screens/community_activities_screen.dart';
import 'package:buddy_up_flutter/features/community/screens/community_settings_screen.dart';

import 'support/community_harness.dart';

Map<String, dynamic> conversation({
  String id = 'c1',
  String name = 'Lift Club',
  String? role,
  int memberCount = 4,
  String description = '',
}) => {
  'id': id,
  'group_name': name,
  'is_community': true,
  'membership_role': role,
  'member_count': memberCount,
  'description': description,
  'created_at': '2026-01-01T00:00:00Z',
};

Map<String, dynamic> event({
  String id = 'e1',
  String title = 'Saturday Lift',
}) => {
  'id': id,
  'title': title,
  'start_datetime': '2026-01-03T09:00:00Z',
  'end_datetime': '2026-01-03T10:00:00Z',
  'location': 'Westlands',
};

/// A tiny router with a root page, the screen under test and a feed landing,
/// for screens that call `context.push` / `context.pop` / `context.go`.
GoRouter routerFor(Widget screen, String path) => GoRouter(
  initialLocation: path,
  routes: [
    GoRoute(
      path: '/',
      builder: (_, _) =>
          path == '/' ? screen : const Scaffold(body: Text('root page')),
      routes: [
        GoRoute(
          path: 'feed',
          builder: (_, _) => const Scaffold(body: Text('feed page')),
        ),
        GoRoute(
          path: 'communities/:id',
          builder: (_, state) =>
              Scaffold(body: Text('community ${state.pathParameters['id']}')),
        ),
        GoRoute(path: 'community/settings', builder: (_, _) => screen),
      ],
    ),
  ],
);

void main() {
  group('communities list', () {
    testWidgets('an empty list says how to start', (tester) async {
      await pumpCommunity(tester, const CommunitiesScreen());

      expect(
        find.text('No communities yet — create one or join with a code'),
        findsOneWidget,
      );
    });

    testWidgets('mine and discover render, and manager roles are marked', (
      tester,
    ) async {
      final fake = FakeMessagingRepository(
        handlers: {
          'getCommunities': (_) async => {
            'data': {
              'mine': [
                conversation(id: 'c1', name: 'Mine Club', role: 'owner'),
                conversation(id: 'c2', name: 'Member Club', role: 'member'),
              ],
              'discover': [
                conversation(id: 'c3', name: 'Open Club', role: 'admin'),
              ],
            },
          },
        },
      );
      await pumpCommunity(tester, const CommunitiesScreen(), repository: fake);

      expect(find.text('MY COMMUNITIES'), findsOneWidget);
      expect(find.text('Mine Club'), findsOneWidget);
      expect(find.text('Member Club'), findsOneWidget);
      expect(find.text('DISCOVER'), findsOneWidget);
      expect(find.text('Open Club'), findsOneWidget);
      // Only owner/admin get the tag; a plain member does not.
      expect(find.text('OWNER'), findsOneWidget);
      expect(find.text('ADMIN'), findsOneWidget);
      expect(find.text('MEMBER'), findsNothing);
    });

    testWidgets('a load failure offers a retry that re-asks the server', (
      tester,
    ) async {
      final fake = FakeMessagingRepository(
        fallback: (_) async {
          throw Exception('down');
        },
      );
      await pumpCommunity(tester, const CommunitiesScreen(), repository: fake);

      expect(find.text('Could not load communities.'), findsOneWidget);
      final before = fake.callsTo('getCommunities').length;

      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(fake.callsTo('getCommunities').length, greaterThan(before));
    });

    testWidgets('joining by code sends the code and opens the community', (
      tester,
    ) async {
      final fake = FakeMessagingRepository(
        handlers: {
          'joinCommunityByCode': (_) async => {
            'data': {'id': 'c9', 'group_name': 'New Club'},
          },
        },
      );
      await pumpCommunity(
        tester,
        const CommunitiesScreen(),
        repository: fake,
        router: routerFor(const CommunitiesScreen(), '/'),
      );

      await tester.tap(find.byTooltip('Join by invite code'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.enterText(find.byType(TextField).last, 'fit99x');
      await tester.tap(find.widgetWithText(FilledButton, 'Join'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final call = fake.callsTo('joinCommunityByCode').single;
      expect((call.positionalArguments[0] as Map)['invite_code'], 'fit99x');
      expect(find.text('community c9'), findsOneWidget);
    });
  });

  group('community settings', () {
    testWidgets('the current values are shown and saving sends the edits', (
      tester,
    ) async {
      Map<String, dynamic>? sent;
      final fake = FakeMessagingRepository(
        handlers: {
          'updateCommunity': (invocation) async {
            sent = invocation.positionalArguments[1] as Map<String, dynamic>;
            return {'data': <String, dynamic>{}};
          },
        },
      );
      await pumpCommunity(
        tester,
        const SizedBox.shrink(),
        repository: fake,
        router: routerFor(
          const CommunitySettingsScreen(
            communityId: 'c1',
            initialName: 'Lift Club',
            initialDescription: 'We lift',
            initialIsPublic: true,
          ),
          '/community/settings',
        ),
      );

      expect(find.text('Lift Club'), findsOneWidget);
      expect(find.text('We lift'), findsOneWidget);

      await tester.tap(find.text('Public Community'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(sent?['name'], 'Lift Club');
      expect(sent?['is_public'], isFalse);
      expect(find.text('Settings saved successfully.'), findsOneWidget);
    });

    testWidgets('an empty name never reaches the server', (tester) async {
      final fake = FakeMessagingRepository();
      await pumpCommunity(
        tester,
        const SizedBox.shrink(),
        repository: fake,
        router: routerFor(
          const CommunitySettingsScreen(
            communityId: 'c1',
            initialName: 'Lift Club',
          ),
          '/community/settings',
        ),
      );

      await tester.enterText(find.byType(TextFormField).first, '   ');
      await tester.tap(find.text('Save'));
      await tester.pump();

      expect(fake.callsTo('updateCommunity'), isEmpty);
    });

    testWidgets('delete asks first and then leaves, not deletes silently', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final fake = FakeMessagingRepository();
      await pumpCommunity(
        tester,
        const SizedBox.shrink(),
        repository: fake,
        router: routerFor(
          const CommunitySettingsScreen(
            communityId: 'c1',
            initialName: 'Lift Club',
          ),
          '/community/settings',
        ),
      );

      await tester.tap(find.widgetWithText(OutlinedButton, 'Delete Community'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Delete Community'), findsWidgets);
      expect(fake.callsTo('leaveCommunity'), isEmpty);

      await tester.tap(find.text('Cancel'));
      await tester.pump();
      expect(fake.callsTo('leaveCommunity'), isEmpty);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Delete Community'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(fake.callsTo('leaveCommunity'), hasLength(1));
      expect(find.text('feed page'), findsOneWidget);
    });
  });

  group('community activities', () {
    testWidgets('create and delete are hidden from a non-manager', (
      tester,
    ) async {
      await pumpCommunity(
        tester,
        const CommunityActivitiesScreen(
          communityId: 'c1',
          communityName: 'Lift Club',
        ),
      );

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
    });

    testWidgets('each tab has an empty state', (tester) async {
      await pumpCommunity(
        tester,
        const CommunityActivitiesScreen(
          communityId: 'c1',
          communityName: 'Lift Club',
        ),
      );

      expect(find.text('No upcoming events.'), findsOneWidget);

      await tester.tap(find.text('Lives'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('No lives scheduled.'), findsOneWidget);

      await tester.tap(find.text('Schedules'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('No sessions scheduled.'), findsOneWidget);
    });

    testWidgets('a load failure is an error, not three empty tabs', (
      tester,
    ) async {
      final fake = FakeMessagingRepository(
        fallback: (_) async {
          throw Exception('offline');
        },
      );
      await pumpCommunity(
        tester,
        const CommunityActivitiesScreen(
          communityId: 'c1',
          communityName: 'Lift Club',
        ),
        repository: fake,
      );

      expect(find.textContaining('Could not load activities'), findsOneWidget);
      expect(find.text('No upcoming events.'), findsNothing);
    });

    testWidgets(
      'a manager can open the create form, and it refuses a bare title',
      (tester) async {
        await pumpCommunity(
          tester,
          const CommunityActivitiesScreen(
            communityId: 'c1',
            communityName: 'Lift Club',
            canManage: true,
          ),
        );

        expect(find.byType(FloatingActionButton), findsOneWidget);
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Add community event'), findsOneWidget);

        final create = find.widgetWithText(ElevatedButton, 'Add event');
        expect(tester.widget<ElevatedButton>(create).onPressed, isNull);

        await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Lift');
        await tester.pump();
        // Still no dates: creating must stay disabled.
        expect(tester.widget<ElevatedButton>(create).onPressed, isNull);
      },
    );

    testWidgets('deleting an event asks first and then calls the endpoint', (
      tester,
    ) async {
      final fake = FakeMessagingRepository(
        handlers: {
          'getCommunityEvents': (_) async => {
            'data': [event()],
          },
        },
      );
      await pumpCommunity(
        tester,
        const CommunityActivitiesScreen(
          communityId: 'c1',
          communityName: 'Lift Club',
          canManage: true,
        ),
        repository: fake,
      );

      expect(find.text('Saturday Lift'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Remove this activity?'), findsOneWidget);
      await tester.tap(find.text('Keep'));
      await tester.pump();
      expect(fake.callsTo('deleteCommunityEvent'), isEmpty);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Remove'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final call = fake.callsTo('deleteCommunityEvent').single;
      expect(call.positionalArguments, ['c1', 'e1']);
    });
  });
}
