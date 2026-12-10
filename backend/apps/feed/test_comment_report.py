"""POST /feed/posts/<id>/comments/<id>/report/ — comment moderation reports."""
from django.test import TestCase
from rest_framework.test import APIClient
from rest_framework_simplejwt.tokens import RefreshToken

from apps.accounts.models import User
from apps.feed.models import Comment, Post
from apps.moderation.models import ModerationReport
from apps.profiles.models import Profile


def _client_for(user):
    client = APIClient()
    refresh = RefreshToken.for_user(user)
    client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
    return client


def _make_user(username):
    user = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
    Profile.objects.create(user=user, username=username, display_name=username.title())
    return user


class CommentReportTests(TestCase):
    def setUp(self):
        self.author = _make_user('report-author')
        self.reporter = _make_user('report-reporter')
        self.post = Post.objects.create(
            author=self.author.profile, post_type='text', body='A post',
            visibility='public',
        )
        self.comment = Comment.objects.create(
            post=self.post, author=self.author.profile, body='dubious comment',
        )
        # Web-shaped URL (frontend reportFeedComment posts to /feed/posts/...).
        self.url = f'/api/v1/feed/posts/{self.post.id}/comments/{self.comment.id}/report/'
        self.client = _client_for(self.reporter)

    def test_report_creates_moderation_report_and_returns_received(self):
        resp = self.client.post(self.url, {'reason': 'spam'}, format='json')
        self.assertEqual(resp.status_code, 201, getattr(resp, 'data', resp.content))
        self.assertEqual(resp.data['data'], {'status': 'received'})

        report = ModerationReport.objects.get()
        self.assertEqual(report.reporter_id, self.reporter.id)
        self.assertEqual(report.target_user_id, self.author.profile.user_id)
        self.assertEqual(report.reason, 'spam')
        self.assertEqual(report.content_type, 'feed.comment')
        self.assertEqual(report.content_id, str(self.comment.id))
        self.assertEqual(report.status, 'open')

    def test_duplicate_pending_report_dedupes_to_200(self):
        first = self.client.post(self.url, {'reason': 'spam'}, format='json')
        self.assertEqual(first.status_code, 201)
        second = self.client.post(self.url, {'reason': 'spam'}, format='json')
        self.assertEqual(second.status_code, 200, second.data)
        self.assertEqual(second.data['data'], {'status': 'received'})
        self.assertEqual(ModerationReport.objects.count(), 1)

    def test_free_text_reason_maps_to_other_with_description(self):
        other = Comment.objects.create(
            post=self.post, author=self.author.profile, body='second comment',
        )
        resp = self.client.post(
            f'/api/v1/feed/posts/{self.post.id}/comments/{other.id}/report/',
            {'reason': 'this is just rude'}, format='json',
        )
        self.assertEqual(resp.status_code, 201, getattr(resp, 'data', resp.content))
        report = ModerationReport.objects.get(content_id=str(other.id))
        self.assertEqual(report.reason, 'other')
        self.assertIn('this is just rude', report.description)

    def test_report_requires_authentication(self):
        resp = APIClient().post(self.url, {'reason': 'spam'}, format='json')
        self.assertEqual(resp.status_code, 401)
        self.assertEqual(ModerationReport.objects.count(), 0)

    def test_wrong_post_does_not_report_comment(self):
        other_post = Post.objects.create(
            author=self.author.profile, post_type='text', body='Other',
            visibility='public',
        )
        resp = self.client.post(
            f'/api/v1/feed/posts/{other_post.id}/comments/{self.comment.id}/report/',
            {'reason': 'spam'}, format='json',
        )
        self.assertEqual(resp.status_code, 404)
        self.assertEqual(ModerationReport.objects.count(), 0)

    def test_bare_feed_shape_also_reports(self):
        # The non-``posts/`` mount used by the other comment routes.
        resp = self.client.post(
            f'/api/v1/feed/{self.post.id}/comments/{self.comment.id}/report/',
            {'reason': 'harassment'}, format='json',
        )
        self.assertEqual(resp.status_code, 201, getattr(resp, 'data', resp.content))
        self.assertEqual(ModerationReport.objects.count(), 1)
