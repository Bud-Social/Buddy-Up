"""Schedule tab contract: the Flutter app calls routine-posts, and the
legacy schedule-posts URLs older builds used keep working as aliases."""
from django.test import TestCase
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.gyms.models import Gym, GymMembership, GymRoutinePost
from apps.profiles.models import Profile


def _make(username):
    user = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username.title())
    return user, profile


class SchedulePostsContractTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make('schedulemember')
        self.gym = Gym.objects.create(
            name='Schedule Gym', handle='schedule-gym', category='fitness',
            location_country='KE',
        )
        GymMembership.objects.create(gym=self.gym, member=self.profile, role='member')
        self.post = GymRoutinePost.objects.create(
            gym=self.gym, author=self.profile, title='Morning yoga',
            activity_type='yoga',
        )
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def test_routine_posts_url_used_by_current_app(self):
        resp = self.client.get('/api/v1/gyms/schedule-gym/routine-posts/')
        self.assertEqual(resp.status_code, 200, resp.data)
        titles = [row['title'] for row in resp.data['data']]
        self.assertIn('Morning yoga', titles)

    def test_legacy_schedule_posts_alias_still_serves(self):
        resp = self.client.get('/api/v1/gyms/schedule-gym/schedule-posts/')
        self.assertEqual(resp.status_code, 200, resp.data)
        titles = [row['title'] for row in resp.data['data']]
        self.assertIn('Morning yoga', titles)

    def test_enroll_via_current_url(self):
        resp = self.client.post(
            f'/api/v1/gyms/schedule-gym/routine-posts/{self.post.id}/enroll/',
            format='json',
        )
        self.assertEqual(resp.status_code, 201, resp.data)

    def test_enroll_via_legacy_alias_url(self):
        resp = self.client.post(
            f'/api/v1/gyms/schedule-gym/schedule-posts/{self.post.id}/enroll/',
            format='json',
        )
        self.assertEqual(resp.status_code, 201, resp.data)
