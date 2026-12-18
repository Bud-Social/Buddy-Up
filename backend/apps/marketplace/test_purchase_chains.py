"""Purchase chains: an entitlement never exists without a payment.

The direct purchase endpoints used to create the entitlement first and debit
afterwards, in separate transactions. A buyer with insufficient artifacts kept
a committed purchase row and could never retry ("You already purchased this").
These tests pin the all-or-nothing contract for the three direct chains, plus
the event-capacity and price-authority rules that hang off the same request.
"""

from datetime import timedelta

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.marketplace.models import (
    EventTicket, MarketplaceEvent, MealPlan, MealPlanPurchase, Order,
    TrainingProgramme, TrainingProgrammePurchase,
)
from apps.profiles.models import Profile


def make_profile(username, balance=None):
    user = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
    return Profile.objects.create(
        user=user, username=username, display_name=username.title(),
        artifact_balance=balance or {},
    )


def client_for(profile):
    client = APIClient()
    client.force_authenticate(user=profile.user)
    return client


class PurchaseChainTestBase(TestCase):
    def setUp(self):
        self.creator = make_profile('chain-creator')
        self.buyer = make_profile('chain-buyer')
        self.client = client_for(self.buyer)
        self.plan = MealPlan.objects.create(
            creator=self.creator, title='Lean Bulk', diet_type='high_protein',
            price_artifacts={'dumbbell': 10},
        )
        self.programme = TrainingProgramme.objects.create(
            creator=self.creator, title='Foundations', category='strength',
            price_artifacts={'dumbbell': 5},
        )
        start = timezone.now() + timedelta(days=3)
        self.event = MarketplaceEvent.objects.create(
            creator=self.creator, title='Masterclass',
            start_datetime=start, end_datetime=start + timedelta(hours=2),
            is_free=False, ticket_price_artifacts={'dumbbell': 4},
        )

    def set_balance(self, **artifacts):
        self.buyer.artifact_balance = artifacts
        self.buyer.save(update_fields=['artifact_balance'])


class MealPlanPurchaseTests(PurchaseChainTestBase):
    def url(self):
        return f'/api/v1/marketplace/meal-plans/{self.plan.id}/purchase/'

    def test_insufficient_artifacts_leaves_no_entitlement(self):
        res = self.client.post(self.url(), {}, format='json')
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST, res.content)
        self.assertEqual(MealPlanPurchase.objects.count(), 0,
                         'a failed debit must not leave a purchase behind')
        self.assertEqual(Order.objects.count(), 0)

    def test_the_buyer_can_retry_after_topping_up(self):
        self.assertEqual(self.client.post(self.url(), {}, format='json').status_code,
                         status.HTTP_400_BAD_REQUEST)
        self.set_balance(dumbbell=10)
        res = self.client.post(self.url(), {}, format='json')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.content)
        self.assertEqual(MealPlanPurchase.objects.count(), 1)
        self.assertEqual(Order.objects.count(), 1)
        self.buyer.refresh_from_db()
        self.assertEqual(self.buyer.artifact_balance.get('dumbbell'), 0)

    def test_a_second_purchase_is_refused_and_creates_no_second_order(self):
        self.set_balance(dumbbell=20)
        self.assertEqual(self.client.post(self.url(), {}, format='json').status_code,
                         status.HTTP_200_OK)
        res = self.client.post(self.url(), {}, format='json')
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(MealPlanPurchase.objects.count(), 1)
        self.assertEqual(Order.objects.count(), 1)

    def test_the_client_cannot_name_its_own_price(self):
        self.set_balance(dumbbell=10)
        res = self.client.post(
            self.url(), {'price_artifacts': {'dumbbell': 1}}, format='json')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.content)
        self.buyer.refresh_from_db()
        self.assertEqual(self.buyer.artifact_balance.get('dumbbell'), 0,
                         'the server price (10) must be charged, not the body (1)')


class ProgrammePurchaseTests(PurchaseChainTestBase):
    def url(self):
        return f'/api/v1/marketplace/programmes/{self.programme.id}/purchase/'

    def test_insufficient_artifacts_leaves_no_entitlement(self):
        res = self.client.post(self.url(), {}, format='json')
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST, res.content)
        self.assertEqual(TrainingProgrammePurchase.objects.count(), 0)
        self.assertEqual(Order.objects.count(), 0)

    def test_the_buyer_can_retry_after_topping_up(self):
        self.client.post(self.url(), {}, format='json')
        self.set_balance(dumbbell=5)
        res = self.client.post(self.url(), {}, format='json')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.content)
        self.assertEqual(TrainingProgrammePurchase.objects.count(), 1)
        self.assertEqual(Order.objects.count(), 1)


class EventTicketPurchaseTests(PurchaseChainTestBase):
    def url(self):
        return f'/api/v1/marketplace/events/{self.event.id}/tickets/'

    def test_insufficient_artifacts_leaves_no_ticket(self):
        res = self.client.post(self.url(), {}, format='json')
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST, res.content)
        self.assertEqual(EventTicket.objects.count(), 0)
        self.assertEqual(Order.objects.count(), 0)

    def test_the_buyer_can_retry_after_topping_up(self):
        self.client.post(self.url(), {}, format='json')
        self.set_balance(dumbbell=4)
        res = self.client.post(self.url(), {}, format='json')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.assertEqual(EventTicket.objects.filter(holder=self.buyer, status='active').count(), 1)
        self.assertEqual(Order.objects.count(), 1)

    def test_a_sold_out_event_is_refused(self):
        self.event.capacity = 1
        self.event.attendee_count = 1
        self.event.save(update_fields=['capacity', 'attendee_count'])
        self.set_balance(dumbbell=4)
        res = self.client.post(self.url(), {}, format='json')
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('sold out', res.json()['message'].lower())
        self.assertEqual(EventTicket.objects.count(), 0)

    def test_a_free_event_mints_a_ticket_without_a_debit(self):
        self.event.is_free = True
        self.event.ticket_price_artifacts = {}
        self.event.save(update_fields=['is_free', 'ticket_price_artifacts'])
        res = self.client.post(self.url(), {}, format='json')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.assertEqual(EventTicket.objects.filter(holder=self.buyer).count(), 1)
        self.buyer.refresh_from_db()
        self.assertEqual(self.buyer.artifact_balance, {})

    def test_a_second_ticket_is_refused(self):
        self.set_balance(dumbbell=20)
        self.assertEqual(self.client.post(self.url(), {}, format='json').status_code,
                         status.HTTP_201_CREATED)
        res = self.client.post(self.url(), {}, format='json')
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(EventTicket.objects.filter(holder=self.buyer).count(), 1)
