from django.db import models
from common.models import TimestampedModel
from uuid import uuid4

from apps.accounts.crypto import EncryptedCharField


class LedgerAccount(TimestampedModel):
    ACCOUNT_TYPES = [
        ('platform', 'Platform'),
        ('buyer', 'Buyer'),
        ('seller', 'Seller'),
        ('escrow', 'Escrow'),
    ]
    WALLET_BUCKETS = [
        ('system', 'System'),
        ('regular', 'Regular wallet'),
        ('creator', 'Creator wallet'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    account_type = models.CharField(max_length=10, choices=ACCOUNT_TYPES)
    profile = models.ForeignKey(
        'profiles.Profile', null=True, blank=True, on_delete=models.PROTECT,
        related_name='ledger_accounts',
    )
    wallet_bucket = models.CharField(max_length=10, choices=WALLET_BUCKETS)
    artifact_type = models.CharField(max_length=30)
    name = models.CharField(max_length=120)
    is_active = models.BooleanField(default=True)

    class Meta:
        db_table = 'wallet_ledger_account'
        constraints = [
            models.UniqueConstraint(
                fields=['account_type', 'profile', 'wallet_bucket', 'artifact_type'],
                name='wallet_unique_profile_ledger_account',
            ),
            models.UniqueConstraint(
                fields=['account_type', 'wallet_bucket', 'artifact_type'],
                condition=models.Q(profile__isnull=True),
                name='wallet_unique_system_ledger_account',
            ),
        ]
        indexes = [models.Index(fields=['profile', 'artifact_type'], name='wallet_ledg_profile_b87592_idx')]

    def __str__(self):
        return f'{self.name} [{self.artifact_type}]'


class JournalEntry(TimestampedModel):
    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    operation = models.CharField(max_length=40, db_index=True)
    idempotency_key = models.CharField(max_length=180, unique=True)
    request_hash = models.CharField(max_length=64)
    description = models.CharField(max_length=255, blank=True)
    metadata = models.JSONField(default=dict, blank=True)
    posted_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = 'wallet_journal_entry'
        verbose_name_plural = 'journal entries'
        ordering = ['-posted_at']

    def __str__(self):
        return f'{self.operation}:{self.idempotency_key}'


class JournalLine(models.Model):
    DIRECTIONS = [('debit', 'Debit'), ('credit', 'Credit')]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    journal_entry = models.ForeignKey(
        JournalEntry, on_delete=models.PROTECT, related_name='lines',
    )
    account = models.ForeignKey(
        LedgerAccount, on_delete=models.PROTECT, related_name='journal_lines',
    )
    direction = models.CharField(max_length=6, choices=DIRECTIONS)
    amount = models.PositiveBigIntegerField()

    class Meta:
        db_table = 'wallet_journal_line'
        constraints = [
            models.CheckConstraint(condition=models.Q(amount__gt=0), name='wallet_line_amount_gt_zero'),
        ]
        indexes = [
            models.Index(fields=['account', 'direction'], name='wallet_jour_account_9c51ce_idx'),
            models.Index(fields=['journal_entry', 'direction'], name='wallet_jour_journal_5606f1_idx'),
        ]

    def __str__(self):
        return f'{self.direction} {self.amount} {self.account.artifact_type}'


class ArtifactTransaction(TimestampedModel):
    TRANSACTION_TYPES = [
        ('purchase', 'Purchase'),
        ('tip_sent', 'Tip Sent'),
        ('tip_received', 'Tip Received'),
        ('gift_sent', 'Gift Sent'),
        ('gift_received', 'Gift Received'),
        ('live_fee', 'Live Fee'),
        ('gym_subscription', 'Gym Subscription'),
        ('session_fee', 'Session Fee'),
        ('marketplace', 'Marketplace'),
        ('withdrawal', 'Withdrawal'),
        ('platform_cut', 'Platform Cut'),
        ('refund', 'Refund'),
        ('bonus', 'Bonus'),
        ('creator_transfer', 'Creator Wallet Transfer'),
        ('topup', 'Wallet Top-up'),
        ('cash_send', 'Cash Sent'),
        ('cash_receive', 'Cash Received'),
    ]
    DIRECTION_CHOICES = [
        ('credit', 'Credit'),
        ('debit', 'Debit'),
    ]
    STATUS_CHOICES = [
        ('pending', 'Pending'),
        ('completed', 'Completed'),
        ('failed', 'Failed'),
        ('refunded', 'Refunded'),
        ('held', 'Held (Escrow)'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    user = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='transactions')
    transaction_type = models.CharField(max_length=20, choices=TRANSACTION_TYPES)
    artifact_type = models.CharField(max_length=30)
    quantity = models.IntegerField()
    direction = models.CharField(max_length=10, choices=DIRECTION_CHOICES)
    counterparty = models.ForeignKey('profiles.Profile', null=True, blank=True, on_delete=models.SET_NULL, related_name='counterparty_transactions')
    reference_id = models.CharField(max_length=100, blank=True)
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='pending')
    fiat_amount = models.DecimalField(max_digits=10, decimal_places=2, null=True, blank=True)
    fiat_currency = models.CharField(max_length=5, default='KES')
    payment_provider = models.CharField(max_length=30, blank=True)
    clearance_at = models.DateTimeField(null=True, blank=True)
    phone_number = models.CharField(max_length=20, blank=True)
    bank_account = models.CharField(max_length=100, blank=True)
    tx_ref = models.CharField(max_length=100, blank=True, db_index=True)
    flutterwave_id = models.CharField(max_length=100, blank=True)
    flutterwave_response = models.JSONField(null=True, blank=True)
    # Direct Daraja (STK Push) charge: CheckoutRequestID + the exact KES
    # figure sent to Safaricom, so the callback can be amount-verified.
    provider_ref = models.CharField(max_length=100, blank=True, db_index=True)
    provider_response = models.JSONField(null=True, blank=True)
    provider_amount = models.DecimalField(max_digits=12, decimal_places=2, null=True, blank=True)
    description = models.CharField(max_length=255, blank=True)
    journal_entry = models.ForeignKey(
        JournalEntry, null=True, blank=True, on_delete=models.PROTECT,
        related_name='artifact_transactions',
    )

    class Meta:
        db_table = 'wallet_artifact_transaction'
        constraints = [
            models.UniqueConstraint(
                fields=['tx_ref'],
                condition=~models.Q(tx_ref=''),
                name='wallet_unique_nonblank_tx_ref',
            ),
        ]
        indexes = [
            models.Index(fields=['user', '-created_at']),
            models.Index(fields=['transaction_type']),
            models.Index(fields=['status']),
            models.Index(fields=['counterparty']),
        ]

    def __str__(self):
        return f'{self.transaction_type}:{self.tx_ref or self.id} ({self.status})'


class WalletTopUp(TimestampedModel):
    """A fiat top-up credited to a profile's wallet.

    This backs the wallet "deposit to wallet" flow: the amount is recorded
    as a top-up and the wallet's fiat balance is derived from these rows.
    Artifact balances are tracked separately (``Profile.artifact_balance``).
    """

    STATUS_CHOICES = [
        ('pending', 'Pending'),
        ('completed', 'Completed'),
        ('failed', 'Failed'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='wallet_topups',
    )
    # Canonical ledger amount in USD. The provider charge may be in KES and is
    # recorded in ``provider_response``; the cash ledger always stays in USD.
    amount = models.DecimalField(max_digits=12, decimal_places=2)
    currency = models.CharField(max_length=5, default='USD')
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='pending')
    tx_ref = models.CharField(max_length=100, blank=True, db_index=True)
    provider = models.CharField(max_length=30, blank=True, default='')
    provider_ref = models.CharField(max_length=200, blank=True, default='')
    provider_response = models.JSONField(default=dict, blank=True)
    description = models.CharField(max_length=255, blank=True)

    class Meta:
        db_table = 'wallet_top_up'
        indexes = [
            models.Index(fields=['profile', '-created_at'], name='wallet_topup_profile_idx'),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['tx_ref'],
                condition=~models.Q(tx_ref=''),
                name='wallet_topup_unique_nonblank_tx_ref',
            ),
        ]

    def __str__(self):
        return f'top-up {self.amount} {self.currency} ({self.status})'


class WalletCashEntry(TimestampedModel):
    """One settled movement of the user's fiat (cash) wallet.

    The cash balance is *derived* from these rows — there is no mutable
    balance column to drift out of sync. A top-up posts a credit; sending,
    spending and withdrawing post debits; a P2P transfer writes a debit for
    the sender and a credit for the recipient sharing one ``reference``.

    Every row is append-only and idempotent on ``idempotency_key`` so a
    retried webhook or task can never credit twice.
    """

    DIRECTION_CHOICES = [
        ('credit', 'Credit'),
        ('debit', 'Debit'),
    ]
    KIND_CHOICES = [
        ('topup', 'Top-up'),
        ('send', 'Send'),
        ('receive', 'Receive'),
        ('purchase', 'Purchase'),
        ('subscription', 'Subscription'),
        ('withdrawal', 'Withdrawal'),
        ('refund', 'Refund'),
        ('adjustment', 'Adjustment'),
    ]
    STATUS_CHOICES = [
        ('pending', 'Pending'),
        ('completed', 'Completed'),
        ('failed', 'Failed'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='cash_entries',
    )
    direction = models.CharField(max_length=10, choices=DIRECTION_CHOICES)
    kind = models.CharField(max_length=20, choices=KIND_CHOICES)
    amount = models.DecimalField(max_digits=12, decimal_places=2)
    currency = models.CharField(max_length=5, default='USD')
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='completed')
    reference = models.CharField(max_length=100, blank=True, db_index=True)
    counterparty = models.ForeignKey(
        'profiles.Profile', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='cash_counter_entries',
    )
    idempotency_key = models.CharField(max_length=180, blank=True, default='', db_index=True)
    note = models.CharField(max_length=255, blank=True)
    metadata = models.JSONField(default=dict, blank=True)

    class Meta:
        db_table = 'wallet_cash_entry'
        indexes = [
            models.Index(fields=['profile', '-created_at'], name='wallet_cash_profile_idx'),
            models.Index(fields=['reference'], name='wallet_cash_ref_idx'),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['profile', 'idempotency_key'],
                condition=~models.Q(idempotency_key=''),
                name='wallet_cash_unique_profile_idem',
            ),
        ]

    def __str__(self):
        return f'{self.direction} {self.amount} {self.currency} ({self.kind})'


class SavedPaymentMethod(TimestampedModel):
    """An externally held payment method, stored encrypted.

    Backs the "save payment method" option for external payment methods:
    M-Pesa, PayPal, or a bank account (Kenyan banks are reachable through
    IntaSend). The provider-specific payload (phone, email, or bank
    details) is Fernet-encrypted via ``EncryptedCharField``; it is never
    rendered in the admin or API responses.
    """

    PROVIDER_CHOICES = [
        ('mpesa', 'M-Pesa'),
        ('paypal', 'PayPal'),
        ('bank', 'Bank (IntaSend)'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE,
        related_name='wallet_saved_payment_methods',
    )
    provider = models.CharField(max_length=20, choices=PROVIDER_CHOICES)
    # EncryptedCharField: assigns plaintext, reads plaintext; the raw
    # column holds Fernet ciphertext.
    payload = EncryptedCharField(max_length=255, blank=True)
    # Subscription plan this method is bound to (plan id, e.g.
    # 'user_monthly'). Blank means "available for any subscription".
    subscription_plan = models.CharField(max_length=50, blank=True)

    class Meta:
        db_table = 'wallet_saved_payment_method'
        indexes = [
            models.Index(fields=['profile', 'provider'], name='wallet_spm_profile_idx'),
        ]

    def __str__(self):
        return f'{self.provider} payment method (plan={self.subscription_plan or "-"})'


class WithdrawalAutomation(TimestampedModel):
    """A saved rule that pays out a wallet through a saved payment method.

    Two trigger modes:
    * ``interval`` — pay out every ``interval_days`` days.
    * ``minimum`` — pay out as soon as the selected wallet's balance
      reaches ``minimum_allowed``.

    The payout itself is a withdrawal from the selected ``source`` wallet
    (regular or creator) using the linked ``saved_payment_method``.
    """

    TRIGGER_CHOICES = [
        ('interval', 'Interval'),
        ('minimum', 'Minimum balance'),
    ]
    SOURCE_CHOICES = [
        ('regular', 'Regular wallet'),
        ('creator', 'Creator wallet'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='withdrawal_automations',
    )
    saved_payment_method = models.ForeignKey(
        'wallet.SavedPaymentMethod', on_delete=models.CASCADE,
        related_name='automations',
    )
    trigger = models.CharField(max_length=20, choices=TRIGGER_CHOICES)
    minimum_allowed = models.DecimalField(max_digits=12, decimal_places=2, default=0)
    interval_days = models.PositiveIntegerField(default=7)
    source = models.CharField(max_length=20, choices=SOURCE_CHOICES)
    # The standing withdrawal instruction: which artifact bucket to pay out
    # and how many tokens each run converts. Keeping the amount explicit means
    # an automation never liquidates an entire wallet by surprise.
    artifact_type = models.CharField(max_length=30, default='dumbbell')
    quantity = models.PositiveIntegerField(default=1)
    is_active = models.BooleanField(default=True)
    last_run_at = models.DateTimeField(null=True, blank=True)
    last_run_status = models.CharField(max_length=20, blank=True, default='')
    last_run_message = models.CharField(max_length=255, blank=True, default='')
    run_count = models.PositiveIntegerField(default=0)

    class Meta:
        db_table = 'wallet_withdrawal_automation'
        indexes = [
            models.Index(fields=['profile', 'trigger'], name='wd_automation_profile_idx'),
            models.Index(fields=['is_active', 'trigger'], name='wd_automation_active_idx'),
        ]

    def __str__(self):
        return f'{self.trigger} automation ({self.saved_payment_method})'
