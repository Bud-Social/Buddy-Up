"""Tests for the creator cash-payout flow (safe, provider-verified settlement).

The payout reserves value via double-entry, creates a Flutterwave bank transfer,
and completes ONLY via a verified provider result (process_withdrawal), refunding
through the one refund path on failure. PAYOUTS_ENABLED gates it (default off).
"""

from unittest.mock import patch, MagicMock
from django.test import TestCase, override_settings
from rest_framework.test import APIClient
from rest_framework import status
from rest_framework_simplejwt.tokens import RefreshToken

from apps.wallet.models import ArtifactTransaction
from apps.accounts.models import User
from apps.profiles.models import Profile


class PayoutRequestTests(TestCase):
    def setUp(self):
        u = User.objects.create_user(email='payout@example.com', password='TestPass123!')
        self.profile = Profile.objects.create(user=u, username='payout-user', display_name='Payout', verification_status='id')
        # Give the creator a balance to pay out from.
        self.profile.creator_balance = {'burpee': 100}
        self.profile.save()
        c = APIClient()
        refresh = RefreshToken.for_user(u)
        c.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
        self.client = c

    def _url(self):
        return '/api/v1/wallet/payout-request/'

    def _payload(self):
        return {
            'amount': '30', 'artifact_type': 'burpee',
            'method': 'bank_transfer',
            'bank_account': '1234567890', 'bank_code': '044', 'account_name': 'Payout User',
        }

    @override_settings(PAYOUTS_ENABLED=False)
    def test_disabled_returns_503(self):
        r = self.client.post(self._url(), self._payload(), format='json')
        self.assertEqual(r.status_code, status.HTTP_503_SERVICE_UNAVAILABLE)

    @override_settings(PAYOUTS_ENABLED=True)
    @patch('apps.wallet.tasks.process_withdrawal')
    @patch('apps.wallet.views.FlutterwaveClient')
    def test_successful_bank_payout_creates_pending_and_settles_later(self, mock_fw, mock_task):
        fw = MagicMock()
        fw.create_transfer_recipient.return_value = MagicMock(success=True, data={'id': 'recip_1'})
        fw.initiate_transfer.return_value = MagicMock(success=True, flutterwave_ref='tr_1', data={'id': 'tr_1'})
        mock_fw.return_value = fw

        r = self.client.post(self._url(), self._payload(), format='json')
        self.assertEqual(r.status_code, status.HTTP_201_CREATED)
        tx = ArtifactTransaction.objects.get(transaction_type='payout')
        self.assertEqual(tx.status, 'pending')
        self.assertEqual(tx.flutterwave_id, 'tr_1')
        mock_task.delay.assert_called_once_with(str(tx.id))

    @override_settings(PAYOUTS_ENABLED=True)
    @patch("apps.wallet.tasks.process_withdrawal")
    @patch('apps.wallet.views.FlutterwaveClient')
    def test_transfer_initiation_failure_refunds(self, mock_fw, mock_task):
        fw = MagicMock()
        fw.create_transfer_recipient.return_value = MagicMock(success=True, data={'id': 'recip_1'})
        fw.initiate_transfer.return_value = MagicMock(success=False, message='declined', data=None)
        mock_fw.return_value = fw

        r = self.client.post(self._url(), self._payload(), format='json')
        self.assertEqual(r.status_code, status.HTTP_402_PAYMENT_REQUIRED)
        tx = ArtifactTransaction.objects.get(transaction_type='payout')
        self.assertEqual(tx.status, 'failed')  # refund path marked failed
        mock_task.delay.assert_not_called()

    @override_settings(PAYOUTS_ENABLED=True)
    @patch("apps.wallet.tasks.process_withdrawal")
    @patch('apps.wallet.views.FlutterwaveClient')
    def test_recipient_creation_failure_refunds(self, mock_fw, mock_task):
        fw = MagicMock()
        fw.create_transfer_recipient.return_value = MagicMock(success=False, message='bad bank', data=None)
        mock_fw.return_value = fw
        r = self.client.post(self._url(), self._payload(), format='json')
        self.assertEqual(r.status_code, status.HTTP_400_BAD_REQUEST)
        tx = ArtifactTransaction.objects.get(transaction_type='payout')
        self.assertEqual(tx.status, 'failed')
        mock_task.delay.assert_not_called()

    @override_settings(PAYOUTS_ENABLED=True)
    def test_unsupported_method_rejected(self):
        r = self.client.post(self._url(), {**self._payload(), 'method': 'mpesa'}, format='json')
        self.assertEqual(r.status_code, status.HTTP_400_BAD_REQUEST)

    @override_settings(PAYOUTS_ENABLED=True)
    def test_insufficient_balance_refuses(self):
        self.profile.creator_balance = {'burpee': 0}
        self.profile.save()
        r = self.client.post(self._url(), self._payload(), format='json')
        self.assertEqual(r.status_code, status.HTTP_400_BAD_REQUEST)