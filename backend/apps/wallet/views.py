import json
import logging
import uuid
from datetime import timedelta

from django.conf import settings
from django.db import transaction as db_transaction
from django.db.models import Q
from django.shortcuts import get_object_or_404
from django.utils import timezone
from django.views.decorators.csrf import csrf_exempt
from django.utils.decorators import method_decorator

from rest_framework import views, permissions, status
from rest_framework.response import Response

from common.pagination import CursorPagination
from .models import (
    ArtifactTransaction, WalletTopUp, SavedPaymentMethod,
    WithdrawalAutomation,
)
from .serializers import (
    ArtifactTransactionSerializer, TipSerializer,
    InitializePurchaseSerializer, ConfirmPurchaseSerializer, PurchasePreviewSerializer,
    BankResolveSerializer, WithdrawSerializer, WithdrawPreviewSerializer,
    GiftArtifactsSerializer, ARTIFACT_VALUES, ARTIFACT_LABELS,
    BUNDLES, PLATFORM_CUTS, SUBSCRIPTION_PLANS,
    WalletTopUpSerializer, WalletTopUpCreateSerializer,
    SavedPaymentMethodSerializer, SavedPaymentMethodCreateSerializer,
    WithdrawalAutomationSerializer, WithdrawalAutomationCreateSerializer,
)
from . import cash as cash_ledger
from . import automations as wd_automations
from apps.guardians.services import guardian_blocks_spends
from apps.profiles.models import Profile
from .flutterwave import FlutterwaveClient
from .currency import local_currency_for_profile
from .intasend import IntaSendClient, PAID_STATES, PENDING_STATES, payout_outcome
from .payments import (
    get_client, kes_from_usd, minor_units, money, normalize_method,
    pick_provider, provider_public_config, verify_payment,
)
from .utils import (
    _get_profile_balance, _get_creator_balance, _get_total_balance,
    credit_artifacts,
    platform_cut, calculate_fiat, reserve_withdrawal,
    transfer_artifacts,
)

logger = logging.getLogger(__name__)


class WalletBalanceView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        profile = request.user.profile
        regular_balance = _get_profile_balance(profile)
        creator_balance = _get_creator_balance(profile)
        total_balance = _get_total_balance(profile)

        def to_list(bal):
            return [{
                'artifact_type': k,
                'label': ARTIFACT_LABELS.get(k, k),
                'quantity': v,
                'usd_value': round(ARTIFACT_VALUES.get(k, 0) * v, 2),
            } for k, v in bal.items() if v > 0]

        regular_list = to_list(regular_balance)
        creator_list = to_list(creator_balance)
        total_list = to_list(total_balance)

        regular_fiat = calculate_fiat(regular_balance)
        creator_fiat = calculate_fiat(creator_balance)
        total_fiat = calculate_fiat(total_balance)

        cash_usd = cash_ledger.cash_balance(profile)

        result = {
            # Fiat cash wallet (top-ups / P2P cash), separate from artifacts.
            'cash_balance': float(cash_usd),
            'cash_currency': 'USD',
            # Legacy keys: `balance`/`total_label` remain regular + creator
            # combined for existing clients.
            'balance': total_list,
            'total_label': total_fiat['display'],
            'total_fiat': total_fiat['amount'],
            'fiat_currency': total_fiat['currency'],
            # Checkout only ever spends `profile.artifact_balance`, so the
            # spendable figure must be labelled separately from earnings.
            'regular_balance': regular_list,
            'regular_total_fiat': regular_fiat['amount'],
            'regular_total_label': regular_fiat['display'],
            'creator_balance': creator_list,
            'creator_total_fiat': creator_fiat['amount'],
            'creator_total_label': creator_fiat['display'],
            'creator_display_name': profile.creator_display_name or '',
        }
        return Response({
            'success': True,
            'data': result,
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })


class CreatorWalletTransferView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        profile = request.user.profile
        artifact_type = request.data.get('artifact_type')
        quantity = request.data.get('quantity')

        if not artifact_type or artifact_type not in ARTIFACT_VALUES:
            return Response({
                'success': False, 'data': None,
                'message': 'Invalid artifact type.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        try:
            quantity = int(quantity)
            if quantity <= 0:
                raise ValueError
        except (TypeError, ValueError):
            return Response({
                'success': False, 'data': None,
                'message': 'Quantity must be a positive integer.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        transfer = transfer_artifacts(
            profile, profile, artifact_type, quantity, source='creator',
            operation='creator_transfer',
            idempotency_key=request.headers.get('Idempotency-Key', ''),
            reference_id=f'creator-transfer:{profile.pk}:{artifact_type}:{quantity}',
        )
        if transfer is None:
            return Response({
                'success': False, 'data': None,
                'message': f'Insufficient {ARTIFACT_LABELS[artifact_type]} tokens in creator wallet.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        entry, created = transfer
        if not created:
            return Response({
                'success': True, 'data': {'journal_entry_id': str(entry.id)},
                'message': 'Already processed.', 'errors': None, 'pagination': None,
            })

        transfer_ref = f'ct_{uuid.uuid4().hex[:12]}'
        ArtifactTransaction.objects.create(
            user=profile,
            transaction_type='creator_transfer',
            artifact_type=artifact_type,
            quantity=quantity,
            direction='debit',
            status='completed',
            reference_id=transfer_ref,
            description='Transfer from creator wallet to regular wallet', journal_entry=entry,
        )
        ArtifactTransaction.objects.create(
            user=profile,
            transaction_type='creator_transfer',
            artifact_type=artifact_type,
            quantity=quantity,
            direction='credit',
            status='completed',
            reference_id=transfer_ref,
            description='Transfer received in regular wallet from creator wallet', journal_entry=entry,
        )

        return Response({
            'success': True,
            'data': {
                'regular_balance': _get_profile_balance(profile),
                'creator_balance': _get_creator_balance(profile),
                'reference_id': transfer_ref,
            },
            'message': f'Transferred {quantity} {ARTIFACT_LABELS[artifact_type]}(s) to regular wallet.',
            'errors': None,
            'pagination': None,
        })


class CreatorProfileView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def patch(self, request):
        profile = request.user.profile
        display_name = request.data.get('creator_display_name', None)

        if display_name is not None:
            display_name = (display_name or '').strip()
            if display_name and (len(display_name) < 3 or len(display_name) > 50):
                return Response({
                    'success': False, 'data': None,
                    'message': 'Creator display name must be between 3 and 50 characters.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)
            profile.creator_display_name = display_name
            profile.save(update_fields=['creator_display_name'])

        return Response({
            'success': True,
            'data': {
                'creator_display_name': profile.creator_display_name or '',
                'creator_balance': _get_creator_balance(profile),
            },
            'message': 'Creator profile updated.',
            'errors': None,
            'pagination': None,
        })


class TransactionHistoryView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        tx_type = request.query_params.get('type', '')
        direction = request.query_params.get('direction', '')

        qs = ArtifactTransaction.objects.filter(
            user=request.user.profile,
        ).order_by('-created_at')

        if tx_type:
            qs = qs.filter(transaction_type=tx_type)
        if direction:
            qs = qs.filter(direction=direction)

        paginator = CursorPagination()
        count = qs.count()
        page = paginator.paginate_queryset(qs, request)
        serializer = ArtifactTransactionSerializer(page, many=True)

        return Response({
            'success': True,
            'data': serializer.data,
            'message': 'OK',
            'errors': None,
            'pagination': {
                'count': count,
                'next': paginator.get_next_link(),
                'previous': paginator.get_previous_link(),
            },
        })


class PaymentConfigView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        return Response({
            'success': True,
            'data': provider_public_config(),
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })


class SubscriptionPlansView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        plans = []
        for plan_id, plan in SUBSCRIPTION_PLANS.items():
            plans.append({
                'id': plan_id,
                **plan,
                'currency': 'USD',
            })
        return Response({
            'success': True,
            'data': plans,
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })


class PurchasePreviewView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        serializer = PurchasePreviewSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        preview = _build_purchase_quote(request, data)
        if isinstance(preview, Response):
            return preview
        tx_ref = f'preview-{uuid.uuid4().hex[:12]}'
        return Response({
            'success': True,
            'data': {
                'preview': True,
                'tx_ref': tx_ref,
                **preview,
                'confirm_required': True,
                'steps': ['Choose method', 'Review details', 'Confirm & pay', 'Verify & credit'],
                'warnings': [
                    'Confirm the amount and payment method before continuing.',
                    'Your wallet is credited only after provider confirmation.',
                ],
            },
            'message': 'Review your deposit before confirming.',
            'errors': None,
            'pagination': None,
        })


class WithdrawPreviewView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        serializer = WithdrawPreviewSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        review = _build_withdraw_review(request, data)
        if isinstance(review, Response):
            return review
        return Response({
            'success': True,
            'data': {
                'preview': True,
                **review,
                'confirm_required': True,
                'steps': ['Choose destination', 'Review details', 'Confirm withdrawal', 'Track settlement'],
                'warnings': [
                    'Confirm destination details carefully. Withdrawals may be irreversible once sent.',
                    'Funds are reserved only after you confirm.',
                ],
            },
            'message': 'Review your withdrawal before confirming.',
            'errors': None,
            'pagination': None,
        })


def _build_purchase_quote(request, data):
    bundle_id = data.get('bundle', '')
    if bundle_id and bundle_id in BUNDLES:
        bundle = BUNDLES[bundle_id]
        artifact_type = bundle['artifact']
        quantity = bundle['qty']
        fiat_amount = money(bundle['price'])
        bundle_label = bundle_id
    else:
        artifact_type = data['artifact_type']
        quantity = data['quantity']
        fiat_amount = money(ARTIFACT_VALUES[artifact_type] * quantity)
        bundle_label = ''

    purpose = data.get('purpose') or 'deposit'
    plan_id = (data.get('subscription_plan') or '').strip()
    plan = SUBSCRIPTION_PLANS.get(plan_id)
    if purpose == 'subscription':
        if not plan:
            return Response({
                'success': False, 'data': None,
                'message': 'Select a valid subscription plan.',
                'errors': {'subscription_plan': ['Invalid plan.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        fiat_amount = money(plan['price_usd'])
        # Subscription grants its configured artifact package.
        artifact_type, quantity = next(iter(plan['artifacts'].items()))

    method = normalize_method(data.get('payment_method'))
    provider = pick_provider(method=method, provider=data.get('provider'))
    # Display/charge currency follows the user's consented location (profile
    # country), defaulting to KES for the primary market and USD otherwise.
    trailing_local, _country = local_currency_for_profile(request.user.profile)
    currency = trailing_local if method == 'mpesa' else 'USD'
    amount = money(kes_from_usd(fiat_amount)) if method == 'mpesa' else fiat_amount
    return {
        'purpose': purpose,
        'subscription_plan': plan_id,
        'subscription_label': (plan or {}).get('label', ''),
        'artifact_type': artifact_type,
        'artifact_label': ARTIFACT_LABELS[artifact_type],
        'quantity': quantity,
        'bundle': bundle_label,
        'payment_method': method,
        'provider': provider,
        'amount': float(amount),
        'currency': currency,
        'local_currency': trailing_local,
        'fiat_amount_usd': float(fiat_amount),
        'display_amount': f'{currency} {float(amount):,.2f}',
        'customer_email': request.user.email,
        'customer_name': request.user.profile.display_name or request.user.profile.username,
    }


def _resolve_saved_destination(profile, data):
    """Merge a saved payout method's decrypted destination into ``data``.

    Mutates the validated-data dict in place so both the review and the
    confirmed withdrawal use the same destination. Raises a DRF
    ``ValidationError``-style Response via the caller when the method is
    missing or belongs to another user.
    """
    saved_id = data.get('saved_payment_method_id')
    if not saved_id:
        return None
    saved = SavedPaymentMethod.objects.filter(pk=saved_id, profile=profile).first()
    if saved is None:
        from rest_framework.exceptions import ValidationError
        raise ValidationError({'saved_payment_method_id': ['Saved payment method not found.']})
    method, destination = wd_automations.saved_method_destination(saved)
    data['method'] = method
    for key, value in destination.items():
        data[key] = value
    data['_saved_method'] = saved
    return saved


def _maybe_save_method(profile, data):
    """Persist the destination used for a withdrawal when the user opted in.

    Returns the SavedPaymentMethod (or None). Secrets go through the
    encrypted field; nothing sensitive is logged or returned.
    """
    if not data.get('save_method') or data.get('_saved_method'):
        return data.get('_saved_method')
    method = normalize_method(data.get('method'))
    if method == 'mpesa':
        payload = {'phone': data.get('phone_number', '')}
        provider = 'mpesa'
    elif method == 'paypal':
        payload = {'email': data.get('paypal_email', '')}
        provider = 'paypal'
    elif method == 'bank_transfer':
        payload = {
            'bank_code': data.get('bank_code', ''),
            'account_number': data.get('bank_account', ''),
            'account_name': data.get('account_name', ''),
        }
        provider = 'bank'
    else:
        return None
    if not any(str(v).strip() for v in payload.values()):
        return None
    return SavedPaymentMethod.objects.create(
        profile=profile,
        provider=provider,
        payload=json.dumps(payload),
        subscription_plan='',
    )


def _build_withdraw_review(request, data):
    profile = request.user.profile
    try:
        _resolve_saved_destination(profile, data)
    except Exception as exc:  # noqa: BLE001 - convert to a 400 envelope
        detail = getattr(exc, 'detail', None) or getattr(exc, 'message', str(exc))
        return Response({
            'success': False, 'data': None,
            'message': 'Could not use the saved payment method.',
            'errors': detail if isinstance(detail, (dict, list)) else {'saved_payment_method_id': [str(detail)]},
            'pagination': None,
        }, status=status.HTTP_400_BAD_REQUEST)
    artifact_type = data['artifact_type']
    quantity = data['quantity']
    method = normalize_method(data.get('method'))
    provider = pick_provider(method=method, provider=data.get('provider'), rail='payout')
    source = data.get('source', 'regular')
    fiat_value = money(ARTIFACT_VALUES[artifact_type] * quantity)
    if fiat_value < money('10.00'):
        return Response({
            'success': False, 'data': None,
            'message': 'Minimum withdrawal is $10.00 equivalent.',
            'errors': {'quantity': ['Minimum withdrawal is $10.00 equivalent.']}, 'pagination': None,
        }, status=status.HTTP_400_BAD_REQUEST)

    available = (_get_creator_balance(profile) if source == 'creator' else _get_profile_balance(profile)).get(artifact_type, 0)
    if available < quantity:
        return Response({
            'success': False, 'data': None,
            'message': f'Insufficient {ARTIFACT_LABELS[artifact_type]} tokens in {source} wallet.',
            'errors': {'quantity': ['Insufficient balance.']}, 'pagination': None,
        }, status=status.HTTP_400_BAD_REQUEST)

    destination = {}
    if method == 'bank_transfer':
        destination = {
            'bank_code': data.get('bank_code', ''),
            'bank_account': data.get('bank_account', ''),
            'account_name': data.get('account_name', ''),
        }
        if not destination['bank_code'] or not destination['bank_account']:
            return Response({
                'success': False, 'data': None,
                'message': 'Bank account and bank code are required.',
                'errors': {'bank_account': ['Required.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
    elif method == 'mpesa':
        destination = {'phone_number': data.get('phone_number', '')}
        if not destination['phone_number']:
            return Response({
                'success': False, 'data': None,
                'message': 'M-Pesa phone number is required.',
                'errors': {'phone_number': ['Required.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
    elif method == 'paypal':
        destination = {'paypal_email': data.get('paypal_email', '')}
        if not destination['paypal_email']:
            return Response({
                'success': False, 'data': None,
                'message': 'PayPal email is required.',
                'errors': {'paypal_email': ['Required.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

    local_currency, _country = local_currency_for_profile(profile)
    from .currency import conversion_rate_for
    local_rate = conversion_rate_for(local_currency)

    return {
        'artifact_type': artifact_type,
        'artifact_label': ARTIFACT_LABELS[artifact_type],
        'quantity': quantity,
        'source': source,
        'method': method,
        'provider': provider,
        'fiat_amount_usd': float(fiat_value),
        'local_amount': round(float(fiat_value) * local_rate, 2),
        'local_currency': local_currency,
        'destination': destination,
    }


class InitializePurchaseView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        serializer = InitializePurchaseSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        artifact_type = data['artifact_type']
        quantity = data['quantity']
        payment_method = data['payment_method']
        fiat_amount = round(ARTIFACT_VALUES[artifact_type] * quantity, 2)

        if data.get('bundle') and data['bundle'] in BUNDLES:
            bundle = BUNDLES[data['bundle']]
            artifact_type = bundle['artifact']
            quantity = bundle['qty']
            fiat_amount = bundle['price']

        tx_ref = f'bp-{uuid.uuid4().hex[:12]}'
        from . import daraja

        payment_method = normalize_method(payment_method)
        provider = pick_provider(method=payment_method, provider=data.get('provider'))
        purpose = data.get('purpose') or 'deposit'
        plan_id = (data.get('subscription_plan') or '').strip()
        plan = SUBSCRIPTION_PLANS.get(plan_id)

        if purpose == 'subscription':
            if not plan:
                return Response({
                    'success': False, 'data': None,
                    'message': 'Select a valid subscription plan.',
                    'errors': {'subscription_plan': ['Invalid plan.']}, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)
            fiat_amount = round(float(plan['price_usd']), 2)
            artifact_type, quantity = next(iter(plan['artifacts'].items()))

        daraja_active = payment_method == 'mpesa' and provider in ('auto', 'daraja') and daraja.is_configured()
        effective_provider = 'daraja' if daraja_active else provider

        # Resolve display/charge currency from the user's consented location.
        local_currency, _country = local_currency_for_profile(request.user.profile)

        tx = ArtifactTransaction.objects.create(
            user=request.user.profile,
            transaction_type='platform_subscription' if purpose == 'subscription' else 'purchase',
            artifact_type=artifact_type,
            quantity=quantity,
            direction='credit',
            status='pending',
            fiat_amount=fiat_amount,
            fiat_currency=local_currency,
            payment_provider=effective_provider,
            tx_ref=tx_ref,
            description=(
                f"Subscription {plan.get('label')}" if purpose == 'subscription' and plan
                else f'Purchase {quantity} {ARTIFACT_LABELS[artifact_type]}(s)'
            ),
            provider_response={'purpose': purpose, 'subscription_plan': plan_id, 'provider': effective_provider},
        )

        from django.conf import settings
        fw = FlutterwaveClient()

        # Multi-provider card/PayPal handling (Flutterwave / Paystack / Stripe).
        if payment_method in ('card', 'paypal') and effective_provider == 'paystack':
            ps = get_client('paystack')
            init = ps.initialize_transaction(
                email=request.user.email,
                amount_kobo=max(minor_units(money(kes_from_usd(fiat_amount)) if False else money(fiat_amount)), 1) if tx.fiat_currency == 'USD' else minor_units(money(fiat_amount)),
                reference=tx_ref,
                currency='USD',
                channels=['card'] if payment_method == 'card' else None,
                metadata={'tx_ref': tx_ref, 'purpose': purpose, 'artifact_type': artifact_type, 'quantity': quantity},
            )
            tx.provider_ref = init.flutterwave_ref or tx_ref
            tx.provider_response = {**(tx.provider_response or {}), 'paystack': init.data}
            tx.save(update_fields=['provider_ref', 'provider_response'])
            if init.success:
                return Response({
                    'success': True,
                    'data': {
                        'tx_ref': tx_ref,
                        'provider': 'paystack',
                        'payment_method': payment_method,
                        'amount': fiat_amount,
                        'currency': 'USD',
                        'public_key': getattr(settings, 'PAYSTACK_PUBLIC_KEY', ''),
                        'authorization_url': (init.data or {}).get('authorization_url'),
                        'access_code': (init.data or {}).get('access_code'),
                        'reference': (init.data or {}).get('reference', tx_ref),
                        'status': 'pending',
                    },
                    'message': 'Payment initialized. Complete via Paystack checkout.',
                    'errors': None, 'pagination': None,
                })
            tx.status = 'failed'
            tx.save(update_fields=['status'])
            return Response({'success': False, 'data': None, 'message': init.message or 'Paystack initialization failed.', 'errors': None, 'pagination': None}, status=status.HTTP_402_PAYMENT_REQUIRED)

        if payment_method in ('card', 'paypal') and effective_provider == 'stripe':
            stripe = get_client('stripe')
            currency = 'usd'
            intent = stripe.create_payment_intent(
                amount_minor=minor_units(money(fiat_amount)),
                currency=currency,
                tx_ref=tx_ref,
                customer_email=request.user.email,
                payment_method_types=['card'] if payment_method == 'card' else ['card', 'paypal'],
                metadata={'purpose': purpose, 'artifact_type': artifact_type, 'quantity': str(quantity)},
            )
            tx.provider_ref = intent.flutterwave_ref or ''
            tx.provider_response = {**(tx.provider_response or {}), 'stripe': intent.data}
            tx.save(update_fields=['provider_ref', 'provider_response'])
            if intent.success:
                return Response({
                    'success': True,
                    'data': {
                        'tx_ref': tx_ref,
                        'provider': 'stripe',
                        'payment_method': payment_method,
                        'amount': fiat_amount,
                        'currency': 'USD',
                        'public_key': getattr(settings, 'STRIPE_PUBLIC_KEY', ''),
                        'client_secret': (intent.data or {}).get('client_secret'),
                        'payment_intent_id': (intent.data or {}).get('id'),
                        'status': (intent.data or {}).get('status', 'pending'),
                    },
                    'message': 'Payment initialized. Complete via Stripe.',
                    'errors': None, 'pagination': None,
                })
            tx.status = 'failed'
            tx.save(update_fields=['status'])
            return Response({'success': False, 'data': None, 'message': intent.message or 'Stripe initialization failed.', 'errors': None, 'pagination': None}, status=status.HTTP_402_PAYMENT_REQUIRED)

        if payment_method == 'paypal' and effective_provider == 'flutterwave':
            # Flutterwave hosted checkout supports PayPal where enabled; return init payload for client checkout.
            return Response({
                'success': True,
                'data': {
                    'tx_ref': tx_ref,
                    'provider': 'flutterwave',
                    'payment_method': 'paypal',
                    'amount': fiat_amount,
                    'currency': 'USD',
                    'public_key': settings.FLUTTERWAVE_PUBLIC_KEY,
                    'customer_email': request.user.email,
                    'customer_name': request.user.profile.display_name,
                    'payment_options': 'paypal,card',
                },
                'message': 'PayPal payment initialized. Complete via Flutterwave checkout.',
                'errors': None, 'pagination': None,
            })

        if effective_provider == 'intasend':
            # IntaSend hosts the checkout page; we hand back its URL and keep
            # the checkout id as the reference used to verify the payment.
            client = IntaSendClient()
            if not client.is_configured():
                tx.status = 'failed'
                tx.save(update_fields=['status'])
                return Response({
                    'success': False, 'data': None,
                    'message': 'IntaSend is not configured on this deployment.',
                    'errors': {'provider': [
                        'INTASEND_PUBLISHABLE_KEY / INTASEND_SECRET_KEY are missing.',
                    ]},
                    'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)

            # The purchase quote is denominated in USD (see _build_purchase_quote:
            # only mpesa converts to KES), so the ledger row must say USD too —
            # otherwise the webhook's amount/currency check rejects the charge.
            if str(tx.fiat_currency or '').upper() != 'USD':
                tx.fiat_currency = 'USD'
                tx.save(update_fields=['fiat_currency'])

            frontend = (getattr(settings, 'PUBLIC_FRONTEND_URL', '') or '').rstrip('/')
            profile = request.user.profile
            name = (getattr(profile, 'display_name', '') or '').split()
            checkout = client.initiate_checkout(
                amount=fiat_amount,
                currency='USD',
                email=request.user.email,
                first_name=name[0] if name else (request.user.email.split('@')[0] or 'BuddyUp'),
                last_name=' '.join(name[1:]) if len(name) > 1 else '',
                country='KE',
                redirect_url=f'{frontend}/wallet' if frontend else '',
                api_ref=tx_ref,
                metadata={
                    'tx_ref': tx_ref, 'purpose': purpose,
                    'artifact_type': artifact_type, 'quantity': quantity,
                },
            )
            checkout_data = checkout.data or {}
            if checkout.success and checkout_data.get('url'):
                tx.provider_ref = str(checkout_data.get('id') or '')
                tx.provider_response = {
                    **(tx.provider_response or {}),
                    'intasend': checkout_data,
                }
                tx.save(update_fields=['provider_ref', 'provider_response'])
                return Response({
                    'success': True,
                    'data': {
                        'tx_ref': tx_ref,
                        'provider': 'intasend',
                        'payment_method': payment_method,
                        'amount': fiat_amount,
                        'currency': 'USD',
                        'checkout_url': checkout_data.get('url'),
                        'checkout_id': checkout_data.get('id'),
                        'public_key': getattr(settings, 'INTASEND_PUBLISHABLE_KEY', ''),
                        'status': 'pending',
                    },
                    'message': 'IntaSend checkout created. Complete the payment, then confirm.',
                    'errors': None, 'pagination': None,
                })
            tx.status = 'failed'
            tx.save(update_fields=['status'])
            return Response({
                'success': False, 'data': None,
                'message': checkout.message or 'IntaSend initialization failed.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_402_PAYMENT_REQUIRED)

        if payment_method == 'mpesa':
            phone = data.get('mpesa_phone', '')
            if not phone:
                tx.status = 'failed'
                tx.save(update_fields=['status'])
                return Response({
                    'success': False, 'data': None,
                    'message': 'M-Pesa phone number is required.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)

            if daraja_active:
                # Daraja charges KES only: convert the USD price at the
                # deployment rate and record the exact figure charged so
                # the callback can be amount-verified.
                from decimal import Decimal

                kes = max(int(Decimal(str(fiat_amount)) * Decimal(str(settings.KES_PER_USD))), 1)
                push = daraja.stk_push(
                    phone, kes, tx_ref,
                    f"Purchase {quantity} {ARTIFACT_LABELS[artifact_type]}(s)"[:13],
                )
                tx.provider_ref = push.checkout_request_id
                tx.provider_response = push.data
                tx.provider_amount = kes
                tx.phone_number = daraja.normalize_phone(phone)
                tx.save(update_fields=[
                    'provider_ref', 'provider_response', 'provider_amount', 'phone_number',
                ])
                if push.success or push.status == 'pending':
                    return Response({
                        'success': True,
                        'data': {
                            'tx_ref': tx_ref,
                            'checkout_request_id': push.checkout_request_id,
                            'status': 'pending',
                            'amount': kes,
                            'currency': 'KES',
                            'provider': 'daraja',
                        },
                        'message': 'M-Pesa payment prompt sent. Complete on your phone.',
                        'errors': None, 'pagination': None,
                    })
                tx.status = 'failed'
                tx.save(update_fields=['status'])
                return Response({
                    'success': False, 'data': None,
                    'message': push.message or 'M-Pesa payment initiation failed.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_402_PAYMENT_REQUIRED)

            flutterwave_resp = fw.mpesa_stk_push(phone, fiat_amount, tx_ref, request.user.email)
            tx.flutterwave_id = flutterwave_resp.flutterwave_ref or ''
            tx.flutterwave_response = flutterwave_resp.data
            tx.save(update_fields=['flutterwave_id', 'flutterwave_response'])

            if flutterwave_resp.success or flutterwave_resp.status == 'pending':
                return Response({
                    'success': True,
                    'data': {
                        'tx_ref': tx_ref,
                        'flutterwave_ref': flutterwave_resp.flutterwave_ref,
                        'status': flutterwave_resp.status,
                        'public_key': settings.FLUTTERWAVE_PUBLIC_KEY,
                    },
                    'message': 'M-Pesa payment prompt sent. Complete on your phone.',
                    'errors': None, 'pagination': None,
                })
            else:
                tx.status = 'failed'
                tx.save(update_fields=['status'])
                return Response({
                    'success': False, 'data': None,
                    'message': flutterwave_resp.message or 'M-Pesa payment initiation failed.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_402_PAYMENT_REQUIRED)

        elif payment_method == 'card':
            return Response({
                'success': True,
                'data': {
                    'tx_ref': tx_ref,
                    'amount': fiat_amount,
                    'currency': 'USD',
                    'public_key': settings.FLUTTERWAVE_PUBLIC_KEY,
                    'customer_email': request.user.email,
                    'customer_name': request.user.profile.display_name,
                },
                'message': 'Card payment initialized. Complete via Flutterwave checkout.',
                'errors': None, 'pagination': None,
            })

        return Response({
            'success': True,
            'data': {
                'tx_ref': tx_ref,
                'public_key': settings.FLUTTERWAVE_PUBLIC_KEY,
            },
            'message': 'Payment initialized.',
            'errors': None, 'pagination': None,
        })


def _intasend_reference(tx, fallback: str) -> str:
    """Invoice id for an IntaSend payment, resolving its checkout session.

    At checkout time only the checkout id exists, while ``payment/status/``
    wants the invoice id — which the session gains as ``tracking_id`` once the
    customer starts paying. The stored session (id + signature) bridges the
    two, so a confirm press can verify a payment the webhook has not arrived
    for yet.
    """
    stored = (tx.provider_response or {}).get('intasend')
    if not isinstance(stored, dict):
        return fallback
    for key in ('invoice_id', 'tracking_id'):
        value = str(stored.get(key) or '')
        if value:
            return value
    checkout_id = str(stored.get('id') or '')
    signature = str(stored.get('signature') or '')
    if not (checkout_id and signature):
        return fallback
    details = IntaSendClient().checkout_details(checkout_id, signature)
    if details.success and isinstance(details.data, dict):
        tracking = str(details.data.get('tracking_id') or '')
        if tracking:
            tx.provider_response = {
                **(tx.provider_response or {}),
                'intasend': {**stored, 'tracking_id': tracking, 'invoice_id': tracking},
            }
            tx.save(update_fields=['provider_response'])
            return tracking
    return fallback


class ConfirmPurchaseView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        serializer = ConfirmPurchaseSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        tx = get_object_or_404(ArtifactTransaction, tx_ref=data['tx_ref'], user=request.user.profile)

        if tx.payment_provider == 'daraja':
            # The STK callback settles Daraja purchases; confirm is only a
            # status read. Never credit here — the callback (or the sweep)
            # owns settlement, exactly once.
            state = 'completed' if tx.status == 'completed' else (
                'failed' if tx.status == 'failed' else 'pending'
            )
            return Response({
                'success': state == 'completed', 'data': {
                    'transaction': ArtifactTransactionSerializer(tx).data,
                    'new_balance': _get_profile_balance(request.user.profile),
                    'payment_state': state,
                },
                'message': (
                    'Payment confirmed.' if state == 'completed'
                    else 'Payment failed.' if state == 'failed'
                    else 'Waiting for M-Pesa confirmation…'
                ),
                'errors': None, 'pagination': None,
            }, status=status.HTTP_200_OK if state != 'failed' else status.HTTP_402_PAYMENT_REQUIRED)

        if tx.status == 'completed':
            return Response({
                'success': True, 'data': {
                    'transaction': ArtifactTransactionSerializer(tx).data,
                    'new_balance': _get_profile_balance(request.user.profile),
                },
                'message': 'Already confirmed.',
                'errors': None, 'pagination': None,
            })

        provider = (data.get('provider') or tx.payment_provider or 'flutterwave').lower()
        provider_ref = data.get('provider_ref') or data.get('flutterwave_id') or tx.provider_ref or tx.flutterwave_id or tx.tx_ref
        if provider == 'intasend':
            provider_ref = _intasend_reference(tx, provider_ref)
        verification = verify_payment(provider=provider, reference=provider_ref)

        if verification.transport_error:
            # We do not know the charge's state. Marking the row failed here
            # used to lose a real payment to a timeout; leave it pending so a
            # retry or the webhook can still settle it.
            return Response({
                'success': False, 'data': None,
                'message': 'Could not reach the payment provider. Your payment is '
                           'still pending; try again shortly.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_503_SERVICE_UNAVAILABLE)

        if provider == 'intasend':
            # IntaSend reports a real invoice state (PENDING → PROCESSING →
            # COMPLETE), so "not paid yet" has to stay pending instead of being
            # marked failed the way a Flutterwave-style verify would — a card
            # session the customer has not finished is not a failed payment.
            vdata = verification.data if isinstance(verification.data, dict) else {}
            invoice = vdata if 'state' in vdata else (vdata.get('invoice') or {})
            if not isinstance(invoice, dict):
                invoice = {}
            state = str(invoice.get('state') or '').upper()

            if verification.status == 'error' and not invoice:
                # A rejected key or a bad reference tells us nothing about the
                # charge: leave it pending so the webhook can still settle it.
                return Response({
                    'success': False, 'data': {
                        'transaction': ArtifactTransactionSerializer(tx).data,
                        'payment_state': 'unknown',
                    },
                    'message': verification.message or 'Could not reach IntaSend. Try again shortly.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_503_SERVICE_UNAVAILABLE)

            if verification.status == 'pending' or not state or state in PENDING_STATES:
                return Response({
                    'success': False, 'data': {
                        'transaction': ArtifactTransactionSerializer(tx).data,
                        'new_balance': _get_profile_balance(request.user.profile),
                        'payment_state': 'pending',
                        'invoice_state': state or 'UNKNOWN',
                    },
                    'message': (
                        'Payment received. Waiting for IntaSend to confirm…'
                        if state in ('PROCESSING', 'RETRY', 'PARTIAL', 'ON-HOLD')
                        else 'Waiting for payment. Complete the IntaSend checkout, then confirm again.'
                    ),
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_200_OK)

            paid_ok = state in PAID_STATES
            verified_amount = float(invoice.get('value') or 0)
            verified_currency = str(invoice.get('currency') or '').upper()
            expected_amount = float(tx.fiat_amount)
            api_ref = str(invoice.get('api_ref') or '')
            if (not paid_ok
                    or abs(verified_amount - expected_amount) > 0.01
                    or (api_ref and api_ref not in (tx.tx_ref, provider_ref, str(tx.provider_ref or '')))
                    or (verified_currency and verified_currency != str(tx.fiat_currency or '').upper())):
                tx.status = 'failed'
                tx.flutterwave_response = invoice
                tx.provider_response = {**(tx.provider_response or {}), 'verification': invoice}
                tx.save(update_fields=['status', 'flutterwave_response', 'provider_response'])
                return Response({
                    'success': False, 'data': None,
                    'message': (
                        'Amount mismatch. Transaction flagged.' if paid_ok
                        else str(invoice.get('failed_reason') or 'Payment did not complete.')
                    ),
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_402_PAYMENT_REQUIRED)

            with db_transaction.atomic():
                tx = ArtifactTransaction.objects.select_for_update().get(pk=tx.pk)
                if tx.status != 'completed':
                    credit_artifacts(
                        request.user.profile, tx.artifact_type, tx.quantity,
                        idempotency_key=f'purchase:{tx.tx_ref}', reference_id=tx.tx_ref,
                    )
                    tx.status = 'completed'
                    tx.flutterwave_id = str(invoice.get('invoice_id') or provider_ref)
                    tx.flutterwave_response = invoice
                    tx.provider_response = {**(tx.provider_response or {}), 'verification': invoice}
                    tx.save(update_fields=[
                        'status', 'flutterwave_id', 'flutterwave_response', 'provider_response',
                    ])

            return Response({
                'success': True,
                'data': {
                    'transaction': ArtifactTransactionSerializer(tx).data,
                    'new_balance': _get_profile_balance(request.user.profile),
                },
                'message': f'Purchased {tx.quantity} {ARTIFACT_LABELS.get(tx.artifact_type, tx.artifact_type)}(s).',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_201_CREATED)

        if verification.success and verification.data:
            vdata = verification.data or {}
            if provider == 'paystack':
                verified_amount = float((vdata.get('amount') or 0)) / 100.0
                verified_ref = str(vdata.get('reference') or provider_ref)
                verified_currency = str(vdata.get('currency') or tx.fiat_currency)
                paid_ok = str(vdata.get('status', '')).lower() == 'success'
            elif provider == 'stripe':
                verified_amount = float((vdata.get('amount_received') or vdata.get('amount') or 0)) / 100.0
                verified_ref = str(vdata.get('id') or provider_ref)
                verified_currency = str((vdata.get('currency') or tx.fiat_currency)).upper()
                paid_ok = str(vdata.get('status', '')).lower() in ('succeeded', 'complete', 'paid')
            else:
                verified_amount = float(vdata.get('amount', 0))
                verified_ref = str(vdata.get('tx_ref', '') or provider_ref)
                verified_currency = str(vdata.get('currency', ''))
                paid_ok = True
            expected_amount = float(tx.fiat_amount)
            if (not paid_ok
                    or abs(verified_amount - expected_amount) > 0.01
                    or (verified_ref and verified_ref not in (tx.tx_ref, provider_ref, str(tx.provider_ref or '')))
                    or (verified_currency and verified_currency.upper() != str(tx.fiat_currency).upper())):
                tx.status = 'failed'
                tx.flutterwave_response = verification.data
                tx.provider_response = {**(tx.provider_response or {}), 'verification': verification.data}
                tx.save(update_fields=['status', 'flutterwave_response', 'provider_response'])
                return Response({
                    'success': False, 'data': None,
                    'message': 'Amount mismatch. Transaction flagged.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_402_PAYMENT_REQUIRED)

            with db_transaction.atomic():
                tx = ArtifactTransaction.objects.select_for_update().get(pk=tx.pk)
                if tx.status != 'completed':
                    credit_artifacts(
                        request.user.profile, tx.artifact_type, tx.quantity,
                        idempotency_key=f'purchase:{tx.tx_ref}', reference_id=tx.tx_ref,
                    )
                    tx.status = 'completed'
                    tx.flutterwave_id = data['flutterwave_id']
                    tx.flutterwave_response = verification.data
                    tx.save(update_fields=['status', 'flutterwave_id', 'flutterwave_response'])

            return Response({
                'success': True,
                'data': {
                    'transaction': ArtifactTransactionSerializer(tx).data,
                    'new_balance': _get_profile_balance(request.user.profile),
                },
                'message': f'Purchased {tx.quantity} {ARTIFACT_LABELS.get(tx.artifact_type, tx.artifact_type)}(s).',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_201_CREATED)

        tx.status = 'failed'
        tx.flutterwave_response = verification.data if verification.data else {'error': verification.message}
        tx.save(update_fields=['status', 'flutterwave_response'])

        return Response({
            'success': False, 'data': None,
            'message': verification.message or 'Payment verification failed.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_402_PAYMENT_REQUIRED)


class BankListView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        country = request.query_params.get('country', 'KE')
        fw = FlutterwaveClient()
        resp = fw.get_banks(country)
        if resp.success and resp.data:
            banks = [{'code': b['code'], 'name': b['name']} for b in resp.data if b.get('code') and b.get('name')]
            return Response({
                'success': True, 'data': banks,
                'message': 'OK', 'errors': None, 'pagination': None,
            })
        return Response({
            'success': True, 'data': [],
            'message': 'No banks found.', 'errors': None, 'pagination': None,
        })


class BankResolveView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        serializer = BankResolveSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        fw = FlutterwaveClient()
        resp = fw.resolve_account(data['account_number'], data['bank_code'])
        if resp.success and resp.data:
            return Response({
                'success': True,
                'data': {
                    'account_number': data['account_number'],
                    'bank_code': data['bank_code'],
                    'account_name': resp.data.get('account_name', ''),
                },
                'message': 'Account resolved.',
                'errors': None, 'pagination': None,
            })
        return Response({
            'success': False, 'data': None,
            'message': resp.message or 'Could not resolve account.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_400_BAD_REQUEST)


@method_decorator(csrf_exempt, name='dispatch')
class FlutterwaveWebhookView(views.APIView):
    permission_classes = []

    def post(self, request):
        import hmac as hmac_module
        from django.conf import settings
        from django.db import transaction as db_transaction

        expected_hash = getattr(settings, 'FLUTTERWAVE_WEBHOOK_HASH', '')
        signature = request.headers.get('verif-hash', '')
        # Fail closed: an unconfigured webhook secret must never accept events,
        # otherwise anyone could credit themselves free artifacts.
        if not expected_hash:
            logger.warning('Flutterwave webhook rejected: FLUTTERWAVE_WEBHOOK_HASH not configured')
            return Response(status=status.HTTP_503_SERVICE_UNAVAILABLE)
        if not signature or not hmac_module.compare_digest(str(signature), str(expected_hash)):
            logger.warning('Flutterwave webhook rejected: bad verif-hash')
            return Response(status=status.HTTP_403_FORBIDDEN)

        try:
            event = json.loads(request.body)
        except (json.JSONDecodeError, AttributeError):
            event = request.data

        event_type = event.get('event', '')
        event_data = event.get('data', {}) if isinstance(event.get('data'), dict) else {}

        if event_type == 'charge.completed':
            # Only credit payments Flutterwave marked successful and whose
            # amount matches the pending ledger entry.
            if str(event_data.get('status', '')).lower() != 'successful':
                return Response({'status': 'ignored'})
            tx_ref = event_data.get('tx_ref', '')
            flutterwave_id = str(event_data.get('id', ''))
            try:
                with db_transaction.atomic():
                    tx = ArtifactTransaction.objects.select_for_update().get(tx_ref=tx_ref, status='pending')
                    charged_amount = event_data.get('amount')
                    currency = event_data.get('currency')
                    amount_ok = True
                    try:
                        if charged_amount is not None and tx.fiat_amount is not None:
                            amount_ok = abs(float(charged_amount) - float(tx.fiat_amount)) < 0.01 \
                                and (not currency or not tx.fiat_currency or str(currency) == str(tx.fiat_currency))
                    except (TypeError, ValueError):
                        amount_ok = False
                    if not amount_ok:
                        logger.warning(
                            'Flutterwave webhook amount mismatch tx=%s charged=%s %s',
                            tx_ref, charged_amount, currency,
                        )
                        return Response({'status': 'mismatch'}, status=400)
                    credit_artifacts(
                        tx.user, tx.artifact_type, tx.quantity,
                        idempotency_key=f'purchase:{tx.tx_ref}', reference_id=tx.tx_ref,
                    )
                    tx.status = 'completed'
                    tx.flutterwave_id = flutterwave_id
                    tx.flutterwave_response = event_data
                    tx.save(update_fields=['status', 'flutterwave_id', 'flutterwave_response'])
            except ArtifactTransaction.DoesNotExist:
                pass

            # A marketplace order intent (`pi-` reference) settles from the
            # same signed event. Wallet top-ups use `bp-` refs, so the two
            # never collide. Exceptions are deliberately not swallowed: a
            # failed grant must roll back and let the provider retry the
            # webhook, rather than acknowledge a paid order that granted
            # nothing.
            from apps.marketplace.models import PaymentIntent
            from apps.marketplace.order_provisioning import provision_order

            with db_transaction.atomic():
                intent = PaymentIntent.objects.select_for_update().filter(
                    provider_reference=tx_ref, provider='flutterwave',
                ).exclude(status__in=('succeeded', 'failed', 'cancelled')).first()
                if intent is not None:
                    charged_amount = event_data.get('amount')
                    currency = event_data.get('currency')
                    amount_ok = True
                    try:
                        if charged_amount is not None:
                            amount_ok = (
                                abs(float(charged_amount) - float(intent.amount)) < 0.01
                                and (not currency or str(currency) == str(intent.currency))
                            )
                    except (TypeError, ValueError):
                        amount_ok = False
                    if not amount_ok:
                        logger.warning(
                            'Flutterwave order amount mismatch tx=%s charged=%s %s',
                            tx_ref, charged_amount, currency,
                        )
                        return Response({'status': 'mismatch'}, status=400)
                    intent.mark_succeeded(
                        provider_reference=tx_ref, raw_response=event_data,
                    )
                    order = intent.order
                    order.payment_status = 'paid'
                    order.payment_method = 'card'
                    order.payment_provider = 'flutterwave'
                    order.payment_reference = tx_ref
                    order.paid_at = order.paid_at or timezone.now()
                    order.save(update_fields=[
                        'payment_status', 'payment_method', 'payment_provider',
                        'payment_reference', 'paid_at', 'updated_at',
                    ])
                    provision_order(order)

        elif event_type == 'transfer.completed':
            flutterwave_id = str(event_data.get('id', ''))
            try:
                from .tasks import _complete_withdrawal
                with db_transaction.atomic():
                    tx = ArtifactTransaction.objects.select_for_update().get(
                        flutterwave_id=flutterwave_id, status='pending'
                    )
                    _complete_withdrawal(tx, event_data)
            except ArtifactTransaction.DoesNotExist:
                pass

        elif event_type in ('transfer.failed', 'transfer.cancelled', 'transfer.reversed'):
            flutterwave_id = str(event_data.get('id', ''))
            try:
                from .tasks import _refund_failed_withdrawal
                tx = ArtifactTransaction.objects.get(
                    flutterwave_id=flutterwave_id,
                    transaction_type='withdrawal',
                    status='pending',
                )
                tx.flutterwave_response = {
                    **(tx.flutterwave_response or {}),
                    'provider_event': event_data,
                }
                tx.save(update_fields=['flutterwave_response'])
                _refund_failed_withdrawal(tx, reason=event_type)
            except ArtifactTransaction.DoesNotExist:
                pass

        return Response({'status': 'ok'})


@method_decorator(csrf_exempt, name='dispatch')
class PaystackWebhookView(views.APIView):
    permission_classes = []

    def post(self, request):
        import hashlib
        import hmac as hmac_module

        secret = getattr(settings, 'PAYSTACK_WEBHOOK_SECRET', '')
        signature = request.headers.get('X-Paystack-Signature', '')
        if not secret:
            return Response(status=status.HTTP_503_SERVICE_UNAVAILABLE)
        body = request.body or b''
        digest = hmac_module.new(secret.encode('utf-8'), body, hashlib.sha512).hexdigest()
        if not hmac_module.compare_digest(digest, signature):
            return Response(status=status.HTTP_403_FORBIDDEN)

        try:
            payload = json.loads(body.decode('utf-8'))
        except Exception:
            payload = request.data if isinstance(request.data, dict) else {}
        event = payload.get('event')
        data = (payload.get('data') or {}) if isinstance(payload, dict) else {}
        if event != 'charge.success':
            return Response({'status': 'ignored'})

        reference = str(data.get('reference') or '')
        amount = money((data.get('amount') or 0) / 100)
        currency = str(data.get('currency') or 'USD').upper()
        tx = ArtifactTransaction.objects.filter(tx_ref=reference).first()
        if not tx or tx.status == 'completed':
            return Response({'status': 'ok'})
        if abs(money(tx.fiat_amount) - amount) > money('0.01') or currency != str(tx.fiat_currency).upper():
            return Response({'status': 'amount_mismatch'}, status=status.HTTP_400_BAD_REQUEST)
        with db_transaction.atomic():
            locked = ArtifactTransaction.objects.select_for_update().get(pk=tx.pk)
            if locked.status == 'completed':
                return Response({'status': 'ok'})
            locked.status = 'completed'
            locked.provider_ref = str(data.get('id') or reference)
            locked.flutterwave_response = {**(locked.flutterwave_response or {}), 'paystack_webhook': data}
            locked.save(update_fields=['status', 'provider_ref', 'flutterwave_response'])
            credit_artifacts(locked.user, locked.artifact_type, locked.quantity, idempotency_key=f'purchase:{locked.tx_ref}', reference_id=locked.tx_ref)
        return Response({'status': 'ok'})


@method_decorator(csrf_exempt, name='dispatch')
class StripeWebhookView(views.APIView):
    permission_classes = []

    def post(self, request):
        import hashlib
        import hmac as hmac_module
        import time

        secret = getattr(settings, 'STRIPE_WEBHOOK_SECRET', '')
        sig_header = request.headers.get('Stripe-Signature', '')
        if not secret:
            return Response(status=status.HTTP_503_SERVICE_UNAVAILABLE)
        # Minimal Stripe v1 signature verification (no stripe package required).
        parts = {}
        for item in sig_header.split(','):
            if '=' in item:
                k, v = item.split('=', 1)
                parts.setdefault(k.strip(), []).append(v.strip())
        timestamp = (parts.get('t') or [''])[0]
        signatures = parts.get('v1') or []
        signed_payload = f'{timestamp}.'.encode('utf-8') + (request.body or b'')
        expected = hmac_module.new(secret.encode('utf-8'), signed_payload, hashlib.sha256).hexdigest()
        if not timestamp or not any(hmac_module.compare_digest(expected, s) for s in signatures):
            return Response(status=status.HTTP_403_FORBIDDEN)
        try:
            if abs(int(time.time()) - int(timestamp)) > 300:
                return Response(status=status.HTTP_400_BAD_REQUEST)
        except Exception:
            return Response(status=status.HTTP_400_BAD_REQUEST)

        try:
            payload = json.loads((request.body or b'').decode('utf-8'))
        except Exception:
            payload = request.data if isinstance(request.data, dict) else {}
        event = payload.get('type')
        obj = ((payload.get('data') or {}).get('object') or {}) if isinstance(payload, dict) else {}
        if event not in ('payment_intent.succeeded', 'checkout.session.completed'):
            return Response({'status': 'ignored'})
        reference = str(obj.get('metadata', {}).get('tx_ref') or obj.get('client_reference_id') or '')
        tx = ArtifactTransaction.objects.filter(tx_ref=reference).first() if reference else None
        if not tx or tx.status == 'completed':
            return Response({'status': 'ok'})
        amount = money((obj.get('amount_received') or obj.get('amount_total') or obj.get('amount') or 0) / 100)
        currency = str(obj.get('currency') or tx.fiat_currency).upper()
        if abs(money(tx.fiat_amount) - amount) > money('0.01') or currency != str(tx.fiat_currency).upper():
            return Response({'status': 'amount_mismatch'}, status=status.HTTP_400_BAD_REQUEST)
        with db_transaction.atomic():
            locked = ArtifactTransaction.objects.select_for_update().get(pk=tx.pk)
            if locked.status == 'completed':
                return Response({'status': 'ok'})
            locked.status = 'completed'
            locked.provider_ref = str(obj.get('id') or reference)
            locked.flutterwave_response = {**(locked.flutterwave_response or {}), 'stripe_webhook': obj}
            locked.save(update_fields=['status', 'provider_ref', 'flutterwave_response'])
            credit_artifacts(locked.user, locked.artifact_type, locked.quantity, idempotency_key=f'purchase:{locked.tx_ref}', reference_id=locked.tx_ref)
        return Response({'status': 'ok'})


@method_decorator(csrf_exempt, name='dispatch')
class IntaSendWebhookView(views.APIView):
    """IntaSend payment webhook → settles a pending purchase / withdrawal.

    IntaSend webhooks are unsigned — there is no HMAC. The only proof of
    origin is the plain-text ``challenge`` echoed in the body, which must
    equal INTASEND_WEBHOOK_SECRET, and the transaction amount is always
    re-verified against the pending ledger entry before any artifacts are
    credited.
    """
    permission_classes = []

    def post(self, request):

        try:
            event = json.loads(request.body)
        except (json.JSONDecodeError, AttributeError):
            event = request.data
        if not isinstance(event, dict):
            return Response({'status': 'invalid'}, status=status.HTTP_400_BAD_REQUEST)

        secret = getattr(settings, 'INTASEND_WEBHOOK_SECRET', '')
        if not secret:
            # With nothing to compare against, accepting the body would let
            # anyone credit artifacts. Refuse loudly instead: the dashboard
            # records the delivery as failed, which surfaces the misconfig.
            logger.error('IntaSend webhook rejected: INTASEND_WEBHOOK_SECRET is not set')
            return Response(
                {'status': 'misconfigured', 'detail': 'INTASEND_WEBHOOK_SECRET is not set.'},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )
        if not IntaSendClient().validate_challenge(event):
            logger.warning('IntaSend webhook rejected: challenge mismatch')
            return Response({'status': 'unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)

        # The invoice resource is the top level of the body (plus `topic` and
        # `challenge`); a nested `data` copy is accepted too.
        nested = event.get('data')
        event_data = nested if isinstance(nested, dict) and (
            'invoice_id' in nested or 'state' in nested or 'tracking_id' in nested
        ) else event

        raw_invoice = event_data.get('invoice')
        invoice = str(
            event_data.get('invoice_id')
            or (raw_invoice.get('invoice_id') if isinstance(raw_invoice, dict) else '')
            or (raw_invoice if isinstance(raw_invoice, str) else '')
            or event_data.get('reference')
            or ''
        )
        api_ref = str(event_data.get('api_ref') or event_data.get('batch_reference') or '')
        tracking_id = str(event_data.get('tracking_id') or '')
        checkout_id = str(event_data.get('checkout_id') or event_data.get('file_id') or '')

        # A Send Money (payout) delivery reports batch and per-transaction
        # status codes instead of an invoice `state`, and its amounts are KES
        # while the ledger row holds USD — so the outcome comes from the codes
        # and the amount check below is skipped (the challenge plus the
        # reference match are what authorise the settlement).
        payout_event = bool(tracking_id) or isinstance(event_data.get('transactions'), list)
        payout_state = payout_outcome(event_data) if payout_event else None

        tx_status = str(event_data.get('state') or event_data.get('status') or '').lower()
        if payout_state == 'complete':
            tx_status = 'complete'
        elif payout_state == 'failed':
            tx_status = 'failed'
        # Webhook amounts are strings ("100.00"); REST returns numbers.
        charged_amount = None if payout_event else event_data.get('value', event_data.get('amount'))

        # Match on whichever reference the delivery carries: the invoice id
        # (set after payment), the api_ref we sent (= tx_ref), the payout
        # batch's tracking id, or the checkout id stored at initialization.
        # Events can also arrive before the confirm button resolves an invoice.
        keys = [k for k in (invoice, api_ref, tracking_id, checkout_id) if k]

        def pending_tx():
            if not keys:
                return None
            return (
                ArtifactTransaction.objects.select_for_update()
                .filter(status='pending')
                .filter(Q(provider_ref__in=keys) | Q(tx_ref__in=keys))
                .order_by('-created_at')
                .first()
            )

        if tx_status in ('complete', 'completed', 'success', 'successful', 'paid'):
            try:
                with db_transaction.atomic():
                    # Cash wallet top-ups share the invoice webhook. Match them
                    # first; a hit settles the cash ledger and ends processing.
                    try:
                        topup_handled = cash_ledger.settle_topup_by_keys(
                            keys,
                            charged_amount=charged_amount,
                            currency=str(event_data.get('currency') or '').upper(),
                            event_data=event_data,
                        )
                    except cash_ledger.CashError:
                        return Response({'status': 'mismatch'}, status=status.HTTP_400_BAD_REQUEST)
                    if topup_handled:
                        return Response({'status': 'ok'})

                    tx = pending_tx()
                    if tx is None:
                        # Already settled, or never ours: ack without touching
                        # the ledger (IntaSend does not retry, and a 200 keeps
                        # the delivery out of the failed list).
                        return Response({'status': 'ignored'})
                    currency = str(event_data.get('currency') or tx.fiat_currency).upper()
                    amount_ok = True
                    try:
                        if charged_amount is not None and tx.fiat_amount is not None:
                            amount_ok = abs(float(charged_amount) - float(tx.fiat_amount)) < 0.01 and (
                                not tx.fiat_currency or currency == str(tx.fiat_currency).upper()
                            )
                    except (TypeError, ValueError):
                        amount_ok = False
                    if not amount_ok:
                        logger.warning(
                            'IntaSend webhook amount mismatch invoice=%s charged=%s %s',
                            invoice, charged_amount, currency,
                        )
                        return Response({'status': 'mismatch'}, status=status.HTTP_400_BAD_REQUEST)
                    if tx.transaction_type == 'withdrawal':
                        from .tasks import _complete_withdrawal
                        _complete_withdrawal(tx, event_data)
                    else:
                        credit_artifacts(
                            tx.user, tx.artifact_type, tx.quantity,
                            idempotency_key=f'purchase:{tx.tx_ref}', reference_id=tx.tx_ref,
                        )
                        tx.status = 'completed'
                        if invoice:
                            tx.provider_ref = invoice
                        tx.provider_response = {**(tx.provider_response or {}), 'intasend_webhook': event_data}
                        tx.save(update_fields=['status', 'provider_ref', 'provider_response'])
            except Exception:
                # Settlement failed after the challenge passed — surface it in
                # the webhook log instead of acking a delivery we did not apply.
                logger.exception('IntaSend webhook settlement failed invoice=%s', invoice)
                return Response({'status': 'error'}, status=status.HTTP_500_INTERNAL_SERVER_ERROR)

        elif tx_status in ('failed', 'cancelled', 'canceled', 'reversed', 'expired'):
            try:
                with db_transaction.atomic():
                    tx = (
                        ArtifactTransaction.objects.select_for_update()
                        .filter(transaction_type='withdrawal', status='pending')
                        .filter(Q(provider_ref__in=keys) | Q(tx_ref__in=keys))
                        .first()
                    )
                    if tx is None:
                        return Response({'status': 'ignored'})
                    tx.provider_response = {**(tx.provider_response or {}), 'intasend_webhook': event_data}
                    tx.save(update_fields=['provider_response'])
                    from .tasks import _refund_failed_withdrawal
                    _refund_failed_withdrawal(tx, reason=tx_status)
            except Exception:
                logger.exception('IntaSend webhook withdrawal refund failed invoice=%s', invoice)

        return Response({'status': 'ok'})


@method_decorator(csrf_exempt, name='dispatch')
class MpesaCallbackView(views.APIView):
    """Daraja STK Push callback. Unsigned — trusted only via the
    CheckoutRequestID match + amount check in mpesa_settlement."""

    permission_classes = []

    def post(self, request):
        try:
            payload = json.loads(request.body)
        except (json.JSONDecodeError, AttributeError):
            payload = request.data if isinstance(request.data, dict) else {}

        body = payload.get('Body') if isinstance(payload, dict) else None
        callback = body.get('stkCallback') if isinstance(body, dict) else None
        if not isinstance(callback, dict):
            logger.warning('Daraja callback malformed: %s', str(payload)[:200])
            return Response({'ResultCode': 1, 'ResultDesc': 'Accepted'}, status=status.HTTP_200_OK)

        checkout_id = str(callback.get('CheckoutRequestID') or '')
        result_code = callback.get('ResultCode')
        result_desc = str(callback.get('ResultDesc') or '')
        metadata = {}
        items = (callback.get('CallbackMetadata') or {}).get('Item') or []
        for item in items:
            if isinstance(item, dict) and item.get('Name'):
                metadata[str(item['Name'])] = item.get('Value')

        from .daraja import RESULT_MESSAGES
        from .mpesa_settlement import settle_checkout

        try:
            code = int(result_code)
        except (TypeError, ValueError):
            code = 1
        success = code == 0
        amount = metadata.get('Amount')
        try:
            amount_kes = float(amount) if amount is not None else None
        except (TypeError, ValueError):
            amount_kes = None
        desc = result_desc or RESULT_MESSAGES.get(code, 'M-Pesa payment failed.')
        outcome = settle_checkout(checkout_id, amount_kes, payload, success=success, result_desc=desc)
        logger.info('Daraja callback checkout=%s code=%s outcome=%s', checkout_id, code, outcome)
        return Response({'ResultCode': 0, 'ResultDesc': 'Accepted'}, status=status.HTTP_200_OK)


class TipUserView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        if guardian_blocks_spends(request.user.profile):
            return Response({
                'success': False, 'data': None,
                'message': 'Your parental co-owner has disabled spending.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        serializer = TipSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        target = get_object_or_404(Profile, username=data['username'])
        if target == request.user.profile:
            return Response({
                'success': False, 'data': None,
                'message': 'You cannot tip yourself.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        artifact_type = data['artifact_type']
        quantity = data['quantity']
        source = data.get('source', 'regular')

        cut = platform_cut('tip', artifact_type, quantity)
        creator_qty = quantity - cut
        result = transfer_artifacts(
            request.user.profile, target, artifact_type, quantity,
            source=source, operation='tip',
            idempotency_key=request.headers.get('Idempotency-Key', ''),
            reference_id=f'tip:{request.user.profile.pk}:{target.pk}:{artifact_type}:{quantity}',
            platform_fee=cut,
        )
        if result is None:
            return Response({
                'success': False, 'data': None,
                'message': f'Insufficient {ARTIFACT_LABELS[artifact_type]} tokens.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        entry, created = result
        if not created:
            return Response({
                'success': True, 'data': {'journal_entry_id': str(entry.id)},
                'message': 'Already processed.', 'errors': None, 'pagination': None,
            })

        ArtifactTransaction.objects.create(
            user=request.user.profile,
            transaction_type='tip_sent',
            artifact_type=artifact_type,
            quantity=quantity,
            direction='debit',
            counterparty=target,
            status='completed',
            description=f'Tipped {ARTIFACT_LABELS[artifact_type]} to @{target.username} from {source} wallet', journal_entry=entry,
        )

        ArtifactTransaction.objects.create(
            user=target,
            transaction_type='tip_received',
            artifact_type=artifact_type,
            quantity=creator_qty,
            direction='credit',
            counterparty=request.user.profile,
            status='completed',
            clearance_at=timezone.now() + timedelta(days=7),
            description=f'Tip from @{request.user.profile.username}', journal_entry=entry,
        )

        ArtifactTransaction.objects.create(
            user=target,
            transaction_type='platform_cut',
            artifact_type=artifact_type,
            quantity=cut,
            direction='debit',
            status='completed',
            description=f'Platform fee ({int(PLATFORM_CUTS["tip"] * 100)}%)', journal_entry=entry,
        )

        return Response({
            'success': True,
            'data': None,
            'message': f'Tipped {quantity} {ARTIFACT_LABELS[artifact_type]}(s) to @{target.username}!',
            'errors': None,
            'pagination': None,
        })


class GiftArtifactsView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        if guardian_blocks_spends(request.user.profile):
            return Response({
                'success': False, 'data': None,
                'message': 'Your parental co-owner has disabled spending.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        serializer = GiftArtifactsSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        target = get_object_or_404(Profile, username=data['username'])
        if target == request.user.profile:
            return Response({
                'success': False, 'data': None,
                'message': 'You cannot gift artifacts to yourself.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        artifact_type = data['artifact_type']
        quantity = data['quantity']
        source = data.get('source', 'regular')

        result = transfer_artifacts(
            request.user.profile, target, artifact_type, quantity,
            source=source, operation='gift',
            idempotency_key=request.headers.get('Idempotency-Key', ''),
            reference_id=f'gift:{request.user.profile.pk}:{target.pk}:{artifact_type}:{quantity}',
        )
        if result is None:
            return Response({
                'success': False, 'data': None,
                'message': f'Insufficient {ARTIFACT_LABELS[artifact_type]} tokens.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        entry, created = result
        if not created:
            return Response({
                'success': True, 'data': {'journal_entry_id': str(entry.id)},
                'message': 'Already processed.', 'errors': None, 'pagination': None,
            })

        ArtifactTransaction.objects.create(
            user=request.user.profile,
            transaction_type='gift_sent',
            artifact_type=artifact_type,
            quantity=quantity,
            direction='debit',
            counterparty=target,
            status='completed',
            description=f'Gifted {quantity} {ARTIFACT_LABELS[artifact_type]}(s) to @{target.username} from {source} wallet', journal_entry=entry,
        )

        ArtifactTransaction.objects.create(
            user=target,
            transaction_type='gift_received',
            artifact_type=artifact_type,
            quantity=quantity,
            direction='credit',
            counterparty=request.user.profile,
            status='completed',
            description=f'Gift from @{request.user.profile.username}', journal_entry=entry,
        )

        return Response({
            'success': True,
            'data': None,
            'message': f'Gifted {quantity} {ARTIFACT_LABELS[artifact_type]}(s) to @{target.username}!',
            'errors': None,
            'pagination': None,
        })


def _mpesa_account(raw: str) -> str:
    """Kenyan MSISDN in the digits-only form IntaSend's MPESA-B2C wants.

    Accepts ``+254712345678``, ``0712345678`` and ``712345678``; anything
    that cannot be canonicalised comes back empty so the caller can refuse
    it rather than open a payout batch against a malformed account.
    """
    digits = ''.join(ch for ch in str(raw or '') if ch.isdigit())
    if digits.startswith('00254'):
        digits = digits[5:]
    if digits.startswith('254') and len(digits) == 12:
        return digits
    if digits.startswith('0') and len(digits) == 10:
        return '254' + digits[1:]
    if len(digits) == 9 and digits[0] in '17':
        return '254' + digits
    return ''


def _start_intasend_payout(tx, *, source: str, usd_value, destination: str):
    """Disburse a reserved withdrawal over IntaSend's Send Money rail.

    Returns ``None`` once the batch is open (the caller answers 201), or a
    ``Response`` after handing the reserved artifacts back — every failure
    path releases the escrow, or the user's tokens stay locked with nothing
    on the way to them.
    """
    from .tasks import _refund_failed_withdrawal, process_withdrawal

    account = _mpesa_account(destination)
    if not account:
        _refund_failed_withdrawal(tx, reason='invalid M-Pesa number')
        return Response({
            'success': False, 'data': None,
            'message': 'Enter a valid M-Pesa phone number (e.g. 0712345678).',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_400_BAD_REQUEST)

    # MPESA-B2C pays out of a KES wallet, while the ledger stores the
    # canonical USD value — convert here instead of trusting the display
    # currency the user happens to be seeing.
    amount_kes = kes_from_usd(usd_value)
    if amount_kes < 10:
        # The rail's floor: refusing here beats opening a batch the provider
        # would reject after the wallet has already been debited.
        _refund_failed_withdrawal(tx, reason='below M-Pesa minimum')
        return Response({
            'success': False, 'data': None,
            'message': f'The minimum M-Pesa payout is KES 10 (this withdrawal is KES {amount_kes}).',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_400_BAD_REQUEST)

    client = IntaSendClient()
    if not client.is_configured():
        _refund_failed_withdrawal(tx, reason='intasend not configured')
        return Response({
            'success': False, 'data': None,
            'message': 'IntaSend payouts are not configured on this deployment.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_503_SERVICE_UNAVAILABLE)

    result = client.initiate_payout(
        amount=amount_kes,
        account=account,
        currency='KES',
        provider='MPESA-B2C',
        narrative=f'BuddyUp Fit withdrawal {tx.tx_ref}',
        idempotency_key=f'wd:{tx.tx_ref}',
        batch_reference=tx.tx_ref,
        callback_url=getattr(settings, 'INTASEND_CALLBACK_URL', '') or '',
    )
    batch = result.data if isinstance(result.data, dict) else {}
    tracking = str(batch.get('tracking_id') or '')
    if not result.success or not tracking:
        _refund_failed_withdrawal(tx, reason='intasend initiate failed')
        return Response({
            'success': False, 'data': None,
            'message': result.message or 'IntaSend could not start the payout. Funds returned to your balance.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_402_PAYMENT_REQUIRED)

    tx.provider_ref = tracking
    tx.flutterwave_id = tracking
    tx.flutterwave_response = {
        **(tx.flutterwave_response or {}),
        'wallet_source': source,
        'usd_value': float(usd_value),
        'destination': destination,
        'intasend': {
            'tracking_id': tracking,
            'file_id': str(batch.get('file_id') or ''),
            'nonce': str(batch.get('nonce') or ''),
            'status_code': str(batch.get('status_code') or ''),
            'amount': amount_kes,
            'currency': 'KES',
        },
    }
    tx.description = 'M-Pesa payout submitted via IntaSend; pending settlement.'
    tx.save(update_fields=['provider_ref', 'flutterwave_id', 'flutterwave_response', 'description'])
    # Belt and braces beside the webhook: this task polls the batch and
    # settles (or refunds) from the provider's own status codes.
    process_withdrawal.delay(str(tx.id))
    return None


class WithdrawView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        serializer = WithdrawSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        profile = request.user.profile

        # Every verified standing counts, not a hand-picked subset: a verified
        # coach or therapist used to be refused while a shop was allowed.
        kyc_statuses = {
            'id', 'trainer', 'coach', 'practitioner', 'therapist', 'distributor',
            'shop', 'gym', 'gym_owner', 'shop_owner', 'delivery_partner',
        }
        if profile.verification_status not in kyc_statuses:
            return Response({
                'success': False, 'data': None,
                'message': 'ID verification is required before withdrawing.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        review = _build_withdraw_review(request, data)
        if isinstance(review, Response):
            return review

        if not data.get('confirmed'):
            return Response({
                'success': True,
                'data': {
                    'preview': True,
                    **review,
                    'confirm_required': True,
                    'steps': ['Choose destination', 'Review details', 'Confirm withdrawal', 'Track settlement'],
                },
                'message': 'Review your withdrawal before confirming.',
                'errors': None, 'pagination': None,
            })

        artifact_type = data['artifact_type']
        quantity = data['quantity']
        fiat_value = round(ARTIFACT_VALUES[artifact_type] * quantity, 2)
        source = data.get('source', 'regular')
        method = normalize_method(data['method'])

        # Resolve display/charge currency from the user's consented location.
        local_currency, _country = local_currency_for_profile(profile)
        from .currency import conversion_rate_for
        local_rate = conversion_rate_for(local_currency)

        tx_ref = f'bw-{uuid.uuid4().hex[:12]}'
        tx = reserve_withdrawal(
            profile,
            source=source,
            artifact_type=artifact_type,
            quantity=quantity,
            fiat_amount=round(fiat_value * local_rate, 2),
            fiat_currency=local_currency,
            phone_number=data.get('phone_number', ''),
            bank_account=data.get('bank_account', '') or data.get('paypal_email', ''),
            tx_ref=tx_ref,
            idempotency_key=request.headers.get('Idempotency-Key') or data.get('idempotency_key') or tx_ref,
            method=method,
        )
        if tx is None:
            wallet_label = 'creator wallet' if source == 'creator' else 'wallet'
            return Response({
                'success': False, 'data': None,
                'message': f'Insufficient {ARTIFACT_LABELS[artifact_type]} tokens in {wallet_label}.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        tx.flutterwave_response = {
            **(tx.flutterwave_response or {}),
            'usd_value': fiat_value,
        }
        tx.save(update_fields=['flutterwave_response'])

        # The user opted to remember this payout destination for next time.
        # Done after a successful reservation so invalid details never persist.
        try:
            _maybe_save_method(profile, data)
        except Exception:  # noqa: BLE001 - saving must not fail the withdrawal
            logger.exception('Could not save payout method for profile %s', profile.pk)

        if method in ('mpesa', 'paypal'):
            # M-Pesa / PayPal payout rails require provider disbursement credentials.
            # We reserve funds, record a pending withdrawal, and complete only after
            # provider/manual settlement confirmation (no fake instant completion).
            destination = data.get('phone_number', '') if method == 'mpesa' else data.get('paypal_email', '')
            provider = pick_provider(method=method, provider=data.get('provider'), rail='payout')
            tx.payment_provider = provider
            tx.flutterwave_response = {
                **(tx.flutterwave_response or {}),
                'wallet_source': source,
                'usd_value': fiat_value,
                'destination': destination,
                'manual_settlement_required': True,
            }
            tx.save(update_fields=['payment_provider', 'flutterwave_response'])

            if provider == 'intasend':
                # IntaSend's Send Money rail pays M-Pesa only — its batch
                # payload has nowhere to put a PayPal address, so the other
                # methods fall through to manual settlement below.
                if method != 'mpesa':
                    from .tasks import _refund_failed_withdrawal
                    _refund_failed_withdrawal(tx, reason='intasend pays M-Pesa only')
                    return Response({
                        'success': False, 'data': None,
                        'message': 'IntaSend payouts are M-Pesa only. Pick another provider for this method.',
                        'errors': None, 'pagination': None,
                    }, status=status.HTTP_400_BAD_REQUEST)
                started = _start_intasend_payout(
                    tx, source=source, usd_value=fiat_value, destination=destination,
                )
                if isinstance(started, Response):
                    return started
                return Response({
                    'success': True,
                    'data': {
                        **ArtifactTransactionSerializer(tx).data,
                        'status': 'pending',
                        'requires_provider_settlement': True,
                    },
                    'message': 'M-Pesa payout submitted via IntaSend. Funds are reserved and are released once IntaSend confirms the transfer.',
                    'errors': None,
                    'pagination': None,
                }, status=status.HTTP_201_CREATED)

            tx.description = (
                f'{method.upper()} withdrawal submitted; pending provider settlement confirmation.'
            )
            tx.save(update_fields=['description'])
            return Response({
                'success': True,
                'data': {
                    **ArtifactTransactionSerializer(tx).data,
                    'status': 'pending',
                    'requires_provider_settlement': True,
                },
                'message': f'{ "M-Pesa" if method == "mpesa" else "PayPal" } withdrawal submitted. Funds are reserved and will be released after settlement confirmation.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_201_CREATED)

        if method == 'bank_transfer':
            bank_account = data.get('bank_account', '')
            bank_code = data.get('bank_code', '')
            account_name = data.get('account_name', '')

            fw = FlutterwaveClient()
            recipient_resp = fw.create_transfer_recipient(
                bank_code=bank_code,
                account_number=bank_account,
                name=account_name or 'BuddyUp Fit User',
            )

            if recipient_resp.success and recipient_resp.data:
                recipient_id = recipient_resp.data.get('id')
                transfer_resp = fw.initiate_transfer(recipient_id, float(tx.fiat_amount))
                tx.flutterwave_id = transfer_resp.flutterwave_ref or ''
                tx.flutterwave_response = {
                    'wallet_source': source,
                    'usd_value': fiat_value,
                    'initiation': transfer_resp.data,
                }

                if transfer_resp.success:
                    # Initiated is not settled: completion only comes from a
                    # signed provider webhook or reconciliation result.
                    tx.description = 'Bank withdrawal submitted; awaiting provider confirmation'
                    tx.save(update_fields=['description', 'flutterwave_id', 'flutterwave_response'])
                    from .tasks import process_withdrawal
                    process_withdrawal.delay(str(tx.id))
                    return Response({
                        'success': True,
                        'data': ArtifactTransactionSerializer(tx).data,
                        'message': f'Withdrawal submitted for {account_name}; settlement is pending provider confirmation.',
                        'errors': None, 'pagination': None,
                    }, status=status.HTTP_201_CREATED)
                else:
                    # Release the reservation through the one refund path that
                    # debits escrow. Calling credit_artifacts here left the
                    # escrow leg of the reservation stranded in the ledger.
                    from .tasks import _refund_failed_withdrawal
                    _refund_failed_withdrawal(tx, reason='transfer initiation failed')
                    return Response({
                        'success': False, 'data': None,
                        'message': transfer_resp.message or 'Transfer failed. Funds returned to balance.',
                        'errors': None, 'pagination': None,
                    }, status=status.HTTP_402_PAYMENT_REQUIRED)
            else:
                from .tasks import _refund_failed_withdrawal
                _refund_failed_withdrawal(tx, reason='recipient creation failed')
                return Response({
                    'success': False, 'data': None,
                    'message': recipient_resp.message or 'Could not create recipient.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)

        # Defensive fallback; serializer currently permits bank transfer only.
        return Response({
            'success': False, 'data': None,
            'message': 'No supported payout provider was selected.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_503_SERVICE_UNAVAILABLE)


class BundleListView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        bundles = [{
            'id': key,
            'artifact_type': v['artifact'],
            'artifact_label': ARTIFACT_LABELS[v['artifact']],
            'quantity': v['qty'],
            'price_usd': v['price'],
            'savings': round((ARTIFACT_VALUES[v['artifact']] * v['qty']) - v['price'], 2),
        } for key, v in BUNDLES.items()]

        return Response({
            'success': True,
            'data': bundles,
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })


class ExchangeRateView(views.APIView):
    permission_classes = [permissions.AllowAny]

    def get(self, request):
        from .currency import local_currency_for_profile, conversion_rate_for

        profile = getattr(request.user, 'profile', None)
        local_currency, country = ('KES', None)
        if profile is not None:
            local_currency, country = local_currency_for_profile(profile)
        conversion_rate = conversion_rate_for(local_currency)
        return Response({
            'success': True,
            'data': {
                'rates': ARTIFACT_VALUES,
                'base_currency': 'USD',
                'local_currency': local_currency,
                'local_country': country,
                'conversion_rate': conversion_rate,
                'labels': ARTIFACT_LABELS,
            },
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })


class PayoutRequestView(views.APIView):
    """Creator cash payout to a bank account.

    Safe by construction: reserves the creator's value, creates a Flutterwave
    bank-transfer recipient + transfer, and completes ONLY via a verified
    provider result (process_withdrawal → _complete_withdrawal double-entry),
    refunding through the one refund path on any failure. No fake instant
    completion. Gated by PAYOUTS_ENABLED (default off pending reconciliation).
    """

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        if not getattr(settings, 'PAYOUTS_ENABLED', False):
            return Response({
                'success': False, 'data': None,
                'message': 'Creator cash payouts are disabled while settlement reconciliation is finalized.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_503_SERVICE_UNAVAILABLE)

        profile = request.user.profile
        if profile.verification_status not in ('id', 'trainer', 'practitioner', 'shop', 'gym'):
            return Response({
                'success': False, 'data': None,
                'message': 'ID verification is required before requesting payouts.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        data = request.data
        method = normalize_method(data.get('method', 'bank_transfer'))
        if method != 'bank_transfer':
            return Response({
                'success': False, 'data': None,
                'message': 'Only bank-transfer payouts are supported for cash payouts.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        try:
            amount = round(float(data.get('amount')), 2)
        except (TypeError, ValueError):
            return Response({
                'success': False, 'data': None,
                'message': 'A valid amount is required.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if amount <= 0:
            return Response({
                'success': False, 'data': None,
                'message': 'Amount must be greater than zero.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        artifact_type = data.get('artifact_type', 'session')
        if artifact_type not in ARTIFACT_VALUES:
            return Response({
                'success': False, 'data': None,
                'message': f'Unknown artifact_type {artifact_type!r}.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        unit = float(ARTIFACT_VALUES[artifact_type])
        quantity = int(round(amount / unit)) if unit else 0
        if quantity <= 0:
            return Response({
                'success': False, 'data': None,
                'message': 'Amount is below the minimum for the selected artifact.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        source = data.get('source', 'creator')
        if source not in ('creator', 'regular'):
            source = 'creator'

        bank_account = data.get('bank_account', '')
        bank_code = data.get('bank_code', '')
        account_name = data.get('account_name', '') or 'BuddyUp Fit User'
        if not bank_account or not bank_code:
            return Response({
                'success': False, 'data': None,
                'message': 'bank_account and bank_code are required.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        # Reserve value (double-entry escrow) exactly like a withdrawal.
        tx_ref = f'payout-{uuid.uuid4().hex[:12]}'
        tx = reserve_withdrawal(
            profile,
            source=source,
            artifact_type=artifact_type,
            quantity=quantity,
            fiat_amount=amount,
            fiat_currency='USD',
            method='bank_transfer',
            bank_account=bank_account,
            tx_ref=tx_ref,
        )
        if tx is None:
            wallet_label = 'creator wallet' if source == 'creator' else 'wallet'
            return Response({
                'success': False, 'data': None,
                'message': f'Insufficient {ARTIFACT_LABELS[artifact_type]} tokens in {wallet_label}.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        # Mark as a payout (reserve_withdrawal creates a 'withdrawal' row).
        tx.transaction_type = 'payout'
        tx.description = 'Cash payout to bank; awaiting provider confirmation'
        tx.save(update_fields=['transaction_type', 'description'])

        fw = FlutterwaveClient()
        recipient_resp = fw.create_transfer_recipient(
            bank_code=bank_code, account_number=bank_account, name=account_name,
        )
        if not (recipient_resp.success and recipient_resp.data):
            from .tasks import _refund_failed_withdrawal
            _refund_failed_withdrawal(tx, reason='payout recipient creation failed')
            return Response({
                'success': False, 'data': None,
                'message': recipient_resp.message or 'Could not create payout recipient.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        recipient_id = recipient_resp.data.get('id')
        transfer_resp = fw.initiate_transfer(recipient_id, float(tx.fiat_amount))
        tx.flutterwave_id = transfer_resp.flutterwave_ref or ''
        tx.flutterwave_response = {
            **(tx.flutterwave_response or {}),
            'usd_value': float(tx.fiat_amount),
            'initiation': transfer_resp.data,
            'payout': True,
        }
        if transfer_resp.success:
            tx.description = 'Cash payout submitted; awaiting provider confirmation'
            tx.save(update_fields=['description', 'flutterwave_id', 'flutterwave_response'])
            from .tasks import process_withdrawal
            process_withdrawal.delay(str(tx.id))
            return Response({
                'success': True,
                'data': ArtifactTransactionSerializer(tx).data,
                'message': 'Cash payout submitted; settlement is pending provider confirmation.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_201_CREATED)

        from .tasks import _refund_failed_withdrawal
        _refund_failed_withdrawal(tx, reason='payout transfer initiation failed')
        return Response({
            'success': False, 'data': None,
            'message': transfer_resp.message or 'Payout transfer failed. Funds returned to balance.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_402_PAYMENT_REQUIRED)


class PayoutHistoryView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        qs = ArtifactTransaction.objects.filter(
            user=request.user.profile,
            transaction_type__in=['withdrawal', 'payout'],
        ).order_by('-created_at')

        paginator = CursorPagination()
        count = qs.count()
        page = paginator.paginate_queryset(qs, request)
        serializer = ArtifactTransactionSerializer(page, many=True)

        return Response({
            'success': True,
            'data': serializer.data,
            'message': 'OK',
            'pagination': {
                'count': count,
                'next': paginator.get_next_link(),
                'previous': paginator.get_previous_link(),
            },
        })


# ──────────────────────────────────────────────────────────────────────────
# Cash wallet: fiat top-ups, saved payout methods, automations, P2P cash send
# ──────────────────────────────────────────────────────────────────────────

def _wallet_ok(data=None, message='OK', status_code=status.HTTP_200_OK):
    return Response({
        'success': True, 'data': data, 'message': message,
        'errors': None, 'pagination': None,
    }, status=status_code)


def _wallet_fail(message, status_code=status.HTTP_400_BAD_REQUEST, errors=None):
    return Response({
        'success': False, 'data': None, 'message': message,
        'errors': errors, 'pagination': None,
    }, status=status_code)


class WalletTopUpListCreateView(views.APIView):
    """List top-ups or start a new fiat top-up (deposit to the cash wallet).

    A top-up credits the user's cash balance *without* converting it into
    artifacts. The provider is chosen server-side (IntaSend primary); the
    client never sees a provider picker.
    """

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        topups = WalletTopUp.objects.filter(profile=request.user.profile).order_by('-created_at')[:50]
        return _wallet_ok(WalletTopUpSerializer(topups, many=True).data)

    def post(self, request):
        serializer = WalletTopUpCreateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        profile = request.user.profile

        try:
            topup = cash_ledger.create_topup(profile, data['amount'], description=data.get('description', ''))
        except cash_ledger.CashError as exc:
            return _wallet_fail(exc.message, exc.status_code)

        method = normalize_method(data.get('payment_method') or 'card')
        provider = pick_provider(method=method, provider='auto', rail='collection')

        if provider != 'intasend':
            # Cash top-ups currently settle through the IntaSend hosted
            # checkout (card + M-Pesa). Other rails keep serving artifact
            # purchases; fail closed here rather than leave an unsettleable
            # pending order.
            cash_ledger.fail_topup(topup, reason=f'unsupported provider {provider}')
            return _wallet_fail(
                'Wallet top-up is available via Card or M-Pesa checkout. Please try again.',
                status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        client = IntaSendClient()
        if not client.is_configured():
            cash_ledger.fail_topup(topup, reason='intasend not configured')
            return _wallet_fail(
                'Top-up payments are temporarily unavailable.',
                status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        amount_usd = float(topup.amount)
        if method == 'mpesa':
            charge_amount = float(kes_from_usd(topup.amount))
            charge_currency = 'KES'
        else:
            charge_amount = amount_usd
            charge_currency = 'USD'

        frontend = (getattr(settings, 'PUBLIC_FRONTEND_URL', '') or '').rstrip('/')
        name = (getattr(profile, 'display_name', '') or profile.username or '').split()
        checkout = client.initiate_checkout(
            amount=charge_amount,
            currency=charge_currency,
            email=request.user.email,
            first_name=name[0] if name else 'BuddyUp',
            last_name=' '.join(name[1:]) if len(name) > 1 else '',
            phone_number=data.get('mpesa_phone', ''),
            country='KE',
            redirect_url=f'{frontend}/wallet?topup=1' if frontend else '',
            api_ref=topup.tx_ref,
            metadata={'tx_ref': topup.tx_ref, 'purpose': 'wallet_topup'},
        )
        checkout_data = checkout.data if isinstance(checkout.data, dict) else {}
        if not (checkout.success and checkout_data.get('url')):
            cash_ledger.fail_topup(topup, reason='checkout initialisation failed')
            return _wallet_fail(
                checkout.message or 'Could not start the top-up checkout.',
                status.HTTP_402_PAYMENT_REQUIRED,
            )

        topup.provider = 'intasend'
        topup.provider_ref = str(checkout_data.get('id') or '')
        topup.provider_response = {
            'intasend': checkout_data,
            'charge_currency': charge_currency,
            'charge_amount': charge_amount,
            'method': method,
        }
        topup.save(update_fields=['provider', 'provider_ref', 'provider_response', 'updated_at'])

        return _wallet_ok({
            **WalletTopUpSerializer(topup).data,
            'checkout_url': checkout_data.get('url'),
            'checkout_id': checkout_data.get('id'),
            'payment_method': method,
        }, 'Top-up checkout created. Complete payment to credit your wallet.',
            status.HTTP_201_CREATED)


class WalletTopUpConfirmView(views.APIView):
    """Verify a top-up with the provider and credit the cash wallet."""

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        tx_ref = str(request.data.get('tx_ref') or '').strip()
        if not tx_ref:
            return _wallet_fail('tx_ref is required.')
        topup = get_object_or_404(WalletTopUp, tx_ref=tx_ref, profile=request.user.profile)

        if topup.status == 'completed':
            return _wallet_ok({
                'topup': WalletTopUpSerializer(topup).data,
                'cash_balance': float(cash_ledger.cash_balance(request.user.profile)),
                'payment_state': 'completed',
            }, 'Top-up already confirmed.')

        provider = (topup.provider or 'intasend').lower()
        if provider != 'intasend':
            return _wallet_fail('Unsupported top-up provider.')

        reference = _intasend_reference(topup, topup.provider_ref or topup.tx_ref)
        verification = verify_payment(provider='intasend', reference=reference)
        if verification.transport_error:
            return _wallet_fail(
                'Could not reach the payment provider. Your top-up is still pending; try again shortly.',
                status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        vdata = verification.data if isinstance(verification.data, dict) else {}
        invoice = vdata if 'state' in vdata else (vdata.get('invoice') or {})
        if not isinstance(invoice, dict):
            invoice = {}
        state = str(invoice.get('state') or '').upper()

        if verification.status == 'pending' or not state or state in PENDING_STATES:
            return _wallet_ok({
                'topup': WalletTopUpSerializer(topup).data,
                'cash_balance': float(cash_ledger.cash_balance(request.user.profile)),
                'payment_state': 'pending',
                'invoice_state': state or 'UNKNOWN',
            }, 'Waiting for payment. Complete the checkout, then confirm again.')

        if state not in PAID_STATES:
            cash_ledger.fail_topup(topup, reason=state or 'not paid')
            return _wallet_fail(
                str(invoice.get('failed_reason') or 'Payment did not complete.'),
                status.HTTP_402_PAYMENT_REQUIRED,
            )

        # Amount re-verification. M-Pesa top-ups are charged in KES while the
        # ledger is USD, so only enforce the numeric match for USD invoices.
        verified_currency = str(invoice.get('currency') or '').upper()
        if verified_currency == 'USD':
            try:
                if abs(float(invoice.get('value') or 0) - float(topup.amount)) > 0.01:
                    cash_ledger.fail_topup(topup, reason='amount mismatch')
                    return _wallet_fail('Amount mismatch. Top-up flagged.', status.HTTP_402_PAYMENT_REQUIRED)
            except (TypeError, ValueError):
                pass

        cash_ledger.settle_topup(
            topup,
            provider_ref=str(invoice.get('invoice_id') or reference),
            provider_data={'verification': invoice},
        )
        return _wallet_ok({
            'topup': WalletTopUpSerializer(topup).data,
            'cash_balance': float(cash_ledger.cash_balance(request.user.profile)),
            'payment_state': 'completed',
        }, 'Wallet topped up successfully.', status.HTTP_201_CREATED)


class SavedPaymentMethodListCreateView(views.APIView):
    """List (never exposing secrets) or save an external payout method."""

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        methods = SavedPaymentMethod.objects.filter(profile=request.user.profile).order_by('-created_at')
        return _wallet_ok(SavedPaymentMethodSerializer(methods, many=True).data)

    def post(self, request):
        serializer = SavedPaymentMethodCreateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        method = SavedPaymentMethod.objects.create(
            profile=request.user.profile,
            provider=data['provider'],
            # The encrypted field encrypts on write; store canonical JSON.
            payload=json.dumps(data['payload']),
            subscription_plan=data.get('subscription_plan', ''),
        )
        return _wallet_ok(
            SavedPaymentMethodSerializer(method).data,
            'Payment method saved securely.',
            status.HTTP_201_CREATED,
        )


class SavedPaymentMethodDetailView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request, pk):
        method = SavedPaymentMethod.objects.filter(pk=pk, profile=request.user.profile).first()
        if method is None:
            return _wallet_fail('Payment method not found.', status.HTTP_404_NOT_FOUND)
        # Automations referencing it cascade-delete with the method.
        method.delete()
        return _wallet_ok({'id': str(pk)}, 'Payment method removed.')


class WithdrawalAutomationListCreateView(views.APIView):
    """List or create automated-withdrawal rules for a saved payout method."""

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        autos = (
            WithdrawalAutomation.objects
            .filter(profile=request.user.profile)
            .select_related('saved_payment_method')
            .order_by('-created_at')
        )
        return _wallet_ok(WithdrawalAutomationSerializer(autos, many=True).data)

    def post(self, request):
        serializer = WithdrawalAutomationCreateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        saved = SavedPaymentMethod.objects.filter(
            pk=data['saved_payment_method_id'], profile=request.user.profile,
        ).first()
        if saved is None:
            return _wallet_fail('Saved payment method not found.', status.HTTP_404_NOT_FOUND)

        automation = WithdrawalAutomation.objects.create(
            profile=request.user.profile,
            saved_payment_method=saved,
            trigger=data['trigger'],
            minimum_allowed=data.get('minimum_allowed') or 0,
            interval_days=data.get('interval_days') or 7,
            source=data.get('source') or 'regular',
            artifact_type=data.get('artifact_type') or 'dumbbell',
            quantity=data.get('quantity') or 1,
        )
        return _wallet_ok(
            WithdrawalAutomationSerializer(automation).data,
            'Withdrawal automation created.',
            status.HTTP_201_CREATED,
        )


class WithdrawalAutomationDetailView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def _get(self, request, pk):
        return WithdrawalAutomation.objects.select_related('saved_payment_method').filter(
            pk=pk, profile=request.user.profile,
        ).first()

    def patch(self, request, pk):
        automation = self._get(request, pk)
        if automation is None:
            return _wallet_fail('Automation not found.', status.HTTP_404_NOT_FOUND)
        if 'is_active' in request.data:
            automation.is_active = bool(request.data.get('is_active'))
            automation.save(update_fields=['is_active', 'updated_at'])
        return _wallet_ok(WithdrawalAutomationSerializer(automation).data, 'Automation updated.')

    def delete(self, request, pk):
        automation = self._get(request, pk)
        if automation is None:
            return _wallet_fail('Automation not found.', status.HTTP_404_NOT_FOUND)
        automation.delete()
        return _wallet_ok({'id': str(pk)}, 'Automation removed.')


class WithdrawalAutomationRunView(views.APIView):
    """Manually trigger one automation now (owner action / testing)."""

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, pk):
        automation = WithdrawalAutomation.objects.select_related(
            'saved_payment_method', 'profile',
        ).filter(pk=pk, profile=request.user.profile).first()
        if automation is None:
            return _wallet_fail('Automation not found.', status.HTTP_404_NOT_FOUND)
        try:
            result = wd_automations.execute_automation(automation)
        except wd_automations.AutomationError as exc:
            return _wallet_fail(exc.message, exc.status_code)
        except Exception as exc:  # noqa: BLE001
            logger.exception('Manual automation run failed %s', pk)
            return _wallet_fail(str(exc) or 'Automation run failed.', status.HTTP_400_BAD_REQUEST)

        automation.last_run_at = timezone.now()
        automation.last_run_status = 'success' if result.get('ok') else 'failed'
        automation.last_run_message = (result.get('message') or '')[:255]
        if result.get('ok'):
            automation.run_count = (automation.run_count or 0) + 1
        automation.save(update_fields=[
            'last_run_at', 'last_run_status', 'last_run_message', 'run_count', 'updated_at',
        ])
        if result.get('ok'):
            return _wallet_ok(
                WithdrawalAutomationSerializer(automation).data,
                result['message'], status.HTTP_201_CREATED,
            )
        return _wallet_fail(
            result.get('message') or 'Withdrawal could not start.',
            status.HTTP_402_PAYMENT_REQUIRED,
        )


class CashSendView(views.APIView):
    """Send cash from the user's fiat wallet to another user."""

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        profile = request.user.profile
        username = str(request.data.get('username') or '').strip().lstrip('@')
        if not username:
            return _wallet_fail('Recipient username is required.')
        recipient = Profile.objects.filter(username__iexact=username).first()
        if recipient is None:
            return _wallet_fail('No user with that username.', status.HTTP_404_NOT_FOUND)

        try:
            amount = money(request.data.get('amount'))
        except Exception:  # noqa: BLE001
            return _wallet_fail('Enter a valid amount.')
        if amount <= 0:
            return _wallet_fail('Amount must be greater than zero.')

        if guardian_blocks_spends(request.user):
            return _wallet_fail(
                'Spending is disabled by your guardian.',
                status.HTTP_403_FORBIDDEN,
            )

        message = str(request.data.get('message') or '')[:200]
        idem_key = request.headers.get('Idempotency-Key') or str(request.data.get('idempotency_key') or '')
        try:
            result = cash_ledger.send_cash(
                sender=profile,
                recipient=recipient,
                amount=amount,
                message=message,
                idempotency_key=idem_key,
            )
        except cash_ledger.CashError as exc:
            return _wallet_fail(exc.message, exc.status_code)

        return _wallet_ok({
            'reference': result['reference'],
            'amount': float(result['amount']),
            'new_balance': float(result['new_balance']),
            'recipient': recipient.username,
        }, f"Sent ${float(result['amount']):.2f} to @{recipient.username}.",
            status.HTTP_201_CREATED)
