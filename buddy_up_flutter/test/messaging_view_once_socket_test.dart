import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/data/models/messaging.dart';
import 'package:buddy_up_flutter/data/repositories/messaging_repository.dart';
import 'package:buddy_up_flutter/features/messaging/providers/messaging_provider.dart';
import 'package:buddy_up_flutter/features/messaging/services/user_channel_socket.dart';

Message _voiceMsg(String id, {String? openedAt}) => Message(
  id: id,
  conversationId: 'c1',
  senderId: 'them-1',
  messageType: 'voice',
  viewOnce: true,
  viewOnceOpenedAt: openedAt,
  senderData: const ParticipantData(
    userId: 'them-1',
    username: 'them',
    displayName: 'Them',
    avatarUrl: '',
  ),
  createdAt: '2026-12-09T10:00:00Z',
);

class _FakeRepo implements MessagingRepository {
  @override
  Future<dynamic> getConversations({
    String? archived,
    String? kind,
  }) async => {'data': <dynamic>[]};

  @override
  Future<dynamic> getMessages(
    String conversationId, {
    String? before,
    String? attachmentType,
  }) async => {'data': <dynamic>[]};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Exposes [handleViewOnceOpenedEvent] (which takes a provider Ref) to the
/// test's container.
final _handlerProvider =
    Provider.family<void Function(String messageId, String? openedAt), String>(
      (ref, conversationId) => (messageId, openedAt) =>
          handleViewOnceOpenedEvent(
            ref,
            conversationId,
            messageId,
            openedAt: openedAt,
          ),
    );

ProviderContainer _container() {
  final container = ProviderContainer(
    overrides: [messagingRepositoryProvider.overrideWithValue(_FakeRepo())],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('UserChannelSocket.viewOnceOpenedFromPayload', () {
    test('parses the flat broadcast frame', () {
      final parsed = UserChannelSocket.viewOnceOpenedFromPayload({
        'type': 'view_once_opened',
        'conversation_id': 'c1',
        'message_id': 'm9',
        'view_once_opened_at': '2026-12-09T11:00:00Z',
      });
      expect(parsed, isNotNull);
      expect(parsed!.conversationId, 'c1');
      expect(parsed.messageId, 'm9');
      expect(parsed.openedAt, '2026-12-09T11:00:00Z');
    });

    test('parses a nested data payload too', () {
      final parsed = UserChannelSocket.viewOnceOpenedFromPayload({
        'type': 'view_once_opened',
        'data': {'conversation_id': 'c2', 'message_id': 'm3'},
      });
      expect(parsed?.conversationId, 'c2');
      expect(parsed?.messageId, 'm3');
      expect(parsed?.openedAt, isNull);
    });

    test('ignores other frame types and incomplete frames', () {
      expect(
        UserChannelSocket.viewOnceOpenedFromPayload({'type': 'new_message'}),
        isNull,
      );
      expect(
        UserChannelSocket.viewOnceOpenedFromPayload({
          'type': 'view_once_opened',
          'conversation_id': 'c1',
        }),
        isNull,
      );
    });
  });

  group('handleViewOnceOpenedEvent', () {
    test('marks the loaded message opened with the server timestamp', () {
      final container = _container();
      final notifier = container.read(messagesProvider('c1').notifier);
      notifier.addMessage(_voiceMsg('m9'));

      container.read(
        _handlerProvider('c1'),
      )('m9', '2026-12-09T11:00:00Z');

      final messages = container.read(messagesProvider('c1')).messages;
      expect(messages.single.viewOnceOpenedAt, '2026-12-09T11:00:00Z');
      // Loaded path: no reload signal needed.
      expect(container.read(viewOnceOpenedSignalProvider), isEmpty);
    });

    test('message not loaded: bumps the reload signal, no crash', () async {
      final container = _container();
      container.read(_handlerProvider('c1'))('m-unknown', null);
      await Future<void>.delayed(Duration.zero);

      expect(
        container.read(viewOnceOpenedSignalProvider)['c1'],
        1,
        reason: 'chat closed — signal a re-fetch on next open',
      );
      expect(container.read(messagesProvider('c1')).messages, isEmpty);
    });

    test('markViewOnceOpened stamps now when no timestamp is given', () {
      final container = _container();
      final notifier = container.read(messagesProvider('c1').notifier);
      notifier.addMessage(_voiceMsg('m1'));
      notifier.markViewOnceOpened('m1');
      final openedAt = container
          .read(messagesProvider('c1'))
          .messages
          .single
          .viewOnceOpenedAt;
      expect(openedAt, isNotNull);
      expect(DateTime.tryParse(openedAt!), isNotNull);
    });
  });
}
