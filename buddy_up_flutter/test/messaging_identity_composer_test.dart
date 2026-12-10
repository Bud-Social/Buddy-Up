import 'package:flutter_test/flutter_test.dart';
import 'package:buddy_up_flutter/data/models/messaging.dart';
import 'package:buddy_up_flutter/features/messaging/utils/composer_logic.dart';
import 'package:buddy_up_flutter/features/messaging/utils/message_identity.dart';
import 'package:buddy_up_flutter/features/messaging/widgets/swipe_to_reply.dart';

Message _msg({
  required String senderId,
  String senderDataUserId = '',
  String body = 'hi',
}) {
  return Message(
    id: 'm1',
    conversationId: 'c1',
    senderId: senderId,
    body: body,
    senderData: ParticipantData(
      userId: senderDataUserId,
      username: 'sam',
      displayName: 'Sam',
    ),
  );
}

void main() {
  group('isMineMessage / isMineSenderId', () {
    const authId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
    const profileId = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';

    test('matches the auth user id (the usual case)', () {
      expect(
        isMineMessage(_msg(senderId: authId), [authId, profileId]),
        isTrue,
      );
    });

    test('matches the profile user_id when the auth id differs/is absent', () {
      expect(
        isMineMessage(_msg(senderId: profileId), [authId, profileId]),
        isTrue,
      );
      expect(
        isMineMessage(_msg(senderId: profileId), [null, profileId]),
        isTrue,
      );
      expect(isMineMessage(_msg(senderId: profileId), [profileId]), isTrue);
    });

    test('other people are not mine', () {
      expect(
        isMineMessage(_msg(senderId: 'someone-else'), [authId, profileId]),
        isFalse,
      );
    });

    test('comparison is case/whitespace-insensitive (UUID casing)', () {
      expect(
        isMineMessage(_msg(senderId: '  ${authId.toUpperCase()} '), [authId]),
        isTrue,
      );
    });

    test('blank ids never match, even against blank ids', () {
      expect(isMineSenderId('', ['', null]), isFalse);
      expect(isMineMessage(_msg(senderId: ''), [null, '']), isFalse);
    });

    test('senderData.userId is a fallback signal when present', () {
      expect(
        isMineMessage(
          _msg(senderId: 'not-an-id', senderDataUserId: profileId),
          [profileId],
        ),
        isTrue,
      );
    });
  });

  group('myUserIds / primaryMyUserId', () {
    test('collects both ids, drops blanks', () {
      expect(myUserIds(authUserId: ' a ', profileUserId: ''), {'a'});
      expect(myUserIds(authUserId: null, profileUserId: null), isEmpty);
    });

    test('primary prefers the profile user_id format', () {
      expect(
        primaryMyUserId(authUserId: 'auth', profileUserId: 'prof'),
        'prof',
      );
      expect(primaryMyUserId(authUserId: 'auth', profileUserId: ''), 'auth');
      expect(primaryMyUserId(), isNull);
    });
  });

  group('composerCanSend', () {
    test('empty composer cannot send', () {
      expect(composerCanSend(text: ''), isFalse);
      expect(composerCanSend(text: '   '), isFalse);
    });

    test('text enables send', () {
      expect(composerCanSend(text: 'hello'), isTrue);
      expect(composerCanSend(text: ' 😀 '), isTrue);
    });

    test('a staged attachment enables send with no text', () {
      expect(composerCanSend(text: '', hasAttachment: true), isTrue);
    });

    test('a pending emoji/sticker enables send with no text', () {
      expect(composerCanSend(text: '', hasPendingEmojiOrSticker: true), isTrue);
    });
  });

  group('view-once payload rules', () {
    test('documents never go out view-once', () {
      expect(effectiveViewOnce(requested: true, kind: 'document'), isFalse);
      final payload = buildOutgoingMediaPayload(
        kind: 'document',
        mediaUrl: 'https://x/f.pdf',
        mediaMime: 'application/pdf',
        fileName: 'f.pdf',
        viewOnce: true,
      );
      expect(payload['view_once'], isFalse);
    });

    test('photo/video/voice honour the toggle', () {
      for (final kind in ['photo', 'video', 'voice']) {
        expect(
          effectiveViewOnce(requested: true, kind: kind),
          isTrue,
          reason: kind,
        );
        final payload = buildOutgoingMediaPayload(
          kind: kind,
          mediaUrl: 'https://x/$kind',
          mediaMime: '',
          fileName: 'f',
          viewOnce: true,
        );
        expect(payload['view_once'], isTrue, reason: kind);
        expect(payload['message_type'], kind);
      }
      expect(effectiveViewOnce(requested: false, kind: 'photo'), isFalse);
    });

    test('mediaKindForMime maps upload mimes', () {
      expect(mediaKindForMime('image/jpeg'), 'photo');
      expect(mediaKindForMime('VIDEO/MP4'), 'video');
      expect(mediaKindForMime('audio/x-m4a'), 'voice');
      expect(mediaKindForMime('application/pdf'), 'document');
      expect(mediaKindForMime(''), 'document');
    });

    test('payload carries reply/metadata only when present', () {
      final bare = buildOutgoingMediaPayload(
        kind: 'voice',
        mediaUrl: 'u',
        mediaMime: 'audio/mp4',
        fileName: 'v.m4a',
      );
      expect(bare.containsKey('metadata'), isFalse);
      expect(bare.containsKey('reply_to_id'), isFalse);

      final rich = buildOutgoingMediaPayload(
        kind: 'voice',
        mediaUrl: 'u',
        mediaMime: 'audio/mp4',
        fileName: 'v.m4a',
        replyToId: 'r1',
        metadata: {'duration_ms': 4200},
      );
      expect(rich['reply_to_id'], 'r1');
      expect(rich['metadata'], {'duration_ms': 4200});
    });
  });

  group('shouldTriggerSwipeReply', () {
    test('fires past 48px in either direction', () {
      expect(shouldTriggerSwipeReply(dx: 60), isTrue);
      expect(shouldTriggerSwipeReply(dx: -60), isTrue);
      expect(shouldTriggerSwipeReply(dx: 48), isTrue);
    });

    test('short drags do not fire', () {
      expect(shouldTriggerSwipeReply(dx: 20), isFalse);
      expect(shouldTriggerSwipeReply(dx: -47), isFalse);
    });

    test('fast horizontal flick fires below the distance threshold', () {
      expect(shouldTriggerSwipeReply(dx: 30, primaryVelocity: 450), isTrue);
      expect(shouldTriggerSwipeReply(dx: -30, primaryVelocity: -450), isTrue);
    });

    test('opposite flick vetoes a sub-threshold drag', () {
      expect(shouldTriggerSwipeReply(dx: 30, primaryVelocity: -450), isFalse);
    });

    test('vertical-dominant drags are axis-locked out', () {
      expect(shouldTriggerSwipeReply(dx: 60, dy: 90), isFalse);
      expect(shouldTriggerSwipeReply(dx: 60, dy: 10), isTrue);
    });
  });
}
