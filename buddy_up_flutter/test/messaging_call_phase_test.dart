import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:buddy_up_flutter/features/messaging/providers/livekit_call_provider.dart';
import 'package:buddy_up_flutter/features/messaging/widgets/call_phase_widgets.dart';

void main() {
  group('nextLkCallPhase reducer', () {
    test('outgoing: idle -> calling on join', () {
      expect(
        nextLkCallPhase(LkCallPhase.idle, LkCallEvent.joinStarted),
        LkCallPhase.calling,
      );
    });

    test(
      'outgoing: roomConnected into an empty room stays calling (ringing)',
      () {
        expect(
          nextLkCallPhase(
            LkCallPhase.calling,
            LkCallEvent.roomConnected,
            hasRemoteParticipant: false,
          ),
          LkCallPhase.calling,
        );
      },
    );

    test('outgoing: remote joins -> connecting -> first track -> inCall', () {
      final connecting = nextLkCallPhase(
        LkCallPhase.calling,
        LkCallEvent.participantConnected,
      );
      expect(connecting, LkCallPhase.connecting);
      expect(
        nextLkCallPhase(connecting, LkCallEvent.remoteTrackAvailable),
        LkCallPhase.inCall,
      );
    });

    test('connecting -> inCall on roomConnected (deterministic trigger)', () {
      expect(
        nextLkCallPhase(LkCallPhase.connecting, LkCallEvent.roomConnected),
        LkCallPhase.inCall,
      );
    });

    test(
      'rejoining a populated room: calling + roomConnected + remote -> inCall',
      () {
        expect(
          nextLkCallPhase(
            LkCallPhase.calling,
            LkCallEvent.roomConnected,
            hasRemoteParticipant: true,
          ),
          LkCallPhase.inCall,
        );
      },
    );

    test('incoming accept enters at connecting and progresses to inCall', () {
      // join(isIncoming: true) starts at connecting; roomConnected finishes it.
      expect(
        nextLkCallPhase(LkCallPhase.connecting, LkCallEvent.roomConnected),
        LkCallPhase.inCall,
      );
    });

    test('disconnect from any active phase ends the call', () {
      for (final phase in [
        LkCallPhase.calling,
        LkCallPhase.connecting,
        LkCallPhase.inCall,
      ]) {
        expect(
          nextLkCallPhase(phase, LkCallEvent.disconnected),
          LkCallPhase.ended,
          reason: '$phase',
        );
      }
      expect(
        nextLkCallPhase(LkCallPhase.idle, LkCallEvent.disconnected),
        LkCallPhase.idle,
      );
    });

    test('reset returns to idle; stray events are no-ops', () {
      expect(
        nextLkCallPhase(LkCallPhase.ended, LkCallEvent.resetToIdle),
        LkCallPhase.idle,
      );
      expect(
        nextLkCallPhase(LkCallPhase.idle, LkCallEvent.participantConnected),
        LkCallPhase.idle,
      );
      expect(
        nextLkCallPhase(LkCallPhase.inCall, LkCallEvent.participantConnected),
        LkCallPhase.inCall,
      );
    });

    test('isActive covers calling, connecting and inCall only', () {
      bool active(LkCallPhase p) => LiveKitCallState(phase: p).isActive;
      expect(active(LkCallPhase.calling), isTrue);
      expect(active(LkCallPhase.connecting), isTrue);
      expect(active(LkCallPhase.inCall), isTrue);
      expect(active(LkCallPhase.idle), isFalse);
      expect(active(LkCallPhase.ended), isFalse);
    });
  });

  group('call phase screens (widget smoke)', () {
    testWidgets('calling screen shows Calling… and a working cancel', (
      tester,
    ) async {
      var cancelled = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: CallCallingScreen(
              name: 'Sam Rivera',
              onCancel: () => cancelled++,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('call-calling-screen')), findsOneWidget);
      expect(find.text('Calling…'), findsOneWidget);
      expect(find.text('Sam Rivera'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('call-cancel-button')));
      expect(cancelled, 1);
    });

    testWidgets('connecting screen shows Connecting… with a spinner', (
      tester,
    ) async {
      var cancelled = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: CallConnectingScreen(
              name: 'Sam Rivera',
              onCancel: () => cancelled++,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('call-connecting-screen')),
        findsOneWidget,
      );
      expect(find.text('Connecting…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('call-cancel-button')));
      expect(cancelled, 1);
    });

    testWidgets('status text uses onSurface with a shadow', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: const Scaffold(body: CallConnectingScreen(name: 'Sam')),
        ),
      );
      await tester.pump();
      final textWidget = tester.widget<Text>(find.text('Connecting…'));
      expect(textWidget.style?.color, ThemeData.dark().colorScheme.onSurface);
      expect(textWidget.style?.shadows, isNotEmpty);
    });
  });
}
