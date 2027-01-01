"""IntaSend: client contract, checkout initialization, confirm, webhook settlement.

IntaSend's API is shaped differently from the Flutterwave-style provider this
wallet was originally written against, and every difference below has a test:

- ``POST /checkout/`` authenticates with the **publishable** key. Sending
  ``Authorization: Bearer`` is rejected with HTTP 401 ``"Session expired"``,
  which is what the old client did on every call.
- ``POST /payment/status/`` verifies an invoice with the secret key and
  answers HTTP 200 *without* an ``invoice`` key when the id is unknown — i.e.
  the customer has not started paying. That is "pending", not a failure.
- Webhooks are unsigned: the plain-text ``challenge`` is the only proof of
  origin, so an unset INTASEND_WEBHOOK_SECRET must refuse the delivery rather
  than credit artifacts from an unauthenticated body.
"""
from unittest.mock import MagicMock, patch

from django.conf import settings

import requests
from django.test import SimpleTestCase, TestCase, override_settings
from rest_framework import status
from rest_framework.test import APIClient
from rest_framework_simplejwt.tokens import RefreshToken

from apps.accounts.models import User
from apps.profiles.models import Profile
from apps.wallet.intasend import FlutterwaveResponse, IntaSendClient, payout_outcome
from apps.wallet.models import ArtifactTransaction
from apps.wallet.payments import pick_provider
from apps.wallet.utils import reserve_withdrawal

PUBLISHABLE = 'ISPubKey_live_00000000-0000-0000-0000-000000000001'
SECRET = 'ISSecretKey_live_00000000-0000-0000-0000-000000000002'
CHALLENGE = 'challenge-secret-please-set-me-1234567890'

CREDITS = {
    'INTASEND_PUBLISHABLE_KEY': PUBLISHABLE,
    'INTASEND_SECRET_KEY': SECRET,
    'INTASEND_WEBHOOK_SECRET': CHALLENGE,
    'INTASEND_API_URL': '',
}


def _http(status_code, body):
    """A stand-in for ``requests``' response object."""
    res = MagicMock()
    res.status_code = status_code
    res.json.return_value = body
    return res


class IntaSendClientContractTests(SimpleTestCase):
    """The wire contract — no database needed."""

    def test_default_base_url_is_the_single_intasend_host(self):
        # A blank INTASEND_API_URL used to build the base as '/' and every
        # call 404'd; both environments live on one host now.
        with override_settings(INTASEND_API_URL=''):
            self.assertEqual(
                IntaSendClient().base_url,
                'https://api.intasend.com/api/v1/',
            )

    @override_settings(**CREDITS)
    @patch('apps.wallet.intasend.requests.request')
    def test_checkout_uses_the_publishable_key_header(self, mock_request):
        mock_request.return_value = _http(201, {
            'id': 'chk_1',
            'url': 'https://payment.intasend.com/checkout/chk_1/express/',
            'signature': 'sig-1',
        })
        client = IntaSendClient()

        response = client.initiate_checkout(
            amount=10, currency='USD', email='buyer@example.com', api_ref='bp-ref',
        )

        headers = mock_request.call_args.kwargs['headers']
        self.assertEqual(headers['X-IntaSend-Public-API-Key'], PUBLISHABLE)
        self.assertNotIn(
            'Authorization', headers,
            'checkout rejects Authorization: Bearer with 401 "Session expired"',
        )
        self.assertTrue(response.success)
        self.assertEqual(response.flutterwave_ref, 'chk_1')
        self.assertEqual(
            response.data['url'],
            'https://payment.intasend.com/checkout/chk_1/express/',
        )

    @override_settings(**CREDITS)
    @patch('apps.wallet.intasend.requests.request')
    def test_error_envelope_is_reported_as_failure(self, mock_request):
        mock_request.return_value = _http(401, {
            'type': 'client_error',
            'errors': [{'code': 'authentication_failed', 'detail': 'Session expired'}],
        })
        response = IntaSendClient().initiate_checkout(amount=10)
        self.assertFalse(response.success)
        self.assertIn('Session expired', response.message)

    @override_settings(**CREDITS)
    @patch('apps.wallet.intasend.requests.post')
    def test_verify_reads_the_invoice_state(self, mock_post):
        cases = [
            ({'invoice': {'invoice_id': 'INV1', 'state': 'COMPLETE', 'value': 10.0}},
             True, 'success'),
            ({'invoice': {'invoice_id': 'INV1', 'state': 'PENDING', 'value': 10.0}},
             False, 'pending'),
            ({'invoice': {'invoice_id': 'INV1', 'state': 'PROCESSING', 'value': 10.0}},
             False, 'pending'),
            ({'invoice': {'invoice_id': 'INV1', 'state': 'ON-HOLD', 'value': 10.0}},
             False, 'pending'),
            ({'invoice': {'invoice_id': 'INV1', 'state': 'FAILED', 'value': 10.0}},
             False, 'error'),
        ]
        for body, expected_success, expected_status in cases:
            with self.subTest(state=body['invoice']['state']):
                mock_post.return_value = _http(200, body)
                response = IntaSendClient().verify_payment('INV1')
                self.assertEqual(response.success, expected_success)
                self.assertEqual(response.status, expected_status)
                self.assertEqual(response.flutterwave_ref, 'INV1')

    @override_settings(**CREDITS)
    @patch('apps.wallet.intasend.requests.post')
    def test_verify_unknown_invoice_is_pending_not_failed(self, mock_post):
        # HTTP 200 with no `invoice` key = the customer has not paid yet.
        mock_post.return_value = _http(
            200, {'detail': 'Invoice with specified id does not exist'},
        )
        response = IntaSendClient().verify_payment('chk_not_paid')
        self.assertFalse(response.success)
        self.assertEqual(response.status, 'pending')

    @override_settings(**CREDITS)
    @patch('apps.wallet.intasend.requests.post')
    def test_verify_transport_error_is_flagged(self, mock_post):
        mock_post.side_effect = requests.RequestException('boom')
        response = IntaSendClient().verify_payment('INV1')
        self.assertTrue(response.transport_error)
        self.assertFalse(response.success)

    def test_challenge_must_match_and_a_blank_secret_never_passes(self):
        payload = {'challenge': CHALLENGE}
        with override_settings(**CREDITS):
            self.assertTrue(IntaSendClient().validate_challenge(payload))
            self.assertFalse(IntaSendClient().validate_challenge({'challenge': 'nope'}))
            self.assertFalse(IntaSendClient().validate_challenge({}))
        with override_settings(INTASEND_WEBHOOK_SECRET=''):
            self.assertFalse(IntaSendClient().validate_challenge(payload))


class IntaSendProviderRoutingTests(SimpleTestCase):
    """Provider selection must reach IntaSend instead of being rewritten."""

    @override_settings(
        PAYMENT_ENABLED_PROVIDERS=['flutterwave', 'paystack', 'stripe', 'intasend'],
        INTASEND_PUBLISHABLE_KEY=PUBLISHABLE,
        INTASEND_SECRET_KEY=SECRET,
    )
    def test_explicit_intasend_request_is_honoured(self):
        self.assertEqual(pick_provider(method='card', provider='intasend'), 'intasend')

    @override_settings(
        PAYMENT_ENABLED_PROVIDERS=['flutterwave', 'paystack', 'stripe', 'intasend'],
        INTASEND_PUBLISHABLE_KEY=PUBLISHABLE,
        INTASEND_SECRET_KEY=SECRET,
    )
    def test_auto_prefers_intasend_for_supported_collection_methods(self):
        # Product policy: the provider is hidden from users and auto-routing
        # picks IntaSend as the primary rail for card/M-Pesa collections.
        self.assertEqual(pick_provider(method='card'), 'intasend')
        self.assertEqual(pick_provider(method='mpesa'), 'intasend')
        # PayPal and bank are not IntaSend collection rails here.
        self.assertNotEqual(pick_provider(method='paypal'), 'intasend')
        self.assertNotEqual(pick_provider(method='bank_transfer'), 'intasend')

    @override_settings(
        PAYMENT_ENABLED_PROVIDERS=['flutterwave', 'paystack', 'stripe', 'intasend'],
        INTASEND_PUBLISHABLE_KEY=PUBLISHABLE,
        INTASEND_SECRET_KEY=SECRET,
    )
    def test_auto_prefers_intasend_for_mpesa_payouts_only(self):
        self.assertEqual(pick_provider(method='mpesa', rail='payout'), 'intasend')
        self.assertNotEqual(pick_provider(method='paypal', rail='payout'), 'intasend')
        self.assertNotEqual(pick_provider(method='bank_transfer', rail='payout'), 'intasend')

    def test_auto_keeps_legacy_routing_without_intasend_keys(self):
        # conftest blanks ambient keys; with no IntaSend credentials auto must
        # behave exactly as before (never raise, never select IntaSend).
        for method in ('card', 'mpesa', 'paypal', 'bank_transfer'):
            self.assertNotEqual(pick_provider(method=method), 'intasend')
            self.assertNotEqual(pick_provider(method=method, rail='payout'), 'intasend')


def _authed_client(user):
    client = APIClient()
    refresh = RefreshToken.for_user(user)
    client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
    return client


class IntaSendInitializeTests(TestCase):
    """POST /wallet/purchase/initialize/ with provider=intasend."""

    def setUp(self):
        user = User.objects.create_user(email='intasend-init@example.com', password='TestPass123!')
        self.profile = Profile.objects.create(
            user=user, username='intasend-init', display_name='IntaSend Init',
        )
        self.client = _authed_client(user)
        self.url = '/api/v1/wallet/purchase/initialize/'
        self.payload = {
            'artifact_type': 'burpee', 'quantity': 3,
            'payment_method': 'card', 'provider': 'intasend',
        }

    @override_settings(INTASEND_PUBLISHABLE_KEY=PUBLISHABLE, INTASEND_SECRET_KEY=SECRET,
                       PUBLIC_FRONTEND_URL='https://buddyup.app')
    @patch('apps.wallet.views.IntaSendClient')
    def test_checkout_is_created_and_returned(self, mock_client):
        instance = mock_client.return_value
        instance.is_configured.return_value = True
        instance.initiate_checkout.return_value = FlutterwaveResponse(
            success=True, status='success', message='',
            data={'id': 'chk_9', 'url': 'https://payment.intasend.com/checkout/chk_9/express/',
                  'signature': 'sig-9'},
            flutterwave_ref='chk_9',
        )

        response = self.client.post(self.url, self.payload, format='json')

        self.assertEqual(response.status_code, status.HTTP_200_OK, response.data)
        data = response.data['data']
        self.assertEqual(data['provider'], 'intasend')
        self.assertEqual(data['checkout_url'], 'https://payment.intasend.com/checkout/chk_9/express/')
        self.assertEqual(data['currency'], 'USD')

        tx = ArtifactTransaction.objects.get(tx_ref=data['tx_ref'])
        self.assertEqual(tx.payment_provider, 'intasend')
        self.assertEqual(tx.status, 'pending')
        # The stored checkout id is what confirm resolves the invoice from.
        self.assertEqual(tx.provider_ref, 'chk_9')
        self.assertEqual(str(tx.fiat_currency), 'USD')

        kwargs = instance.initiate_checkout.call_args.kwargs
        # api_ref must be our tx_ref: it is how a webhook matches the payment.
        self.assertEqual(kwargs['api_ref'], tx.tx_ref)
        self.assertEqual(kwargs['redirect_url'], 'https://buddyup.app/wallet')

    @override_settings(INTASEND_PUBLISHABLE_KEY='', INTASEND_SECRET_KEY='')
    @patch('apps.wallet.views.IntaSendClient')
    def test_missing_keys_return_a_clear_400(self, mock_client):
        mock_client.return_value.is_configured.return_value = False

        response = self.client.post(self.url, self.payload, format='json')

        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('not configured', response.data['message'])
        # The ledger row is created before the provider branch, so an
        # unconfigured attempt is recorded as a failed charge, not lost.
        tx = ArtifactTransaction.objects.get()
        self.assertEqual(tx.status, 'failed')
        self.assertEqual(tx.payment_provider, 'intasend')


class IntaSendConfirmTests(TestCase):
    """POST /wallet/purchase/confirm/ for an IntaSend checkout."""

    def setUp(self):
        user = User.objects.create_user(email='intasend-confirm@example.com', password='TestPass123!')
        self.profile = Profile.objects.create(
            user=user, username='intasend-confirm', display_name='IntaSend Confirm',
        )
        self.client = _authed_client(user)
        self.url = '/api/v1/wallet/purchase/confirm/'
        self.tx = ArtifactTransaction.objects.create(
            user=self.profile, transaction_type='purchase', artifact_type='burpee',
            quantity=3, direction='credit', status='pending',
            fiat_amount=3.00, fiat_currency='USD',
            payment_provider='intasend', tx_ref='bp-intasend01',
            provider_ref='chk_10',
            provider_response={'intasend': {'id': 'chk_10', 'signature': 'sig-10'}},
            description='Purchase 3 burpee(s)',
        )

    @override_settings(**CREDITS)
    @patch('apps.wallet.views.verify_payment')
    def test_unpaid_checkout_stays_pending(self, mock_verify):
        mock_verify.return_value = FlutterwaveResponse(
            success=False, status='pending',
            message='Invoice with specified id does not exist',
            data={'detail': 'Invoice with specified id does not exist'},
            flutterwave_ref='chk_10',
        )

        response = self.client.post(
            self.url, {'tx_ref': self.tx.tx_ref, 'provider': 'intasend',
                       'provider_ref': self.tx.tx_ref},
            format='json',
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK, response.data)
        self.assertEqual(response.data['data']['payment_state'], 'pending')
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.status, 'pending')
        self.profile.refresh_from_db()
        self.assertNotIn('burpee', self.profile.artifact_balance or {})

    @override_settings(**CREDITS)
    @patch('apps.wallet.views.verify_payment')
    def test_complete_invoice_credits_the_artifacts(self, mock_verify):
        mock_verify.return_value = FlutterwaveResponse(
            success=True, status='success', message='Payment complete.',
            data={'invoice_id': 'INV11', 'state': 'COMPLETE', 'value': 3.0,
                  'currency': 'USD', 'api_ref': self.tx.tx_ref},
            flutterwave_ref='INV11',
        )

        response = self.client.post(
            self.url, {'tx_ref': self.tx.tx_ref, 'provider': 'intasend',
                       'provider_ref': self.tx.tx_ref},
            format='json',
        )

        self.assertEqual(response.status_code, status.HTTP_201_CREATED, response.data)
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.status, 'completed')
        self.assertEqual(self.tx.flutterwave_id, 'INV11')
        self.profile.refresh_from_db()
        self.assertEqual(self.profile.artifact_balance.get('burpee'), 3)

    @override_settings(**CREDITS)
    @patch('apps.wallet.views.verify_payment')
    def test_amount_mismatch_is_flagged_and_never_credited(self, mock_verify):
        mock_verify.return_value = FlutterwaveResponse(
            success=True, status='success', message='',
            data={'invoice_id': 'INV12', 'state': 'COMPLETE', 'value': 99.0,
                  'currency': 'USD', 'api_ref': self.tx.tx_ref},
            flutterwave_ref='INV12',
        )

        response = self.client.post(
            self.url, {'tx_ref': self.tx.tx_ref, 'provider': 'intasend',
                       'provider_ref': self.tx.tx_ref},
            format='json',
        )

        self.assertEqual(response.status_code, status.HTTP_402_PAYMENT_REQUIRED)
        self.assertIn('mismatch', response.data['message'].lower())
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.status, 'failed')
        self.profile.refresh_from_db()
        self.assertNotIn('burpee', self.profile.artifact_balance or {})


@override_settings(INTASEND_WEBHOOK_SECRET=CHALLENGE)
class IntaSendWebhookTests(TestCase):
    """POST /wallet/intasend-webhook/ — the challenge and the settlement."""

    def setUp(self):
        user = User.objects.create_user(email='intasend-hook@example.com', password='TestPass123!')
        self.profile = Profile.objects.create(
            user=user, username='intasend-hook', display_name='IntaSend Hook',
        )
        self.client = APIClient()
        self.url = '/api/v1/wallet/intasend-webhook/'
        self.tx = ArtifactTransaction.objects.create(
            user=self.profile, transaction_type='purchase', artifact_type='burpee',
            quantity=3, direction='credit', status='pending',
            fiat_amount=3.00, fiat_currency='USD',
            payment_provider='intasend', tx_ref='bp-hook000001',
            provider_ref='chk_20',
            description='Purchase 3 burpee(s)',
        )

    @staticmethod
    def _payload(**overrides):
        body = {
            'topic': 'collection_event',
            'challenge': CHALLENGE,
            'invoice_id': 'INV20',
            'state': 'COMPLETE',
            'api_ref': 'bp-hook000001',
            'value': '3.00',
            'currency': 'USD',
            'provider': 'M-PESA',
        }
        body.update(overrides)
        return body

    def test_wrong_challenge_is_rejected(self):
        response = self.client.post(
            self.url, self._payload(challenge='not-the-challenge'), format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.status, 'pending')
        self.profile.refresh_from_db()
        self.assertNotIn('burpee', self.profile.artifact_balance or {})

    def test_missing_challenge_is_rejected(self):
        body = self._payload()
        del body['challenge']
        response = self.client.post(self.url, body, format='json')
        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)

    @override_settings(INTASEND_WEBHOOK_SECRET='')
    def test_unconfigured_secret_refuses_instead_of_crediting(self):
        # An endpoint with nothing to compare against must not credit artifacts
        # from an unauthenticated body — IntaSend shows the delivery as failed.
        response = self.client.post(self.url, self._payload(), format='json')
        self.assertEqual(response.status_code, status.HTTP_503_SERVICE_UNAVAILABLE)
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.status, 'pending')

    def test_complete_event_credits_exactly_once(self):
        first = self.client.post(self.url, self._payload(), format='json')
        self.assertEqual(first.status_code, status.HTTP_200_OK, first.data)
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.status, 'completed')
        self.assertEqual(self.tx.provider_ref, 'INV20')
        self.profile.refresh_from_db()
        self.assertEqual(self.profile.artifact_balance.get('burpee'), 3)

        # IntaSend does not retry, but replays happen — never double-credit.
        second = self.client.post(self.url, self._payload(), format='json')
        self.assertEqual(second.status_code, status.HTTP_200_OK, second.data)
        self.assertEqual(second.data['status'], 'ignored')
        self.profile.refresh_from_db()
        self.assertEqual(self.profile.artifact_balance.get('burpee'), 3)

    def test_amount_mismatch_is_refused_and_leaves_the_ledger_alone(self):
        response = self.client.post(
            self.url, self._payload(value='99.00'), format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.status, 'pending')
        self.profile.refresh_from_db()
        self.assertNotIn('burpee', self.profile.artifact_balance or {})

    def test_failed_purchase_leaves_the_pending_row_for_a_retry(self):
        # Only withdrawals are refunded on failure; a purchase the customer
        # abandoned stays pending so they can pay and confirm again.
        response = self.client.post(
            self.url, self._payload(state='FAILED', failed_reason='Request cancelled by user'),
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.status, 'pending')


class IntaSendPayoutClientTests(SimpleTestCase):
    """The Send Money client contract: initiate / status / outcome codes."""

    @override_settings(**CREDITS)
    @patch('apps.wallet.intasend.requests.request')
    def test_initiate_payout_posts_a_send_money_batch(self, mock_request):
        mock_request.return_value = _http(201, {
            'file_id': 'FILE1', 'tracking_id': 'TRACK1', 'nonce': 'n1',
            'status': 'Preview and approve', 'status_code': 'BP103',
            'transactions': [],
        })
        client = IntaSendClient()
        response = client.initiate_payout(
            amount=648, account='+254 712 345 678', idempotency_key='wd:bw-1',
            batch_reference='bw-1', narrative='BuddyUp Fit withdrawal bw-1',
        )
        args, kwargs = mock_request.call_args
        self.assertEqual(args[0], 'POST')
        self.assertTrue(args[1].endswith('send-money/initiate/'))
        headers = kwargs['headers']
        self.assertEqual(headers['Authorization'], f'Bearer {SECRET}')
        body = kwargs['json']
        self.assertEqual(body['currency'], 'KES')
        self.assertEqual(body['provider'], 'MPESA-B2C')
        self.assertEqual(body['requires_approval'], 'NO')
        self.assertEqual(body['batch_reference'], 'bw-1')
        self.assertEqual(len(body['transactions']), 1)
        tx = body['transactions'][0]
        # IntaSend wants the destination as digits only.
        self.assertEqual(tx['account'], '254712345678')
        self.assertEqual(tx['amount'], '648.00')
        self.assertEqual(tx['idempotency_key'], 'wd:bw-1')
        self.assertEqual(tx['narrative'], 'BuddyUp Fit withdrawal bw-1')
        self.assertTrue(response.success)
        self.assertEqual(response.flutterwave_ref, 'TRACK1')

    @override_settings(**CREDITS)
    @patch('apps.wallet.intasend.requests.request')
    def test_payout_status_reads_batch_and_transaction_codes(self, mock_request):
        mock_request.return_value = _http(200, {
            'tracking_id': 'TRACK1', 'status_code': 'BC100',
            'transactions': [{'transaction_id': 'T1', 'status_code': 'TS100'}],
        })
        response = IntaSendClient().payout_status('TRACK1')
        kwargs = mock_request.call_args.kwargs
        self.assertEqual(kwargs['json'], {'tracking_id': 'TRACK1'})
        self.assertEqual(response.success, True)
        self.assertEqual(response.flutterwave_ref, 'TRACK1')

    def test_payout_outcome_maps_send_money_codes(self):
        cases = [
            ({'status_code': 'BC100', 'transactions': [{'status_code': 'TS100'}]}, 'complete'),
            ({'status_code': 'BC100', 'transactions': [{'status_code': 'TS100'}, {'status_code': 'TF106'}]}, 'failed'),
            ({'status_code': 'BC100', 'transactions': [{'status_code': 'TP101'}]}, None),
            ({'status_code': 'BC100'}, 'complete'),
            ({'status_code': 'BF105'}, 'failed'),
            ({'status_code': 'BE111'}, 'failed'),
            ({'status_code': 'BP109'}, None),
        ]
        for payload, expected in cases:
            with self.subTest(payload=payload):
                self.assertEqual(payout_outcome(payload), expected)


class IntaSendPayoutWithdrawTests(TestCase):
    """POST /wallet/withdraw/ with provider=intasend + method=mpesa."""

    def setUp(self):
        user = User.objects.create_user(email='intasend-payout@example.com', password='TestPass123!')
        self.profile = Profile.objects.create(
            user=user, username='intasend-payout', display_name='IntaSend Payout',
            verification_status='id',
        )
        self.profile.artifact_balance = {'burpee': 20}
        self.profile.save()
        self.client = _authed_client(user)
        self.url = '/api/v1/wallet/withdraw/'
        self.payload = {
            'artifact_type': 'burpee', 'quantity': 10,
            'method': 'mpesa', 'provider': 'intasend',
            'phone_number': '+254712345678', 'confirmed': True, 'source': 'regular',
        }

    def test_successful_payout_opens_a_send_money_batch(self):
        with patch('apps.wallet.tasks.process_withdrawal') as mock_task, \
             patch('apps.wallet.views.IntaSendClient') as mock_client_cls:
            client = mock_client_cls.return_value
            client.is_configured.return_value = True
            client.initiate_payout.return_value = FlutterwaveResponse(
                success=True, status='success', message='',
                data={'tracking_id': 'TRACK-9', 'file_id': 'FILE-9',
                      'nonce': 'n9', 'status_code': 'BP103', 'transactions': []},
                flutterwave_ref='TRACK-9',
            )
            response = self.client.post(self.url, self.payload, format='json')

        self.assertEqual(response.status_code, status.HTTP_201_CREATED, response.data)
        self.assertIn('IntaSend', response.data['message'])
        tx = ArtifactTransaction.objects.get(transaction_type='withdrawal')
        self.assertEqual(tx.status, 'pending')
        self.assertEqual(tx.payment_provider, 'intasend')
        self.assertEqual(tx.provider_ref, 'TRACK-9')
        self.assertEqual(tx.flutterwave_id, 'TRACK-9')
        self.assertEqual(tx.flutterwave_response['intasend']['tracking_id'], 'TRACK-9')
        self.assertEqual(tx.flutterwave_response['intasend']['amount'], 1295)
        self.assertEqual(tx.flutterwave_response['intasend']['currency'], 'KES')
        # The reservation is real: 10 of the 20 burpees are held in escrow.
        self.profile.refresh_from_db()
        self.assertEqual((self.profile.artifact_balance or {}).get('burpee'), 10)

        kwargs = client.initiate_payout.call_args.kwargs
        self.assertEqual(kwargs['amount'], 1295)
        self.assertEqual(kwargs['account'], '254712345678')
        self.assertEqual(kwargs['currency'], 'KES')
        self.assertEqual(kwargs['provider'], 'MPESA-B2C')
        self.assertEqual(kwargs['idempotency_key'], f'wd:{tx.tx_ref}')
        self.assertEqual(kwargs['batch_reference'], tx.tx_ref)
        self.assertEqual(kwargs['callback_url'],
                         getattr(settings, 'INTASEND_CALLBACK_URL', '') or '')
        mock_task.delay.assert_called_once()

    def test_failed_initiate_refunds_the_reservation(self):
        with patch('apps.wallet.tasks.process_withdrawal') as mock_task, \
             patch('apps.wallet.views.IntaSendClient') as mock_client_cls:
            client = mock_client_cls.return_value
            client.is_configured.return_value = True
            client.initiate_payout.return_value = FlutterwaveResponse(
                success=False, status='error', message='Insufficient wallet balance',
                data={'type': 'client_error', 'errors': [{'detail': 'Insufficient balance'}]},
                flutterwave_ref=None,
            )
            response = self.client.post(self.url, self.payload, format='json')

        self.assertEqual(response.status_code, status.HTTP_402_PAYMENT_REQUIRED)
        self.assertIn('Insufficient wallet balance', response.data['message'])
        tx = ArtifactTransaction.objects.get(transaction_type='withdrawal')
        self.assertEqual(tx.status, 'failed')
        self.profile.refresh_from_db()
        self.assertEqual((self.profile.artifact_balance or {}).get('burpee'), 20)
        mock_task.delay.assert_not_called()

    def test_invalid_phone_refuses_and_refunds(self):
        response = self.client.post(
            self.url, {**self.payload, 'phone_number': 'not-a-phone'}, format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('valid M-Pesa', response.data['message'])
        tx = ArtifactTransaction.objects.get(transaction_type='withdrawal')
        self.assertEqual(tx.status, 'failed')
        self.profile.refresh_from_db()
        self.assertEqual((self.profile.artifact_balance or {}).get('burpee'), 20)

    def test_paypal_cannot_use_the_intasend_rail(self):
        response = self.client.post(
            self.url, {**self.payload, 'method': 'paypal', 'paypal_email': 'a@b.com'},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('M-Pesa only', response.data['message'])
        tx = ArtifactTransaction.objects.get(transaction_type='withdrawal')
        self.assertEqual(tx.status, 'failed')
        self.profile.refresh_from_db()
        self.assertEqual((self.profile.artifact_balance or {}).get('burpee'), 20)

    @override_settings(INTASEND_PUBLISHABLE_KEY='', INTASEND_SECRET_KEY='')
    def test_unconfigured_returns_503_and_refunds(self):
        response = self.client.post(self.url, self.payload, format='json')
        self.assertEqual(response.status_code, status.HTTP_503_SERVICE_UNAVAILABLE)
        tx = ArtifactTransaction.objects.get(transaction_type='withdrawal')
        self.assertEqual(tx.status, 'failed')
        self.profile.refresh_from_db()
        self.assertEqual((self.profile.artifact_balance or {}).get('burpee'), 20)


@override_settings(INTASEND_WEBHOOK_SECRET=CHALLENGE)
class IntaSendPayoutWebhookTests(TestCase):
    """send_money_event deliveries settle (or fail) a reserved withdrawal."""

    def setUp(self):
        user = User.objects.create_user(email='intasend-payhook@example.com', password='TestPass123!')
        self.profile = Profile.objects.create(
            user=user, username='intasend-payhook', display_name='IntaSend PayHook',
        )
        self.profile.artifact_balance = {'burpee': 20}
        self.profile.save()
        self.tx = reserve_withdrawal(
            self.profile, source='regular', artifact_type='burpee', quantity=5,
            fiat_amount=5.00, fiat_currency='USD', method='mpesa',
            phone_number='0712345678', tx_ref='bw-hookpayout1',
            idempotency_key='wd:bw-hookpayout1',
        )
        if self.tx is not None:
            self.tx.payment_provider = 'intasend'
            self.tx.provider_ref = 'TRACK-HOOK1'
            self.tx.flutterwave_response = {'wallet_source': 'regular'}
            self.tx.save(update_fields=['payment_provider', 'provider_ref', 'flutterwave_response'])
        self.client = APIClient()
        self.url = '/api/v1/wallet/intasend-webhook/'

    def _payload(self, **over):
        body = {
            'topic': 'send_money_event',
            'challenge': CHALLENGE,
            'tracking_id': 'TRACK-HOOK1',
            'batch_reference': 'bw-hookpayout1',
            'status': 'Processing payment',
            'status_code': 'BP109',
            'transactions': [{'transaction_id': 'T1', 'status_code': 'TP102'}],
        }
        body.update(over)
        return body

    def test_in_progress_batch_is_acked_and_left_pending(self):
        response = self.client.post(self.url, self._payload(), format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK, response.data)
        self.assertEqual(response.data['status'], 'ok')
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.status, 'pending')
        self.profile.refresh_from_db()
        self.assertEqual((self.profile.artifact_balance or {}).get('burpee'), 15)

    def test_completed_batch_settles_the_withdrawal(self):
        response = self.client.post(self.url, self._payload(
            status='Completed', status_code='BC100',
            transactions=[{'transaction_id': 'T1', 'status_code': 'TS100'}],
        ), format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK, response.data)
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.status, 'completed')
        # The withdrawal leaves the escrow; the user's tokens stay debited.
        self.profile.refresh_from_db()
        self.assertEqual((self.profile.artifact_balance or {}).get('burpee'), 15)

    def test_failed_batch_refunds_the_reservation(self):
        response = self.client.post(self.url, self._payload(
            status='Completed', status_code='BC100',
            transactions=[{'transaction_id': 'T1', 'status_code': 'TF106'}],
        ), format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK, response.data)
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.status, 'failed')
        self.profile.refresh_from_db()
        self.assertEqual((self.profile.artifact_balance or {}).get('burpee'), 20)
        self.assertTrue(ArtifactTransaction.objects.filter(transaction_type='refund').exists())


class IntaSendPayoutTaskTests(TestCase):
    """process_withdrawal polling for a Send Money batch."""

    def setUp(self):
        user = User.objects.create_user(email='intasend-task@example.com', password='TestPass123!')
        self.profile = Profile.objects.create(
            user=user, username='intasend-task', display_name='IntaSend Task',
        )
        self.profile.artifact_balance = {'burpee': 20}
        self.profile.save()
        self.tx = reserve_withdrawal(
            self.profile, source='regular', artifact_type='burpee', quantity=5,
            fiat_amount=5.00, fiat_currency='USD', method='mpesa',
            phone_number='0712345678', tx_ref='bw-taskpayout1',
            idempotency_key='wd:bw-taskpayout1',
        )
        if self.tx is not None:
            self.tx.payment_provider = 'intasend'
            self.tx.provider_ref = 'TRACK-TASK1'
            self.tx.flutterwave_response = {
                'wallet_source': 'regular',
                'intasend': {'tracking_id': 'TRACK-TASK1'},
            }
            self.tx.save(update_fields=[
                'payment_provider', 'provider_ref', 'flutterwave_response',
            ])

    @patch('apps.wallet.intasend.IntaSendClient')
    def test_completed_batch_settles_the_withdrawal(self, mock_client_cls):
        mock_client_cls.return_value.payout_status.return_value = FlutterwaveResponse(
            success=True, status='success', message='',
            data={'tracking_id': 'TRACK-TASK1', 'status_code': 'BC100',
                  'transactions': [{'status_code': 'TS100'}]},
            flutterwave_ref='TRACK-TASK1',
        )
        from apps.wallet.tasks import process_withdrawal
        process_withdrawal.apply(args=[str(self.tx.id)])
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.status, 'completed')

    @patch('apps.wallet.intasend.IntaSendClient')
    def test_failed_batch_refunds_the_reservation(self, mock_client_cls):
        mock_client_cls.return_value.payout_status.return_value = FlutterwaveResponse(
            success=True, status='success', message='',
            data={'tracking_id': 'TRACK-TASK1', 'status_code': 'BC100',
                  'transactions': [{'status_code': 'TF106'}]},
            flutterwave_ref='TRACK-TASK1',
        )
        from apps.wallet.tasks import process_withdrawal
        process_withdrawal.apply(args=[str(self.tx.id)])
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.status, 'failed')
        self.profile.refresh_from_db()
        self.assertEqual((self.profile.artifact_balance or {}).get('burpee'), 20)
        self.assertTrue(ArtifactTransaction.objects.filter(transaction_type='refund').exists())

    @patch('apps.wallet.intasend.IntaSendClient')
    def test_in_progress_batch_leaves_the_withdrawal_pending(self, mock_client_cls):
        mock_client_cls.return_value.payout_status.return_value = FlutterwaveResponse(
            success=True, status='success', message='',
            data={'tracking_id': 'TRACK-TASK1', 'status_code': 'BP109',
                  'transactions': [{'status_code': 'TP102'}]},
            flutterwave_ref='TRACK-TASK1',
        )
        from apps.wallet.tasks import process_withdrawal
        process_withdrawal.apply(args=[str(self.tx.id)])
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.status, 'pending')
