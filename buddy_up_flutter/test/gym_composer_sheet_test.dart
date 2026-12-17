import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/theme/app_theme.dart';
import 'package:buddy_up_flutter/features/gym/widgets/gym_composer_sheet.dart';

Widget _app({String initialType = 'event'}) => ProviderScope(
      child: MaterialApp(
        theme: buildBuddyTheme(),
        home: Scaffold(
          body: GymComposerSheet(
            slug: 'karura',
            gymId: 'g1',
            gymName: 'Karura Fitness',
            initialType: initialType,
          ),
        ),
      ),
    );

void main() {
  testWidgets('one composer switches between post types', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump();

    for (final label in ['Post', 'Schedule', 'Event', 'Live']) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('Create an event for Karura Fitness'), findsOneWidget);

    await tester.tap(find.text('Live'));
    await tester.pump();
    expect(find.text('Go live for Karura Fitness'), findsOneWidget);
    expect(find.text('Open live setup'), findsOneWidget);

    await tester.tap(find.text('Schedule'));
    await tester.pump();
    expect(find.text('Post schedule update'), findsOneWidget);
    expect(find.text('Activity type'), findsOneWidget);
  });

  testWidgets('schedule first opens directly on the schedule form',
      (tester) async {
    await tester.pumpWidget(_app(initialType: 'schedule'));
    await tester.pump();

    expect(find.text('Post schedule update'), findsOneWidget);
  });
}
