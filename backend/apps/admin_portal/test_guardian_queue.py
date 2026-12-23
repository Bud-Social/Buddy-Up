"""Staff review of guardianship verification in the admin portal."""

from django.test import TestCase
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.guardians.models import GuardianLink, GuardianVerification
from apps.profiles.models import Profile

PREFIX = '/api/v1/portal'


class GuardianVerificationQueueTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.staff = User.objects.create_user(
            email='gq-staff@example.com', password='TestPass123!', is_staff=True)
        self.guardian = User.objects.create_user(
            email='gq-guardian@example.com', password='TestPass123!', is_adult=True)
        self.teen = User.objects.create_user(
            email='gq-teen@example.com', password='TestPass123!', is_adult=False)
        for user, username in (
            (self.staff, 'gqstaff'), (self.guardian, 'gqguardian'), (self.teen, 'gqteen'),
        ):
            Profile.objects.create(user=user, username=username, display_name=username.title())
        self.link = GuardianLink.objects.create(
            guardian=self.guardian, teen=self.teen, status='active',
            invite_email=self.guardian.email,
        )
        self.verification = GuardianVerification.objects.create(
            link=self.link, relationship='parent',
            id_document_url='https://cdn.example.com/id.pdf',
            guardianship_document_url='https://cdn.example.com/birth.pdf',
        )
        self.detail_url = f'{PREFIX}/guardian-verifications/{self.verification.id}/'

    def review(self, **body):
        return self.client.patch(self.detail_url, body, format='json')

    def test_the_queue_lists_pending_verifications(self):
        self.client.force_authenticate(user=self.staff)
        res = self.client.get(f'{PREFIX}/guardian-verifications/', {'status': 'pending'})
        self.assertEqual(res.status_code, 200, res.content)
        self.assertEqual(res.json()['pagination']['count'], 1)

    def test_approval_sets_guardian_verified(self):
        self.client.force_authenticate(user=self.staff)
        res = self.review(status='approved')
        self.assertEqual(res.status_code, 200, res.content)
        self.teen.refresh_from_db()
        self.assertTrue(self.teen.guardian_verified)
        self.verification.refresh_from_db()
        self.assertEqual(self.verification.status, 'approved')

    def test_rejection_needs_a_reason(self):
        self.client.force_authenticate(user=self.staff)
        self.assertEqual(self.review(status='rejected').status_code, 400)
        self.assertEqual(
            self.review(status='rejected', rejection_reason='Unreadable').status_code, 200)

    def test_non_staff_is_refused(self):
        self.client.force_authenticate(user=self.guardian)
        self.assertEqual(
            self.client.get(f'{PREFIX}/guardian-verifications/').status_code, 403)
