from datetime import date, timedelta
from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APIClient
from rest_framework import status
from rest_framework_simplejwt.tokens import RefreshToken
from common.utils import hash_dob
from apps.accounts.models import User
from apps.profiles.models import Profile
from .models import Gym, GymCategory, GymMembership, JoinRequest, GymInvite, GymRoutinePost, GymReview, RoutineSlotEnrollment, GymCategoryPricing


class GymCrudTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.user = User.objects.create_user(email='owner@test.com', password='TestPass123!')
        self.user.dob_hash = hash_dob(date(2000, 6, 15))
        self.user.email_verified = True
        self.user.save()
        self.profile = Profile.objects.create(
            user=self.user, username='gymowner', display_name='Gym Owner',
        )
        refresh = RefreshToken.for_user(self.user)
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')

        self.cat = GymCategory.objects.create(name='fitness', display_name='Fitness', is_active=True)

    def test_create_gym(self):
        response = self.client.post('/api/v1/gyms/create/', {
            'name': 'Test Gym',
            'handle': 'testgym',
            'category': 'fitness',
            'access_type': 'public',
            'subscription_type': 'free',
            'category_ids': [self.cat.id],
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.data['data']['name'], 'Test Gym')
        self.assertTrue(Gym.objects.filter(handle='testgym').exists())

    def test_create_gym_duplicate_handle(self):
        self.client.post('/api/v1/gyms/create/', {
            'name': 'First Gym', 'handle': 'dup',
            'category': 'fitness', 'access_type': 'public', 'subscription_type': 'free',
        }, format='json')
        response = self.client.post('/api/v1/gyms/create/', {
            'name': 'Second Gym', 'handle': 'dup',
            'category': 'fitness', 'access_type': 'public', 'subscription_type': 'free',
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_check_handle_available(self):
        response = self.client.get('/api/v1/gyms/check-handle/?candidate=newhandle')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(response.data['data']['available'])

    def test_check_handle_taken(self):
        Gym.objects.create(name='Existing', handle='taken', category='fitness', access_type='public')
        response = self.client.get('/api/v1/gyms/check-handle/?candidate=taken')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertFalse(response.data['data']['available'])
        self.assertIsNotNone(response.data['data']['suggested'])

    def test_get_gym_detail(self):
        gym = Gym.objects.create(name='Detail Gym', handle='detailgym', category='fitness', access_type='public')
        GymMembership.objects.create(gym=gym, member=self.profile, role='owner')
        response = self.client.get('/api/v1/gyms/detailgym/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['data']['name'], 'Detail Gym')

    def test_update_gym(self):
        gym = Gym.objects.create(name='Update Gym', handle='updategym', category='fitness', access_type='public')
        GymMembership.objects.create(gym=gym, member=self.profile, role='owner')
        response = self.client.patch('/api/v1/gyms/updategym/', {'description': 'Updated'}, format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['data']['description'], 'Updated')

    def test_delete_gym(self):
        gym = Gym.objects.create(name='Delete Gym', handle='deletegym', category='fitness', access_type='public')
        GymMembership.objects.create(gym=gym, member=self.profile, role='owner')
        response = self.client.delete('/api/v1/gyms/deletegym/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        gym.refresh_from_db()
        self.assertTrue(gym.is_deleted)

    def test_list_gyms(self):
        Gym.objects.create(name='List Gym', handle='listgym', category='fitness', access_type='public')
        response = self.client.get('/api/v1/gyms/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(len(response.data['data']) >= 1)

    def test_list_gyms_search(self):
        Gym.objects.create(name='Searchable Gym', handle='searchgym', category='fitness', access_type='public')
        response = self.client.get('/api/v1/gyms/?q=Searchable')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(len(response.data['data']) >= 1)


class GymMembershipTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.owner_user = User.objects.create_user(email='owner@test.com', password='TestPass123!')
        self.owner_user.dob_hash = hash_dob(date(2000, 6, 15))
        self.owner_user.email_verified = True
        self.owner_user.save()
        self.owner_profile = Profile.objects.create(
            user=self.owner_user, username='gymowner', display_name='Gym Owner',
        )
        self.gym = Gym.objects.create(name='Member Gym', handle='membergym', category='fitness', access_type='public')
        GymMembership.objects.create(gym=self.gym, member=self.owner_profile, role='owner')

        self.member_user = User.objects.create_user(email='member@test.com', password='TestPass123!')
        self.member_user.dob_hash = hash_dob(date(2000, 6, 15))
        self.member_user.email_verified = True
        self.member_user.save()
        self.member_profile = Profile.objects.create(
            user=self.member_user, username='gymmember', display_name='Gym Member',
        )

    def _auth_as(self, email):
        user = User.objects.get(email=email)
        refresh = RefreshToken.for_user(user)
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')

    def test_join_public_gym(self):
        self._auth_as('member@test.com')
        response = self.client.post('/api/v1/gyms/membergym/join/', format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(GymMembership.objects.filter(gym=self.gym, member=self.member_profile).exists())

    def test_join_already_member(self):
        self._auth_as('member@test.com')
        self.client.post('/api/v1/gyms/membergym/join/', format='json')
        response = self.client.post('/api/v1/gyms/membergym/join/', format='json')
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_leave_gym(self):
        self._auth_as('member@test.com')
        self.client.post('/api/v1/gyms/membergym/join/', format='json')
        response = self.client.post('/api/v1/gyms/membergym/leave/', format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK)

    def test_list_members(self):
        self._auth_as('member@test.com')
        self.client.post('/api/v1/gyms/membergym/join/', format='json')
        self._auth_as('owner@test.com')
        response = self.client.get('/api/v1/gyms/membergym/members/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(len(response.data['data']) >= 1)

    def test_manage_member_role(self):
        self._auth_as('member@test.com')
        self.client.post('/api/v1/gyms/membergym/join/', format='json')
        self._auth_as('owner@test.com')
        response = self.client.post(f'/api/v1/gyms/membergym/members/{self.member_profile.user_id}/',
            {'role': 'moderator'}, format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK)

    def test_remove_member(self):
        self._auth_as('member@test.com')
        self.client.post('/api/v1/gyms/membergym/join/', format='json')
        self._auth_as('owner@test.com')
        response = self.client.delete(f'/api/v1/gyms/membergym/members/{self.member_profile.user_id}/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)


class GymJoinRequestTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.owner_user = User.objects.create_user(email='owner@test.com', password='TestPass123!')
        self.owner_user.dob_hash = hash_dob(date(2000, 6, 15))
        self.owner_user.email_verified = True
        self.owner_user.save()
        self.owner_profile = Profile.objects.create(
            user=self.owner_user, username='gymowner', display_name='Gym Owner',
        )
        self.gym = Gym.objects.create(name='Private Gym', handle='privategym', category='fitness', access_type='private')
        GymMembership.objects.create(gym=self.gym, member=self.owner_profile, role='owner')

        self.requester_user = User.objects.create_user(email='requester@test.com', password='TestPass123!')
        self.requester_user.dob_hash = hash_dob(date(2000, 6, 15))
        self.requester_user.email_verified = True
        self.requester_user.save()
        self.requester_profile = Profile.objects.create(
            user=self.requester_user, username='requester', display_name='Requester',
        )

    def _auth_as(self, email):
        user = User.objects.get(email=email)
        refresh = RefreshToken.for_user(user)
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')

    def test_request_to_join_private_gym(self):
        self._auth_as('requester@test.com')
        response = self.client.post('/api/v1/gyms/privategym/join/', {'message': 'Please let me in'}, format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(JoinRequest.objects.filter(gym=self.gym, requester=self.requester_profile).exists())

    def test_approve_join_request(self):
        self._auth_as('requester@test.com')
        self.client.post('/api/v1/gyms/privategym/join/', format='json')
        req = JoinRequest.objects.get(gym=self.gym, requester=self.requester_profile)

        self._auth_as('owner@test.com')
        response = self.client.patch(f'/api/v1/gyms/privategym/join-requests/{req.id}/',
            {'status': 'approved'}, format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(GymMembership.objects.filter(gym=self.gym, member=self.requester_profile).exists())

    def test_reject_join_request(self):
        self._auth_as('requester@test.com')
        self.client.post('/api/v1/gyms/privategym/join/', format='json')
        req = JoinRequest.objects.get(gym=self.gym, requester=self.requester_profile)

        self._auth_as('owner@test.com')
        response = self.client.patch(f'/api/v1/gyms/privategym/join-requests/{req.id}/',
            {'status': 'rejected'}, format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertFalse(GymMembership.objects.filter(gym=self.gym, member=self.requester_profile).exists())


class GymInviteTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.owner_user = User.objects.create_user(email='owner@test.com', password='TestPass123!')
        self.owner_user.dob_hash = hash_dob(date(2000, 6, 15))
        self.owner_user.email_verified = True
        self.owner_user.save()
        self.owner_profile = Profile.objects.create(
            user=self.owner_user, username='gymowner', display_name='Gym Owner',
        )
        self.gym = Gym.objects.create(name='Invite Gym', handle='invitegym', category='fitness', access_type='public')
        GymMembership.objects.create(gym=self.gym, member=self.owner_profile, role='owner')

        self.invited_user = User.objects.create_user(email='invited@test.com', password='TestPass123!')
        self.invited_user.dob_hash = hash_dob(date(2000, 6, 15))
        self.invited_user.email_verified = True
        self.invited_user.save()
        self.invited_profile = Profile.objects.create(
            user=self.invited_user, username='invited', display_name='Invited User',
        )

    def _auth_as(self, email):
        user = User.objects.get(email=email)
        refresh = RefreshToken.for_user(user)
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')

    def test_send_invite(self):
        self._auth_as('owner@test.com')
        response = self.client.post('/api/v1/gyms/invitegym/invite/',
            {'username': 'invited'}, format='json')
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertTrue(GymInvite.objects.filter(gym=self.gym, invited_user=self.invited_profile).exists())

    def test_accept_invite(self):
        self._auth_as('owner@test.com')
        invite_res = self.client.post('/api/v1/gyms/invitegym/invite/',
            {'username': 'invited'}, format='json')
        self.assertEqual(invite_res.status_code, status.HTTP_201_CREATED)
        # The endpoint answers with {results, sent} for multi-target invites;
        # the row itself is the durable handle.
        invite_id = GymInvite.objects.get(
            gym=self.gym, invited_user=self.invited_profile, status='pending',
        ).id

        self._auth_as('invited@test.com')
        response = self.client.post(f'/api/v1/gyms/invitegym/invites/{invite_id}/accept/', format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(GymMembership.objects.filter(gym=self.gym, member=self.invited_profile).exists())

    def test_decline_invite(self):
        self._auth_as('owner@test.com')
        invite_res = self.client.post('/api/v1/gyms/invitegym/invite/',
            {'username': 'invited'}, format='json')
        self.assertEqual(invite_res.status_code, status.HTTP_201_CREATED)
        invite_id = GymInvite.objects.get(
            gym=self.gym, invited_user=self.invited_profile, status='pending',
        ).id

        self._auth_as('invited@test.com')
        response = self.client.post(f'/api/v1/gyms/invitegym/invites/{invite_id}/decline/', format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK)


class GymRoutinePostTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.user = User.objects.create_user(email='owner@test.com', password='TestPass123!')
        self.user.dob_hash = hash_dob(date(2000, 6, 15))
        self.user.email_verified = True
        self.user.save()
        self.profile = Profile.objects.create(
            user=self.user, username='gymowner', display_name='Gym Owner',
        )
        self.gym = Gym.objects.create(name='Schedule Gym', handle='schedulegym', category='fitness', access_type='public')
        GymMembership.objects.create(gym=self.gym, member=self.profile, role='owner')

        refresh = RefreshToken.for_user(self.user)
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')

    def test_create_routine_post(self):
        response = self.client.post('/api/v1/gyms/schedulegym/routine-posts/', {
            'title': 'Morning Yoga',
            'activity_type': 'yoga',
            'location_mode': 'in_house',
            'start_time': (timezone.now() + timedelta(days=1)).isoformat(),
            'end_time': (timezone.now() + timedelta(days=1, hours=1)).isoformat(),
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertTrue(GymRoutinePost.objects.filter(gym=self.gym, title='Morning Yoga').exists())

    def test_list_routine_posts(self):
        GymRoutinePost.objects.create(
            gym=self.gym, author=self.profile, title='Test Class',
            activity_type='yoga', location_mode='in_house',
        )
        response = self.client.get('/api/v1/gyms/schedulegym/routine-posts/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(len(response.data['data']) >= 1)

    def test_update_routine_post(self):
        post = GymRoutinePost.objects.create(
            gym=self.gym, author=self.profile, title='Original',
            activity_type='yoga', location_mode='in_house',
        )
        response = self.client.patch(f'/api/v1/gyms/schedulegym/routine-posts/{post.id}/',
            {'title': 'Updated Title'}, format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['data']['title'], 'Updated Title')

    def test_delete_routine_post(self):
        post = GymRoutinePost.objects.create(
            gym=self.gym, author=self.profile, title='To Delete',
            activity_type='yoga', location_mode='in_house',
        )
        response = self.client.delete(f'/api/v1/gyms/schedulegym/routine-posts/{post.id}/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertFalse(GymRoutinePost.objects.filter(id=post.id).exists())

    def test_enroll_in_routine_post(self):
        post = GymRoutinePost.objects.create(
            gym=self.gym, author=self.profile, title='Enroll Class',
            activity_type='yoga', location_mode='in_house', max_slots=10,
        )
        response = self.client.post(f'/api/v1/gyms/schedulegym/routine-posts/{post.id}/enroll/', format='json')
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertTrue(RoutineSlotEnrollment.objects.filter(routine_post=post, member=self.profile).exists())

    def test_unenroll_from_routine_post(self):
        post = GymRoutinePost.objects.create(
            gym=self.gym, author=self.profile, title='Unenroll Class',
            activity_type='yoga', location_mode='in_house',
        )
        self.client.post(f'/api/v1/gyms/schedulegym/routine-posts/{post.id}/enroll/', format='json')
        response = self.client.delete(f'/api/v1/gyms/schedulegym/routine-posts/{post.id}/enroll/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)


class GymReviewTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.owner_user = User.objects.create_user(email='owner@test.com', password='TestPass123!')
        self.owner_user.dob_hash = hash_dob(date(2000, 6, 15))
        self.owner_user.email_verified = True
        self.owner_user.save()
        self.owner_profile = Profile.objects.create(
            user=self.owner_user, username='gymowner', display_name='Gym Owner',
        )
        self.gym = Gym.objects.create(name='Review Gym', handle='reviewgym', category='fitness', access_type='public')
        GymMembership.objects.create(gym=self.gym, member=self.owner_profile, role='owner')

        self.member_user = User.objects.create_user(email='member@test.com', password='TestPass123!')
        self.member_user.dob_hash = hash_dob(date(2000, 6, 15))
        self.member_user.email_verified = True
        self.member_user.save()
        self.member_profile = Profile.objects.create(
            user=self.member_user, username='reviewer', display_name='Reviewer',
        )
        GymMembership.objects.create(gym=self.gym, member=self.member_profile, role='member')

    def _auth_as(self, email):
        user = User.objects.get(email=email)
        refresh = RefreshToken.for_user(user)
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')

    def test_create_review(self):
        self._auth_as('member@test.com')
        response = self.client.post('/api/v1/gyms/reviewgym/reviews/', {
            'rating': 5, 'comment': 'Great gym!',
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertTrue(GymReview.objects.filter(gym=self.gym, reviewer=self.member_profile).exists())

    def test_list_reviews(self):
        GymReview.objects.create(
            gym=self.gym, reviewer=self.member_profile, rating=4, comment='Nice',
        )
        self._auth_as('member@test.com')
        response = self.client.get('/api/v1/gyms/reviewgym/reviews/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(len(response.data['data']) >= 1)

    def test_reply_to_review(self):
        self._auth_as('member@test.com')
        review_res = self.client.post('/api/v1/gyms/reviewgym/reviews/', {
            'rating': 4, 'comment': 'Good',
        }, format='json')
        review_id = review_res.data['data']['id']

        self._auth_as('owner@test.com')
        response = self.client.post(f'/api/v1/gyms/reviewgym/reviews/{review_id}/reply/',
            {'reply_text': 'Thank you!'}, format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['data']['reply_text'], 'Thank you!')


class GymDonationTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.user = User.objects.create_user(email='member@test.com', password='TestPass123!')
        self.user.dob_hash = hash_dob(date(2000, 6, 15))
        self.user.email_verified = True
        self.user.save()
        self.profile = Profile.objects.create(
            user=self.user, username='donor', display_name='Donor',
            artifact_balance={'dumbbell': 100},
        )
        self.gym = Gym.objects.create(name='Donation Gym', handle='donationgym',
                                       category='fitness', access_type='public', is_donations_enabled=True)
        GymMembership.objects.create(gym=self.gym, member=self.profile, role='member')

        refresh = RefreshToken.for_user(self.user)
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')

    def test_donate_artifacts(self):
        response = self.client.post('/api/v1/gyms/donationgym/donate/', {
            'artifact_type': 'dumbbell', 'quantity': 10, 'message': 'Keep it up!',
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.profile.refresh_from_db()
        self.assertEqual(self.profile.artifact_balance.get('dumbbell', 0), 90)

    def test_donate_insufficient_balance(self):
        response = self.client.post('/api/v1/gyms/donationgym/donate/', {
            'artifact_type': 'dumbbell', 'quantity': 999, 'message': '',
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_402_PAYMENT_REQUIRED)



class GymDiscoveryFilterTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.user = User.objects.create_user(email='finder@test.com', password='TestPass123!')
        self.user.dob_hash = hash_dob(date(2000, 6, 15))
        self.user.email_verified = True
        self.user.save()
        self.profile = Profile.objects.create(
            user=self.user, username='gymfinder', display_name='Gym Finder',
        )
        refresh = RefreshToken.for_user(self.user)
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')

        from .models import VenueLocation
        self.physical = Gym.objects.create(
            name='Nairobi Iron House', handle='nairobi-iron', category='fitness',
            access_type='public', is_verified=True,
            location_city='Nairobi', location_country='Kenya',
        )
        VenueLocation.objects.create(
            gym=self.physical, name='Main floor', city='Nairobi', country='Kenya',
            latitude='-1.292100', longitude='36.821900', is_primary=True, is_active=True,
        )
        GymReview.objects.create(gym=self.physical, reviewer=self.profile, rating=5)

        self.virtual = Gym.objects.create(
            name='Cloud Strength Club', handle='cloud-strength', category='fitness',
            access_type='public',
        )
        GymRoutinePost.objects.create(
            gym=self.virtual, author=self.profile, title='Online HIIT',
            activity_type='hiit', location_mode='online',
        )

        self.hybrid = Gym.objects.create(
            name='Hybrid Athletics', handle='hybrid-athletics', category='fitness',
            access_type='public', location_city='Nairobi', location_country='Kenya',
        )
        VenueLocation.objects.create(
            gym=self.hybrid, name='Westlands branch', city='Nairobi', country='Kenya',
            latitude='-1.263400', longitude='36.802800', is_active=True,
        )
        GymRoutinePost.objects.create(
            gym=self.hybrid, author=self.profile, title='Hybrid strength',
            activity_type='strength', location_mode='hybrid',
        )

        self.far = Gym.objects.create(
            name='Lagos Lift Lab', handle='lagos-lift', category='fitness',
            access_type='public', location_city='Lagos', location_country='Nigeria',
        )
        VenueLocation.objects.create(
            gym=self.far, name='Ikeja branch', city='Lagos', country='Nigeria',
            latitude='6.524400', longitude='3.379200', is_active=True,
        )

    def _handles(self, params):
        res = self.client.get('/api/v1/gyms/', params)
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        return [g['handle'] for g in res.json()['data']]

    def test_delivery_virtual_includes_hybrid(self):
        handles = self._handles({'delivery': 'virtual'})
        self.assertIn('cloud-strength', handles)
        self.assertIn('hybrid-athletics', handles)
        self.assertNotIn('nairobi-iron', handles)

    def test_delivery_hybrid_requires_both(self):
        self.assertEqual(set(self._handles({'delivery': 'hybrid'})), {'hybrid-athletics'})

    def test_verified_only(self):
        self.assertEqual(set(self._handles({'verified': 'true'})), {'nairobi-iron'})

    def test_min_rating(self):
        self.assertEqual(set(self._handles({'min_rating': '4'})), {'nairobi-iron'})

    def test_nearby_nairobi(self):
        handles = self._handles({'lat': '-1.2921', 'lng': '36.8219', 'radius_km': '50'})
        self.assertIn('nairobi-iron', handles)
        self.assertIn('hybrid-athletics', handles)
        self.assertNotIn('lagos-lift', handles)
        self.assertNotIn('cloud-strength', handles)

    def test_city_country_filters(self):
        self.assertIn('lagos-lift', self._handles({'city': 'Lagos'}))
        self.assertNotIn('lagos-lift', self._handles({'country': 'Kenya'}))

    def test_delivery_modes_exposed(self):
        res = self.client.get('/api/v1/gyms/', {'q': 'Hybrid Athletics'})
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        modes = res.json()['data'][0]['delivery_modes']
        self.assertIn('physical', modes)
        self.assertIn('virtual', modes)
        self.assertIn('hybrid', modes)


def _make_profile(username):
    user = User.objects.create_user(email=f'{username}@test.com', password='TestPass123!')
    user.dob_hash = hash_dob(date(2000, 6, 15))
    user.email_verified = True
    user.save()
    return Profile.objects.create(
        user=user, username=username, display_name=username.title(),
    )


class GymRosterPrivacyTests(TestCase):
    """Owner/reviewer rosters are member-only for private gyms; counts stay public."""

    def setUp(self):
        self.owner = _make_profile('rosterowner')
        self.co_owner = _make_profile('rosterco')
        self.member = _make_profile('rostermember')
        self.outsider = _make_profile('rosteroutsider')

        self.private = Gym.objects.create(
            name='Roster Private', handle='roster-private', category='fitness',
            access_type='private', member_count=3,
        )
        GymMembership.objects.create(gym=self.private, member=self.owner, role='owner')
        GymMembership.objects.create(gym=self.private, member=self.co_owner, role='co_owner')
        GymMembership.objects.create(
            gym=self.private, member=self.member, role='member', subscription_active=True,
        )
        GymReview.objects.create(gym=self.private, reviewer=self.member, rating=5, comment='ok')

        self.public = Gym.objects.create(
            name='Roster Public', handle='roster-public', category='fitness',
            access_type='public', member_count=2,
        )
        GymMembership.objects.create(gym=self.public, member=self.owner, role='owner')
        GymMembership.objects.create(
            gym=self.public, member=self.member, role='member', subscription_active=True,
        )
        GymReview.objects.create(gym=self.public, reviewer=self.member, rating=4, comment='ok')

        self.secret = Gym.objects.create(
            name='Roster Secret', handle='roster-secret', category='fitness',
            access_type='secret', member_count=1,
        )
        GymMembership.objects.create(
            gym=self.secret, member=self.owner, role='owner', subscription_active=True,
        )

    def _detail(self, handle, profile=None):
        client = APIClient()
        if profile is not None:
            client.force_authenticate(profile.user)
        res = client.get(f'/api/v1/gyms/{handle}/')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.data)
        return res.data['data']

    def _list_item(self, handle, profile=None):
        client = APIClient()
        if profile is not None:
            client.force_authenticate(profile.user)
        gym = Gym.objects.get(handle=handle)
        res = client.get('/api/v1/gyms/', {'q': gym.name})
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        items = [g for g in res.json()['data'] if g['handle'] == handle]
        self.assertEqual(len(items), 1, items)
        return items[0]

    def test_non_member_sees_no_owners_or_reviewers_on_private_gym(self):
        data = self._detail('roster-private', self.outsider)
        self.assertEqual(data['owner_data'], [])
        self.assertEqual(data['recent_reviewers'], [])
        self.assertFalse(data['is_member'])

    def test_anonymous_sees_no_owners_or_reviewers_on_private_gym(self):
        data = self._detail('roster-private')
        self.assertEqual(data['owner_data'], [])
        self.assertEqual(data['recent_reviewers'], [])

    def test_non_member_still_sees_member_count_on_private_gym(self):
        self.assertEqual(self._detail('roster-private', self.outsider)['member_count'], 3)
        self.assertEqual(self._detail('roster-private')['member_count'], 3)

    def test_member_sees_owners_and_reviewers_on_private_gym(self):
        data = self._detail('roster-private', self.member)
        self.assertEqual(
            {o['username'] for o in data['owner_data']}, {'rosterowner', 'rosterco'},
        )
        self.assertEqual([r['username'] for r in data['recent_reviewers']], ['rostermember'])

    def test_inactive_membership_does_not_unlock_private_roster(self):
        lapsed = _make_profile('rosterlapsed')
        GymMembership.objects.create(
            gym=self.private, member=lapsed, role='member', subscription_active=False,
        )
        data = self._detail('roster-private', lapsed)
        self.assertEqual(data['owner_data'], [])
        self.assertEqual(data['recent_reviewers'], [])

    def test_secret_gym_is_404_for_non_member_and_rostered_for_member(self):
        # Detail view 404s secret gyms for non-members (pre-existing), and the
        # serializer hides the roster from anyone who isn't an active member.
        for profile in (None, self.outsider, self.member):
            client = APIClient()
            if profile is not None:
                client.force_authenticate(profile.user)
            res = client.get('/api/v1/gyms/roster-secret/')
            self.assertEqual(res.status_code, status.HTTP_404_NOT_FOUND, res.data)
        owner_view = self._detail('roster-secret', self.owner)
        self.assertEqual([o['username'] for o in owner_view['owner_data']], ['rosterowner'])

    def test_list_endpoint_hides_owners_and_reviewers_for_private_gyms(self):
        item = self._list_item('roster-private', self.outsider)
        self.assertEqual(item['owner_data'], [])
        self.assertEqual(item['recent_reviewers'], [])
        self.assertEqual(item['member_count'], 3)

    def test_public_gym_roster_visible_to_non_member_and_member(self):
        for profile in (self.outsider, self.member, None):
            data = self._detail('roster-public', profile)
            self.assertEqual([o['username'] for o in data['owner_data']], ['rosterowner'])
            self.assertEqual([r['username'] for r in data['recent_reviewers']], ['rostermember'])
            self.assertEqual(data['member_count'], 2)
        item = self._list_item('roster-public', self.outsider)
        self.assertEqual([o['username'] for o in item['owner_data']], ['rosterowner'])
        self.assertEqual(item['member_count'], 2)


class GymAuthorityNotificationTests(TestCase):
    """A change to someone's standing at a gym must reach them.

    These paths wrote the row and announced nothing, so a demotion left the
    member still showing a moderator badge while holding none of the powers.
    """

    def setUp(self):
        from apps.notifications.models import Notification

        self.Notification = Notification
        self.client = APIClient()
        self.owner_user = User.objects.create_user(email='owner@t.com', password='TestPass123!')
        self.owner_user.dob_hash = hash_dob(date(2000, 6, 15))
        self.owner_user.email_verified = True
        self.owner_user.save()
        self.owner_profile = Profile.objects.create(
            user=self.owner_user, username='gymowner', display_name='Gym Owner',
        )
        self.gym = Gym.objects.create(
            name='Notify Gym', handle='notifygym', category='fitness', access_type='private',
        )
        GymMembership.objects.create(gym=self.gym, member=self.owner_profile, role='owner')

        self.member_user = User.objects.create_user(email='member@t.com', password='TestPass123!')
        self.member_user.dob_hash = hash_dob(date(2000, 6, 15))
        self.member_user.email_verified = True
        self.member_user.save()
        self.member_profile = Profile.objects.create(
            user=self.member_user, username='gymmember', display_name='Gym Member',
        )
        self.membership = GymMembership.objects.create(
            gym=self.gym, member=self.member_profile, role='member',
        )

    def _auth_as_owner(self):
        refresh = RefreshToken.for_user(self.owner_user)
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')

    def _notes(self, notification_type):
        return list(self.Notification.objects.filter(
            recipient=self.member_profile, notification_type=notification_type,
        ))

    def test_promotion_notifies_with_the_previous_role(self):
        self._auth_as_owner()
        response = self.client.post(
            f'/api/v1/gyms/notifygym/members/{self.member_profile.user_id}/',
            {'role': 'moderator'}, format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)

        notes = self._notes('gym_role_changed')
        self.assertEqual(len(notes), 1, [n.title for n in notes])
        self.assertEqual(notes[0].metadata['previous_role'], 'member')
        self.assertEqual(notes[0].metadata['new_role'], 'moderator')
        self.assertEqual(notes[0].metadata['gym_handle'], 'notifygym')
        self.assertIn('moderator', notes[0].title.lower())

    def test_demotion_notifies_too(self):
        self.membership.role = 'moderator'
        self.membership.save(update_fields=['role'])

        self._auth_as_owner()
        self.client.post(
            f'/api/v1/gyms/notifygym/members/{self.member_profile.user_id}/',
            {'role': 'member'}, format='json',
        )

        notes = self._notes('gym_role_changed')
        self.assertEqual(len(notes), 1)
        self.assertEqual(notes[0].metadata['previous_role'], 'moderator')
        self.assertEqual(notes[0].metadata['new_role'], 'member')

    def test_removal_notifies(self):
        self._auth_as_owner()
        response = self.client.delete(
            f'/api/v1/gyms/notifygym/members/{self.member_profile.user_id}/',
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)

        notes = self._notes('gym_removed')
        self.assertEqual(len(notes), 1, [n.title for n in notes])
        self.assertEqual(notes[0].metadata['gym_handle'], 'notifygym')

    def test_an_owner_cannot_be_demoted(self):
        """Regression: the removal path refused owners but the role-change path
        did not, so a moderator could demote the owner -- who then could not
        restore themselves."""
        self._auth_as_owner()
        response = self.client.post(
            f'/api/v1/gyms/notifygym/members/{self.owner_profile.user_id}/',
            {'role': 'member'}, format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(
            GymMembership.objects.get(gym=self.gym, member=self.owner_profile).role, 'owner',
        )
        self.assertEqual(self._notes('gym_role_changed'), [])

    def test_a_moderator_cannot_demote_the_owner(self):
        mod_user = User.objects.create_user(email='mod@t.com', password='TestPass123!')
        mod_user.dob_hash = hash_dob(date(2000, 6, 15))
        mod_user.email_verified = True
        mod_user.save()
        mod_profile = Profile.objects.create(
            user=mod_user, username='gymmod', display_name='Gym Mod',
        )
        GymMembership.objects.create(gym=self.gym, member=mod_profile, role='moderator')

        refresh = RefreshToken.for_user(mod_user)
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
        response = self.client.post(
            f'/api/v1/gyms/notifygym/members/{self.owner_profile.user_id}/',
            {'role': 'member'}, format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(
            GymMembership.objects.get(gym=self.gym, member=self.owner_profile).role, 'owner',
        )

    def test_approving_a_join_request_notifies_the_applicant(self):
        JoinRequest.objects.create(
            gym=self.gym, requester=self.member_profile, status='pending',
        )
        request_row = JoinRequest.objects.get()

        self._auth_as_owner()
        response = self.client.patch(
            f'/api/v1/gyms/notifygym/join-requests/{request_row.id}/',
            {'status': 'approved'}, format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)

        notes = self._notes('gym_joined')
        self.assertEqual(len(notes), 1, [n.title for n in notes])
        self.assertIn('Notify Gym', notes[0].title)

    def test_rejecting_a_join_request_sends_no_membership_notice(self):
        JoinRequest.objects.create(
            gym=self.gym, requester=self.member_profile, status='pending',
        )
        request_row = JoinRequest.objects.get()

        self._auth_as_owner()
        self.client.patch(
            f'/api/v1/gyms/notifygym/join-requests/{request_row.id}/',
            {'status': 'rejected', 'reason': 'Full for now'}, format='json',
        )

        self.assertEqual(self._notes('gym_joined'), [])


class GymRoutinePostModerationTests(TestCase):
    """Who may delete a schedule post somebody else wrote.

    PATCH has always let owner / co-owner / trainer / moderator edit anyone's
    post. DELETE was narrower -- author, owner or co-owner only -- so a
    moderator could rewrite a member's class listing and then had no way to take
    it down. Trainer deliberately keeps edit-without-delete.
    """

    URL = '/api/v1/gyms/schedulegym/routine-posts/'

    def setUp(self):
        self.client = APIClient()
        self.gym = Gym.objects.create(
            name='Moderated Schedule', handle='schedulegym',
            category='fitness', access_type='public',
        )

        def make(username, role):
            user = User.objects.create_user(
                email=f'{username}@test.com', password='TestPass123!')
            user.dob_hash = hash_dob(date(2000, 6, 15))
            user.email_verified = True
            user.save()
            profile = Profile.objects.create(
                user=user, username=username, display_name=username.title())
            GymMembership.objects.create(gym=self.gym, member=profile, role=role)
            return user

        self.author_user = make('author', 'trainer')
        self.author = Profile.objects.get(username='author')
        make('schedowner', 'owner')
        make('schedcoowner', 'co_owner')
        make('schedmod', 'moderator')
        make('schedtrainer', 'trainer')
        make('schedplain', 'member')
        self.plain = Profile.objects.get(username='schedplain')

    def _auth(self, username):
        # `username` lives on Profile; the User is keyed by email.
        user = User.objects.get(email=f'{username}@test.com')
        refresh = RefreshToken.for_user(user)
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
        return user

    def _post(self, author=None):
        return GymRoutinePost.objects.create(
            gym=self.gym, author=author or self.plain, title='Someone elses class',
            activity_type='yoga', location_mode='in_house',
        )

    def _delete(self, post):
        return self.client.delete(f'{self.URL}{post.id}/')

    def test_moderator_can_delete_someone_elses_post(self):
        self._auth('schedmod')
        post = self._post()
        self.assertEqual(self._delete(post).status_code, status.HTTP_200_OK)
        self.assertFalse(GymRoutinePost.objects.filter(id=post.id).exists())

    def test_owner_and_co_owner_can_delete_someone_elses_post(self):
        for username in ('schedowner', 'schedcoowner'):
            with self.subTest(username=username):
                post = self._post()
                self._auth(username)
                self.assertEqual(self._delete(post).status_code, status.HTTP_200_OK)

    def test_a_plain_member_cannot_delete_someone_elses_post(self):
        self._auth('schedplain')
        post = self._post(author=self.author)
        # 404, not 403: the caller holds no partner-staff membership at all, so
        # the lookup never resolves. Answering 403 would confirm that the post
        # exists to someone with no business knowing either way.
        self.assertEqual(self._delete(post).status_code, status.HTTP_404_NOT_FOUND)
        self.assertTrue(GymRoutinePost.objects.filter(id=post.id).exists())

    def test_an_author_can_delete_their_own_post(self):
        self._auth('author')
        post = self._post(author=self.author)
        self.assertEqual(self._delete(post).status_code, status.HTTP_200_OK)

    def test_a_trainer_edits_but_does_not_delete(self):
        """The one asymmetry that is deliberate rather than a drift."""
        post = self._post()
        self._auth('schedtrainer')

        patched = self.client.patch(
            f'{self.URL}{post.id}/', {'title': 'Rewritten'}, format='json')
        self.assertEqual(patched.status_code, status.HTTP_200_OK)

        self.assertEqual(self._delete(post).status_code, status.HTTP_403_FORBIDDEN)

    def test_gym_authority_does_not_reach_another_gyms_post(self):
        other = Gym.objects.create(
            name='Other', handle='othergym', category='fitness', access_type='public')
        GymRoutinePost.objects.create(
            gym=other, author=self.plain, title='Elsewhere',
            activity_type='yoga', location_mode='in_house')
        self._auth('schedowner')
        response = self.client.delete(f'{self.URL}{GymRoutinePost.objects.get(gym=other).id}/')
        self.assertEqual(response.status_code, status.HTTP_404_NOT_FOUND)


class GymPricingCreationTests(TestCase):
    """The Phase A pricing path: paid subscription + per-category pricing rows."""

    def setUp(self):
        self.client = APIClient()
        self.user = User.objects.create_user(email='pricing@test.com', password='TestPass123!')
        self.user.dob_hash = hash_dob(date(1995, 6, 15))
        self.user.email_verified = True
        self.user.save()
        Profile.objects.create(user=self.user, username='pricingowner', display_name='Pricing Owner')
        refresh = RefreshToken.for_user(self.user)
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
        self.cat = GymCategory.objects.create(name='strength', display_name='Strength', is_active=True)

    def test_paid_subscription_with_category_pricing_creates_rows(self):
        response = self.client.post('/api/v1/gyms/create/', {
            'name': 'Pricing Gym',
            'handle': 'pricinggym',
            'category': 'strength',
            'access_type': 'public',
            'subscription_type': 'paid',
            'category_ids': [self.cat.id],
            'category_pricing': [
                {'category': self.cat.id, 'fee_per_month': '25.00', 'is_free': False},
            ],
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        gym = Gym.objects.get(handle='pricinggym')
        self.assertTrue(
            GymCategoryPricing.objects.filter(gym=gym, category=self.cat).exists(),
        )

    def test_pricing_entry_with_no_fees_and_not_free_is_rejected(self):
        response = self.client.post('/api/v1/gyms/create/', {
            'name': 'Pricing Gym Two',
            'handle': 'pricinggymtwo',
            'category': 'strength',
            'access_type': 'public',
            'subscription_type': 'paid',
            'category_ids': [self.cat.id],
            'category_pricing': [
                {'category': self.cat.id, 'is_free': False},
            ],
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)


class GymMediaUploadTests(TestCase):
    """Videos must not go through the image storage.

    Cloudinary uploads video bytes as images unless the video storage is used,
    so a short MP4 used to come back as an opaque 500 from the gallery upload.
    """

    def setUp(self):
        from unittest import mock
        self.mock = mock
        self.client = APIClient()
        self.user = User.objects.create_user(email='media@t.com', password='TestPass123!')
        self.user.dob_hash = hash_dob(date(2000, 6, 15))
        self.user.email_verified = True
        self.user.save()
        self.profile = Profile.objects.create(user=self.user, username='mediaowner', display_name='Media Owner')
        self.gym = Gym.objects.create(name='Media Gym', handle='mediagym', category='fitness', access_type='public')
        GymMembership.objects.create(gym=self.gym, member=self.profile, role='owner')
        refresh = RefreshToken.for_user(self.user)
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')

    def _upload(self, kind, filename, content, content_type):
        from django.core.files.uploadedfile import SimpleUploadedFile
        payload = {'kind': kind, 'file': SimpleUploadedFile(filename, content, content_type=content_type)}
        return self.client.post('/api/v1/gyms/mediagym/media/', payload, format='multipart')

    def test_photo_uploads_with_default_storage(self):
        response = self._upload('photo', 'shot.jpg', b'\xff\xd8\xff\xe0fake', 'image/jpeg')
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.data['data'][0]['kind'], 'photo')

    def test_video_uploads_route_to_video_storage(self):
        fake_storage = self.mock.Mock()
        fake_storage.save.return_value = 'gyms/x/media/clip.mp4'
        fake_storage.url.side_effect = lambda name: f'https://cdn.example.com/{name}'

        with (
            self.mock.patch('django.conf.settings.CLOUDINARY_CLOUD_NAME', 'testcloud'),
            self.mock.patch('django.conf.settings.CLOUDINARY_API_KEY', 'key'),
            self.mock.patch('cloudinary_storage.storage.VideoMediaCloudinaryStorage',
                            return_value=fake_storage),
        ):
            response = self._upload('video', 'clip.mp4', b'\x00\x00\x00\x18ftyp', 'video/mp4')

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.data['data'][0]['kind'], 'video')
        fake_storage.save.assert_called_once()
