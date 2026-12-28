"""Profile post-wall pagination and the reposts endpoint."""

from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.feed.models import Post, PostRepost
from apps.gyms.models import Gym
from apps.profiles.models import BuddyRelationship, Profile


def _make_user(email, username, privacy='public'):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(
        user=user, username=username, display_name=username, privacy_level=privacy,
    )
    return user, profile


def _client_for(user):
    if user is None:
        return APIClient()
    client = APIClient()
    client.force_authenticate(user)
    return client


class ProfilePostsPaginationTests(TestCase):
    def setUp(self):
        self.author_user, self.author = _make_user('wall@example.com', 'wallposter')
        self.posts = [
            Post.objects.create(
                author=self.author, post_type='text', body=f'Post {n}',
                visibility='public',
            )
            for n in range(3)
        ]

    def test_pagination_slices_and_reports_totals(self):
        client = APIClient()
        resp = client.get(f'/api/v1/profiles/{self.author.username}/posts/?page=1&limit=2')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(len(resp.data['data']), 2)
        pagination = resp.data['pagination']
        self.assertEqual(pagination['count'], 3)
        self.assertEqual(pagination['page'], 1)
        self.assertEqual(pagination['page_size'], 2)
        self.assertTrue(pagination['has_next'])
        self.assertFalse(pagination['has_previous'])

        resp = client.get(f'/api/v1/profiles/{self.author.username}/posts/?page=2&limit=2')
        self.assertEqual(len(resp.data['data']), 1)
        pagination = resp.data['pagination']
        self.assertEqual(pagination['count'], 3)
        self.assertFalse(pagination['has_next'])
        self.assertTrue(pagination['has_previous'])

        # Pages do not overlap.
        page1_ids = {
            row['id'] for row in client.get(
                f'/api/v1/profiles/{self.author.username}/posts/?page=1&limit=2',
            ).data['data']
        }
        page2_ids = {
            row['id'] for row in client.get(
                f'/api/v1/profiles/{self.author.username}/posts/?page=2&limit=2',
            ).data['data']
        }
        self.assertFalse(page1_ids & page2_ids)

    def test_limit_is_clamped_to_100(self):
        resp = APIClient().get(
            f'/api/v1/profiles/{self.author.username}/posts/?limit=500',
        )
        self.assertEqual(resp.data['pagination']['page_size'], 100)
        self.assertEqual(resp.data['pagination']['count'], 3)

    def test_default_pagination(self):
        resp = APIClient().get(f'/api/v1/profiles/{self.author.username}/posts/')
        self.assertEqual(resp.data['pagination']['page'], 1)
        self.assertEqual(resp.data['pagination']['page_size'], 20)
        self.assertEqual(len(resp.data['data']), 3)


class ProfileRepostsTests(TestCase):
    def setUp(self):
        self.original_user, self.original_author = _make_user(
            'original@example.com', 'originalposter',
        )
        self.reposter_user, self.reposter = _make_user('reposter@example.com', 'reposterx')
        self.other_user, self.other = _make_user('otherreposter@example.com', 'otherrep')
        self.posts = [
            Post.objects.create(
                author=self.original_author, post_type='text', body=f'Original {n}',
                visibility='public',
            )
            for n in range(3)
        ]
        self.reposts = [
            PostRepost.objects.create(profile=self.reposter, post=post)
            for post in self.posts
        ]

    def test_reposts_returns_only_owners_rows_newest_first(self):
        # Another user's repost of the same posts must not leak into the wall.
        PostRepost.objects.create(profile=self.other, post=self.posts[0])
        # A soft-deleted repost and a repost of a deleted post are excluded.
        deleted_repost_post = Post.objects.create(
            author=self.original_author, post_type='text', body='Gone',
            visibility='public', is_deleted=True,
        )
        PostRepost.objects.create(profile=self.reposter, post=deleted_repost_post)
        soft_deleted_post = Post.objects.create(
            author=self.original_author, post_type='text', body='Soft deleted repost',
            visibility='public',
        )
        soft_deleted = PostRepost.objects.create(
            profile=self.reposter, post=soft_deleted_post, is_deleted=True,
        )
        self.assertTrue(soft_deleted)

        resp = APIClient().get(f'/api/v1/profiles/{self.reposter.username}/reposts/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        rows = resp.data['data']
        self.assertEqual(len(rows), 3)
        self.assertEqual(resp.data['pagination']['count'], 3)
        # Newest repost first.
        self.assertEqual(rows[0]['id'], str(self.posts[-1].id))

    def test_repost_rows_carry_reposted_by_at_and_gym(self):
        resp = APIClient().get(f'/api/v1/profiles/{self.reposter.username}/reposts/')
        row = resp.data['data'][0]
        self.assertEqual(row['reposted_by']['username'], self.reposter.username)
        self.assertEqual(row['reposted_by']['display_name'], self.reposter.display_name)
        self.assertEqual(row['reposted_by']['user_id'], str(self.reposter.user_id))
        self.assertIn('avatar_url', row['reposted_by'])
        # A relative '/media/…' path renders against the client origin and 404s
        # (the feed avatar then falls back to a placeholder), so every reposter
        # payload must hand the client a fully-qualified URL.
        avatar = row['reposted_by']['avatar_url']
        if avatar:
            self.assertTrue(
                avatar.startswith('http'),
                f'reposter avatar_url must be absolute, got {avatar!r}',
            )
        self.assertIsNotNone(row['reposted_at'])
        self.assertIsNone(row['gym'])

        gym = Gym.objects.create(name='Repost Gym', handle='repostgym', category='fitness')
        gym_post = Post.objects.create(
            author=self.original_author, post_type='text', body='Gym reposted',
            visibility='public',
        )
        PostRepost.objects.create(profile=self.reposter, post=gym_post, gym=gym)
        resp = APIClient().get(f'/api/v1/profiles/{self.reposter.username}/reposts/')
        self.assertEqual(resp.data['data'][0]['gym'], {'id': str(gym.id), 'name': gym.name})

    def test_reposts_pagination(self):
        resp = APIClient().get(
            f'/api/v1/profiles/{self.reposter.username}/reposts/?page=2&limit=2',
        )
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(len(resp.data['data']), 1)
        pagination = resp.data['pagination']
        self.assertEqual(pagination['count'], 3)
        self.assertEqual(pagination['page'], 2)
        self.assertEqual(pagination['page_size'], 2)
        self.assertFalse(pagination['has_next'])
        self.assertTrue(pagination['has_previous'])

    def test_reposts_respect_post_audience_for_authenticated_viewer(self):
        buddies_post = Post.objects.create(
            author=self.original_author, post_type='text', body='Buddies only',
            visibility='buddies',
        )
        PostRepost.objects.create(profile=self.reposter, post=buddies_post)
        private_post = Post.objects.create(
            author=self.original_author, post_type='text', body='Author only',
            visibility='private',
        )
        PostRepost.objects.create(profile=self.reposter, post=private_post)

        # Anonymous viewers only see public posts.
        resp = APIClient().get(f'/api/v1/profiles/{self.reposter.username}/reposts/')
        self.assertEqual(resp.data['pagination']['count'], 3)

        # A confirmed buddy of the original author sees the buddies post,
        # but never a private-visibility post.
        BuddyRelationship.objects.create(
            from_user=self.reposter, to_user=self.original_author, status='confirmed',
        )
        resp = _client_for(self.reposter_user).get(
            f'/api/v1/profiles/{self.reposter.username}/reposts/',
        )
        bodies = {row.get('body') for row in resp.data['data']}
        self.assertIn('Buddies only', bodies)
        self.assertNotIn('Author only', bodies)

    def test_private_reposter_wall_is_hidden_from_non_buddies(self):
        self.reposter.privacy_level = 'private'
        self.reposter.save(update_fields=['privacy_level'])

        stranger_user, _stranger = _make_user('peeper@example.com', 'peeperx')
        resp = _client_for(stranger_user).get(
            f'/api/v1/profiles/{self.reposter.username}/reposts/',
        )
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(resp.data['data'], [])
        self.assertEqual(resp.data['message'], 'This profile is private.')
        self.assertEqual(resp.data['pagination']['count'], 0)

        # Anonymous viewers get the same locked wall.
        resp = APIClient().get(f'/api/v1/profiles/{self.reposter.username}/reposts/')
        self.assertEqual(resp.data['data'], [])
        self.assertEqual(resp.data['message'], 'This profile is private.')

        # A confirmed buddy does see the reposts.
        BuddyRelationship.objects.create(
            from_user=self.other, to_user=self.reposter, status='confirmed',
        )
        resp = _client_for(self.other_user).get(
            f'/api/v1/profiles/{self.reposter.username}/reposts/',
        )
        self.assertEqual(resp.data['pagination']['count'], 3)

        # And the owner always does.
        resp = _client_for(self.reposter_user).get(
            f'/api/v1/profiles/{self.reposter.username}/reposts/',
        )
        self.assertEqual(resp.data['pagination']['count'], 3)
