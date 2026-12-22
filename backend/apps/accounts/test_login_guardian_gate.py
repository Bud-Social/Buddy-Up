"""A 16-17 account cannot sign in before a guardian confirms it."""

from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.guardians.models import GuardianLink
from apps.profiles.models import Profile

LOGIN_URL = '/api/v1/auth/login/'


def make_user(email, username, *, is_adult, verified=True):
    user = User.objects.create_user(
        email=email, password='TestPass123!', is_adult=is_adult,
        email_verified=verified,
    )
    Profile.objects.create(user=user, username=username, display_name=username.title())
    return user


class GuardianLoginGateTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.teen = make_user('gate-teen@example.com', 'gateteen', is_adult=False)
        # A real 16-17 registration always carries the guardian email, which
        # is what marks the account as a known minor.
        self.teen.guardian_email = 'gate-guardian@example.com'
        self.teen.save(update_fields=['guardian_email'])
        self.guardian = make_user('gate-guardian@example.com', 'gateguardian', is_adult=True)

    def login(self, email='gate-teen@example.com'):
        return self.client.post(
            LOGIN_URL, {'email': email, 'password': 'TestPass123!'}, format='json')

    def test_a_teen_without_a_guardian_is_refused(self):
        res = self.login()
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN, res.content)
        self.assertTrue(res.json()['data']['require_guardian'])
        self.assertIn('guardian', res.json()['message'].lower())

    def test_a_pending_guardian_does_not_unlock_the_account(self):
        GuardianLink.objects.create(
            guardian=self.guardian, teen=self.teen, status='pending',
            invite_email=self.guardian.email,
        )
        self.assertEqual(self.login().status_code, status.HTTP_403_FORBIDDEN)

    def test_an_active_guardian_unlocks_the_account(self):
        GuardianLink.objects.create(
            guardian=self.guardian, teen=self.teen, status='active',
            invite_email=self.guardian.email,
        )
        res = self.login()
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.content)
        self.assertTrue(res.json()['data']['require_otp'])

    def test_an_adult_is_not_affected(self):
        res = self.login('gate-guardian@example.com')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.content)
