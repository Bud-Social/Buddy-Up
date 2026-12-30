import 'package:buddy_up_flutter/core/auth/auth_provider.dart';
import 'package:buddy_up_flutter/data/models/profile.dart';
import 'package:buddy_up_flutter/data/models/user.dart';
import 'package:buddy_up_flutter/router.dart';
import 'package:flutter_test/flutter_test.dart';

AuthState _auth({
  required bool isStaff,
  bool isAuthenticated = true,
  bool onboardingDone = true,
  bool isLoading = false,
}) {
  return AuthState(
    isAuthenticated: isAuthenticated,
    accessToken: isAuthenticated ? 'token' : null,
    isLoading: isLoading,
    user: isAuthenticated
        ? User(
            id: 'u1',
            email: isStaff ? 'staff@test.com' : 'person@test.com',
            isStaff: isStaff,
          )
        : null,
    profile: isAuthenticated
        ? Profile(
            userId: 'u1',
            username: isStaff ? 'staffer' : 'person',
            displayName: isStaff ? 'Staffer' : 'Person',
            onboardingCompleted: onboardingDone,
          )
        : null,
  );
}

void main() {
  group('admin console is web-only', () {
    test('every admin route is redirected, staff or not', () {
      // The console lives in the web app; the mobile app must not render it
      // even for staff. Deep links included.
      for (final route in const [
        '/admin',
        '/admin/wallet',
        '/admin/users',
        '/admin/analytics',
        '/admin/staff-roles',
        '/admin/verification',
      ]) {
        expect(redirectFor(route, _auth(isStaff: true)), '/feed', reason: route);
        expect(redirectFor(route, _auth(isStaff: false)), '/feed', reason: route);
      }
    });

    test('the redirect stops at a segment boundary', () {
      // startsWith('/admin') alone would also catch a future /administration.
      expect(redirectFor('/administer', _auth(isStaff: false)), isNull);
      expect(redirectFor('/admin-tools', _auth(isStaff: false)), isNull);
    });

    test('a signed-out visitor is sent to login, not to feed', () {
      expect(
        redirectFor('/admin', _auth(isStaff: false, isAuthenticated: false)),
        '/login',
      );
    });
  });

  group('existing navigation rules still hold', () {
    test('a signed-out visitor reaches the public pages', () {
      expect(
        redirectFor('/terms', _auth(isStaff: false, isAuthenticated: false)),
        isNull,
      );
      expect(
        redirectFor('/login', _auth(isStaff: false, isAuthenticated: false)),
        isNull,
      );
    });

    test('family invite accept stays reachable signed out and signed in', () {
      final signedOut = _auth(isStaff: false, isAuthenticated: false);
      expect(redirectFor('/settings/family/accept', signedOut), isNull);
      expect(
        redirectFor('/settings/family/accept', _auth(isStaff: false)),
        isNull,
      );
    });

    test('staff invites are not a mobile flow any more', () {
      // Accepting a staff invite is part of the web-only console; a signed-out
      // mobile visitor is sent to login like any other protected route.
      expect(
        redirectFor(
          '/staff-invite/token123',
          _auth(isStaff: false, isAuthenticated: false),
        ),
        '/login',
      );
    });

    test('incomplete onboarding is finished first', () {
      expect(
        redirectFor('/feed', _auth(isStaff: true, onboardingDone: false)),
        '/onboarding',
      );
    });

    test('guardian linking is reachable once onboarding is done', () {
      // A 16–17 sign-up finishes setup on /settings/family (see
      // onboardingFinishLocation); the gate must let that land, while still
      // owning the session until onboarding actually completes.
      expect(
        redirectFor('/settings/family', _auth(isStaff: false)),
        isNull,
      );
      expect(
        redirectFor(
          '/settings/family',
          _auth(isStaff: false, onboardingDone: false),
        ),
        '/onboarding',
      );
    });

    test('a signed-in user is kept off the public pages', () {
      expect(redirectFor('/login', _auth(isStaff: false)), '/feed');
    });

    test('a normal route is untouched', () {
      expect(redirectFor('/feed', _auth(isStaff: false)), isNull);
      expect(redirectFor('/gyms/karura/manage', _auth(isStaff: false)), isNull);
    });

    test('nothing is decided while the session is still loading', () {
      expect(
        redirectFor('/admin', _auth(isStaff: false, isLoading: true)),
        isNull,
      );
    });
  });
}
