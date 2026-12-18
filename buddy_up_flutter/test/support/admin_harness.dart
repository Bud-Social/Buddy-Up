import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/auth/auth_provider.dart';
import 'package:buddy_up_flutter/core/theme/app_theme.dart';
import 'package:buddy_up_flutter/data/models/admin_portal.dart';
import 'package:buddy_up_flutter/data/models/profile.dart';
import 'package:buddy_up_flutter/data/models/user.dart';
import 'package:buddy_up_flutter/data/models/verification.dart';
import 'package:buddy_up_flutter/data/repositories/admin_portal_repository.dart';
import 'package:buddy_up_flutter/data/repositories/verification_repository.dart';
import 'package:buddy_up_flutter/features/admin/providers/admin_provider.dart';
import 'package:buddy_up_flutter/features/verification/providers/verification_provider.dart';

/// A staff session for screens that read `authProvider` directly.
class StaffAuthNotifier extends AuthNotifier {
  StaffAuthNotifier({this.isStaff = true});

  final bool isStaff;

  @override
  AuthState build() => AuthState(
    isAuthenticated: true,
    accessToken: 'test-token',
    isLoading: false,
    user: User(id: 'staff-1', email: 'staff@example.com', isStaff: isStaff),
    profile: const Profile(
      userId: 'staff-1',
      username: 'staffer',
      displayName: 'Staffer',
      onboardingCompleted: true,
    ),
  );
}

/// Programmable [AdminPortalRepository].
///
/// Every method the screens call is served through [noSuchMethod], so a new
/// endpoint on the console does not need a new stub here: an unhandled call
/// answers the empty-but-valid body for its shape. A test that cares about one
/// endpoint registers a handler by method name and can inspect [calls].
class FakeAdminPortalRepository implements AdminPortalRepository {
  FakeAdminPortalRepository({
    Map<String, FutureOr<dynamic> Function(Invocation)>? handlers,
    this.fallback,
  }) : handlers = handlers ?? {};

  /// Keyed by the Dart method name, e.g. `getUsers`, `suspendUser`.
  final Map<String, FutureOr<dynamic> Function(Invocation)> handlers;

  /// Used when [handlers] has no entry. Lets a test fail every endpoint at
  /// once (a dead backend) without listing them.
  final FutureOr<dynamic> Function(Invocation)? fallback;

  /// Every call the screens made, in order.
  final List<Invocation> calls = [];

  List<Invocation> callsTo(String method) =>
      calls.where((call) => _name(call) == method).toList();

  static String _name(Invocation invocation) => invocation.memberName
      .toString()
      .replaceFirst('Symbol("', '')
      .replaceFirst('")', '');

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation);
    final handler = handlers[_name(invocation)];
    if (handler != null) return handler(invocation);
    if (fallback != null) return fallback!(invocation);
    return Future<dynamic>.value(defaultBodyFor(_name(invocation)));
  }

  /// A body that is valid for the endpoint's parser and says "nothing here".
  static dynamic defaultBodyFor(String method) {
    // Single-object reads whose screens index straight into `data`.
    if (const {
      'getReconciliation',
      'getContentFlagStats',
      'getStaffInvitationPreview',
      'getUser',
      'getShop',
      'getOrder',
      'getAuditRow',
      'getApproval',
      'getStaffRole',
      'getModerationReport',
      'getModerationAction',
      'getModerationAppeal',
    }.contains(method)) {
      return <String, dynamic>{'success': true, 'data': <String, dynamic>{}};
    }
    // Analytics reports: `data` is the report, every field defaulted.
    if (method.startsWith('getAnalytics')) {
      return <String, dynamic>{'success': true, 'data': <String, dynamic>{}};
    }
    if (method == 'getPendingModerationApprovals') {
      return <String, dynamic>{'success': true, 'data': <dynamic>[]};
    }
    if (method.startsWith('get')) {
      return <String, dynamic>{
        'success': true,
        'data': <dynamic>[],
        'pagination': <String, dynamic>{'count': 0},
      };
    }
    // Mutations: the happy-path envelope. Screens read `message` for a notice.
    return <String, dynamic>{
      'success': true,
      'data': <String, dynamic>{},
      'message': 'Done.',
    };
  }
}

/// A future that never completes, for asserting the loading branch.
Future<T> pending<T>() => Completer<T>().future;

/// Programmable [VerificationRepository], for the staff review queue.
///
/// The verification screen talks to `/verification/**`, not `/portal/**`, so
/// it needs its own fake. Same noSuchMethod trick: unhandled calls answer an
/// empty list body rather than failing the whole screen.
class FakeVerificationRepository implements VerificationRepository {
  FakeVerificationRepository({
    Map<String, FutureOr<dynamic> Function(Invocation)>? handlers,
    this.fallback,
  }) : handlers = handlers ?? {};

  final Map<String, FutureOr<dynamic> Function(Invocation)> handlers;
  final FutureOr<dynamic> Function(Invocation)? fallback;
  final List<Invocation> calls = [];

  List<Invocation> callsTo(String method) => calls
      .where((call) => FakeAdminPortalRepository._name(call) == method)
      .toList();

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation);
    final handler = handlers[FakeAdminPortalRepository._name(invocation)];
    if (handler != null) return handler(invocation);
    if (fallback != null) return fallback!(invocation);
    return Future<dynamic>.value(<String, dynamic>{'results': <dynamic>[]});
  }
}

/// One portal page of rows.
PortalPage<T> portalPage<T>(
  List<Map<String, dynamic>> rows,
  T Function(Map<String, dynamic>) parse, {
  int? count,
}) => PortalPage<T>(
  rows.map(parse).toList(),
  PortalPagination(count: count ?? rows.length),
);

/// Wraps an admin screen with a staff session and a fake portal repository.
Widget adminApp(
  Widget screen, {
  bool isStaff = true,
  FakeAdminPortalRepository? repository,
  List<Object> overrides = const [],
  bool stubVerification = true,
}) {
  return ProviderScope(
    // Riverpod 3 retries failed providers with backoff by default, which turns
    // a deterministic error state into a loading spinner in tests (and hides a
    // real error branch behind a later retry). One attempt, then the error.
    retry: (_, _) => null,
    overrides: [
      isStaffProvider.overrideWithValue(isStaff),
      adminPortalRepositoryProvider.overrideWithValue(
        repository ?? FakeAdminPortalRepository(),
      ),
      authProvider.overrideWith(() => StaffAuthNotifier(isStaff: isStaff)),
      // The verification queue reads its own repository. Default it to an
      // empty queue so every other screen can be pumped without a network
      // client; tests about verification pass their own override and turn
      // this off, because one container cannot override a provider twice.
      if (stubVerification)
        verificationSubmissionsProvider.overrideWith(
          (ref) async => <VerificationSubmission>[],
        ),
      ...overrides.cast(),
    ],
    child: MaterialApp(theme: buildBuddyTheme(), home: screen),
  );
}

/// Pumps [screen] and lets the first provider round settle.
///
/// Fixed pumps rather than `pumpAndSettle`: every list screen has a perpetual
/// refresh indicator or loading branch, and settle would time out on it.
Future<void> pumpAdmin(
  WidgetTester tester,
  Widget screen, {
  bool isStaff = true,
  FakeAdminPortalRepository? repository,
  List<Object> overrides = const [],
  bool stubVerification = true,
  Duration settle = const Duration(milliseconds: 50),
}) async {
  await tester.pumpWidget(
    adminApp(
      screen,
      isStaff: isStaff,
      repository: repository,
      overrides: overrides,
      stubVerification: stubVerification,
    ),
  );
  await tester.pump();
  await tester.pump(settle);
}

/// The error body every staff-gated screen shares.
const String kStaffGateText = 'Staff access is required';
