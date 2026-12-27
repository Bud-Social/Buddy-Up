"""Comment thread tests: the Flutter client posts the payload below and then
calls `GET /feed/{id}/comments/{comment_id}/replies/` — a route that used to
be missing, so threads never loaded on any client."""
from django.test import TestCase

from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.feed.models import Post


def _client_for(user):
    client = APIClient()
    from rest_framework_simplejwt.tokens import RefreshToken
    refresh = RefreshToken.for_user(user)
    client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
    return client


def _make_user(username):
    user = User.objects.create_user(
        email=f'{username}@example.com', password='TestPass123!',
        dob_hash='x' * 64, is_adult=True,
    )
    from apps.profiles.models import Profile
    Profile.objects.create(user=user, username=username, display_name=username.title())
    return user


class CommentThreadTests(TestCase):
    def setUp(self):
        self.user = _make_user('commenter')
        self.post = Post.objects.create(
            author=self.user.profile, post_type='text', body='hello world',
        )
        self.client = _client_for(self.user)
        self.url = f'/api/v1/feed/{self.post.id}/comments/'

    def _post_comment(self, payload):
        return self.client.post(self.url, payload, format='json')

    def test_flutter_payload_creates_comment_with_int_id(self):
        payload = {
            'body': 'nice post',
            'media_type': 'text',
            'media_url': None,
            'sticker_pack': None,
            'parent_id': None,
            'is_anonymous': False,
        }
        res = self._post_comment(payload)
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        data = res.data['data']
        # The Flutter model types the id as String; the API sends an int.
        # This mismatch used to throw in the client parser.
        self.assertIsInstance(data['id'], int)
        self.assertEqual(data['body'], 'nice post')

    def test_reply_attaches_to_root_and_replies_route_returns_it(self):
        root = self._post_comment({'body': 'root comment'}).data['data']
        reply = self._post_comment({
            'body': 'a reply',
            'media_type': 'text',
            'media_url': None,
            'sticker_pack': None,
            'parent_id': str(root['id']),
            'is_anonymous': False,
        })
        self.assertEqual(reply.status_code, status.HTTP_201_CREATED, reply.content)

        res = self.client.get(f'/api/v1/feed/{self.post.id}/comments/{root["id"]}/replies/')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.content)
        rows = res.data['data']
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]['id'], reply.data['data']['id'])
        # parent_id is the FK id (int) on the wire; the Flutter model
        # coerces it to a String.
        self.assertEqual(rows[0]['parent_id'], root['id'])

    def test_replies_route_404_for_missing_comment(self):
        res = self.client.get(f'/api/v1/feed/{self.post.id}/comments/999/replies/')
        self.assertEqual(res.status_code, status.HTTP_404_NOT_FOUND)

    def test_top_level_list_still_works(self):
        res = self.client.get(self.url)
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.content)
        self.assertEqual(len(res.data['data']), 0)
