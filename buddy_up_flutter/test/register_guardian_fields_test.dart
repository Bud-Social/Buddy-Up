import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/features/auth/register_screen.dart';

/// Picking a birthday for a 16–17 year old must reveal the guardian name
/// and email inputs automatically, directly under the date field — the
/// teen cannot register without them, and they are the fields the guardian
/// notification email is sent to.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    dotenv.loadFromString(
      envString: 'API_BASE_URL=https://api.buddyup.app/api/v1',
    );
    // AuthNotifier reads secure storage on init; stub it as signed-out.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
  });

  Future<void> pumpRegister(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: const RegisterScreen(),
        ),
      ),
    );
    await tester.pump();
  }

  /// Brings the date-of-birth control into view (the form scrolls).
  Future<void> revealDob(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Select your date of birth'));
    await tester.pumpAndSettle();
  }

  /// Opens the date picker (its initialDate is Jan 1 of now−18), moves
  /// [monthsForward] months, picks [day], and confirms.
  Future<void> pickDob(
    WidgetTester tester, {
    required int monthsForward,
    required int day,
  }) async {
    await revealDob(tester);
    await tester.tap(find.text('Select your date of birth'));
    await tester.pumpAndSettle();
    for (var i = 0; i < monthsForward; i++) {
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('$day'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  testWidgets('a minor DOB reveals guardian name and email under the date', (
    tester,
  ) async {
    await pumpRegister(tester);
    expect(find.text('Guardian Details'), findsNothing);

    // initialDate is Jan 1 of (now−18); +12 months lands in (now−17), so
    // day 15 is always 16 or 17 years old on the day the test runs.
    await pickDob(tester, monthsForward: 12, day: 15);

    expect(find.text('Guardian Details'), findsOneWidget);
    expect(find.text('Guardian Name'), findsOneWidget);
    expect(find.text('Guardian Email'), findsOneWidget);
    expect(find.text('Guardian Phone'), findsOneWidget);

    // The section sits directly beneath the date-of-birth control.
    final dobYear = DateTime.now().year - 17;
    final dobText = tester.getTopLeft(
      find.text('$dobYear-01-15'),
    );
    final guardianHeader = tester.getTopLeft(find.text('Guardian Details'));
    expect(
      guardianHeader.dy,
      greaterThan(dobText.dy),
      reason: 'guardian fields must render under the birthday picker',
    );
  });

  testWidgets('an 18+ DOB shows no guardian fields', (tester) async {
    await pumpRegister(tester);

    // Confirm the picker on its initialDate: Jan 1 of (now−18) → age 18.
    await revealDob(tester);
    await tester.tap(find.text('Select your date of birth'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('Guardian Details'), findsNothing);
    expect(find.text('Guardian Name'), findsNothing);
  });

  testWidgets('an under-16 DOB is refused instead of showing guardians', (
    tester,
  ) async {
    await pumpRegister(tester);

    // +36 months from (now−18) lands in (now−15): day 15 is always 14–15.
    await pickDob(tester, monthsForward: 36, day: 15);

    expect(
      find.text('You must be at least 16 years old to join BuddyUp Fit.'),
      findsOneWidget,
    );
    expect(find.text('Guardian Details'), findsNothing);
  });
}
