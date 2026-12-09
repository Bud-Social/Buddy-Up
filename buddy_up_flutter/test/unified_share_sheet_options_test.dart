import 'dart:convert';
import 'dart:io';

import 'package:buddy_up_flutter/shared/widgets/unified_share_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late File cardFile;

  setUpAll(() async {
    cardFile = await File(
      '${Directory.systemTemp.path}/unified_share_options_test.png',
    ).create(recursive: true);
    await cardFile.writeAsBytes(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=',
      ),
    );
  });

  testWidgets('card options regenerate the preview via buildCardWithOptions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final captured = <ShareCardOptions>[];
    var legacyCalls = 0;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showUnifiedShareSheet(
                    context: context,
                    title: 'Share activity',
                    previewText: 'Run — 5 km',
                    initialCaption: 'Morning run',
                    buildCard: () async {
                      legacyCalls++;
                      return cardFile;
                    },
                    buildCardWithOptions: (options) async {
                      captured.add(options);
                      return cardFile;
                    },
                    highlightOptions: [
                      ShareHighlightOption(
                        label: 'Gym selfie',
                        filePath: cardFile.path,
                      ),
                    ],
                    routeAvailable: true,
                    onBuddyUp:
                        ({required visibility, required caption}) async =>
                            'draft-1',
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    Future<void> pumpFrames() async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.tap(find.text('open'));
    await pumpFrames();

    expect(find.text('Card'), findsOneWidget);
    expect(find.text('Photo'), findsOneWidget);
    expect(find.text('Route map'), findsOneWidget);
    expect(find.text('Layout'), findsOneWidget);
    expect(find.text('BuddyUp Fit'), findsOneWidget);
    // Default: grid map, classic layout, no highlight.
    expect(captured, isNotEmpty);
    expect(captured.last.mapMode, ShareMapMode.grid);
    expect(captured.last.layout, ShareLayout.classic);
    expect(captured.last.highlightFilePath, isNull);

    final callsAfterOpen = captured.length;

    // Choose the highlight photo (enables overlay layouts).
    await tester.tap(find.widgetWithText(ChoiceChip, 'Gym selfie'));
    await pumpFrames();
    expect(captured.length, greaterThan(callsAfterOpen));
    expect(captured.last.highlightFilePath, cardFile.path);

    // Map: actual tiles.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Map'));
    await pumpFrames();
    expect(captured.last.mapMode, ShareMapMode.actual);
    expect(captured.last.highlightFilePath, cardFile.path);

    // Layout: overlay bottom-right.
    final brThumb = find.byKey(
      const ValueKey('share-layout-overlayBottomRight'),
    );
    await tester.scrollUntilVisible(
      brThumb,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(brThumb);
    await pumpFrames();

    expect(captured.last.mapMode, ShareMapMode.actual);
    expect(captured.last.layout, ShareLayout.overlayBottomRight);
    expect(captured.last.highlightFilePath, cardFile.path);
    // The options builder took precedence over the legacy builder.
    expect(legacyCalls, 0);
  });

  test('ShareCardOptions defaults and equality', () {
    const options = ShareCardOptions();
    expect(options.highlightFilePath, isNull);
    expect(options.mapMode, ShareMapMode.grid);
    expect(options.layout, ShareLayout.classic);
    expect(
      const ShareCardOptions(
        highlightFilePath: '/tmp/a.png',
        mapMode: ShareMapMode.actual,
        layout: ShareLayout.overlayBottomRight,
      ),
      isNot(options),
    );
    expect(
      options.copyWith(mapMode: ShareMapMode.actual),
      const ShareCardOptions(mapMode: ShareMapMode.actual),
    );
  });
}
