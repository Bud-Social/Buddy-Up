"""Automatic-advance cadence sync, duplicate-reason protection, and
routine reorder persistence."""

from datetime import timedelta

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.countdowns.models import CountdownTemplate, Routine, UserCountdown
from apps.countdowns.services import advance_matching_countdowns
from apps.profiles.models import Profile


def _make(email, username):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username)
    return user, profile


class AutomaticCadenceTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make('cadence@example.com', 'cadenceuser')
        self.countdown = UserCountdown.objects.create(
            user=self.profile, custom_reason='Walking days',
            countdown_type='automatic', unit='days',
            auto_advance_signal='activity_walk',
        )

    def test_second_signal_same_day_is_gated(self):
        advanced = advance_matching_countdowns(self.profile, 'activity_walk')
        self.assertEqual(advanced, [str(self.countdown.id)])
        self.countdown.refresh_from_db()
        self.assertEqual(self.countdown.current_count, 1)

        again = advance_matching_countdowns(self.profile, 'activity_walk')
        self.assertEqual(again, [])
        self.countdown.refresh_from_db()
        self.assertEqual(self.countdown.current_count, 1)

    def test_signal_after_interval_advances_again(self):
        advance_matching_countdowns(self.profile, 'activity_walk')
        self.countdown.refresh_from_db()
        UserCountdown.objects.filter(pk=self.countdown.pk).update(
            last_auto_advance_at=timezone.now() - timedelta(days=1, minutes=1),
        )
        self.countdown.refresh_from_db()
        advanced = advance_matching_countdowns(self.profile, 'activity_walk')
        self.assertEqual(advanced, [str(self.countdown.id)])
        self.countdown.refresh_from_db()
        self.assertEqual(self.countdown.current_count, 2)


class DuplicateCountdownTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make('dup@example.com', 'dupuser')
        self.template, _ = CountdownTemplate.objects.update_or_create(
            code='sobriety', defaults={'title': 'Sobriety', 'unit': 'days'},
        )
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def _create(self, payload):
        return self.client.post('/api/v1/countdowns/', payload, format='json')

    def test_duplicate_template_rejected_friendly(self):
        first = self._create({
            'template': str(self.template.id), 'countdown_type': 'manual', 'unit': 'days',
        })
        self.assertEqual(first.status_code, status.HTTP_201_CREATED, first.content)
        second = self._create({
            'template': str(self.template.id), 'countdown_type': 'manual', 'unit': 'days',
        })
        self.assertEqual(second.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('template', second.data['errors'])

    def test_duplicate_custom_reason_normalized_rejected(self):
        first = self._create({
            'custom_reason': 'No Coffee', 'countdown_type': 'manual', 'unit': 'days',
        })
        self.assertEqual(first.status_code, status.HTTP_201_CREATED, first.content)
        second = self._create({
            'custom_reason': '  no coffee ', 'countdown_type': 'manual', 'unit': 'days',
        })
        self.assertEqual(second.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('custom_reason', second.data['errors'])


class RoutineReorderPersistenceTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make('reorder@example.com', 'reorderuser')
        self.client = APIClient()
        self.client.force_authenticate(self.user)
        self.a = Routine.objects.create(
            user=self.profile, type='walk', name='Walk', sort_order=0,
        )
        self.b = Routine.objects.create(
            user=self.profile, type='run', name='Run', sort_order=1,
        )
        self.c = Routine.objects.create(
            user=self.profile, type='cycle', name='Cycle', sort_order=2,
        )

    def test_reorder_persists_across_refetch(self):
        resp = self.client.post('/api/v1/countdowns/routines/reorder/', {
            'ordered_ids': [str(self.c.id), str(self.a.id), str(self.b.id)],
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.content)
        ids = [row['id'] for row in resp.data['data']]
        self.assertEqual(ids, [str(self.c.id), str(self.a.id), str(self.b.id)])

        again = self.client.get('/api/v1/countdowns/routines/')
        self.assertEqual(again.status_code, status.HTTP_200_OK)
        ordered = [
            row['id'] for row in again.data['data']
            if row['id'] in {str(self.a.id), str(self.b.id), str(self.c.id)}
        ]
        self.assertEqual(ordered, [str(self.c.id), str(self.a.id), str(self.b.id)])
