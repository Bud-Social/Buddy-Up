from datetime import date, timedelta
from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APIClient
from rest_framework import status
from rest_framework_simplejwt.tokens import RefreshToken
from common.utils import hash_dob
from apps.accounts.models import User
from apps.profiles.models import Profile
from .models import TrainerProfile, Availability, BookingSession, AsyncProgramme, ProgrammeEnrollment


def _auth_client(client, email='client@test.com', password='TestPass123!'):
    user = User.objects.get(email=email)
    refresh = RefreshToken.for_user(user)
    client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')


def _setup_trainer():
    trainer_user = User.objects.create_user(email='trainer@test.com', password='TestPass123!')
    trainer_user.dob_hash = hash_dob(date(1990, 1, 1))
    trainer_user.email_verified = True
    trainer_user.save()
    trainer_profile = Profile.objects.create(
        user=trainer_user, username='trainer1', display_name='Trainer One', role='trainer',
        artifact_balance={'dumbbell': 100, 'barbell': 50},
    )
    tp = TrainerProfile.objects.create(
        profile=trainer_profile,
        specialties=['yoga', 'hiit'],
        years_experience=5,
        pricing={'1on1_live_60': {'dumbbell': 10}},
    )
    Availability.objects.create(trainer=tp, day_of_week=1, start_time='09:00', end_time='17:00')
    return trainer_user, trainer_profile, tp


class TrainerTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.user = User.objects.create_user(email='client@test.com', password='TestPass123!')
        self.user.dob_hash = hash_dob(date(2000, 6, 15))
        self.user.email_verified = True
        self.user.save()
        self.profile = Profile.objects.create(
            user=self.user, username='client1', display_name='Client One',
            artifact_balance={'dumbbell': 100},
        )
        _auth_client(self.client)
        self.trainer_user, self.trainer_profile, self.tp = _setup_trainer()

    def test_list_trainers(self):
        response = self.client.get('/api/v1/sessions/trainers/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(len(response.data['data']) >= 1)

    def test_list_trainers_filter_by_specialty(self):
        response = self.client.get('/api/v1/sessions/trainers/?specialty=yoga')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(len(response.data['data']) >= 1)

    def test_list_trainers_no_match(self):
        response = self.client.get('/api/v1/sessions/trainers/?specialty=unknown_sport')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data['data']), 0)

    def test_trainer_detail(self):
        response = self.client.get(f'/api/v1/sessions/trainers/{self.trainer_profile.username}/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['data']['specialties'], ['yoga', 'hiit'])

    def test_get_availability(self):
        response = self.client.get(f'/api/v1/sessions/trainers/{self.trainer_profile.username}/availability/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(len(response.data['data']) >= 1)

    def test_my_availability_post(self):
        _auth_client(self.client, email='trainer@test.com')
        response = self.client.post('/api/v1/sessions/my-availability/', {
            'day_of_week': 2, 'start_time': '10:00', 'end_time': '14:00',
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)

    def test_my_availability_get_works(self):
        # Regression: the same view served both paths, so GET
        # /my-availability/ used to crash on the missing username argument.
        _auth_client(self.client, email='trainer@test.com')
        response = self.client.get('/api/v1/sessions/my-availability/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertGreaterEqual(len(response.data['data']), 1)
        self.assertIn('exceptions', response.data)

    def test_availability_phase_round_trip(self):
        _auth_client(self.client, email='trainer@test.com')
        create = self.client.post('/api/v1/sessions/my-availability/', {
            'day_of_week': 3, 'start_time': '07:00', 'end_time': '09:00',
            'activity': 'yoga', 'duration_minutes': 45, 'mode': 'in_person',
            'valid_from': '2027-01-01', 'valid_to': '2027-03-01',
            'member_rate': '1500.00', 'guest_rate': '2000.00',
        }, format='json')
        self.assertEqual(create.status_code, status.HTTP_201_CREATED)
        slot_id = create.data['data']['id']
        self.assertEqual(create.data['data']['activity'], 'yoga')
        self.assertEqual(create.data['data']['valid_to'], '2027-03-01')
        self.assertEqual(create.data['data']['member_rate'], '1500.00')

        update = self.client.put(
            f'/api/v1/sessions/my-availability/{slot_id}/',
            {'activity': 'strength', 'end_time': '10:00'},
            format='json',
        )
        self.assertEqual(update.status_code, status.HTTP_200_OK)
        self.assertEqual(update.data['data']['activity'], 'strength')

        delete = self.client.delete(f'/api/v1/sessions/my-availability/{slot_id}/')
        self.assertEqual(delete.status_code, status.HTTP_200_OK)
        self.assertFalse(Availability.objects.get(id=slot_id).is_active)

    def test_other_user_cannot_edit_availability(self):
        slot = Availability.objects.filter(trainer=self.tp).first()
        response = self.client.put(
            f'/api/v1/sessions/my-availability/{slot.id}/',
            {'activity': 'yoga'}, format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_403_FORBIDDEN)

    def test_gym_owner_can_add_slot_for_roster_trainer(self):
        from apps.gyms.models import Gym, GymMembership

        owner_user = User.objects.create_user(
            email='gymowner@test.com', password='TestPass123!',
        )
        owner_profile = Profile.objects.create(
            user=owner_user, username='gymowner', display_name='Gym Owner',
        )
        gym = Gym.objects.create(
            name='Test Gym', handle='testgym', category='fitness',
        )
        GymMembership.objects.create(
            gym=gym, member=owner_profile, role='owner', subscription_active=True,
        )
        GymMembership.objects.create(
            gym=gym, member=self.trainer_profile, role='trainer',
            subscription_active=True,
        )
        _auth_client(self.client, email='gymowner@test.com')
        response = self.client.post(
            f'/api/v1/sessions/trainers/{self.trainer_profile.username}/availability/',
            {'day_of_week': 4, 'start_time': '06:00', 'end_time': '08:00'},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)

    def test_unrelated_member_cannot_add_slot_for_trainer(self):
        response = self.client.post(
            f'/api/v1/sessions/trainers/{self.trainer_profile.username}/availability/',
            {'day_of_week': 4, 'start_time': '06:00', 'end_time': '08:00'},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_403_FORBIDDEN)

    def test_trainer_analytics_returns_portfolio_and_public_metrics(self):
        response = self.client.get(
            f'/api/v1/sessions/trainers/{self.trainer_profile.username}/analytics/',
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        data = response.data['data']
        self.assertEqual(data['username'], 'trainer1')
        self.assertIn('gyms', data)
        self.assertIn('categories', data)
        # A random client must not receive client-outcome analytics.
        self.assertNotIn('retention_rate', data)
        self.assertNotIn('revenue_artifacts', data)

    def test_trainer_analytics_self_sees_client_outcomes(self):
        _auth_client(self.client, email='trainer@test.com')
        response = self.client.get(
            f'/api/v1/sessions/trainers/{self.trainer_profile.username}/analytics/',
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        data = response.data['data']
        self.assertIn('retention_rate', data)
        self.assertIn('completion_rate', data)
        self.assertIn('revenue_artifacts', data)

    def _slot_time(self, weekday, hour=10):
        from datetime import datetime, time

        day = timezone.localtime(timezone.now()).date() + timedelta(days=1)
        while day.weekday() != weekday:
            day += timedelta(days=1)
        return timezone.make_aware(datetime.combine(day, time(hour, 0)))

    def _book(self, when, availability_id=None):
        payload = {
            'session_type': '1on1_live',
            'scheduled_at': when.isoformat(),
            'duration_minutes': 60,
            'activity': 'yoga',
        }
        if availability_id is not None:
            payload['availability_id'] = availability_id
        return self.client.post(
            f'/api/v1/sessions/book/{self.trainer_profile.username}/',
            payload,
            format='json',
        )

    def test_booking_with_stale_slot_rejected(self):
        response = self._book(self._slot_time(2), availability_id=999999)
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_booking_from_slot_records_activity(self):
        slot = Availability.objects.filter(trainer=self.tp).first()
        response = self._book(self._slot_time(slot.day_of_week), availability_id=slot.id)
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.data['data']['activity'], slot.activity)

    def test_exception_day_blocks_slot_booking(self):
        slot = Availability.objects.filter(trainer=self.tp).first()
        when = self._slot_time(slot.day_of_week)
        _auth_client(self.client, email='trainer@test.com')
        toggle = self.client.post(
            '/api/v1/sessions/my-availability/exception/',
            {'date': when.date().isoformat()}, format='json',
        )
        self.assertEqual(toggle.status_code, status.HTTP_200_OK)
        self.assertTrue(toggle.data['data']['active'])

        _auth_client(self.client)
        response = self._book(when, availability_id=slot.id)
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)


class TrainerDiscoveryFilterTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.user = User.objects.create_user(email='client@test.com', password='TestPass123!')
        self.user.dob_hash = hash_dob(date(2000, 6, 15))
        self.user.email_verified = True
        self.user.save()
        self.profile = Profile.objects.create(
            user=self.user, username='client1', display_name='Client One',
            artifact_balance={'dumbbell': 100},
        )
        _auth_client(self.client)
        self.trainer_user, self.trainer_profile, self.tp = _setup_trainer()
        self.trainer_profile.location_city = 'Nairobi'
        self.trainer_profile.location_country = 'Kenya'
        self.trainer_profile.save(update_fields=['location_city', 'location_country'])

    def _usernames(self, params):
        res = self.client.get('/api/v1/sessions/trainers/', params)
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        return [t['profile_data']['username'] for t in res.data['data']]

    def test_virtual_filter_matches_remote_session_types(self):
        # No explicit flag, but offers 1:1 live sessions.
        self.tp.session_types = ['1on1_live']
        self.tp.save(update_fields=['session_types'])
        self.assertIn('trainer1', self._usernames({'virtual': 'true'}))

    def test_virtual_flag(self):
        self.tp.is_virtual = True
        self.tp.save(update_fields=['is_virtual'])
        self.assertIn('trainer1', self._usernames({'virtual': 'true'}))

    def test_mobile_filter_excludes_by_default(self):
        self.assertNotIn('trainer1', self._usernames({'mobile': 'true'}))
        self.tp.is_mobile = True
        self.tp.save(update_fields=['is_mobile'])
        self.assertIn('trainer1', self._usernames({'mobile': 'true'}))

    def test_location_filter(self):
        self.assertIn('trainer1', self._usernames({'location': 'Nairobi'}))
        self.assertNotIn('trainer1', self._usernames({'location': 'Lagos'}))

    def test_verified_filter(self):
        self.assertNotIn('trainer1', self._usernames({'verified': 'true'}))
        self.trainer_profile.verification_status = 'trainer'
        self.trainer_profile.save(update_fields=['verification_status'])
        self.assertIn('trainer1', self._usernames({'verified': 'true'}))

    def test_gym_affiliation_filter(self):
        from apps.gyms.models import Gym, GymMembership
        gym = Gym.objects.create(
            name='Affiliated Gym', handle='affiliated-gym', category='fitness',
            access_type='public',
        )
        GymMembership.objects.create(
            gym=gym, member=self.trainer_profile, role='trainer',
        )
        self.assertIn('trainer1', self._usernames({'gym': 'affiliated-gym'}))
        self.assertNotIn('trainer1', self._usernames({'gym': 'other-gym'}))

    def test_affiliated_gyms_exposed(self):
        from apps.gyms.models import Gym, GymMembership
        gym = Gym.objects.create(
            name='Affiliated Gym', handle='affiliated-gym', category='fitness',
            access_type='public',
        )
        GymMembership.objects.create(
            gym=gym, member=self.trainer_profile, role='trainer',
        )
        res = self.client.get('/api/v1/sessions/trainers/')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        entry = [t for t in res.data['data']
                 if t['profile_data']['username'] == 'trainer1'][0]
        self.assertEqual(entry['affiliated_gyms'],
                         [{'handle': 'affiliated-gym', 'name': 'Affiliated Gym'}])


class BookingTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.user = User.objects.create_user(email='client@test.com', password='TestPass123!')
        self.user.dob_hash = hash_dob(date(2000, 6, 15))
        self.user.email_verified = True
        self.user.save()
        self.profile = Profile.objects.create(
            user=self.user, username='client1', display_name='Client One',
            artifact_balance={'dumbbell': 100},
        )
        _auth_client(self.client)
        self.trainer_user, self.trainer_profile, self.tp = _setup_trainer()

    def test_book_session_success(self):
        response = self.client.post(f'/api/v1/sessions/book/{self.trainer_profile.username}/', {
            'session_type': '1on1_live',
            'scheduled_at': (timezone.now() + timedelta(days=2)).isoformat(),
            'duration_minutes': 60,
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.data['data']['status'], 'confirmed')

    def test_book_session_insufficient_balance(self):
        self.profile.artifact_balance = {'dumbbell': 0}
        self.profile.save(update_fields=['artifact_balance'])
        response = self.client.post(f'/api/v1/sessions/book/{self.trainer_profile.username}/', {
            'session_type': '1on1_live',
            'scheduled_at': (timezone.now() + timedelta(days=2)).isoformat(),
            'duration_minutes': 60,
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_402_PAYMENT_REQUIRED)

    def test_a_partial_hold_failure_rolls_the_whole_booking_back(self):
        """If the second artifact cannot be held, the first must be released.

        The old cleanup deleted transaction rows by hand, leaving the debited
        balance and the escrow journal entry behind: the client paid for a
        booking that no longer existed.
        """
        self.tp.pricing = {'1on1_live_60': {'dumbbell': 1, 'barbell': 1}}
        self.tp.save(update_fields=['pricing'])
        response = self.client.post(f'/api/v1/sessions/book/{self.trainer_profile.username}/', {
            'session_type': '1on1_live',
            'scheduled_at': (timezone.now() + timedelta(days=2)).isoformat(),
            'duration_minutes': 60,
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_402_PAYMENT_REQUIRED)
        self.assertEqual(BookingSession.objects.count(), 0)
        self.profile.refresh_from_db()
        self.assertEqual(self.profile.artifact_balance.get('dumbbell'), 100)
        self.assertEqual(self.profile.locked_balance, {})

    def test_overlapping_booking_rejected(self):
        start = timezone.now() + timedelta(days=2)
        first = self.client.post(f'/api/v1/sessions/book/{self.trainer_profile.username}/', {
            'session_type': '1on1_live',
            'scheduled_at': start.isoformat(),
            'duration_minutes': 60,
        }, format='json')
        self.assertEqual(first.status_code, status.HTTP_201_CREATED)
        clash = self.client.post(f'/api/v1/sessions/book/{self.trainer_profile.username}/', {
            'session_type': '1on1_live',
            'scheduled_at': (start + timedelta(minutes=30)).isoformat(),
            'duration_minutes': 60,
        }, format='json')
        self.assertEqual(clash.status_code, status.HTTP_409_CONFLICT)
        # Abutting the first booking is fine.
        ok = self.client.post(f'/api/v1/sessions/book/{self.trainer_profile.username}/', {
            'session_type': '1on1_live',
            'scheduled_at': (start + timedelta(minutes=60)).isoformat(),
            'duration_minutes': 60,
        }, format='json')
        self.assertEqual(ok.status_code, status.HTTP_201_CREATED)

    def test_book_then_start_then_complete_then_review(self):
        # Book
        book_res = self.client.post(f'/api/v1/sessions/book/{self.trainer_profile.username}/', {
            'session_type': '1on1_live',
            'scheduled_at': (timezone.now() + timedelta(days=2)).isoformat(),
            'duration_minutes': 60,
        }, format='json')
        self.assertEqual(book_res.status_code, status.HTTP_201_CREATED)
        booking_id = book_res.data['data']['id']

        # Start as trainer
        _auth_client(self.client, email='trainer@test.com')
        start_res = self.client.post(f'/api/v1/sessions/bookings/{booking_id}/', {'action': 'start'}, format='json')
        self.assertEqual(start_res.status_code, status.HTTP_200_OK)
        self.assertEqual(BookingSession.objects.get(id=booking_id).status, 'in_progress')

        # Complete as trainer
        complete_res = self.client.post(f'/api/v1/sessions/bookings/{booking_id}/', {'action': 'complete'}, format='json')
        self.assertEqual(complete_res.status_code, status.HTTP_200_OK)
        self.assertEqual(BookingSession.objects.get(id=booking_id).status, 'completed')

        # Review as client
        _auth_client(self.client)
        review_res = self.client.post(f'/api/v1/sessions/bookings/{booking_id}/review/', {
            'rating': 5, 'body': 'Great session!',
        }, format='json')
        self.assertEqual(review_res.status_code, status.HTTP_201_CREATED)
        self.assertEqual(review_res.data['data']['rating'], 5)

    def test_cancel_by_client_full_refund(self):
        book_res = self.client.post(f'/api/v1/sessions/book/{self.trainer_profile.username}/', {
            'session_type': '1on1_live',
            'scheduled_at': (timezone.now() + timedelta(days=3)).isoformat(),
            'duration_minutes': 60,
        }, format='json')
        booking_id = book_res.data['data']['id']

        cancel_res = self.client.post(f'/api/v1/sessions/bookings/{booking_id}/', {'action': 'cancel'}, format='json')
        self.assertEqual(cancel_res.status_code, status.HTTP_200_OK)
        self.assertEqual(cancel_res.data['data']['refund_pct'], 1.0)
        self.assertEqual(BookingSession.objects.get(id=booking_id).status, 'cancelled_by_client')

    def test_cancel_by_trainer_full_refund(self):
        book_res = self.client.post(f'/api/v1/sessions/book/{self.trainer_profile.username}/', {
            'session_type': '1on1_live',
            'scheduled_at': (timezone.now() + timedelta(days=3)).isoformat(),
            'duration_minutes': 60,
        }, format='json')
        booking_id = book_res.data['data']['id']

        _auth_client(self.client, email='trainer@test.com')
        cancel_res = self.client.post(f'/api/v1/sessions/bookings/{booking_id}/', {'action': 'cancel'}, format='json')
        self.assertEqual(cancel_res.status_code, status.HTTP_200_OK)
        self.assertEqual(BookingSession.objects.get(id=booking_id).status, 'cancelled_by_trainer')

    def test_my_bookings(self):
        self.client.post(f'/api/v1/sessions/book/{self.trainer_profile.username}/', {
            'session_type': '1on1_live',
            'scheduled_at': (timezone.now() + timedelta(days=2)).isoformat(),
            'duration_minutes': 60,
        }, format='json')

        response = self.client.get('/api/v1/sessions/my/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(len(response.data['data']) >= 1)

    def test_booking_detail_unauthorized(self):
        book_res = self.client.post(f'/api/v1/sessions/book/{self.trainer_profile.username}/', {
            'session_type': '1on1_live',
            'scheduled_at': (timezone.now() + timedelta(days=2)).isoformat(),
            'duration_minutes': 60,
        }, format='json')
        booking_id = book_res.data['data']['id']

        other_user = User.objects.create_user(email='other@test.com', password='TestPass123!')
        other_user.dob_hash = hash_dob(date(2000, 1, 1))
        other_user.email_verified = True
        other_user.save()
        Profile.objects.create(user=other_user, username='other', display_name='Other')
        _auth_client(self.client, email='other@test.com')

        response = self.client.get(f'/api/v1/sessions/bookings/{booking_id}/')
        self.assertEqual(response.status_code, status.HTTP_403_FORBIDDEN)

    def test_recurring_booking_charges_each_child_and_records_evidence(self):
        response = self.client.post(f'/api/v1/sessions/book/{self.trainer_profile.username}/', {
            'session_type': '1on1_live',
            'scheduled_at': (timezone.now() + timedelta(days=2)).isoformat(),
            'duration_minutes': 60, 'recurrence_pattern': 'weekly', 'recurring_weeks': 3,
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(BookingSession.objects.filter(client=self.profile).count(), 3)
        self.assertEqual(BookingSession.objects.filter(client=self.profile).exclude(escrow_tx_id='').count(), 3)
        booking_id = response.data['data']['id']
        _auth_client(self.client, email='trainer@test.com')
        self.client.post(f'/api/v1/sessions/bookings/{booking_id}/', {
            'action': 'start',
        }, format='json')
        response = self.client.post(f'/api/v1/sessions/bookings/{booking_id}/', {
            'action': 'complete', 'evidence': {'attendance': 'confirmed'},
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(BookingSession.objects.get(id=booking_id).completion_evidence['attendance'], 'confirmed')


class TrainerReviewsTest(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.user = User.objects.create_user(email='client@test.com', password='TestPass123!')
        self.user.dob_hash = hash_dob(date(2000, 6, 15))
        self.user.email_verified = True
        self.user.save()
        self.profile = Profile.objects.create(
            user=self.user, username='client1', display_name='Client One',
            artifact_balance={'dumbbell': 100},
        )
        _auth_client(self.client)
        self.trainer_user, self.trainer_profile, self.tp = _setup_trainer()

        book_res = self.client.post(f'/api/v1/sessions/book/{self.trainer_profile.username}/', {
            'session_type': '1on1_live',
            'scheduled_at': (timezone.now() + timedelta(days=2)).isoformat(),
            'duration_minutes': 60,
        }, format='json')
        booking_id = book_res.data['data']['id']
        _auth_client(self.client, email='trainer@test.com')
        self.client.post(f'/api/v1/sessions/bookings/{booking_id}/', {'action': 'start'}, format='json')
        self.client.post(f'/api/v1/sessions/bookings/{booking_id}/', {'action': 'complete'}, format='json')
        _auth_client(self.client)

    def test_get_trainer_reviews(self):
        response = self.client.get(f'/api/v1/sessions/trainers/{self.trainer_profile.username}/reviews/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)


class ProgrammeTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.user = User.objects.create_user(email='client@test.com', password='TestPass123!')
        self.user.dob_hash = hash_dob(date(2000, 6, 15))
        self.user.email_verified = True
        self.user.save()
        self.profile = Profile.objects.create(
            user=self.user, username='client1', display_name='Client One',
        )
        _auth_client(self.client)
        self.trainer_user, self.trainer_profile, self.tp = _setup_trainer()

        self.programme = AsyncProgramme.objects.create(
            trainer=self.trainer_profile, title='Test Programme',
            description='A test', duration_weeks=4, is_active=True,
        )
        from .models import ProgrammeWeek
        for w in range(1, 5):
            ProgrammeWeek.objects.create(
                programme=self.programme, week_number=w,
                title=f'Week {w}', description=f'Week {w} content',
            )

    def test_list_programmes(self):
        response = self.client.get('/api/v1/sessions/programmes/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(len(response.data['data']) >= 1)

    def test_enroll_in_programme(self):
        response = self.client.post(f'/api/v1/sessions/programmes/{self.programme.id}/enroll/', format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(response.data['data']['enrolled'])

    def test_list_programme_weeks(self):
        response = self.client.get(f'/api/v1/sessions/programmes/{self.programme.id}/weeks/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data['data']), 4)

    def test_complete_week_and_check_progress(self):
        self.client.post(f'/api/v1/sessions/programmes/{self.programme.id}/enroll/', format='json')

        complete_res = self.client.post(
            f'/api/v1/sessions/programmes/{self.programme.id}/weeks/1/complete/', format='json')
        self.assertEqual(complete_res.status_code, status.HTTP_200_OK)
        self.assertEqual(complete_res.data['data']['progress_pct'], 25)

        # Complete all weeks
        for w in range(2, 5):
            self.client.post(f'/api/v1/sessions/programmes/{self.programme.id}/weeks/{w}/complete/', format='json')

        enroll = ProgrammeEnrollment.objects.get(client=self.profile, programme=self.programme)
        self.assertEqual(enroll.progress_pct, 100)

    def test_my_enrollments(self):
        self.client.post(f'/api/v1/sessions/programmes/{self.programme.id}/enroll/', format='json')
        response = self.client.get('/api/v1/sessions/my-enrollments/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(len(response.data['data']) >= 1)
