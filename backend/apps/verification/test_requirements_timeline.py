"""Verification requirements metadata + my-applications timeline."""
from datetime import timedelta

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.profiles.models import Profile
from apps.verification.decisions import REQUIRED_FIELDS_BY_TYPE
from apps.verification.models import VerificationSubmission
from apps.verification.serializers import build_verification_requirements


def _make_profile(email, username):
    user = User.objects.create_user(email=email, password='TestPass123!')
    return user, Profile.objects.create(user=user, username=username, display_name=username)


class VerificationRequirementsTests(TestCase):
    def test_endpoint_shape_and_categories(self):
        client = APIClient()  # requirements are readable without login
        resp = client.get('/api/v1/verification/requirements/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        data = resp.data['data']
        categories = [entry['category'] for entry in data]
        self.assertEqual(categories, [
            'trainer', 'coach', 'practitioner', 'therapist',
            'gym_owner', 'shop_owner', 'delivery_partner',
        ])
        for entry in data:
            self.assertEqual(
                set(entry),
                {'category', 'label', 'why', 'required_fields', 'required_documents', 'review_steps'},
            )
            self.assertTrue(entry['label'])
            self.assertTrue(entry['why'])
            self.assertTrue(entry['review_steps'])
            for field in entry['required_fields']:
                self.assertEqual(set(field), {'field', 'label', 'help'})
            for doc in entry['required_documents']:
                self.assertEqual(set(doc), {'type', 'label', 'help'})

    def test_required_fields_match_backend_constants(self):
        requirements = {r['category']: r for r in build_verification_requirements()}
        for category, entry in requirements.items():
            fields = [f['field'] for f in entry['required_fields']]
            # Every backend-required field is present, in the backend's order.
            expected = list(REQUIRED_FIELDS_BY_TYPE[category])
            self.assertEqual(fields[:len(expected)], expected, category)
        # The gym-owner flow additionally needs the gym handle.
        gym_fields = [f['field'] for f in requirements['gym_owner']['required_fields']]
        self.assertIn('gym_handle', gym_fields)
        # Credential evidence is required for every category.
        for entry in requirements.values():
            doc_types = [d['type'] for d in entry['required_documents']]
            self.assertIn('certification', doc_types)


class MyApplicationsTimelineTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_profile('tl@example.com', 'tluser')
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def test_timeline_skips_nulls_and_is_chronological(self):
        now = timezone.now()
        submission = VerificationSubmission.objects.create(
            profile=self.profile, verification_type='trainer', status='submitted',
            submitted_at=now - timedelta(days=1),
        )
        VerificationSubmission.objects.filter(pk=submission.pk).update(
            created_at=now - timedelta(days=2),
            submitted_at=now - timedelta(days=1),
            reviewed_at=now,
        )
        resp = self.client.get('/api/v1/verification/my-applications/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        results = resp.data['results']
        self.assertEqual(len(results), 1)
        timeline = results[0]['timeline']
        statuses = [entry['status'] for entry in timeline]
        self.assertEqual(statuses, ['created', 'submitted', 'reviewed'])
        for entry in timeline:
            self.assertEqual(set(entry), {'status', 'label', 'at'})
            self.assertTrue(entry['label'])
            self.assertTrue(entry['at'])
        ats = [entry['at'] for entry in timeline]
        self.assertEqual(ats, sorted(ats))

    def test_timeline_includes_approval_request_and_decision(self):
        from apps.governance.models import AccountActionRequest

        now = timezone.now()
        submission = VerificationSubmission.objects.create(
            profile=self.profile, verification_type='practitioner', status='approved',
            submitted_at=now - timedelta(days=3),
        )
        VerificationSubmission.objects.filter(pk=submission.pk).update(
            created_at=now - timedelta(days=4),
            submitted_at=now - timedelta(days=3),
            reviewed_at=now - timedelta(hours=1),
        )
        request_row = AccountActionRequest.objects.create(
            action='verification_decision',
            target_user=self.user,
            payload={'submission_id': str(submission.id), 'decision': 'approve'},
            requested_by=self.user,
            status='approved',
            decided_by=self.user,
            decided_at=now - timedelta(hours=1),
            applied_at=now - timedelta(hours=1),
        )
        AccountActionRequest.objects.filter(pk=request_row.pk).update(
            created_at=now - timedelta(days=2),
        )

        resp = self.client.get('/api/v1/verification/my-applications/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        timeline = resp.data['results'][0]['timeline']
        statuses = [entry['status'] for entry in timeline]
        self.assertEqual(statuses[0], 'created')
        self.assertIn('requested', statuses)
        self.assertIn('approved', statuses)
        ats = [entry['at'] for entry in timeline]
        self.assertEqual(ats, sorted(ats))
        decided = [e for e in timeline if e['status'] == 'approved'][0]
        self.assertEqual(decided['label'], 'Approved')
