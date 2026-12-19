"""Stock transfers between shops: symmetric, audited, all-or-nothing.

Gyms and stations are not transfer targets because they hold no product
inventory; the multi-branch shop operator is the real case, and they must
manage both sides.
"""

from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.marketplace.models import (
    InventoryAdjustment, Product, Shop, ShopMembership, StockTransfer,
)
from apps.profiles.models import Profile


def make_profile(username):
    user = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
    return Profile.objects.create(user=user, username=username, display_name=username.title())


def client_for(profile):
    client = APIClient()
    client.force_authenticate(user=profile.user)
    return client


class StockTransferTests(TestCase):
    def setUp(self):
        self.operator = make_profile('transfer-operator')
        self.outsider = make_profile('transfer-outsider')
        self.shop_a = Shop.objects.create(name='Branch A', handle='branch-a')
        self.shop_b = Shop.objects.create(name='Branch B', handle='branch-b')
        ShopMembership.objects.create(shop=self.shop_a, profile=self.operator, role='owner')
        ShopMembership.objects.create(shop=self.shop_b, profile=self.operator, role='manager')
        self.client = client_for(self.operator)

        self.source = Product.objects.create(
            shop=self.shop_a, name='Whey Isolate', barcode='111222',
            stock_quantity=5, affiliate_url='https://example.test/whey',
        )
        self.destination = Product.objects.create(
            shop=self.shop_b, name='Whey Isolate', barcode='111222',
            stock_quantity=2, affiliate_url='https://example.test/whey-b',
        )
        self.url = '/api/v1/marketplace/shops/branch-a/inventory/transfers/'

    def transfer(self, items, to_shop=None, **extra):
        return self.client.post(self.url, {
            'to_shop': str((to_shop or self.shop_b).id),
            'items': items,
            **extra,
        }, format='json')

    def test_transfer_moves_stock_and_audits_both_sides(self):
        res = self.transfer([{'product_id': str(self.source.id), 'quantity': 3}])
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.source.refresh_from_db()
        self.destination.refresh_from_db()
        self.assertEqual(self.source.stock_quantity, 2)
        self.assertEqual(self.destination.stock_quantity, 5)

        transfer = StockTransfer.objects.get()
        self.assertEqual(transfer.status, 'completed')
        self.assertEqual(transfer.items.count(), 1)
        adjustments = InventoryAdjustment.objects.order_by('delta')
        self.assertEqual([a.delta for a in adjustments], [-3, 3])
        self.assertTrue(all(str(transfer.id) in a.reason for a in adjustments))

    def test_insufficient_source_stock_changes_nothing(self):
        res = self.transfer([{'product_id': str(self.source.id), 'quantity': 9}])
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.source.refresh_from_db()
        self.destination.refresh_from_db()
        self.assertEqual(self.source.stock_quantity, 5)
        self.assertEqual(self.destination.stock_quantity, 2)
        self.assertEqual(StockTransfer.objects.count(), 0)
        self.assertEqual(InventoryAdjustment.objects.count(), 0)

    def test_a_non_manager_of_the_destination_is_refused(self):
        other_shop = Shop.objects.create(name='Not Mine', handle='not-mine')
        res = self.transfer(
            [{'product_id': str(self.source.id), 'quantity': 1}], to_shop=other_shop,
        )
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)
        self.assertEqual(StockTransfer.objects.count(), 0)
        self.source.refresh_from_db()
        self.assertEqual(self.source.stock_quantity, 5)

    def test_a_missing_destination_product_is_created(self):
        empty_shop = Shop.objects.create(name='Empty Branch', handle='empty-branch')
        ShopMembership.objects.create(shop=empty_shop, profile=self.operator, role='owner')
        res = self.transfer(
            [{'product_id': str(self.source.id), 'quantity': 2}], to_shop=empty_shop,
        )
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        created = Product.objects.get(shop=empty_shop)
        self.assertEqual(created.name, 'Whey Isolate')
        self.assertEqual(created.barcode, '111222')
        self.assertEqual(created.stock_quantity, 2)

    def test_a_destination_product_from_another_shop_is_refused(self):
        res = self.transfer([{
            'product_id': str(self.source.id),
            'destination_product_id': str(self.source.id),
            'quantity': 1,
        }])
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('receiving shop', res.json()['message'])

    def test_a_source_product_from_another_shop_is_refused(self):
        res = self.transfer([{'product_id': str(self.destination.id), 'quantity': 1}])
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('sending shop', res.json()['message'])

    def test_a_self_transfer_is_refused(self):
        res = self.transfer(
            [{'product_id': str(self.source.id), 'quantity': 1}], to_shop=self.shop_a,
        )
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)

    def test_transfers_are_listed_for_both_shops(self):
        self.transfer([{'product_id': str(self.source.id), 'quantity': 1}])
        for handle in ('branch-a', 'branch-b'):
            res = self.client.get(
                f'/api/v1/marketplace/shops/{handle}/inventory/transfers/')
            self.assertEqual(res.status_code, status.HTTP_200_OK)
            self.assertEqual(len(res.json()['data']), 1, handle)

    def test_an_outsider_cannot_read_the_transfers(self):
        res = client_for(self.outsider).get(self.url)
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)
