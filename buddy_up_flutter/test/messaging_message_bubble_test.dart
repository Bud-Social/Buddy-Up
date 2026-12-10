import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:buddy_up_flutter/core/theme/contrast_helper.dart';
import 'package:buddy_up_flutter/data/models/messaging.dart';
import 'package:buddy_up_flutter/features/messaging/widgets/message_bubble.dart';
import 'package:buddy_up_flutter/features/messaging/widgets/swipe_to_reply.dart';
import 'package:buddy_up_flutter/features/messaging/widgets/typing_indicator.dart';

Message _textMsg({required String senderId, String body = 'Hello there'}) {
  return Message(
    id: 'm1',
    conversationId: 'c1',
    senderId: senderId,
    body: body,
    senderData: const ParticipantData(
      username: 'sam',
      displayName: 'Sam Rivera',
    ),
    createdAt: '2026-03-01T10:00:00Z',
  );
}

Widget _harness(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? ThemeData.dark(),
    home: Scaffold(body: SizedBox(width: 800, child: child)),
  );
}

void main() {
  group('MessageBubble alignment', () {
    testWidgets('my bubble aligns end (right) with end Row alignment', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          MessageBubble(message: _textMsg(senderId: 'me'), isMine: true),
        ),
      );
      await tester.pump();

      final center = tester.getCenter(
        find.byKey(const ValueKey('message-bubble-container')),
      );
      expect(
        center.dx,
        greaterThan(400),
        reason: 'bubble should sit on the right half',
      );

      final rows = tester
          .widgetList<Row>(
            find.descendant(
              of: find.byType(MessageBubble),
              matching: find.byType(Row),
            ),
          )
          .toList();
      expect(
        rows.any((r) => r.mainAxisAlignment == MainAxisAlignment.end),
        isTrue,
      );
      final column = tester.widget<Column>(
        find
            .descendant(
              of: find.byType(MessageBubble),
              matching: find.byType(Column),
            )
            .first,
      );
      expect(column.crossAxisAlignment, CrossAxisAlignment.end);
    });

    testWidgets('their bubble aligns start (left) with start Row alignment', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          MessageBubble(message: _textMsg(senderId: 'them'), isMine: false),
        ),
      );
      await tester.pump();

      final center = tester.getCenter(
        find.byKey(const ValueKey('message-bubble-container')),
      );
      expect(
        center.dx,
        lessThan(400),
        reason: 'bubble should sit on the left half',
      );

      final rows = tester
          .widgetList<Row>(
            find.descendant(
              of: find.byType(MessageBubble),
              matching: find.byType(Row),
            ),
          )
          .toList();
      expect(
        rows.any((r) => r.mainAxisAlignment == MainAxisAlignment.start),
        isTrue,
      );
      final column = tester.widget<Column>(
        find
            .descendant(
              of: find.byType(MessageBubble),
              matching: find.byType(Column),
            )
            .first,
      );
      expect(column.crossAxisAlignment, CrossAxisAlignment.start);
    });
  });

  group('MessageBubble contrast', () {
    testWidgets(
      'white appearance bubble gets dark, readable text (dark theme)',
      (tester) async {
        await tester.pumpWidget(
          _harness(
            MessageBubble(
              message: _textMsg(senderId: 'me'),
              isMine: true,
              senderBubbleColor: Colors.white,
            ),
          ),
        );
        await tester.pump();

        final text = tester.widget<Text>(find.text('Hello there'));
        final color = text.style!.color!;
        expect(contrastRatio(color, Colors.white), greaterThanOrEqualTo(4.5));
        expect(color, isNot(Colors.white));
      },
    );

    testWidgets('default receiver bubble in light theme gets readable text', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          MessageBubble(message: _textMsg(senderId: 'them'), isMine: false),
          theme: ThemeData.light(),
        ),
      );
      await tester.pump();

      final text = tester.widget<Text>(find.text('Hello there'));
      final color = text.style!.color!;
      // Light-theme receiver fill is the theme surface (white), so the
      // computed text must clear AA against it — the old hardcoded
      // BuddyColors.textPrimary (white) failed this.
      expect(contrastRatio(color, Colors.white), greaterThanOrEqualTo(4.5));
    });
  });

  group('optimistic voice bubble', () {
    Message voiceMsg(Map<String, dynamic> metadata) => Message(
      id: 'temp-1',
      conversationId: 'c1',
      senderId: 'me',
      messageType: 'voice',
      metadata: metadata,
      senderData: const ParticipantData(username: 'me', displayName: 'Me'),
      createdAt: '2026-03-01T10:00:00Z',
    );

    testWidgets('uploading bubble shows a spinner', (tester) async {
      await tester.pumpWidget(
        _harness(
          MessageBubble(
            message: voiceMsg({
              'pending_upload': true,
              'duration_ms': 3000,
              'local_path': '/tmp/v.m4a',
            }),
            isMine: true,
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('voice-uploading')), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('failed bubble shows retry copy and fires onRetry on tap', (
      tester,
    ) async {
      Message? retried;
      await tester.pumpWidget(
        _harness(
          MessageBubble(
            message: voiceMsg({
              'pending_upload': true,
              'upload_failed': true,
              'duration_ms': 3000,
              'local_path': '/tmp/v.m4a',
            }),
            isMine: true,
            onRetry: (m) => retried = m,
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('tap to retry'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('voice-upload-failed')));
      expect(retried?.id, 'temp-1');
    });
  });

  group('SwipeToReply widget', () {
    testWidgets('a long horizontal drag fires onReply', (tester) async {
      var replies = 0;
      await tester.pumpWidget(
        _harness(
          SwipeToReply(
            onReply: () => replies++,
            child: const SizedBox(height: 48, child: Text('row')),
          ),
        ),
      );
      await tester.pump();
      await tester.drag(find.text('row'), const Offset(90, 0));
      await tester.pump();
      expect(replies, 1);
      expect(find.byKey(const ValueKey('swipe-reply-arrow')), findsOneWidget);
    });

    testWidgets('a short drag does not fire onReply', (tester) async {
      var replies = 0;
      await tester.pumpWidget(
        _harness(
          SwipeToReply(
            onReply: () => replies++,
            child: const SizedBox(height: 48, child: Text('row')),
          ),
        ),
      );
      await tester.pump();
      await tester.drag(find.text('row'), const Offset(12, 0));
      await tester.pump();
      expect(replies, 0);
    });
  });

  group('TypingIndicator', () {
    testWidgets('shows "{name} is typing" at the reserved height', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(const TypingIndicator(userName: 'Sam Rivera')),
      );
      await tester.pump();
      expect(find.text('Sam Rivera is typing'), findsOneWidget);
      final size = tester.getSize(find.byType(TypingIndicator));
      expect(size.height, kTypingIndicatorHeight);
    });
  });
}
