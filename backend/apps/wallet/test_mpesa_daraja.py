"""Direct Daraja (STK Push) integration: client units, settlement for
wallet/marketplace/gym rails, callback security, fallback behaviour, and
the callback-missed reconciliation sweep.

All Daraja HTTP is mocked; nothing here talks to Safaricom."""
import base64
from decimal import Decimal
from unittest import mock

from django.core.cache import cache
from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.gyms.models import Gym, GymMembership, GymTierSubscription
from apps.marketplace.models import Order, PaymentIntent
from apps.profiles.models import Profile
from apps.wallet import daraja
from apps.wallet.models import ArtifactTransaction
from apps.wallet.mpesa_settlement import settle_checkout

DARAJA_ON = {
    'MPESA_PROVIDER_ENABLED': True,
    'MPESA_CONSUMER_KEY': 'ck-test',
    'MPESA_CONSUMER_SECRET': 'cs-test',
    'MPESA_BUSINESS_SHORTCODE': '174379',
    'MPESA_PASSKEY': 'passkey-test',
    'MPESA_CALLBACK_URL': 'https://api.example.com/api/v1/wallet/mpesa/callback/',
    'MPESA_ENVIRONMENT': 'sandbox',
    'KES_PER_USD': 129.5,
}

CHECKOUT_ID = 'ws_CO_191220191020133456'


def _push_ok(checkout_id=CHECKOUT_ID):
    return daraja.DarajaResult(
        success=True, status='pending', message='Success. Request accepted for processing',
        checkout_request_id=checkout_id, merchant_request_id='16858-1234',
        response_code='0', data={'ResponseCode': '0', 'CheckoutRequestID': checkout_id},
    )


def _callback(checkout_id=CHECKOUT_ID, amount=130, code=0, desc='The service request is processed successfully.'):
    return {
        'Body': {
            'stkCallback': {
                'MerchantRequestID': '16858-1234',
                'CheckoutRequestID': checkout_id,
                'ResultCode': code,
                'ResultDesc': desc,
                'CallbackMetadata': {
                    'Item': [
                        {'Name': 'Amount', 'Value': amount},
                        {'Name': 'MpesaReceiptNumber', 'Value': 'NLJ7RT61SV'},
                        {'Name': 'PhoneNumber', 'Value': 254712345678},
                    ],
                } if code == 0 else None,
            },
        },
    }


def _make_user(email, username):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username.title())
    return user, profile


class DarajaClientUnitTests(TestCase):
    def test_password_is_base64_of_shortcode_passkey_timestamp(self):
        expected = base64.b64encode(b'174379mypass20240101120000').decode()
        self.assertEqual(daraja.stk_password('174379', 'mypass', '20240101120000'), expected)

    def test_normalize_phone(self):
        self.assertEqual(daraja.normalize_phone('0712 345 678'), '254712345678')
        self.assertEqual(daraja.normalize_phone('+254712345678'), '254712345678')
        self.assertEqual(daraja.normalize_phone('254712345678'), '254712345678')
        self.assertEqual(daraja.normalize_phone('712345678'), '')

    def test_account_reference_truncated_to_12(self):
        self.assertEqual(daraja.account_reference('bp-abcdef1234567890'), 'bpabcdef1234')

    def test_stk_push_posts_expected_body(self):
        captured = {}

        def fake_post(url, json, headers, timeout):
            captured['url'] = url
            captured['json'] = json
            resp = mock.Mock()
            resp.status_code = 200
            resp.json.return_value = {
                'MerchantRequestID': '16858-1234',
                'CheckoutRequestID': CHECKOUT_ID,
                'ResponseCode': '0',
                'ResponseDescription': 'Success. Request accepted for processing',
            }
            return resp

        with override_settings(**DARAJA_ON):
            cache.clear()
            with mock.patch('apps.wallet.daraja.requests.post', side_effect=fake_post), \
                 mock.patch('apps.wallet.daraja.requests.get') as mock_get:
                token_resp = mock.Mock()
                token_resp.json.return_value = {'access_token': 'tok-1', 'expires_in': 3599}
                mock_get.return_value = token_resp
                result = daraja.stk_push('+254712345678', 130, 'bp-abcdef123456', 'Test purchase')

        self.assertTrue(result.success)
        self.assertEqual(result.checkout_request_id, CHECKOUT_ID)
        body = captured['json']
        self.assertEqual(body['BusinessShortCode'], '174379')
        self.assertEqual(body['PartyA'], '254712345678')
        self.assertEqual(body['PartyB'], '174379')
        self.assertEqual(body['Amount'], 130)
        self.assertEqual(body['TransactionType'], 'CustomerPayBillOnline')
        self.assertEqual(body['AccountReference'], 'bpabcdef1234')
        decoded = base64.b64decode(body['Password']).decode()
        self.assertTrue(decoded.startswith('174379passkey-test'))
        self.assertTrue(captured['url'].endswith('/mpesa/stkpush/v1/processrequest'))


class DarajaWalletPurchaseTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_user('mpesa@example.com', 'mpesabuyer')
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def test_initiate_uses_daraja_and_records_kes(self):
        with override_settings(**DARAJA_ON), \
             mock.patch('apps.wallet.daraja.stk_push', return_value=_push_ok()) as push:
            resp = self.client.post(
                '/api/v1/wallet/purchase/initialize/',
                {'artifact_type': 'dumbbell', 'quantity': 10,
                 'payment_method': 'mpesa', 'mpesa_phone': '0712345678'},
                format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(resp.data['data']['provider'], 'daraja')
        self.assertEqual(resp.data['data']['currency'], 'KES')
        # 10 dumbbells × $0.10 = $1.00 → KES 129 (truncated) — never zero.
        self.assertEqual(resp.data['data']['amount'], 129)
        push.assert_called_once()
        self.assertEqual(push.call_args.args[0], '0712345678')
        self.assertEqual(push.call_args.args[1], 129)

        tx = ArtifactTransaction.objects.get(tx_ref=resp.data['data']['tx_ref'])
        self.assertEqual(tx.payment_provider, 'daraja')
        self.assertEqual(tx.provider_ref, CHECKOUT_ID)
        self.assertEqual(int(tx.provider_amount), 129)
        self.assertEqual(tx.status, 'pending')

    def test_callback_settles_once_and_replay_is_noop(self):
        with override_settings(**DARAJA_ON), \
             mock.patch('apps.wallet.daraja.stk_push', return_value=_push_ok()):
            init = self.client.post(
                '/api/v1/wallet/purchase/initialize/',
                {'artifact_type': 'dumbbell', 'quantity': 10,
                 'payment_method': 'mpesa', 'mpesa_phone': '0712345678'},
                format='json',
            )
        tx = ArtifactTransaction.objects.get(tx_ref=init.data['data']['tx_ref'])
        balance_before = (self.profile.artifact_balance or {}).get('dumbbell', 0)

        outcome = settle_checkout(CHECKOUT_ID, 129, _callback(amount=129), success=True)
        self.assertEqual(outcome, 'settled')
        tx.refresh_from_db()
        self.assertEqual(tx.status, 'completed')
        self.profile.refresh_from_db()
        self.assertEqual((self.profile.artifact_balance or {}).get('dumbbell', 0), balance_before + 10)

        # Replay: same callback again must not double-credit.
        outcome = settle_checkout(CHECKOUT_ID, 129, _callback(amount=129), success=True)
        self.assertEqual(outcome, 'already')
        self.profile.refresh_from_db()
        self.assertEqual((self.profile.artifact_balance or {}).get('dumbbell', 0), balance_before + 10)

    def test_callback_amount_mismatch_rejected(self):
        with override_settings(**DARAJA_ON), \
             mock.patch('apps.wallet.daraja.stk_push', return_value=_push_ok()):
            self.client.post(
                '/api/v1/wallet/purchase/initialize/',
                {'artifact_type': 'dumbbell', 'quantity': 10,
                 'payment_method': 'mpesa', 'mpesa_phone': '0712345678'},
                format='json',
            )
        outcome = settle_checkout(CHECKOUT_ID, 999, _callback(amount=999), success=True)
        self.assertEqual(outcome, 'mismatch')
        balance = (self.profile.refresh_from_db(), (self.profile.artifact_balance or {}).get('dumbbell', 0))[1]
        self.assertEqual(balance, 0)

    def test_unknown_checkout_id_ignored(self):
        outcome = settle_checkout('ws_UNKNOWN', 100, _callback(), success=True)
        self.assertEqual(outcome, 'unknown')

    def test_callback_endpoint_http_round_trip(self):
        with override_settings(**DARAJA_ON), \
             mock.patch('apps.wallet.daraja.stk_push', return_value=_push_ok()):
            init = self.client.post(
                '/api/v1/wallet/purchase/initialize/',
                {'artifact_type': 'dumbbell', 'quantity': 10,
                 'payment_method': 'mpesa', 'mpesa_phone': '0712345678'},
                format='json',
            )
        tx_ref = init.data['data']['tx_ref']
        resp = self.client.post(
            '/api/v1/wallet/mpesa/callback/', _callback(amount=129), format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(resp.data['ResultCode'], 0)
        tx = ArtifactTransaction.objects.get(tx_ref=tx_ref)
        self.assertEqual(tx.status, 'completed')

        # Confirm endpoint is a status read for Daraja purchases.
        confirm = self.client.post(
            '/api/v1/wallet/purchase/confirm/',
            {'tx_ref': tx_ref}, format='json',
        )
        self.assertEqual(confirm.status_code, status.HTTP_200_OK, confirm.data)
        self.assertEqual(confirm.data['data']['payment_state'], 'completed')

    def test_failed_callback_marks_purchase_failed(self):
        with override_settings(**DARAJA_ON), \
             mock.patch('apps.wallet.daraja.stk_push', return_value=_push_ok()):
            init = self.client.post(
                '/api/v1/wallet/purchase/initialize/',
                {'artifact_type': 'dumbbell', 'quantity': 10,
                 'payment_method': 'mpesa', 'mpesa_phone': '0712345678'},
                format='json',
            )
        resp = self.client.post(
            '/api/v1/wallet/mpesa/callback/',
            _callback(code=1032, desc='Request cancelled by user'), format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        tx = ArtifactTransaction.objects.get(tx_ref=init.data['data']['tx_ref'])
        self.assertEqual(tx.status, 'failed')

    def test_flutterwave_fallback_when_daraja_unconfigured(self):
        fw_resp = mock.Mock(
            success=True, status='pending', message='M-Pesa prompt sent',
            flutterwave_ref='fw-123', data={'id': 'fw-123'},
        )
        with mock.patch('apps.wallet.flutterwave.FlutterwaveClient.mpesa_stk_push', return_value=fw_resp):
            resp = self.client.post(
                '/api/v1/wallet/purchase/initialize/',
                {'artifact_type': 'dumbbell', 'quantity': 10,
                 'payment_method': 'mpesa', 'mpesa_phone': '0712345678'},
                format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(resp.data['data']['flutterwave_ref'], 'fw-123')
        tx = ArtifactTransaction.objects.latest('created_at')
        self.assertEqual(tx.payment_provider, 'flutterwave')


class DarajaMarketplaceTests(TestCase):
    def setUp(self):
        self.buyer_user, self.buyer = _make_user('buyer@example.com', 'buyer1')
        _, self.seller = _make_user('seller@example.com', 'seller1')
        self.order = Order.objects.create(
            buyer=self.buyer, spent_usd=Decimal('10.00'), payment_status='unpaid',
        )
        self.client = APIClient()
        self.client.force_authenticate(self.buyer_user)

    def test_checkout_initiates_daraja_and_callback_pays_order(self):
        with override_settings(**DARAJA_ON), \
             mock.patch('apps.wallet.daraja.stk_push', return_value=_push_ok()) as push:
            resp = self.client.post(
                '/api/v1/marketplace/orders/payment-intents/',
                {'order_id': str(self.order.id), 'method': 'mpesa', 'phone': '0712345678'},
                format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        # $10 × 129.5 = KES 1295 exactly.
        self.assertEqual(push.call_args.args[1], 1295)
        intent = PaymentIntent.objects.latest('created_at')
        self.assertEqual(intent.provider, 'daraja')
        self.assertEqual(intent.provider_reference, CHECKOUT_ID)
        self.assertEqual(int(intent.provider_amount_kes), 1295)
        self.assertEqual(intent.status, 'awaiting_confirmation')
        self.order.refresh_from_db()
        self.assertEqual(self.order.payment_status, 'pending')
        self.assertEqual(self.order.payment_provider, 'daraja')

        outcome = settle_checkout(CHECKOUT_ID, 1295, _callback(amount=1295), success=True)
        self.assertEqual(outcome, 'settled')
        intent.refresh_from_db()
        self.assertEqual(intent.status, 'succeeded')
        self.order.refresh_from_db()
        self.assertEqual(self.order.payment_status, 'paid')
        self.assertEqual(self.order.payment_reference, CHECKOUT_ID)

        # Replay is a no-op.
        self.assertEqual(
            settle_checkout(CHECKOUT_ID, 1295, _callback(amount=1295), success=True),
            'already',
        )


class DarajaGymTierTests(TestCase):
    def setUp(self):
        self.owner_user, self.owner = _make_user('owner@example.com', 'gymowner')
        self.gym = Gym.objects.create(
            name='Karura Gym', handle='karura-gym', category='fitness',
            location_country='KE',
        )
        GymMembership.objects.create(gym=self.gym, member=self.owner, role='owner')
        self.client = APIClient()
        self.client.force_authenticate(self.owner_user)

    def test_tier_checkout_daraja_and_callback_activates(self):
        with override_settings(**DARAJA_ON), \
             mock.patch('apps.wallet.daraja.stk_push', return_value=_push_ok()):
            resp = self.client.post(
                f'/api/v1/gyms/{self.gym.handle}/tier/checkout/',
                {'tier': 'midlevel', 'method': 'mpesa', 'mpesa_phone': '0712345678'},
                format='json',
            )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(resp.data['data']['provider'], 'daraja')
        self.assertEqual(resp.data['data']['checkout_request_id'], CHECKOUT_ID)
        sub = GymTierSubscription.objects.get(gym=self.gym)
        self.assertEqual(sub.mpesa_checkout_request_id, CHECKOUT_ID)
        self.assertIsNotNone(sub.mpesa_amount_kes)
        self.assertIsNone(sub.mpesa_settled_at)

        kes = sub.mpesa_amount_kes
        outcome = settle_checkout(CHECKOUT_ID, kes, _callback(amount=kes), success=True)
        self.assertEqual(outcome, 'settled')
        sub.refresh_from_db()
        self.assertIsNotNone(sub.mpesa_settled_at)
        self.assertEqual(sub.status, GymTierSubscription.ACTIVE)
        self.assertIsNotNone(sub.current_period_end)
        self.gym.refresh_from_db()
        self.assertEqual(self.gym.tier, 'midlevel')

        # Confirm is a status read once settled.
        confirm = self.client.post(
            f'/api/v1/gyms/{self.gym.handle}/tier/confirm/',
            {'tx_ref': sub.flutterwave_tx_ref, 'checkout_request_id': CHECKOUT_ID},
            format='json',
        )
        self.assertEqual(confirm.status_code, status.HTTP_200_OK, confirm.data)
        self.assertTrue(confirm.data['success'])
        self.assertEqual(confirm.data['data']['payment_state'], 'completed')


class DarajaReconcileTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_user('sweep@example.com', 'sweepuser')
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def test_sweep_queries_and_settles_stale_pending(self):
        with override_settings(**DARAJA_ON), \
             mock.patch('apps.wallet.daraja.stk_push', return_value=_push_ok()):
            init = self.client.post(
                '/api/v1/wallet/purchase/initialize/',
                {'artifact_type': 'dumbbell', 'quantity': 10,
                 'payment_method': 'mpesa', 'mpesa_phone': '0712345678'},
                format='json',
            )
        tx = ArtifactTransaction.objects.get(tx_ref=init.data['data']['tx_ref'])
        ArtifactTransaction.objects.filter(pk=tx.pk).update(
            created_at=timezone.now() - timezone.timedelta(minutes=10),
        )

        query_payload = {
            'ResponseCode': '0',
            'ResultCode': '0',
            'ResultDesc': 'The service request is processed successfully.',
            'CheckoutRequestID': CHECKOUT_ID,
            'CallbackMetadata': {
                'Item': [
                    {'Name': 'Amount', 'Value': 129},
                    {'Name': 'MpesaReceiptNumber', 'Value': 'NLJ7RT61SV'},
                ],
            },
        }
        from apps.wallet.tasks import reconcile_pending_mpesa

        with override_settings(**DARAJA_ON), mock.patch(
            'apps.wallet.daraja.stk_query',
            return_value=daraja.DarajaResult(
                success=True, status='pending', message='',
                checkout_request_id=CHECKOUT_ID, response_code='0', data=query_payload,
            ),
        ):
            summary = reconcile_pending_mpesa.run()
        self.assertEqual(summary['settled'], 1)
        tx.refresh_from_db()
        self.assertEqual(tx.status, 'completed')
