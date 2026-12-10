import 'package:buddy_up_flutter/shared/widgets/creative_overlays.dart';
import 'package:buddy_up_flutter/shared/widgets/emoji_picker_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('capture helpers', () {
    test('ratio values', () {
      expect(captureRatioValue('9:16'), closeTo(9 / 16, 1e-9));
      expect(captureRatioValue('1:1'), 1.0);
      expect(captureRatioValue('4:5'), closeTo(0.8, 1e-9));
      expect(captureRatioValue('16:9'), closeTo(16 / 9, 1e-9));
      expect(captureRatioValue('unknown'), closeTo(9 / 16, 1e-9));
    });

    test('mode duration caps', () {
      expect(captureModeDurationMs('15s'), 15000);
      expect(captureModeDurationMs('60s'), 60000);
      expect(captureModeDurationMs('3m'), 180000);
      expect(captureModeDurationMs('10m'), 600000);
      expect(captureModeDurationMs('Video'), isNull);
      expect(captureModeDurationMs('Photo'), isNull);
      expect(captureModeDurationMs('Text'), isNull);
    });

    test('filter matrices are 4x5 and none is identity', () {
      final identity = filterMatrixForPreset('none');
      expect(identity.length, 20);
      expect(identity[0], 1);
      expect(identity[6], 1);
      expect(identity[12], 1);
      expect(identity[18], 1);
      for (final preset in studioFilterPresets) {
        expect(filterMatrixForPreset(preset).length, 20, reason: preset);
      }
      final adjusted = filterMatrixForPreset(
        'vivid',
        brightness: 10,
        contrast: 20,
        saturation: -20,
      );
      expect(adjusted.length, 20);
      expect(filterMatrixForMeta({'filter': 'mono'}), filterMatrixForPreset('mono'));
    });

    test('canonical adjust dict and strength are honoured', () {
      // Canonical server shape (0..100, neutral 50) must equal the flat
      // delta shape the studio preview uses.
      final canonical = filterMatrixForMeta({
        'adjust': {'brightness': 60, 'contrast': 50, 'saturation': 35},
      });
      final flat = filterMatrixForPreset(
        null,
        brightness: 20,
        saturation: -30,
      );
      expect(canonical, flat);
      // Strength 0 is identity even for a strong preset.
      final weakened = filterMatrixForMeta({
        'filter': 'vivid',
        'filter_strength': 0,
      });
      expect(weakened, filterMatrixForPreset('none'));
    });
  });

  group('emoji multi-select helpers', () {
    test('join and remove', () {
      expect(joinEmojiSelection(['😀', '💪', '🔥']), '😀💪🔥');
      expect(joinEmojiSelection(const []), '');
      expect(removeEmojiAt(['a', 'b', 'c'], 1), ['a', 'c']);
      expect(removeEmojiAt(['a'], 5), ['a']);
    });
  });

  testWidgets('multi emoji sheet inserts concatenated selection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    String? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showEmojiMultiPickerSheet(context);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Add emojis'), findsOneWidget);
    expect(find.text('Insert'), findsOneWidget);
    // Insert starts disabled with an empty tray.
    final insertBtn = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Insert'),
    );
    expect(insertBtn.onPressed, isNull);

    // Tap curated quick-row emojis into the tray.
    await tester.tap(find.text('💪').first);
    await tester.pump();
    await tester.tap(find.text('🔥').first);
    await tester.pump();
    expect(find.text('💪'), findsWidgets);
    await tester.tap(find.widgetWithText(FilledButton, 'Insert'));
    await tester.pumpAndSettle();
    expect(result, contains('💪'));
    expect(result, contains('🔥'));
  });

}
