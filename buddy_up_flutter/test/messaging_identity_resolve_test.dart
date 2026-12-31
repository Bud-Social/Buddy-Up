import 'package:flutter_test/flutter_test.dart';
import 'package:buddy_up_flutter/data/models/messaging.dart';
import 'package:buddy_up_flutter/features/messaging/utils/conversation_identity.dart';

ParticipantData _p(String id, String username, String displayName) =>
    ParticipantData(userId: id, username: username, displayName: displayName);

Conversation _convo({
  required bool isGroup,
  String groupName = '',
  List<ParticipantData> participants = const [],
}) {
  return Conversation(
    id: 'c1',
    isGroup: isGroup,
    groupName: groupName,
    participantsData: participants,
  );
}

void main() {
  group('ConversationIdentity.resolve — single source of truth', () {
    const meId = '11111111-1111-1111-1111-111111111111';
    const otherId = '22222222-2222-2222-2222-222222222222';

    test('1:1 resolves the non-self partner and never self', () {
      final identity = ConversationIdentity.resolve(
        _convo(
          isGroup: false,
          participants: [
            _p(meId, 'me', 'Me'),
            _p(otherId, 'sam', 'Sam Smith'),
          ],
        ),
        myIds: {meId},
        myUsername: 'me',
      );
      expect(identity.isGroup, isFalse);
      expect(identity.name, 'Sam Smith');
      expect(identity.partner?.userId, otherId);
      expect(identity.partner?.userId, isNot(meId));
      expect(identity.participantCount, 1);
    });

    test('1:1 uses the profile user_id when it differs from the auth id', () {
      // Regression: chat screen previously passed only a single id here while
      // using the full set for the partner lookup, so the two could disagree.
      // The full id set can contain BOTH the auth id and the profile id (two
      // different ids that both mean "me"); neither is the partner.
      const authId = '99999999-9999-9999-9999-999999999999';
      final identity = ConversationIdentity.resolve(
        _convo(
          isGroup: false,
          participants: [
            _p(meId, 'me', 'Me'),
            _p(otherId, 'sam', 'Sam Smith'),
          ],
        ),
        myIds: {authId, meId},
        myUsername: 'me',
      );
      expect(identity.name, 'Sam Smith');
      expect(identity.partner?.userId, otherId);
      expect(identity.partner?.userId, isNot(meId));
      expect(identity.partner?.userId, isNot(authId));
    });

    test('group uses the group name, not a member name', () {
      final identity = ConversationIdentity.resolve(
        _convo(
          isGroup: true,
          groupName: 'Fit Crew',
          participants: [
            _p(meId, 'me', 'Me'),
            _p(otherId, 'sam', 'Sam Smith'),
            _p('33333333-3333-3333-3333-333333333333', 'alex', 'Alex'),
          ],
        ),
        myIds: {meId},
        myUsername: 'me',
      );
      expect(identity.isGroup, isTrue);
      expect(identity.name, 'Fit Crew');
      expect(identity.participantCount, 2); // 3 minus self
    });

    test('group with empty name falls back to Group, not a member', () {
      final identity = ConversationIdentity.resolve(
        _convo(
          isGroup: true,
          groupName: '   ',
          participants: [
            _p(meId, 'me', 'Me'),
            _p(otherId, 'sam', 'Sam Smith'),
          ],
        ),
        myIds: {meId},
        myUsername: 'me',
      );
      expect(identity.name, 'Group');
      expect(identity.participantCount, 1);
    });

    test('cold start with no ids and no username does not show self', () {
      final identity = ConversationIdentity.resolve(
        _convo(
          isGroup: false,
          participants: [
            _p(meId, 'me', 'Me'),
            _p(otherId, 'sam', 'Sam Smith'),
          ],
        ),
        myIds: const {},
        myUsername: '',
      );
      // Cannot identify self — must not pick participantsData.first (self).
      expect(identity.partner, isNull);
      expect(identity.name, 'Chat');
    });

    test('participants that do not include self still resolve the partner', () {
      // Some payloads may omit self; then the sole other participant is the
      // partner (not a fallback to first, which would still be correct here).
      final identity = ConversationIdentity.resolve(
        _convo(
          isGroup: false,
          participants: [_p(otherId, 'sam', 'Sam Smith')],
        ),
        myIds: {meId},
        myUsername: 'me',
      );
      expect(identity.name, 'Sam Smith');
      expect(identity.partner?.userId, otherId);
    });

    test('searchText includes group name and partner', () {
      final identity = ConversationIdentity.resolve(
        _convo(
          isGroup: false,
          participants: [
            _p(meId, 'me', 'Me'),
            _p(otherId, 'sam', 'Sam Smith'),
          ],
        ),
        myIds: {meId},
        myUsername: 'me',
      );
      expect(identity.searchText, contains('sam smith'));
      expect(identity.searchText, contains('sam'));
    });
  });
}