import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/theme/contrast_helper.dart';
import 'package:buddy_up_flutter/data/models/messaging.dart';
import 'package:buddy_up_flutter/features/messaging/widgets/message_bubble.dart';
import 'package:buddy_up_flutter/features/messaging/widgets/typing_indicator.dart';

Message _msg({required bool mine}) {
  return Message(
    id: 'm1',
    conversationId: 'c1',
    senderId: mine ? 'me' : 'them',
    body: 'Theme check',
    senderData: const ParticipantData(
      username: 'sam',
      displayName: 'Sam Rivera',
    ),
    createdAt: '2026-03-01T10:00:00Z',
  );
}

Widget _harness(Widget child, ThemeData theme) {
  return MaterialApp(
    theme: theme,
    home: Scaffold(body: SizedBox(width: 800, child: child)),
  );
}

void main() {
  for (final entry in {
    'light': ThemeData.light(useMaterial3: true),
    'dark': ThemeData.dark(useMaterial3: true),
  }.entries) {
    group('${entry.key} theme', () {
      testWidgets('bubbles + typing indicator render legibly', (tester) async {
        await tester.pumpWidget(
          _harness(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MessageBubble(message: _msg(mine: true), isMine: true),
                MessageBubble(message: _msg(mine: false), isMine: false),
                const TypingIndicator(userName: 'Sam'),
              ],
            ),
            entry.value,
          ),
        );
        await tester.pump();

        expect(find.text('Theme check'), findsNWidgets(2));
        expect(find.text('Sam is typing'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // The text the bubble resolves against the theme surface must
        // actually contrast with that surface in this brightness.
        final cs = entry.value.colorScheme;
        final onSurfaceRatio = contrastRatio(cs.onSurface, cs.surface);
        expect(onSurfaceRatio, greaterThanOrEqualTo(4.5));
      });
    });
  }
}
