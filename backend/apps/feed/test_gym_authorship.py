"""Gym-acted content keeps its human author.

Regression tests for the "posts on a gym show the gym as composer" bug:
``author_data`` substituted the gym whenever ``gym`` was set, erasing the
member everywhere (posts, comments, repost ribbons, saved lists that
serialize through PostSerializer). Shares and gym action logs were
audited clean — the human was always the sharer/actor there.
"""
from django.test import TestCase
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.feed.models import Comment, Post, PostRepost
from apps.gyms.models import Gym, GymMembership
from apps.profiles.models import Profile


def _make(username):
    user = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username.title())
    return user, profile


class GymAuthorshipTests(TestCase):
    def setUp(self):
        self.owner_user, self.owner = _make('gymowner')
        self.member_user, self.member = _make('member1')
        self.gym = Gym.objects.create(
            name='Karura Gym', handle='karura-gym', category='fitness',
            location_country='KE',
        )
        GymMembership.objects.create(gym=self.gym, member=self.owner, role='owner')
        GymMembership.objects.create(gym=self.gym, member=self.member, role='member')
        self.client = APIClient()
        self.client.force_authenticate(self.member_user)

    def _post(self, **kw):
        return Post.objects.create(
            author=self.member, post_type='photo', body='done',
            visibility='public', moderation_status='clean',
            media_urls=['https://example.com/a.jpg'], **kw,
        )

    def test_member_post_on_gym_keeps_member_author(self):
        post = self._post(gym=self.gym)
        resp = self.client.get(f'/api/v1/feed/{post.id}/')
        self.assertEqual(resp.status_code, 200, resp.data)
        author = resp.data['data']['author_data']
        self.assertEqual(author['username'], 'member1')
        self.assertEqual(author['display_name'], 'Member1')
        self.assertFalse(author.get('is_gym', True) if 'is_gym' in author else True)
        ctx = author.get('gym_context') or {}
        self.assertEqual(ctx.get('name'), 'Karura Gym')
        self.assertEqual(ctx.get('handle'), 'karura-gym')

    def test_gym_acted_comment_keeps_member_author(self):
        post = self._post()
        comment = Comment.objects.create(
            post=post, author=self.member, body='great session', gym=self.gym,
        )
        resp = self.client.get(f'/api/v1/feed/{post.id}/')
        self.assertEqual(resp.status_code, 200, resp.data)
        comments = resp.data['data'].get('comments') or []
        # Detail payload may not inline comments; fall back to the comments
        # endpoint shape if it does not.
        if not comments:
            resp = self.client.get(f'/api/v1/feed/{post.id}/comments/')
            comments = (resp.data or {}).get('data') or []
        row = next((c for c in comments if str(c.get('id')) == str(comment.id)), None)
        self.assertIsNotNone(row, comments)
        self.assertEqual(row['author_data']['username'], 'member1')
        self.assertEqual(
            (row['author_data'].get('gym_context') or {}).get('name'), 'Karura Gym',
        )

    def test_gym_acted_repost_names_member_with_gym_context(self):
        post = self._post()
        PostRepost.objects.create(profile=self.member, post=post, gym=self.gym)
        # View as the owner: the serializer excludes the viewer's own
        # repost (drawn separately), so the member must be a third party.
        self.client.force_authenticate(self.owner_user)
        resp = self.client.get(f'/api/v1/feed/{post.id}/')
        self.assertEqual(resp.status_code, 200, resp.data)
        reposters = resp.data['data'].get('reposters') or []
        row = next((r for r in reposters if r.get('username') == 'member1'), None)
        self.assertIsNotNone(row, reposters)
        self.assertFalse(row.get('is_gym', True))
        self.assertEqual((row.get('gym_context') or {}).get('name'), 'Karura Gym')
        # The gym must not appear as a pseudo-user reposter.
        self.assertFalse(any(r.get('username') == 'karura-gym' for r in reposters))

    def test_owner_post_as_gym_still_names_owner(self):
        post = Post.objects.create(
            author=self.owner, post_type='photo', body='announcement',
            visibility='public', moderation_status='clean', gym=self.gym,
            media_urls=['https://example.com/b.jpg'],
        )
        resp = self.client.get(f'/api/v1/feed/{post.id}/')
        author = resp.data['data']['author_data']
        self.assertEqual(author['username'], 'gymowner')
        self.assertEqual((author.get('gym_context') or {}).get('name'), 'Karura Gym')
