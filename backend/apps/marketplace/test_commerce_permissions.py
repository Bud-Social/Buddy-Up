"""Who is allowed to publish what, on the server.

The marketplace used to answer this differently in every view. ``creator_gates``
is now the one answer, and these tests pin it at two levels:

  * the gate functions, so each rule is legible on its own; and
  * **the create endpoints**, which is the part that actually matters. A gate
    that is correct but not wired to the view is worth nothing, so every allow
    row is proved by a real POST as well as an allowed gate.

The matrix:

    | caller                                   | meal plan | programme | product | event |
    |------------------------------------------|-----------|-----------|---------|-------|
    | verified practitioner                    | yes       | yes       | no      | app   |
    | verified trainer / coach / therapist     | no        | yes       | no      | app   |
    | gym owner, gym verified + practitioner   | yes       | yes       | no      | app   |
    | gym owner, gym verified, no practitioner | no (CTA)  | yes       | no      | app   |
    | gym owner, gym unverified                | no        | no        | no      | app   |
    | shop owner / manager                     | no        | no        | yes     | app   |
    | approved event organiser                 | no        | no        | no      | yes   |

    "app" = only with an approved EventOrganiserApplication. Being a shop or gym
    owner is not the same as being an organiser.

``role`` alone never grants anything -- it was client-declared at registration,
so every grant is a conjunction of the role *and* the verification status that
certifies it.
"""

from datetime import timedelta

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient
from rest_framework_simplejwt.tokens import RefreshToken

from apps.accounts.models import User
from apps.gyms.models import Gym, GymMembership
from apps.marketplace.creator_gates import (
    event_gate, meal_plan_gate, product_gate, programme_gate,
)
from apps.marketplace.models import (
    CreatorPayoutSetup, EventOrganiserApplication, MarketplaceEvent, MealPlan,
    Product, Shop, ShopMembership, TrainingProgramme,
)
from apps.profiles.models import Profile

MEAL_PLANS_URL = '/api/v1/marketplace/meal-plans/'
PROGRAMMES_URL = '/api/v1/marketplace/programmes/'
PRODUCTS_URL = '/api/v1/marketplace/products/'
EVENTS_URL = '/api/v1/marketplace/events/'


def make_profile(username, role='user', verification_status='none'):
    user = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
    return Profile.objects.create(
        user=user, username=username, display_name=username.title(),
        role=role, verification_status=verification_status,
    )


def client_for(profile, **kwargs):
    client = APIClient(**kwargs)
    refresh = RefreshToken.for_user(profile.user)
    client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
    return client


def make_shop(handle, *, verified=True):
    return Shop.objects.create(
        name=handle.title(), handle=handle,
        verification_status='verified' if verified else 'pending',
    )


def ready_to_publish(profile):
    """The shop-readiness preconditions, independent of the role rule."""
    CreatorPayoutSetup.objects.create(
        profile=profile, setup_status='ready', is_verified=True,
        terms_accepted_at=timezone.now(),
    )


def make_gym(handle, *, verified=True):
    return Gym.objects.create(
        name=handle.title(), handle=handle, category='fitness',
        access_type='public', is_verified=verified,
    )


def add_practitioner(gym, username='gym-practitioner'):
    practitioner = make_profile(username, 'practitioner', 'practitioner')
    GymMembership.objects.create(
        gym=gym, member=practitioner, role='practitioner', subscription_active=True,
    )
    return practitioner


def approve_organiser(profile):
    return EventOrganiserApplication.objects.create(
        profile=profile, status='approved', agreed_to_policy=True,
        agreed_at=timezone.now(), reviewed_at=timezone.now(),
    )


def meal_plan_payload(**overrides):
    return {'title': 'Lean Bulk', 'diet_type': 'high_protein', **overrides}


def programme_payload(**overrides):
    return {'title': 'Foundations', 'category': 'strength', **overrides}


def product_payload(**overrides):
    return {
        'name': 'Whey Isolate', 'brand': 'Iron Temple', 'category': 'gear',
        'affiliate_url': 'https://example.test/whey',
        **overrides,
    }


def event_payload(**overrides):
    start = timezone.now() + timedelta(days=7)
    return {
        'title': 'Distribution Masterclass',
        'start_datetime': start.isoformat(),
        'end_datetime': (start + timedelta(hours=2)).isoformat(),
        **overrides,
    }


class CommercePermissionTestBase(TestCase):
    """Every persona the matrix names, built once."""

    def setUp(self):
        self.trainer = make_profile('permstrainer', 'trainer', 'trainer')
        self.coach = make_profile('permscoach', 'coach', 'coach')
        self.practitioner = make_profile('permspractitioner', 'practitioner', 'practitioner')
        self.unverified_trainer = make_profile('permsunverified', 'trainer', 'none')
        self.unverified_practitioner = make_profile('permsunverprac', 'practitioner', 'none')
        self.distributor = make_profile('permsdistributor', 'distributor', 'distributor')
        self.plain = make_profile('permsplain')
        self.organiser = make_profile('permsorganiser')
        approve_organiser(self.organiser)
        self.pending_organiser = make_profile('permspendingorg')
        EventOrganiserApplication.objects.create(
            profile=self.pending_organiser, status='submitted',
            agreed_to_policy=True, agreed_at=timezone.now(),
        )

        # A verified gym that actually has a verified practitioner on staff.
        self.gym = make_gym('perms-gym')
        add_practitioner(self.gym, 'permsgymprac')
        self.gym_owner = make_profile('permsgymowner')
        GymMembership.objects.create(gym=self.gym, member=self.gym_owner, role='owner')
        self.gym_co_owner = make_profile('permsgymcoowner')
        GymMembership.objects.create(gym=self.gym, member=self.gym_co_owner, role='co_owner')
        self.gym_member = make_profile('permsgymmember')
        GymMembership.objects.create(gym=self.gym, member=self.gym_member, role='member')

        # Verified, but nobody qualified behind the nutrition counter.
        self.unstaffed_gym = make_gym('perms-unstaffed-gym')
        self.unstaffed_owner = make_profile('permsunstaffedowner')
        GymMembership.objects.create(
            gym=self.unstaffed_gym, member=self.unstaffed_owner, role='owner')

        # Not verified at all.
        self.unverified_gym = make_gym('perms-unverified-gym', verified=False)
        self.unverified_gym_owner = make_profile('permsunvergymowner')
        GymMembership.objects.create(
            gym=self.unverified_gym, member=self.unverified_gym_owner, role='owner')

        # A gym the caller merely trains at is not a gym they run.
        self.other_gym = make_gym('perms-other-gym')
        self.other_gym_trainer = make_profile('permsothertrainer')
        GymMembership.objects.create(
            gym=self.other_gym, member=self.other_gym_trainer, role='trainer')

        self.shop = make_shop('perms-shop')
        self.shop_owner = make_profile('permsshopowner')
        ShopMembership.objects.create(shop=self.shop, profile=self.shop_owner, role='owner')
        ready_to_publish(self.shop_owner)

        self.shop_manager = make_profile('permsshopmanager')
        ShopMembership.objects.create(shop=self.shop, profile=self.shop_manager, role='manager')
        ready_to_publish(self.shop_manager)

        self.shop_staff = make_profile('permsshopstaff')
        ShopMembership.objects.create(shop=self.shop, profile=self.shop_staff, role='staff')

        self.unverified_shop_owner = make_profile('permsunverifiedowner')
        unverified = make_shop('perms-unverified-shop', verified=False)
        ShopMembership.objects.create(
            shop=unverified, profile=self.unverified_shop_owner, role='owner')
        ready_to_publish(self.unverified_shop_owner)


# ---------------------------------------------------------------------------
# The gates themselves
# ---------------------------------------------------------------------------

class MealPlanGateTests(CommercePermissionTestBase):
    def test_a_verified_practitioner_may(self):
        self.assertTrue(meal_plan_gate(self.practitioner).allowed)

    def test_a_verified_trainer_may_not(self):
        # Nutrition authority belongs to practitioners. A trainer certificate
        # is a different credential.
        self.assertFalse(meal_plan_gate(self.trainer).allowed)

    def test_an_unverified_practitioner_may_not(self):
        self.assertFalse(meal_plan_gate(self.unverified_practitioner).allowed)

    def test_a_gym_owner_with_a_staffed_verified_gym_may(self):
        self.assertTrue(meal_plan_gate(self.gym_owner).allowed)

    def test_a_gym_owner_without_a_practitioner_is_told_to_invite_one(self):
        gate = meal_plan_gate(self.unstaffed_owner)
        self.assertFalse(gate.allowed)
        self.assertEqual(gate.code, 'gym_needs_practitioner')
        self.assertEqual(gate.cta['label'], 'Invite a practitioner')

    def test_a_gym_owner_with_an_unverified_gym_may_not(self):
        gate = meal_plan_gate(self.unverified_gym_owner)
        self.assertFalse(gate.allowed)
        self.assertEqual(gate.code, 'gym_not_verified')

    def test_a_plain_gym_member_may_not(self):
        self.assertFalse(meal_plan_gate(self.gym_member).allowed)

    def test_a_plain_user_may_not(self):
        self.assertFalse(meal_plan_gate(self.plain).allowed)


class ProgrammeGateTests(CommercePermissionTestBase):
    def test_a_verified_trainer_may(self):
        self.assertTrue(programme_gate(self.trainer).allowed)

    def test_a_verified_coach_may(self):
        self.assertTrue(programme_gate(self.coach).allowed)

    def test_a_verified_practitioner_may(self):
        self.assertTrue(programme_gate(self.practitioner).allowed)

    def test_an_unverified_trainer_may_not(self):
        self.assertFalse(programme_gate(self.unverified_trainer).allowed)

    def test_a_verified_gym_owner_may(self):
        self.assertTrue(programme_gate(self.gym_owner).allowed)

    def test_a_gym_owner_with_an_unverified_gym_may_not(self):
        self.assertEqual(programme_gate(self.unverified_gym_owner).code, 'gym_not_verified')

    def test_a_plain_user_may_not(self):
        self.assertFalse(programme_gate(self.plain).allowed)


class EventGateTests(CommercePermissionTestBase):
    def test_an_approved_organiser_may(self):
        self.assertTrue(event_gate(self.organiser).allowed)

    def test_a_pending_organiser_may_not(self):
        gate = event_gate(self.pending_organiser)
        self.assertFalse(gate.allowed)
        self.assertEqual(gate.code, 'organiser_application_required')

    def test_a_shop_owner_without_an_organiser_application_may_not(self):
        self.assertFalse(event_gate(self.shop_owner).allowed)

    def test_a_plain_user_may_not(self):
        self.assertFalse(event_gate(self.plain).allowed)


class ProductGateTests(CommercePermissionTestBase):
    def test_a_resolved_shop_may(self):
        self.assertTrue(product_gate(self.shop).allowed)

    def test_no_shop_may_not(self):
        self.assertEqual(product_gate(None).code, 'shop_required')


# ---------------------------------------------------------------------------
# The endpoints
# ---------------------------------------------------------------------------

class EndpointRefusalTests(CommercePermissionTestBase):
    def test_a_refusal_never_leaks_an_empty_success(self):
        """A 200 with `data: []` is indistinguishable from "you have nothing",
        and both render identically on a dashboard."""
        cases = (
            (client_for(self.plain), MEAL_PLANS_URL, meal_plan_payload()),
            (client_for(self.plain), PROGRAMMES_URL, programme_payload()),
            (client_for(self.plain), PRODUCTS_URL, product_payload()),
            (client_for(self.plain), EVENTS_URL, event_payload()),
        )
        for client, url, payload in cases:
            with self.subTest(url=url):
                body = client.post(url, payload, format='json').json()
                self.assertFalse(body['success'])
                self.assertIsNone(body['data'])
                self.assertTrue(body['message'])

    def test_anonymous_callers_get_401_not_403(self):
        for url, payload in ((MEAL_PLANS_URL, meal_plan_payload()),
                             (PROGRAMMES_URL, programme_payload()),
                             (PRODUCTS_URL, product_payload()),
                             (EVENTS_URL, event_payload())):
            with self.subTest(url=url):
                self.assertEqual(
                    APIClient().post(url, payload, format='json').status_code,
                    status.HTTP_401_UNAUTHORIZED,
                )


class CreateMealPlanEndpointTests(CommercePermissionTestBase):
    def post(self, profile, **overrides):
        return client_for(profile).post(
            MEAL_PLANS_URL, meal_plan_payload(**overrides), format='json')

    def test_a_verified_practitioner_gets_201(self):
        self.assertEqual(self.post(self.practitioner).status_code,
                         status.HTTP_201_CREATED)

    def test_a_verified_trainer_gets_403(self):
        self.assertEqual(self.post(self.trainer).status_code,
                         status.HTTP_403_FORBIDDEN)
        self.assertEqual(MealPlan.objects.count(), 0)

    def test_a_gym_owner_with_a_practitioner_gets_201_without_a_shop(self):
        res = self.post(self.gym_owner)
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.assertIsNone(MealPlan.objects.get().shop)

    def test_a_gym_owner_without_a_practitioner_gets_a_cta(self):
        res = self.post(self.unstaffed_owner)
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)
        self.assertEqual(res.json()['code'], 'gym_needs_practitioner')
        self.assertEqual(res.json()['cta']['label'], 'Invite a practitioner')

    def test_a_gym_owner_with_an_unverified_gym_gets_403(self):
        res = self.post(self.unverified_gym_owner)
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)
        self.assertEqual(res.json()['code'], 'gym_not_verified')

    def test_a_plain_gym_member_gets_403(self):
        self.assertEqual(self.post(self.gym_member).status_code,
                         status.HTTP_403_FORBIDDEN)

    def test_a_shop_owner_gets_403(self):
        self.assertEqual(self.post(self.shop_owner).status_code,
                         status.HTTP_403_FORBIDDEN)

    def test_a_verified_distributor_gets_403(self):
        self.assertEqual(self.post(self.distributor).status_code,
                         status.HTTP_403_FORBIDDEN)

    def test_a_meal_plan_may_attach_a_shop_the_author_owns(self):
        owner_who_is_also_a_practitioner = make_profile(
            'permsownerplusprac', 'practitioner', 'practitioner')
        ShopMembership.objects.create(
            shop=self.shop, profile=owner_who_is_also_a_practitioner, role='owner')
        res = self.post(owner_who_is_also_a_practitioner, shop_id=str(self.shop.id))
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.assertEqual(MealPlan.objects.get().shop, self.shop)

    def test_a_shop_that_does_not_exist_is_refused_not_ignored(self):
        res = self.post(self.practitioner, shop_id='11111111-1111-1111-1111-111111111111')
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)
        self.assertIn('no longer exists', res.json()['message'])


class CreateProgrammeEndpointTests(CommercePermissionTestBase):
    def post(self, profile, **overrides):
        return client_for(profile).post(
            PROGRAMMES_URL, programme_payload(**overrides), format='json')

    def test_a_verified_trainer_gets_201(self):
        res = self.post(self.trainer)
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.assertEqual(TrainingProgramme.objects.get().creator, self.trainer)

    def test_a_verified_practitioner_gets_201(self):
        self.assertEqual(self.post(self.practitioner).status_code,
                         status.HTTP_201_CREATED)

    def test_a_verified_gym_owner_gets_201(self):
        self.assertEqual(self.post(self.gym_owner).status_code,
                         status.HTTP_201_CREATED)

    def test_a_gym_owner_with_an_unverified_gym_gets_403(self):
        res = self.post(self.unverified_gym_owner)
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)
        self.assertEqual(res.json()['code'], 'gym_not_verified')

    def test_a_plain_user_gets_403(self):
        self.assertEqual(self.post(self.plain).status_code,
                         status.HTTP_403_FORBIDDEN)
        self.assertEqual(TrainingProgramme.objects.count(), 0)


class CreateProductEndpointTests(CommercePermissionTestBase):
    def post(self, profile, **overrides):
        return client_for(profile).post(
            PRODUCTS_URL, product_payload(**overrides), format='json')

    def test_a_shop_owner_gets_201(self):
        res = self.post(self.shop_owner)
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.assertEqual(Product.objects.get().shop, self.shop)

    def test_a_shop_manager_gets_201(self):
        self.assertEqual(self.post(self.shop_manager).status_code,
                         status.HTTP_201_CREATED)

    def test_shop_staff_get_403(self):
        self.assertEqual(self.post(self.shop_staff).status_code,
                         status.HTTP_403_FORBIDDEN)
        self.assertEqual(Product.objects.count(), 0)

    def test_a_verified_distributor_gets_403(self):
        # Products are a shop action. A distributor without a shop has no
        # storefront to sell through.
        self.assertEqual(self.post(self.distributor).status_code,
                         status.HTTP_403_FORBIDDEN)
        self.assertEqual(Product.objects.count(), 0)

    def test_a_verified_trainer_gets_403(self):
        self.assertEqual(self.post(self.trainer).status_code,
                         status.HTTP_403_FORBIDDEN)

    def test_an_unverified_shop_owner_gets_403(self):
        self.assertEqual(self.post(self.unverified_shop_owner).status_code,
                         status.HTTP_403_FORBIDDEN)

    def test_a_shop_owner_may_target_a_second_shop_they_own(self):
        second = make_shop('perms-shop-two')
        ShopMembership.objects.create(shop=second, profile=self.shop_owner, role='owner')
        res = self.post(self.shop_owner, shop_id=str(second.id))
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.assertEqual(Product.objects.get().shop, second)


class CreateEventEndpointTests(CommercePermissionTestBase):
    def post(self, profile, **overrides):
        return client_for(profile).post(EVENTS_URL, event_payload(**overrides), format='json')

    def test_an_approved_organiser_gets_201_without_a_shop(self):
        res = self.post(self.organiser)
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        event = MarketplaceEvent.objects.get()
        self.assertEqual(event.creator, self.organiser)
        self.assertIsNone(event.shop)

    def test_an_approved_organiser_with_a_shop_attaches_it(self):
        ShopMembership.objects.create(
            shop=self.shop, profile=self.organiser, role='owner')
        ready_to_publish(self.organiser)
        res = self.post(self.organiser, shop_id=str(self.shop.id))
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.assertEqual(MarketplaceEvent.objects.get().shop, self.shop)

    def test_a_shop_owner_without_an_organiser_application_gets_403(self):
        res = self.post(self.shop_owner)
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)
        self.assertEqual(res.json()['code'], 'organiser_application_required')
        self.assertEqual(MarketplaceEvent.objects.count(), 0)

    def test_a_pending_organiser_gets_403(self):
        self.assertEqual(self.post(self.pending_organiser).status_code,
                         status.HTTP_403_FORBIDDEN)

    def test_a_verified_trainer_gets_403(self):
        self.assertEqual(self.post(self.trainer).status_code,
                         status.HTTP_403_FORBIDDEN)

    def test_a_gym_owner_without_an_organiser_application_gets_403(self):
        self.assertEqual(self.post(self.gym_owner, gym_id=str(self.gym.id)).status_code,
                         status.HTTP_403_FORBIDDEN)

    def test_an_unknown_gym_is_a_404_not_a_silently_dropped_attachment(self):
        res = self.post(self.organiser, gym_id='11111111-1111-1111-1111-111111111111')
        self.assertEqual(res.status_code, status.HTTP_404_NOT_FOUND)
        self.assertIn('not found', res.json()['message'].lower())

    def test_a_gym_the_organiser_does_not_run_cannot_host_the_event(self):
        res = self.post(self.organiser, gym_id=str(self.gym.id))
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)
        self.assertIn('gym owner', res.json()['message'].lower())

    def test_an_organiser_who_runs_a_gym_may_host_the_event(self):
        GymMembership.objects.create(gym=self.gym, member=self.organiser, role='owner')
        res = self.post(self.organiser, gym_id=str(self.gym.id))
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.assertEqual(MarketplaceEvent.objects.get().gym, self.gym)
