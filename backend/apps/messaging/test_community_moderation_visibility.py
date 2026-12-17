"""Provisional (pre-review) visibility for flagged community posts."""

from unittest.mock import patch

from django.contrib.auth import get_user_model
from django.test import TestCase
from rest_framework.test import APIClient

from apps.messaging.models import CommunityPost, Conversation, ConversationMembership
from apps.moderation.models import ContentFlag
from apps.moderation.services import apply_provisional_limit
from apps.profiles.models import Profile

User = get_user_model()


class CommunityLimitedVisibilityTests(TestCase):
    def setUp(self):
        self.author = User.objects.create_user(
            email='author@example.com', password='x',
        )
        self.other = User.objects.create_user(
            email='other@example.com', password='x',
        )
        self.moderator = User.objects.create_user(
            email='mod@example.com', password='x', is_staff=True,
        )
        self.author_profile = Profile.objects.create(
            user=self.author, username='author', display_name='Author',
        )
        self.other_profile = Profile.objects.create(
            user=self.other, username='other', display_name='Other',
        )
        self.moderator_profile = Profile.objects.create(
            user=self.moderator, username='mod', display_name='Mod',
        )
        self.conv = Conversation.objects.create(
            is_group=True, is_community=True, group_name='Lift', is_public=True,
        )
        for profile in (
            self.author_profile, self.other_profile, self.moderator_profile,
        ):
            ConversationMembership.objects.create(
                conversation=self.conv, profile=profile, role='member',
            )
        self.post = CommunityPost.objects.create(
            conversation=self.conv,
            author=self.author_profile,
            body='Take 5000mg of X to cure Y',
        )

    def _client(self, user):
        client = APIClient()
        client.force_authenticate(user)
        return client

    def _flag(self, reason='medical_claim', severity='high'):
        return ContentFlag.objects.create(
            flag_reason=reason,
            severity=severity,
            confidence=0.9,
            source='test',
            content_type='messaging.community_post',
            content_id=str(self.post.id),
        )

    def _list(self, user):
        url = f'/api/v1/messaging/communities/{self.conv.id}/posts/'
        return self._client(user).get(url).data['data']

    def test_high_risk_flag_limits_post_and_notifies_author(self):
        flag = self._flag()
        with patch(
            'apps.moderation.services.dispatch_notification'
        ) as notify:
            self.assertTrue(apply_provisional_limit(flag))
            notify.assert_called_once()
            args, _kwargs = notify.call_args
            self.assertEqual(args[0], self.author_profile.user_id)
            self.assertEqual(args[1], 'content_under_review')

        self.post.refresh_from_db()
        self.assertEqual(self.post.moderation_status, 'limited')
        self.assertEqual(self.post.moderation_reason, 'medical_claim')

    def test_limited_post_hidden_from_members_kept_for_author_and_staff(self):
        with patch('apps.moderation.services.dispatch_notification'):
            apply_provisional_limit(self._flag())

        self.assertEqual(self._list(self.other), [])

        author_rows = self._list(self.author)
        self.assertEqual(len(author_rows), 1)
        notice = author_rows[0]['moderation_notice']
        self.assertEqual(notice['status'], 'limited')
        self.assertEqual(notice['reason'], 'medical_claim')
        self.assertTrue(notice['can_appeal'])

        self.assertEqual(len(self._list(self.moderator)), 1)

    def test_clean_posts_and_other_members_unaffected(self):
        rows = self._list(self.other)
        self.assertEqual(len(rows), 1)
        self.assertIsNone(rows[0]['moderation_notice'])

    def test_low_risk_reason_does_not_limit(self):
        flag = self._flag(reason='undisclosed_sponsor', severity='medium')
        with patch('apps.moderation.services.dispatch_notification') as notify:
            self.assertFalse(apply_provisional_limit(flag))
            notify.assert_not_called()
        self.post.refresh_from_db()
        self.assertEqual(self.post.moderation_status, 'clean')

    def test_approve_clears_the_limited_marker(self):
        from apps.moderation.takedown import clear_flag

        self.post.moderation_status = 'limited'
        self.post.moderation_reason = 'medical_claim'
        self.post.save()

        clear_flag('messaging.community_post', str(self.post.id))

        self.post.refresh_from_db()
        self.assertEqual(self.post.moderation_status, 'clean')
        self.assertEqual(self.post.moderation_reason, '')
