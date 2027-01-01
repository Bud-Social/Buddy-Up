import logging
from celery import shared_task
from django.db import transaction as db_transaction
from django.utils import timezone


logger = logging.getLogger(__name__)


def _complete_withdrawal(tx, provider_data):
    from .ledger import PostingLine, post_entry
    from .models import ArtifactTransaction

    with db_transaction.atomic():
        locked = ArtifactTransaction.objects.select_for_update().get(pk=tx.pk)
        if locked.status != 'pending':
            return False
        entry, _ = post_entry(
            operation='withdrawal_settlement', owner=locked.user,
            idempotency_key=f'{locked.id}:settlement',
            payload={'artifact_type': locked.artifact_type, 'quantity': locked.quantity},
            lines=[
                PostingLine('escrow', locked.artifact_type, 'debit', locked.quantity),
                PostingLine('platform', locked.artifact_type, 'credit', locked.quantity),
            ],
        )
        locked.status = 'completed'
        locked.description = 'Withdrawal confirmed by provider'
        locked.flutterwave_response = provider_data
        locked.journal_entry = entry
        locked.save(update_fields=['status', 'description', 'flutterwave_response', 'journal_entry'])
        return True


@shared_task
def refresh_exchange_rates():
    # TODO: Fetch live exchange rates from an API
    pass


@shared_task(bind=True, max_retries=3, default_retry_delay=300)
def process_withdrawal(self, withdrawal_id: str):
    from .models import ArtifactTransaction
    from .flutterwave import FlutterwaveClient
    try:
        with db_transaction.atomic():
            tx = ArtifactTransaction.objects.select_for_update().get(
                id=withdrawal_id,
                transaction_type='withdrawal',
                status='pending',
            )
    except ArtifactTransaction.DoesNotExist:
        return

    method = 'unknown'
    if tx.phone_number:
        method = 'M-Pesa'
        logger.info('Processing withdrawal %s via M-Pesa to %s', withdrawal_id,
                      ('***' + tx.phone_number[-3:]) if tx.phone_number else '***')
    elif tx.bank_account:
        method = 'Bank Transfer'
        logger.info('Processing withdrawal %s via Bank Transfer to %s', withdrawal_id, tx.bank_account)
    else:
        method = 'unsupported'

    try:
        if tx.payment_provider == 'intasend':
            # Send Money batches settle through the webhook, but the callback
            # is sent once and never retried — poll the batch here so a missed
            # delivery still releases (or returns) the reserved artifacts.
            from .intasend import IntaSendClient, payout_outcome

            stored = (tx.flutterwave_response or {}).get('intasend') or {}
            tracking = tx.provider_ref or tx.flutterwave_id or str(stored.get('tracking_id') or '')
            if not tracking:
                logger.warning('IntaSend withdrawal %s has no batch reference', withdrawal_id)
                return
            result = IntaSendClient().payout_status(tracking)
            if result.transport_error:
                raise self.retry(Exception(result.message))
            payload = result.data if isinstance(result.data, dict) else {}
            if not result.success and not payload:
                # Unknown batch (wrong environment) — leave it pending rather
                # than refunding a payout that may well have gone out.
                tx.description = f'IntaSend payout {tracking} not found; awaiting webhook'
                tx.save(update_fields=['description'])
                return
            outcome = payout_outcome(payload)
            if outcome == 'complete':
                _complete_withdrawal(tx, payload)
            elif outcome == 'failed':
                _refund_failed_withdrawal(tx, reason='IntaSend payout failed')
            else:
                tx.description = (
                    f'M-Pesa payout via IntaSend pending ({payload.get("status") or payload.get("status_code") or "processing"})'
                )
                tx.save(update_fields=['description'])
            return

        if method != 'Bank Transfer':
            # There is no implemented outbound M-Pesa/PayPal transfer call.
            # Never represent an unexecuted payout as completed.
            tx.description = f'Withdrawal via {method} awaiting manual/provider integration'
            tx.save(update_fields=['description'])
            logger.warning('Withdrawal %s left pending: provider path unavailable (%s)', withdrawal_id, method)
            return

        # Bank transfers are initiated synchronously by WithdrawView. This task
        # reconciles the provider state only after a provider id exists.
        if not tx.flutterwave_id:
            tx.description = 'Bank transfer pending provider reference'
            tx.save(update_fields=['description'])
            return

        result = FlutterwaveClient().verify_transfer(tx.flutterwave_id)
        provider_status = str((result.data or {}).get('status', '')).upper()
        tx.flutterwave_response = result.data
        if result.success and provider_status in {'SUCCESSFUL', 'SUCCESS'}:
            _complete_withdrawal(tx, result.data)
        elif provider_status in {'FAILED', 'CANCELLED', 'REVERSED'}:
            _refund_failed_withdrawal(tx, reason=f'provider status {provider_status}')
        else:
            tx.description = f'Withdrawal via {method} pending provider confirmation'
            tx.save(update_fields=['description', 'flutterwave_response'])
    except Exception as exc:  # noqa: BLE001
        raise self.retry(exc=exc)


def _refund_failed_withdrawal(tx, reason='provider failure'):
    """Atomically refund a failed debit once; safe under webhook/task replay."""
    from .models import ArtifactTransaction
    from .ledger import PostingLine, post_entry
    from apps.profiles.models import Profile

    with db_transaction.atomic():
        locked = ArtifactTransaction.objects.select_for_update().get(pk=tx.pk)
        if locked.status != 'pending':
            return False
        source = (locked.flutterwave_response or {}).get('wallet_source', 'regular')
        profile = Profile.objects.select_for_update().get(pk=locked.user_id)
        field = 'creator_balance' if source == 'creator' else 'artifact_balance'
        balance = dict(getattr(profile, field) or {})
        balance[locked.artifact_type] = balance.get(locked.artifact_type, 0) + locked.quantity
        entry, _ = post_entry(
            operation='withdrawal_refund', owner=profile,
            idempotency_key=f'{locked.id}:refund',
            payload={'artifact_type': locked.artifact_type, 'quantity': locked.quantity},
            lines=[
                PostingLine('escrow', locked.artifact_type, 'debit', locked.quantity),
                PostingLine('seller' if source == 'creator' else 'buyer', locked.artifact_type, 'credit', locked.quantity, profile, source if source == 'creator' else 'regular'),
            ],
        )
        setattr(profile, field, balance)
        profile.save(update_fields=[field])
        locked.status = 'failed'
        locked.description = f'Withdrawal failed; artifacts returned ({reason})'
        locked.save(update_fields=['status', 'description'])
        ArtifactTransaction.objects.get_or_create(
            user=locked.user,
            transaction_type='refund',
            artifact_type=locked.artifact_type,
            quantity=locked.quantity,
            direction='credit',
            reference_id=f'withdrawal_refund:{locked.id}',
            defaults={
                'status': 'completed',
                'fiat_amount': locked.fiat_amount,
                'fiat_currency': locked.fiat_currency,
                'description': f'Automatic refund for failed withdrawal {locked.tx_ref}',
                'journal_entry': entry,
            },
        )
        return True


@shared_task
def process_pending_withdrawals():
    from .models import ArtifactTransaction
    pending = ArtifactTransaction.objects.filter(
        transaction_type='withdrawal', status='pending',
    )[:50]
    for tx in pending:
        process_withdrawal.delay(str(tx.id))


@shared_task
def reconcile_pending_mpesa():
    """Safety net for STK pushes whose callback never arrived.

    Every pending Daraja charge older than two minutes is queried; a
    settled outcome goes through the same settlement path as the callback,
    so wallet credits, order payments and tier activations still land
    exactly once. Charges unanswered after an hour are failed.
    """
    from django.utils import timezone as tz

    from . import daraja
    from .models import ArtifactTransaction
    from .mpesa_settlement import settle_checkout

    if not daraja.is_configured():
        return {'skipped': 'daraja_not_configured'}
    now = tz.now()
    summary = {'checked': 0, 'settled': 0, 'failed': 0, 'pending': 0, 'errors': 0}

    def run_query(checkout_id, payload_hint=''):
        summary['checked'] += 1
        try:
            result = daraja.stk_query(checkout_id)
        except Exception:  # noqa: BLE001
            summary['errors'] += 1
            logger.exception('mpesa_query_failed checkout=%s', checkout_id)
            return
        data = result.data or {}
        code = str(data.get('ResultCode', result.response_code or ''))
        if code == '0':
            amount = None
            items = ((data.get('CallbackMetadata') or {}).get('Item') or [])
            for item in items:
                if isinstance(item, dict) and item.get('Name') == 'Amount':
                    try:
                        amount = float(item['Value'])
                    except (TypeError, ValueError):
                        amount = None
            outcome = settle_checkout(checkout_id, amount, data, success=True)
            summary['settled' if outcome in ('settled', 'already') else 'pending'] += 1
        elif code in ('1032', '1037', '2001', '1025', '1001', '1019', '1'):
            desc = (
                str(data.get('ResultDesc') or '')
                or daraja.RESULT_MESSAGES.get(int(code), 'M-Pesa payment failed.')
            )
            settle_checkout(checkout_id, None, data, success=False, result_desc=desc)
            summary['failed'] += 1
        else:
            summary['pending'] += 1

    cutoff = now - tz.timedelta(minutes=2)
    stale = now - tz.timedelta(hours=1)

    wallet_qs = ArtifactTransaction.objects.filter(
        payment_provider='daraja', status='pending',
        provider_ref__isnull=False, provider_ref__gt='',
        created_at__lte=cutoff,
    ).order_by('created_at')[:100]
    for tx in wallet_qs:
        if tx.created_at <= stale:
            settle_checkout(
                tx.provider_ref, None,
                {'error': 'mpesa_callback_timeout'} if not tx.provider_response else tx.provider_response,
                success=False, result_desc='M-Pesa confirmation timed out.',
            )
            summary['failed'] += 1
        else:
            run_query(tx.provider_ref)

    from apps.marketplace.models import PaymentIntent

    intent_qs = PaymentIntent.objects.filter(
        provider='daraja', status='awaiting_confirmation',
        provider_reference__gt='', created_at__lte=cutoff,
    ).order_by('created_at')[:100]
    for intent in intent_qs:
        if intent.created_at <= stale:
            settle_checkout(
                intent.provider_reference, None,
                {'error': 'mpesa_callback_timeout'},
                success=False, result_desc='M-Pesa confirmation timed out.',
            )
            summary['failed'] += 1
        else:
            run_query(intent.provider_reference)

    from apps.gyms.models import GymTierSubscription

    tier_qs = GymTierSubscription.objects.filter(
        mpesa_checkout_request_id__gt='', mpesa_settled_at__isnull=True,
        updated_at__lte=cutoff,
    ).order_by('updated_at')[:100]
    for sub in tier_qs:
        if sub.updated_at <= stale:
            settle_checkout(
                sub.mpesa_checkout_request_id, None,
                {'error': 'mpesa_callback_timeout'},
                success=False, result_desc='M-Pesa confirmation timed out.',
            )
            summary['failed'] += 1
        else:
            run_query(sub.mpesa_checkout_request_id)

    logger.info('mpesa_reconciliation summary=%s', summary)
    return summary


@shared_task
def reconcile_flutterwave_transactions():
    """Daily provider/internal-ledger reconciliation summary.

    Returns serialisable counts for Celery results and emits an ERROR log for
    actionable mismatches; no balance mutation occurs here.
    """
    from .models import ArtifactTransaction
    from .flutterwave import FlutterwaveClient

    cutoff = timezone.now() - timezone.timedelta(days=30)
    qs = ArtifactTransaction.objects.filter(
        payment_provider='flutterwave',
        created_at__gte=cutoff,
    ).exclude(flutterwave_id='')[:500]
    summary = {'checked': 0, 'matched': 0, 'pending': 0, 'mismatched': 0, 'errors': 0}
    client = FlutterwaveClient()
    for tx in qs:
        summary['checked'] += 1
        try:
            result = (
                client.verify_transfer(tx.flutterwave_id)
                if tx.transaction_type == 'withdrawal'
                else client.verify_transaction(tx.flutterwave_id)
            )
            status_name = str((result.data or {}).get('status', '')).lower()
            if status_name in ('pending', 'new', ''):
                summary['pending'] += 1
            elif (tx.status == 'completed') == (status_name in ('successful', 'success')):
                summary['matched'] += 1
            else:
                summary['mismatched'] += 1
                logger.error(
                    'reconciliation_mismatch tx_id=%s tx_ref=%s internal=%s provider=%s',
                    tx.id, tx.tx_ref, tx.status, status_name,
                )
        except Exception:  # noqa: BLE001
            summary['errors'] += 1
            logger.exception('reconciliation_error tx_id=%s tx_ref=%s', tx.id, tx.tx_ref)
    logger.info('flutterwave_reconciliation summary=%s', summary)
    return summary


@shared_task
def clear_locked_balance():
    from .models import ArtifactTransaction
    from .utils import _get_balance_dict
    from apps.profiles.models import Profile

    held = ArtifactTransaction.objects.filter(
        status='held',
        clearance_at__lte=timezone.now(),
    ).select_related('user', 'counterparty')

    for tx in held:
        with db_transaction.atomic():
            profile_ref = Profile.objects.select_for_update().get(pk=tx.user.pk)
            locked = _get_balance_dict(profile_ref.locked_balance)
            qty = locked.get(tx.artifact_type, 0)
            if qty < tx.quantity:
                tx.status = 'failed'
                tx.description = 'Auto-release failed: insufficient locked balance.'
                tx.save(update_fields=['status', 'description'])
                continue
            locked[tx.artifact_type] = qty - tx.quantity
            profile_ref.locked_balance = locked
            balance = _get_balance_dict(profile_ref.artifact_balance)
            balance[tx.artifact_type] = balance.get(tx.artifact_type, 0) + tx.quantity
            profile_ref.artifact_balance = balance
            profile_ref.save(update_fields=['locked_balance', 'artifact_balance'])
            from .ledger import PostingLine, post_entry
            entry, _ = post_entry(
                operation='escrow_clearance_refund', owner=profile_ref,
                idempotency_key=f'{tx.id}:clearance',
                payload={'artifact_type': tx.artifact_type, 'quantity': tx.quantity},
                lines=[
                    PostingLine('escrow', tx.artifact_type, 'debit', tx.quantity),
                    PostingLine('buyer', tx.artifact_type, 'credit', tx.quantity, profile_ref, 'regular'),
                ],
            )
            ArtifactTransaction.objects.create(
                user=profile_ref,
                transaction_type='refund',
                artifact_type=tx.artifact_type,
                quantity=tx.quantity,
                direction='credit',
                status='completed',
                reference_id=f'{tx.id}:clearance',
                journal_entry=entry,
                description='Automatic escrow clearance refund.',
            )
            tx.status = 'completed'
            tx.description = 'Auto-released (clearance_at reached).'
            tx.save(update_fields=['status', 'description'])


@shared_task
def run_withdrawal_automations():
    """Evaluate saved withdrawal automations (interval / minimum balance).

    The heavy lifting — including the actual withdrawal through the same
    guarded view path — lives in :mod:`apps.wallet.automations`.
    """
    from .automations import run_due_automations
    try:
        summary = run_due_automations()
        logger.info('Withdrawal automation sweep: %s', summary)
        return summary
    except Exception:  # noqa: BLE001 - beat tasks must never raise into Celery
        logger.exception('Withdrawal automation sweep failed')
        return {'error': 'sweep failed'}
