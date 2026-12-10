import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buddy_up_flutter/core/analytics/analytics_service.dart';
import 'package:buddy_up_flutter/features/feed/models/composer_media.dart';
import 'package:buddy_up_flutter/features/feed/screens/bud_press_studio_screen.dart';

void main() {
  setUpAll(() {
    // Pre-create the analytics singleton in the real async zone so its
    // periodic flush timer doesn't trip the fake-async pending check.
    AnalyticsService.instance;
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpTrim(
    WidgetTester tester, {
    required ValueChanged<({int start, int end})> onChange,
    ValueChanged<({int start, int end})>? onChangeEnd,
    ValueChanged<int>? onPreviewSeek,
    int durationMs = 60000,
    int trimStartMs = 5000,
    int trimEndMs = 50000,
  }) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: StudioTrimPanel(
              durationMs: durationMs,
              trimStartMs: trimStartMs,
              trimEndMs: trimEndMs,
              maxTrimMs: 180000,
              mediaPath: '',
              onChange: onChange,
              onChangeEnd: onChangeEnd,
              onPreviewSeek: onPreviewSeek,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets(
    'trim filmstrip placeholders render and dragging the right handle '
    'commits a shorter end via onChangeEnd',
    (tester) async {
      ({int start, int end})? committed;
      ({int start, int end})? ended;
      var seekCount = 0;
      await pumpTrim(
        tester,
        onChange: (v) => committed = v,
        onChangeEnd: (v) => ended = v,
        onPreviewSeek: (_) => seekCount++,
      );

      // No media file → 12 placeholder tiles carrying timecode labels.
      expect(find.byIcon(Icons.movie_outlined), findsNWidgets(12));
      expect(find.text('0:00'), findsOneWidget);
      expect(find.text('0:55'), findsOneWidget);
      expect(find.byKey(const ValueKey('trim_start_handle')), findsOneWidget);
      expect(find.byKey(const ValueKey('trim_end_handle')), findsOneWidget);
      expect(find.text('Start 0:05'), findsOneWidget);
      expect(find.text('End 0:50'), findsOneWidget);
      expect(find.text('Duration 0:45'), findsOneWidget);

      await tester.drag(
        find.byKey(const ValueKey('trim_end_handle')),
        const Offset(-120, 0),
      );
      await tester.pump();

      expect(ended, isNotNull);
      expect(committed, ended);
      expect(ended!.end, lessThan(60000));
      expect(ended!.end, lessThan(50000));
      expect(ended!.end, greaterThan(ended!.start));
      // Live seek fired during the drag (and on commit).
      expect(seekCount, greaterThan(0));
    },
  );

  testWidgets('trim frame-step buttons move start/end by one 24fps frame', (
    tester,
  ) async {
    ({int start, int end})? committed;
    await pumpTrim(tester, onChange: (v) => committed = v);

    await tester.tap(find.byKey(const ValueKey('trim_end_plus_frame')));
    await tester.pump();
    expect(committed, isNotNull);
    expect(committed!.end, 50042); // 50000 + 1000/24 rounded
    expect(committed!.start, 5000);

    await tester.tap(find.byKey(const ValueKey('trim_start_minus_frame')));
    await tester.pump();
    expect(committed!.start, 4958);
  });

  testWidgets('trim with unknown duration falls back to a slider', (
    tester,
  ) async {
    await pumpTrim(
      tester,
      onChange: (_) {},
      durationMs: 0,
      trimStartMs: 0,
      trimEndMs: 0,
    );
    expect(find.byType(RangeSlider), findsOneWidget);
    expect(find.textContaining('Waiting for video duration'), findsOneWidget);
    expect(find.byKey(const ValueKey('trim_end_handle')), findsNothing);
  });

  Future<void> pumpStudio(
    WidgetTester tester, {
    Size size = const Size(900, 1800),
    List<ComposerMedia> layers = const [
      ComposerMedia(
        path: '',
        name: 'Clip',
        type: 'video',
        trimEndMs: 60000,
        durationMs: 60000,
        soundId: 'sound-1',
        soundVolume: 80,
        editMeta: {
          'filter': 'none',
          'text_overlays': [
            {'text': 'Hello', 'start_ms': 0, 'end_ms': 20000},
          ],
        },
        captions: [
          {'start_ms': 10000, 'end_ms': 15000, 'text': 'Hi there'},
        ],
      ),
    ],
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(home: BudPressStudioScreen(initialLayers: layers)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('timeline tab hides the studio rail and shows real lanes', (
    tester,
  ) async {
    await pumpStudio(tester);

    // Preview tab: the right rail (Templates) is present.
    expect(find.byIcon(Icons.auto_awesome_outlined), findsWidgets);
    expect(find.text('Hold to compare'), findsOneWidget);

    await tester.tap(find.text('Edit').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Editing mode: rail gone (no Templates icon), lanes + tray visible.
    expect(find.byIcon(Icons.auto_awesome_outlined), findsNothing);
    expect(find.textContaining('Split'), findsWidgets);
    expect(find.textContaining('Speed'), findsWidgets);
    // Sound lane carries the volume label; layer chip selects the layer.
    expect(find.textContaining('vol 80'), findsWidgets);
    expect(find.text('Clip'), findsWidgets);
    // Slim top bar: Done(check) back to preview, plus Undo/Redo.
    expect(find.byTooltip('Done'), findsWidgets);
    expect(find.byIcon(Icons.check), findsWidgets);
  });

  testWidgets('timeline fits a 320px-wide surface without overflow', (
    tester,
  ) async {
    await pumpStudio(
      tester,
      size: const Size(320, 1000),
      layers: const [
        ComposerMedia(
          path: '',
          name: 'Clip',
          type: 'video',
          trimEndMs: 60000,
          durationMs: 60000,
          soundId: 'sound-1',
          soundVolume: 80,
          editMeta: {},
        ),
      ],
    );
    await tester.tap(find.text('Edit').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Split'), findsWidgets);
  });

  testWidgets('holding the preview compares against the original media', (
    tester,
  ) async {
    await pumpStudio(
      tester,
      layers: const [
        ComposerMedia(
          path: '',
          name: 'Clip',
          type: 'video',
          trimEndMs: 60000,
          durationMs: 60000,
          editMeta: {'filter': 'vivid'},
        ),
      ],
    );

    expect(find.text('Hold to compare'), findsOneWidget);
    expect(find.byType(ColorFiltered), findsWidgets);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.add_a_photo)),
    );
    await tester.pump(const Duration(milliseconds: 600));

    // While held: label flips and the filter wrapper is bypassed.
    expect(find.text('Original'), findsOneWidget);
    expect(find.byType(ColorFiltered), findsNothing);

    await gesture.up();
    await tester.pump();
    expect(find.text('Hold to compare'), findsOneWidget);
    expect(find.byType(ColorFiltered), findsWidgets);
  });
}
