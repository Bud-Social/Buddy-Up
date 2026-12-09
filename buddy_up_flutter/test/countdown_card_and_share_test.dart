import 'dart:convert';
import 'dart:io';

import 'package:buddy_up_flutter/features/countdowns/models/countdown_models.dart';
import 'package:buddy_up_flutter/features/countdowns/providers/countdown_provider.dart';
import 'package:buddy_up_flutter/features/countdowns/screens/countdowns_screen.dart';
import 'package:buddy_up_flutter/features/notifications/providers/notification_provider.dart';
import 'package:buddy_up_flutter/shared/widgets/unified_share_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCountdownsNotifier extends CountdownsNotifier {
  @override
  CountdownsState build() => const CountdownsState(
    countdowns: [
      UserCountdown(
        id: 'c1',
        customReason: 'Sobriety',
        displayReason: 'Sobriety',
        countdownType: 'manual',
        unit: 'days',
        currentCount: 12,
        targetCount: 30,
      ),
    ],
  );

  @override
  Future<void> load({bool? isActive}) async {}
}

void main() {
  late File cardFile;

  setUpAll(() async {
    cardFile = await File(
      '${Directory.systemTemp.path}/share_card_test.png',
    ).create(recursive: true);
    await cardFile.writeAsBytes(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=',
      ),
    );
  });

  testWidgets('countdown card is collapsed to title + counter, expands to details', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          countdownsProvider.overrideWith(() => _FakeCountdownsNotifier()),
          unreadCountProvider.overrideWith((ref) async => 0),
        ],
        child: const MaterialApp(home: CountdownsScreen()),
      ),
    );
    await tester.pump();

    // Collapsed: title and the big counter only — no actions/metrics yet.
    expect(find.text('Sobriety'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Check in'), findsNothing);
    expect(find.text('Buddies together'), findsNothing);

    await tester.tap(find.text('Sobriety'));
    await tester.pump();

    expect(find.text('Check in'), findsOneWidget);
    expect(find.text('Buddies together'), findsOneWidget);
    expect(find.text('Highest'), findsOneWidget);
  });

  testWidgets('unified share sheet offers BuddyUp Fit and Social destinations', (
    tester,
  ) async {
    String? capturedVisibility;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showUnifiedShareSheet(
                    context: context,
                    title: 'Share countdown',
                    previewText: 'Sobriety — 12 days',
                    initialCaption: '12 days!',
                    buildCard: () async => cardFile,
                    onBuddyUp: ({required visibility, required caption}) async {
                      capturedVisibility = visibility;
                      return 'draft-1';
                    },
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    // Bounded pumps: the card preview future + sheet animation settle within
    // a few frames; pumpAndSettle can spin on the loading indicator.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('BuddyUp Fit'), findsOneWidget);
    expect(find.text('Social apps'), findsOneWidget);
    expect(find.text('Continue to composer'), findsOneWidget);

    await tester.tap(find.text('Social apps'));
    await tester.pump();

    expect(find.text('Share card'), findsOneWidget);
    expect(find.text('Copy text & link'), findsOneWidget);
    expect(capturedVisibility, isNull);
  });
}
