"""Accountability ping targets, replies, per-target throttle and listing."""

from unittest.mock import patch

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.countdowns.models import CountdownPartner, Routine, RoutinePartner, UserCountdown
from apps.profiles.models import AccountabilityPing, BuddyRelationship, Profile


def _make_user(email, username, display_name=None):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(
        user=user, username=username, display_name=display_name or username,
    )
    return user, profile


class PingTogetherTests(TestCase):
    def setUp(self):
        self.sender_user, self.sender = _make_user('sender@example.com', 'senderx', 'Sender One')
        self.recipient_user, self.recipient = _make_user(
            'recipient@example.com', 'recipientx', 'Recipient One',
        )
        BuddyRelationship.objects.create(
            from_user=self.sender, to_user=self.recipient, status='confirmed',
        )
        self.client = APIClient()
        self.client.force_authenticate(self.sender_user)
        self.recipient_client = APIClient()
        self.recipient_client.force_authenticate(self.recipient_user)

    def _routine(self, owner=None, **kwargs):
        defaults = {
            'user': owner or self.sender,
            'type': 'walk', 'name': 'Morning walk', 'target': 5000, 'unit': 'steps',
            'days': [0, 1, 2],
        }
        defaults.update(kwargs)
        return Routine.objects.create(**defaults)

    def test_ping_with_public_routine_target_and_schedule(self):
        routine = self._routine(owner=self.recipient, visibility='public')
        scheduled = (timezone.now() + timezone.timedelta(hours=2)).isoformat()
        with patch('apps.notifications.tasks.create_notification.delay') as mock_call:
            resp = self.client.post(
                f'/api/v1/profiles/{self.recipient.username}/ping/',
                {
                    'message': 'Walk at 7?', 'target_type': 'routine',
                    'target_id': str(routine.id), 'scheduled_at': scheduled,
                },
                format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        ping = AccountabilityPing.objects.get()
        self.assertEqual(ping.target_type, 'routine')
        self.assertEqual(ping.target_id, str(routine.id))
        self.assertIsNotNone(ping.scheduled_at)
        self.assertFalse(ping.responded)
        # Notification metadata carries the target + together destination.
        metadata = mock_call.call_args[0][4]
        self.assertEqual(metadata['target_type'], 'routine')
        self.assertEqual(metadata['target_id'], str(routine.id))
        self.assertEqual(metadata['scheduled_at'], ping.scheduled_at.isoformat())
        self.assertEqual(metadata['destination'], {'route': '/together'})

    def test_ping_routine_of_accepted_partner_allowed_private_stranger_blocked(self):
        partner_routine = self._routine(owner=self.recipient)
        RoutinePartner.objects.create(
            routine=partner_routine, partner=self.sender, status='accepted',
        )
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.client.post(
                f'/api/v1/profiles/{self.recipient.username}/ping/',
                {
                    'message': 'Partner routine',
                    'target_type': 'routine', 'target_id': str(partner_routine.id),
                },
                format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)

        private_routine = self._routine(owner=self.recipient, type='run', name='Private run')
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.client.post(
                f'/api/v1/profiles/{self.recipient.username}/ping/',
                {
                    'message': 'Sneaky',
                    'target_type': 'routine', 'target_id': str(private_routine.id),
                },
                format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN)
        self.assertFalse(resp.data['success'])

    def test_ping_countdown_target_owner_and_buddies_visibility(self):
        own = UserCountdown.objects.create(
            user=self.sender, custom_reason='Focus',
            countdown_type='manual', unit='days', visibility='private',
        )
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.client.post(
                f'/api/v1/profiles/{self.recipient.username}/ping/',
                {
                    'message': 'My countdown',
                    'target_type': 'countdown', 'target_id': str(own.id),
                },
                format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)

        theirs = UserCountdown.objects.create(
            user=self.recipient, custom_reason='Their focus',
            countdown_type='manual', unit='days', visibility='buddies',
        )
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.client.post(
                f'/api/v1/profiles/{self.recipient.username}/ping/',
                {
                    'message': 'Your buddies countdown',
                    'target_type': 'countdown', 'target_id': str(theirs.id),
                },
                format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)

        # Accepted countdown partner also passes the gate.
        partnered = UserCountdown.objects.create(
            user=self.recipient, custom_reason='Partnered',
            countdown_type='manual', unit='days', visibility='private',
        )
        CountdownPartner.objects.create(
            countdown=partnered, partner=self.sender, status='accepted',
        )
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.client.post(
                f'/api/v1/profiles/{self.recipient.username}/ping/',
                {
                    'message': 'Partner countdown',
                    'target_type': 'countdown', 'target_id': str(partnered.id),
                },
                format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)

    def test_ping_missing_routine_target_is_404_envelope(self):
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.client.post(
                f'/api/v1/profiles/{self.recipient.username}/ping/',
                {
                    'message': 'Where?',
                    'target_type': 'routine',
                    'target_id': '123e4567-e89b-12d3-a456-426614174000',
                },
                format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_404_NOT_FOUND)
        self.assertFalse(resp.data['success'])

    def test_ping_invalid_target_type_is_400(self):
        resp = self.client.post(
            f'/api/v1/profiles/{self.recipient.username}/ping/',
            {'message': 'Hi', 'target_type': 'banana', 'target_id': '1'},
            format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertFalse(resp.data['success'])

    def test_throttle_is_per_target_not_per_pair(self):
        routine_a = self._routine(name='Routine A')
        routine_b = self._routine(type='run', name='Routine B')
        with patch('apps.notifications.tasks.create_notification.delay'):
            first = self.client.post(
                f'/api/v1/profiles/{self.recipient.username}/ping/',
                {
                    'message': 'A', 'target_type': 'routine',
                    'target_id': str(routine_a.id),
                },
                format='json',
            )
            self.assertEqual(first.status_code, status.HTTP_200_OK, first.data)
            # A different target the same day is a different throttle bucket.
            second = self.client.post(
                f'/api/v1/profiles/{self.recipient.username}/ping/',
                {
                    'message': 'B', 'target_type': 'routine',
                    'target_id': str(routine_b.id),
                },
                format='json',
            )
            self.assertEqual(second.status_code, status.HTTP_200_OK, second.data)
            # Same target again today -> 429.
            repeat = self.client.post(
                f'/api/v1/profiles/{self.recipient.username}/ping/',
                {
                    'message': 'A again', 'target_type': 'routine',
                    'target_id': str(routine_a.id),
                },
                format='json',
            )
        self.assertEqual(repeat.status_code, status.HTTP_429_TOO_MANY_REQUESTS)
        self.assertFalse(repeat.data['success'])

    def test_throttle_general_ping_still_pair_per_day(self):
        with patch('apps.notifications.tasks.create_notification.delay'):
            first = self.client.post(
                f'/api/v1/profiles/{self.recipient.username}/ping/',
                {'message': 'General one'}, format='json',
            )
            self.assertEqual(first.status_code, status.HTTP_200_OK, first.data)
            second = self.client.post(
                f'/api/v1/profiles/{self.recipient.username}/ping/',
                {'message': 'General two', 'target_type': 'general'}, format='json',
            )
        self.assertEqual(second.status_code, status.HTTP_429_TOO_MANY_REQUESTS)

    def test_list_pings_received_and_sent(self):
        ping = AccountabilityPing.objects.create(
            from_user=self.sender, to_user=self.recipient,
            message='Together?', target_type='general',
        )

        resp = self.recipient_client.get('/api/v1/profiles/me/pings/?direction=received')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(len(resp.data['data']), 1)
        row = resp.data['data'][0]
        self.assertEqual(row['id'], str(ping.id))
        self.assertEqual(row['from_user']['username'], 'senderx')
        self.assertEqual(row['from_user']['display_name'], 'Sender One')
        self.assertEqual(row['to_user']['username'], 'recipientx')
        self.assertEqual(row['message'], 'Together?')
        self.assertEqual(row['target_type'], 'general')
        self.assertEqual(row['target_id'], '')
        self.assertIsNone(row['scheduled_at'])
        self.assertEqual(row['reply_status'], '')
        self.assertFalse(row['responded'])
        self.assertIsNone(row['responded_at'])
        self.assertIsNotNone(row['created_at'])

        resp = self.client.get('/api/v1/profiles/me/pings/?direction=sent')
        self.assertEqual([r['id'] for r in resp.data['data']], [str(ping.id)])

        resp = self.client.get('/api/v1/profiles/me/pings/?direction=received')
        self.assertEqual(resp.data['data'], [])

    def test_respond_to_ping_notifies_sender(self):
        ping = AccountabilityPing.objects.create(
            from_user=self.sender, to_user=self.recipient, message='Join me?',
        )
        with patch('apps.notifications.tasks.create_notification.delay') as mock_call:
            resp = self.recipient_client.post(
                f'/api/v1/profiles/pings/{ping.id}/respond/',
                {'status': 'accepted', 'message': 'See you there'}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        ping.refresh_from_db()
        self.assertEqual(ping.reply_status, 'accepted')
        self.assertEqual(ping.reply_message, 'See you there')
        self.assertTrue(ping.responded)
        self.assertIsNotNone(ping.responded_at)

        args = mock_call.call_args[0]
        self.assertEqual(str(ping.from_user.user_id), args[0])
        self.assertEqual(args[1], 'accountability_ping')
        self.assertEqual(args[2], 'Recipient One replied to your ping')
        self.assertEqual(args[4]['event'], 'ping_reply')
        self.assertEqual(args[4]['ping_id'], str(ping.id))
        self.assertEqual(args[4]['reply_status'], 'accepted')

    def test_only_recipient_can_respond_and_status_is_validated(self):
        ping = AccountabilityPing.objects.create(
            from_user=self.sender, to_user=self.recipient, message='Join me?',
        )
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.client.post(
                f'/api/v1/profiles/pings/{ping.id}/respond/',
                {'status': 'done'}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN)

        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.recipient_client.post(
                f'/api/v1/profiles/pings/{ping.id}/respond/',
                {'status': 'maybe'}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)
        ping.refresh_from_db()
        self.assertFalse(ping.responded)

    def test_reply_status_syncs_responded_on_model(self):
        ping = AccountabilityPing.objects.create(
            from_user=self.sender, to_user=self.recipient,
            message='Done?', reply_status='done',
        )
        self.assertTrue(ping.responded)
