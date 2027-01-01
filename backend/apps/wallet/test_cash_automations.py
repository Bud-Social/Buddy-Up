"""Tests for the fiat cash wallet, encrypted saved methods and automations.

Covers the new "deposit to wallet" (cash balance, no artifact conversion),
P2P cash send, encrypted SavedPaymentMethod storage, and automated
withdrawal rules that reuse the guarded withdrawal view.
"""
import json
from decimal import Decimal
from unittest.mock import patch

from django.db import connection
from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient
from rest_framework_simplejwt.tokens import RefreshToken

from apps.accounts.models import User
from apps.profiles.models import Profile
from apps.wallet import automations as wd_auto
from apps.wallet import cash as cash_ledger
from apps.wallet.intasend import FlutterwaveResponse
from apps.wallet.models import (
    ArtifactTransaction, SavedPaymentMethod, WalletCashEntry,
    WalletTopUp, WithdrawalAutomation,
)

PUBLISHABLE = 'ISPubKey_test_00000000-0000-0000-0000-000000000001'
SECRET = 'ISSecretKey_test_00000000-0000-0000-0000-000000000002'
CREDITS = {
    'INTASEND_PUBLISHABLE_KEY': PUBLISHABLE,
    'INTASEND_SECRET_KEY': SECRET,
    'INTASEND_WEBHOOK_SECRET': 'challenge-secret',
    'INTASEND_API_URL': '',
}


def _authed_client(user):
    client = APIClient()
    refresh = RefreshToken.for_user(user)
    client.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
    return client


def _make_profile(email='cash@example.com', username='cashuser', **profile_kwargs):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(
        user=user, username=username, display_name=username.title(),
        verification_status='id', **profile_kwargs,
    )
    return user, profile


class CashLedgerTests(TestCase):
    def setUp(self):
        self.user, self.sender = _make_profile('sender@example.com', 'sender')
        _, self.recipient = _make_profile('recv@example.com', 'receiver')

    def test_topup_settlement_credits_cash_balance_once(self):
        topup = cash_ledger.create_topup(self.sender, Decimal('50.00'))
        self.assertEqual(topup.status, 'pending')
        cash_ledger.settle_topup(topup, provider_ref='INV-1')
        self.assertEqual(cash_ledger.cash_balance(self.sender), Decimal('50.00'))
        # Idempotent: a second settlement must not credit twice.
        cash_ledger.settle_topup(topup, provider_ref='INV-1')
        self.assertEqual(cash_ledger.cash_balance(self.sender), Decimal('50.00'))
        self.assertEqual(
            WalletCashEntry.objects.filter(profile=self.sender, kind='topup').count(), 1,
        )
        # The movement is visible in the transaction history feed.
        self.assertTrue(
            ArtifactTransaction.objects.filter(
                user=self.sender, transaction_type='topup', artifact_type='cash',
            ).exists(),
        )

    def test_send_cash_moves_both_sides_and_writes_history(self):
        topup = cash_ledger.create_topup(self.sender, Decimal('100.00'))
        cash_ledger.settle_topup(topup)

        result = cash_ledger.send_cash(
            sender=self.sender, recipient=self.recipient,
            amount=Decimal('30.00'), message='Lunch',
        )
        self.assertEqual(result['new_balance'], Decimal('70.00'))
        self.assertEqual(cash_ledger.cash_balance(self.sender), Decimal('70.00'))
        self.assertEqual(cash_ledger.cash_balance(self.recipient), Decimal('30.00'))
        self.assertTrue(ArtifactTransaction.objects.filter(
            user=self.sender, transaction_type='cash_send', direction='debit').exists())
        self.assertTrue(ArtifactTransaction.objects.filter(
            user=self.recipient, transaction_type='cash_receive', direction='credit').exists())

    def test_send_more_than_balance_is_rejected_and_moves_nothing(self):
        topup = cash_ledger.create_topup(self.sender, Decimal('10.00'))
        cash_ledger.settle_topup(topup)
        with self.assertRaises(cash_ledger.CashError):
            cash_ledger.send_cash(
                sender=self.sender, recipient=self.recipient, amount=Decimal('30.00'),
            )
        self.assertEqual(cash_ledger.cash_balance(self.sender), Decimal('10.00'))
        self.assertEqual(cash_ledger.cash_balance(self.recipient), Decimal('0.00'))

    def test_send_to_self_rejected(self):
        with self.assertRaises(cash_ledger.CashError):
            cash_ledger.send_cash(
                sender=self.sender, recipient=self.sender, amount=Decimal('1.00'),
            )

    def test_send_idempotent_replay_does_not_double_move(self):
        topup = cash_ledger.create_topup(self.sender, Decimal('100.00'))
        cash_ledger.settle_topup(topup)
        kwargs = dict(sender=self.sender, recipient=self.recipient,
                      amount=Decimal('25.00'), idempotency_key='idem-123')
        first = cash_ledger.send_cash(**kwargs)
        second = cash_ledger.send_cash(**kwargs)
        self.assertFalse(first.get('idempotent_replay'))
        self.assertTrue(second.get('idempotent_replay'))
        self.assertEqual(cash_ledger.cash_balance(self.sender), Decimal('75.00'))
        self.assertEqual(cash_ledger.cash_balance(self.recipient), Decimal('25.00'))

    def test_balance_endpoint_reports_cash_balance(self):
        cash_ledger.settle_topup(cash_ledger.create_topup(self.sender, Decimal('12.50')))
        client = _authed_client(self.user)
        resp = client.get('/api/v1/wallet/balance/')
        self.assertEqual(resp.status_code, 200, resp.data)
        self.assertEqual(float(resp.data['data']['cash_balance']), 12.50)


class CashSendAPITests(TestCase):
    def setUp(self):
        self.user, self.sender = _make_profile('cs-sender@example.com', 'cssender')
        _, self.recipient = _make_profile('cs-recv@example.com', 'csreceiver')
        cash_ledger.settle_topup(cash_ledger.create_topup(self.sender, Decimal('40.00')))
        self.client = _authed_client(self.user)

    def test_send_endpoint_happy_path(self):
        resp = self.client.post('/api/v1/wallet/send-cash/', {
            'username': '@csreceiver', 'amount': '15.00', 'message': 'Hey',
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        self.assertEqual(float(resp.data['data']['new_balance']), 25.00)

    def test_send_endpoint_unknown_user_404(self):
        resp = self.client.post('/api/v1/wallet/send-cash/', {
            'username': 'nobody-here', 'amount': '5.00',
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_404_NOT_FOUND)

    def test_send_endpoint_insufficient_400(self):
        resp = self.client.post('/api/v1/wallet/send-cash/', {
            'username': 'csreceiver', 'amount': '999.00',
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)


class SavedPaymentMethodTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_profile('spm@example.com', 'spmuser')
        self.client = _authed_client(self.user)
        self.url = '/api/v1/wallet/saved-payment-methods/'

    def test_create_mpesa_method_encrypts_payload_and_hides_it(self):
        resp = self.client.post(self.url, {
            'provider': 'mpesa',
            'payload': {'phone': '+254712345678'},
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        method_id = resp.data['data']['id']
        self.assertNotIn('payload', resp.data['data'])

        # The API list never returns the secret.
        listing = self.client.get(self.url)
        self.assertEqual(listing.status_code, 200)
        self.assertNotIn('payload', listing.data['data'][0])

        # The stored column is Fernet ciphertext, not the raw phone.
        with connection.cursor() as cur:
            cur.execute(
                "SELECT payload FROM wallet_saved_payment_method WHERE id = %s",
                [str(method_id)],
            )
            raw = cur.fetchone()[0]
        self.assertTrue(raw.startswith('f1:'))
        self.assertNotIn('254712345678', raw)

        # The model decrypts back to the phone for the owner's flows.
        method = SavedPaymentMethod.objects.get(pk=method_id)
        self.assertEqual(json.loads(method.payload)['phone'], '+254712345678')

    def test_invalid_mpesa_phone_rejected(self):
        resp = self.client.post(self.url, {
            'provider': 'mpesa', 'payload': {'phone': '12'},
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)

    def test_create_bank_method_requires_fields(self):
        resp = self.client.post(self.url, {
            'provider': 'bank',
            'payload': {'bank_code': '06', 'account_number': '123456'},
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)

    def test_delete_method(self):
        method = SavedPaymentMethod.objects.create(
            profile=self.profile, provider='paypal',
            payload=json.dumps({'email': 'a@b.com'}),
        )
        resp = self.client.delete(f'{self.url}{method.id}/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertFalse(SavedPaymentMethod.objects.filter(pk=method.id).exists())

    def test_cannot_delete_another_users_method(self):
        _, other = _make_profile('other@example.com', 'otheruser')
        method = SavedPaymentMethod.objects.create(
            profile=other, provider='paypal', payload=json.dumps({'email': 'x@y.com'}),
        )
        resp = self.client.delete(f'{self.url}{method.id}/')
        self.assertEqual(resp.status_code, status.HTTP_404_NOT_FOUND)


class TopUpFlowTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_profile('topup@example.com', 'topupuser')
        self.client = _authed_client(self.user)

    @override_settings(**CREDITS)
    def test_initialize_topup_returns_checkout(self):
        with patch('apps.wallet.views.IntaSendClient') as mock_cls:
            inst = mock_cls.return_value
            inst.is_configured.return_value = True
            inst.initiate_checkout.return_value = FlutterwaveResponse(
                success=True, status='success', message='',
                data={'id': 'CHK-1', 'url': 'https://checkout.test/CHK-1'},
                flutterwave_ref='CHK-1',
            )
            resp = self.client.post('/api/v1/wallet/topups/', {
                'amount': '25.00', 'payment_method': 'card',
            }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        self.assertEqual(resp.data['data']['checkout_url'], 'https://checkout.test/CHK-1')
        self.assertTrue(WalletTopUp.objects.filter(tx_ref__startswith='wt-').exists())

    @override_settings(**CREDITS)
    def test_confirm_topup_credits_cash_balance(self):
        topup = cash_ledger.create_topup(self.profile, Decimal('25.00'))
        topup.provider = 'intasend'
        topup.provider_ref = 'INV-1'
        topup.provider_response = {'intasend': {'invoice_id': 'INV-1'}}
        topup.save()

        invoice = {
            'state': 'COMPLETE', 'value': '25.00', 'currency': 'USD',
            'invoice_id': 'INV-1', 'api_ref': topup.tx_ref,
        }
        with patch('apps.wallet.views.verify_payment') as mock_verify:
            mock_verify.return_value = FlutterwaveResponse(
                success=True, status='success', message='', data=invoice,
                flutterwave_ref='INV-1',
            )
            resp = self.client.post('/api/v1/wallet/topups/confirm/', {
                'tx_ref': topup.tx_ref,
            }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        self.assertEqual(float(resp.data['data']['cash_balance']), 25.00)
        self.assertEqual(cash_ledger.cash_balance(self.profile), Decimal('25.00'))

    def test_confirm_unknown_tx_404(self):
        resp = self.client.post('/api/v1/wallet/topups/confirm/', {'tx_ref': 'wt-nope'}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_404_NOT_FOUND)


class AutomationRuleTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_profile('auto@example.com', 'autouser')
        self.profile.artifact_balance = {'burpee': 20}
        self.profile.save()
        self.client = _authed_client(self.user)
        self.method = SavedPaymentMethod.objects.create(
            profile=self.profile, provider='mpesa',
            payload=json.dumps({'phone': '+254712345678'}),
        )
        self.list_url = '/api/v1/wallet/withdrawal-automations/'

    def test_create_interval_automation(self):
        resp = self.client.post(self.list_url, {
            'saved_payment_method_id': str(self.method.id),
            'trigger': 'interval', 'interval_days': 7,
            'source': 'regular', 'artifact_type': 'burpee', 'quantity': 5,
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        self.assertEqual(resp.data['data']['provider'], 'mpesa')
        self.assertNotIn('payload', resp.data['data'])
        self.assertEqual(WithdrawalAutomation.objects.count(), 1)

    def test_minimum_requires_threshold(self):
        resp = self.client.post(self.list_url, {
            'saved_payment_method_id': str(self.method.id),
            'trigger': 'minimum', 'source': 'regular',
            'artifact_type': 'burpee', 'quantity': 5,
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)

    def test_cannot_bind_another_users_method(self):
        _, other = _make_profile('auto2@example.com', 'autouser2')
        foreign = SavedPaymentMethod.objects.create(
            profile=other, provider='mpesa', payload=json.dumps({'phone': '+254700000000'}),
        )
        resp = self.client.post(self.list_url, {
            'saved_payment_method_id': str(foreign.id),
            'trigger': 'interval', 'interval_days': 7,
            'artifact_type': 'burpee', 'quantity': 1,
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_404_NOT_FOUND)

    def test_due_logic_interval_and_minimum(self):
        interval = WithdrawalAutomation.objects.create(
            profile=self.profile, saved_payment_method=self.method,
            trigger='interval', interval_days=7, source='regular',
            artifact_type='burpee', quantity=5,
        )
        due, _ = wd_auto.automation_is_due(interval)
        self.assertTrue(due)
        interval.last_run_at = timezone.now()
        interval.save()
        due, reason = wd_auto.automation_is_due(interval)
        self.assertFalse(due)
        self.assertEqual(reason, 'interval not elapsed')

        minimum = WithdrawalAutomation.objects.create(
            profile=self.profile, saved_payment_method=self.method,
            trigger='minimum', minimum_allowed=Decimal('10.00'), source='regular',
            artifact_type='burpee', quantity=5,
        )
        # 20 burpees * $1 = $20 >= $10.
        due, _ = wd_auto.automation_is_due(minimum)
        self.assertTrue(due)
        minimum.minimum_allowed = Decimal('100.00')
        minimum.save()
        due, reason = wd_auto.automation_is_due(minimum)
        self.assertFalse(due)
        self.assertEqual(reason, 'below minimum')

    @override_settings(**CREDITS)
    def test_run_endpoint_executes_withdrawal_through_guarded_view(self):
        automation = WithdrawalAutomation.objects.create(
            profile=self.profile, saved_payment_method=self.method,
            trigger='interval', interval_days=7, source='regular',
            artifact_type='burpee', quantity=10,
        )
        with patch('apps.wallet.tasks.process_withdrawal') as mock_task, \
             patch('apps.wallet.views.IntaSendClient') as mock_client_cls:
            inst = mock_client_cls.return_value
            inst.is_configured.return_value = True
            inst.initiate_payout.return_value = FlutterwaveResponse(
                success=True, status='success', message='',
                data={'tracking_id': 'TRACK-AUTO', 'status_code': 'BP103'},
                flutterwave_ref='TRACK-AUTO',
            )
            resp = self.client.post(f'{self.list_url}{automation.id}/run/', {}, format='json')

        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        automation.refresh_from_db()
        self.assertEqual(automation.last_run_status, 'success')
        self.assertEqual(automation.run_count, 1)
        tx = ArtifactTransaction.objects.get(transaction_type='withdrawal')
        self.assertEqual(tx.payment_provider, 'intasend')
        self.assertEqual(tx.provider_ref, 'TRACK-AUTO')
        # Reservation moved 10 of 20 burpees into escrow.
        self.profile.refresh_from_db()
        self.assertEqual((self.profile.artifact_balance or {}).get('burpee'), 10)
        mock_task.delay.assert_called_once()

    def test_toggle_and_delete_automation(self):
        automation = WithdrawalAutomation.objects.create(
            profile=self.profile, saved_payment_method=self.method,
            trigger='interval', interval_days=7,
            artifact_type='burpee', quantity=1,
        )
        resp = self.client.patch(f'{self.list_url}{automation.id}/', {'is_active': False}, format='json')
        self.assertEqual(resp.status_code, 200, resp.data)
        automation.refresh_from_db()
        self.assertFalse(automation.is_active)

        resp = self.client.delete(f'{self.list_url}{automation.id}/')
        self.assertEqual(resp.status_code, 200)
        self.assertFalse(WithdrawalAutomation.objects.filter(id=automation.id).exists())
