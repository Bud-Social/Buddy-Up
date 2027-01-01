from decimal import Decimal

from rest_framework import serializers
from .models import ArtifactTransaction, WalletTopUp, SavedPaymentMethod, WithdrawalAutomation


class ArtifactTransactionSerializer(serializers.ModelSerializer):
    counterparty_name = serializers.SerializerMethodField()

    class Meta:
        model = ArtifactTransaction
        fields = [
            'id', 'transaction_type', 'artifact_type', 'quantity',
            'direction', 'counterparty_id', 'counterparty_name',
            'reference_id', 'status', 'fiat_amount', 'fiat_currency',
            'description', 'clearance_at', 'created_at',
        ]

    def get_counterparty_name(self, obj):
        if obj.counterparty:
            return obj.counterparty.display_name
        return None


class TipSerializer(serializers.Serializer):
    username = serializers.CharField(max_length=30)
    artifact_type = serializers.ChoiceField(choices=['dumbbell', 'barbell', 'burpee', 'squat', 'sprint', 'pr', 'champion'])
    quantity = serializers.IntegerField(min_value=1, max_value=10000)
    message = serializers.CharField(max_length=200, required=False, allow_blank=True)
    source = serializers.ChoiceField(choices=['regular', 'creator'], default='regular')


class InitializePurchaseSerializer(serializers.Serializer):
    artifact_type = serializers.ChoiceField(choices=['dumbbell', 'barbell', 'burpee', 'squat', 'sprint', 'pr', 'champion'])
    quantity = serializers.IntegerField(min_value=1, max_value=100000)
    payment_method = serializers.ChoiceField(choices=['card', 'mpesa', 'bank_transfer', 'paypal'])
    provider = serializers.ChoiceField(
        choices=['auto', 'flutterwave', 'paystack', 'stripe', 'daraja', 'intasend'],
        required=False, default='auto',
    )
    bundle = serializers.CharField(required=False, allow_blank=True)
    mpesa_phone = serializers.CharField(required=False, allow_blank=True)
    card_details = serializers.DictField(required=False, allow_null=True)
    idempotency_key = serializers.CharField(max_length=120, required=False, allow_blank=True)
    confirmed = serializers.BooleanField(required=False, default=False)
    purpose = serializers.ChoiceField(
        choices=['deposit', 'purchase', 'subscription'],
        required=False, default='deposit',
    )
    subscription_plan = serializers.CharField(required=False, allow_blank=True, default='')


class PurchasePreviewSerializer(InitializePurchaseSerializer):
    pass


class ConfirmPurchaseSerializer(serializers.Serializer):
    tx_ref = serializers.CharField(max_length=100)
    # Optional: Daraja (M-Pesa) purchases confirm by tx_ref alone — the
    # callback settles them. Flutterwave/Paystack/Stripe purchases send provider ref.
    flutterwave_id = serializers.CharField(max_length=100, required=False, allow_blank=True, default='')
    provider = serializers.ChoiceField(
        choices=['auto', 'flutterwave', 'paystack', 'stripe', 'daraja', 'intasend'],
        required=False, default='auto',
    )
    provider_ref = serializers.CharField(max_length=200, required=False, allow_blank=True, default='')
    otp = serializers.CharField(required=False, allow_blank=True)


class BankResolveSerializer(serializers.Serializer):
    account_number = serializers.CharField(max_length=20)
    bank_code = serializers.CharField(max_length=10)


class WithdrawSerializer(serializers.Serializer):
    artifact_type = serializers.ChoiceField(choices=['dumbbell', 'barbell', 'burpee', 'squat', 'sprint', 'pr', 'champion'])
    quantity = serializers.IntegerField(min_value=1, max_value=100000)
    method = serializers.ChoiceField(choices=['bank_transfer', 'mpesa', 'paypal'])
    # `intasend` is a payout rail for M-Pesa only (Send Money / MPESA-B2C);
    # the view refuses it for the other methods rather than reserving funds
    # no task would ever disburse.
    provider = serializers.ChoiceField(
        choices=['auto', 'flutterwave', 'paystack', 'stripe', 'daraja', 'intasend'],
        required=False, default='auto',
    )
    phone_number = serializers.CharField(required=False, allow_blank=True)
    bank_account = serializers.CharField(required=False, allow_blank=True)
    bank_code = serializers.CharField(required=False, allow_blank=True)
    bank_name = serializers.CharField(required=False, allow_blank=True)
    account_name = serializers.CharField(required=False, allow_blank=True)
    paypal_email = serializers.EmailField(required=False, allow_blank=True)
    idempotency_key = serializers.CharField(max_length=120, required=False, allow_blank=True)
    confirmed = serializers.BooleanField(required=False, default=False)
    source = serializers.ChoiceField(choices=['regular', 'creator'], required=False, default='regular')
    # Use a previously saved (encrypted) payout method instead of raw fields.
    saved_payment_method_id = serializers.UUIDField(required=False, allow_null=True)
    # When true, persist the destination supplied in this request as a saved
    # method so the user does not re-enter it next time.
    save_method = serializers.BooleanField(required=False, default=False)
    save_method_label = serializers.CharField(max_length=60, required=False, allow_blank=True, default='')


class WithdrawPreviewSerializer(WithdrawSerializer):
    pass


class GiftArtifactsSerializer(serializers.Serializer):
    username = serializers.CharField(max_length=30)
    artifact_type = serializers.ChoiceField(choices=['dumbbell', 'barbell', 'burpee', 'squat', 'sprint', 'pr', 'champion'])
    quantity = serializers.IntegerField(min_value=1, max_value=10000)
    message = serializers.CharField(max_length=200, required=False, allow_blank=True)
    source = serializers.ChoiceField(choices=['regular', 'creator'], default='regular')


ARTIFACT_VALUES = {
    'dumbbell': 0.10,
    'barbell': 0.50,
    'burpee': 1.00,
    'squat': 2.50,
    'sprint': 5.00,
    'pr': 10.00,
    'champion': 25.00,
}

ARTIFACT_LABELS = {
    'dumbbell': 'Dumbbell', 'barbell': 'Barbell', 'burpee': 'Burpee',
    'squat': 'Squat', 'sprint': 'Sprint', 'pr': 'PR', 'champion': 'Champion',
}

BUNDLES = {
    'dumbbell_10': {'artifact': 'dumbbell', 'qty': 10, 'price': 0.90},
    'dumbbell_50': {'artifact': 'dumbbell', 'qty': 50, 'price': 4.00},
    'barbell_10': {'artifact': 'barbell', 'qty': 10, 'price': 4.50},
    'burpee_5': {'artifact': 'burpee', 'qty': 5, 'price': 4.50},
    'squat_10': {'artifact': 'squat', 'qty': 10, 'price': 3.50},
    'sprint_10': {'artifact': 'sprint', 'qty': 10, 'price': 5.00},
    'pr_5': {'artifact': 'pr', 'qty': 5, 'price': 10.00},
    'champion_1': {'artifact': 'champion', 'qty': 1, 'price': 25.00},
}

PLATFORM_CUTS = {
    'tip': 0.20,
    'live_fee': 0.20,
    'gym_subscription': 0.20,
    'join_fee': 0.20,
    'session_fee': 0.15,
    'marketplace': 0.15,
    'platform_subscription': 0.00,
    'gift': 0.00,
}

# Platform subscription plans (amounts in USD; charged via selected provider).
# Roles: user, trainer, gym, shop, distributor/business.
SUBSCRIPTION_PLANS = {
    'user_monthly': {'label': 'User Monthly', 'role': 'user', 'interval': 'month', 'price_usd': 4.99, 'artifacts': {'dumbbell': 50}},
    'user_yearly': {'label': 'User Yearly', 'role': 'user', 'interval': 'year', 'price_usd': 49.00, 'artifacts': {'dumbbell': 600}},
    'trainer_monthly': {'label': 'Trainer Monthly', 'role': 'trainer', 'interval': 'month', 'price_usd': 14.99, 'artifacts': {'barbell': 30}},
    'trainer_yearly': {'label': 'Trainer Yearly', 'role': 'trainer', 'interval': 'year', 'price_usd': 149.00, 'artifacts': {'barbell': 360}},
    'gym_monthly': {'label': 'Gym Monthly', 'role': 'gym', 'interval': 'month', 'price_usd': 29.99, 'artifacts': {'burpee': 30}},
    'gym_yearly': {'label': 'Gym Yearly', 'role': 'gym', 'interval': 'year', 'price_usd': 299.00, 'artifacts': {'burpee': 360}},
    'business_monthly': {'label': 'Business/Shop Monthly', 'role': 'business', 'interval': 'month', 'price_usd': 19.99, 'artifacts': {'squat': 8}},
    'business_yearly': {'label': 'Business/Shop Yearly', 'role': 'business', 'interval': 'year', 'price_usd': 199.00, 'artifacts': {'squat': 96}},
    'distributor_monthly': {'label': 'Distributor Monthly', 'role': 'distributor', 'interval': 'month', 'price_usd': 24.99, 'artifacts': {'squat': 10}},
    'distributor_yearly': {'label': 'Distributor Yearly', 'role': 'distributor', 'interval': 'year', 'price_usd': 249.00, 'artifacts': {'squat': 120}},
}


class WalletTopUpSerializer(serializers.ModelSerializer):
    class Meta:
        model = WalletTopUp
        fields = ['id', 'amount', 'currency', 'status', 'tx_ref', 'description', 'created_at']
        read_only_fields = ['id', 'status', 'tx_ref', 'created_at']


class WalletTopUpCreateSerializer(serializers.Serializer):
    # Canonical USD amount credited to the cash wallet. M-Pesa charges the
    # KES equivalent at the provider; the ledger always stays in USD.
    amount = serializers.DecimalField(max_digits=12, decimal_places=2, min_value=Decimal('1.00'))
    payment_method = serializers.ChoiceField(
        choices=['card', 'mpesa'], required=False, default='card',
    )
    mpesa_phone = serializers.CharField(required=False, allow_blank=True, default='')
    description = serializers.CharField(max_length=255, required=False, allow_blank=True, default='')


class SavedPaymentMethodSerializer(serializers.ModelSerializer):
    """Read representation. The encrypted payload is never returned; only a
    short masked hint (e.g. ``+254 *** *** 678``) helps the owner tell two
    methods apart."""

    display_hint = serializers.SerializerMethodField()

    class Meta:
        model = SavedPaymentMethod
        fields = ['id', 'provider', 'subscription_plan', 'display_hint', 'created_at']
        read_only_fields = fields

    def get_display_hint(self, obj) -> str:
        import json as _json
        try:
            payload = obj.payload
            if isinstance(payload, str):
                payload = _json.loads(payload) if payload.strip().startswith('{') else {}
            payload = payload or {}
        except (ValueError, TypeError):
            return ''
        if obj.provider == 'mpesa':
            digits = ''.join(ch for ch in str(payload.get('phone') or '') if ch.isdigit())
            return f'***{digits[-3:]}' if len(digits) >= 3 else 'M-Pesa'
        if obj.provider == 'paypal':
            email = str(payload.get('email') or '')
            if '@' in email:
                name, _, domain = email.partition('@')
                return f'{name[:2]}***@{domain}'
            return 'PayPal'
        if obj.provider == 'bank':
            account = ''.join(ch for ch in str(payload.get('account_number') or '') if ch.isdigit())
            name = str(payload.get('account_name') or '').strip()
            tail = f' · ****{account[-4:]}' if len(account) >= 4 else ''
            return f'{name}{tail}'.strip(' ·') or 'Bank account'
        return ''


class SavedPaymentMethodCreateSerializer(serializers.Serializer):
    provider = serializers.ChoiceField(choices=[c[0] for c in SavedPaymentMethod.PROVIDER_CHOICES])
    # Provider-specific details, supplied as a JSON object:
    #   mpesa -> {"phone": "+2547..."}
    #   paypal -> {"email": "name@example.com"}
    #   bank  -> {"bank_code": "06", "account_number": "...", "account_name": "..."}
    payload = serializers.JSONField()
    subscription_plan = serializers.CharField(max_length=50, required=False, allow_blank=True, default='')

    def validate_payload(self, value):
        if not isinstance(value, dict):
            raise serializers.ValidationError('Payment details must be an object.')
        return value

    def validate(self, attrs):
        provider = attrs['provider']
        payload = attrs.get('payload') or {}
        if provider == 'mpesa':
            phone = str(payload.get('phone') or '').strip()
            digits = ''.join(ch for ch in phone if ch.isdigit())
            if len(digits) < 9:
                raise serializers.ValidationError({'payload': {'phone': 'Enter a valid M-Pesa phone number.'}})
            payload['phone'] = phone
        elif provider == 'paypal':
            email = str(payload.get('email') or '').strip().lower()
            if '@' not in email or '.' not in email.split('@')[-1]:
                raise serializers.ValidationError({'payload': {'email': 'Enter a valid PayPal email.'}})
            payload['email'] = email
        elif provider == 'bank':
            bank_code = str(payload.get('bank_code') or '').strip()
            account_number = str(payload.get('account_number') or '').strip()
            account_name = str(payload.get('account_name') or '').strip()
            if not bank_code:
                raise serializers.ValidationError({'payload': {'bank_code': 'Select a bank.'}})
            if len(''.join(ch for ch in account_number if ch.isdigit())) < 6:
                raise serializers.ValidationError({'payload': {'account_number': 'Enter a valid account number.'}})
            if not account_name:
                raise serializers.ValidationError({'payload': {'account_name': 'Account name is required.'}})
            payload.update({
                'bank_code': bank_code,
                'account_number': account_number,
                'account_name': account_name,
            })
        attrs['payload'] = payload
        return attrs


class WithdrawalAutomationSerializer(serializers.ModelSerializer):
    # Reads the FK's raw id attribute; the nested method object is not exposed.
    saved_payment_method_id = serializers.UUIDField(read_only=True)
    provider = serializers.CharField(source='saved_payment_method.provider', read_only=True)

    class Meta:
        model = WithdrawalAutomation
        fields = [
            'id', 'saved_payment_method', 'saved_payment_method_id', 'provider',
            'trigger', 'minimum_allowed', 'interval_days', 'source',
            'created_at', 'updated_at',
        ]
        read_only_fields = ['id', 'created_at', 'updated_at', 'saved_payment_method_id', 'provider']
        extra_kwargs = {
            'saved_payment_method': {'write_only': True},
        }


class WithdrawalAutomationCreateSerializer(serializers.Serializer):
    saved_payment_method_id = serializers.UUIDField()
    trigger = serializers.ChoiceField(choices=[c[0] for c in WithdrawalAutomation.TRIGGER_CHOICES])
    minimum_allowed = serializers.DecimalField(max_digits=12, decimal_places=2, required=False, default=0)
    interval_days = serializers.IntegerField(min_value=1, max_value=365, required=False, default=7)
    source = serializers.ChoiceField(choices=[c[0] for c in WithdrawalAutomation.SOURCE_CHOICES], default='regular')
    artifact_type = serializers.ChoiceField(
        choices=['dumbbell', 'barbell', 'burpee', 'squat', 'sprint', 'pr', 'champion'],
        default='dumbbell',
    )
    quantity = serializers.IntegerField(min_value=1, max_value=100000, default=1)

    def validate(self, attrs):
        trigger = attrs['trigger']
        if trigger == 'minimum' and attrs.get('minimum_allowed', 0) <= 0:
            raise serializers.ValidationError({'minimum_allowed': 'Set a minimum balance greater than zero.'})
        if trigger == 'interval' and not attrs.get('interval_days'):
            raise serializers.ValidationError({'interval_days': 'Set how often to withdraw (in days).'})
        return attrs
