"""Lives comms regressions: StartLive 409 payload, host rejoin
idempotency, and EndLive save_replay true/false paths."""
from unittest import mock

from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.profiles.models import Profile

from .models import BuddyLive, LiveAttendee


def _make(username):
    user = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username.title())
    client = APIClient()
    client.force_authenticate(user)
    return user, profile, client


class StartLiveConflictPayloadTests(TestCase):
    def setUp(self):
        self.host_user, self.host, self.client = _make('live-host409')
        self.existing = BuddyLive.objects.create(
            host=self.host, title='Morning Sweat', live_type='open_sweat',
            category='strength', status='live',
        )

    def test_start_live_409_carries_existing_live_summary(self):
        resp = self.client.post(
            '/api/v1/lives/start/',
            {'title': 'Second', 'live_type': 'open_sweat', 'category': 'strength'},
            format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_409_CONFLICT, resp.data)
        live = resp.data['data']['live']
        self.assertEqual(live['id'], str(self.existing.id))
        self.assertEqual(live['title'], 'Morning Sweat')
        self.assertEqual(live['status'], 'live')
        # No second live was created.
        self.assertEqual(BuddyLive.objects.filter(host=self.host).count(), 1)


class HostRejoinTests(TestCase):
    def setUp(self):
        self.host_user, self.host, self.client = _make('live-rejoin-host')
        # Private + paid on purpose: the host must still be admitted and
        # rejoins must never charge or dup-row, regardless of fee/access.
        self.live = BuddyLive.objects.create(
            host=self.host, title='Rejoinable', live_type='open_sweat',
            category='strength', status='live', access='private',
            artifact_fee={'dumbbell': 5},
        )

    def test_host_rejoin_twice_is_idempotent_and_returns_credentials(self):
        url = f'/api/v1/lives/{self.live.id}/join/'
        r1 = self.client.post(url)
        self.assertEqual(r1.status_code, status.HTTP_200_OK, r1.data)
        self.assertEqual(r1.data['data']['credentials']['livekit']['room'], str(self.live.id))
        self.assertTrue(r1.data['data']['credentials']['livekit']['can_publish'])

        r2 = self.client.post(url)
        self.assertEqual(r2.status_code, status.HTTP_200_OK, r2.data)
        self.assertEqual(r2.data['data']['credentials']['livekit']['room'], str(self.live.id))

        attendees = LiveAttendee.objects.filter(live=self.live, user=self.host)
        self.assertEqual(attendees.count(), 1)
        self.assertEqual(attendees.get().role, 'host')
        self.assertIsNone(attendees.get().left_at)


class EndLiveSaveReplayTests(TestCase):
    def setUp(self):
        self.host_user, self.host, self.client = _make('live-end-host')

    def _live(self, title):
        return BuddyLive.objects.create(
            host=self.host, title=title, live_type='open_sweat',
            category='strength', status='live',
        )

    def test_end_with_save_replay_true_persists_true(self):
        live = self._live('Keep replay')
        with mock.patch('apps.lives.tasks.process_live_replay') as task:
            resp = self.client.post(
                f'/api/v1/lives/{live.id}/end/', {'save_replay': True}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        live.refresh_from_db()
        self.assertEqual(live.status, 'ended')
        self.assertTrue(live.replay_saved)
        task.delay.assert_called_once_with(str(live.id))

    def test_end_with_save_replay_false_persists_false(self):
        live = self._live('Drop replay')
        with mock.patch('apps.lives.tasks.process_live_replay') as task:
            resp = self.client.post(
                f'/api/v1/lives/{live.id}/end/', {'save_replay': False}, format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        live.refresh_from_db()
        self.assertEqual(live.status, 'ended')
        self.assertFalse(live.replay_saved)
        task.delay.assert_called_once_with(str(live.id))
