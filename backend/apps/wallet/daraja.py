"""Direct Safaricom Daraja (Lipa Na M-Pesa / STK Push) client.

M-Pesa charges are initiated here instead of through Flutterwave's
``charges?type=mpesa`` endpoint. Card and bank-transfer charges stay on
Flutterwave; this module only handles the M-Pesa rail.

Daraja has no webhook signature: the callback is trusted only because
its ``CheckoutRequestID`` must match a pending transaction we initiated
(see ``MpesaCallbackView``), and the amount/phone in the callback are
cross-checked before anything settles.
"""
import base64
import logging
import re
from dataclasses import dataclass, field
from datetime import datetime

import requests
from django.conf import settings
from django.core.cache import cache

logger = logging.getLogger(__name__)

# Friendly copy for the STK result codes Safaricom returns when the user
# abandons or fails the prompt. Anything unlisted keeps Safaricom's own
# description from the callback.
RESULT_MESSAGES = {
    1: 'The balance is insufficient for the transaction.',
    2001: 'You entered the wrong M-Pesa PIN.',
    1032: 'M-Pesa payment cancelled.',
    1037: 'M-Pesa prompt timed out. Please try again.',
    1025: 'M-Pesa request could not be completed. Please try again.',
    1001: 'Unable to identify the payment source. Please try again.',
    1019: 'The M-Pesa transaction expired. Please try again.',
}


@dataclass
class DarajaResult:
    success: bool
    status: str  # 'pending' | 'failed' | 'error'
    message: str
    checkout_request_id: str = ''
    merchant_request_id: str = ''
    response_code: str = ''
    data: dict | None = field(default=None)


def _sandbox_base() -> str:
    return getattr(settings, 'MPESA_SANDBOX_BASE_URL', 'https://sandbox.safaricom.co.ke')


def _production_base() -> str:
    return getattr(settings, 'MPESA_PRODUCTION_BASE_URL', 'https://api.safaricom.co.ke')


def base_url() -> str:
    if getattr(settings, 'MPESA_ENVIRONMENT', 'sandbox') == 'production':
        return _production_base()
    return _sandbox_base()


def is_configured() -> bool:
    """Daraja can be used only when explicitly enabled *and* credentialed."""
    return bool(
        getattr(settings, 'MPESA_PROVIDER_ENABLED', False)
        and getattr(settings, 'MPESA_CONSUMER_KEY', '')
        and getattr(settings, 'MPESA_CONSUMER_SECRET', '')
        and getattr(settings, 'MPESA_BUSINESS_SHORTCODE', '')
        and getattr(settings, 'MPESA_PASSKEY', '')
        and getattr(settings, 'MPESA_CALLBACK_URL', '')
    )


def normalize_phone(phone: str) -> str:
    """Canonical MSISDN (``254…``) for Daraja; '' when unusable."""
    digits = re.sub(r'[\s\-()]', '', str(phone or ''))
    if digits.startswith('+'):
        digits = digits[1:]
    if digits.startswith('0') and len(digits) == 10:
        return '254' + digits[1:]
    if digits.startswith('254') and len(digits) == 12:
        return digits
    return ''


def stk_password(shortcode: str, passkey: str, timestamp: str) -> str:
    raw = f'{shortcode}{passkey}{timestamp}'
    return base64.b64encode(raw.encode()).decode()


def account_reference(tx_ref: str) -> str:
    """Daraja caps AccountReference at 12 chars; the callback resolves by
    CheckoutRequestID, so a truncated ref is safe."""
    return re.sub(r'[^A-Za-z0-9]', '', str(tx_ref or ''))[:12] or 'BUDDYUP'


def _access_token() -> str:
    key = f'mpesa_token:{getattr(settings, "MPESA_ENVIRONMENT", "sandbox")}'
    cached = cache.get(key)
    if cached:
        return cached
    res = requests.get(
        f'{base_url()}/oauth/v1/generate',
        params={'grant_type': 'client_credentials'},
        auth=(settings.MPESA_CONSUMER_KEY, settings.MPESA_CONSUMER_SECRET),
        timeout=15,
    )
    res.raise_for_status()
    payload = res.json()
    token = payload.get('access_token', '')
    expires_in = int(payload.get('expires_in', 3599) or 3599)
    # Keep a small safety margin so a token never expires mid-request.
    cache.set(key, token, timeout=max(expires_in - 60, 60))
    return token


def _post(path: str, body: dict) -> DarajaResult:
    try:
        res = requests.post(
            f'{base_url()}{path}',
            json=body,
            headers={
                'Authorization': f'Bearer {_access_token()}',
                'Content-Type': 'application/json',
            },
            timeout=20,
        )
        data = res.json()
    except (requests.RequestException, ValueError) as exc:
        logger.warning('Daraja request failed: %s', exc)
        return DarajaResult(
            success=False, status='error',
            message='Could not reach M-Pesa. Please try again.',
        )
    response_code = str(data.get('ResponseCode', ''))
    accepted = response_code == '0' and bool(data.get('CheckoutRequestID'))
    result = DarajaResult(
        success=accepted,
        status='pending' if accepted else 'failed',
        message=str(data.get('ResponseDescription') or data.get('errorMessage') or ''),
        checkout_request_id=str(data.get('CheckoutRequestID') or ''),
        merchant_request_id=str(data.get('MerchantRequestID') or ''),
        response_code=response_code,
        data=data,
    )
    if not accepted:
        logger.warning('Daraja rejected request: %s', result.message or response_code)
    return result


def stk_push(phone: str, amount_kes, tx_ref: str, description: str = '') -> DarajaResult:
    """Trigger an STK Push. ``amount_kes`` is charged in whole KES."""
    msisdn = normalize_phone(phone)
    if not msisdn:
        return DarajaResult(
            success=False, status='failed',
            message='Enter a valid M-Pesa phone number.',
        )
    shortcode = str(settings.MPESA_BUSINESS_SHORTCODE)
    timestamp = datetime.now().strftime('%Y%m%d%H%M%S')
    return _post('/mpesa/stkpush/v1/processrequest', {
        'BusinessShortCode': shortcode,
        'Password': stk_password(shortcode, settings.MPESA_PASSKEY, timestamp),
        'Timestamp': timestamp,
        'TransactionType': 'CustomerPayBillOnline',
        'Amount': int(amount_kes),
        'PartyA': msisdn,
        'PartyB': shortcode,
        'PhoneNumber': msisdn,
        'CallBackURL': settings.MPESA_CALLBACK_URL,
        'AccountReference': account_reference(tx_ref),
        'TransactionDesc': (description or 'BuddyUp Fit payment')[:13],
    })


def stk_query(checkout_request_id: str) -> DarajaResult:
    """Ask Daraja for an STK outcome (used when the callback never lands)."""
    if not checkout_request_id:
        return DarajaResult(success=False, status='error', message='Missing checkout id.')
    shortcode = str(settings.MPESA_BUSINESS_SHORTCODE)
    timestamp = datetime.now().strftime('%Y%m%d%H%M%S')
    return _post('/mpesa/stkpushquery/v1/query', {
        'BusinessShortCode': shortcode,
        'Password': stk_password(shortcode, settings.MPESA_PASSKEY, timestamp),
        'Timestamp': timestamp,
        'CheckoutRequestID': checkout_request_id,
    })
