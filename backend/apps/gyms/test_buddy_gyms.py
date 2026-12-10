from datetime import date

from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient
from rest_framework_simplejwt.tokens import RefreshToken

from common.utils import hash_dob
from apps.accounts.models import User
from apps.profiles.models import Profile
from apps.messaging.models import Conversation
from apps.marketplace.models import PickupStation, StationApplication
from .models import (
    Gym, GymCommunityLink, GymMembership, GymOnlineCoach, GymService, VenueLocation,
)


def _make_profile(username, **profile_kwargs):
    user = User.objects.create_user(
        email=f'{username}@test.com', password='TestPass123!',
    )
    user.dob_hash = hash_dob(date(2000, 6, 15))
    user.email_verified = True
    user.save()
    return Profile.objects.create(
        user=user, username=username, display_name=username.title(),
        **profile_kwargs,
    )


def _client_for(profile):
    client = APIClient()
    refresh = RefreshToken.for_user(profile.user)
    client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
    return client


class BuddyGymCreateTests(TestCase):
    def setUp(self):
        self.owner = _make_profile('buddyowner')
        self.client = _client_for(self.owner)

    def _create(self, **extra):
        payload = {
            'name': 'Buddy Place',
            'handle': 'buddyplace',
            'category': 'fitness',
            'access_type': 'public',
            'subscription_type': 'free',
        }
        payload.update(extra)
        return self.client.post('/api/v1/gyms/create/', payload, format='json')

    def test_buddy_defaults_member_limit_to_10(self):
        res = self._create(gym_type='buddy')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.data)
        gym = Gym.objects.get(handle='buddyplace')
        self.assertEqual(gym.gym_type, 'buddy')
        self.assertEqual(gym.member_limit, 10)
        self.assertTrue(gym.allow_member_posts)
        self.assertEqual(res.data['data']['member_limit'], 10)
        self.assertEqual(res.data['data']['gym_type'], 'buddy')

    def test_buddy_member_limit_zero_also_defaults_to_10(self):
        res = self._create(gym_type='buddy', member_limit=0)
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.data)
        self.assertEqual(Gym.objects.get(handle='buddyplace').member_limit, 10)

    def test_buddy_member_limit_range_enforced(self):
        for bad in (1, 501):
            res = self._create(gym_type='buddy', member_limit=bad)
            self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST, res.data)
            self.assertFalse(Gym.objects.filter(handle='buddyplace').exists())

    def test_standard_defaults(self):
        res = self._create()
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.data)
        gym = Gym.objects.get(handle='buddyplace')
        self.assertEqual(gym.gym_type, 'standard')
        self.assertEqual(gym.member_limit, 0)

    def test_orm_buddy_defaults_limit_on_save(self):
        gym = Gym.objects.create(
            name='Orm Buddy', handle='ormbuddy', category='fitness',
            access_type='public', gym_type='buddy',
        )
        self.assertEqual(gym.member_limit, 10)


class BuddyJoinLimitTests(TestCase):
    def setUp(self):
        self.owner = _make_profile('joinowner')
        self.gym = Gym.objects.create(
            name='Tiny Buddy', handle='tinybuddy', category='fitness',
            access_type='public', gym_type='buddy', member_limit=2, member_count=2,
        )
        GymMembership.objects.create(gym=self.gym, member=self.owner, role='owner')
        self.member = _make_profile('joinmember')
        GymMembership.objects.create(
            gym=self.gym, member=self.member, role='member', subscription_active=True,
        )
        self.outsider = _make_profile('joinoutsider')

    def test_join_buddy_at_limit_is_403_with_friendly_message(self):
        res = _client_for(self.outsider).post(
            '/api/v1/gyms/tinybuddy/join/', format='json',
        )
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN, res.data)
        self.assertEqual(res.data['message'], 'This Buddy Gym is full (2 members).')
        self.assertFalse(GymMembership.objects.filter(
            gym=self.gym, member=self.outsider,
        ).exists())

    def test_join_buddy_below_limit_succeeds(self):
        self.gym.member_limit = 3
        self.gym.save(update_fields=['member_limit'])
        res = _client_for(self.outsider).post(
            '/api/v1/gyms/tinybuddy/join/', format='json',
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.data)
        self.assertTrue(GymMembership.objects.filter(
            gym=self.gym, member=self.outsider,
        ).exists())

    def test_default_limit_message_uses_10(self):
        gym = Gym.objects.create(
            name='Defaults Buddy', handle='defbuddy', category='fitness',
            access_type='public', gym_type='buddy', member_count=10,
        )
        GymMembership.objects.create(gym=gym, member=self.owner, role='owner')
        res = _client_for(self.outsider).post('/api/v1/gyms/defbuddy/join/', format='json')
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN, res.data)
        self.assertEqual(res.data['message'], 'This Buddy Gym is full (10 members).')


class NestedGymCreateTests(TestCase):
    def setUp(self):
        self.owner = _make_profile('nestowner')
        self.coach = _make_profile('nestcoach')
        self.client = _client_for(self.owner)
        self.conversation = Conversation.objects.create(
            is_community=True, is_group=True, group_name='Runners Club',
            created_by=self.owner,
        )
        self.conversation.participants.add(self.owner)

    def test_nested_extensions_created(self):
        res = self.client.post('/api/v1/gyms/create/', {
            'name': 'Full Gym',
            'handle': 'fullgym',
            'category': 'fitness',
            'access_type': 'public',
            'subscription_type': 'free',
            'venues': [{
                'name': 'Main Hall', 'address': '1 Way', 'city': 'Nairobi',
                'country': 'Kenya', 'latitude': '-1.292100', 'longitude': '36.821900',
            }],
            'services': [{
                'name': 'Physio', 'description': 'Stretch it out',
                'price_artifacts': {'dumbbell': 5},
                'price_currency': 'kes', 'price_amount_minor': 150000,
                'duration_minutes': 45,
            }],
            'pickup_station': {'apply': True, 'name': 'Front Desk'},
            'community_ids': [str(self.conversation.id)],
            'coach_user_ids': [str(self.coach.user_id)],
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.data)
        gym = Gym.objects.get(handle='fullgym')

        venue = VenueLocation.objects.get(gym=gym)
        self.assertEqual(venue.city, 'Nairobi')
        self.assertEqual(str(venue.latitude), '-1.292100')

        service = GymService.objects.get(gym=gym)
        self.assertEqual(service.name, 'Physio')
        self.assertEqual(service.price_currency, 'KES')
        self.assertEqual(service.price_amount_minor, 150000)
        self.assertEqual(service.duration_minutes, 45)

        application = StationApplication.objects.get(gym=gym)
        # Marketplace StationApplication vocabulary: 'submitted' = in queue.
        self.assertEqual(application.status, 'submitted')
        self.assertEqual(application.station_name, 'Front Desk')
        self.assertEqual(application.submitted_by, self.owner)

        link = GymCommunityLink.objects.get(gym=gym)
        self.assertEqual(link.community_id, self.conversation.id)
        self.assertEqual(link.status, 'pending')
        self.assertEqual(link.requested_by, self.owner)

        coach_row = GymOnlineCoach.objects.get(gym=gym)
        self.assertEqual(coach_row.coach, self.coach)
        self.assertEqual(coach_row.approval_status, 'pending')

        # Detail serializer surfaces active services + pending pickup status.
        detail = self.client.get('/api/v1/gyms/fullgym/')
        self.assertEqual(detail.status_code, status.HTTP_200_OK, detail.data)
        self.assertEqual(detail.data['data']['pickup_station_status'], 'pending')
        self.assertEqual(
            [s['name'] for s in detail.data['data']['services']], ['Physio'],
        )

    def test_buddy_create_without_nested_payload_still_works(self):
        res = self.client.post('/api/v1/gyms/create/', {
            'name': 'Plain Buddy',
            'handle': 'plainbuddy',
            'category': 'fitness',
            'access_type': 'public',
            'subscription_type': 'free',
            'gym_type': 'buddy',
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.data)
        gym = Gym.objects.get(handle='plainbuddy')
        self.assertFalse(StationApplication.objects.filter(gym=gym).exists())
        self.assertEqual(res.data['data']['pickup_station_status'], '')
        self.assertEqual(res.data['data']['services'], [])

    def test_pickup_station_active_when_station_exists(self):
        gym = Gym.objects.create(
            name='Pickup Gym', handle='pickupgym', category='fitness',
            access_type='public',
        )
        PickupStation.objects.create(gym=gym, name='Reception')
        detail = _client_for(self.owner).get('/api/v1/gyms/pickupgym/')
        self.assertEqual(detail.data['data']['pickup_station_status'], 'active')


class GymServiceCrudTests(TestCase):
    def setUp(self):
        self.owner = _make_profile('svcowner')
        self.trainer = _make_profile('svctrainer')
        self.member = _make_profile('svcmember')
        self.gym = Gym.objects.create(
            name='Service Gym', handle='servicegym', category='fitness',
            access_type='public',
        )
        GymMembership.objects.create(gym=self.gym, member=self.owner, role='owner')
        GymMembership.objects.create(gym=self.gym, member=self.trainer, role='trainer')
        GymMembership.objects.create(gym=self.gym, member=self.member, role='member')

    def test_staff_create_patch_delete_and_public_active_list(self):
        res = _client_for(self.trainer).post('/api/v1/gyms/servicegym/services/', {
            'name': 'Sauna', 'price_currency': 'USD', 'price_amount_minor': 2000,
            'duration_minutes': 30,
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.data)
        service_id = res.data['data']['id']

        # Public (member) GET sees the active service.
        res = _client_for(self.member).get('/api/v1/gyms/servicegym/services/')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.data)
        self.assertEqual([s['name'] for s in res.data['data']], ['Sauna'])

        res = _client_for(self.owner).patch(
            f'/api/v1/gyms/servicegym/services/{service_id}/',
            {'name': 'Steam Room'}, format='json',
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.data)
        self.assertEqual(res.data['data']['name'], 'Steam Room')

        # Deactivating hides it from the public list but not from staff.
        res = _client_for(self.owner).patch(
            f'/api/v1/gyms/servicegym/services/{service_id}/',
            {'is_active': False}, format='json',
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.data)
        res = _client_for(self.member).get('/api/v1/gyms/servicegym/services/')
        self.assertEqual(res.data['data'], [])
        res = _client_for(self.owner).get('/api/v1/gyms/servicegym/services/')
        self.assertEqual(len(res.data['data']), 1)

        res = _client_for(self.owner).delete(
            f'/api/v1/gyms/servicegym/services/{service_id}/',
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.data)
        self.assertFalse(GymService.objects.filter(id=service_id).exists())

    def test_plain_member_cannot_manage_services(self):
        res = _client_for(self.member).post('/api/v1/gyms/servicegym/services/', {
            'name': 'Nope',
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN, res.data)
        self.assertFalse(GymService.objects.filter(gym=self.gym).exists())


class CanPostSerializationTests(TestCase):
    def setUp(self):
        self.owner = _make_profile('cppostowner')
        self.member = _make_profile('cppostmember')
        self.trainer = _make_profile('cpposttrainer')
        self.outsider = _make_profile('cppostoutsider')
        self.gym = Gym.objects.create(
            name='Can Post Gym', handle='canpostgym', category='fitness',
            access_type='public', allow_member_posts=True,
        )
        GymMembership.objects.create(gym=self.gym, member=self.owner, role='owner')
        GymMembership.objects.create(gym=self.gym, member=self.member, role='member')
        GymMembership.objects.create(gym=self.gym, member=self.trainer, role='trainer')

    def _can_post(self, profile):
        res = _client_for(profile).get('/api/v1/gyms/canpostgym/')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.data)
        return res.data['data']['can_post']

    def test_can_post_member_nonmember_staff(self):
        self.assertTrue(self._can_post(self.member))
        self.assertFalse(self._can_post(self.outsider))
        self.assertTrue(self._can_post(self.owner))
        self.assertTrue(self._can_post(self.trainer))

    def test_can_post_member_blocked_when_member_posts_off_but_staff_keeps(self):
        self.gym.allow_member_posts = False
        self.gym.save(update_fields=['allow_member_posts'])
        self.assertFalse(self._can_post(self.member))
        self.assertTrue(self._can_post(self.owner))
        self.assertTrue(self._can_post(self.trainer))
        self.assertFalse(self._can_post(self.outsider))

    def test_can_post_anonymous_is_false(self):
        res = APIClient().get('/api/v1/gyms/canpostgym/')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.data)
        self.assertFalse(res.data['data']['can_post'])


class TierWalletPaymentTests(TestCase):
    def setUp(self):
        self.owner = _make_profile(
            'tierowner', artifact_balance={'dumbbell': 10000},
        )
        self.gym = Gym.objects.create(
            name='Tier Gym', handle='tiergym', category='fitness',
            access_type='public', location_country='US',
        )
        GymMembership.objects.create(gym=self.gym, member=self.owner, role='owner')
        self.client = _client_for(self.owner)

    def test_wallet_checkout_activates_and_debits_artifacts(self):
        res = self.client.post('/api/v1/gyms/tiergym/tier/checkout/', {
            'tier': 'midlevel', 'method': 'wallet',
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.data)
        self.assertTrue(res.data['success'], res.data)
        self.gym.refresh_from_db()
        self.owner.refresh_from_db()
        self.assertEqual(self.gym.tier, 'midlevel')
        # $12.00 at $0.10/dumbbell = 120 dumbbells.
        self.assertEqual(res.data['data']['artifacts'], {'dumbbell': 120})
        self.assertEqual(self.owner.artifact_balance.get('dumbbell'), 10000 - 120)

    def test_stored_plan_artifact_price_wins_over_conversion(self):
        # Ops-editable per-plan price: 77 barbells, not the derived
        # $12 / $0.10 = 120 dumbbells conversion.
        from apps.gyms.models import GymTierPlan

        GymTierPlan.objects.create(
            tier='midlevel', currency='USD', amount_minor=1200,
            artifact_type='barbell', artifact_quantity=77,
        )
        self.owner.artifact_balance = {
            **(self.owner.artifact_balance or {}), 'barbell': 10000,
        }
        self.owner.save(update_fields=['artifact_balance'])

        res = self.client.post('/api/v1/gyms/tiergym/tier/checkout/', {
            'tier': 'midlevel', 'method': 'wallet',
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.data)
        self.assertEqual(res.data['data']['artifacts'], {'barbell': 77})
        self.owner.refresh_from_db()
        self.assertEqual(self.owner.artifact_balance.get('barbell'), 10000 - 77)

    def test_artifacts_alias_and_insufficient_balance(self):
        res = self.client.post('/api/v1/gyms/tiergym/tier/checkout/', {
            'tier': 'executive', 'method': 'artifacts',
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.data)
        self.gym.refresh_from_db()
        self.assertEqual(self.gym.tier, 'executive')

        poor = _make_profile('tierpoor', artifact_balance={'dumbbell': 1})
        other = Gym.objects.create(
            name='Poor Gym', handle='poorgym', category='fitness',
            access_type='public', location_country='US',
        )
        GymMembership.objects.create(gym=other, member=poor, role='owner')
        res = _client_for(poor).post('/api/v1/gyms/poorgym/tier/checkout/', {
            'tier': 'midlevel', 'method': 'wallet',
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_402_PAYMENT_REQUIRED, res.data)
        other.refresh_from_db()
        self.assertEqual(other.tier, 'regular')
