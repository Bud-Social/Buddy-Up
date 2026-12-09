"""Ping threads: alternating replies, cap of 6, serializer fields, compat."""
from unittest.mock import patch

from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.profiles.models import (
    AccountabilityPing, BuddyRelationship, PingMessage, Profile,
)


def _make_user(email, username, display_name=None):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(
        user=user, username=username, display_name=display_name or username,
    )
    return user, profile


class PingThreadTests(TestCase):
    def setUp(self):
        self.sender_user, self.sender = _make_user(
            'threadsender@example.com', 'threads', 'Thread Sender',
        )
        self.recipient_user, self.recipient = _make_user(
            'threadrecipient@example.com', 'threadr', 'Thread Recipient',
        )
        self.stranger_user, self.stranger = _make_user(
            'threadstranger@example.com', 'threadx', 'Thread Stranger',
        )
        BuddyRelationship.objects.create(
            from_user=self.sender, to_user=self.recipient, status='confirmed',
        )
        self.sender_client = APIClient()
        self.sender_client.force_authenticate(self.sender_user)
        self.recipient_client = APIClient()
        self.recipient_client.force_authenticate(self.recipient_user)
        self.stranger_client = APIClient()
        self.stranger_client.force_authenticate(self.stranger_user)

    def _legacy_ping(self, message='Join me?'):
        return AccountabilityPing.objects.create(
            from_user=self.sender, to_user=self.recipient, message=message,
        )

    def _post_message(self, client, ping, payload):
        with patch('apps.notifications.tasks.create_notification.delay'):
            return client.post(
                f'/api/v1/profiles/pings/{ping.id}/messages/',
                payload, format='json',
            )

    def _received_row(self, ping):
        resp = self.recipient_client.get('/api/v1/profiles/me/pings/?direction=received')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        return next(row for row in resp.data['data'] if row['id'] == str(ping.id))

    def test_legacy_ping_synthesizes_initial_message(self):
        ping = self._legacy_ping()
        row = self._received_row(ping)
        self.assertEqual(row['replies_count'], 0)
        self.assertFalse(row['thread_full'])
        self.assertTrue(row['can_reply'])
        self.assertEqual(len(row['messages']), 1)
        initial = row['messages'][0]
        self.assertTrue(initial['is_initial'])
        self.assertIsNone(initial['id'])
        self.assertEqual(initial['body'], 'Join me?')
        self.assertEqual(initial['sender_username'], 'threads')

        sent = self.sender_client.get('/api/v1/profiles/me/pings/?direction=sent')
        sent_row = next(r for r in sent.data['data'] if r['id'] == str(ping.id))
        self.assertFalse(sent_row['can_reply'])

    def test_send_ping_creates_initial_message_row(self):
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.sender_client.post(
                f'/api/v1/profiles/{self.recipient.username}/ping/',
                {'message': 'Morning walk?'}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        message = PingMessage.objects.get()
        self.assertEqual(message.sender, self.sender)
        self.assertEqual(message.body, 'Morning walk?')

        ping = AccountabilityPing.objects.get()
        row = self._received_row(ping)
        self.assertEqual(len(row['messages']), 1)
        self.assertEqual(row['messages'][0]['id'], str(message.id))
        self.assertTrue(row['messages'][0]['is_initial'])
        self.assertEqual(row['replies_count'], 0)

    def test_alternating_enforced_and_receiver_status_sets_root(self):
        ping = self._legacy_ping()

        # The initial ping counts as the sender's turn.
        resp = self._post_message(self.sender_client, ping, {'body': 'Me again?'})
        self.assertEqual(resp.status_code, status.HTTP_409_CONFLICT, resp.data)
        self.assertEqual(resp.data['code'], 'ping_turn')

        resp = self._post_message(
            self.recipient_client, ping,
            {'body': 'Yes, see you there', 'status': 'accepted'},
        )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        ping.refresh_from_db()
        self.assertEqual(ping.reply_status, 'accepted')
        self.assertTrue(ping.responded)
        self.assertIsNotNone(ping.responded_at)

        # Same sender twice in a row is rejected.
        resp = self._post_message(self.recipient_client, ping, {'body': 'Hello?'})
        self.assertEqual(resp.status_code, status.HTTP_409_CONFLICT, resp.data)
        self.assertEqual(resp.data['data']['code'], 'ping_turn')

        resp = self._post_message(self.sender_client, ping, {'body': 'Bring water'})
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)

        row = self._received_row(ping)
        self.assertEqual(row['replies_count'], 2)
        self.assertEqual(
            [m['body'] for m in row['messages']],
            ['Join me?', 'Yes, see you there', 'Bring water'],
        )
        self.assertTrue(row['can_reply'])

    def test_receiver_body_only_reply_sets_responded(self):
        ping = self._legacy_ping()
        resp = self._post_message(self.recipient_client, ping, {'body': 'On my way'})
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        ping.refresh_from_db()
        self.assertTrue(ping.responded)
        self.assertIsNotNone(ping.responded_at)
        self.assertEqual(ping.reply_status, '')

    def test_only_participants_can_post(self):
        ping = self._legacy_ping()
        resp = self._post_message(self.stranger_client, ping, {'body': 'Sneaky'})
        self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN, resp.data)
        self.assertEqual(PingMessage.objects.count(), 0)

    def test_blank_body_and_invalid_status_rejected(self):
        ping = self._legacy_ping()
        resp = self._post_message(self.recipient_client, ping, {'body': '  '})
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST, resp.data)
        resp = self._post_message(
            self.recipient_client, ping, {'body': 'Hi', 'status': 'maybe'},
        )
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST, resp.data)

    def test_cap_of_six_replies(self):
        ping = self._legacy_ping()
        clients = [self.recipient_client, self.sender_client]
        for index in range(6):
            resp = self._post_message(
                clients[index % 2], ping, {'body': f'Reply {index + 1}'},
            )
            self.assertEqual(resp.status_code, status.HTTP_201_CREATED, (index, resp.data))

        row = self._received_row(ping)
        self.assertEqual(row['replies_count'], 6)
        self.assertTrue(row['thread_full'])
        self.assertFalse(row['can_reply'])
        self.assertEqual(len(row['messages']), 7)

        resp = self._post_message(self.recipient_client, ping, {'body': 'One more'})
        self.assertEqual(resp.status_code, status.HTTP_409_CONFLICT, resp.data)
        self.assertEqual(resp.data['code'], 'ping_thread_full')
        self.assertEqual(PingMessage.objects.count(), 6)

    def test_respond_endpoint_appends_thread_message(self):
        ping = self._legacy_ping()
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.recipient_client.post(
                f'/api/v1/profiles/pings/{ping.id}/respond/',
                {'status': 'done', 'message': 'Done it'}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        ping.refresh_from_db()
        self.assertEqual(ping.reply_status, 'done')
        self.assertEqual(ping.reply_message, 'Done it')
        self.assertTrue(ping.responded)

        stored = PingMessage.objects.get()
        self.assertEqual(stored.sender, self.recipient)
        self.assertEqual(stored.body, 'Done it')
        self.assertEqual(stored.reply_status, 'done')

        row = self._received_row(ping)
        self.assertEqual(row['replies_count'], 1)
        self.assertEqual(len(row['messages']), 2)
        self.assertEqual(row['messages'][0]['body'], 'Join me?')
        self.assertEqual(row['messages'][1]['body'], 'Done it')

        # Alternation now belongs to the original sender.
        resp = self._post_message(self.sender_client, ping, {'body': 'Nice work'})
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
