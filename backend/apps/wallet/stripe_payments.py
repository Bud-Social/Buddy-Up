import uuid

import requests
from django.conf import settings

from .flutterwave import FlutterwaveResponse


class StripeClient:
    """Minimal Stripe client normalized to FlutterwaveResponse shape.

    Uses direct HTTP so we don't add a dependency; real deployments can swap
    to stripe-python later. Test mode works with Stripe test keys.
    """

    BASE_URL = 'https://api.stripe.com/v1'

    def __init__(self):
        self.secret_key = settings.STRIPE_SECRET_KEY
        self.public_key = settings.STRIPE_PUBLIC_KEY
        self.headers = {'Authorization': f'Bearer {self.secret_key}'}

    def _request(self, method, path, *, data=None):
        url = f'{self.BASE_URL}/{path.lstrip("/")}'
        try:
            res = requests.request(method, url, headers=self.headers, data=data, timeout=30)
            payload = res.json() if res.content else {}
            ok = res.status_code < 400 and not payload.get('error')
            err = payload.get('error') or {}
            return FlutterwaveResponse(
                success=ok,
                status='success' if ok else 'error',
                message=err.get('message', '') if not ok else payload.get('status', 'ok'),
                data=payload,
                flutterwave_ref=str(payload.get('id', '')),
            )
        except requests.RequestException as e:
            return FlutterwaveResponse(
                success=False, status='error', message=str(e), data=None, flutterwave_ref=None, transport_error=True,
            )

    def create_payment_intent(self, *, amount_minor: int, currency: str, tx_ref: str, customer_email: str = '',
                              payment_method_types: list[str] | None = None, metadata: dict | None = None) -> FlutterwaveResponse:
        data = {
            'amount': amount_minor,
            'currency': currency.lower(),
            'metadata[tx_ref]': tx_ref,
            'metadata[integration]': 'buddyup_wallet',
            'automatic_payment_methods[enabled]': 'true' if not payment_method_types else 'false',
        }
        if customer_email:
            data['receipt_email'] = customer_email
        for i, pm in enumerate(payment_method_types or []):
            data[f'payment_method_types[{i}]'] = pm
        for k, v in (metadata or {}).items():
            data[f'metadata[{k}]'] = str(v)
        # Idempotency is handled by caller via tx_ref; Stripe also supports Idempotency-Key header.
        return self._request('POST', 'payment_intents', data=data)

    def retrieve_payment_intent(self, payment_intent_id: str) -> FlutterwaveResponse:
        return self._request('GET', f'payment_intents/{payment_intent_id}')

    def create_checkout_session(self, *, amount_minor: int, currency: str, tx_ref: str, product_name: str,
                                success_url: str, cancel_url: str, customer_email: str = '',
                                payment_method_types: list[str] | None = None) -> FlutterwaveResponse:
        pm_types = payment_method_types or ['card']
        data = {
            'mode': 'payment',
            'success_url': success_url,
            'cancel_url': cancel_url,
            'client_reference_id': tx_ref,
            'line_items[0][price_data][currency]': currency.lower(),
            'line_items[0][price_data][product_data][name]': product_name,
            'line_items[0][price_data][unit_amount]': amount_minor,
            'line_items[0][quantity]': 1,
            'metadata[tx_ref]': tx_ref,
        }
        if customer_email:
            data['customer_email'] = customer_email
        for i, pm in enumerate(pm_types):
            data[f'payment_method_types[{i}]'] = pm
        return self._request('POST', 'checkout/sessions', data=data)
