import 'package:buddy_up_flutter/shared/widgets/otp_input.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(OtpInput input) => MaterialApp(home: Scaffold(body: input));

void main() {
  testWidgets('a pasted code fills every box and completes once', (tester) async {
    String? changed;
    String? completed;
    await tester.pumpWidget(host(OtpInput(
      onChanged: (code) => changed = code,
      onCompleted: (code) => completed = code,
    )));

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(6));

    // Web autofill / paste arrives as several characters in one box.
    await tester.enterText(fields.first, '123456');
    await tester.pump();

    expect(changed, '123456');
    expect(completed, '123456');
  });

  testWidgets('editing after a failed attempt re-arms completion', (tester) async {
    final completed = <String>[];
    await tester.pumpWidget(host(OtpInput(onCompleted: completed.add)));

    final fields = find.byType(TextField);
    await tester.enterText(fields.first, '123456');
    await tester.pump();
    await tester.enterText(fields.last, '9');
    await tester.pump();

    expect(completed, ['123456', '123459']);
  });

  testWidgets('an incomplete code never completes', (tester) async {
    final completed = <String>[];
    await tester.pumpWidget(host(OtpInput(onCompleted: completed.add)));

    await tester.enterText(find.byType(TextField).first, '12');
    await tester.pump();

    expect(completed, isEmpty);
  });
}
