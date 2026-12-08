"""Accountability slice: derived countdown metrics, notes, partner access,
public join, and the reminder/missed dispatch tasks."""

from datetime import timedelta
from unittest.mock import patch

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.countdowns.models import Routine, RoutinePartner, UserCountdown
from apps.countdowns.tasks import (
    dispatch_missed_routine_alerts,
    dispatch_routine_reminders,
)
from apps.profiles.models import BuddyRelationship, Profile


def _make_user(email, username):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username)
    return user, profile


class CountdownDerivedMetricsTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_user('derived@example.com', 'deriveduser')
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def test_create_with_visibility_and_direction(self):
        resp = self.client.post('/api/v1/countdowns/', {
            'custom_reason': 'Focus', 'countdown_type': 'manual', 'unit': 'days',
            'visibility': 'followers', 'direction': 'backward', 'target_count': 30,
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED)
        self.assertEqual(resp.data['data']['visibility'], 'followers')
        self.assertEqual(resp.data['data']['direction'], 'backward')

    def test_highest_survives_reset_and_counts_are_real(self):
        c = UserCountdown.objects.create(
            user=self.profile, custom_reason='Focus',
            countdown_type='manual', unit='days',
        )
        for _ in range(3):
            c.advance()
        c.reset()
        resp = self.client.get(f'/api/v1/countdowns/{c.id}/')
        self.assertEqual(resp.data['data']['highest_count'], 3)
        self.assertEqual(resp.data['data']['checkin_count'], 3)
        self.assertEqual(resp.data['data']['resets_count'], 1)
        self.assertEqual(resp.data['data']['current_count'], 0)

    def test_add_note_event(self):
        c = UserCountdown.objects.create(
            user=self.profile, custom_reason='Focus',
            countdown_type='manual', unit='days',
        )
        resp = self.client.post(
            f'/api/v1/countdowns/{c.id}/events/', {'note': 'Felt strong today'}, format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED)
        self.assertEqual(resp.data['data']['event_type'], 'note')
        self.assertEqual(resp.data['data']['note'], 'Felt strong today')
        self.assertEqual(c.current_count, 0)

    def test_blank_note_rejected(self):
        c = UserCountdown.objects.create(
            user=self.profile, custom_reason='Focus',
            countdown_type='manual', unit='days',
        )
        resp = self.client.post(f'/api/v1/countdowns/{c.id}/events/', {'note': '  '}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)


class PartnerAccessTests(TestCase):
    def setUp(self):
        self.owner_user, self.owner = _make_user('owner@example.com', 'ownerx')
        self.partner_user, self.partner = _make_user('partner@example.com', 'partnerx')
        BuddyRelationship.objects.create(
            from_user=self.owner, to_user=self.partner, status='confirmed',
        )
        self.routine = Routine.objects.create(
            user=self.owner, type='walk', name='Morning walk',
            target=5000, unit='steps', days=list(range(7)), tracking='manual',
        )
        RoutinePartner.objects.create(
            routine=self.routine, partner=self.partner, status='accepted',
        )
        self.owner_client = APIClient()
        self.owner_client.force_authenticate(self.owner_user)
        self.partner_client = APIClient()
        self.partner_client.force_authenticate(self.partner_user)

    def test_partner_can_read_and_log_without_moving_owner_streak(self):
        resp = self.partner_client.get(f'/api/v1/countdowns/routines/{self.routine.id}/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(resp.data['data']['my_partner_status'], 'accepted')

        streak_before = self.routine.streak
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.partner_client.post(
                f'/api/v1/countdowns/routines/{self.routine.id}/checkin/',
                {'value': 6000, 'note': 'Did it with you in mind'}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED)
        self.assertEqual(resp.data['data']['check_in']['logged_by_username'], 'partnerx')
        self.routine.refresh_from_db()
        self.assertEqual(self.routine.streak, streak_before)

        resp = self.partner_client.get(f'/api/v1/countdowns/routines/{self.routine.id}/checkins/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(resp.data['pagination']['count'], 1)

    def test_stranger_cannot_read_private_routine(self):
        _, stranger = _make_user('stranger@example.com', 'strangerx')
        stranger_client = APIClient()
        stranger_client.force_authenticate(stranger.user)
        resp = stranger_client.get(f'/api/v1/countdowns/routines/{self.routine.id}/')
        self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN)

    def test_join_seeking_partner_routine(self):
        _, seeker = _make_user('seeker@example.com', 'seekerx')
        seeker_routine = Routine.objects.create(
            user=seeker, type='run', name='Seeking a running buddy',
            target=5, unit='km', days=[0, 2, 4], seeking_partner=True,
        )
        with patch('apps.notifications.tasks.create_notification.delay'):
            resp = self.partner_client.post(
                f'/api/v1/countdowns/routines/{seeker_routine.id}/join/', {}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED)
        self.assertTrue(RoutinePartner.objects.filter(
            routine=seeker_routine, partner=self.partner, status='accepted',
        ).exists())


class ReminderDispatchTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_user('remind@example.com', 'remindx')
        self.partner_user, self.partner = _make_user('remindp@example.com', 'remindpx')

    def test_reminder_fires_in_window(self):
        now = timezone.localtime()
        routine = Routine.objects.create(
            user=self.profile, type='walk', name='Evening walk',
            target=5000, unit='steps', days=[now.weekday()],
            time_of_day=(now - timedelta(minutes=3)).time(),
            reminder_minutes=[0], reminder_mode='ping',
        )
        with patch('apps.notifications.tasks.create_notification.delay') as mock_call:
            fired = dispatch_routine_reminders()
        self.assertEqual(fired, 1)
        mock_call.assert_called_once()
        self.assertEqual(mock_call.call_args.kwargs if mock_call.call_args.kwargs else mock_call.call_args[0][1], 'accountability_ping')
        routine.refresh_from_db()
        self.assertIsNotNone(routine.last_reminded_at)

    def test_missed_alert_notifies_partner_once(self):
        routine = Routine.objects.create(
            user=self.profile, type='walk', name='Morning walk',
            target=5000, unit='steps', days=[timezone.localdate().weekday()],
            time_of_day=(timezone.localtime() - timedelta(hours=2)).time(),
            tracking='manual',
        )
        partner_row = RoutinePartner.objects.create(
            routine=routine, partner=self.partner, status='accepted', notify_on_miss=True,
        )
        with patch('apps.notifications.tasks.create_notification.delay') as mock_call:
            alerted = dispatch_missed_routine_alerts()
            alerted_again = dispatch_missed_routine_alerts()
        self.assertEqual(alerted, 1)
        self.assertEqual(alerted_again, 0)
        self.assertEqual(mock_call.call_count, 1)
        partner_row.refresh_from_db()
        self.assertEqual(partner_row.last_notified_for, timezone.localdate())
