import 'package:buddy_up_flutter/features/together/together_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('canReply pure thread-turn rule', () {
    test('fresh thread, their turn: reply allowed', () {
      expect(canReply(0, false), isTrue);
      expect(canReply(3, false), isTrue);
      expect(canReply(5, false), isTrue);
    });

    test('cap is initial + 6 replies', () {
      expect(kMaxPingReplies, 6);
      expect(canReply(6, false), isFalse);
      expect(canReply(7, false), isFalse);
    });

    test('strict alternation: last sender was me means wait', () {
      expect(canReply(1, true), isFalse);
      expect(canReply(0, true), isFalse);
    });
  });

  group('TogetherPing thread parsing (parallel contract)', () {
    Map<String, dynamic> threadJson() => {
      'id': '42',
      'from_user': {'username': 'sam', 'display_name': 'Sam', 'avatar_url': ''},
      'to_user': {'username': 'alex', 'display_name': 'Alex', 'avatar_url': ''},
      'message': 'Fancy a run?',
      'target_type': 'activity',
      'target_id': '7',
      'reply_status': 'accepted',
      'reply_message': "I'm in!",
      'created_at': '2026-12-01T09:00:00Z',
      'messages': [
        {
          'id': '1',
          'sender_username': 'sam',
          'body': 'Fancy a run?',
          'reply_status': '',
          'created_at': '2026-12-01T09:00:00Z',
        },
        {
          'id': '2',
          'sender_username': 'alex',
          'body': "I'm in!",
          'reply_status': 'accepted',
          'created_at': '2026-12-01T09:05:00Z',
        },
      ],
      'replies_count': 1,
      'thread_full': false,
      'can_reply': true,
    };

    test('parses messages, replies_count, thread_full, can_reply', () {
      final ping = TogetherPing.fromJson(threadJson());
      expect(ping.messages, hasLength(2));
      expect(ping.messages.first.senderUsername, 'sam');
      expect(ping.messages.last.body, "I'm in!");
      expect(ping.messages.last.replyStatus, 'accepted');
      expect(ping.repliesCount, 1);
      expect(ping.threadFull, isFalse);
      expect(ping.serverCanReply, isTrue);
      expect(ping.isPending, isFalse);
    });

    test('turn flips with the last sender', () {
      final ping = TogetherPing.fromJson(threadJson());
      // Alex sent last: Sam is up, Alex waits.
      expect(ping.canReplyNow('sam'), isTrue);
      expect(ping.canReplyNow('alex'), isFalse);
    });

    test('thread full at 6 replies blocks everyone', () {
      final json = threadJson()
        ..['replies_count'] = 6
        ..['thread_full'] = true
        ..['can_reply'] = false;
      final ping = TogetherPing.fromJson(json);
      expect(ping.threadFull, isTrue);
      expect(ping.canReplyNow('sam'), isFalse);
      expect(ping.canReplyNow('alex'), isFalse);
    });

    test('legacy payload synthesises a two-message thread', () {
      final json = threadJson()
        ..remove('messages')
        ..remove('replies_count')
        ..remove('thread_full')
        ..remove('can_reply');
      final ping = TogetherPing.fromJson(json);
      expect(ping.messages, hasLength(2));
      expect(ping.messages.first.senderUsername, 'sam');
      expect(ping.messages.last.senderUsername, 'alex');
      expect(ping.repliesCount, 1);
    });

    test('unanswered legacy ping is pending with one message', () {
      final json = threadJson()
        ..remove('messages')
        ..remove('replies_count')
        ..remove('thread_full')
        ..remove('can_reply')
        ..['reply_status'] = ''
        ..['reply_message'] = '';
      final ping = TogetherPing.fromJson(json);
      expect(ping.messages, hasLength(1));
      expect(ping.repliesCount, 0);
      expect(ping.isPending, isTrue);
      expect(ping.canReplyNow('alex'), isTrue);
      expect(ping.canReplyNow('sam'), isFalse);
    });
  });
}
