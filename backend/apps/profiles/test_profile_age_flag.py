"""The profile payload carries the persisted adult flag for teen mode."""

from django.test import TestCase

from apps.accounts.models import User
from apps.profiles.models import Profile
from apps.profiles.serializers import ProfileSerializer


class ProfileAgeFlagTests(TestCase):
    def make(self, username, *, is_adult):
        user = User.objects.create_user(
            email=f'{username}@example.com', password='TestPass123!', is_adult=is_adult)
        return Profile.objects.create(
            user=user, username=username, display_name=username.title())

    def test_a_teen_profile_reports_not_adult(self):
        data = ProfileSerializer(self.make('flag-teen', is_adult=False)).data
        self.assertIs(data['is_adult'], False)

    def test_an_adult_profile_reports_adult(self):
        data = ProfileSerializer(self.make('flag-adult', is_adult=True)).data
        self.assertIs(data['is_adult'], True)
