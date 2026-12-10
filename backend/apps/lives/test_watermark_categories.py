"""Live categories + watermarked replay rendering."""
import io
import os
from unittest import mock

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.lives.models import BuddyLive
from apps.profiles.models import Profile


def _make_user(email, username, display_name=None):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(
        user=user, username=username, display_name=display_name or username,
    )
    return user, profile


class LiveCategoriesTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_user('cat@example.com', 'catuser')
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def test_categories_envelope_and_values(self):
        resp = self.client.get('/api/v1/lives/categories/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertTrue(resp.data['success'])
        data = resp.data['data']
        values = [entry['value'] for entry in data]
        self.assertEqual(values, [
            'strength', 'cardio', 'hiit', 'yoga', 'pilates', 'stretching',
            'nutrition_talk', 'q&a', 'challenge', 'other',
        ])
        for entry in data:
            self.assertEqual(set(entry), {'value', 'label', 'icon', 'color'})
            self.assertTrue(entry['label'])


class WatermarkedReplayTests(TestCase):
    def setUp(self):
        self.host_user, self.host = _make_user('wmhost@example.com', 'wmhost', 'Wendy Host')
        self.other_user, self.other = _make_user('wmother@example.com', 'wmother')
        self.co_user, self.co_host = _make_user('wmco@example.com', 'wmco')
        self.host_client = APIClient()
        self.host_client.force_authenticate(self.host_user)
        self.other_client = APIClient()
        self.other_client.force_authenticate(self.other_user)
        self.co_client = APIClient()
        self.co_client.force_authenticate(self.co_user)
        self.live = BuddyLive.objects.create(
            host=self.host, title='Morning Blast: Legs!', live_type='open_sweat',
            category='strength', status='ended',
            recording_archive_key='replays/master.mp4',
            recording_status='ready', replay_saved=True,
            replay_url='http://master.example/replay.mp4',
        )
        self.live.co_hosts.add(self.co_host)
        self.url = f'/api/v1/lives/{self.live.id}/watermarked-replay/'

    def _fake_ffmpeg(self, calls):
        def _run(cmd, **kwargs):
            calls.append(cmd)
            with open(cmd[-1], 'wb') as fh:
                fh.write(b'watermarked-bytes')
            return mock.Mock(returncode=0)
        return _run

    def _fake_storage(self, saved):
        storage = mock.MagicMock()
        storage.open.return_value.__enter__.return_value = io.BytesIO(b'master-bytes')
        storage.save.side_effect = lambda name, content: saved.append(name) or name
        storage.url.return_value = 'http://storage.example/watermarked.mp4'
        return storage

    def test_post_starts_render_and_task_marks_ready(self):
        calls = []
        saved = []
        storage = self._fake_storage(saved)
        with mock.patch('apps.lives.tasks.subprocess.run', side_effect=self._fake_ffmpeg(calls)), \
                mock.patch('apps.lives.tasks.default_storage', storage):
            resp = self.host_client.post(self.url, {}, format='json')
            # Celery is eager in tests, so the render has already run.
            self.assertEqual(resp.status_code, status.HTTP_202_ACCEPTED, resp.data)
            self.assertEqual(resp.data['data']['status'], 'processing')

        self.live.refresh_from_db()
        self.assertEqual(self.live.watermark_status, 'ready')
        self.assertEqual(self.live.watermarked_replay_key, f'lives/watermarked/{self.live.id}.mp4')
        self.assertEqual(saved, [f'lives/watermarked/{self.live.id}.mp4'])
        self.assertEqual(len(calls), 1)
        cmd = calls[0]
        self.assertEqual(cmd[0], 'ffmpeg')
        filter_str = cmd[cmd.index('-vf') + 1]
        self.assertIn('1280', filter_str)
        self.assertIn('BuddyUp Fit Live', filter_str)
        self.assertIn('Wendy Host', filter_str)
        self.assertIn('Morning Blast', filter_str)
        self.assertIn('www.buddyupfit.com', filter_str)
        # ':' inside user text is escaped for drawtext.
        self.assertIn('Blast\\:', filter_str)

    def test_serializer_exposes_url_only_when_ready(self):
        from apps.lives.serializers import BuddyLiveSerializer

        data = BuddyLiveSerializer(self.live, context={'request': None}).data
        self.assertEqual(data['watermark_status'], '')
        self.assertEqual(data['watermarked_replay_url'], '')

        self.live.watermarked_replay_key = f'lives/watermarked/{self.live.id}.mp4'
        self.live.watermark_status = 'ready'
        self.live.save(update_fields=['watermarked_replay_key', 'watermark_status'])
        with mock.patch('apps.lives.serializers.default_storage') as storage:
            storage.url.return_value = 'http://storage.example/wm.mp4'
            data = BuddyLiveSerializer(
                self.live, context={'request': None},
            ).data
        self.assertEqual(data['watermark_status'], 'ready')
        self.assertEqual(data['watermarked_replay_url'], 'http://storage.example/wm.mp4')

    def test_non_host_forbidden_and_not_ended_rejected(self):
        resp = self.other_client.post(self.url, {}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN)

        self.live.status = 'live'
        self.live.save(update_fields=['status'])
        resp = self.host_client.post(self.url, {}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)

    def test_post_idempotent_when_processing_without_enqueue(self):
        self.live.watermark_status = 'processing'
        self.live.save(update_fields=['watermark_status'])
        with mock.patch('apps.lives.tasks.render_watermarked_replay.delay') as delay:
            resp = self.host_client.post(self.url, {}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_202_ACCEPTED)
        self.assertEqual(resp.data['data']['status'], 'processing')
        delay.assert_not_called()

    def test_task_noop_when_ready_and_failure_marks_failed(self):
        from apps.lives.tasks import render_watermarked_replay

        self.live.watermark_status = 'ready'
        self.live.watermarked_replay_key = 'lives/watermarked/x.mp4'
        self.live.save(update_fields=['watermark_status', 'watermarked_replay_key'])
        with mock.patch('apps.lives.tasks.subprocess.run') as run:
            render_watermarked_replay(str(self.live.id))
        run.assert_not_called()

        self.live.watermark_status = ''
        self.live.watermarked_replay_key = ''
        self.live.save(update_fields=['watermark_status', 'watermarked_replay_key'])
        storage = self._fake_storage([])
        with mock.patch('apps.lives.tasks.default_storage', storage), \
                mock.patch('apps.lives.tasks.subprocess.run', side_effect=RuntimeError('ffmpeg died')):
            render_watermarked_replay(str(self.live.id))
        self.live.refresh_from_db()
        self.assertEqual(self.live.watermark_status, 'failed')

    def test_task_falls_back_to_replay_url_download(self):
        from apps.lives.tasks import render_watermarked_replay

        self.live.recording_archive_key = ''
        self.live.save(update_fields=['recording_archive_key'])
        calls = []
        saved = []
        storage = self._fake_storage(saved)
        resp_mock = mock.Mock(content=b'replay-bytes')
        with mock.patch('apps.lives.tasks.default_storage', storage), \
                mock.patch('apps.lives.tasks.requests.get', return_value=resp_mock) as get, \
                mock.patch('apps.lives.tasks.subprocess.run', side_effect=self._fake_ffmpeg(calls)):
            render_watermarked_replay(str(self.live.id))
        get.assert_called_once()
        self.live.refresh_from_db()
        self.assertEqual(self.live.watermark_status, 'ready')
