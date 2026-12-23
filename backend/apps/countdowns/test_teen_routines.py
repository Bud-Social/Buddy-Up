"""Teen accounts only discover routines reviewed as safe."""

from django.test import TestCase
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.countdowns.models import Routine
from apps.moderation.models import ContentSafetyLabel
from apps.profiles.models import Profile

URL = '/api/v1/countdowns/routines/public/'


def make_user(username, *, is_adult):
    user = User.objects.create_user(
        email=f'{username}@example.com', password='TestPass123!', is_adult=is_adult)
    Profile.objects.create(user=user, username=username, display_name=username.title())
    return user


class TeenRoutineDiscoveryTests(TestCase):
    def setUp(self):
        self.adult = make_user('routine-adult', is_adult=True)
        self.teen = make_user('routine-teen', is_adult=False)
        self.owner = make_user('routine-owner', is_adult=True)
        self.safe = Routine.objects.create(
            user=self.owner.profile, name='Safe Run', type='run', target=5, unit='km',
            days=[0, 2], visibility='public', is_active=True)
        self.restricted = Routine.objects.create(
            user=self.owner.profile, name='Restricted Run', type='cycle', target=5, unit='km',
            days=[1, 3], visibility='public', is_active=True)
        ContentSafetyLabel.objects.create(
            content_type='countdowns.routine', object_id=self.restricted.id,
            verdict='restricted', reason='not for teens',
        )
        self.client = APIClient()

    def names(self, user):
        self.client.force_authenticate(user=user)
        res = self.client.get(URL)
        self.assertEqual(res.status_code, 200, res.content)
        return {row['name'] for row in res.json()['data']}

    def test_a_teen_only_discovers_safe_routines(self):
        self.assertEqual(self.names(self.teen), {'Safe Run'})

    def test_an_adult_discovers_both(self):
        self.assertEqual(self.names(self.adult), {'Safe Run', 'Restricted Run'})
