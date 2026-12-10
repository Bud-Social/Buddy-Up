"""Trainer directory tabs/facets: tab, certified, endorsed, nearby, serving."""
from decimal import Decimal

from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.gyms.models import Gym, GymTrainerEndorsement, VenueLocation
from apps.profiles.models import Profile
from apps.sessions.models import TrainerProfile


def _make_directory_person(username, role, verification_status='none', **trainer_kwargs):
    user = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
    profile = Profile.objects.create(
        user=user, username=username, display_name=username.title(),
        role=role, verification_status=verification_status,
    )
    trainer_profile = TrainerProfile.objects.create(profile=profile, **trainer_kwargs)
    return profile, trainer_profile


class TrainerDirectoryTabTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        viewer = User.objects.create_user(email='viewer@example.com', password='TestPass123!')
        Profile.objects.create(user=viewer, username='viewer', display_name='Viewer')
        self.client.force_authenticate(viewer)

        self.gym = Gym.objects.create(
            name='Dir Gym', handle='dir-gym', category='fitness', access_type='public',
        )
        self.venue = VenueLocation.objects.create(
            gym=self.gym, name='Main Venue', city='Nairobi',
            latitude=Decimal('-1.292100'), longitude=Decimal('36.821900'),
        )

        # coach serves at the (nearby) venue; practitioner has near own coords;
        # therapist is far away; trainer has no coords at all.
        self.coach_profile, self.coach_tp = _make_directory_person(
            'coach1', 'coach', verification_status='coach',
            serving_gym=self.gym, serving_venue=self.venue,
        )
        self.trainer_profile, self.trainer_tp = _make_directory_person(
            'trainer1', 'trainer', verification_status='trainer',
        )
        self.practitioner_profile, self.practitioner_tp = _make_directory_person(
            'practitioner1', 'practitioner', verification_status='none',
            latitude=Decimal('-1.295000'), longitude=Decimal('36.825000'),
        )
        self.therapist_profile, self.therapist_tp = _make_directory_person(
            'therapist1', 'therapist', verification_status='therapist',
            latitude=Decimal('-4.050000'), longitude=Decimal('39.670000'),
        )
        # A plain user with a TrainerProfile row must never be listed.
        _make_directory_person('plain1', 'user')

        GymTrainerEndorsement.objects.create(
            gym=self.gym, trainer=self.coach_profile, is_active=True,
        )
        GymTrainerEndorsement.objects.create(
            gym=self.gym, trainer=self.trainer_profile, is_active=False,
            note='revoked',
        )

    def _entries(self, params=None):
        res = self.client.get('/api/v1/sessions/trainers/', params or {})
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.data)
        return res.data['data']

    def _usernames(self, params=None):
        return [e['profile_data']['username'] for e in self._entries(params)]

    def test_absent_tab_lists_all_four_directory_roles(self):
        usernames = self._usernames()
        for username in ('trainer1', 'coach1', 'practitioner1', 'therapist1'):
            self.assertIn(username, usernames)
        self.assertNotIn('plain1', usernames)

    def test_tab_filters_per_role(self):
        for tab, expected in (
            ('trainer', 'trainer1'), ('coach', 'coach1'),
            ('practitioner', 'practitioner1'), ('therapist', 'therapist1'),
        ):
            with self.subTest(tab=tab):
                self.assertEqual(self._usernames({'tab': tab}), [expected])

    def test_certified_filter_uses_verification_status(self):
        usernames = self._usernames({'certified': 'true'})
        self.assertIn('trainer1', usernames)
        self.assertIn('coach1', usernames)
        self.assertIn('therapist1', usernames)
        self.assertNotIn('practitioner1', usernames)  # verification_status='none'

    def test_verified_param_still_works(self):
        usernames = self._usernames({'verified': 'true'})
        self.assertIn('coach1', usernames)
        self.assertNotIn('practitioner1', usernames)

    def test_endorsed_filter_requires_active_endorsement(self):
        usernames = self._usernames({'endorsed': 'true'})
        self.assertEqual(usernames, ['coach1'])

    def test_nearby_uses_serving_venue_then_trainer_coords(self):
        entries = self._entries({
            'nearby': 'true', 'lat': '-1.29', 'lng': '36.82', 'radius_km': '5',
        })
        usernames = [e['profile_data']['username'] for e in entries]
        self.assertIn('coach1', usernames)          # via serving_venue coords
        self.assertIn('practitioner1', usernames)   # via own lat/lng
        self.assertNotIn('therapist1', usernames)   # far away
        self.assertNotIn('trainer1', usernames)     # no coords anywhere
        for entry in entries:
            self.assertIsNotNone(entry['distance_km'])
        coach_entry = [e for e in entries if e['profile_data']['username'] == 'coach1'][0]
        self.assertLess(coach_entry['distance_km'], 1.0)

    def test_distance_km_is_null_without_nearby(self):
        for entry in self._entries():
            self.assertIsNone(entry['distance_km'])

    def test_gym_handle_matches_serving_gym(self):
        self.assertIn('coach1', self._usernames({'gym': 'dir-gym'}))
        self.assertNotIn('trainer1', self._usernames({'gym': 'dir-gym'}))

    def test_serializer_exposes_role_facets_and_serving(self):
        entries = self._entries({'tab': 'coach'})
        self.assertEqual(len(entries), 1)
        entry = entries[0]
        self.assertEqual(entry['role'], 'coach')
        self.assertEqual(entry['professional_role'], 'coach')
        self.assertEqual(entry['verification_status'], 'coach')
        self.assertTrue(entry['is_certified'])
        self.assertEqual(entry['endorsed_by_gyms'], [{
            'name': 'Dir Gym', 'handle': 'dir-gym', 'logo_url': '',
        }])
        self.assertEqual(entry['serving_gym'], {
            'id': str(self.gym.id), 'name': 'Dir Gym', 'handle': 'dir-gym',
        })
        self.assertEqual(entry['serving_venue'], {
            'id': str(self.venue.id), 'name': 'Main Venue', 'city': 'Nairobi',
        })
