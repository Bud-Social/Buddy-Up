import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:buddy_up_flutter/data/models/profile.dart';
import 'package:buddy_up_flutter/features/profile/widgets/profile_header.dart';

void setNarrowPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Profile testProfile() => const Profile(
  username: 'testuser',
  displayName: 'Test User',
  pronouns: 'she/her',
  role: 'trainer',
);

void main() {
  group('OwnProfileActions', () {
    testWidgets('no overflow at 320dp and every action fires', (tester) async {
      setNarrowPhone(tester);
      var addStory = 0;
      var edit = 0;
      var newPost = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: OwnProfileActions(
                onAddStory: () => addStory++,
                onEditProfile: () => edit++,
                onNewPost: () => newPost++,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Add story'), findsOneWidget);
      expect(find.text('Edit Profile'), findsOneWidget);
      expect(find.text('New Post'), findsOneWidget);

      await tester.tap(find.text('Add story'));
      await tester.tap(find.text('Edit Profile'));
      await tester.tap(find.text('New Post'));
      expect(addStory, 1);
      expect(edit, 1);
      expect(newPost, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('New Post routes to /create', (tester) async {
      setNarrowPhone(tester);
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(20),
                child: OwnProfileActions(
                  onNewPost: () => context.push('/create'),
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/create',
            builder: (context, state) =>
                const Scaffold(body: Text('CREATE PAGE')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      await tester.tap(find.text('New Post'));
      await tester.pumpAndSettle();

      expect(find.text('CREATE PAGE'), findsOneWidget);
    });
  });

  group('ProfileHeaderBlock in a scrolling header', () {
    Widget harness({VoidCallback? onAvatarTap, VoidCallback? onCameraTap}) {
      // Mirrors the screens: 180dp cover + overlap zone inside the expanded
      // bar with the avatar straddling the cover bottom, name block below.
      return MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 180 + kProfileCoverOverlap,
                pinned: true,
                backgroundColor: Colors.green,
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      const Align(
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          height: 180,
                          width: double.infinity,
                          child: ColoredBox(color: Colors.green),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Center(
                          child: ProfileAvatar96(
                            key: const ValueKey('profile-avatar'),
                            src: '',
                            name: 'Test User',
                            verificationStatus: 'none',
                            hasStory: true,
                            onTap: onAvatarTap,
                            onCameraTap: onCameraTap,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: ProfileHeaderBlock(
                  profile: Profile(
                    username: 'testuser',
                    displayName: 'Test User',
                    pronouns: 'she/her',
                    role: 'trainer',
                  ),
                  centerAlign: true,
                  actions: OwnProfileActions(),
                ),
              ),
              const SliverToBoxAdapter(
                child: SizedBox(height: 1500, child: Text('below the fold')),
              ),
            ],
          ),
        ),
      );
    }

    testWidgets('renders at scroll 0 with avatar overlapping the cover', (
      tester,
    ) async {
      setNarrowPhone(tester);
      var avatarTaps = 0;
      var cameraTaps = 0;
      await tester.pumpWidget(
        harness(
          onAvatarTap: () => avatarTaps++,
          onCameraTap: () => cameraTaps++,
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('profile-avatar')), findsOneWidget);
      expect(find.text('Test User'), findsOneWidget);
      expect(find.text('@testuser'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('profile-camera-badge')),
        findsOneWidget,
      );

      // Avatar top must sit above the header block top (overlapping cover):
      // its center is above the display name.
      final avatarCenter = tester.getCenter(
        find.byKey(const ValueKey('profile-avatar')),
      );
      final nameCenter = tester.getCenter(find.text('Test User'));
      expect(avatarCenter.dy, lessThan(nameCenter.dy));

      await tester.tap(find.byKey(const ValueKey('profile-avatar')));
      expect(avatarTaps, 1);
      await tester.tap(find.byKey(const ValueKey('profile-camera-badge')));
      expect(cameraTaps, 1);
    });

    testWidgets(
      'scrolling past the header throws no overflow/clipping errors',
      (tester) async {
        setNarrowPhone(tester);
        await tester.pumpWidget(harness());
        await tester.pump();

        await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.drag(find.byType(CustomScrollView), const Offset(0, 800));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('Test User'), findsOneWidget);
      },
    );

    testWidgets('visitor (left-aligned) header renders name below avatar', (
      tester,
    ) async {
      setNarrowPhone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                const SliverAppBar(
                  expandedHeight: 180 + kProfileCoverOverlap,
                  pinned: true,
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        Align(
                          alignment: Alignment.topCenter,
                          child: SizedBox(
                            height: 180,
                            width: double.infinity,
                            child: ColoredBox(color: Colors.green),
                          ),
                        ),
                        Positioned(
                          left: 20,
                          bottom: 0,
                          child: ProfileAvatar96(
                            key: ValueKey('profile-avatar'),
                            src: '',
                            name: 'Test User',
                            verificationStatus: 'none',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: ProfileHeaderBlock(profile: testProfile()),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 900)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('profile-avatar')), findsOneWidget);
      final avatar = tester.getRect(
        find.byKey(const ValueKey('profile-avatar')),
      );
      final name = tester.getRect(find.text('Test User'));
      expect(name.top, greaterThanOrEqualTo(avatar.bottom - 1));
      // Left aligned: avatar left edge at the 20dp padding.
      expect(avatar.left, closeTo(20, 1));
    });
  });
}
