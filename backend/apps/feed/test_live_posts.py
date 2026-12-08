"""Live-source posts: followers audience, serializer refresh, voice
comments, GIF search proxy and sticker-from-video.

These cover the contract that a Post linked to a countdown/routine source
keeps showing fresh numbers after publish, and the comment-media surfaces
(voice notes, video replies, GIF picker, video stickers) that feed the
composer.
"""

import os
import shutil
import subprocess
import tempfile
from unittest.mock import patch

from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import TestCase
from rest_framework.test import APIClient
from rest_framework_simplejwt.tokens import RefreshToken

from apps.accounts.models import User
from apps.countdowns.models import Routine, RoutineCheckIn, UserCountdown
from apps.feed.models import Comment, Draft, Post
from apps.feed.serializers import PostSerializer
from apps.notifications.models import Notification
from apps.profiles.models import FollowRelationship, Profile


def _client_for(user):
    client = APIClient()
    refresh = RefreshToken.for_user(user)
    client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
    return client


def _make_user(username):
    user = User.objects.create_user(
        email=f'{username}@example.com', password='TestPass123!',
        dob_hash='x' * 64, is_adult=True,
    )
    Profile.objects.create(user=user, username=username, display_name=username.title())
    return user


class FollowersVisibilityTests(TestCase):
    """visibility='followers' — author and their followers, nobody else."""

    def setUp(self):
        self.author = _make_user('liveauthor')
        self.follower = _make_user('livefollower')
        self.stranger = _make_user('livenobody')
        FollowRelationship.objects.create(
            follower=self.follower.profile, followee=self.author.profile,
        )
        self.post = Post.objects.create(
            author=self.author.profile, post_type='text',
            body='For followers', visibility='followers',
        )
        self.detail_url = f'/api/v1/feed/{self.post.id}/'

    def test_follower_can_read_detail(self):
        res = _client_for(self.follower).get(self.detail_url)
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.data['data']['visibility'], 'followers')

    def test_stranger_cannot_read_detail(self):
        res = _client_for(self.stranger).get(self.detail_url)
        self.assertEqual(res.status_code, 404)

    def test_author_can_read_own(self):
        res = _client_for(self.author).get(self.detail_url)
        self.assertEqual(res.status_code, 200)

    def test_feed_audience_includes_follower_excludes_stranger(self):
        follower_feed = _client_for(self.follower).get('/api/v1/feed/', {'tab': 'for_you'})
        self.assertEqual(follower_feed.status_code, 200)
        self.assertIn(
            str(self.post.id), [p['id'] for p in follower_feed.data['data']],
        )
        stranger_feed = _client_for(self.stranger).get('/api/v1/feed/', {'tab': 'for_you'})
        self.assertNotIn(
            str(self.post.id), [p['id'] for p in stranger_feed.data['data']],
        )


class LiveCountdownSerializerTests(TestCase):
    """The snapshot is day-one numbers; the linked countdown is live."""

    def setUp(self):
        self.user = _make_user('counter')
        self.countdown = UserCountdown.objects.create(
            user=self.user.profile, custom_reason='No sugar',
            unit='days', target_count=30,
        )
        self.post = Post.objects.create(
            author=self.user.profile, post_type='countdown', body='Streak',
            source_countdown=self.countdown, source_kind='countdown',
            workout_log_data={
                'source': 'share_draft', 'source_kind': 'countdown',
                'countdown_reason': 'No sugar', 'count': 0, 'current_count': 0,
                'target_count': 30,
            },
        )

    def test_serializer_merges_fresh_countdown_values_over_snapshot(self):
        self.countdown.advance()
        self.countdown.advance()
        data = PostSerializer(self.post).data
        live = data['workout_log_data']
        self.assertEqual(live['current_count'], 2)
        self.assertEqual(live['streak'], 2)
        self.assertEqual(live['target_count'], 30)
        self.assertEqual(live['unit'], 'days')
        self.assertEqual(live['display_reason'], 'No sugar')
        self.assertEqual(live['checkin_count'], 2)
        self.assertEqual(live['resets_count'], 0)
        self.assertGreaterEqual(live.get('highest_count') or 0, 2)
        # Backward-compatible snapshot keys survive the merge.
        self.assertEqual(live['countdown_reason'], 'No sugar')
        self.assertEqual(live['count'], 0)
        # Source fields are on the post payload itself.
        self.assertEqual(data['source_kind'], 'countdown')
        self.assertEqual(data['source_id'], str(self.countdown.id))
        self.assertTrue(data['is_live'])

    def test_advance_broadcasts_source_updated_notification(self):
        self.countdown.advance()
        self.assertTrue(Notification.objects.filter(
            recipient=self.user.profile, notification_type='source_updated',
        ).exists())

    def test_reset_is_visible_in_live_values(self):
        self.countdown.advance()
        self.countdown.reset()
        live = PostSerializer(self.post).data['workout_log_data']
        self.assertEqual(live['current_count'], 0)
        self.assertEqual(live['resets_count'], 1)

    def test_routine_post_merges_fresh_routine_values(self):
        routine = Routine.objects.create(
            user=self.user.profile, type='walk', name='Morning walk',
            target=30, unit='min', streak=3,
        )
        post = Post.objects.create(
            author=self.user.profile, post_type='workout_log', body='Walk',
            source_routine=routine, source_kind='routine',
            workout_log_data={'routine_name': 'Morning walk', 'streak': 0, 'source_kind': 'routine'},
        )
        live = PostSerializer(post).data['workout_log_data']
        self.assertEqual(live['streak'], 3)
        self.assertEqual(live['target'], 30)
        self.assertEqual(live['unit'], 'min')
        self.assertEqual(live['type'], 'walk')
        self.assertEqual(live['checkin_count'], 0)
        RoutineCheckIn.objects.create(routine=routine, value=30)
        live = PostSerializer(post).data['workout_log_data']
        self.assertEqual(live['checkin_count'], 1)

    def test_plain_post_is_not_live(self):
        plain = Post.objects.create(
            author=self.user.profile, post_type='text', body='hi',
            workout_log_data={'source_kind': 'countdown'},
        )
        data = PostSerializer(plain).data
        self.assertFalse(data['is_live'])
        # Source kind falls back to the snapshot for legacy posts.
        self.assertEqual(data['source_kind'], 'countdown')
        self.assertIsNone(data['source_id'])


class PublishDraftCopiesSourceTests(TestCase):
    def test_publish_copies_countdown_link_onto_post(self):
        user = _make_user('publisher')
        countdown = UserCountdown.objects.create(
            user=user.profile, custom_reason='Gym days', unit='days', target_count=10,
        )
        countdown.advance()
        draft = Draft.objects.create(
            author=user.profile, post_type='countdown', body='Gym streak',
            source_countdown=countdown, source_kind='countdown',
        )
        res = _client_for(user).post(
            f'/api/v1/analytics/share/draft/{draft.id}/publish/', {}, format='json',
        )
        self.assertEqual(res.status_code, 201)
        post = Post.objects.get(id=res.data['data']['post_id'])
        self.assertEqual(post.source_countdown_id, countdown.id)
        self.assertEqual(post.source_kind, 'countdown')
        self.assertEqual(post.workout_log_data['count'], 1)


class VoiceCommentTests(TestCase):
    def setUp(self):
        self.author = _make_user('poster')
        self.commenter = _make_user('voicer')
        self.post = Post.objects.create(
            author=self.author.profile, post_type='text', body='Say something',
        )
        self.url = f'/api/v1/feed/{self.post.id}/comments/'

    def test_voice_comment_via_api(self):
        res = _client_for(self.commenter).post(self.url, {
            'media_type': 'voice',
            'media_url': 'https://example.com/notes/voice.m4a',
        }, format='json')
        self.assertEqual(res.status_code, 201)
        self.assertEqual(res.data['data']['media_type'], 'voice')
        self.assertTrue(Comment.objects.filter(
            post=self.post, author=self.commenter.profile, media_type='voice',
        ).exists())

    def test_audio_alias_comment_via_api(self):
        res = _client_for(self.commenter).post(self.url, {
            'media_type': 'audio',
            'media_url': 'https://example.com/notes/clip.mp3',
        }, format='json')
        self.assertEqual(res.status_code, 201)
        self.assertEqual(res.data['data']['media_type'], 'audio')

    def test_voice_comment_requires_media_url(self):
        res = _client_for(self.commenter).post(self.url, {
            'media_type': 'voice', 'media_url': '',
        }, format='json')
        self.assertEqual(res.status_code, 400)

    def test_audio_upload_classified_as_voice(self):
        # ftyp box at offset 4 — a well-formed-enough .m4a for the signature gate.
        payload = b'\x00\x00\x00\x18ftypM4A ' + b'\x00' * 64
        upload = SimpleUploadedFile('voice.m4a', payload, content_type='audio/mp4')
        with patch('cloudinary.uploader.upload') as mocked:
            mocked.return_value = {'secure_url': 'https://res.cloudinary.com/x/voice.m4a'}
            res = _client_for(self.commenter).post(
                '/api/v1/feed/comments/media/', {'file': upload}, format='multipart',
            )
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.data['data']['media_type'], 'voice')
        self.assertEqual(res.data['data']['url'], 'https://res.cloudinary.com/x/voice.m4a')

    def test_video_upload_classified_as_video(self):
        payload = b'\x00\x00\x00\x18ftypisom' + b'\x00' * 64
        upload = SimpleUploadedFile('reply.mp4', payload, content_type='video/mp4')
        with patch('cloudinary.uploader.upload') as mocked:
            mocked.return_value = {'secure_url': 'https://res.cloudinary.com/x/reply.mp4'}
            res = _client_for(self.commenter).post(
                '/api/v1/feed/comments/media/', {'file': upload}, format='multipart',
            )
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.data['data']['media_type'], 'video')


class _FakeGifResponse:
    def raise_for_status(self):
        pass

    def json(self):
        return {'results': [{
            'id': 'abc123',
            'content_description': 'Happy cat',
            'media_formats': {
                'gif': {'url': 'https://media.example/cat.gif'},
                'tinygif': {'url': 'https://media.example/cat-tiny.gif'},
            },
        }]}


class _FakeGiphyResponse:
    def raise_for_status(self):
        pass

    def json(self):
        return {'data': [{
            'id': 'g1',
            'title': 'Excited cat',
            'images': {
                'fixed_height': {'url': 'https://media.example/excited.gif'},
                'fixed_height_small': {'url': 'https://media.example/excited-small.gif'},
            },
        }]}


class GifSearchTests(TestCase):
    URL = '/api/v1/feed/comments/gif-search/'

    def test_unconfigured_returns_not_configured(self):
        with patch.dict(os.environ):
            for key in (
                'TENOR_API_KEY', 'GIPHY_API_KEY',
                'GIPHY_API_KEY_ANDROID', 'GIPHY_API_KEY_IOS',
            ):
                os.environ.pop(key, None)
            res = APIClient().get(self.URL, {'q': 'cat'})
        self.assertEqual(res.status_code, 200)
        self.assertFalse(res.data['configured'])
        self.assertEqual(res.data['results'], [])

    def test_giphy_android_platform_key_is_used(self):
        """Deployment keys are per-platform (GIPHY_API_KEY_ANDROID/_IOS)."""
        with patch.dict(os.environ):
            for key in ('TENOR_API_KEY', 'GIPHY_API_KEY', 'GIPHY_API_KEY_IOS'):
                os.environ.pop(key, None)
            with patch.dict(os.environ, {'GIPHY_API_KEY_ANDROID': 'android-key'}):
                with patch('apps.feed.views.requests.get', return_value=_FakeGiphyResponse()) as mocked:
                    res = APIClient().get(self.URL, {'q': 'cat'})
        self.assertEqual(res.status_code, 200)
        self.assertTrue(res.data['configured'])
        self.assertEqual(res.data['results'], [{
            'id': 'g1',
            'preview_url': 'https://media.example/excited-small.gif',
            'gif_url': 'https://media.example/excited.gif',
            'title': 'Excited cat',
        }])
        self.assertEqual(mocked.call_args.kwargs['params']['api_key'], 'android-key')

    def test_configured_tenor_results_are_normalized(self):
        with patch.dict(os.environ, {'TENOR_API_KEY': 'test-key'}):
            with patch('apps.feed.views.requests.get', return_value=_FakeGifResponse()) as mocked:
                res = APIClient().get(self.URL, {'q': 'cat', 'limit': 5})
        self.assertEqual(res.status_code, 200)
        self.assertTrue(res.data['configured'])
        self.assertEqual(res.data['results'], [{
            'id': 'abc123',
            'preview_url': 'https://media.example/cat-tiny.gif',
            'gif_url': 'https://media.example/cat.gif',
            'title': 'Happy cat',
        }])
        self.assertEqual(mocked.call_args.kwargs['params']['limit'], 5)


def _tiny_mp4_bytes():
    ffmpeg = shutil.which('ffmpeg')
    if not ffmpeg:
        return None
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, 'tiny.mp4')
        proc = subprocess.run(
            [ffmpeg, '-y', '-hide_banner', '-loglevel', 'error',
             '-f', 'lavfi', '-i', 'color=c=red:s=64x64:d=1:r=12',
             '-pix_fmt', 'yuv420p', path],
            capture_output=True, timeout=60, check=False,
        )
        if proc.returncode != 0 or not os.path.isfile(path):
            return None
        with open(path, 'rb') as fh:
            return fh.read()


class StickerFromVideoTests(TestCase):
    URL = '/api/v1/feed/comments/sticker-from-video/'

    def setUp(self):
        self.user = _make_user('stickerfan')

    def test_requires_authentication(self):
        payload = b'\x00\x00\x00\x18ftypisom' + b'\x00' * 64
        upload = SimpleUploadedFile('clip.mp4', payload, content_type='video/mp4')
        res = APIClient().post(self.URL, {'file': upload}, format='multipart')
        self.assertEqual(res.status_code, 401)

    def test_returns_503_without_ffmpeg(self):
        payload = b'\x00\x00\x00\x18ftypisom' + b'\x00' * 64
        upload = SimpleUploadedFile('clip.mp4', payload, content_type='video/mp4')
        with patch('apps.feed.views.shutil.which', return_value=None):
            res = _client_for(self.user).post(self.URL, {'file': upload}, format='multipart')
        self.assertEqual(res.status_code, 503)
        self.assertEqual(res.data['code'], 'ffmpeg_unavailable')

    def test_extracts_sticker_from_real_video(self):
        payload = _tiny_mp4_bytes()
        if payload is None:
            self.skipTest('ffmpeg unavailable or could not synthesise a clip')
        upload = SimpleUploadedFile('clip.mp4', payload, content_type='video/mp4')
        res = _client_for(self.user).post(
            self.URL,
            {'file': upload, 'start_seconds': '0', 'duration_seconds': '10'},
            format='multipart',
        )
        self.assertEqual(res.status_code, 201)
        data = res.data['data']
        self.assertEqual(data['media_type'], 'sticker')
        self.assertEqual(data['sticker_pack'], 'video')
        self.assertTrue(data['media_url'])
