from rest_framework import serializers
from .models import ArtifactTransaction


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
