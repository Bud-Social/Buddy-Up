"""Pickup-station registration: one live application, one primary, real input checks.

The model already had the database constraints (one owner, one primary per
owner). These tests pin the *API* behaviour around them: the constraint is
moved, not 500'd; a duplicate application is refused instead of queued twice;
and coordinates/opening hours are validated rather than stored blindly.
"""

from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.marketplace.models import PickupStation, Shop, ShopMembership, StationApplication
from apps.profiles.models import Profile

STATIONS_URL = '/api/v1/marketplace/stations/'
APPLICATIONS_URL = '/api/v1/marketplace/station-applications/'


def make_profile(username):
    user = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
    return Profile.objects.create(user=user, username=username, display_name=username.title())


def client_for(profile):
    client = APIClient()
    client.force_authenticate(user=profile.user)
    return client


class StationRegistrationTestBase(TestCase):
    def setUp(self):
        self.owner = make_profile('station-owner')
        self.outsider = make_profile('station-outsider')
        self.shop = Shop.objects.create(name='Station Shop', handle='station-shop')
        ShopMembership.objects.create(shop=self.shop, profile=self.owner, role='owner')
        self.client = client_for(self.owner)

    def create_station(self, **overrides):
        return self.client.post(STATIONS_URL, {
            'shop': str(self.shop.id), 'name': 'Main Gate', 'city': 'Nairobi',
            **overrides,
        }, format='json')

    def apply(self, **overrides):
        return self.client.post(APPLICATIONS_URL, {
            'shop': str(self.shop.id), 'station_name': 'Main Gate',
            'address': 'Moi Avenue', 'city': 'Nairobi',
            'latitude': '-1.286389', 'longitude': '36.817223',
            'submit': 'true', **overrides,
        }, format='json')


class PrimaryStationTests(StationRegistrationTestBase):
    def test_a_second_primary_is_refused_with_a_clear_message(self):
        first = self.create_station(name='Gate A', is_primary=True)
        self.assertEqual(first.status_code, status.HTTP_201_CREATED, first.content)
        second = self.create_station(name='Gate B', is_primary=True)
        self.assertEqual(second.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('primary', second.json()['errors']['is_primary'][0])
        self.assertTrue(PickupStation.objects.get(name='Gate A').is_primary)
        self.assertFalse(PickupStation.objects.filter(name='Gate B').exists(),
                         'a refused create must not leave a row behind')

    def test_the_owner_can_move_the_flag_explicitly(self):
        first = self.create_station(name='Gate A', is_primary=True)
        second = self.create_station(name='Gate B')
        self.assertEqual(first.status_code, status.HTTP_201_CREATED)
        self.assertEqual(second.status_code, status.HTTP_201_CREATED, second.content)
        station_b = PickupStation.objects.get(name='Gate B')
        res = self.client.patch(
            f'{STATIONS_URL}{station_b.id}/', {'is_primary': True}, format='json')
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST,
                         'the second primary is still refused while A is primary')
        station_a = PickupStation.objects.get(name='Gate A')
        self.client.patch(
            f'{STATIONS_URL}{station_a.id}/', {'is_primary': False}, format='json')
        res = self.client.patch(
            f'{STATIONS_URL}{station_b.id}/', {'is_primary': True}, format='json')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.content)
        station_b.refresh_from_db()
        self.assertTrue(station_b.is_primary)


class StationInputValidationTests(StationRegistrationTestBase):
    def test_a_lone_latitude_is_refused(self):
        res = self.create_station(latitude='-1.28')
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('latitude', res.json()['errors'])

    def test_out_of_range_coordinates_are_refused(self):
        self.assertEqual(
            self.create_station(latitude='200', longitude='36').status_code,
            status.HTTP_400_BAD_REQUEST,
        )
        self.assertEqual(
            self.create_station(latitude='-1', longitude='999').status_code,
            status.HTTP_400_BAD_REQUEST,
        )

    def test_malformed_opening_hours_are_refused(self):
        res = self.create_station(opening_hours={'monday': {'open': '8am', 'close': '17:00'}})
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('opening_hours', res.json()['errors'])

    def test_a_blank_name_is_refused(self):
        self.assertEqual(
            self.create_station(name='  ').status_code,
            status.HTTP_400_BAD_REQUEST,
        )


class StationApplicationFlowTests(StationRegistrationTestBase):
    def test_a_submitted_application_is_not_duplicated(self):
        first = self.apply()
        self.assertEqual(first.status_code, status.HTTP_201_CREATED, first.content)
        second = self.apply(station_name='Another name')
        self.assertEqual(second.status_code, status.HTTP_409_CONFLICT)
        self.assertEqual(StationApplication.objects.count(), 1)
        self.assertEqual(
            StationApplication.objects.get().station_name, 'Main Gate',
            'the second submit must not mutate the live application',
        )

    def test_more_info_needed_is_edited_and_resubmitted(self):
        app = StationApplication.objects.create(
            shop=self.shop, submitted_by=self.owner, status='more_info_needed',
            station_name='Old name',
        )
        res = self.apply(station_name='Corrected name')
        # The endpoint keeps its existing contract: a submitted application is
        # a 201 whether the row was new or resubmitted.
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        app.refresh_from_db()
        self.assertEqual(app.station_name, 'Corrected name')
        self.assertEqual(app.status, 'submitted')
        self.assertEqual(StationApplication.objects.count(), 1)

    def test_submitting_without_a_name_is_refused(self):
        res = self.apply(station_name='   ')
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('station_name', res.json()['errors'])

    def test_the_map_picker_coordinates_are_persisted(self):
        self.apply()
        app = StationApplication.objects.get()
        self.assertEqual(float(app.latitude), -1.286389)
        self.assertEqual(float(app.longitude), 36.817223)

    def test_the_caller_can_read_their_own_application(self):
        self.apply()
        res = self.client.get(APPLICATIONS_URL, {'shop': str(self.shop.id)})
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        rows = res.json()['data']
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]['station_name'], 'Main Gate')

    def test_another_users_application_is_not_readable(self):
        StationApplication.objects.create(
            shop=self.shop, submitted_by=self.outsider, status='submitted',
            station_name='Theirs',
        )
        rows = self.client.get(APPLICATIONS_URL).json()['data']
        self.assertEqual(rows, [])

    def test_an_outsider_cannot_apply_for_the_shop(self):
        res = client_for(self.outsider).post(APPLICATIONS_URL, {
            'shop': str(self.shop.id), 'station_name': 'Sneaky',
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)
