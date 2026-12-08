import 'package:buddy_up_flutter/features/analytics/utils/share_draft_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('extractShareDraftId', () {
    test('reads the canonical envelope shape (countdown contract)', () {
      expect(
        extractShareDraftId({
          'success': true,
          'data': {'draft_id': 'draft-123'},
        }),
        'draft-123',
      );
    });

    test('accepts a bare draft_id and a data.id fallback', () {
      expect(extractShareDraftId({'draft_id': 42}), '42');
      expect(
        extractShareDraftId({
          'data': {'id': 'abc'},
        }),
        'abc',
      );
    });

    test('returns null when no usable id is present', () {
      expect(extractShareDraftId(null), isNull);
      expect(extractShareDraftId('nope'), isNull);
      expect(extractShareDraftId({'data': {}}), isNull);
      expect(
        extractShareDraftId({
          'data': {'draft_id': ''},
        }),
        isNull,
      );
      expect(extractShareDraftId({'draft_id': null}), isNull);
    });
  });

  group('shareVisibilityLabel', () {
    test('labels every draft option', () {
      expect(shareVisibilityLabel('public'), 'Public');
      expect(shareVisibilityLabel('followers'), 'Followers');
      expect(shareVisibilityLabel('buddies'), 'Buddies');
      expect(shareVisibilityLabel('gym_members'), 'Gym members');
      expect(shareVisibilityLabel('private'), 'Private');
    });

    test('falls back to a capitalised value for unknown options', () {
      expect(shareVisibilityLabel('everyone'), 'Everyone');
      expect(shareVisibilityLabel(''), '');
    });
  });

  test('draft visibility options mirror the countdown sheet', () {
    expect(shareDraftVisibilityOptions, [
      'public',
      'followers',
      'buddies',
      'private',
    ]);
  });
}
