"""Refunds: revoke the grant, record the money legs, do it once.

Two rails that must never blur: a provider refund returns real money out of
band and must not credit the wallet; an artifacts refund credits the buyer and
claws back only what creators still hold, with the platform absorbing the rest.
"""

from decimal import Decimal

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.marketplace.models import (
    EventTicket, InventoryReservation, MarketplaceEvent, MealPlan,
    MealPlanPurchase, Order, OrderItem, OrderRefund, Product, Shop,
)
from apps.profiles.models import Profile


def make_profile(username, *, staff=False):
    user = User.objects.create_user(
        email=f'{username}@example.com', password='TestPass123!', is_staff=staff,
    )
    return Profile.objects.create(user=user, username=username, display_name=username.title())


def client_for(profile):
    client = APIClient()
    client.force_authenticate(user=profile.user)
    return client


class OrderRefundTestBase(TestCase):
    def setUp(self):
        self.staff = make_profile('refund-staff', staff=True)
        self.buyer = make_profile('refund-buyer')
        self.creator = make_profile('refund-creator')
        self.shop = Shop.objects.create(name='Refund Shop', handle='refund-shop')
        self.plan = MealPlan.objects.create(
            creator=self.creator, title='Plan', diet_type='balanced')
        start = timezone.now()
        self.event = MarketplaceEvent.objects.create(
            creator=self.creator, title='Event', start_datetime=start,
            end_datetime=start, capacity=10, attendee_count=1,
        )
        self.product = Product.objects.create(
            shop=self.shop, name='Whey', affiliate_url='https://example.test/whey',
            stock_quantity=3, stock_tracking_enabled=True,
        )
        self.order = Order.objects.create(
            buyer=self.buyer, status='processing', payment_status='paid',
            total_artifacts={'sprint': 10}, items_total_artifacts={'sprint': 10},
            spent_usd=Decimal('10.00'), paid_at=timezone.now(),
        )
        OrderItem.objects.create(
            order=self.order, item_type='meal_plan', meal_plan=self.plan,
            creator=self.creator, title='Plan', quantity=1,
            price_artifacts={'sprint': 5}, paid_artifacts={'sprint': 5},
        )
        OrderItem.objects.create(
            order=self.order, item_type='event_ticket', event=self.event,
            creator=self.creator, title='Event', quantity=1,
            price_artifacts={'sprint': 3}, paid_artifacts={'sprint': 3},
        )
        OrderItem.objects.create(
            order=self.order, item_type='product', product=self.product,
            creator=self.creator, title='Whey', quantity=1,
            price_artifacts={'sprint': 2}, paid_artifacts={'sprint': 2},
        )
        MealPlanPurchase.objects.create(meal_plan=self.plan, buyer=self.buyer)
        EventTicket.objects.create(event=self.event, holder=self.buyer, status='active')
        InventoryReservation.objects.create(
            product=self.product, order=self.order, quantity=1, status='consumed')
        self.creator.creator_balance = {'sprint': 100}
        self.creator.save(update_fields=['creator_balance'])
        self.client = client_for(self.staff)

    def refund(self, **body):
        return self.client.post(
            f'/api/v1/marketplace/orders/{self.order.id}/refund/',
            {'rail': 'provider', 'provider_reference': 'fw-ref-1',
             'reason': 'Item never arrived', **body},
            format='json',
        )


class ProviderRefundTests(OrderRefundTestBase):
    def test_revokes_entitlements_without_crediting_the_wallet(self):
        res = self.refund()
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.order.refresh_from_db()
        self.assertEqual(self.order.payment_status, 'refunded')
        self.assertEqual(self.order.status, 'cancelled')
        self.assertEqual(MealPlanPurchase.objects.count(), 0)
        self.assertEqual(EventTicket.objects.get().status, 'refunded')
        self.event.refresh_from_db()
        self.assertEqual(self.event.attendee_count, 0)
        self.product.refresh_from_db()
        self.assertEqual(self.product.stock_quantity, 4, 'unshipped stock comes back')
        self.buyer.refresh_from_db()
        self.assertEqual(self.buyer.artifact_balance.get('sprint', 0), 0)
        self.creator.refresh_from_db()
        self.assertEqual(self.creator.creator_balance, {'sprint': 100})
        refund = OrderRefund.objects.get(order=self.order)
        self.assertEqual(refund.amount_artifacts, {})

    def test_a_provider_refund_needs_a_provider_reference(self):
        res = self.refund(provider_reference='')
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(OrderRefund.objects.count(), 0)

    def test_a_delivered_product_is_not_restocked(self):
        self.order.status = 'delivered'
        self.order.save(update_fields=['status'])
        self.refund()
        self.product.refresh_from_db()
        self.assertEqual(self.product.stock_quantity, 3)


class ArtifactRefundTests(OrderRefundTestBase):
    def test_buyer_is_credited_and_creator_clawback_is_capped(self):
        res = self.refund(rail='artifacts')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.buyer.refresh_from_db()
        self.creator.refresh_from_db()
        refund = OrderRefund.objects.get(order=self.order)
        # creator share: (5-1) + (3-1) + (2-1) = 7
        self.assertEqual(refund.creator_clawback, {'refund-creator': {'sprint': 7}})
        # The creator could cover the whole clawback, so the platform absorbs
        # nothing.
        self.assertEqual(refund.platform_absorbed, {'sprint': 0})
        self.assertEqual(self.buyer.artifact_balance.get('sprint'), 10)
        self.assertEqual(self.creator.creator_balance.get('sprint'), 93)

    def test_a_creator_with_a_small_balance_is_not_driven_negative(self):
        self.creator.creator_balance = {'sprint': 2}
        self.creator.save(update_fields=['creator_balance'])
        self.refund(rail='artifacts')
        self.creator.refresh_from_db()
        refund = OrderRefund.objects.get(order=self.order)
        self.assertEqual(self.creator.creator_balance.get('sprint'), 0)
        self.assertEqual(refund.creator_clawback, {'refund-creator': {'sprint': 2}})
        # Creator share was 7; 2 was recovered, so the platform absorbs 5.
        self.assertEqual(refund.platform_absorbed, {'sprint': 5})


class RefundAuthorityTests(OrderRefundTestBase):
    def test_a_second_refund_is_a_conflict(self):
        self.assertEqual(self.refund().status_code, status.HTTP_201_CREATED)
        res = self.refund()
        self.assertEqual(res.status_code, status.HTTP_409_CONFLICT)

    def test_non_staff_cannot_refund(self):
        res = client_for(self.buyer).post(
            f'/api/v1/marketplace/orders/{self.order.id}/refund/',
            {'rail': 'provider', 'provider_reference': 'x', 'reason': 'x'},
            format='json',
        )
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)
        self.order.refresh_from_db()
        self.assertEqual(self.order.payment_status, 'paid')

    def test_an_unpaid_order_cannot_be_refunded(self):
        self.order.payment_status = 'pending'
        self.order.save(update_fields=['payment_status'])
        res = self.refund()
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)

    def test_a_reason_is_required(self):
        res = self.refund(reason='   ')
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
