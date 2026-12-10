import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/api/api_client.dart';
import 'package:buddy_up_flutter/core/auth/biometric_provider.dart';

void main() {
  group('isDefinitiveAuthFailure', () {
    test('expired/invalid refresh tokens are definitive', () {
      expect(
        isDefinitiveAuthFailure(401, {
          'detail': 'Given token not valid',
          'code': 'token_not_valid',
        }),
        isTrue,
      );
      expect(isDefinitiveAuthFailure(401, 'Token is expired'), isTrue);
      expect(isDefinitiveAuthFailure(400, 'Token is invalid'), isTrue);
    });

    test('network/server failures are transient (keep tokens)', () {
      expect(isDefinitiveAuthFailure(500, 'Internal Server Error'), isFalse);
      expect(isDefinitiveAuthFailure(503, {'detail': 'down'}), isFalse);
      expect(isDefinitiveAuthFailure(null, null), isFalse);
      expect(isDefinitiveAuthFailure(401, 'some other problem'), isFalse);
    });
  });

  group('shouldRelockOnResume', () {
    test('immediate timeout relocks whenever backgrounded', () {
      expect(
        shouldRelockOnResume(
          enabled: true,
          locked: false,
          backgroundedFor: const Duration(seconds: 1),
          lockTimeoutSeconds: 0,
        ),
        isTrue,
      );
    });

    test('grace period honours elapsed background time', () {
      expect(
        shouldRelockOnResume(
          enabled: true,
          locked: false,
          backgroundedFor: const Duration(seconds: 30),
          lockTimeoutSeconds: 60,
        ),
        isFalse,
      );
      expect(
        shouldRelockOnResume(
          enabled: true,
          locked: false,
          backgroundedFor: const Duration(seconds: 61),
          lockTimeoutSeconds: 60,
        ),
        isTrue,
      );
    });

    test('disabled or already-locked never transitions', () {
      expect(
        shouldRelockOnResume(
          enabled: false,
          locked: false,
          backgroundedFor: const Duration(minutes: 5),
          lockTimeoutSeconds: 0,
        ),
        isFalse,
      );
      expect(
        shouldRelockOnResume(
          enabled: true,
          locked: true,
          backgroundedFor: const Duration(minutes: 5),
          lockTimeoutSeconds: 0,
        ),
        isTrue,
      );
    });
  });
}
