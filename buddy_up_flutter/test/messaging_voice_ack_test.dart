import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/data/models/messaging.dart';
import 'package:buddy_up_flutter/data/repositories/messaging_repository.dart';
import 'package:buddy_up_flutter/features/messaging/providers/messaging_provider.dart';

Message _msg({
  required String id,
  String senderId = 'me-1',
  String type = 'voice',
  Map<String, dynamic> metadata = const {},
  String createdAt = '2026-12-09T10:00:00Z',
}) {
  return Message(
    id: id,
    conversationId: 'c1',
    senderId: senderId,
    messageType: type,
    metadata: metadata,
    senderData: const ParticipantData(
      userId: 'me-1',
      username: 'me',
      displayName: 'Me',
      avatarUrl: '',
    ),
    createdAt: createdAt,
  );
}

Message _tempVoice({int durationMs = 4200}) => _msg(
  id: 'temp-1',
  metadata: {
    'duration_ms': durationMs,
    kPendingUploadKey: true,
    kUploadFailedKey: false,
    kLocalPathKey: '/tmp/voice.m4a',
  },
);

class _FakeRepo implements MessagingRepository {
  _FakeRepo(this._serverMessages);
  final List<Message> _serverMessages;

  @override
  Future<dynamic> getMessages(
    String conversationId, {
    String? before,
    String? attachmentType,
  }) async => {
    // Hand-built wire maps: the freezed toJson leaves nested
    // ParticipantData unserialized, which fromJson then rejects.
    'data': [
      for (final m in _serverMessages)
        {
          'id': m.id,
          'conversation_id': m.conversationId,
          'sender_id': m.senderId,
          'message_type': m.messageType,
          'body': m.body,
          'media_url': m.mediaUrl,
          'media_mime': m.mediaMime,
          'file_name': m.fileName,
          'metadata': m.metadata,
          'sender_data': {
            'user_id': m.senderData.userId,
            'username': m.senderData.username,
            'display_name': m.senderData.displayName,
            'avatar_url': m.senderData.avatarUrl,
          },
          'created_at': m.createdAt,
        },
    ],
  };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('findServerAckForTemp', () {
    test('matches on duration metadata', () {
      final server = _msg(
        id: 'srv-1',
        metadata: {'duration_ms': 4200},
        createdAt: '2026-12-09T10:00:05Z',
      );
      final ack = findServerAckForTemp(_tempVoice(), [server], {'temp-1'});
      expect(ack?.id, 'srv-1');
    });

    test('ignores known ids, other senders and other types', () {
      final known = _msg(id: 'srv-known', metadata: {'duration_ms': 4200});
      final otherSender = _msg(
        id: 'srv-other',
        senderId: 'them-9',
        metadata: {'duration_ms': 4200},
      );
      final otherType = _msg(
        id: 'srv-text',
        type: 'text',
        metadata: {'duration_ms': 4200},
      );
      final ack = findServerAckForTemp(
        _tempVoice(),
        [known, otherSender, otherType],
        {'temp-1', 'srv-known'},
      );
      expect(ack, isNull);
    });

    test('rejects older history without a duration match', () {
      final old = _msg(id: 'srv-old', createdAt: '2026-12-09T09:00:00Z');
      expect(findServerAckForTemp(_tempVoice(), [old], {'temp-1'}), isNull);
    });
  });

  group('watchOptimisticAck', () {
    test('reconciles via REST when the socket echo never arrives', () async {
      final server = _msg(
        id: 'srv-1',
        metadata: {'duration_ms': 4200},
        createdAt: '2026-12-09T10:00:05Z',
      );
      final container = ProviderContainer(
        overrides: [
          messagingRepositoryProvider.overrideWithValue(_FakeRepo([server])),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(messagesProvider('c1').notifier);
      notifier.addOptimisticMessage(_tempVoice());
      notifier.watchOptimisticAck(
        'temp-1',
        timeout: const Duration(milliseconds: 30),
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));

      final messages = container.read(messagesProvider('c1')).messages;
      expect(messages.map((m) => m.id), ['srv-1']);
    });

    test('marks the bubble failed when the server never got it', () async {
      final container = ProviderContainer(
        overrides: [
          messagingRepositoryProvider.overrideWithValue(_FakeRepo(const [])),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(messagesProvider('c1').notifier);
      notifier.addOptimisticMessage(_tempVoice());
      notifier.watchOptimisticAck(
        'temp-1',
        timeout: const Duration(milliseconds: 30),
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));

      final messages = container.read(messagesProvider('c1')).messages;
      expect(messages, hasLength(1));
      expect(messages.single.metadata[kUploadFailedKey], isTrue);
    });
  });
}
