import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/theme/app_theme.dart';
import 'package:buddy_up_flutter/features/messaging/providers/livekit_call_provider.dart';
import 'package:buddy_up_flutter/features/messaging/widgets/call_stage.dart';

CallTile _tile(
  String identity, {
  bool isLocal = false,
  bool isScreenSharing = false,
  double audioLevel = 0,
}) {
  return CallTile(
    identity: identity,
    name: identity,
    isLocal: isLocal,
    isAudioEnabled: true,
    isVideoEnabled: false,
    isScreenSharing: isScreenSharing,
    audioLevel: audioLevel,
  );
}

Widget _harness(List<CallTile> tiles) {
  return MaterialApp(
    theme: ThemeData.dark(),
    home: Scaffold(
      body: SizedBox(width: 400, height: 600, child: CallStage(tiles: tiles)),
    ),
  );
}

Size _tileSize(WidgetTester tester, String identity) => tester.getSize(
  find.byKey(ValueKey('call-stage-tile-$identity')),
);

void main() {
  group('CallStage 2-tile focus', () {
    testWidgets('remote is focus by default; tapping either tile swaps', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness([_tile('me', isLocal: true), _tile('sam')]),
      );
      await tester.pump();

      // Remote large, local overlay at 28% of the 400px stage width.
      expect(_tileSize(tester, 'sam').width, greaterThan(300));
      expect(_tileSize(tester, 'me').width, closeTo(400 * 0.28, 1));

      // Tap the overlay (local) → local becomes the focus tile.
      await tester.tap(find.byKey(const ValueKey('call-stage-tile-me')));
      await tester.pump();
      expect(_tileSize(tester, 'me').width, greaterThan(300));
      expect(_tileSize(tester, 'sam').width, closeTo(400 * 0.28, 1));

      // Tap the focus tile → swaps back.
      await tester.tap(find.byKey(const ValueKey('call-stage-tile-me')));
      await tester.pump();
      expect(_tileSize(tester, 'sam').width, greaterThan(300));
    });

    testWidgets('focus resets when the tile count changes', (tester) async {
      await tester.pumpWidget(
        _harness([_tile('me', isLocal: true), _tile('sam')]),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('call-stage-tile-me')));
      await tester.pump();
      expect(_tileSize(tester, 'me').width, greaterThan(300));

      await tester.pumpWidget(
        _harness([_tile('me', isLocal: true), _tile('sam'), _tile('pat')]),
      );
      await tester.pump();
      await tester.pumpWidget(
        _harness([_tile('me', isLocal: true), _tile('sam')]),
      );
      await tester.pump();
      // Back to 2 tiles: remote focused again.
      expect(_tileSize(tester, 'sam').width, greaterThan(300));
    });
  });

  group('CallStage speaking ring + watermark', () {
    testWidgets('audioLevel > 0.05 draws the green ring', (tester) async {
      await tester.pumpWidget(
        _harness([
          _tile('me', isLocal: true),
          _tile('sam', audioLevel: 0.6),
        ]),
      );
      await tester.pump();

      BoxDecoration decorationOf(String identity) {
        final container = tester.widget<Container>(
          find.byKey(ValueKey('call-stage-tile-$identity')),
        );
        return container.decoration! as BoxDecoration;
      }

      expect(
        decorationOf('sam').border!.top.color,
        BuddyColors.green,
      );
      expect(decorationOf('sam').border!.top.width, 3);
      expect(decorationOf('me').border!.top.width, 0);
    });

    testWidgets('Bud Calls watermark is inside the stage', (tester) async {
      await tester.pumpWidget(_harness([_tile('me', isLocal: true)]));
      await tester.pump();
      expect(find.text('Bud Calls'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('call-stage-watermark')),
        findsOneWidget,
      );
    });
  });

  group('CallStage grids', () {
    testWidgets('3 tiles render an equal grid', (tester) async {
      await tester.pumpWidget(
        _harness([_tile('me', isLocal: true), _tile('a'), _tile('b')]),
      );
      await tester.pump();
      final widthA = _tileSize(tester, 'a').width;
      final widthB = _tileSize(tester, 'b').width;
      expect(widthA, closeTo(widthB, 1));
      expect(find.byKey(const ValueKey('call-stage-strip')), findsNothing);
    });

    testWidgets('screen-share tile takes the main slot', (tester) async {
      await tester.pumpWidget(
        _harness([
          _tile('me', isLocal: true),
          _tile('sam'),
          _tile('slides', isScreenSharing: true),
        ]),
      );
      await tester.pump();

      final shareTopLeft = tester.getTopLeft(
        find.byKey(const ValueKey('call-stage-tile-slides')),
      );
      final samTopLeft = tester.getTopLeft(
        find.byKey(const ValueKey('call-stage-tile-sam')),
      );
      // First slot = stage origin (harness body starts at 0,0); the
      // non-share tile sits in a later slot.
      expect(shareTopLeft.dx, 0);
      expect(shareTopLeft.dy, 0);
      expect(
        samTopLeft.dx > shareTopLeft.dx || samTopLeft.dy > shareTopLeft.dy,
        isTrue,
      );
    });

    testWidgets('>6 tiles: strip below, tap swaps into first slot', (
      tester,
    ) async {
      final tiles = [
        _tile('me', isLocal: true),
        for (var i = 1; i <= 7; i++) _tile('p$i'),
      ];
      await tester.pumpWidget(_harness(tiles));
      await tester.pump();

      expect(find.byKey(const ValueKey('call-stage-strip')), findsOneWidget);
      final stripTile = find.byKey(const ValueKey('call-stage-tile-p7'));
      expect(stripTile, findsOneWidget);

      final firstBefore = tester.getTopLeft(
        find.byKey(const ValueKey('call-stage-tile-me')),
      );
      await tester.tap(stripTile);
      await tester.pump();

      // p7 now occupies the first grid slot (was me's position).
      final p7TopLeft = tester.getTopLeft(
        find.byKey(const ValueKey('call-stage-tile-p7')),
      );
      expect(p7TopLeft, firstBefore);
    });
  });
}
