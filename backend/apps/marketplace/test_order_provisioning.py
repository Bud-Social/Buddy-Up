"""Real-money orders grant their entitlements at settlement, exactly once.

Artifact checkout provisions inline; a deferred order provisions nothing until
the provider confirms. These tests cover the second half: the grant is
reconstructed from the persisted order, is idempotent, and rolls back whole if
it cannot complete.
"""

from datetime import timedelta
from decimal import Decimal

from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.marketplace.models import (
    EventTicket, InventoryReservation, MarketplaceEvent, MealPlan,
    MealPlanPurchase, Order, OrderItem, PaymentIntent, Product, Shop,
    TrainingProgramme, TrainingProgrammePurchase,
)
from apps.marketplace.order_provisioning import (
    OrderProvisioningError, provision_order,
)
from apps.profiles.models import Profile


def make_profile(username):
    user = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
    return Profile.objects.create(user=user, username=username, display_name=username.title())


class ProvisionOrderTestBase(TestCase):
    def setUp(self):
        self.buyer = make_profile('prov-buyer')
        self.creator = make_profile('prov-creator')
        self.shop = Shop.objects.create(name='Prov Shop', handle='prov-shop')
        self.plan = MealPlan.objects.create(
            creator=self.creator, title='Plan', diet_type='balanced')
        self.programme = TrainingProgramme.objects.create(
            creator=self.creator, title='Programme', category='strength')
        start = timezone.now() + timedelta(days=5)
        self.event = MarketplaceEvent.objects.create(
            creator=self.creator, title='Event',
            start_datetime=start, end_datetime=start + timedelta(hours=2),
            capacity=10,
        )
        self.product = Product.objects.create(
            shop=self.shop, name='Whey', affiliate_url='https://example.test/whey',
            stock_quantity=5, stock_tracking_enabled=True,
        )
        self.order = Order.objects.create(
            buyer=self.buyer, status='paid', payment_status='paid',
            total_artifacts={'sprint': 30}, items_total_artifacts={'sprint': 30},
            spent_usd=Decimal('30.00'), paid_at=timezone.now(),
        )
        OrderItem.objects.create(
            order=self.order, item_type='meal_plan', meal_plan=self.plan,
            creator=self.creator, title='Plan', quantity=1,
            price_artifacts={'sprint': 10}, paid_artifacts={'sprint': 10},
        )
        OrderItem.objects.create(
            order=self.order, item_type='programme', programme=self.programme,
            creator=self.creator, title='Programme', quantity=1,
            price_artifacts={'sprint': 10}, paid_artifacts={'sprint': 10},
        )
        OrderItem.objects.create(
            order=self.order, item_type='event_ticket', event=self.event,
            creator=self.creator, title='Event', quantity=2,
            price_artifacts={'sprint': 3}, paid_artifacts={'sprint': 6},
        )
        OrderItem.objects.create(
            order=self.order, item_type='product', product=self.product,
            creator=self.creator, title='Whey', quantity=2,
            price_artifacts={'sprint': 2}, paid_artifacts={'sprint': 4},
        )


class ProvisionOrderTests(ProvisionOrderTestBase):
    def test_every_entitlement_is_granted(self):
        provision_order(self.order)
        self.assertEqual(MealPlanPurchase.objects.filter(meal_plan=self.plan, buyer=self.buyer).count(), 1)
        self.assertEqual(TrainingProgrammePurchase.objects.filter(
            programme=self.programme, buyer=self.buyer).count(), 1)
        self.assertEqual(EventTicket.objects.filter(event=self.event, holder=self.buyer).count(), 2)
        self.event.refresh_from_db()
        self.assertEqual(self.event.attendee_count, 2)
        self.product.refresh_from_db()
        self.assertEqual(self.product.stock_quantity, 3)
        self.assertEqual(InventoryReservation.objects.filter(
            product=self.product, order=self.order, status='consumed').count(), 1)
        self.order.refresh_from_db()
        self.assertIsNotNone(self.order.entitlements_provisioned_at)

    def test_the_creator_is_credited_once(self):
        provision_order(self.order)
        self.creator.refresh_from_db()
        first = dict(self.creator.creator_balance)
        self.assertTrue(first.get('sprint', 0) > 0)

        provision_order(self.order)
        self.creator.refresh_from_db()
        self.assertEqual(self.creator.creator_balance, first,
                         'a replayed settlement must not pay the creator twice')

    def test_nothing_is_granted_twice(self):
        provision_order(self.order)
        provision_order(self.order)
        self.assertEqual(MealPlanPurchase.objects.count(), 1)
        self.assertEqual(TrainingProgrammePurchase.objects.count(), 1)
        self.assertEqual(EventTicket.objects.count(), 2)
        self.product.refresh_from_db()
        self.assertEqual(self.product.stock_quantity, 3)

    def test_an_unpaid_order_is_refused(self):
        self.order.payment_status = 'pending'
        self.order.save(update_fields=['payment_status'])
        with self.assertRaises(OrderProvisioningError):
            provision_order(self.order)
        self.assertEqual(MealPlanPurchase.objects.count(), 0)

    def test_a_short_stock_order_rolls_back_whole(self):
        Product.objects.filter(pk=self.product.pk).update(stock_quantity=1)
        with self.assertRaises(OrderProvisioningError):
            provision_order(self.order)
        self.order.refresh_from_db()
        self.assertIsNone(self.order.entitlements_provisioned_at)
        self.assertEqual(MealPlanPurchase.objects.count(), 0,
                         'items granted before the failing one must roll back')
        self.assertEqual(EventTicket.objects.count(), 0)


class SettlementProvisionsTests(ProvisionOrderTestBase):
    def setUp(self):
        super().setUp()
        self.order.payment_status = 'pending'
        self.order.status = 'pending'
        self.order.paid_at = None
        self.order.save(update_fields=['payment_status', 'status', 'paid_at'])
        self.intent = PaymentIntent.objects.create(
            order=self.order, method='mpesa', amount=Decimal('30.00'),
            currency='KES', provider='daraja', provider_reference='CHK-123',
            provider_amount_kes=Decimal('129.50'), status='awaiting_confirmation',
            created_by=self.buyer,
        )

    def test_mpesa_settlement_marks_paid_and_grants(self):
        from apps.wallet.mpesa_settlement import _settle_marketplace_payment

        outcome = _settle_marketplace_payment('CHK-123', 129.50, {'ok': True})
        self.assertEqual(outcome, 'settled')
        self.order.refresh_from_db()
        self.intent.refresh_from_db()
        self.assertEqual(self.intent.status, 'succeeded')
        self.assertEqual(self.order.payment_status, 'paid')
        self.assertIsNotNone(self.order.entitlements_provisioned_at)
        self.assertEqual(MealPlanPurchase.objects.count(), 1)

    def test_a_replayed_settlement_is_noop(self):
        from apps.wallet.mpesa_settlement import _settle_marketplace_payment

        self.assertEqual(_settle_marketplace_payment('CHK-123', 129.50, {}), 'settled')
        self.assertEqual(_settle_marketplace_payment('CHK-123', 129.50, {}), 'already')
        self.assertEqual(MealPlanPurchase.objects.count(), 1)
        self.assertEqual(EventTicket.objects.count(), 2)


@override_settings(FLUTTERWAVE_WEBHOOK_HASH='test-secret-hash')
class FlutterwaveOrderSettlementTests(ProvisionOrderTestBase):
    def setUp(self):
        super().setUp()
        self.order.payment_status = 'pending'
        self.order.status = 'pending'
        self.order.paid_at = None
        self.order.save(update_fields=['payment_status', 'status', 'paid_at'])
        self.intent = PaymentIntent.objects.create(
            order=self.order, method='card', amount=Decimal('30.00'),
            currency='USD', provider='flutterwave', provider_reference='pi-abc123',
            status='awaiting_confirmation', created_by=self.buyer,
        )
        self.client = APIClient()

    def webhook(self, **data):
        payload = {'event': 'charge.completed', 'data': {
            'status': 'successful', 'tx_ref': 'pi-abc123', 'id': 987,
            'amount': 30.00, 'currency': 'USD', **data,
        }}
        return self.client.post(
            '/api/v1/wallet/flutterwave-webhook/', payload,
            format='json', HTTP_VERIF_HASH='test-secret-hash',
        )

    def test_a_signed_charge_completes_the_order_and_grants(self):
        res = self.webhook()
        self.assertEqual(res.status_code, 200, res.content)
        self.order.refresh_from_db()
        self.intent.refresh_from_db()
        self.assertEqual(self.intent.status, 'succeeded')
        self.assertEqual(self.order.payment_status, 'paid')
        self.assertEqual(MealPlanPurchase.objects.count(), 1)
        self.assertEqual(EventTicket.objects.count(), 2)

    def test_an_amount_mismatch_is_refused_and_grants_nothing(self):
        res = self.webhook(amount=1.00)
        self.assertEqual(res.status_code, 400)
        self.order.refresh_from_db()
        self.assertEqual(self.order.payment_status, 'pending')
        self.assertEqual(MealPlanPurchase.objects.count(), 0)

    def test_a_replayed_webhook_grants_once(self):
        self.webhook()
        self.webhook()
        self.assertEqual(MealPlanPurchase.objects.count(), 1)
        self.assertEqual(EventTicket.objects.count(), 2)
