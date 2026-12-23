"""Teen recommendations never surface arbitrary adults as buddies."""

from django.test import TestCase

from apps.accounts.models import User
from apps.profiles.models import Profile
from apps.profiles.views import ProfileRecommendationsView


def make_profile(username, *, is_adult, role='user'):
    user = User.objects.create_user(
        email=f'{username}@example.com', password='TestPass123!', is_adult=is_adult)
    return Profile.objects.create(
        user=user, username=username, display_name=username.title(), role=role)


class TeenRecommendationRulesTests(TestCase):
    def setUp(self):
        self.teen = make_profile('rec-teen', is_adult=False)
        self.peer = make_profile('rec-peer', is_adult=False)
        self.coach = make_profile('rec-coach', is_adult=True, role='trainer')
        self.stranger = make_profile('rec-stranger', is_adult=True)

    def usernames(self, viewer):
        qs = ProfileRecommendationsView()._base_qs(viewer)
        return set(qs.values_list('username', flat=True))

    def test_a_teen_gets_peers_and_professionals_but_not_strangers(self):
        names = self.usernames(self.teen)
        self.assertIn('rec-peer', names)
        self.assertIn('rec-coach', names)
        self.assertNotIn('rec-stranger', names)
        self.assertNotIn('rec-teen', names, 'never yourself')

    def test_an_adult_still_gets_everyone(self):
        viewer = make_profile('rec-adult-viewer', is_adult=True)
        names = self.usernames(viewer)
        self.assertIn('rec-stranger', names)
        self.assertIn('rec-coach', names)
        self.assertIn('rec-teen', names)
