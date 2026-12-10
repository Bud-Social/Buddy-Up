import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:buddy_up_flutter/core/navigation/navigation_history.dart';

void main() {
  group('NavigationHistory', () {
    test('records visits from home and resolves previous pages', () {
      final history = NavigationHistory(onChanged: (_) async {});
      history.record('/feed');
      history.record('/gyms');
      history.record('/routines');
      expect(history.locations, ['/feed', '/gyms', '/routines']);
      expect(history.previousOf('/routines'), '/gyms');
      expect(history.previousOf('/gyms'), '/feed');
      expect(history.previousOf('/feed'), isNull);
      expect(history.previousOf('/never-visited'), isNull);
    });

    test('revisiting an earlier page truncates like a back stack', () {
      final history = NavigationHistory(onChanged: (_) async {});
      for (final path in ['/feed', '/gyms', '/routines', '/gyms']) {
        history.record(path);
      }
      expect(history.locations, ['/feed', '/gyms']);
      // Recording the current page again is a no-op.
      history.record('/gyms');
      expect(history.locations, ['/feed', '/gyms']);
    });

    test('query strings and trailing slashes normalize away', () {
      final history = NavigationHistory(onChanged: (_) async {});
      history.record('/feed?tab=following');
      history.record('/feed/');
      expect(history.locations, ['/feed']);
    });

    test('auth and token-bearing flows are never recorded', () {
      final history = NavigationHistory(onChanged: (_) async {});
      for (final path in [
        '/login',
        '/signup',
        '/verify-registration-otp',
        '/totp-challenge',
        '/staff-invite/some-token',
        '/onboarding',
      ]) {
        history.record(path);
      }
      expect(history.locations, isEmpty);
    });

    test('trail is bounded so it cannot strain memory', () {
      final history = NavigationHistory(maxEntries: 3, onChanged: (_) async {});
      for (final path in ['/feed', '/a', '/b', '/c', '/d']) {
        history.record(path);
      }
      expect(history.locations, ['/b', '/c', '/d']);
      expect(history.locations.length, lessThanOrEqualTo(3));
    });

    test('clear wipes the trail (sign-out) and persists snapshots', () async {
      final snapshots = <List<String>>[];
      final history = NavigationHistory(
        onChanged: (locations) async => snapshots.add(locations),
      );
      history.record('/feed');
      history.record('/gyms');
      await Future<void>.delayed(Duration.zero);
      expect(snapshots.last, ['/feed', '/gyms']);
      history.clear();
      expect(history.locations, isEmpty);
      await Future<void>.delayed(Duration.zero);
      expect(snapshots.last, isEmpty);
    });
  });

  testWidgets('system back at a tab root returns to the previous page', (
    tester,
  ) async {
    var guardHits = 0;
    final history = NavigationHistory(onChanged: (_) async {});
    final rootNavigatorKey = GlobalKey<NavigatorState>();
    final router = GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: '/feed',
      redirect: (_, state) {
        history.record(state.matchedLocation);
        return null;
      },
      routes: [
        ShellRoute(
          builder: (_, _, child) =>
              NavigationBackScope(history: history, child: child),
          routes: [
            GoRoute(
              path: '/feed',
              builder: (ctx, _) => Scaffold(
                body: Column(
                  children: [
                    const Text('HOME'),
                    ElevatedButton(
                      key: const ValueKey('go-gyms'),
                      onPressed: () => ctx.go('/gyms'),
                      child: const Text('Gyms'),
                    ),
                    ElevatedButton(
                      key: const ValueKey('push-guarded'),
                      onPressed: () => ctx.push('/guarded'),
                      child: const Text('Guarded'),
                    ),
                  ],
                ),
              ),
            ),
            GoRoute(
              path: '/gyms',
              builder: (ctx, _) => Scaffold(
                body: Column(
                  children: [
                    const Text('GYMS'),
                    ElevatedButton(
                      key: const ValueKey('go-routines'),
                      onPressed: () => ctx.go('/routines'),
                      child: const Text('Routines'),
                    ),
                    ElevatedButton(
                      key: const ValueKey('push-detail'),
                      onPressed: () => ctx.push('/detail'),
                      child: const Text('Detail'),
                    ),
                  ],
                ),
              ),
            ),
            GoRoute(
              path: '/routines',
              builder: (_, _) => const Scaffold(body: Text('ROUTINES')),
            ),
            GoRoute(
              path: '/detail',
              builder: (_, _) => const Scaffold(body: Text('DETAIL')),
            ),
            GoRoute(
              path: '/guarded',
              builder: (_, _) => PopScope(
                canPop: false,
                onPopInvokedWithResult: (didPop, _) {
                  if (!didPop) guardHits++;
                },
                child: const Scaffold(body: Text('GUARDED')),
              ),
            ),
          ],
        ),
      ],
    );

    // Mirror the platform dispatch: go_router's delegate tries the
    // innermost navigator first, then bubbles out to the shell/root.
    Future<void> systemBack() async {
      await router.routerDelegate.popRoute();
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    expect(history.locations, ['/feed']);

    // Home -> Gyms (go replaces the stack): back must return Home,
    // not exit.
    await tester.tap(find.byKey(const ValueKey('go-gyms')));
    await tester.pumpAndSettle();
    expect(find.text('GYMS'), findsOneWidget);
    await systemBack();
    expect(find.text('HOME'), findsOneWidget);
    expect(history.locations, ['/feed']);

    // Home -> Gyms -> Routines: back walks the trail one page at a time.
    await tester.tap(find.byKey(const ValueKey('go-gyms')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('go-routines')));
    await tester.pumpAndSettle();
    expect(find.text('ROUTINES'), findsOneWidget);
    await systemBack();
    expect(find.text('GYMS'), findsOneWidget);
    await systemBack();
    expect(find.text('HOME'), findsOneWidget);

    // At Home (oldest recorded stop) back is allowed to exit: the router
    // has nowhere to pop to, and the app stays on Home for the platform
    // to close.
    await systemBack();
    expect(router.canPop(), isFalse);
    expect(find.text('HOME'), findsOneWidget);

    // A pushed detail page pops naturally, unaffected by the trail.
    await tester.tap(find.byKey(const ValueKey('go-gyms')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('push-detail')));
    await tester.pumpAndSettle();
    expect(find.text('DETAIL'), findsOneWidget);
    await systemBack();
    expect(find.text('GYMS'), findsOneWidget);

    // A pushed page with its own PopScope guard keeps the user put: the
    // shell scope must stand aside because the router can pop internally.
    await systemBack();
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('push-guarded')));
    await tester.pumpAndSettle();
    expect(find.text('GUARDED'), findsOneWidget);
    await systemBack();
    expect(guardHits, greaterThanOrEqualTo(1));
    expect(find.text('GUARDED'), findsOneWidget);
    expect(find.text('HOME'), findsNothing);
  });
}
