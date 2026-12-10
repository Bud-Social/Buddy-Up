import 'package:buddy_up_flutter/features/analytics/utils/activity_dates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatActivityWhen', () {
    test('formats date + time as MMM d, HH:mm', () {
      expect(formatActivityWhen('2026-01-05T14:30:00'), 'Jan 5, 14:30');
      expect(formatActivityWhen('2026-12-25T09:05:00'), 'Dec 25, 09:05');
    });

    test('missing/unparseable dates render the em dash placeholder', () {
      expect(formatActivityWhen(null), '—');
      expect(formatActivityWhen(''), '—');
      expect(formatActivityWhen('not-a-date'), '—');
    });

    test('falls back to fallbackIso when the primary is missing', () {
      expect(
        formatActivityWhen(null, fallbackIso: '2026-02-01T09:15:00'),
        'Feb 1, 09:15',
      );
      expect(
        formatActivityWhen('garbage', fallbackIso: '2026-02-01T09:15:00'),
        'Feb 1, 09:15',
      );
      // Primary wins when present.
      expect(
        formatActivityWhen(
          '2026-01-05T14:30:00',
          fallbackIso: '2026-02-01T09:15:00',
        ),
        'Jan 5, 14:30',
      );
    });
  });

  group('parseActivityWhen', () {
    test('parses primary, falls back, and tolerates junk', () {
      final primary = parseActivityWhen('2026-01-05T14:30:00', null);
      expect(primary, isNotNull);
      expect(primary!.hour, 14);
      expect(primary.minute, 30);
      expect(primary.isUtc, isFalse);

      final fallback = parseActivityWhen(null, '2026-02-01T09:15:00');
      expect(fallback?.day, 1);
      expect(fallback?.month, 2);

      expect(parseActivityWhen('junk', 'also-junk'), isNull);
      expect(parseActivityWhen(null, null), isNull);
      expect(parseActivityWhen('', '  '), isNull);
    });
  });

  group('compareActivityWhenDesc (recent merge sort)', () {
    test('newest first, null dates last, id tiebreak', () {
      final entries = <({DateTime? date, String id})>[
        (date: parseActivityWhen(null, '2026-01-03T10:00:00'), id: 'w2'),
        (date: null, id: 'no-date-b'),
        (date: parseActivityWhen('2026-01-05T10:00:00', null), id: 'a1'),
        (date: parseActivityWhen('2026-01-05T10:00:00', null), id: 'a0'),
        (date: null, id: 'no-date-a'),
      ]..sort((a, b) => compareActivityWhenDesc(a.date, a.id, b.date, b.id));

      expect(entries.map((e) => e.id).toList(), [
        'a0', // same timestamp as a1: id ascending wins
        'a1',
        'w2', // created_at fallback date, older
        'no-date-a', // nulls last, id tiebreak
        'no-date-b',
      ]);
    });
  });
}
