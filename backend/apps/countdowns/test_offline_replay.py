"""Offline replay: a queued mutation re-sent after a lost response must apply once.

The mobile and web clients keep failed writes in a durable outbox and replay
them when the connection returns. Each create carries a client-generated
``client_id``; these tests pin that the server returns the row it already
wrote instead of duplicating it (and, for a check-in, that the streak moves
only once).
"""
from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.countdowns.models import DayLog, Routine, RoutineCheckIn, UserCountdown
from apps.profiles.models import Profile


class OfflineReplayTests(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(email='replay@example.com', password='TestPass123!')
        self.profile = Profile.objects.create(user=self.user, username='replay', display_name='Replay')
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def test_countdown_create_replays_by_client_id(self):
        payload = {
            'custom_reason': 'Coffee',
            'countdown_type': 'manual',
            'unit': 'days',
            'client_id': 'countdown-replay-1',
        }
        first = self.client.post('/api/v1/countdowns/', payload, format='json')
        second = self.client.post('/api/v1/countdowns/', payload, format='json')
        self.assertEqual(first.status_code, status.HTTP_201_CREATED)
        self.assertEqual(second.status_code, status.HTTP_200_OK)
        self.assertEqual(first.data['data']['id'], second.data['data']['id'])
        self.assertEqual(UserCountdown.objects.filter(user=self.profile).count(), 1)

    def test_routine_create_replays_by_client_id(self):
        payload = {'type': 'run', 'name': 'Run', 'client_id': 'routine-replay-1'}
        first = self.client.post('/api/v1/countdowns/routines/', payload, format='json')
        second = self.client.post('/api/v1/countdowns/routines/', payload, format='json')
        self.assertEqual(first.status_code, status.HTTP_201_CREATED)
        self.assertEqual(second.status_code, status.HTTP_200_OK)
        self.assertEqual(first.data['data']['id'], second.data['data']['id'])
        self.assertEqual(Routine.objects.filter(user=self.profile).count(), 1)

    def test_routine_checkin_replays_without_double_streak(self):
        routine = Routine.objects.create(user=self.profile, type='run', name='Run')
        url = f'/api/v1/countdowns/routines/{routine.id}/checkin/'
        first = self.client.post(url, {'client_id': 'checkin-replay-1', 'value': 5}, format='json')
        second = self.client.post(url, {'client_id': 'checkin-replay-1', 'value': 5}, format='json')
        self.assertEqual(first.status_code, status.HTTP_201_CREATED)
        self.assertEqual(second.status_code, status.HTTP_200_OK)
        routine.refresh_from_db()
        self.assertEqual(routine.streak, 1)
        self.assertEqual(RoutineCheckIn.objects.filter(routine=routine).count(), 1)

    def test_day_log_create_replays_by_client_id(self):
        payload = {
            'date': '2026-12-23',
            'mood': 'good',
            'text': 'offline entry',
            'client_id': 'daylog-replay-1',
        }
        first = self.client.post('/api/v1/countdowns/day-logs/', payload, format='json')
        second = self.client.post('/api/v1/countdowns/day-logs/', payload, format='json')
        self.assertEqual(first.status_code, status.HTTP_201_CREATED)
        self.assertEqual(second.status_code, status.HTTP_200_OK)
        self.assertEqual(first.data['data']['id'], second.data['data']['id'])
        self.assertEqual(DayLog.objects.filter(user=self.profile).count(), 1)


class RoutineHighlightReplayTests(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(email='hl@example.com', password='TestPass123!')
        self.profile = Profile.objects.create(user=self.user, username='hluser', display_name='HL')
        self.client = APIClient()
        self.client.force_authenticate(self.user)
        self.routine = Routine.objects.create(user=self.profile, type='run', name='Run')

    def _upload(self, client_id):
        from django.core.files.uploadedfile import SimpleUploadedFile

        image = SimpleUploadedFile('shot.jpg', b'\xff\xd8\xff\xe0fake-bytes', 'image/jpeg')
        return self.client.post(
            f'/api/v1/countdowns/routines/{self.routine.id}/highlights/',
            {'kind': 'photo', 'file': image, 'client_id': client_id},
            format='multipart',
        )

    def test_highlight_replays_by_client_id(self):
        from apps.countdowns.models import RoutineHighlight

        first = self._upload('highlight-replay-1')
        second = self._upload('highlight-replay-1')
        self.assertEqual(first.status_code, status.HTTP_201_CREATED)
        self.assertEqual(second.status_code, status.HTTP_200_OK)
        self.assertEqual(first.data['data']['id'], second.data['data']['id'])
        self.assertEqual(RoutineHighlight.objects.filter(routine=self.routine).count(), 1)

    def test_different_client_ids_are_different_highlights(self):
        from apps.countdowns.models import RoutineHighlight

        self.assertEqual(self._upload('highlight-a').status_code, status.HTTP_201_CREATED)
        self.assertEqual(self._upload('highlight-b').status_code, status.HTTP_201_CREATED)
        self.assertEqual(RoutineHighlight.objects.filter(routine=self.routine).count(), 2)
