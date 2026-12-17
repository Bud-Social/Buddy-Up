"""Verification-tier checkout, activation, cancellation and webhooks.

The gym tier is a recurring monthly charge in the gym's local currency
(USD default, KES for Kenyan gyms — see ``tier_pricing.py``). Checkout uses
the Flutterwave inline widget exactly like artifact purchases; if we can
create a payment plan for the (tier, currency) pair, the inline checkout
gets ``payment_plan`` attached and Flutterwave bills the card monthly on
its own. If the PSP plan cannot be created (network error, keys missing),
the member sees a one-time charge and must renew manually each month — the
``currency``/``amount_minor`` are then honoured as a per-cycle payment.

Upgrade: immediate on verify (gym.tier flips immediately, badge colour
changes). Downgrade: after the paid period ends, a daily sweep gives 7-day
grace with reminders on days 3, 5 and 6, then flips the gym back to
``regular``. Existing members never get kicked out; the member cap only
blocks *new* joins.
"""

import datetime
import json
import logging
from uuid import uuid4

from django.conf import settings

from django.db import transaction
from django.utils import timezone
from rest_framework import views, status, permissions
from rest_framework.response import Response

from . import capacity, tier_pricing
from .models import Gym, GymMembership, GymTierSubscription

logger = logging.getLogger(__name__)


class _InsufficientArtifacts(Exception):
    pass


def _artifact_cost(request, plan, currency):
    """Artifact cost of a tier plan.

    Precedence: (1) explicit client-supplied cost (``price_artifacts`` /
    ``artifacts`` dict, or ``artifact_type`` + ``quantity``); (2) the plan's
    stored ``artifact_type``/``artifact_quantity`` (ops-editable per tier +
    currency, seeded once from the USD base price); (3) legacy fallback —
    convert the money price at the canonical artifact values, charged in
    dumbbells ($0.10 each in ``ARTIFACT_VALUES``).
    """
    explicit = (
        request.data.get('price_artifacts')
        or request.data.get('artifacts')
        or request.data.get('artifact_cost')
    )
    if isinstance(explicit, dict) and explicit:
        cost = {}
        for key, value in explicit.items():
            try:
                qty = int(value or 0)
            except (TypeError, ValueError):
                continue
            if qty > 0:
                cost[str(key)] = qty
        if cost:
            return cost

    artifact_type = (request.data.get('artifact_type') or '').strip()
    quantity = request.data.get('artifact_quantity') or request.data.get('quantity')
    if artifact_type and quantity:
        try:
            qty = int(quantity)
        except (TypeError, ValueError):
            qty = 0
        if qty > 0:
            return {artifact_type: qty}

    # Stored per-plan artifact price (ops-editable in the DB/admin).
    stored_qty = getattr(plan, 'artifact_quantity', None)
    if stored_qty:
        try:
            stored_qty = int(stored_qty)
        except (TypeError, ValueError):
            stored_qty = 0
        if stored_qty > 0:
            return {(getattr(plan, 'artifact_type', '') or 'dumbbell'): stored_qty}

    import math

    from apps.wallet.serializers import ARTIFACT_VALUES

    amount_major = (plan.amount_minor or 0) / 100.0
    currency_code = (currency or 'USD').upper()
    if currency_code != 'USD':
        amount_major = amount_major / tier_pricing.fx_for(currency_code)
    unit = ARTIFACT_VALUES.get('dumbbell') or 0.10
    qty = int(math.ceil(amount_major / unit)) if amount_major > 0 else 0
    return {'dumbbell': qty} if qty > 0 else {}


def _debit_tier_artifacts(request, gym, cost):
    """Charge a tier purchase in artifacts. Returns 'profile' or 'gym_wallet'.

    Prefers the owner's own artifact balance (the ``deduct_artifacts``
    flow every other gym payment uses); when that cannot cover the cost
    it falls back to the gym's own artifact purse via the existing
    ``capacity.debit_gym_wallet`` helper. Raises ``_InsufficientArtifacts``
    when neither covers it — the caller wraps this in a transaction so a
    multi-artifact cost never debits partially.
    """
    profile = request.user.profile
    balance = profile.artifact_balance or {}
    if cost and all(
        int(balance.get(artifact_type, 0) or 0) >= quantity
        for artifact_type, quantity in cost.items()
    ):
        from apps.wallet.utils import deduct_artifacts

        for artifact_type, quantity in cost.items():
            if not deduct_artifacts(
                profile, artifact_type, quantity,
                reference_id=f'gym_tier:{gym.id}',
            ):
                raise _InsufficientArtifacts()
        return 'profile'

    from .models import GymWallet

    wallet, _ = GymWallet.objects.get_or_create(gym=gym, defaults={'balance': {}})
    wallet_balance = wallet.balance or {}
    if cost and all(
        int(wallet_balance.get(artifact_type, 0) or 0) >= quantity
        for artifact_type, quantity in cost.items()
    ):
        for artifact_type, quantity in cost.items():
            if not capacity.debit_gym_wallet(
                gym, artifact_type, quantity,
                kind='subscription_fee',
                reference_id=f'gym:{gym.id}',
            ):
                raise _InsufficientArtifacts()
        return 'gym_wallet'

    raise _InsufficientArtifacts()


def _activate_tier_with_artifacts(request, gym, tier):
    """Wallet/artifacts tier purchase: debit artifacts, then activate."""
    currency = tier_pricing.currency_for_country(gym.location_country)
    plan = tier_pricing.seeded_plan(tier, currency)
    cost = _artifact_cost(request, plan, currency)
    method = (request.data.get('method') or 'wallet').strip().lower()

    sub, _ = GymTierSubscription.objects.get_or_create(
        gym=gym,
        defaults={'tier': 'regular', 'currency': 'USD', 'amount_minor': 0},
    )
    now = timezone.now()
    if (
        sub.tier == tier and sub.status == GymTierSubscription.ACTIVE
        and sub.current_period_end and sub.current_period_end > now
    ):
        return Response({
            'success': True,
            'data': {
                'tier': gym.tier,
                'current_period_end': sub.current_period_end.isoformat(),
                'auto_renew': sub.auto_renew,
                'method': method,
                'artifacts': cost,
                'already_active': True,
            },
            'message': f'{tier} already active.',
            'errors': None, 'pagination': None,
        })

    try:
        with transaction.atomic():
            charged_from = _debit_tier_artifacts(request, gym, cost)
            sub.tier = tier
            sub.currency = currency
            sub.amount_minor = plan.amount_minor
            sub.flutterwave_tx_ref = f'tier-{uuid4().hex[:12]}'
            sub.flutterwave_subscription_id = ''
            base = sub.current_period_end if sub.current_period_end and sub.current_period_end > now else now
            sub.current_period_end = base + datetime.timedelta(days=30)
            sub.status = GymTierSubscription.ACTIVE
            sub.grace_deadline = None
            sub.auto_renew = False
            sub.save()
            gym.tier = tier
            gym.save(update_fields=['tier', 'updated_at'])
    except _InsufficientArtifacts:
        return Response({
            'success': False,
            'message': 'Insufficient artifact balance to pay for this tier.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_402_PAYMENT_REQUIRED)

    return Response({
        'success': True,
        'data': {
            'tier': gym.tier,
            'current_period_end': sub.current_period_end.isoformat(),
            'auto_renew': sub.auto_renew,
            'method': method,
            'artifacts': cost,
            'charged_from': charged_from,
            'currency': currency,
            'amount_minor': plan.amount_minor,
        },
        'message': f'{tier} verified. Badge upgraded and capacity raised.',
        'errors': None, 'pagination': None,
    })


def _owner_gym(request, gym_slug) -> tuple[Gym, GymMembership | None]:
    gym = Gym.objects.filter(handle__iexact=gym_slug).first()
    if gym is None:
        return None, None
    logger.debug('tier checkout %s gym=%s', gym_slug, gym.handle)
    membership = GymMembership.objects.filter(
        gym=gym, member=request.user.profile,
        role__in=['owner'],
    ).first()
    return gym, membership


def _subscription_payload(sub, gym):
    return {
        'tier': gym.tier,
        'status': 'regular' if gym.tier == 'regular' else sub.status,
        'current_period_end': sub.current_period_end.isoformat() if sub.current_period_end else None,
        'grace_deadline': sub.grace_deadline.isoformat() if sub.grace_deadline else None,
        'auto_renew': sub.auto_renew,
        'currency': sub.currency,
        'amount_minor': sub.amount_minor,
        'capacity': capacity.capacity_status(gym),
    }


class TierOverviewView(views.APIView):
    """GET /gyms/<slug>/tier/ — status + locally-priced plans for all tiers."""

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, gym_slug):
        gym, membership = _owner_gym(request, gym_slug)
        if gym is None:
            return Response({'success': False, 'message': 'Not found.'}, status=status.HTTP_404_NOT_FOUND)
        currency = tier_pricing.currency_for_country(gym.location_country)
        plans = {}
        for tier in ('regular', 'midlevel', 'executive'):
            plan = tier_pricing.seeded_plan(tier, currency)
            plans[tier] = {
                'tier': tier,
                'amount_minor': plan.amount_minor,
                'currency': currency,
                'cap': capacity.member_cap_for_tier(tier),
                'artifact_type': plan.artifact_type or 'dumbbell',
                'artifact_quantity': plan.artifact_quantity,
            }
        try:
            sub = gym.tier_subscription
        except GymTierSubscription.DoesNotExist:
            sub = GymTierSubscription(gym=gym, tier='regular', status='active',
                                      currency='USD', amount_minor=0)
        logger.info('tier overview gym=%s currency=%s country=%s',
                    gym.handle, currency, gym.location_country)
        return Response({
            'success': True,
            'data': {
                'subscription': _subscription_payload(sub, gym),
                'plans': plans,
                'country': (gym.location_country or '').strip().upper()[:2],
                'currency': currency,
            },
            'message': 'OK', 'errors': None, 'pagination': None,
        })


class TierCheckoutView(views.APIView):
    """POST {tier, method} — prepare the Flutterwave checkout for an upgrade."""

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, gym_slug):
        gym, membership = _owner_gym(request, gym_slug)
        if gym is None or membership is None:
            return Response({'success': False, 'message': 'Not found.'}, status=status.HTTP_404_NOT_FOUND)
        tier = (request.data.get('tier') or '').strip().lower()
        if tier not in ('midlevel', 'executive'):
            return Response({'success': False, 'message': 'tier must be midlevel or executive (regular is free).'},
                            status=status.HTTP_400_BAD_REQUEST)

        method = (request.data.get('method') or 'card').strip().lower()
        if method in ('wallet', 'artifacts', 'artifact'):
            return _activate_tier_with_artifacts(request, gym, tier)

        currency = tier_pricing.currency_for_country(gym.location_country)
        plan = tier_pricing.seeded_plan(tier, currency)
        tx_ref = f'tier-{uuid4().hex[:12]}'

        sub, _ = GymTierSubscription.objects.get_or_create(gym=gym,
                                defaults={'tier': 'regular', 'currency': 'USD', 'amount_minor': 0})
        sub.tier = tier
        sub.currency = currency
        sub.amount_minor = plan.amount_minor
        sub.flutterwave_tx_ref = tx_ref
        sub.save()

        response_data = {
            'tx_ref': tx_ref,
            'amount': round(plan.amount_minor / 100.0, 2),
            'currency': currency,
            'tier': tier,
            'country': (gym.location_country or '').strip().upper()[:2],
            'public_key': settings.FLUTTERWAVE_PUBLIC_KEY,
            'customer_email': request.user.email,
            'customer_name': request.user.profile.display_name,
        }

        method = (request.data.get('method') or 'card').lower()

        # Best effort: create the recurring payment plan so the card bills
        # monthly automatically. Failure just means "pay monthly by hand".
        if method == 'card':
            plan_id = self._ensure_payment_plan(tier, currency, plan)
            response_data['payment_plan'] = plan_id
            sub.flutterwave_subscription_id = plan_id or ''
            sub.save(update_fields=['flutterwave_subscription_id'])
            return Response({
                'success': True, 'data': response_data,
                'message': 'Card payment initialised.', 'errors': None, 'pagination': None,
            })

        if method == 'mpesa':
            phone = (request.data.get('mpesa_phone') or '').strip()
            if not phone:
                return Response({'success': False, 'message': 'mpesa_phone is required.'},
                                status=status.HTTP_400_BAD_REQUEST)
            from apps.wallet import daraja as daraja_client

            if daraja_client.is_configured():
                # Daraja charges KES: seed native KES when the plan is
                # USD-denominated, otherwise convert at the deployment rate.
                if currency == 'KES':
                    kes = max(int(plan.amount_minor) // 100, 1)
                else:
                    from decimal import Decimal

                    kes = max(
                        int(Decimal(str(response_data['amount']))
                            * Decimal(str(settings.KES_PER_USD))),
                        1,
                    )
                push = daraja_client.stk_push(phone, kes, tx_ref, f'{tier} tier'[:13])
                sub.flutterwave_tx_ref = tx_ref
                sub.mpesa_checkout_request_id = push.checkout_request_id
                sub.mpesa_amount_kes = kes
                sub.mpesa_settled_at = None
                sub.save(update_fields=[
                    'flutterwave_tx_ref', 'mpesa_checkout_request_id',
                    'mpesa_amount_kes', 'mpesa_settled_at',
                ])
                ok = push.success or push.status == 'pending'
                return Response({
                    'success': ok,
                    'data': {'tx_ref': tx_ref, 'amount': kes, 'currency': 'KES',
                             'checkout_request_id': push.checkout_request_id,
                             'status': 'pending' if ok else push.status,
                             'provider': 'daraja'},
                    'message': push.message or 'M-Pesa prompt sent. Complete on your phone.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_200_OK if ok else status.HTTP_402_PAYMENT_REQUIRED)

            from apps.wallet.flutterwave import FlutterwaveClient
            fw = FlutterwaveClient()
            push = fw.mpesa_stk_push(phone, response_data['amount'], tx_ref, request.user.email)
            sub.flutterwave_tx_ref = tx_ref
            sub.save(update_fields=['flutterwave_tx_ref'])
            return Response({
                'success': push.success or push.status == 'pending',
                'data': {'tx_ref': tx_ref, 'amount': response_data['amount'], 'currency': currency,
                         'flutterwave_ref': push.flutterwave_ref, 'status': push.status},
                'message': push.message or 'M-Pesa prompt sent.', 'errors': None, 'pagination': None,
            }, status=status.HTTP_200_OK if push.success else status.HTTP_402_PAYMENT_REQUIRED)

        return Response({'success': False, 'message': 'method must be wallet, artifacts, card or mpesa.'},
                        status=status.HTTP_400_BAD_REQUEST)

    def _ensure_payment_plan(self, tier, currency, plan):
        if plan.flutterwave_plan_id:
            return plan.flutterwave_plan_id
        from apps.wallet.flutterwave import FlutterwaveClient
        try:
            fw = FlutterwaveClient()
            created = fw._request('POST', 'payment-plans', json={
                'name': f'BuddyUp {tier} tier ({currency})',
                'amount': int(plan.amount_minor / 100),
                'interval': 'monthly',
                'duration': 0,
                'description': f'BuddyUp Fit {tier} verification tier',
                'currency': currency,
            })
            if created.success and isinstance(created.data, dict):
                pid = str(created.data.get('id') or created.flutterwave_ref or '')
                if pid:
                    plan.flutterwave_plan_id = pid
                    plan.save(update_fields=['flutterwave_plan_id'])
                    return pid
        except Exception:  # noqa: BLE001 — recurring is optional; fall back to manual renewals
            logger.warning('Flutterwave payment plan creation failed for %s/%s', tier, currency)
        return ''


class TierConfirmView(views.APIView):
    """POST {tx_ref, flutterwave_id} — verify and activate the tier upgrade."""

    permission_classes = [permissions.IsAuthenticated]

    @transaction.atomic
    def post(self, request, gym_slug):
        gym, membership = _owner_gym(request, gym_slug)
        if gym is None or membership is None:
            return Response({'success': False, 'message': 'Not found.'}, status=status.HTTP_404_NOT_FOUND)
        method = (request.data.get('method') or '').strip().lower()
        if method in ('wallet', 'artifacts', 'artifact'):
            tier = (request.data.get('tier') or '').strip().lower()
            if tier not in ('midlevel', 'executive'):
                existing_sub = GymTierSubscription.objects.filter(gym=gym).first()
                tier = existing_sub.tier if existing_sub and existing_sub.tier in ('midlevel', 'executive') else ''
            if tier not in ('midlevel', 'executive'):
                return Response({'success': False, 'message': 'tier must be midlevel or executive (regular is free).'},
                                status=status.HTTP_400_BAD_REQUEST)
            return _activate_tier_with_artifacts(request, gym, tier)
        tx_ref = (request.data.get('tx_ref') or '').strip()
        checkout_id = str(request.data.get('checkout_request_id') or '')
        flutterwave_id = str(request.data.get('flutterwave_id') or '')
        if not tx_ref or not (flutterwave_id or checkout_id):
            return Response({'success': False, 'message': 'tx_ref and a payment reference are required.'},
                            status=status.HTTP_400_BAD_REQUEST)

        if checkout_id:
            # Daraja: the callback activates the tier; confirm is a status
            # read only (never extend here — settlement already did).
            sub = GymTierSubscription.objects.filter(
                gym=gym, mpesa_checkout_request_id=checkout_id,
            ).first()
            if sub is None and tx_ref:
                sub = GymTierSubscription.objects.filter(
                    gym=gym, flutterwave_tx_ref=tx_ref, mpesa_checkout_request_id__gt='',
                ).first()
            if sub is None:
                return Response({'success': False, 'message': 'Unknown checkout for this gym.'},
                                status=status.HTTP_404_NOT_FOUND)
            settled = sub.mpesa_settled_at is not None
            return Response({
                'success': settled,
                'data': {
                    'tier': gym.tier,
                    'current_period_end': sub.current_period_end.isoformat() if sub.current_period_end else None,
                    'auto_renew': sub.auto_renew,
                    'payment_state': 'completed' if settled else 'pending',
                },
                'message': (
                    f'{sub.tier} verified. Badge upgraded and capacity raised.'
                    if settled else 'Waiting for M-Pesa confirmation…'
                ),
                'errors': None, 'pagination': None,
            }, status=status.HTTP_200_OK if settled else status.HTTP_202_ACCEPTED)

        sub = GymTierSubscription.objects.filter(gym=gym, flutterwave_tx_ref=tx_ref)
        sub = sub.select_for_update().first()
        if sub is None:
            return Response({'success': False, 'message': 'Unknown tx_ref for this gym.'},
                            status=status.HTTP_404_NOT_FOUND)
        if sub.status == GymTierSubscription.ACTIVE and sub.current_period_end and sub.current_period_end > timezone.now():
            pass  # already confirmed; extend idempotently

        from apps.wallet.flutterwave import FlutterwaveClient
        verification = FlutterwaveClient().verify_transaction(flutterwave_id)
        data = verification.data or {}
        paid_ok = verification.success and str(data.get('status', '')).lower() in ('successful', 'succeeded') and \
            str(data.get('currency', '')).upper() == sub.currency and \
            float(data.get('amount') or 0) >= sub.amount_minor / 100.0
        if not paid_ok:
            return Response({
                'success': False,
                'message': verification.message or 'Payment could not be verified.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_402_PAYMENT_REQUIRED)

        now = timezone.now()
        base = sub.current_period_end if sub.current_period_end and sub.current_period_end > now else now
        sub.current_period_end = base + datetime.timedelta(days=30)
        sub.status = GymTierSubscription.ACTIVE
        sub.grace_deadline = None
        sub.auto_renew = bool(sub.flutterwave_subscription_id)
        sub.save()

        gym.tier = sub.tier
        gym.save(update_fields=['tier', 'updated_at'])

        return Response({
            'success': True,
            'data': {
                'tier': gym.tier,
                'current_period_end': sub.current_period_end.isoformat(),
                'auto_renew': sub.auto_renew,
            },
            'message': f'{sub.tier} verified. Badge upgraded and capacity raised.',
            'errors': None, 'pagination': None,
        })


class TierCancelView(views.APIView):
    """POST — stop auto-renew; the tier downgrades after the paid period."""

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, gym_slug):
        gym, membership = _owner_gym(request, gym_slug)
        if gym is None or membership is None:
            return Response({'success': False, 'message': 'Not found.'}, status=status.HTTP_404_NOT_FOUND)
        sub, _ = GymTierSubscription.objects.get_or_create(gym=gym)
        sub.auto_renew = False
        sub.save(update_fields=['auto_renew'])
        return Response({
            'success': True,
            'data': _subscription_payload(sub, gym),
            'message': 'Future charges cancelled. Your tier stays until the paid period ends.',
            'errors': None, 'pagination': None,
        })


class TierWebhookView(views.APIView):
    """Flutterwave events for tier subscriptions and renewals."""

    permission_classes = []

    def post(self, request):
        import hmac as hmac_module
        from django.conf import settings

        expected_hash = getattr(settings, 'FLUTTERWAVE_WEBHOOK_HASH', '')
        signature = request.headers.get('verif-hash', '')
        if not expected_hash:
            logger.warning('tier webhook rejected: FLUTTERWAVE_WEBHOOK_HASH not configured')
            return Response(status=status.HTTP_503_SERVICE_UNAVAILABLE)
        if not signature or not hmac_module.compare_digest(str(signature), str(expected_hash)):
            logger.warning('tier webhook rejected: bad verif-hash')
            return Response(status=status.HTTP_403_FORBIDDEN)

        try:
            event = json.loads(request.body)
        except (json.JSONDecodeError, AttributeError):
            event = request.data

        event_type = event.get('event', '')
        data = event.get('data', {}) if isinstance(event.get('data'), dict) else {}
        tx_ref = str(data.get('tx_ref', '') or data.get('txRef', '') or '')
        payment_plan = str(data.get('payment_plan', '') or data.get('paymentPlan', '') or '')
        customer = data.get('customer') if isinstance(data.get('customer'), dict) else {}
        customer_email = str(customer.get('email', '') or '').lower()

        sub = None
        if tx_ref.startswith('tier-'):
            sub = GymTierSubscription.objects.filter(flutterwave_tx_ref=tx_ref).select_related('gym').first()
        elif payment_plan:
            # Recurring charge from the payment plan: match plan + owner email.
            matches = GymTierSubscription.objects.filter(flutterwave_subscription_id=payment_plan).select_related('gym')
            for candidate in matches:
                emails = list(
                    GymMembership.objects.filter(gym=candidate.gym, role='owner')
                    .select_related('member').values_list('member__user__email', flat=True)
                )
                if emails and any(e and e.lower() == customer_email for e in emails):
                    sub = candidate
                    break

        if sub is None:
            return Response({'status': 'ignored'})

        if event_type == 'charge.completed' and str(data.get('status', '')).lower() in ('successful', 'succeeded'):
            now = timezone.now()
            base = sub.current_period_end if sub.current_period_end and sub.current_period_end > now else now
            sub.current_period_end = base + datetime.timedelta(days=30)
            sub.status = GymTierSubscription.ACTIVE
            sub.grace_deadline = None
            sub.save()
            gym = sub.gym
            gym.tier = sub.tier
            gym.save(update_fields=['tier', 'updated_at'])
            return Response({'status': 'ok'})

        if event_type in ('subscription.cancelled', 'subscription.expired'):
            sub.status = GymTierSubscription.CANCELLED
            sub.grace_deadline = None
            sub.save()
            gym = sub.gym
            if gym.tier != 'regular':
                gym.tier = 'regular'
                gym.save(update_fields=['tier', 'updated_at'])
            from apps.notifications.tasks import _deliver_notification
            for owner in GymMembership.objects.filter(gym=gym, role='owner', subscription_active=True):
                _deliver_notification(
                    str(owner.member.user_id), 'gym_tier_cancelled',
                    f'{gym.name} verification tier ended',
                    'Your tier ended, so new members may not join past the free Regular cap. Resubscribe to raise it.',
                    {'gym_handle': gym.handle},
                )
            return Response({'status': 'ok'})

        if event_type in ('charge.failed', 'payment.failed', 'invoice.payment_failed'):
            sub.status = GymTierSubscription.GRACE
            sub.grace_deadline = timezone.now() + datetime.timedelta(days=7)
            sub.save()
            return Response({'status': 'ok'})

        return Response({'status': 'ignored'})


class TierWalletView(views.APIView):
    """GET /gyms/<slug>/wallet/ — balance and ledger for the revenue tab."""

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, gym_slug):
        gym = Gym.objects.filter(handle__iexact=gym_slug).first()
        if gym is None:
            return Response({'success': False, 'message': 'Not found.'}, status=status.HTTP_404_NOT_FOUND)
        membership = GymMembership.objects.filter(
            gym=gym, member=request.user.profile,
            role__in=['owner', 'co_owner'],
        ).first()
        if membership is None:
            return Response({'success': False, 'message': 'Not found.'}, status=status.HTTP_404_NOT_FOUND)

        from .models import GymWallet
        from django.db.models import Sum, Count

        wallet, _ = GymWallet.objects.get_or_create(gym=gym, defaults={'balance': {}})
        window_days = int(request.query_params.get('days') or 30)
        if window_days not in (7, 30, 90, 365):
            window_days = 30
        window_start = timezone.now() - datetime.timedelta(days=window_days)
        entries = wallet.entries.filter(created_at__gte=window_start).order_by('-created_at')

        by_kind = {}
        for row in entries.values('kind', 'direction').annotate(total=Sum('quantity'), n=Count('id')):
            by_kind.setdefault(row['kind'], {})[row['direction']] = {
                'quantity': row['total'] or 0,
                'count': row['n'],
            }

        return Response({
            'success': True,
            'data': {
                'balance': wallet.balance or {},
                'usd_estimate': capacity.usd_estimate(wallet.balance or {}),
                'entries': [
                    {
                        'id': str(e.id),
                        'artifact_type': e.artifact_type,
                        'quantity': e.quantity,
                        'direction': e.direction,
                        'kind': e.kind,
                        'reference_id': e.reference_id,
                        'note': e.note,
                        'created_at': e.created_at.isoformat(),
                    }
                    for e in entries[:200]
                ],
                'by_kind': by_kind,
                'window_days': window_days,
                'capacity': capacity.capacity_status(gym),
                'donations_received': (gym.wallet_balance or {}).get('donations_received', 0.0),
            },
            'message': 'OK', 'errors': None, 'pagination': None,
        })
