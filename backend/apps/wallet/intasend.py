"""IntaSend payment and payout client.

Normalized to the ``FlutterwaveResponse`` shape used by the other wallet
providers so it can be dropped into ``payments.get_client`` / ``verify_payment``.

Supported operations:
- Checkout (initialize a payment) → returns checkout URL + invoice reference
- Verify a completed payment by invoice reference
- Payout / disbursement to bank or mobile money
- Webhook event validation

Configuration (via Django settings / env):
    INTASEND_PUBLISHABLE_KEY  - public/publishable key
    INTASEND_SECRET_KEY       - secret key
    INTASEND_API_URL          - base API URL (defaults to sandbox)
    INTASEND_TEST_MODE        - 'true' uses the sandbox base URL
    INTASEND_WEBHOOK_SECRET   - secret used to validate incoming webhooks
"""
from __future__ import annotations

from dataclasses import dataclass
from typing import Optional

import requests
from django.conf import settings


@dataclass
class FlutterwaveResponse:
    success: bool
    status: str
    message: str
    data: dict | None
    flutterwave_ref: str | None
    transport_error: bool = False


class IntaSendClient:
    """Minimal IntaSend client normalized to ``FlutterwaveResponse``."""

    def __init__(self):
        self.publishable_key = getattr(settings, 'INTASEND_PUBLISHABLE_KEY', '')
        self.secret_key = getattr(settings, 'INTASEND_SECRET_KEY', '')
        self.test_mode = bool(getattr(settings, 'INTASEND_TEST_MODE', True))
        self.webhook_secret = getattr(settings, 'INTASEND_WEBHOOK_SECRET', '')

        default_base = (
            'https://sandbox.payment.intasend.com/api/v1/'
            if self.test_mode
            else 'https://payment.intasend.com/api/v1/'
        )
        self.base_url = getattr(settings, 'INTASEND_API_URL', default_base).rstrip('/') + '/'

        self.headers = {
            'Authorization': f'Bearer {self.secret_key}',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
        }

    def is_configured(self) -> bool:
        return bool(self.secret_key and self.publishable_key)

    def _request(self, method: str, path: str, **kwargs) -> FlutterwaveResponse:
        url = f'{self.base_url}{path.lstrip("/")}'
        try:
            res = requests.request(
                method, url, headers=self.headers, timeout=30, **kwargs
            )
            try:
                data = res.json()
            except ValueError:
                data = {}
            ok = res.status_code < 400 and bool(data.get('success') or data.get('status') == 'success')
            payload = data.get('data', data) if isinstance(data, dict) else {}
            ref = ''
            if isinstance(payload, dict):
                ref = str(
                    payload.get('invoice')
                    or payload.get('id')
                    or payload.get('reference')
                    or payload.get('api_ref')
                    or payload.get('transaction', {}).get('id', '')
                )
            return FlutterwaveResponse(
                success=ok,
                status='success' if ok else 'error',
                message=data.get('message', data.get('detail', '')) if isinstance(data, dict) else str(data),
                data=payload if isinstance(payload, dict) else {'raw': payload},
                flutterwave_ref=ref or None,
                transport_error=False,
            )
        except requests.RequestException as e:
            return FlutterwaveResponse(
                success=False,
                status='error',
                message=str(e),
                data=None,
                flutterwave_ref=None,
                transport_error=True,
            )


    # ── Checkout / payment initialization ──────────────────────────────

    def initiate_checkout(
        self,
        *,
        amount: float,
        currency: str = 'USD',
        email: str = '',
        first_name: str = '',
        last_name: str = '',
        phone_number: str = '',
        country: str = 'KE',
        redirect_url: str = '',
        api_ref: Optional[str] = None,
        metadata: dict | None = None,
    ) -> FlutterwaveResponse:
        """Initialize an IntaSend checkout session.

        Returns a checkout URL the client should redirect the user to, plus the
        invoice/api reference used to verify the payment afterward.
        """
        payload = {
            'amount': float(amount),
            'currency': currency,
            'email': email,
            'first_name': first_name,
            'last_name': last_name,
            'phone_number': phone_number,
            'country': country,
            'redirect_url': redirect_url or getattr(
                settings, 'INTASEND_CALLBACK_URL', ''
            ),
            'api_ref': api_ref or '',
            'metadata': metadata or {},
        }
        return self._request('POST', 'checkout/', json=payload)

    def verify_payment(self, reference: str) -> FlutterwaveResponse:
        """Verify a checkout payment by its invoice / api reference."""
        return self._request('GET', f'checkout/confirm/{reference}/')

    # ── Payout / disbursement ──────────────────────────────────────────

    def create_payout(
        self,
        *,
        amount: float,
        currency: str = 'USD',
        email: str = '',
        phone_number: str = '',
        account_number: str = '',
        bank_code: str = '',
        reference: str = '',
        narration: str = 'Buddy-Up Fit payout',
    ) -> FlutterwaveResponse:
        """Create a payout/disbursement to a bank account or mobile money."""
        payload = {
            'amount': float(amount),
            'currency': currency,
            'email': email,
            'phone_number': phone_number,
            'account_number': account_number,
            'bank_code': bank_code,
            'reference': reference or '',
            'narration': narration,
        }
        return self._request('POST', 'payout/', json=payload)

    # ── Webhook validation ─────────────────────────────────────────────

    def validate_webhook(self, payload: dict, signature: str) -> bool:
        """Validate an IntaSend webhook signature (best-effort HMAC)."""
        if not self.webhook_secret:
            return False
        import hashlib
        import hmac

        expected = hmac.new(
            self.webhook_secret.encode(),
            str(payload).encode(),
            hashlib.sha256,
        ).hexdigest()
        return hmac.compare_digest(expected, signature or '')