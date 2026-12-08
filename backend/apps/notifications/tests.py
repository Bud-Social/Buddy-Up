import json
import os
from datetime import datetime, time, timezone
from unittest.mock import MagicMock, patch

from django.core.cache import cache
from django.test import SimpleTestCase, TestCase, override_settings
from .tasks import _quiet_hours, create_notification


class NotificationPolicyTests(SimpleTestCase):
    def test_quiet_hours_uses_preference_timezone(self):
        prefs = type('Prefs', (), {'quiet_hours_start': time(22), 'quiet_hours_end': time(7), 'timezone': 'Africa/Nairobi'})()
        with patch('apps.notifications.tasks.timezone.now') as now:
            now.return_value = datetime(2026, 8, 27, 20, 0, tzinfo=timezone.utc)
            self.assertTrue(_quiet_hours(prefs))


class CreateNotificationDevicePushTests(TestCase):
    """create_notification must reach real devices, not only the websocket.

    The marketplace sender is patched where it lives
    (``apps.marketplace.tasks._push_notification_to_profile``) — the
    notifications task imports it locally at call time, so this is the
    seam every production caller goes through.
    """

    def setUp(self):
        from apps.accounts.models import User
        from apps.profiles.models import Profile
        from .models import NotificationPreference

        self.user = User.objects.create_user(email='pushme@example.com', password='TestPass123!')
        self.profile = Profile.objects.create(
            user=self.user, username='pushme', display_name='Push Me',
        )
        self.prefs = NotificationPreference.objects.create(
            profile=self.profile, push_enabled=True,
        )

    def _notify(self):
        return create_notification.delay(
            str(self.profile.user_id), 'streak_milestone',
            'Seven days!', 'Keep going.', {'streak': 7},
        )

    def test_push_sender_called_once_when_push_enabled(self):
        with patch('apps.marketplace.tasks._push_notification_to_profile') as push:
            result = self._notify()
        self.assertTrue(result.successful())
        push.assert_called_once()
        args = push.call_args.args
        self.assertEqual(args[0], self.profile)
        self.assertEqual(args[1], 'Seven days!')
        self.assertEqual(args[2], 'Keep going.')

        from .models import Notification
        note = Notification.objects.get(recipient=self.profile)
        self.assertEqual(note.delivery_status, 'delivered')

    def test_push_sender_not_called_when_push_disabled(self):
        self.prefs.push_enabled = False
        self.prefs.save(update_fields=['push_enabled', 'updated_at'])

        with patch('apps.marketplace.tasks._push_notification_to_profile') as push:
            self._notify()
        push.assert_not_called()

        from .models import Notification
        note = Notification.objects.get(recipient=self.profile)
        self.assertEqual(note.delivery_status, 'skipped')

    def test_device_push_failure_never_breaks_notification_creation(self):
        with patch(
            'apps.marketplace.tasks._push_notification_to_profile',
            side_effect=RuntimeError('fcm unreachable'),
        ):
            result = self._notify()
        self.assertTrue(result.successful())

        from .models import Notification
        self.assertTrue(Notification.objects.filter(recipient=self.profile).exists())

    def test_skip_device_push_leaves_dispatch_to_the_caller(self):
        """Marketplace/moderation fan-out passes skip_device_push and pushes
        explicitly; the central task must not double-send for them."""
        with patch('apps.marketplace.tasks._push_notification_to_profile') as push:
            create_notification.delay(
                str(self.profile.user_id), 'streak_milestone',
                'Seven days!', 'Keep going.', {'streak': 7},
                skip_device_push=True,
            )
        push.assert_not_called()


class FcmV1PushTests(SimpleTestCase):
    """FCM HTTP v1 sender: service-account OAuth, project from JSON/env."""

    def setUp(self):
        cache.clear()
        self.sa_json = json.dumps({
            'type': 'service_account',
            'project_id': 'demo-project',
            'client_email': 'push@demo-project.iam.gserviceaccount.com',
        })

    def test_service_account_info_parses_env_json(self):
        from apps.marketplace.tasks import _fcm_service_account_info

        with patch.dict(os.environ, {'FIREBASE_SERVICE_ACCOUNT_JSON': self.sa_json}):
            info = _fcm_service_account_info()
        self.assertEqual(info['project_id'], 'demo-project')

    @override_settings(FCM_PROJECT_ID='')
    def test_send_fcm_v1_posts_to_project_endpoint(self):
        from apps.marketplace.tasks import _send_fcm_v1

        fake_response = MagicMock()
        fake_response.raise_for_status.return_value = None
        with patch.dict(os.environ, {'FIREBASE_SERVICE_ACCOUNT_JSON': self.sa_json}):
            with patch('apps.marketplace.tasks._fcm_v1_access_token', return_value='oauth-token'):
                with patch('apps.marketplace.tasks.requests.post', return_value=fake_response) as post:
                    sent = _send_fcm_v1('device-token', 'Title', 'Body', {'count': 3})
        self.assertTrue(sent)
        url = post.call_args.args[0]
        self.assertEqual(
            url,
            'https://fcm.googleapis.com/v1/projects/demo-project/messages:send',
        )
        headers = post.call_args.kwargs['headers']
        self.assertEqual(headers['Authorization'], 'Bearer oauth-token')
        message = post.call_args.kwargs['json']['message']
        self.assertEqual(message['token'], 'device-token')
        self.assertEqual(message['notification'], {'title': 'Title', 'body': 'Body'})
        # FCM data values must be strings.
        self.assertEqual(message['data'], {'count': '3'})

    def test_send_fcm_v1_unconfigured_when_no_service_account(self):
        from apps.marketplace.tasks import _send_fcm_v1

        with patch.dict(os.environ):
            os.environ.pop('FIREBASE_SERVICE_ACCOUNT_JSON', None)
            with patch('apps.marketplace.tasks.settings') as mock_settings:
                mock_settings.FIREBASE_SERVICE_ACCOUNT_JSON = ''
                mock_settings.FCM_SERVICE_ACCOUNT_FILE = ''
                self.assertFalse(_send_fcm_v1('tok', 'T', 'B', {}))

    def test_fcm_platform_prefers_v1_over_legacy(self):
        from apps.marketplace.tasks import _send_push_to_device

        with patch('apps.marketplace.tasks._send_fcm_v1', return_value=True) as v1:
            with patch('apps.marketplace.tasks.ai_post') as legacy:
                _send_push_to_device('fcm', 'tok', 'T', 'B', {})
        v1.assert_called_once()
        legacy.assert_not_called()
