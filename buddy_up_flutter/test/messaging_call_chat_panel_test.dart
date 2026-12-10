import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/features/messaging/providers/livekit_call_provider.dart';
import 'package:buddy_up_flutter/features/messaging/widgets/call_chat_panel.dart';

void main() {
  group('CallChatPanel', () {
    testWidgets('pumps messages + input; send fires with controller text', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      String? sent;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: CallChatPanel(
              messages: const [
                CallChatEvent(id: 0, text: 'hello from sam', from: 'Sam', isLocal: false),
                CallChatEvent(id: 1, text: 'hi sam', from: 'Me', isLocal: true),
              ],
              controller: controller,
              onClose: () {},
              onSend: (text) async => sent = text,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('call-chat-panel')), findsOneWidget);
      // Messages render as RichText spans (sender + body).
      bool richTextContains(String needle) =>
          find
              .byWidgetPredicate(
                (w) =>
                    w is RichText &&
                    w.text.toPlainText().contains(needle),
              )
              .evaluate()
              .length ==
          1;
      expect(richTextContains('hello from sam'), isTrue);
      expect(richTextContains('hi sam'), isTrue);
      expect(find.byKey(const ValueKey('call-chat-input')), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      controller.text = 'draft message';
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('call-chat-send')));
      await tester.pump();
      expect(sent, 'draft message');
    });

    testWidgets('default height is 40% of the screen', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: CallChatPanel(
              messages: const [],
              controller: controller,
              onClose: () {},
              onSend: (_) async {},
            ),
          ),
        ),
      );
      await tester.pump();
      final size = tester.getSize(
        find.byKey(const ValueKey('call-chat-panel')),
      );
      // +4 top margin is part of the outer size.
      expect(size.height, closeTo(800 * 0.4 + 4, 1));
    });

    testWidgets('explicit height overrides the default', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: CallChatPanel(
              height: 240,
              messages: const [],
              controller: controller,
              onClose: () {},
              onSend: (_) async {},
            ),
          ),
        ),
      );
      await tester.pump();
      final size = tester.getSize(
        find.byKey(const ValueKey('call-chat-panel')),
      );
      expect(size.height, 244); // 240 + 4 top margin
    });
  });
}
