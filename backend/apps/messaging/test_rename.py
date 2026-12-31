"""Tests for group conversation renaming (owner/admin-only, groups only)."""

from django.test import TestCase
from rest_framework.test import APIClient
from rest_framework import status
from rest_framework_simplejwt.tokens import RefreshToken

from apps.messaging.models import Conversation, ConversationMembership
from apps.accounts.models import User
from apps.profiles.models import Profile


class ConversationRenameTests(TestCase):
    def setUp(self):
        def user_with(username, display):
            u = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
            p = Profile.objects.create(user=u, username=username, display_name=display)
            return u, p

        self.alice_u, self.alice = user_with('rename-alice', 'Alice')
        self.bob_u, self.bob = user_with('rename-bob', 'Bob')
        self.carol_u, self.carol = user_with('rename-carol', 'Carol')

        def client_for(profile):
            c = APIClient()
            refresh = RefreshToken.for_user(profile.user)
            c.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
            return c

        self.alice_c = client_for(self.alice)
        self.bob_c = client_for(self.bob)
        self.carol_c = client_for(self.carol)

        # Group conversation with roles: Alice owner, Bob admin, Carol member.
        self.group = Conversation.objects.create(
            is_group=True, group_name='Fit Crew', origin='group',
        )
        self.group.participants.add(self.alice, self.bob, self.carol)
        ConversationMembership.objects.create(
            conversation=self.group, profile=self.alice, role='owner')
        ConversationMembership.objects.create(
            conversation=self.group, profile=self.bob, role='admin')
        ConversationMembership.objects.create(
            conversation=self.group, profile=self.carol, role='member')

        # 1:1 conversation (not a group) for the 400 test.
        self.direct = Conversation.objects.create(is_group=False, origin='direct')
        self.direct.participants.add(self.alice, self.bob)

    def _url(self, conv):
        return f'/api/v1/messaging/conversations/{conv.id}/rename/'

    def test_admin_can_rename_group(self):
        r = self.bob_c.patch(
            self._url(self.group), {'group_name': 'Iron Crew'}, format='json')
        self.assertEqual(r.status_code, status.HTTP_200_OK)
        self.group.refresh_from_db()
        self.assertEqual(self.group.group_name, 'Iron Crew')
        self.assertEqual(r.data['data']['group_name'], 'Iron Crew')

    def test_owner_can_rename_group(self):
        r = self.alice_c.patch(
            self._url(self.group), {'group_name': 'Alpha Crew'}, format='json')
        self.assertEqual(r.status_code, status.HTTP_200_OK)
        self.group.refresh_from_db()
        self.assertEqual(self.group.group_name, 'Alpha Crew')

    def test_member_cannot_rename_group(self):
        r = self.carol_c.patch(
            self._url(self.group), {'group_name': 'Hacked'}, format='json')
        self.assertEqual(r.status_code, status.HTTP_403_FORBIDDEN)
        self.group.refresh_from_db()
        self.assertEqual(self.group.group_name, 'Fit Crew')

    def test_1to1_cannot_be_renamed(self):
        r = self.alice_c.patch(
            self._url(self.direct), {'group_name': 'Nope'}, format='json')
        self.assertEqual(r.status_code, status.HTTP_400_BAD_REQUEST)

    def test_blank_name_rejected(self):
        r = self.alice_c.patch(
            self._url(self.group), {'group_name': '   '}, format='json')
        self.assertEqual(r.status_code, status.HTTP_400_BAD_REQUEST)

    def test_overlong_name_rejected(self):
        r = self.alice_c.patch(
            self._url(self.group), {'group_name': 'x' * 101}, format='json')
        self.assertEqual(r.status_code, status.HTTP_400_BAD_REQUEST)
