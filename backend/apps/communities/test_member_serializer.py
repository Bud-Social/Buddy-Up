"""Regression: CommunitySerializer.is_member uses Profile.pk (the profile
PK is its user OneToOne — there is no ``.id`` attribute)."""

from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.communities.models import Community
from apps.profiles.models import Profile


def _make(email, username):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username)
    return user, profile


class CommunityListMemberFlagTests(TestCase):
    def setUp(self):
        self.member_user, self.member = _make('cmember@example.com', 'cmember')
        self.stranger_user, self.stranger = _make('cstranger@example.com', 'cstranger')
        self.community = Community.objects.create(
            name='Runners Club', slug='runners-club', creator=self.member,
            description='Run together',
        )
        self.community.members.add(self.member)

    def test_list_marks_membership_without_error(self):
        client = APIClient()
        client.force_authenticate(self.member_user)
        resp = client.get('/api/v1/communities/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        row = next(r for r in resp.data['data'] if r['slug'] == 'runners-club')
        self.assertTrue(row['is_member'])

        client.force_authenticate(self.stranger_user)
        resp = client.get('/api/v1/communities/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        row = next(r for r in resp.data['data'] if r['slug'] == 'runners-club')
        self.assertFalse(row['is_member'])
