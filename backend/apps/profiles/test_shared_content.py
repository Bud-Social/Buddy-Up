"""Visitor shared-content tabs: visibility is enforced server-side."""

from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.countdowns.models import Routine, UserCountdown
from apps.profiles.models import FollowRelationship, Profile


def _make(email, username):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username)
    return user, profile


class UserSharedContentTests(TestCase):
    def setUp(self):
        self.owner_user, self.owner = _make('shared-owner@example.com', 'sharedowner')
        self.follower_user, self.follower = _make('shared-fan@example.com', 'sharedfan')
        self.stranger_user, self.stranger = _make('shared-stranger@example.com', 'sharedstranger')
        FollowRelationship.objects.create(follower=self.follower, followee=self.owner)
        UserCountdown.objects.create(
            user=self.owner, custom_reason='Public focus',
            countdown_type='manual', unit='days', visibility='public',
        )
        UserCountdown.objects.create(
            user=self.owner, custom_reason='Follower focus',
            countdown_type='manual', unit='days', visibility='followers',
        )
        UserCountdown.objects.create(
            user=self.owner, custom_reason='Private focus',
            countdown_type='manual', unit='days', visibility='private',
        )
        Routine.objects.create(
            user=self.owner, type='walk', name='Public walk', visibility='public',
        )
        Routine.objects.create(
            user=self.owner, type='run', name='Private run', visibility='private',
        )

    def _client(self, user):
        client = APIClient()
        client.force_authenticate(user)
        return client

    def test_follower_sees_public_and_followers_not_private(self):
        resp = self._client(self.follower_user).get(
            f'/api/v1/profiles/{self.owner.username}/shared/?kind=countdowns',
        )
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        reasons = {row['display_reason'] for row in resp.data['data']}
        self.assertEqual(reasons, {'Public focus', 'Follower focus'})

    def test_stranger_sees_public_only(self):
        resp = self._client(self.stranger_user).get(
            f'/api/v1/profiles/{self.owner.username}/shared/?kind=countdowns',
        )
        reasons = {row['display_reason'] for row in resp.data['data']}
        self.assertEqual(reasons, {'Public focus'})

        resp = self._client(self.stranger_user).get(
            f'/api/v1/profiles/{self.owner.username}/shared/?kind=routines',
        )
        names = {row['name'] for row in resp.data['data']}
        self.assertEqual(names, {'Public walk'})

    def test_owner_sees_everything(self):
        resp = self._client(self.owner_user).get(
            f'/api/v1/profiles/{self.owner.username}/shared/?kind=countdowns',
        )
        self.assertEqual(resp.data['pagination']['count'], 3)

    def test_unknown_kind_rejected(self):
        resp = self._client(self.owner_user).get(
            f'/api/v1/profiles/{self.owner.username}/shared/?kind=secrets',
        )
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)
