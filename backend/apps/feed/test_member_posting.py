from datetime import date

from django.test import TestCase
from rest_framework.test import APIClient
from rest_framework_simplejwt.tokens import RefreshToken

from common.utils import hash_dob
from apps.accounts.models import User
from apps.profiles.models import Profile
from apps.gyms.models import Gym, GymMembership
from apps.feed.models import Post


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


def _client_for(profile):
    client = APIClient()
    refresh = RefreshToken.for_user(profile.user)
    client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
    return client


class GymMemberPostingTests(TestCase):
    """Feed create with `gym` set: staff always; active members only when
    the gym allows member posts; outsiders never."""

    def setUp(self):
        self.owner = _make_profile('feedowner')
        self.member = _make_profile('feedmember')
        self.outsider = _make_profile('feedoutsider')
        self.inactive = _make_profile('feedinactive')
        self.gym = Gym.objects.create(
            name='Feed Gym', handle='feedgym', category='fitness',
            access_type='public', allow_member_posts=True,
        )
        GymMembership.objects.create(gym=self.gym, member=self.owner, role='owner')
        GymMembership.objects.create(gym=self.gym, member=self.member, role='member')
        GymMembership.objects.create(
            gym=self.gym, member=self.inactive, role='member',
            subscription_active=False,
        )

    def _post_as_gym(self, profile, body='Hello gym'):
        return _client_for(profile).post('/api/v1/feed/create/', {
            'post_type': 'text', 'body': body, 'gym': str(self.gym.id),
        }, format='json')

    def test_active_member_can_post_when_allowed(self):
        res = self._post_as_gym(self.member)
        self.assertEqual(res.status_code, 201, res.data)
        self.assertTrue(Post.objects.filter(gym=self.gym, author=self.member).exists())

    def test_active_member_blocked_when_member_posts_off(self):
        self.gym.allow_member_posts = False
        self.gym.save(update_fields=['allow_member_posts'])
        res = self._post_as_gym(self.member)
        self.assertEqual(res.status_code, 403, res.data)
        self.assertEqual(res.data['message'], 'This gym does not allow member posts.')

    def test_staff_can_post_even_when_member_posts_off(self):
        self.gym.allow_member_posts = False
        self.gym.save(update_fields=['allow_member_posts'])
        res = self._post_as_gym(self.owner)
        self.assertEqual(res.status_code, 201, res.data)

    def test_outsider_blocked_when_allowed(self):
        res = self._post_as_gym(self.outsider)
        self.assertEqual(res.status_code, 403, res.data)
        self.assertEqual(res.data['message'], 'This gym does not allow member posts.')

    def test_outsider_blocked_when_member_posts_off(self):
        self.gym.allow_member_posts = False
        self.gym.save(update_fields=['allow_member_posts'])
        res = self._post_as_gym(self.outsider)
        self.assertEqual(res.status_code, 403, res.data)
        self.assertEqual(res.data['message'], 'This gym does not allow member posts.')

    def test_inactive_member_blocked(self):
        res = self._post_as_gym(self.inactive)
        self.assertEqual(res.status_code, 403, res.data)
        self.assertEqual(res.data['message'], 'This gym does not allow member posts.')

    def test_gym_tag_tagging_unchanged_for_outsider(self):
        # Tagging (gym_tag) is not posting-as-gym: an outsider may still
        # tag a gym on their own personal post.
        res = _client_for(self.outsider).post('/api/v1/feed/create/', {
            'post_type': 'text', 'body': 'Tagged you',
            'gym_tag': str(self.gym.id),
        }, format='json')
        self.assertEqual(res.status_code, 201, res.data)
