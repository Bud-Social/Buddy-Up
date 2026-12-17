import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/theme/app_theme.dart';
import 'package:buddy_up_flutter/shared/widgets/scheduled_card.dart';

Widget _app(Widget child) => MaterialApp(
      theme: buildBuddyTheme(),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  test('starts-in label maths', () {
    final now = DateTime(2026, 12, 17, 12);
    expect(scheduledStartsInLabel(now.add(const Duration(minutes: 30)), now),
        'Starts in 30m');
    expect(
        scheduledStartsInLabel(
            now.add(const Duration(hours: 2, minutes: 15)), now),
        'Starts in 2h 15m');
    expect(scheduledStartsInLabel(now.add(const Duration(days: 3)), now),
        'Starts in 3d');
    expect(scheduledStartsInLabel(now.subtract(const Duration(minutes: 1)), now),
        'Starting now');
  });

  testWidgets('countdown label renders and cancels its ticker on dispose',
      (tester) async {
    final target = DateTime.now().add(const Duration(hours: 2));
    await tester.pumpWidget(_app(CountdownLabel(target: target)));
    expect(find.textContaining('Starts in'), findsOneWidget);
    // Dispose: a leaked periodic timer would fail the pending-timer check.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reminder button reflects off/on/busy states', (tester) async {
    await tester.pumpWidget(_app(const ReminderButton(reminded: false)));
    expect(find.text('Remind me'), findsOneWidget);

    await tester.pumpWidget(
      _app(const ReminderButton(reminded: true, reminderMinutes: 30)),
    );
    expect(find.text('Reminder 30m before'), findsOneWidget);

    await tester.pumpWidget(
      _app(const ReminderButton(reminded: true, reminderMinutes: 60)),
    );
    expect(find.text('Reminder 1h before'), findsOneWidget);

    await tester.pumpWidget(
      _app(const ReminderButton(reminded: true, reminderMinutes: 1440)),
    );
    expect(find.text('Reminder 1d before'), findsOneWidget);

    await tester.pumpWidget(
      _app(const ReminderButton(reminded: false, busy: true)),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('reminder picker returns the chosen minutes', (tester) async {
    int? result = -1;
    await tester.pumpWidget(MaterialApp(
      theme: buildBuddyTheme(),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showReminderPicker(
                context,
                title: 'Sunrise yoga',
                current: 30,
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Remind me — Sunrise yoga'), findsOneWidget);

    await tester.tap(find.text('1 hour before'));
    await tester.pumpAndSettle();
    expect(result, 60);
  });
}
