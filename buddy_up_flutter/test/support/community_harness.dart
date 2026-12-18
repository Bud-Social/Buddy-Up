import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:buddy_up_flutter/core/auth/auth_provider.dart';
import 'package:buddy_up_flutter/core/theme/app_theme.dart';
import 'package:buddy_up_flutter/data/models/profile.dart';
import 'package:buddy_up_flutter/data/repositories/messaging_repository.dart';
import 'package:buddy_up_flutter/features/messaging/providers/messaging_provider.dart';
import 'package:buddy_up_flutter/features/notifications/providers/notification_provider.dart'
    as notifications;

/// A signed-in, ordinary user for community screens.
class CommunityAuthNotifier extends AuthNotifier {
  CommunityAuthNotifier({this.userId = 'me-1', this.username = 'me'});

  final String userId;
  final String username;

  @override
  AuthState build() => AuthState(
    isAuthenticated: true,
    accessToken: 'test-token',
    isLoading: false,
    profile: Profile(
      userId: userId,
      username: username,
      displayName: username,
      onboardingCompleted: true,
    ),
  );
}

/// Programmable [MessagingRepository] for the community surface.
///
/// The community providers read through this one repository (the list, the
/// detail, the posts and the three activity kinds), so a fake here exercises
/// the real notifiers and their state transitions instead of stubbing them.
class FakeMessagingRepository implements MessagingRepository {
  FakeMessagingRepository({
    Map<String, FutureOr<dynamic> Function(Invocation)>? handlers,
    this.fallback,
  }) : handlers = handlers ?? {};

  final Map<String, FutureOr<dynamic> Function(Invocation)> handlers;
  final FutureOr<dynamic> Function(Invocation)? fallback;
  final List<Invocation> calls = [];

  static String nameOf(Invocation invocation) => invocation.memberName
      .toString()
      .replaceFirst('Symbol("', '')
      .replaceFirst('")', '');

  List<Invocation> callsTo(String method) =>
      calls.where((call) => nameOf(call) == method).toList();

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation);
    final handler = handlers[nameOf(invocation)];
    if (handler != null) return handler(invocation);
    if (fallback != null) return fallback!(invocation);
    return Future<dynamic>.value(defaultBodyFor(nameOf(invocation)));
  }

  static dynamic defaultBodyFor(String method) {
    switch (method) {
      case 'getCommunities':
        return <String, dynamic>{
          'data': <String, dynamic>{
            'mine': <dynamic>[],
            'discover': <dynamic>[],
          },
        };
      case 'getCommunity':
        return <String, dynamic>{
          'data': <String, dynamic>{'id': 'c1', 'group_name': 'Community'},
        };
      case 'getCommunityPosts':
      case 'getCommunityEvents':
      case 'getCommunityLives':
      case 'getCommunitySchedules':
        return <String, dynamic>{'data': <dynamic>[]};
      default:
        if (method.startsWith('get')) {
          return <String, dynamic>{'data': <dynamic>[]};
        }
        return <String, dynamic>{
          'data': <String, dynamic>{},
          'message': 'Done.',
        };
    }
  }
}

/// Wraps a community screen with a signed-in user and a fake messaging
/// repository.
///
/// Pass [router] for screens that navigate (`context.push` / `context.pop`);
/// when it is set, [screen] is ignored and the caller owns the route table.
Widget communityApp(
  Widget screen, {
  FakeMessagingRepository? repository,
  List<Object> overrides = const [],
  GoRouter? router,
}) {
  return ProviderScope(
    // One failed load, then the error branch: Riverpod 3 retries by default.
    retry: (_, _) => null,
    overrides: [
      messagingRepositoryProvider.overrideWithValue(
        repository ?? FakeMessagingRepository(),
      ),
      authProvider.overrideWith(CommunityAuthNotifier.new),
      notifications.unreadCountProvider.overrideWith((ref) async => 0),
      ...overrides.cast(),
    ],
    child: router != null
        ? MaterialApp.router(theme: buildBuddyTheme(), routerConfig: router)
        : MaterialApp(theme: buildBuddyTheme(), home: screen),
  );
}

Future<void> pumpCommunity(
  WidgetTester tester,
  Widget screen, {
  FakeMessagingRepository? repository,
  List<Object> overrides = const [],
  GoRouter? router,
  Duration settle = const Duration(milliseconds: 50),
}) async {
  await tester.pumpWidget(
    communityApp(
      screen,
      repository: repository,
      overrides: overrides,
      router: router,
    ),
  );
  await tester.pump();
  await tester.pump(settle);
}
