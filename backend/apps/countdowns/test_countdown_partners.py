"""Countdown accountability partners: invite/bulk/accept/join/notify/missed."""

from unittest.mock import patch

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.countdowns.models import (
    CountdownPartner, Routine, RoutinePartner, UserCountdown,
)
from apps.countdowns.tasks import dispatch_missed_countdown_alerts
from apps.profiles.models import BuddyRelationship, Profile


def _make_user(email, username):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username)
    return user, profile


def _client_for(user):
    client = APIClient()
    client.force_authenticate(user)
    return client


class CountdownPartnerTests(TestCase):
    def setUp(self):
        self.owner_user, self.owner = _make_user('cdowner@example.com', 'cdownerx')
        self.partner_user, self.partner = _make_user('cdpartner@example.com', 'cdpartnerx')
        self.partner2_user, self.partner2 = _make_user('cdpartner2@example.com', 'cdpartner2x')
        self.stranger_user, self.stranger = _make_user('cdstranger@example.com', 'cdstrangerx')
        BuddyRelationship.objects.create(
            from_user=self.owner, to_user=self.partner, status='confirmed',
        )
        BuddyRelationship.objects.create(
            from_user=self.partner2, to_user=self.owner, status='confirmed',
        )
        self.countdown = UserCountdown.objects.create(
            user=self.owner, custom_reason='Sobriety focus',
            countdown_type='manual', unit='days',
        )
        self.owner_client = _client_for(self.owner_user)
        self.partner_client = _client_for(self.partner_user)

    def test_serializer_seeking_partner_is_owner_and_partners_count(self):
        countdown = UserCountdown.objects.create(
            user=self.owner, custom_reason='Seek', countdown_type='manual',
            seeking_partner=True,
        )
        resp = self.owner_client.get(f'/api/v1/countdowns/{countdown.id}/')
        self.assertTrue(resp.data['data']['seeking_partner'])
        self.assertTrue(resp.data['data']['is_owner'])
        self.assertEqual(resp.data['data']['partners_count'], 0)

        created = self.owner_client.post('/api/v1/countdowns/', {
            'custom_reason': 'Created seeking', 'countdown_type': 'manual',
            'unit': 'days', 'seeking_partner': True,
        }, format='json')
        self.assertEqual(created.status_code, status.HTTP_201_CREATED, created.data)
        self.assertTrue(created.data['data']['seeking_partner'])

    def test_invite_by_username_notifies_and_lists(self):
        with patch('apps.notifications.tasks.create_notification.delay') as mock_call:
            resp = self.owner_client.post(
                f'/api/v1/countdowns/{self.countdown.id}/partners/',
                {'username': self.partner.username}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        row = CountdownPartner.objects.get(countdown=self.countdown, partner=self.partner)
        self.assertEqual(row.status, 'pending')
        args = mock_call.call_args[0]
        self.assertEqual(args[1], 'accountability_ping')
        self.assertEqual(args[4]['event'], 'invite')
        self.assertEqual(args[4]['countdown_id'], str(self.countdown.id))

        resp = self.owner_client.get(f'/api/v1/countdowns/{self.countdown.id}/partners/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(len(resp.data['data']), 1)
        self.assertEqual(resp.data['data'][0]['username'], self.partner.username)
        self.assertEqual(resp.data['data'][0]['profile_id'], str(self.partner.pk))

    def test_invite_by_profile_id_and_non_buddy_rejected(self):
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.owner_client.post(
                f'/api/v1/countdowns/{self.countdown.id}/partners/',
                {'profile_id': str(self.partner2.pk)}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        self.assertTrue(CountdownPartner.objects.filter(
            countdown=self.countdown, partner=self.partner2, status='pending',
        ).exists())

        resp = self.owner_client.post(
            f'/api/v1/countdowns/{self.countdown.id}/partners/',
            {'username': self.stranger.username}, format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)

    def test_invite_unknown_buddy_is_404(self):
        resp = self.owner_client.post(
            f'/api/v1/countdowns/{self.countdown.id}/partners/',
            {'username': 'nosuchuser'}, format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_404_NOT_FOUND)

    def test_partner_can_accept_and_decline(self):
        with patch('apps.notifications.tasks.create_notification.delay'):
            self.owner_client.post(
                f'/api/v1/countdowns/{self.countdown.id}/partners/',
                {'username': self.partner.username}, format='json',
            )
            self.owner_client.post(
                f'/api/v1/countdowns/{self.countdown.id}/partners/',
                {'username': self.partner2.username}, format='json',
            )

        resp = self.partner_client.patch(
            f'/api/v1/countdowns/{self.countdown.id}/partners/',
            {'status': 'accepted'}, format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        row = CountdownPartner.objects.get(countdown=self.countdown, partner=self.partner)
        self.assertEqual(row.status, 'accepted')
        self.assertIsNotNone(row.joined_at)

        partner2_client = _client_for(self.partner2_user)
        resp = partner2_client.patch(
            f'/api/v1/countdowns/{self.countdown.id}/partners/',
            {'status': 'declined'}, format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(
            CountdownPartner.objects.get(
                countdown=self.countdown, partner=self.partner2,
            ).status,
            'declined',
        )

        # An accepted partner may list partners; a stranger may not.
        resp = self.partner_client.get(f'/api/v1/countdowns/{self.countdown.id}/partners/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        resp = _client_for(self.stranger_user).get(
            f'/api/v1/countdowns/{self.countdown.id}/partners/',
        )
        self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN)

    def test_bulk_invite_partial_errors(self):
        bogus_id = '123e4567-e89b-12d3-a456-426614174000'
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.owner_client.post(
                f'/api/v1/countdowns/{self.countdown.id}/partners/bulk/',
                {
                    'profile_ids': [str(self.partner2.pk), bogus_id],
                    'usernames': [self.partner.username, self.stranger.username],
                },
                format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        data = resp.data['data']
        self.assertEqual(
            data['invited'], [str(self.partner2.pk), str(self.partner.pk)],
        )
        error_ids = {e['identifier'] for e in data['errors']}
        self.assertEqual(error_ids, {bogus_id, self.stranger.username})
        self.assertTrue(all(e['message'] for e in data['errors']))
        self.assertEqual(
            CountdownPartner.objects.filter(countdown=self.countdown).count(), 2,
        )

    def test_bulk_invite_routine(self):
        routine = Routine.objects.create(
            user=self.owner, type='walk', name='Bulk walk',
            target=5000, unit='steps', days=[0],
        )
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.owner_client.post(
                f'/api/v1/countdowns/routines/{routine.id}/partners/bulk/',
                {
                    'usernames': [self.partner.username, 'ghostuser'],
                    'profile_ids': [str(self.partner2.pk)],
                },
                format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(
            resp.data['data']['invited'],
            [str(self.partner2.pk), str(self.partner.pk)],
        )
        self.assertEqual(resp.data['data']['errors'][0]['identifier'], 'ghostuser')
        self.assertTrue(RoutinePartner.objects.filter(
            routine=routine, partner=self.partner, status='pending',
        ).exists())

    def test_join_public_and_seeking_countdowns(self):
        public_cd = UserCountdown.objects.create(
            user=self.owner, custom_reason='Public focus',
            countdown_type='manual', visibility='public',
        )
        with patch('apps.notifications.tasks.create_notification.delay') as mock_call:
            resp = self.partner_client.post(
                f'/api/v1/countdowns/{public_cd.id}/join/', {}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        self.assertTrue(CountdownPartner.objects.filter(
            countdown=public_cd, partner=self.partner, status='accepted',
        ).exists())
        self.assertEqual(mock_call.call_args[0][4]['event'], 'partner_joined')

        seeking_cd = UserCountdown.objects.create(
            user=self.owner, custom_reason='Seeking focus',
            countdown_type='manual', visibility='private', seeking_partner=True,
        )
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.partner_client.post(
                f'/api/v1/countdowns/{seeking_cd.id}/join/', {}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)

    def test_join_private_not_seeking_is_forbidden(self):
        resp = self.partner_client.post(
            f'/api/v1/countdowns/{self.countdown.id}/join/', {}, format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN)

    def test_checkin_and_reset_notify_accepted_partners(self):
        CountdownPartner.objects.create(
            countdown=self.countdown, partner=self.partner, status='accepted',
        )
        CountdownPartner.objects.create(
            countdown=self.countdown, partner=self.partner2, status='pending',
        )
        with patch('apps.notifications.tasks.create_notification.delay') as mock_call:
            resp = self.owner_client.post(
                f'/api/v1/countdowns/{self.countdown.id}/checkin/', {}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        # Only the accepted partner is notified (pending partner2 is not).
        self.assertEqual(mock_call.call_count, 1)
        args = mock_call.call_args[0]
        self.assertEqual(str(self.partner.user_id), args[0])
        self.assertEqual(args[1], 'accountability_ping')
        self.assertEqual(args[4]['event'], 'countdown_checkin')
        self.assertEqual(args[4]['countdown_id'], str(self.countdown.id))

        with patch('apps.notifications.tasks.create_notification.delay') as mock_call:
            resp = self.owner_client.post(
                f'/api/v1/countdowns/{self.countdown.id}/reset/', {}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(mock_call.call_count, 1)
        self.assertEqual(mock_call.call_args[0][4]['event'], 'countdown_reset')

    def test_missed_countdown_alert_notifies_once_and_sets_guard(self):
        row = CountdownPartner.objects.create(
            countdown=self.countdown, partner=self.partner,
            status='accepted', notify_on_miss=True,
        )
        with patch('apps.notifications.tasks.create_notification.delay') as mock_call:
            alerted = dispatch_missed_countdown_alerts()
            alerted_again = dispatch_missed_countdown_alerts()
        self.assertEqual(alerted, 1)
        self.assertEqual(alerted_again, 0)
        self.assertEqual(mock_call.call_count, 1)
        args = mock_call.call_args[0]
        self.assertEqual(args[1], 'accountability_ping')
        self.assertEqual(args[4]['countdown_id'], str(self.countdown.id))
        row.refresh_from_db()
        self.assertEqual(row.last_notified_for, timezone.localdate())

    def test_missed_alert_skips_countdowns_checked_in_today(self):
        checked = UserCountdown.objects.create(
            user=self.owner, custom_reason='Checked focus',
            countdown_type='manual',
        )
        checked.advance()  # writes a checkin event today
        CountdownPartner.objects.create(
            countdown=checked, partner=self.partner, status='accepted',
        )
        # An automatic countdown with no event today is out of scope.
        auto = UserCountdown.objects.create(
            user=self.owner, custom_reason='Auto focus',
            countdown_type='automatic', auto_advance_signal='activity_walk',
        )
        CountdownPartner.objects.create(
            countdown=auto, partner=self.partner, status='accepted',
        )
        with patch('apps.notifications.tasks.create_notification.delay') as mock_call:
            alerted = dispatch_missed_countdown_alerts()
        # self.countdown from setUp has no partners, so nothing alerts.
        self.assertEqual(alerted, 0)
        mock_call.assert_not_called()
