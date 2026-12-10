import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/theme/app_theme.dart';
import 'package:buddy_up_flutter/core/theme/contrast_helper.dart';
import 'package:buddy_up_flutter/data/models/messaging.dart';
import 'package:buddy_up_flutter/features/messaging/providers/messaging_provider.dart'
    show kPendingUploadKey, kUploadProgressKey;
import 'package:buddy_up_flutter/features/messaging/utils/message_identity.dart';
import 'package:buddy_up_flutter/features/messaging/widgets/message_bubble.dart';

Message _msg({
  required String senderId,
  String body = 'Hello there',
  String type = 'text',
  Map<String, dynamic> metadata = const {},
  String senderName = 'Sam Rivera',
}) {
  return Message(
    id: 'm-${senderId.hashCode}',
    conversationId: 'c1',
    senderId: senderId,
    body: body,
    messageType: type,
    metadata: metadata,
    senderData: ParticipantData(
      username: 'sam',
      displayName: senderName,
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

BoxDecoration _bubbleDecoration(WidgetTester tester) {
  final container = tester.widget<Container>(
    find.byKey(const ValueKey('message-bubble-container')),
  );
  return container.decoration! as BoxDecoration;
}

double _bubbleCenterX(WidgetTester tester) =>
    tester
        .getCenter(find.byKey(const ValueKey('message-bubble-container')))
        .dx;

void main() {
  const authId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
  const profileId = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
  const otherId = 'cccccccc-cccc-cccc-cccc-cccccccccccc';

  group('default bubble appearance (no custom appearance)', () {
    testWidgets('my default bubble = green gradient, right aligned', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(MessageBubble(message: _msg(senderId: authId), isMine: true)),
      );
      await tester.pump();

      expect(_bubbleCenterX(tester), greaterThan(400));
      final decoration = _bubbleDecoration(tester);
      expect(decoration.color, isNull, reason: 'gradient replaces solid fill');
      expect(decoration.gradient, isA<LinearGradient>());
      final gradient = decoration.gradient! as LinearGradient;
      expect(gradient.colors, containsAll([BuddyColors.green, BuddyColors.greenDeep]));

      // Text over the default own-green stays AA-readable.
      final text = tester.widget<Text>(find.text('Hello there'));
      final color = text.style!.color!;
      expect(
        contrastRatio(color, BuddyColors.green),
        greaterThanOrEqualTo(4.5),
      );
    });

    testWidgets('their default bubble = surfaceContainerHighest, left aligned', (
      tester,
    ) async {
      final theme = buildBuddyLightTheme();
      await tester.pumpWidget(
        _harness(
          MessageBubble(message: _msg(senderId: otherId), isMine: false),
          theme: theme,
        ),
      );
      await tester.pump();

      expect(_bubbleCenterX(tester), lessThan(400));
      final decoration = _bubbleDecoration(tester);
      expect(decoration.gradient, isNull);
      expect(
        decoration.color,
        theme.colorScheme.surfaceContainerHighest,
      );
    });

    testWidgets('custom appearance colour still wins over the gradient', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          MessageBubble(
            message: _msg(senderId: authId),
            isMine: true,
            senderBubbleColor: Colors.white,
          ),
        ),
      );
      await tester.pump();

      final decoration = _bubbleDecoration(tester);
      expect(decoration.gradient, isNull);
      final text = tester.widget<Text>(find.text('Hello there'));
      expect(
        contrastRatio(text.style!.color!, Colors.white),
        greaterThanOrEqualTo(4.5),
      );
    });
  });

  group('cold-start identity fixtures (DM + group perspectives)', () {
    // Flutter cold start: token restored, profile fetch pending — only
    // the auth user id is known. Alignment must already be correct.
    for (final (label, myIds) in [
      ('auth user id only (profile null)', [authId]),
      ('profile userId only', [profileId]),
      ('both ids', [authId, profileId]),
    ]) {
      testWidgets('mine aligns right with $label', (tester) async {
        final mySender = myIds.first;
        final msg = _msg(senderId: mySender);
        final isMine = isMineMessage(msg, myIds);
        expect(isMine, isTrue, reason: label);

        await tester.pumpWidget(
          _harness(
            MessageBubble(message: msg, isMine: isMine, showSender: false),
          ),
        );
        await tester.pump();
        expect(_bubbleCenterX(tester), greaterThan(400), reason: label);
      });

      testWidgets('theirs aligns left with $label', (tester) async {
        final msg = _msg(senderId: otherId);
        final isMine = isMineMessage(msg, myIds);
        expect(isMine, isFalse, reason: label);

        await tester.pumpWidget(
          _harness(
            MessageBubble(message: msg, isMine: isMine, showSender: true),
          ),
        );
        await tester.pump();
        expect(_bubbleCenterX(tester), lessThan(400), reason: label);
      });
    }

    testWidgets('group: my message right, member message left with sender', (
      tester,
    ) async {
      final myIds = myUserIds(authUserId: authId);
      final mine = _msg(senderId: authId, body: 'mine in group');
      final member = _msg(
        senderId: otherId,
        body: 'member in group',
        senderName: 'Pat Lee',
      );

      await tester.pumpWidget(
        _harness(
          // Stretch so each bubble gets the full thread width (the real
          // chat is a ListView) — a centering Column would defeat the
          // end/start alignment under test.
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              MessageBubble(
                message: mine,
                isMine: isMineMessage(mine, myIds),
                showSender: false,
              ),
              MessageBubble(
                message: member,
                isMine: isMineMessage(member, myIds),
                showSender: true,
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      final containers = find.byKey(const ValueKey('message-bubble-container'));
      expect(containers, findsNWidgets(2));
      expect(tester.getCenter(containers.at(0)).dx, greaterThan(400));
      expect(tester.getCenter(containers.at(1)).dx, lessThan(400));
      expect(find.textContaining('Pat Lee'), findsOneWidget);
    });
  });

  group('optimistic upload progress', () {
    testWidgets('voice bubble shows percent from upload_progress', (
      tester,
    ) async {
      final msg = _msg(
        senderId: authId,
        type: 'voice',
        metadata: {
          kPendingUploadKey: true,
          kUploadProgressKey: 0.42,
          'duration_ms': 3000,
        },
      );
      await tester.pumpWidget(
        _harness(MessageBubble(message: msg, isMine: true)),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey('voice-upload-progress')),
        findsOneWidget,
      );
      expect(find.textContaining('42%'), findsOneWidget);
    });

    testWidgets('media bubble chip shows percent while sending', (
      tester,
    ) async {
      final msg = _msg(
        senderId: authId,
        type: 'photo',
        metadata: {
          kPendingUploadKey: true,
          kUploadProgressKey: 0.75,
        },
      );
      await tester.pumpWidget(
        _harness(MessageBubble(message: msg, isMine: true)),
      );
      await tester.pump();

      expect(find.textContaining('Sending · 75%'), findsOneWidget);
    });
  });
}
