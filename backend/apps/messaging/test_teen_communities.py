"""Teen accounts only discover communities that were reviewed as safe."""

from django.test import TestCase
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.messaging.models import Conversation
from apps.moderation.models import ContentSafetyLabel
from apps.profiles.models import Profile

URL = '/api/v1/messaging/communities/'


def make_user(username, *, is_adult):
    user = User.objects.create_user(
        email=f'{username}@example.com', password='TestPass123!', is_adult=is_adult)
    Profile.objects.create(user=user, username=username, display_name=username.title())
    return user


class TeenCommunityDiscoveryTests(TestCase):
    def setUp(self):
        self.adult = make_user('comm-adult', is_adult=True)
        self.teen = make_user('comm-teen', is_adult=False)
        self.safe = Conversation.objects.create(
            is_group=True, is_community=True, is_public=True,
            group_name='Safe Crew', origin='community')
        self.restricted = Conversation.objects.create(
            is_group=True, is_community=True, is_public=True,
            group_name='Restricted Crew', origin='community')
        ContentSafetyLabel.objects.create(
            content_type='messaging.conversation', object_id=self.restricted.id,
            verdict='restricted', reason='adult themes',
        )
        self.client = APIClient()

    def discovered(self, user):
        self.client.force_authenticate(user=user)
        res = self.client.get(URL)
        self.assertEqual(res.status_code, 200, res.content)
        return {str(row['id']) for row in res.json()['data']['discover']}

    def test_a_teen_only_discovers_safe_communities(self):
        self.assertEqual(self.discovered(self.teen), {str(self.safe.id)})

    def test_an_adult_discovers_both(self):
        self.assertEqual(
            self.discovered(self.adult),
            {str(self.safe.id), str(self.restricted.id)},
        )
