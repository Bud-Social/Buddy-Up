"""The applications hub and the event-organiser application.

The hub is one read-only aggregate over every application a profile already
has. Two properties matter more than the exact payload: it must show *every*
kind the profile applied for, and it must never show somebody else's.
"""

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient
from rest_framework_simplejwt.tokens import RefreshToken

from apps.accounts.models import User
from apps.marketplace.creator_gates import event_gate
from apps.marketplace.models import (
    DeliveryPersonnelApplication, EventOrganiserApplication, Shop,
    ShopMembership, ShopVerificationApplication, StationApplication,
)
from apps.profiles.models import Profile

ORGANISER_URL = '/api/v1/marketplace/event-organiser-applications/'
MY_APPLICATIONS_URL = '/api/v1/marketplace/my-applications/'


def make_profile(username, is_staff=False):
    user = User.objects.create_user(
        email=f'{username}@example.com', password='TestPass123!', is_staff=is_staff,
    )
    return Profile.objects.create(user=user, username=username, display_name=username.title())


def client_for(profile):
    client = APIClient()
    refresh = RefreshToken.for_user(profile.user)
    client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
    return client


class EventOrganiserApplicationTests(TestCase):
    def setUp(self):
        self.applicant = make_profile('organiser-applicant')
        self.staff = make_profile('organiser-staff', is_staff=True)
        self.client = client_for(self.applicant)

    def test_a_draft_can_be_submitted_with_the_policy_accepted(self):
        res = self.client.post(ORGANISER_URL, {
            'org_type': 'individual', 'business_name': 'Solo Events',
            'contact_phone': '+254700000000', 'agreed_to_policy': True,
            'submit': 'true',
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        app = EventOrganiserApplication.objects.get()
        self.assertEqual(app.status, 'submitted')
        self.assertIsNotNone(app.agreed_at)
        self.assertFalse(event_gate(self.applicant).allowed, 'submitted is not approved')

    def test_submitting_without_the_policy_is_refused(self):
        res = self.client.post(ORGANISER_URL, {
            'org_type': 'individual', 'submit': 'true',
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)

    def test_the_applicant_cannot_write_review_fields(self):
        res = self.client.post(ORGANISER_URL, {
            'org_type': 'individual', 'status': 'approved',
            'reviewer_notes': 'self-approved', 'agreed_to_policy': True,
            'submit': 'true',
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.assertEqual(EventOrganiserApplication.objects.get().status, 'submitted')

    def test_staff_approval_opens_the_event_gate(self):
        app = EventOrganiserApplication.objects.create(
            profile=self.applicant, status='submitted', agreed_to_policy=True,
            agreed_at=timezone.now(),
        )
        res = client_for(self.staff).patch(
            f'{ORGANISER_URL}{app.id}/review/', {'status': 'approved'}, format='json')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.content)
        app.refresh_from_db()
        self.assertEqual(app.status, 'approved')
        self.assertEqual(app.reviewed_by, self.staff)
        self.assertTrue(event_gate(self.applicant).allowed)

    def test_non_staff_cannot_review(self):
        app = EventOrganiserApplication.objects.create(
            profile=self.applicant, status='submitted')
        res = self.client.patch(
            f'{ORGANISER_URL}{app.id}/review/', {'status': 'approved'}, format='json')
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)
        app.refresh_from_db()
        self.assertEqual(app.status, 'submitted')

    def test_a_shop_must_be_one_the_applicant_manages(self):
        shop = Shop.objects.create(name='Some Shop', handle='some-shop')
        res = self.client.post(ORGANISER_URL, {
            'org_type': 'shop', 'shop': str(shop.id), 'submit': 'true',
        }, format='json')
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)

    def test_anonymous_gets_401(self):
        self.assertEqual(
            APIClient().post(ORGANISER_URL, {}, format='json').status_code,
            status.HTTP_401_UNAUTHORIZED,
        )


class MyApplicationsHubTests(TestCase):
    def setUp(self):
        self.user = make_profile('hub-user')
        self.other = make_profile('hub-other')
        self.shop = Shop.objects.create(name='Hub Shop', handle='hub-shop')
        ShopMembership.objects.create(
            shop=self.shop, profile=self.user, role='owner')
        self.shop_app = ShopVerificationApplication.objects.create(
            shop=self.shop, submitted_by=self.user, status='approved')
        self.courier_app = DeliveryPersonnelApplication.objects.create(
            profile=self.user, status='submitted')
        self.organiser_app = EventOrganiserApplication.objects.create(
            profile=self.user, status='rejected', rejection_reason='Documents unreadable.')
        # Somebody else's rows must never leak into this list.
        other_shop = Shop.objects.create(name='Other Shop', handle='other-shop')
        ShopMembership.objects.create(shop=other_shop, profile=self.other, role='owner')
        ShopVerificationApplication.objects.create(
            shop=other_shop, submitted_by=self.other, status='submitted')

    def test_every_application_kind_is_listed(self):
        res = client_for(self.user).get(MY_APPLICATIONS_URL)
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.content)
        rows = res.json()['data']
        self.assertEqual(
            {row['kind'] for row in rows},
            {'shop_verification', 'courier', 'event_organiser'},
        )

    def test_only_own_applications_are_listed(self):
        rows = client_for(self.user).get(MY_APPLICATIONS_URL).json()['data']
        self.assertTrue(all(row['id'] != str(self.shop_app.id) or
                            row['resource'].get('shop_handle') == self.shop.handle
                            for row in rows))
        self.assertNotIn('other-shop', [row['resource'].get('shop_handle') for row in rows])

    def test_rows_carry_status_and_next_step(self):
        rows = client_for(self.user).get(MY_APPLICATIONS_URL).json()['data']
        by_kind = {row['kind']: row for row in rows}
        self.assertTrue(by_kind['shop_verification']['portal_available'])
        self.assertEqual(by_kind['shop_verification']['portal_route'],
                         '/marketplace/creator-studio')
        self.assertEqual(by_kind['event_organiser']['rejection_reason'],
                         'Documents unreadable.')
        self.assertTrue(by_kind['event_organiser']['resubmit_allowed'])
        self.assertIn('resubmit', by_kind['event_organiser']['next_step'])

    def test_a_station_application_is_listed(self):
        StationApplication.objects.create(
            shop=self.shop, submitted_by=self.user, status='under_review')
        rows = client_for(self.user).get(MY_APPLICATIONS_URL).json()['data']
        self.assertIn('station', {row['kind'] for row in rows})

    def test_anonymous_gets_401(self):
        self.assertEqual(
            APIClient().get(MY_APPLICATIONS_URL).status_code,
            status.HTTP_401_UNAUTHORIZED,
        )
