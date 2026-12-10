from datetime import date

from django.test import TestCase
from rest_framework.test import APIClient
from rest_framework_simplejwt.tokens import RefreshToken

from common.utils import hash_dob
from apps.accounts.models import User
from apps.profiles.models import Profile
from apps.gyms.models import Gym, GymCommunityLink
from apps.messaging.models import Conversation
from .models import Community


def _make_profile(username):
    user = User.objects.create_user(
        email=f'{username}@test.com', password='TestPass123!',
    )
    user.dob_hash = hash_dob(date(2000, 6, 15))
    user.email_verified = True
    user.save()
    return Profile.objects.create(
        user=user, username=username, display_name=username.title(),
    )


class CommunityGymLinkCreateTests(TestCase):
    def setUp(self):
        self.creator = _make_profile('commlinkcreator')
        self.gym = Gym.objects.create(
            name='Link Gym', handle='linkgym', category='fitness',
            access_type='public',
        )
        self.other_gym = Gym.objects.create(
            name='Other Link Gym', handle='otherlinkgym', category='fitness',
            access_type='public',
        )
        client = APIClient()
        refresh = RefreshToken.for_user(self.creator.user)
        client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
        self.client = client

    def test_create_with_gym_ids_creates_pending_links(self):
        res = self.client.post('/api/v1/communities/create/', {
            'name': 'Linked Runners',
            'description': 'Runs together',
            'gym_ids': [str(self.gym.id), str(self.other_gym.id)],
        }, format='json')
        self.assertEqual(res.status_code, 201, res.data)

        community = Community.objects.get(name='Linked Runners')
        conversation = Conversation.objects.get(id=community.id)
        links = GymCommunityLink.objects.filter(community=conversation)
        self.assertEqual(links.count(), 2)
        for link in links:
            self.assertEqual(link.status, 'pending')
            self.assertEqual(link.requested_by, self.creator)
        self.assertEqual(
            {str(link.gym_id) for link in links},
            {str(self.gym.id), str(self.other_gym.id)},
        )

    def test_create_without_gym_ids_creates_no_links(self):
        res = self.client.post('/api/v1/communities/create/', {
            'name': 'Solo Club',
        }, format='json')
        self.assertEqual(res.status_code, 201, res.data)
        self.assertFalse(GymCommunityLink.objects.exists())
