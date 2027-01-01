"""IntaSend payment and payout client.

Normalized to the ``FlutterwaveResponse`` shape used by the other wallet
providers so it can be dropped into ``payments.get_client`` / ``verify_payment``.

Supported operations:
- Checkout (initialize a payment) → returns checkout URL + invoice reference
- Verify a completed payment by invoice reference
- Payout / disbursement via the Send Money API (initiate → status, batch)
- Webhook challenge validation

Configuration (via Django settings / env):
    INTASEND_PUBLISHABLE_KEY  - public/publishable key (client-side calls)
    INTASEND_SECRET_KEY       - secret key (server-side calls)
    INTASEND_API_URL          - base API URL; defaults to https://api.intasend.com/api/v1/
    INTASEND_TEST_MODE        - kept for older configs; the key itself picks the environment
    INTASEND_WEBHOOK_SECRET   - the webhook *challenge* set in the IntaSend dashboard

IntaSend API notes that shaped this client (developers.intasend.com):
- One host serves both environments: ``https://api.intasend.com/api/v1/``.
  A ``_test_`` key runs sandbox, a ``_live_`` key runs live; a key cannot be
  used in the other environment. (There is no ``sandbox.payment.intasend.com``.)
- ``POST /checkout/`` is authenticated with the **publishable** key via the
  ``X-IntaSend-Public-API-Key`` header — sending ``Authorization: Bearer`` is
  rejected with HTTP 401 ``"Session expired"`` even for a valid secret key.
- ``POST /payment/status/`` verifies an invoice, authenticated with the secret
  key. Unknown invoices answer HTTP 200 with no ``invoice`` key.
- Webhooks are **unsigned**: there is no HMAC. The only proof of origin is the
  plain-text ``challenge`` echoed in the JSON body.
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


# Invoice states that mean "money has not landed yet" — keep waiting.
PENDING_STATES = {'PENDING', 'PROCESSING', 'RETRY', 'PARTIAL', 'ON-HOLD'}
# Invoice states that mean "paid, fulfil".
PAID_STATES = {'COMPLETE'}
# Invoice states that mean "will never pay".
DEAD_STATES = {'FAILED', 'CANCELED', 'CANCELLED', 'REVERSED', 'EXPIRED'}

# Send Money (payout) batch status codes — branch on the code, not the label:
# developers.intasend.com/guides/send-money/status-codes
PAYOUT_BATCH_SUCCESS = {'BC100'}          # finished; check each transaction
PAYOUT_BATCH_FAILURE = {'BF105', 'BE111'} # low balance / cancelled: nothing sent


def payout_outcome(payload) -> Optional[str]:
    """Settlement outcome of a Send Money event: ``'complete'``, ``'failed'``.

    ``None`` means "still moving" — the batch is only approved, queued or
    waiting on the provider. A completed batch can still hold failed
    transactions, so the transaction codes win over the batch code: the money
    only counts as paid when every transaction in it succeeded.
    """
    if not isinstance(payload, dict):
        return None
    transactions = payload.get('transactions')
    codes = [
        str(t.get('status_code') or '').upper()
        for t in transactions
        if isinstance(t, dict)
    ] if isinstance(transactions, list) else []
    if codes:
        if all(c.startswith('TS') for c in codes):
            return 'complete'
        if any(c.startswith(('TF', 'TC')) for c in codes):
            return 'failed'
        return None
    batch = str(payload.get('status_code') or '').upper()
    if batch in PAYOUT_BATCH_SUCCESS:
        return 'complete'
    if batch in PAYOUT_BATCH_FAILURE:
        return 'failed'
    return None


class IntaSendClient:
    """Minimal IntaSend client normalized to ``FlutterwaveResponse``."""

    def __init__(self):
        self.publishable_key = getattr(settings, 'INTASEND_PUBLISHABLE_KEY', '')
        self.secret_key = getattr(settings, 'INTASEND_SECRET_KEY', '')
        self.test_mode = bool(getattr(settings, 'INTASEND_TEST_MODE', True))
        self.webhook_secret = getattr(settings, 'INTASEND_WEBHOOK_SECRET', '')

        # Both environments are served from one host; the key picks the
        # environment. An empty/absent setting must fall back to it — a blank
        # INTASEND_API_URL used to build the base as '/' and every call 404'd.
        default_base = 'https://api.intasend.com/api/v1/'
        self.base_url = (
            getattr(settings, 'INTASEND_API_URL', '') or default_base
        ).rstrip('/') + '/'

        self.headers = {
            'Authorization': f'Bearer {self.secret_key}',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
        }
        # Checkout and payment-status-from-the-browser use the publishable key
        # instead of a Bearer token.
        self.public_headers = {
            'X-IntaSend-Public-API-Key': self.publishable_key,
            'Content-Type': 'application/json',
            'Accept': 'application/json',
        }

    def is_configured(self) -> bool:
        return bool(self.secret_key and self.publishable_key)

    def _request(self, method: str, path: str, *, public: bool = False, **kwargs) -> FlutterwaveResponse:
        url = f'{self.base_url}{path.lstrip("/")}'
        headers = self.public_headers if public else self.headers
        try:
            res = requests.request(
                method, url, headers=headers, timeout=30, **kwargs
            )
            try:
                data = res.json()
            except ValueError:
                data = {}
            # IntaSend answers with a DRF-style error envelope
            # ({"type": "client_error", "errors": [...]}) and with bare
            # resources (the 201 checkout body has no `success` key at all), so
            # success is "2xx and not an error envelope" rather than the
            # Flutterwave-shaped `success` flag this codebase used to require.
            error_envelope = isinstance(data, dict) and (
                data.get('type') in ('client_error', 'server_error')
                or data.get('success') is False
            )
            ok = res.status_code < 400 and not error_envelope
            payload = data.get('data', data) if isinstance(data, dict) else {}
            ref = ''
            if isinstance(payload, dict):
                invoice = payload.get('invoice')
                ref = str(
                    payload.get('invoice_id')
                    or payload.get('id')
                    or payload.get('reference')
                    or payload.get('api_ref')
                    # Send Money batches answer with their own identifiers.
                    or payload.get('tracking_id')
                    or payload.get('file_id')
                    or (invoice.get('invoice_id') if isinstance(invoice, dict) else '')
                    or payload.get('transaction', {}).get('id', '')
                )
            message = ''
            if isinstance(data, dict):
                errors = data.get('errors')
                if isinstance(errors, list) and errors:
                    first = errors[0]
                    message = str(
                        first.get('detail') if isinstance(first, dict) else first
                    )
                message = message or str(data.get('message') or data.get('detail') or '')
            else:
                message = str(data)
            return FlutterwaveResponse(
                success=ok,
                status='success' if ok else 'error',
                message=message,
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
        checkout id used to verify the payment afterward.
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
            # Redundant with the header, but the API accepts either and some
            # proxies strip custom headers.
            'public_key': self.publishable_key,
        }
        # Authenticated with the publishable key — never Authorization: Bearer.
        return self._request('POST', 'checkout/', json=payload, public=True)

    def verify_payment(self, reference: str) -> FlutterwaveResponse:
        """Verify a checkout payment by its invoice / checkout id.

        ``POST /payment/status/`` answers 200 with no ``invoice`` key when the
        id is unknown (e.g. the customer has not started paying yet), which is
        "still pending" rather than an error.
        """
        if not reference:
            return FlutterwaveResponse(
                success=False, status='error',
                message='No payment reference provided.', data=None,
                flutterwave_ref=None,
            )
        url = f'{self.base_url}payment/status/'
        try:
            res = requests.post(
                url, headers=self.headers,
                json={'invoice_id': str(reference)}, timeout=30,
            )
            try:
                data = res.json()
            except ValueError:
                data = {}
        except requests.RequestException as e:
            return FlutterwaveResponse(
                success=False, status='error', message=str(e),
                data=None, flutterwave_ref=None, transport_error=True,
            )

        if res.status_code >= 400 or not isinstance(data, dict):
            errors = data.get('errors') if isinstance(data, dict) else None
            detail = ''
            if isinstance(errors, list) and errors and isinstance(errors[0], dict):
                detail = str(errors[0].get('detail') or '')
            return FlutterwaveResponse(
                success=False, status='error',
                message=detail or 'Payment verification failed.',
                data=data if isinstance(data, dict) else None,
                flutterwave_ref=None,
            )

        invoice = data.get('invoice')
        if not isinstance(invoice, dict):
            # 200 but no invoice: unknown id, or payment not started yet.
            return FlutterwaveResponse(
                success=False, status='pending',
                message=str(data.get('detail') or 'Payment not found yet.'),
                data=data, flutterwave_ref=str(reference),
            )

        state = str(invoice.get('state') or '').upper()
        if state in PAID_STATES:
            state_status, ok = 'success', True
        elif state in DEAD_STATES:
            state_status, ok = 'error', False
        else:
            state_status, ok = 'pending', False
        return FlutterwaveResponse(
            success=ok,
            status=state_status,
            message=str(invoice.get('failed_reason') or f'Payment {state.lower()}.'),
            data=invoice,
            flutterwave_ref=str(invoice.get('invoice_id') or reference),
        )

    def checkout_details(self, checkout_id: str, signature: str) -> FlutterwaveResponse:
        """Read back a checkout session.

        Needs no API key — only the checkout ``id`` and the ``signature`` from
        the create response. Once the customer starts paying, the session's
        ``tracking_id`` becomes the invoice id that ``payment/status`` wants,
        which is how a confirm-button press resolves to a real invoice.
        """
        if not checkout_id or not signature:
            return FlutterwaveResponse(
                success=False, status='error',
                message='No checkout session stored for this payment.',
                data=None, flutterwave_ref=None,
            )
        url = f'{self.base_url}checkout/details/'
        try:
            res = requests.post(
                url,
                headers={'Content-Type': 'application/json', 'Accept': 'application/json'},
                json={'id': checkout_id, 'signature': signature}, timeout=30,
            )
            try:
                data = res.json()
            except ValueError:
                data = {}
        except requests.RequestException as e:
            return FlutterwaveResponse(
                success=False, status='error', message=str(e),
                data=None, flutterwave_ref=None, transport_error=True,
            )
        error_envelope = isinstance(data, dict) and (
            data.get('type') in ('client_error', 'server_error')
            or data.get('success') is False
        )
        ok = res.status_code < 400 and not error_envelope
        payload = data.get('data', data) if isinstance(data, dict) else {}
        return FlutterwaveResponse(
            success=ok,
            status='success' if ok else 'error',
            message=str(data.get('message') or data.get('detail') or '') if isinstance(data, dict) else str(data),
            data=payload if isinstance(payload, dict) else None,
            flutterwave_ref=str(payload.get('tracking_id') or checkout_id) if isinstance(payload, dict) else None,
        )

    # ── Payout / disbursement (Send Money API) ─────────────────────────

    def initiate_payout(
        self,
        *,
        amount: float,
        account: str,
        currency: str = 'KES',
        provider: str = 'MPESA-B2C',
        name: str = '',
        narrative: str = 'Buddy-Up Fit payout',
        idempotency_key: str = '',
        batch_reference: str = '',
        callback_url: str = '',
        country: str = 'KE',
        requires_approval: str = 'NO',
    ) -> FlutterwaveResponse:
        """Open a Send Money batch holding one transaction.

        IntaSend's payout rail is a *batch*, not a single transfer call:
        ``initiate`` answers with a ``tracking_id`` that ``payout_status`` and
        the ``send_money_event`` webhook both report on, and nothing is
        debited until the batch is approved. ``requires_approval='NO'``
        approves it in the same breath so an in-app withdrawal settles
        without a dashboard step — the key needs the **Payout** API scope.
        """
        digits = ''.join(ch for ch in str(account or '') if ch.isdigit())
        transaction = {
            'account': digits[:24],
            'amount': f'{float(amount):.2f}',
            'narrative': (narrative or 'Buddy-Up Fit payout')[:240],
        }
        if name:
            transaction['name'] = str(name)[:240]
        if idempotency_key:
            # Repeat requests with the same key are rejected as duplicates,
            # so a network retry can never pay out twice.
            transaction['idempotency_key'] = str(idempotency_key)
        payload = {
            'currency': currency,
            'provider': provider,
            'country': country,
            'requires_approval': requires_approval,
            'transactions': [transaction],
        }
        if batch_reference:
            payload['batch_reference'] = str(batch_reference)[:70]
        if callback_url:
            payload['callback_url'] = str(callback_url)
        return self._request('POST', 'send-money/initiate/', json=payload)

    def payout_status(self, tracking_id: str) -> FlutterwaveResponse:
        """Read a Send Money batch back — batch and per-transaction codes."""
        if not tracking_id:
            return FlutterwaveResponse(
                success=False, status='error',
                message='No payout reference provided.', data=None,
                flutterwave_ref=None,
            )
        return self._request(
            'POST', 'send-money/status/', json={'tracking_id': str(tracking_id)},
        )

    # ── Webhook validation ─────────────────────────────────────────────

    def validate_challenge(self, payload: dict) -> bool:
        """True when the webhook's ``challenge`` matches ours.

        IntaSend webhooks are unsigned — the challenge is the only proof of
        origin, so it is compared in constant time and an unset secret never
        passes (an unconfigured endpoint must not credit artifacts).
        """
        if not self.webhook_secret:
            return False
        import hmac

        supplied = payload.get('challenge') if isinstance(payload, dict) else None
        if supplied is None:
            return False
        return hmac.compare_digest(str(supplied), str(self.webhook_secret))

    def validate_webhook(self, payload: dict, signature: str) -> bool:
        """Validate a legacy HMAC signature, if the sender provided one."""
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
