"""Payment provider routing for wallet deposits/purchases/subscriptions.

Supported (test-mode ready, real keys via env):
- M-Pesa: Daraja STK push (primary) or Flutterwave mpesa fallback.
- Cards: Flutterwave inline/card, Paystack initialize/verify, Stripe PaymentIntent/Checkout.
- PayPal: Flutterwave (where enabled) and Stripe Checkout (extra). Paystack falls back to hosted
  checkout when PayPal is unavailable for the account.

The code is provider-agnostic at the API boundary: clients pass `payment_method` and optional
`provider`. Server chooses a safe default and returns a review/initialization payload.
"""
from __future__ import annotations

from dataclasses import dataclass
from decimal import Decimal, ROUND_HALF_UP

from django.conf import settings

from .daraja import is_configured as daraja_configured
from .flutterwave import FlutterwaveClient, FlutterwaveResponse
from .intasend import IntaSendClient
from .paystack import PaystackClient
from .stripe_payments import StripeClient


SUPPORTED_METHODS = {'mpesa', 'card', 'paypal', 'bank_transfer'}
SUPPORTED_PROVIDERS = {'daraja', 'flutterwave', 'paystack', 'stripe', 'intasend', 'auto'}


@dataclass
class PaymentQuote:
    tx_ref: str
    method: str
    provider: str
    amount: Decimal
    currency: str
    artifact_type: str
    quantity: int
    fiat_amount_usd: Decimal
    display_amount: str
    fee_note: str
    test_mode: bool


def money(value) -> Decimal:
    return Decimal(str(value)).quantize(Decimal('0.01'), rounding=ROUND_HALF_UP)


def kes_from_usd(usd_amount: Decimal) -> int:
    rate = Decimal(str(getattr(settings, 'KES_PER_USD', 129.5)))
    return int((Decimal(str(usd_amount)) * rate).quantize(Decimal('1'), rounding=ROUND_HALF_UP))


def minor_units(amount: Decimal, currency: str) -> int:
    # KES/USD/EUR/GBP all use 2-decimal minor units in these providers.
    return int((money(amount) * 100).quantize(Decimal('1')))


def normalize_method(method: str | None) -> str:
    m = (method or 'card').lower().strip()
    aliases = {'mobile_money': 'mpesa', 'm-pesa': 'mpesa', 'bank': 'bank_transfer'}
    return aliases.get(m, m)


def pick_provider(*, method: str, provider: str | None = None, rail: str = 'collection') -> str:
    """Resolve the provider for a payment.

    ``rail`` is ``'collection'`` (deposits/purchases — money in) or
    ``'payout'`` (withdrawals — money out). Auto-routing prefers IntaSend
    whenever it is configured and supports the method on that rail:

    * collections: card and M-Pesa hosted checkout;
    * payouts: M-Pesa B2C only (IntaSend's Send Money bank rail is not wired
      here, so bank transfers keep their existing provider).

    Provider names are an implementation detail hidden from clients; the UI
    sends ``auto`` and this function makes the choice server-side.
    """
    requested = (provider or 'auto').lower().strip() or 'auto'
    enabled = set(getattr(settings, 'PAYMENT_ENABLED_PROVIDERS', ['flutterwave', 'paystack', 'stripe']))
    method = normalize_method(method)

    def ok(name: str) -> bool:
        return name in enabled

    if requested != 'auto':
        if requested == 'daraja' and method == 'mpesa':
            return 'daraja'
        if requested in enabled:
            return requested
        # allow explicit flutterwave even if not listed (backward compat)
        if requested == 'flutterwave':
            return 'flutterwave'
        return 'flutterwave'

    # Auto: IntaSend is the primary rail when fully credentialed.
    intasend_ready = False
    try:
        intasend_ready = IntaSendClient().is_configured() and ok('intasend')
    except Exception:  # noqa: BLE001 - routing must never raise on config
        intasend_ready = False

    if intasend_ready:
        if rail == 'payout':
            if method == 'mpesa':
                return 'intasend'
        else:
            if method in ('card', 'mpesa'):
                return 'intasend'

    if method == 'mpesa':
        return 'daraja' if daraja_configured() else 'flutterwave'
    if method == 'card':
        return 'flutterwave' if ok('flutterwave') else ('paystack' if ok('paystack') else 'stripe')
    if method == 'paypal':
        # Prefer Stripe/Flutterwave for PayPal-style hosted checkout.
        if ok('stripe'):
            return 'stripe'
        if ok('flutterwave'):
            return 'flutterwave'
        return 'paystack' if ok('paystack') else 'flutterwave'
    if method == 'bank_transfer':
        return 'flutterwave'
    return getattr(settings, 'PAYMENT_DEFAULT_PROVIDER', 'flutterwave')


def provider_public_config() -> dict:
    return {
        'test_mode': bool(getattr(settings, 'PAYMENT_TEST_MODE', True)),
        'default_provider': getattr(settings, 'PAYMENT_DEFAULT_PROVIDER', 'flutterwave'),
        'enabled_providers': list(getattr(settings, 'PAYMENT_ENABLED_PROVIDERS', ['flutterwave', 'paystack', 'stripe'])),
        'methods': {
            'mpesa': {'providers': ['daraja', 'flutterwave', 'intasend'], 'label': 'M-Pesa'},
            'card': {'providers': ['flutterwave', 'paystack', 'stripe', 'intasend'], 'label': 'Card'},
            'paypal': {'providers': ['stripe', 'flutterwave', 'paystack', 'intasend'], 'label': 'PayPal'},
            'bank_transfer': {'providers': ['flutterwave', 'intasend'], 'label': 'Bank transfer'},
        },
        'keys': {
            'flutterwave_public_key': getattr(settings, 'FLUTTERWAVE_PUBLIC_KEY', ''),
            'paystack_public_key': getattr(settings, 'PAYSTACK_PUBLIC_KEY', ''),
            'stripe_public_key': getattr(settings, 'STRIPE_PUBLIC_KEY', ''),
            'intasend_publishable_key': getattr(settings, 'INTASEND_PUBLISHABLE_KEY', ''),
        },
    }


def get_client(provider: str):
    provider = (provider or 'flutterwave').lower()
    if provider == 'paystack':
        return PaystackClient()
    if provider == 'stripe':
        return StripeClient()
    if provider == 'intasend':
        return IntaSendClient()
    return FlutterwaveClient()


def verify_payment(*, provider: str, reference: str) -> FlutterwaveResponse:
    provider = (provider or 'flutterwave').lower()
    if provider == 'paystack':
        return PaystackClient().verify_transaction(reference)
    if provider == 'stripe':
        return StripeClient().retrieve_payment_intent(reference)
    if provider == 'intasend':
        return IntaSendClient().verify_payment(reference)
    return FlutterwaveClient().verify_transaction(reference)
