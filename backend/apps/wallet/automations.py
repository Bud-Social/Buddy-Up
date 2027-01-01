"""Saved payout methods and automated-withdrawal execution.

Creators, shops, businesses and gyms can save an M-Pesa number, PayPal email
or bank account (Kenyan banks via IntaSend) and either reuse it manually at
withdrawal time or attach a :class:`WithdrawalAutomation` that pays out on a
schedule or once a balance threshold is reached.

Secrets live only in the Fernet-encrypted ``SavedPaymentMethod.payload``
column; this module never logs the decrypted payload.
"""
from __future__ import annotations

import logging
from datetime import timedelta
from decimal import Decimal

from django.utils import timezone

from .models import SavedPaymentMethod, WithdrawalAutomation
from .serializers import ARTIFACT_VALUES
from .utils import _get_creator_balance, _get_profile_balance

logger = logging.getLogger(__name__)

# Minimum-trigger automations are re-evaluated at most once per this window,
# even if the balance stays above the threshold after a run.
MINIMUM_COOLDOWN = timedelta(hours=24)


class AutomationError(Exception):
    def __init__(self, message: str, *, status_code: int = 400):
        super().__init__(message)
        self.message = message
        self.status_code = status_code


def saved_method_destination(method_obj: SavedPaymentMethod) -> tuple[str, dict]:
    """Return ``(withdraw_method, destination_fields)`` for a saved method.

    The returned dict keys match :class:`WithdrawSerializer` so it can be
    merged straight into a withdrawal request.
    """
    payload = method_obj.payload or {}
    if isinstance(payload, str):
        # Defensive: the encrypted field normally returns a dict only if a
        # dict was stored as JSON. We store JSON strings, so parse here.
        import json
        try:
            payload = json.loads(payload)
        except (ValueError, TypeError):
            payload = {}
    if not isinstance(payload, dict):
        payload = {}

    provider = method_obj.provider
    if provider == 'mpesa':
        phone = str(payload.get('phone') or '').strip()
        if not phone:
            raise AutomationError('Saved M-Pesa number is missing.')
        return 'mpesa', {'phone_number': phone}
    if provider == 'paypal':
        email = str(payload.get('email') or '').strip()
        if not email:
            raise AutomationError('Saved PayPal email is missing.')
        return 'paypal', {'paypal_email': email}
    if provider == 'bank':
        account = str(payload.get('account_number') or '').strip()
        bank_code = str(payload.get('bank_code') or '').strip()
        account_name = str(payload.get('account_name') or '').strip()
        if not account or not bank_code:
            raise AutomationError('Saved bank details are incomplete.')
        return 'bank_transfer', {
            'bank_account': account,
            'bank_code': bank_code,
            'account_name': account_name,
        }
    raise AutomationError(f'Unsupported saved method: {provider}')


def wallet_usd_value(profile, source: str) -> Decimal:
    """Total USD-equivalent value of the selected artifact wallet."""
    balance = _get_creator_balance(profile) if source == 'creator' else _get_profile_balance(profile)
    total = Decimal('0')
    for artifact_type, qty in (balance or {}).items():
        try:
            total += Decimal(str(ARTIFACT_VALUES.get(artifact_type, 0))) * Decimal(str(qty))
        except (TypeError, ValueError):
            continue
    return total.quantize(Decimal('0.01'))


def automation_is_due(auto: WithdrawalAutomation, *, now=None) -> tuple[bool, str]:
    """Return ``(due, reason)`` without mutating anything."""
    now = now or timezone.now()
    if not auto.is_active:
        return False, 'inactive'

    if auto.trigger == 'interval':
        if auto.last_run_at is None:
            return True, 'first interval run'
        if now - auto.last_run_at >= timedelta(days=max(1, auto.interval_days)):
            return True, 'interval elapsed'
        return False, 'interval not elapsed'

    # minimum balance trigger
    value = wallet_usd_value(auto.profile, auto.source)
    threshold = Decimal(str(auto.minimum_allowed or 0))
    if threshold <= 0 or value < threshold:
        return False, 'below minimum'
    if auto.last_run_at and now - auto.last_run_at < MINIMUM_COOLDOWN:
        return False, 'minimum cooldown'
    return True, 'minimum reached'


def _run_idempotency_key(auto: WithdrawalAutomation, *, now=None) -> str:
    now = now or timezone.now()
    if auto.trigger == 'interval':
        days = max(1, auto.interval_days)
        base = auto.created_at or now
        elapsed_days = max(0, (now - base).days)
        slot = elapsed_days // days
        return f'auto:{auto.id}:iv:{slot}'
    window = int(now.timestamp() // MINIMUM_COOLDOWN.total_seconds())
    return f'auto:{auto.id}:min:{window}'


def execute_automation(auto: WithdrawalAutomation) -> dict:
    """Create one confirmed withdrawal for an automation via the real view.

    Reusing :class:`apps.wallet.views.WithdrawView` guarantees automations go
    through the same KYC gate, reservation, provider payout, refund and
    settlement paths as a manual withdrawal — no parallel money-movement code.
    """
    from rest_framework.test import APIRequestFactory, force_authenticate
    from apps.wallet.views import WithdrawView

    method, destination = saved_method_destination(auto.saved_payment_method)

    # Pre-check the artifact balance so a misconfigured automation records a
    # clean skipped/failed result instead of opening a provider payout.
    balance = (
        _get_creator_balance(auto.profile)
        if auto.source == 'creator'
        else _get_profile_balance(auto.profile)
    )
    available = int((balance or {}).get(auto.artifact_type, 0) or 0)
    if available < auto.quantity:
        raise AutomationError(
            f'Insufficient {auto.artifact_type} balance '
            f'({available} < {auto.quantity}).',
            status_code=400,
        )

    idem_key = _run_idempotency_key(auto)
    payload = {
        'artifact_type': auto.artifact_type,
        'quantity': auto.quantity,
        'method': method,
        'source': auto.source,
        'confirmed': True,
        'provider': 'auto',
        'idempotency_key': idem_key,
        **destination,
    }

    user = auto.profile.user
    factory = APIRequestFactory()
    request = factory.post(
        '/api/v1/wallet/withdraw/',
        payload,
        format='json',
        HTTP_IDEMPOTENCY_KEY=idem_key,
    )
    force_authenticate(request, user=user)
    response = WithdrawView.as_view()(request)
    status_code = getattr(response, 'status_code', 200)
    body = getattr(response, 'data', {}) or {}
    message = str(body.get('message') or '')

    if 200 <= status_code < 300:
        return {'ok': True, 'status_code': status_code, 'message': message or 'Withdrawal initiated.'}
    return {'ok': False, 'status_code': status_code, 'message': message or 'Withdrawal failed.'}


def run_due_automations(*, now=None) -> dict:
    """Evaluate every active automation and run the due ones.

    Returns a small summary for logs/tests. Each automation is processed in
    its own try block so one bad rule cannot stop the rest.
    """
    now = now or timezone.now()
    summary = {'checked': 0, 'ran': 0, 'succeeded': 0, 'failed': 0, 'skipped': 0}
    automations = (
        WithdrawalAutomation.objects
        .select_related('profile', 'saved_payment_method')
        .filter(is_active=True)
    )
    for auto in automations:
        summary['checked'] += 1
        try:
            due, reason = automation_is_due(auto, now=now)
            if not due:
                summary['skipped'] += 1
                continue
            result = execute_automation(auto)
            auto.last_run_at = now
            auto.run_count = (auto.run_count or 0) + 1
            if result.get('ok'):
                auto.last_run_status = 'success'
                auto.last_run_message = result['message'][:255]
                summary['succeeded'] += 1
            else:
                auto.last_run_status = 'failed'
                auto.last_run_message = result['message'][:255]
                summary['failed'] += 1
            auto.save(update_fields=[
                'last_run_at', 'last_run_status', 'last_run_message',
                'run_count', 'updated_at',
            ])
            summary['ran'] += 1
        except Exception as exc:  # noqa: BLE001 - one rule must not kill the sweep
            summary['failed'] += 1
            try:
                auto.last_run_at = now
                auto.last_run_status = 'error'
                auto.last_run_message = str(getattr(exc, 'message', exc))[:255]
                auto.save(update_fields=[
                    'last_run_at', 'last_run_status', 'last_run_message', 'updated_at',
                ])
            except Exception:  # noqa: BLE001
                logger.exception('Failed to record automation error %s', auto.id)
            logger.exception('Withdrawal automation %s failed', auto.id)
    return summary
