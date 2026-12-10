"""Coach/therapist category applications: serving fields + approval copy."""
from decimal import Decimal

from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient
from rest_framework_simplejwt.tokens import RefreshToken

from apps.accounts.models import User
from apps.gyms.models import Gym, VenueLocation
from apps.profiles.models import Profile
from apps.sessions.models import TrainerProfile
from apps.verification.models import VerificationDocument, VerificationSubmission


def _make_applicant(email, username):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username)
    client = APIClient()
    client.force_authenticate(user)
    document = VerificationDocument.objects.create(
        profile=profile, document_type='certification',
        file_url='verification/coach.jpg',
    )
    return profile, client, document


def _make_staff_client(email):
    user = User.objects.create_user(email=email, password='TestPass123!')
    user.is_staff = True
    user.save()
    client = APIClient()
    refresh = RefreshToken.for_user(user)
    client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
    return client


class CoachTherapistApplicationTests(TestCase):
    def setUp(self):
        self.gym = Gym.objects.create(
            name='Serving Gym', handle='serving-gym', category='fitness',
            access_type='public',
        )
        self.venue = VenueLocation.objects.create(
            gym=self.gym, name='Serving Venue', city='Nairobi',
            latitude=Decimal('-1.292100'), longitude=Decimal('36.821900'),
        )
        self.url = '/api/v1/verification/category-applications/'

    def _payload(self, document, category='coach', **overrides):
        payload = {
            'category': category,
            'credential_title': 'Certified Coach',
            'credential_issuer': 'Coach Institute',
            'credential_id': 'COACH-1',
            'issued_date': '2023-04-01',
            'scope_of_practice': 'general_fitness',
            'document_ids': [str(document.id)],
            'location_label': 'Westlands, Nairobi',
            'latitude': '-1.292100',
            'longitude': '36.821900',
            'serving_gym_id': str(self.gym.id),
            'serving_venue_id': str(self.venue.id),
        }
        payload.update(overrides)
        return payload

    def test_requirements_include_coach_and_therapist(self):
        resp = APIClient().get('/api/v1/verification/requirements/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        requirements = {r['category']: r for r in resp.data['data']}
        self.assertIn('coach', requirements)
        self.assertIn('therapist', requirements)
        trainer_fields = [f['field'] for f in requirements['trainer']['required_fields']]
        self.assertEqual(
            [f['field'] for f in requirements['coach']['required_fields']],
            trainer_fields,
        )
        self.assertEqual(
            [f['field'] for f in requirements['therapist']['required_fields']],
            ['credential_title', 'credential_issuer', 'credential_id',
             'issued_date', 'scope_of_practice'],
        )

    def test_application_with_serving_fields_persists(self):
        _profile, client, document = _make_applicant('therapist-a@example.com', 'therapista')
        resp = client.post(
            self.url, self._payload(document, category='therapist'), format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        self.assertEqual(resp.data['location_label'], 'Westlands, Nairobi')
        self.assertEqual(float(resp.data['latitude']), -1.2921)
        self.assertEqual(float(resp.data['longitude']), 36.8219)
        self.assertEqual(str(resp.data['serving_gym_id']), str(self.gym.id))
        self.assertEqual(str(resp.data['serving_venue_id']), str(self.venue.id))

        submission = VerificationSubmission.objects.get(pk=resp.data['id'])
        self.assertEqual(submission.verification_type, 'therapist')
        self.assertEqual(submission.location_label, 'Westlands, Nairobi')
        self.assertEqual(submission.latitude, Decimal('-1.292100'))
        self.assertEqual(submission.longitude, Decimal('36.821900'))
        self.assertEqual(submission.serving_gym_id, self.gym.id)
        self.assertEqual(submission.serving_venue_id, self.venue.id)

    def _approve(self, submission_id):
        base = '/api/v1/verification/submissions'
        reviewer_a = _make_staff_client('reviewer-a@example.com')
        reviewer_b = _make_staff_client('reviewer-b@example.com')
        res = reviewer_a.post(
            f'{base}/{submission_id}/review/', {'action': 'approve'}, format='json',
        )
        self.assertEqual(res.status_code, status.HTTP_202_ACCEPTED, res.json())
        res = reviewer_b.post(
            f'{base}/{submission_id}/decide/', {'action': 'approve'}, format='json',
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.json())
        return res

    def test_coach_approval_copies_serving_venue_to_trainer_profile(self):
        profile, client, document = _make_applicant('coach-a@example.com', 'coacha')
        resp = client.post(self.url, self._payload(document, category='coach'), format='json')
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        self.assertFalse(TrainerProfile.objects.filter(profile=profile).exists())

        self._approve(resp.data['id'])

        profile.refresh_from_db()
        self.assertEqual(profile.role, 'coach')
        self.assertEqual(profile.verification_status, 'coach')
        self.assertTrue(profile.is_verified_role())

        trainer_profile = TrainerProfile.objects.get(profile=profile)
        self.assertEqual(trainer_profile.serving_venue_id, self.venue.id)
        self.assertEqual(trainer_profile.serving_gym_id, self.gym.id)
        self.assertEqual(trainer_profile.latitude, Decimal('-1.292100'))
        self.assertEqual(trainer_profile.longitude, Decimal('36.821900'))
        self.assertEqual(trainer_profile.professional_role, 'coach')

    def test_therapist_approval_grants_therapist_role(self):
        profile, client, document = _make_applicant('therapist-b@example.com', 'therapistb')
        resp = client.post(
            self.url, self._payload(document, category='therapist'), format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)

        self._approve(resp.data['id'])

        profile.refresh_from_db()
        self.assertEqual(profile.role, 'therapist')
        self.assertEqual(profile.verification_status, 'therapist')
        self.assertTrue(profile.is_verified_role())
        trainer_profile = TrainerProfile.objects.get(profile=profile)
        self.assertEqual(trainer_profile.serving_venue_id, self.venue.id)
