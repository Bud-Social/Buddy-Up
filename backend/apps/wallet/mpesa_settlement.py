"""Settlement for direct-Daraja M-Pesa charges.

The STK callback and the query sweep both arrive here, so a payment
settles exactly once regardless of which path learns the outcome first:

* wallet purchase  → pending ``ArtifactTransaction`` credited, then completed
* marketplace order → ``PaymentIntent`` succeeded + order ``paid``
* gym tier         → subscription activated, period extended, gym badge set

Authenticity: Daraja callbacks are unsigned, so a callback is only ever
acted on when its ``CheckoutRequestID`` matches a pending record we
created, and the reported amount must match the KES figure we charged.
"""
import logging

from django.db import transaction as db_transaction

logger = logging.getLogger(__name__)


def _settle_wallet_purchase(checkout_request_id, amount_kes, payload):
    from .models import ArtifactTransaction
    from .utils import credit_artifacts

    with db_transaction.atomic():
        tx = (
            ArtifactTransaction.objects.select_for_update()
            .filter(provider_ref=checkout_request_id, payment_provider='daraja')
            .first()
        )
        if tx is None:
            return 'unknown'
        if tx.status == 'completed':
            return 'already'
        if tx.status != 'pending':
            return 'ignored'
        expected = tx.provider_amount
        if expected is None or amount_kes is None or abs(float(amount_kes) - float(expected)) > 0.5:
            logger.warning(
                'Daraja amount mismatch checkout=%s reported=%s expected=%s',
                checkout_request_id, amount_kes, expected,
            )
            tx.status = 'failed'
            tx.provider_response = payload
            tx.save(update_fields=['status', 'provider_response'])
            return 'mismatch'
        credit_artifacts(
            tx.user, tx.artifact_type, tx.quantity,
            idempotency_key=f'purchase:{tx.tx_ref}', reference_id=tx.tx_ref,
        )
        tx.status = 'completed'
        tx.provider_response = payload
        tx.save(update_fields=['status', 'provider_response'])
        return 'settled'


def _settle_marketplace_payment(checkout_request_id, amount_kes, payload):
    from apps.marketplace.models import PaymentIntent

    with db_transaction.atomic():
        intent = (
            PaymentIntent.objects.select_for_update()
            .filter(provider_reference=checkout_request_id, provider='daraja')
            .first()
        )
        if intent is None:
            return 'unknown'
        if intent.status == 'succeeded':
            return 'already'
        if intent.status in ('failed', 'cancelled'):
            return 'ignored'
        order = intent.order
        expected = intent.provider_amount_kes
        if expected is None or amount_kes is None or abs(float(amount_kes) - float(expected)) > 0.5:
            logger.warning(
                'Daraja marketplace amount mismatch checkout=%s reported=%s expected=%s',
                checkout_request_id, amount_kes, expected,
            )
            intent.status = 'failed'
            intent.raw_response = payload
            intent.save(update_fields=['status', 'raw_response'])
            return 'mismatch'
        intent.mark_succeeded(provider_reference=checkout_request_id, raw_response=payload)
        order.payment_status = 'paid'
        order.payment_method = 'mpesa'
        order.payment_provider = 'daraja'
        order.payment_reference = intent.provider_reference
        order.save(update_fields=[
            'payment_status', 'payment_method', 'payment_provider',
            'payment_reference', 'updated_at',
        ])
        # The money is confirmed: grant what the order bought. Idempotent via
        # the order marker, and a failure here rolls the whole settlement back
        # so the sweep can retry instead of leaving a paid, empty order.
        from apps.marketplace.order_provisioning import provision_order

        provision_order(order)
        return 'settled'


def _settle_gym_tier(checkout_request_id, amount_kes, payload):
    import datetime

    from django.utils import timezone

    from apps.gyms.models import GymTierSubscription

    with db_transaction.atomic():
        sub = (
            GymTierSubscription.objects.select_for_update()
            .filter(mpesa_checkout_request_id=checkout_request_id)
            .first()
        )
        if sub is None:
            return 'unknown'
        if sub.mpesa_settled_at is not None:
            return 'already'
        expected = sub.mpesa_amount_kes
        if expected is None or amount_kes is None or abs(float(amount_kes) - float(expected)) > 0.5:
            logger.warning(
                'Daraja tier amount mismatch checkout=%s reported=%s expected=%s',
                checkout_request_id, amount_kes, expected,
            )
            sub.mpesa_checkout_request_id = ''
            sub.save(update_fields=['mpesa_checkout_request_id'])
            return 'mismatch'
        now = timezone.now()
        base = sub.current_period_end if sub.current_period_end and sub.current_period_end > now else now
        sub.current_period_end = base + datetime.timedelta(days=30)
        sub.status = GymTierSubscription.ACTIVE
        sub.grace_deadline = None
        sub.mpesa_settled_at = now
        sub.save()
        gym = sub.gym
        gym.tier = sub.tier
        gym.save(update_fields=['tier', 'updated_at'])
        return 'settled'


def settle_checkout(checkout_request_id, amount_kes, payload, success=True, result_desc=''):
    """Route one Daraja outcome. Returns 'settled' | 'already' | 'failed' |
    'mismatch' | 'unknown' | 'ignored'."""
    checkout_request_id = str(checkout_request_id or '')
    if not checkout_request_id:
        return 'unknown'
    if not success:
        _fail_checkout(checkout_request_id, payload, result_desc)
        return 'failed'
    for settler in (_settle_wallet_purchase, _settle_marketplace_payment, _settle_gym_tier):
        try:
            outcome = settler(checkout_request_id, amount_kes, payload)
        except Exception:  # noqa: BLE001 — one flow must not block the others
            logger.exception('Daraja settlement failed checkout=%s', checkout_request_id)
            continue
        if outcome != 'unknown':
            return outcome
    return 'unknown'


def _fail_checkout(checkout_request_id, payload, result_desc):
    from .models import ArtifactTransaction

    with db_transaction.atomic():
        tx = (
            ArtifactTransaction.objects.select_for_update()
            .filter(provider_ref=checkout_request_id, payment_provider='daraja', status='pending')
            .first()
        )
        if tx is not None:
            tx.status = 'failed'
            tx.provider_response = payload
            tx.description = f'M-Pesa payment failed: {result_desc}'[:255]
            tx.save(update_fields=['status', 'provider_response', 'description'])
            return
        from apps.marketplace.models import PaymentIntent

        intent = (
            PaymentIntent.objects.select_for_update()
            .filter(provider_reference=checkout_request_id, provider='daraja')
            .first()
        )
        if intent is not None and intent.status not in ('succeeded', 'failed', 'cancelled'):
            intent.status = 'failed'
            intent.raw_response = payload
            intent.save(update_fields=['status', 'raw_response'])
            return
        from apps.gyms.models import GymTierSubscription

        GymTierSubscription.objects.filter(
            mpesa_checkout_request_id=checkout_request_id, mpesa_settled_at__isnull=True,
        ).update(mpesa_checkout_request_id='')
