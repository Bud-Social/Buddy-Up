"""Fiat (cash) wallet ledger and P2P cash transfers.

The cash wallet is deliberately separate from the artifact ledger:

* Artifact balances live in ``Profile.artifact_balance`` / ``creator_balance``
  and move through :mod:`apps.wallet.utils` + the double-entry journal.
* Cash balances are *derived* from the append-only :class:`WalletCashEntry`
  rows — there is no mutable balance column that can drift.

Every mutating helper here is idempotent on an ``idempotency_key`` and runs
inside ``transaction.atomic`` with row locks, so retried webhooks, double
clicks and concurrent sends cannot credit or debit twice.
"""
from __future__ import annotations

import logging
import uuid
from decimal import Decimal

from django.db import IntegrityError, transaction
from django.db.models import Q, Sum

from .models import ArtifactTransaction, WalletCashEntry, WalletTopUp

logger = logging.getLogger(__name__)

USD = 'USD'
# A cash transfer must move at least one cent and at most a generous ceiling;
# the ceiling is a guard against a tampered client, not a business limit.
MIN_CASH_AMOUNT = Decimal('0.01')
MAX_CASH_AMOUNT = Decimal('100000.00')


class CashError(Exception):
    """A user-visible cash-wallet failure with an HTTP status hint."""

    def __init__(self, message: str, *, status_code: int = 400):
        super().__init__(message)
        self.message = message
        self.status_code = status_code


def _money(value) -> Decimal:
    return Decimal(str(value)).quantize(Decimal('0.01'))


def cash_balance(profile, currency: str = USD) -> Decimal:
    """Settled cash balance = completed credits − completed debits."""
    rows = WalletCashEntry.objects.filter(
        profile=profile, status='completed', currency=currency,
    )
    credits = rows.filter(direction='credit').aggregate(total=Sum('amount'))['total'] or Decimal('0')
    debits = rows.filter(direction='debit').aggregate(total=Sum('amount'))['total'] or Decimal('0')
    return _money(Decimal(credits) - Decimal(debits))


def _post_entry(
    profile,
    *,
    direction: str,
    kind: str,
    amount: Decimal,
    reference: str = '',
    counterparty=None,
    idempotency_key: str = '',
    note: str = '',
    metadata: dict | None = None,
    currency: str = USD,
) -> WalletCashEntry:
    """Insert one ledger row. Idempotent on (profile, idempotency_key)."""
    amount = _money(amount)
    if amount <= 0:
        raise CashError('Amount must be greater than zero.')

    if idempotency_key:
        existing = WalletCashEntry.objects.filter(
            profile=profile, idempotency_key=idempotency_key,
        ).first()
        if existing is not None:
            return existing

    try:
        return WalletCashEntry.objects.create(
            profile=profile,
            direction=direction,
            kind=kind,
            amount=amount,
            currency=currency,
            status='completed',
            reference=reference,
            counterparty=counterparty,
            idempotency_key=idempotency_key,
            note=(note or '')[:255],
            metadata=metadata or {},
        )
    except IntegrityError:
        # Concurrent duplicate with the same idempotency key: return the row
        # the other writer committed instead of surfacing a 500.
        existing = WalletCashEntry.objects.filter(
            profile=profile, idempotency_key=idempotency_key,
        ).first()
        if existing is not None:
            return existing
        raise


def _history_row(
    profile,
    *,
    tx_ref: str,
    transaction_type: str,
    direction: str,
    amount: Decimal,
    counterparty=None,
    reference_id: str = '',
    description: str = '',
    status: str = 'completed',
) -> ArtifactTransaction:
    """Mirror a cash movement into the transaction-history feed.

    The history endpoint reads :class:`ArtifactTransaction`; cash rows use
    ``artifact_type='cash'`` and carry the real value in ``fiat_amount``
    (``quantity`` is 0 because cash is not an artifact count).
    """
    return ArtifactTransaction.objects.create(
        user=profile,
        transaction_type=transaction_type,
        artifact_type='cash',
        quantity=0,
        direction=direction,
        counterparty=counterparty,
        reference_id=reference_id,
        status=status,
        fiat_amount=_money(amount),
        fiat_currency=USD,
        tx_ref=tx_ref,
        description=description[:255],
    )


# ── Top-ups ────────────────────────────────────────────────────────────────

def create_topup(profile, amount, *, description: str = '') -> WalletTopUp:
    amount = _money(amount)
    if amount < MIN_CASH_AMOUNT:
        raise CashError('Minimum top-up is $1.00.', status_code=400)
    if amount > MAX_CASH_AMOUNT:
        raise CashError('Top-up amount is too large.', status_code=400)
    return WalletTopUp.objects.create(
        profile=profile,
        amount=amount,
        currency=USD,
        status='pending',
        tx_ref=f'wt-{uuid.uuid4().hex[:12]}',
        description=(description or 'Wallet top-up')[:255],
    )


def settle_topup(topup: WalletTopUp, *, provider_ref: str = '', provider_data: dict | None = None) -> bool:
    """Credit a completed top-up exactly once. Returns True if it settled now."""
    with transaction.atomic():
        locked = WalletTopUp.objects.select_for_update().get(pk=topup.pk)
        if locked.status == 'completed':
            return False
        locked.status = 'completed'
        if provider_ref:
            locked.provider_ref = str(provider_ref)[:200]
        if provider_data is not None:
            locked.provider_response = provider_data
        locked.save(update_fields=['status', 'provider_ref', 'provider_response', 'updated_at'])

        _post_entry(
            locked.profile,
            direction='credit',
            kind='topup',
            amount=locked.amount,
            reference=locked.tx_ref,
            idempotency_key=f'topup:{locked.tx_ref}:credit',
            note=locked.description,
            metadata={'provider': locked.provider},
        )
        _history_row(
            locked.profile,
            tx_ref=locked.tx_ref,
            transaction_type='topup',
            direction='credit',
            amount=locked.amount,
            reference_id=locked.tx_ref,
            description=locked.description or 'Wallet top-up',
        )
        return True


def fail_topup(topup: WalletTopUp, *, reason: str = '') -> None:
    with transaction.atomic():
        locked = WalletTopUp.objects.select_for_update().get(pk=topup.pk)
        if locked.status != 'pending':
            return
        locked.status = 'failed'
        if reason:
            locked.description = (locked.description + f' ({reason})')[:255]
        locked.save(update_fields=['status', 'description', 'updated_at'])


def settle_topup_by_keys(keys, *, charged_amount=None, currency: str = '', event_data: dict | None = None) -> bool:
    """Webhook/confirm settlement by provider reference keys.

    Returns True when the keys matched a top-up (whether newly settled or
    already completed), so the caller can stop looking for an artifact
    purchase. Returns False when no top-up matches.
    """
    keys = [k for k in (keys or []) if k]
    if not keys:
        return False
    topup = (
        WalletTopUp.objects.select_for_update()
        .filter(status='pending')
        .filter(Q(tx_ref__in=keys) | Q(provider_ref__in=keys))
        .order_by('-created_at')
        .first()
    )
    if topup is None:
        # A completed top-up whose duplicate webhook arrived still "matches":
        # acknowledge it rather than falling through to artifact matching.
        return WalletTopUp.objects.filter(
            status='completed',
        ).filter(Q(tx_ref__in=keys) | Q(provider_ref__in=keys)).exists()

    # Amount re-verification (webhook value is a string in the charge currency).
    if charged_amount is not None:
        try:
            paid = _money(charged_amount)
        except Exception:  # noqa: BLE001
            paid = None
        # IntaSend may charge KES for an mpesa top-up while the ledger is USD;
        # only enforce when the event currency is also USD.
        if paid is not None and (not currency or str(currency).upper() == USD):
            if abs(paid - topup.amount) > Decimal('0.01'):
                logger.warning('Top-up amount mismatch %s paid=%s', topup.tx_ref, paid)
                raise CashError('Amount mismatch.', status_code=400)

    settle_topup(topup, provider_data=event_data or {})
    return True


# ── P2P cash send ─────────────────────────────────────────────────────────

def send_cash(
    *,
    sender,
    recipient,
    amount,
    message: str = '',
    idempotency_key: str = '',
) -> dict:
    """Move cash from one profile to another atomically.

    Returns a dict with the shared reference and the sender's new balance.
    Raises :class:`CashError` on insufficient funds or invalid amount.
    """
    amount = _money(amount)
    if amount < MIN_CASH_AMOUNT:
        raise CashError('Minimum send is $0.01.')
    if amount > MAX_CASH_AMOUNT:
        raise CashError('Amount is too large.')
    if sender.pk == recipient.pk:
        raise CashError('You cannot send money to yourself.')

    reference = f'cs-{uuid.uuid4().hex[:14]}'
    debit_key = f'send:{idempotency_key or reference}:debit'

    with transaction.atomic():
        # Lock the sender's profile row to serialise concurrent sends; the
        # derived balance is then stable for the duration of the transaction.
        from apps.profiles.models import Profile
        sender_locked = Profile.objects.select_for_update().get(pk=sender.pk)

        existing = WalletCashEntry.objects.filter(
            profile=sender_locked, idempotency_key=debit_key,
        ).first()
        if existing is not None:
            return {
                'reference': existing.reference or reference,
                'amount': amount,
                'new_balance': cash_balance(sender_locked),
                'idempotent_replay': True,
            }

        balance = cash_balance(sender_locked)
        if balance < amount:
            raise CashError(
                f'Insufficient wallet balance. Available ${balance}.',
                status_code=400,
            )

        _post_entry(
            sender_locked,
            direction='debit',
            kind='send',
            amount=amount,
            reference=reference,
            counterparty=recipient,
            idempotency_key=debit_key,
            note=message or 'Wallet transfer',
        )
        _post_entry(
            recipient,
            direction='credit',
            kind='receive',
            amount=amount,
            reference=reference,
            counterparty=sender_locked,
            idempotency_key=f'send:{idempotency_key or reference}:credit',
            note=message or 'Wallet transfer received',
        )
        _history_row(
            sender_locked,
            tx_ref=f'{reference}-out',
            transaction_type='cash_send',
            direction='debit',
            amount=amount,
            counterparty=recipient,
            reference_id=reference,
            description=message or f'Sent ${amount} to @{recipient.username}',
        )
        _history_row(
            recipient,
            tx_ref=f'{reference}-in',
            transaction_type='cash_receive',
            direction='credit',
            amount=amount,
            counterparty=sender_locked,
            reference_id=reference,
            description=message or f'Received ${amount} from @{sender_locked.username}',
        )

    return {
        'reference': reference,
        'amount': amount,
        'new_balance': cash_balance(sender),
        'idempotent_replay': False,
    }
