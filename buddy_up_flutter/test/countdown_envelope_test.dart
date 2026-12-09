import 'package:buddy_up_flutter/core/api/envelope.dart';
import 'package:buddy_up_flutter/features/countdowns/models/countdown_models.dart';
import 'package:buddy_up_flutter/features/countdowns/providers/countdown_provider.dart';
import 'package:flutter_test/flutter_test.dart';

/// A countdown row shaped like the backend UserCountdownSerializer output.
Map<String, dynamic> countdownRow(Map<String, dynamic> overrides) => {
  'id': 'c1',
  'template': null,
  'template_detail': null,
  'custom_reason': 'No sugar',
  'countdown_type': 'manual',
  'unit': 'days',
  'current_count': 4,
  'target_count': 30,
  'highest_count': 4,
  'visibility': 'private',
  'direction': 'forward',
  'start_date': '2026-01-01',
  'last_checkin_at': null,
  'last_auto_advance_at': null,
  'auto_advance_signal': null,
  'is_active': true,
  'completed_at': null,
  'days_since_start': 4,
  'display_reason': 'No sugar',
  'display_icon': '📅',
  'created_at': '2026-01-01T00:00:00Z',
  'updated_at': '2026-01-05T00:00:00Z',
  'next_checkin_at': '2026-01-06T07:00:00Z',
  'last_reset_at': null,
  'checkin_count': 4,
  'resets_count': 0,
  'seeking_partner': true,
  'is_owner': false,
  'partners_count': 2,
  ...overrides,
};

void main() {
  group('countdown envelope parsing', () {
    test('mutation envelope unwraps into a fully populated countdown', () {
      final raw = {
        'success': true,
        'data': countdownRow(const {}),
        'message': 'Checked in.',
      };

      final countdown = CountdownsNotifier.countdownFromEnvelope(raw);

      expect(countdown.id, 'c1');
      expect(countdown.customReason, 'No sugar');
      expect(countdown.displayReason, 'No sugar');
      expect(countdown.currentCount, 4);
      expect(countdown.targetCount, 30);
      expect(countdown.nextCheckinAt, '2026-01-06T07:00:00Z');
      expect(countdown.seekingPartner, isTrue);
      expect(countdown.isOwner, isFalse);
      expect(countdown.partnersCount, 2);
    });

    test('next_checkin_at null stays null, missing fields default', () {
      final countdown = parseUserCountdown({
        'success': true,
        'data': countdownRow({
          'next_checkin_at': null,
          'seeking_partner': null,
        }),
      });

      expect(countdown.nextCheckinAt, isNull);
      // Explicit null seeking_partner: generated parser falls back to the
      // @Default(false) only when the key is absent; a present null is
      // read as null->default by json_serializable for non-nullable types.
      expect(countdown.seekingPartner, isFalse);
    });

    test('empty id falls back to the requested id', () {
      final countdown = CountdownsNotifier.countdownFromEnvelope({
        'success': true,
        'data': countdownRow({'id': ''}),
      }, fallbackId: 'c-requested');

      expect(countdown.id, 'c-requested');
      expect(countdown.currentCount, 4);
    });

    test('bare countdown map (no envelope) still parses', () {
      final countdown = parseUserCountdown(countdownRow(const {}));
      expect(countdown, isA<UserCountdown>());
      expect(countdown.id, 'c1');
    });

    test('envelope helpers: unwrapData / dataList / hasNextPage', () {
      expect(
        unwrapData({
          'success': true,
          'data': {'id': 'x'},
        }),
        {'id': 'x'},
      );
      expect(
        dataList({
          'success': true,
          'data': [
            {'id': 'a'},
            'junk',
            {'id': 'b'},
          ],
        }).map((m) => m['id']),
        ['a', 'b'],
      );
      expect(
        hasNextPage({
          'success': true,
          'data': const [],
          'pagination': {
            'count': 21,
            'page': 1,
            'page_size': 20,
            'has_next': true,
            'has_previous': false,
          },
        }),
        isTrue,
      );
      expect(
        hasNextPage({
          'success': true,
          'data': const [],
          'pagination': {'count': 3, 'has_next': false},
        }),
        isFalse,
      );
    });
  });
}
