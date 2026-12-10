import 'package:buddy_up_flutter/data/models/routine.dart';
import 'package:buddy_up_flutter/features/routines/models/day_log.dart';
import 'package:buddy_up_flutter/features/routines/models/routine_schedule.dart';
import 'package:buddy_up_flutter/features/routines/widgets/week_checklist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _entryJson(String id) => {
  'id': id,
  'date': '2026-12-09',
  'mood': 'good',
  'text': 'hi $id',
  'created_at': '2026-12-09T10:00:00Z',
  'media': [
    {'id': 'm-$id', 'kind': 'photo', 'file_url': 'https://x/$id.jpg'},
  ],
};

Routine _routine(String id, String name) =>
    Routine(id: id, displayName: name, target: 5, unit: 'km');

void main() {
  group('normalizeDayLogEntries', () {
    test('old shape: single log map in envelope', () {
      final entries = normalizeDayLogEntries({
        'success': true,
        'data': _entryJson('a'),
      });
      expect(entries, hasLength(1));
      expect(entries.single.id, 'a');
      expect(entries.single.createdAt, '2026-12-09T10:00:00Z');
      expect(entries.single.media.single.fileUrl, 'https://x/a.jpg');
    });

    test('old shape: bare single map and null data', () {
      expect(normalizeDayLogEntries(_entryJson('a')).single.id, 'a');
      expect(normalizeDayLogEntries({'success': true, 'data': null}), isEmpty);
      expect(normalizeDayLogEntries(null), isEmpty);
    });

    test('new shape: list of entries in envelope and bare', () {
      final fromEnvelope = normalizeDayLogEntries({
        'success': true,
        'data': [_entryJson('a'), _entryJson('b')],
      });
      expect(fromEnvelope.map((e) => e.id), ['a', 'b']);

      final bare = normalizeDayLogEntries([_entryJson('c')]);
      expect(bare.single.id, 'c');

      final results = normalizeDayLogEntries({
        'results': [_entryJson('d')],
      });
      expect(results.single.id, 'd');
    });
  });

  group('filterLogsForDate', () {
    test('keeps only check-ins on the selected local day, newest first', () {
      final day = DateTime(2026, 12, 9);
      final routines = [_routine('r1', 'Run'), _routine('r2', 'Read')];
      final checkIns = {
        'r1': [
          RoutineCheckIn(
            id: 'c-today-am',
            routine: 'r1',
            occurredAt: DateTime(2026, 12, 9, 9).toIso8601String(),
          ),
          RoutineCheckIn(
            id: 'c-yesterday',
            routine: 'r1',
            occurredAt: DateTime(2026, 12, 8, 23).toIso8601String(),
          ),
        ],
        'r2': [
          RoutineCheckIn(
            id: 'c-today-pm',
            routine: 'r2',
            occurredAt: DateTime(2026, 12, 9, 15).toIso8601String(),
          ),
          RoutineCheckIn(
            id: 'c-tomorrow',
            routine: 'r2',
            occurredAt: DateTime(2026, 12, 10, 1).toIso8601String(),
          ),
        ],
      };
      final rows = filterLogsForDate(
        routines: routines,
        checkIns: checkIns,
        date: day,
      );
      expect(rows.map((r) => r.log.id), ['c-today-pm', 'c-today-am']);
      expect(rows.first.routine.displayName, 'Read');
    });
  });

  group('journal strip helpers', () {
    test('labels Today/Tomorrow/weekday+date', () {
      final today = DateTime(2026, 12, 9); // Wednesday
      expect(journalStripLabel(today, today), 'Today');
      expect(
        journalStripLabel(today.add(const Duration(days: 1)), today),
        'Tomorrow',
      );
      // Friday 2026-12-11: weekday short (day-of-month is the 2nd line).
      expect(
        journalStripLabel(today.add(const Duration(days: 2)), today),
        'Fri',
      );
      expect(journalStripStartFor(today, today), today);
      expect(
        journalStripStartFor(today.add(const Duration(days: 3)), today),
        today,
      );
      expect(
        journalStripStartFor(today.subtract(const Duration(days: 10)), today),
        today.subtract(const Duration(days: 13)),
      );
    });

    test('media clock labels', () {
      expect(mediaTimeLabel(const Duration(seconds: 12)), '0:12');
      expect(mediaTimeLabel(const Duration(seconds: 65)), '1:05');
      expect(mediaTimeLabel(Duration.zero), '0:00');
    });
  });

  group('reorder helpers', () {
    test('fullOrderWithPendingReorder keeps non-pending slots', () {
      final full = fullOrderWithPendingReorder(
        fullActiveIds: ['a', 'b', 'c', 'd', 'e'],
        pendingIds: ['a', 'c', 'e'],
        draggedId: 'e',
        targetIndex: 0,
      );
      // New pending order [e, a, c] fills the a/c/e slots; b/d stay put.
      expect(full, ['e', 'b', 'a', 'd', 'c']);
    });

    test('reorderedRoutinesWithSortOrder reassigns sortOrder by position', () {
      final routines = [
        _routine('a', 'A').copyWith(sortOrder: 0),
        _routine('b', 'B').copyWith(sortOrder: 1),
        _routine('c', 'C').copyWith(sortOrder: 2),
      ];
      final reordered = reorderedRoutinesWithSortOrder(routines, [
        'c',
        'a',
        'b',
      ]);
      expect(reordered.map((r) => r.id), ['c', 'a', 'b']);
      expect(reordered.map((r) => r.sortOrder), [0, 1, 2]);

      final withMissing = reorderedRoutinesWithSortOrder(routines, ['b']);
      expect(withMissing.map((r) => r.id), ['b', 'a', 'c']);
    });
  });

  testWidgets('week checklist: today collapses without a huge blank list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final routines = [_routine('r1', 'Run'), _routine('r2', 'Read')];
    final checkIns = {
      'r1': [
        RoutineCheckIn(
          id: 'c1',
          routine: 'r1',
          occurredAt: now.toIso8601String(),
        ),
      ],
    };
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WeekChecklist(
              routines: routines,
              checkIns: checkIns,
              onPendingTap: (_) {},
              onStart: (_) {},
              onSkip: (_) {},
              onUncheck: (_, _) {},
              onReorder: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Custom sections: no ExpansionTile / nested ReorderableListView.
    expect(find.byType(ExpansionTile), findsNothing);
    expect(find.byType(ReorderableListView), findsNothing);
    // Today starts expanded: its Done subsection is present.
    expect(find.text('Done'), findsOneWidget);
    expect(find.textContaining('Tomorrow'), findsOneWidget);

    // Collapse today: the Done header leaves the tree (no blank list).
    await tester.tap(find.textContaining('Today'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsNothing);

    // Expand again.
    await tester.tap(find.textContaining('Today'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);
  });
}
