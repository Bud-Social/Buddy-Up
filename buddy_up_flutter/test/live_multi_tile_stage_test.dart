import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/features/live/providers/live_session_provider.dart';
import 'package:buddy_up_flutter/features/messaging/providers/livekit_call_provider.dart';
import 'package:buddy_up_flutter/features/messaging/widgets/call_stage.dart';

LiveTileSnapshot _snapshot(
  String identity, {
  bool isLocal = false,
  bool isVideoEnabled = false,
  bool isAudioEnabled = false,
  bool isScreenSharing = false,
}) => LiveTileSnapshot(
  identity: identity,
  name: identity,
  isLocal: isLocal,
  isVideoEnabled: isVideoEnabled,
  isAudioEnabled: isAudioEnabled,
  isScreenSharing: isScreenSharing,
);

CallTile _tile(String identity, {bool isLocal = false}) => CallTile(
  identity: identity,
  name: identity,
  isLocal: isLocal,
  isAudioEnabled: true,
  isVideoEnabled: false,
  isScreenSharing: false,
);

Widget _harness(List<CallTile> tiles, {CallStage? stage}) => MaterialApp(
  theme: ThemeData.dark(),
  home: Scaffold(
    body: SizedBox(
      width: 400,
      height: 600,
      child: stage ?? CallStage(tiles: tiles),
    ),
  ),
);

void main() {
  group('stageTiles keeps the audience off the stage', () {
    test('a receive-only viewer is filtered out', () {
      // Every audience member joins the room with canPublish:false: no
      // camera, no mic. They must not end up in a grid.
      final tiles = [
        _snapshot('host', isAudioEnabled: true),
        _snapshot('viewer1'),
        _snapshot('viewer2'),
      ];
      expect(
        stageTiles(tiles).map((t) => t.identity),
        ['host'],
      );
    });

    test('the host keeps a tile even when fully muted', () {
      // Muted host, nobody else publishing: still on stage (avatar
      // fallback), never silently dropped.
      final tiles = [_snapshot('host')];
      expect(stageTiles(tiles, stageIds: const {'host'}).single.identity, 'host');
      expect(stageTiles(tiles, stageIds: const {'host'}), hasLength(1));
    });

    test('a muted co-host keeps a tile, a muted viewer does not', () {
      final tiles = [
        _snapshot('host', isAudioEnabled: true),
        _snapshot('co'),
        _snapshot('viewer'),
      ];
      final onStage = stageTiles(tiles, stageIds: const {'host', 'co'});
      expect(onStage.map((t) => t.identity), ['host', 'co']);
    });

    test('anyone who switches media on joins without a stage id', () {
      final tiles = [
        _snapshot('viewer'), // off
        _snapshot('cam', isVideoEnabled: true),
        _snapshot('mic', isAudioEnabled: true),
      ];
      expect(
        stageTiles(tiles).map((t) => t.identity),
        ['cam', 'mic'],
      );
    });

    test('a local audience member is still not put on stage', () {
      // Being local is not a reason to show a self-tile to a viewer who
      // is publishing nothing.
      final tiles = [
        _snapshot('me', isLocal: true),
        _snapshot('host', isAudioEnabled: true),
      ];
      expect(stageTiles(tiles).map((t) => t.identity), ['host']);
    });
  });

  group('CallStage with no local participant (live audience view)', () {
    testWidgets('focus and overlay are different participants', (tester) async {
      // Regression: with every tile remote, both `local` and `remote` used
      // to fall back to tiles.first, drawing the same person twice.
      await tester.pumpWidget(_harness([_tile('host'), _tile('co')]));
      await tester.pump();

      final focusWidth = _width(tester, 'host');
      final overlayWidth = _width(tester, 'co');
      expect(focusWidth, greaterThan(300));
      expect(overlayWidth, closeTo(400 * 0.28, 1));
      expect(focusWidth - overlayWidth, greaterThan(100));
    });

    testWidgets('tapping still swaps who is large', (tester) async {
      await tester.pumpWidget(_harness([_tile('host'), _tile('co')]));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('call-stage-tile-co')));
      await tester.pump();
      expect(_width(tester, 'co'), greaterThan(300));
      expect(_width(tester, 'host'), closeTo(400 * 0.28, 1));
    });
  });

  group('CallStage live-room presentation', () {
    testWidgets('watermarkLabel null hides the Bud Calls chip', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          const [],
          stage: const CallStage(tiles: [], watermarkLabel: null),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('call-stage-watermark')), findsNothing);
      expect(find.text('Bud Calls'), findsNothing);
    });

    testWidgets('the default still shows the watermark', (tester) async {
      await tester.pumpWidget(_harness([_tile('host', isLocal: true)]));
      await tester.pump();
      expect(find.text('Bud Calls'), findsOneWidget);
    });

    testWidgets('miniOverlayInset moves the small tile off the action rail', (
      tester,
    ) async {
      // The live room keeps its FAB rail at right:10 (40px wide), so it
      // insets the mini tile to right:60.
      await tester.pumpWidget(
        _harness(
          const [],
          stage: CallStage(
            tiles: [_tile('host'), _tile('co')],
            miniOverlayInset: const EdgeInsets.only(right: 60, bottom: 12),
          ),
        ),
      );
      await tester.pump();

      // 'host' is the focus tile, 'co' the mini overlay.
      final miniRight = tester.getTopRight(
        find.byKey(const ValueKey('call-stage-tile-co')),
      ).dx;
      expect(miniRight, closeTo(400 - 60, 1));
    });
  });
}

double _width(WidgetTester tester, String identity) =>
    tester.getSize(find.byKey(ValueKey('call-stage-tile-$identity'))).width;
