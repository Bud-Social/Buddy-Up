"""Buddies/Followers/Following lists are keyed by the profile in the URL.

Tapping those counts on *another* person's profile must show that
person's connections — not the viewer's. Each list therefore gets data
the viewer would see differently if the endpoint ignored the username
and fell back to the requesting user.
"""
from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.profiles.models import (
    BuddyRelationship, FollowRelationship, Profile,
)


def _make(username):
    user = User.objects.create_user(
        email=f'{username}@example.com', password='TestPass123!',
    )
    profile = Profile.objects.create(
        user=user, username=username, display_name=username.title(),
    )
    return user, profile


def _usernames(response):
    data = response.data
    if isinstance(data, dict):
        results = data.get('results') or (data.get('data') or {}).get('results')
        if results is None and isinstance(data.get('data'), list):
            results = data['data']
    else:
        results = data
    return sorted(row['username'] for row in results)


class OtherProfileConnectionsListsTests(TestCase):
    def setUp(self):
        self.viewer_user, self.viewer = _make('viewer1')
        _, self.owner = _make('owner1')
        _, buddy_a = _make('buddya')
        _, buddy_b = _make('buddyb')
        _, pending_c = _make('pendingc')
        _, viewer_buddy = _make('viewerbuddy')
        _, follower_x = _make('followerx')
        _, followee_y = _make('followeeY'.lower())
        _, followee_z = _make('followeez')
        _, viewer_followee = _make('viewerfollowee')

        # Owner's buddies: one sent, one received; pending excluded.
        BuddyRelationship.objects.create(
            from_user=self.owner, to_user=buddy_a, status='confirmed',
        )
        BuddyRelationship.objects.create(
            from_user=buddy_b, to_user=self.owner, status='confirmed',
        )
        BuddyRelationship.objects.create(
            from_user=self.owner, to_user=pending_c, status='pending',
        )
        # The viewer's own buddy must never leak into the owner's list.
        BuddyRelationship.objects.create(
            from_user=self.viewer, to_user=viewer_buddy, status='confirmed',
        )

        # Owner's followers: the viewer and a third party.
        FollowRelationship.objects.create(
            follower=self.viewer, followee=self.owner,
        )
        FollowRelationship.objects.create(
            follower=follower_x, followee=self.owner,
        )
        # Owner's following: two accounts; the viewer's own follow of
        # somebody else must not appear here.
        FollowRelationship.objects.create(
            follower=self.owner, followee=followee_y,
        )
        FollowRelationship.objects.create(
            follower=self.owner, followee=followee_z,
        )
        FollowRelationship.objects.create(
            follower=self.viewer, followee=viewer_followee,
        )

        self.client = APIClient()
        self.client.force_authenticate(self.viewer_user)

    def test_buddies_of_named_profile(self):
        resp = self.client.get('/api/v1/profiles/owner1/buddies/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(_usernames(resp), ['buddya', 'buddyb'])

    def test_followers_of_named_profile(self):
        resp = self.client.get('/api/v1/profiles/owner1/followers/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(_usernames(resp), ['followerx', 'viewer1'])

    def test_following_of_named_profile(self):
        resp = self.client.get('/api/v1/profiles/owner1/following/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(_usernames(resp), ['followeeY'.lower(), 'followeez'])

    def test_lists_differ_per_named_profile(self):
        # The viewer's own lists are different data — proving the endpoint
        # keys off the URL username, not the authenticated user.
        own = self.client.get('/api/v1/profiles/viewer1/buddies/')
        self.assertEqual(_usernames(own), ['viewerbuddy'])
        own_following = self.client.get('/api/v1/profiles/viewer1/following/')
        # Viewer follows both the owner and viewerfollowee.
        self.assertEqual(
            _usernames(own_following), ['owner1', 'viewerfollowee'],
        )
