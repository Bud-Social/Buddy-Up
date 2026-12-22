"""Teen viewers get a narrower content pipeline than adults."""

from django.contrib.auth.models import AnonymousUser
from django.test import TestCase
from rest_framework.test import APIRequestFactory

from apps.accounts.models import User
from apps.gyms.models import Gym
from apps.moderation.models import ContentSafetyLabel
from apps.moderation.teen_safety import gate_for_teen, is_teen
from apps.profiles.models import Profile


def make_user(username, *, is_adult):
    user = User.objects.create_user(
        email=f'{username}@example.com', password='TestPass123!', is_adult=is_adult)
    Profile.objects.create(user=user, username=username, display_name=username.title())
    return user


def request_for(user):
    request = APIRequestFactory().get('/gyms/')
    request.user = user
    return request


class TeenSafetyGateTests(TestCase):
    def setUp(self):
        self.adult = make_user('teen-adult', is_adult=True)
        self.teen = make_user('teen-minor', is_adult=False)
        self.safe = Gym.objects.create(
            name='Safe Gym', handle='safe-gym', category='fitness', access_type='public')
        self.restricted = Gym.objects.create(
            name='Restricted Gym', handle='restricted-gym', category='fitness',
            access_type='public')
        ContentSafetyLabel.objects.create(
            content_type='gyms.gym', object_id=self.restricted.id,
            verdict='restricted', reason='mature class floor',
        )
        self.qs = Gym.objects.all()

    def handles(self, request, content_type='gyms.gym'):
        return set(
            gate_for_teen(request, self.qs, content_type)
            .values_list('handle', flat=True)
        )

    def test_a_teen_does_not_receive_restricted_content(self):
        self.assertEqual(self.handles(request_for(self.teen)), {'safe-gym'})

    def test_an_adult_is_unaffected(self):
        self.assertEqual(self.handles(request_for(self.adult)),
                         {'safe-gym', 'restricted-gym'})

    def test_a_safe_label_keeps_content(self):
        ContentSafetyLabel.objects.filter(object_id=self.restricted.id).update(verdict='safe')
        self.assertEqual(self.handles(request_for(self.teen)),
                         {'safe-gym', 'restricted-gym'})

    def test_labels_do_not_leak_across_content_types(self):
        ContentSafetyLabel.objects.create(
            content_type='marketplace.product', object_id=self.safe.id,
            verdict='restricted',
        )
        self.assertEqual(self.handles(request_for(self.teen)), {'safe-gym'})

    def test_anonymous_is_not_treated_as_a_teen(self):
        self.assertFalse(is_teen(AnonymousUser()))
        self.assertEqual(len(self.handles(request_for(AnonymousUser()))), 2)

    def test_is_teen(self):
        self.assertTrue(is_teen(self.teen))
        self.assertFalse(is_teen(self.adult))
