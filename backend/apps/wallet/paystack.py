import uuid

import requests
from django.conf import settings

from .flutterwave import FlutterwaveResponse


class PaystackClient:
    """Minimal Paystack client normalized to FlutterwaveResponse shape."""

    def __init__(self):
        self.secret_key = settings.PAYSTACK_SECRET_KEY
        self.public_key = settings.PAYSTACK_PUBLIC_KEY
        self.base_url = getattr(settings, 'PAYSTACK_BASE_URL', 'https://api.paystack.co').rstrip('/')
        self.headers = {
            'Authorization': f'Bearer {self.secret_key}',
            'Content-Type': 'application/json',
        }

    def _request(self, method, path, **kwargs):
        url = f'{self.base_url}/{path.lstrip("/")}'
        try:
            res = requests.request(method, url, headers=self.headers, timeout=30, **kwargs)
            data = res.json() if res.content else {}
            ok = bool(data.get('status')) and res.status_code < 400
            payload = data.get('data')
            ref = ''
            if isinstance(payload, dict):
                ref = str(payload.get('id') or payload.get('reference') or payload.get('access_code') or '')
            return FlutterwaveResponse(
                success=ok,
                status='success' if ok else 'error',
                message=data.get('message', ''),
                data=payload if isinstance(payload, dict) else {'raw': payload},
                flutterwave_ref=ref,
            )
        except requests.RequestException as e:
            return FlutterwaveResponse(
                success=False, status='error', message=str(e), data=None, flutterwave_ref=None, transport_error=True,
            )

    def initialize_transaction(self, *, email: str, amount_kobo: int, reference: str, currency: str = 'KES',
                               callback_url: str = '', channels: list[str] | None = None, metadata: dict | None = None) -> FlutterwaveResponse:
        body = {
            'email': email,
            'amount': amount_kobo,
            'reference': reference,
            'currency': currency,
            'metadata': metadata or {},
        }
        if callback_url:
            body['callback_url'] = callback_url
        if channels:
            body['channels'] = channels
        return self._request('POST', 'transaction/initialize', json=body)

    def verify_transaction(self, reference: str) -> FlutterwaveResponse:
        return self._request('GET', f'transaction/verify/{reference}')

    def charge_authorization(self, **kwargs) -> FlutterwaveResponse:
        return self._request('POST', 'transaction/charge_authorization', json=kwargs)
