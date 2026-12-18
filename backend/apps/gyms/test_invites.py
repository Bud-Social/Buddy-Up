"""Batch invites and the pending-invite ledger for gym management."""

from unittest.mock import patch

from django.test import TestCase
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.gyms.models import Gym, GymInvite, GymMembership
from apps.profiles.models import Profile


class GymInviteTests(TestCase):
    def setUp(self):
        self.owner_user = User.objects.create_user(
            email='owner@example.com', password='x',
        )
        self.owner = Profile.objects.create(
            user=self.owner_user, username='owner', display_name='Owner',
        )
        self.gym = Gym.objects.create(
            name='Karura Fitness', handle='karura', category='fitness',
        )
        GymMembership.objects.create(
            gym=self.gym, member=self.owner, role='owner',
            subscription_active=True,
        )
        self.karen_user = User.objects.create_user(
            email='karen@example.com', password='x',
        )
        self.karen = Profile.objects.create(
            user=self.karen_user, username='karen', display_name='Karen',
        )
        self.client = APIClient()
        self.client.force_authenticate(self.owner_user)

    @patch('apps.gyms.views.send_mail')
    def test_batch_invite_by_username_and_email_is_tracked(self, mail):
        resp = self.client.post(
            '/api/v1/gyms/karura/invite/',
            {'targets': ['karen', 'new-person@example.com']},
            format='json',
        )
        self.assertEqual(resp.status_code, 201)
        results = resp.data['data']['results']
        self.assertEqual(
            [row['status'] for row in results], ['sent', 'sent'],
        )
        self.assertEqual(self.gym.invites.count(), 2)
        email_invite = self.gym.invites.get(email='new-person@example.com')
        self.assertIsNone(email_invite.invited_user)
        self.assertTrue(email_invite.token)
        mail.assert_called_once()
        self.assertIn('new-person@example.com', mail.call_args.args[3])

        listing = self.client.get('/api/v1/gyms/karura/invite/')
        self.assertEqual(listing.status_code, 200)
        statuses = {row['status'] for row in listing.data['data']}
        self.assertEqual(statuses, {'pending'})

    @patch('apps.gyms.views.send_mail')
    def test_email_invite_acceptance_updates_the_pending_row(self, mail):
        self.client.post(
            '/api/v1/gyms/karura/invite/',
            {'targets': ['new-person@example.com']},
            format='json',
        )
        invite = self.gym.invites.get(email='new-person@example.com')

        invitee_user = User.objects.create_user(
            email='new-person@example.com', password='x',
        )
        invitee = Profile.objects.create(
            user=invitee_user, username='new-person',
            display_name='New Person',
        )
        invitee_client = APIClient()
        invitee_client.force_authenticate(invitee_user)

        resp = invitee_client.post(
            f'/api/v1/gyms/karura/invites/{invite.id}/accept/',
        )
        self.assertEqual(resp.status_code, 200)
        invite.refresh_from_db()
        self.assertEqual(invite.status, 'accepted')
        self.assertEqual(invite.invited_user_id, invitee.user_id)
        self.assertTrue(
            GymMembership.objects.filter(
                gym=self.gym, member=invitee,
            ).exists()
        )

        listing = self.client.get('/api/v1/gyms/karura/invite/')
        row = next(
            r for r in listing.data['data'] if str(r['id']) == str(invite.id)
        )
        self.assertEqual(row['status'], 'accepted')
        self.assertEqual(row['invited_user_data']['username'], 'new-person')

    def test_regular_member_cannot_invite(self):
        GymMembership.objects.create(
            gym=self.gym, member=self.karen, role='member',
        )
        client = APIClient()
        client.force_authenticate(self.karen_user)
        resp = client.post(
            '/api/v1/gyms/karura/invite/',
            {'targets': ['owner']},
            format='json',
        )
        self.assertEqual(resp.status_code, 404)

    def test_unknown_username_is_reported_not_fatal(self):
        resp = self.client.post(
            '/api/v1/gyms/karura/invite/',
            {'targets': ['nobody-here']},
            format='json',
        )
        self.assertEqual(resp.status_code, 201)
        self.assertEqual(resp.data['data']['results'][0]['status'], 'not_found')
        self.assertEqual(GymInvite.objects.count(), 0)

    @patch('apps.gyms.views.send_mail')
    def test_my_invites_lists_email_matches(self, mail):
        self.client.post(
            '/api/v1/gyms/karura/invite/',
            {'targets': ['new-person@example.com']},
            format='json',
        )
        invitee_user = User.objects.create_user(
            email='new-person@example.com', password='x',
        )
        Profile.objects.create(
            user=invitee_user, username='new-person',
            display_name='New Person',
        )
        client = APIClient()
        client.force_authenticate(invitee_user)
        resp = client.get('/api/v1/gyms/my-invites/')
        self.assertEqual(resp.status_code, 200)
        self.assertEqual(len(resp.data['data']), 1)
        self.assertEqual(resp.data['data'][0]['gym_name'], 'Karura Fitness')
