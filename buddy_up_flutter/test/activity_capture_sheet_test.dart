import 'package:buddy_up_flutter/features/analytics/widgets/activity_capture_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpSheet(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ActivityCaptureSheet()),
      ),
    );
    await tester.pump();
  }

  testWidgets('capture sheet offers only camera/mic options — no gallery', (
    tester,
  ) async {
    await pumpSheet(tester);

    expect(find.text('Capture highlight'), findsOneWidget);
    expect(find.text('Take photo'), findsOneWidget);
    expect(find.text('Record video'), findsOneWidget);
    expect(find.text('Record audio'), findsOneWidget);

    // The point of the sheet: highlights are captured live, never picked
    // from a library.
    expect(find.textContaining('allery'), findsNothing);
    expect(find.textContaining('Photo library'), findsNothing);
    expect(find.textContaining('Choose'), findsNothing);
    expect(find.textContaining('Pick'), findsNothing);
  });

  testWidgets('showActivityCaptureSheet opens the same three options', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => showActivityCaptureSheet(context),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Take photo'), findsOneWidget);
    expect(find.text('Record video'), findsOneWidget);
    expect(find.text('Record audio'), findsOneWidget);
    expect(find.textContaining('allery'), findsNothing);

    // Dismissing resolves without a capture.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Take photo'), findsNothing);
  });
}
