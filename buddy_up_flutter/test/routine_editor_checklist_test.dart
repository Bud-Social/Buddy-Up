import 'package:buddy_up_flutter/data/models/routine.dart';
import 'package:buddy_up_flutter/features/notifications/providers/notification_provider.dart';
import 'package:buddy_up_flutter/features/routines/providers/routines_provider.dart';
import 'package:buddy_up_flutter/features/routines/screens/routine_editor_screen.dart';
import 'package:buddy_up_flutter/features/routines/screens/routines_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRoutinesNotifier extends RoutinesNotifier {
  final RoutinesState _state;

  _FakeRoutinesNotifier(this._state);

  @override
  RoutinesState build() => _state;

  @override
  Future<void> load() async {}

  @override
  Future<void> loadPublic() async {}

  @override
  Future<void> loadCheckIns(String routineId) async {}

  @override
  Future<void> reorder(List<String> orderedIds) async {}
}

Widget _wrap(Widget child, RoutinesState state) => ProviderScope(
  overrides: [
    routinesProvider.overrideWith(() => _FakeRoutinesNotifier(state)),
    unreadCountProvider.overrideWith((ref) async => 0),
  ],
  child: MaterialApp(home: child),
);

void main() {
  testWidgets('editor create: time picker tile, Monthly reveals month dropdown', (
    tester,
  ) async {
    // Tall surface so the whole editor form is onstage without scrolling.
    tester.view.physicalSize = const Size(900, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _wrap(const RoutineEditorScreen(), const RoutinesState()),
    );
    await tester.pump();

    // Time is a picker ListTile, not a text field.
    expect(find.text('Time of day'), findsOneWidget);
    expect(find.byType(ListTile), findsWidgets);
    expect(find.text('Not set'), findsOneWidget);

    // Monthly activation reveals the month dropdown.
    expect(find.text('Select month'), findsNothing);
    await tester.tap(find.text('Monthly'));
    await tester.pump();
    expect(find.text('Select month'), findsOneWidget);
    expect(find.text('Every day'), findsOneWidget);
  });

  testWidgets('editor create: built-in type already active is disabled', (
    tester,
  ) async {
    const state = RoutinesState(
      routines: [
        Routine(
          id: 'r1',
          type: 'walk',
          displayName: 'Morning walk',
          isActive: true,
        ),
      ],
    );
    await tester.pumpWidget(_wrap(const RoutineEditorScreen(), state));
    await tester.pump();

    expect(find.text('Already added'), findsWidgets);
    final walkChip = tester.widget<ChoiceChip>(
      find
          .ancestor(
            of: find.text('Walk'),
            matching: find.byType(ChoiceChip),
          )
          .first,
    );
    expect(walkChip.onSelected, isNull);
  });

  testWidgets(
    'checklist: Today expanded shows Pending + Done subsections',
    (tester) async {
      final now = DateTime.now();
      final todayWeekday = now.weekday - 1;
      final state = RoutinesState(
        routines: [
          Routine(
            id: 'r1',
            type: 'walk',
            displayName: 'Morning walk',
            days: [todayWeekday],
            target: 5000,
            unit: 'steps',
          ),
          Routine(
            id: 'r2',
            type: 'run',
            displayName: 'Evening run',
            days: [todayWeekday],
            target: 5,
            unit: 'km',
          ),
        ],
        checkIns: {
          'r2': [
            RoutineCheckIn(
              id: 'c1',
              routine: 'r2',
              occurredAt: now.toLocal().toIso8601String(),
            ),
          ],
        },
      );
      await tester.pumpWidget(_wrap(const RoutinesScreen(), state));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('7-day checklist'), findsOneWidget);
      expect(find.textContaining('1/2 done'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    },
  );
}
