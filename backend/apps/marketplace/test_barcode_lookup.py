"""Barcode lookup: a cached proxy to Open Food Facts.

No test touches the network. The provider is mocked, and the cache behaviour is
part of the contract: a repeated scan must not call the third party again, and
a miss must be cached too (otherwise a bad barcode hammers them on every scan).
"""

from unittest.mock import Mock, patch

import requests
from django.core.cache import cache
from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.profiles.models import Profile

URL = '/api/v1/marketplace/barcode-lookup/'


def make_profile(username):
    user = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
    return Profile.objects.create(user=user, username=username, display_name=username.title())


class BarcodeLookupTests(TestCase):
    def setUp(self):
        cache.clear()
        self.client = APIClient()
        self.client.force_authenticate(user=make_profile('barcode-user').user)

    def _response(self, payload):
        response = Mock()
        response.raise_for_status = Mock()
        response.json.return_value = payload
        return response

    @patch('requests.get')
    def test_a_found_product_is_normalised_and_cached(self, mock_get):
        mock_get.return_value = self._response({
            'status': 1,
            'product': {
                'product_name': 'Peanut Butter',
                'brands': 'Nutty Co',
                'image_front_url': 'https://images.example.test/pb.jpg',
            },
        })
        res = self.client.get(URL, {'barcode': '1234567890123'})
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.content)
        data = res.json()['data']
        self.assertEqual(data['name'], 'Peanut Butter')
        self.assertEqual(data['brand'], 'Nutty Co')
        self.assertEqual(data['source'], 'open_food_facts')

        again = self.client.get(URL, {'barcode': '1234567890123'})
        self.assertEqual(again.status_code, status.HTTP_200_OK)
        self.assertEqual(mock_get.call_count, 1, 'the second scan must come from cache')

    @patch('requests.get')
    def test_a_miss_is_a_404_and_is_cached(self, mock_get):
        mock_get.return_value = self._response({'status': 0, 'product': {}})
        first = self.client.get(URL, {'barcode': '9999999999999'})
        second = self.client.get(URL, {'barcode': '9999999999999'})
        self.assertEqual(first.status_code, status.HTTP_404_NOT_FOUND)
        self.assertEqual(second.status_code, status.HTTP_404_NOT_FOUND)
        self.assertEqual(mock_get.call_count, 1)

    @patch('requests.get')
    def test_a_provider_outage_is_a_502_not_a_500(self, mock_get):
        mock_get.side_effect = requests.ConnectionError('down')
        res = self.client.get(URL, {'barcode': '1234567890123'})
        self.assertEqual(res.status_code, status.HTTP_502_BAD_GATEWAY)
        self.assertIn('manually', res.json()['message'].lower())

    def test_a_non_numeric_barcode_is_refused(self):
        for bad in ('abc', '12', '', '123456789012345'):
            with self.subTest(barcode=bad):
                self.assertEqual(
                    self.client.get(URL, {'barcode': bad}).status_code,
                    status.HTTP_400_BAD_REQUEST,
                )

    def test_anonymous_callers_get_401(self):
        self.assertEqual(
            APIClient().get(URL, {'barcode': '1234567890123'}).status_code,
            status.HTTP_401_UNAUTHORIZED,
        )
