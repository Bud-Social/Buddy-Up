from decimal import Decimal
from uuid import uuid4

from django.core.exceptions import ValidationError
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models
from django.db.models import Q
from django.utils import timezone
from cloudinary.models import CloudinaryField
from common.models import TimestampedModel
from common.age_gating import CONTENT_RATING_CHOICES, CONTENT_RATING_DEFAULT

EVENT_CATEGORIES_CHOICES = [
    ("fitness", "Fitness"),
    ("weightlifting", "Weightlifting"),
    ("hiit", "HIIT"),
    ("crossfit", "CrossFit"),
    ("calisthenics", "Calisthenics"),
    ("bodybuilding", "Bodybuilding"),
    ("running", "Running"),
    ("cycling", "Cycling"),
    ("hiking", "Hiking"),
    ("climbing", "Climbing"),
    ("water_sports", "Water Sports"),
    ("swimming", "Swimming"),
    ("outdoor", "Outdoor"),
    ("yoga", "Yoga"),
    ("pilates", "Pilates"),
    ("meditation", "Meditation"),
    ("wellness", "Wellness"),
    ("mental_health", "Mental Health"),
    ("competition", "Competition"),
    ("tournament", "Tournament"),
    ("race", "Race"),
    ("boxing", "Boxing & MMA"),
    ("football", "Football"),
    ("basketball", "Basketball"),
    ("social", "Social"),
    ("food_drink", "Food & Drink"),
    ("networking", "Networking"),
    ("nutrition", "Nutrition"),
    ("workshop", "Workshop"),
    ("seminar", "Seminar"),
    ("party", "Party"),
    ("other", "Other"),
]


# ---------------------------------------------------------------------------
# Shop ecosystem
# ---------------------------------------------------------------------------

class Shop(TimestampedModel):
    CATEGORY_CHOICES = [
        ('fitness', 'Fitness & Training'),
        ('nutrition', 'Nutrition & Meal Plans'),
        ('wellness', 'Wellness & Recovery'),
        ('coaching', 'Coaching & Mentoring'),
        ('equipment', 'Equipment & Gear'),
        ('mixed', 'Mixed / Multi-Category'),
    ]
    VERIFICATION_STATUS = [
        ('unverified', 'Unverified'),
        ('pending', 'Pending Review'),
        ('verified', 'Verified / Buddy Up Certified'),
        ('rejected', 'Rejected'),
        ('suspended', 'Suspended'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    name = models.CharField(max_length=200)
    handle = models.SlugField(max_length=60, unique=True)
    description = models.TextField(blank=True)
    category = models.CharField(max_length=20, choices=CATEGORY_CHOICES, default='mixed')
    logo = CloudinaryField('image', folder='shops/logos', blank=True, null=True)
    banner = CloudinaryField('image', folder='shops/banners', blank=True, null=True)
    logo_url = models.URLField(blank=True)       # fallback / Django media URL
    banner_url = models.URLField(blank=True)
    accent_color = models.CharField(max_length=7, default='#6366f1')
    contact_email = models.EmailField(blank=True)
    contact_phone = models.CharField(max_length=30, blank=True)
    website_url = models.URLField(blank=True)
    social_links = models.JSONField(default=dict)   # {instagram, twitter, tiktok, ...}
    refund_policy = models.TextField(blank=True)
    is_active = models.BooleanField(default=True)
    # Verification
    verification_status = models.CharField(max_length=15, choices=VERIFICATION_STATUS, default='unverified')
    verification_applied_at = models.DateTimeField(null=True, blank=True)
    verified_at = models.DateTimeField(null=True, blank=True)
    rejection_reason = models.TextField(blank=True)

    class Meta:
        db_table = 'marketplace_shop'
        indexes = [
            models.Index(fields=['handle']),
            models.Index(fields=['verification_status']),
            models.Index(fields=['category']),
        ]

    def __str__(self):
        return self.name


class ShopMembership(TimestampedModel):
    """M2M: Shop ↔ Profile with a role. A shop can have multiple owners."""
    ROLE_CHOICES = [
        ('owner', 'Owner'),
        ('manager', 'Manager'),
        ('staff', 'Staff'),
    ]
    shop = models.ForeignKey(Shop, on_delete=models.CASCADE, related_name='memberships')
    profile = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='shop_memberships')
    role = models.CharField(max_length=10, choices=ROLE_CHOICES, default='owner')

    class Meta:
        db_table = 'marketplace_shop_membership'
        unique_together = ('shop', 'profile')

    def __str__(self):
        return f'{self.profile.username} → {self.shop.name} ({self.role})'


class ShopGymLink(TimestampedModel):
    """A shop can be linked to one or more gyms.

    The link is bidirectional by intent, but asymmetrical in rights: the gym
    *requests* a link, the shop *approves* it. A pending row blocks any pull
    of shop data into the gym's revenue/analytics tabs until the shop signs
    it. Until then the gym's revenue tab hides the shop's numbers with a
    "pending approval" badge.
    """

    STATUS_CHOICES = [
        ('pending', 'Pending approval'),
        ('active', 'Approved'),
        ('declined', 'Declined'),
    ]

    shop = models.ForeignKey(Shop, on_delete=models.CASCADE, related_name='gym_links')
    gym = models.ForeignKey('gyms.Gym', on_delete=models.CASCADE, related_name='shop_links')
    is_primary = models.BooleanField(default=False)
    status = models.CharField(max_length=12, choices=STATUS_CHOICES, default='pending')
    # Who requested it (the gym owner/co-owner who clicked "connect").
    requested_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True,
        on_delete=models.SET_NULL, related_name='requested_gym_links',
    )
    # Set when the shop owner/manager accepts or declines it.
    decided_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True,
        on_delete=models.SET_NULL, related_name='decided_gym_links',
    )

    class Meta:
        db_table = 'marketplace_shop_gym_link'
        unique_together = ('shop', 'gym')


# ---------------------------------------------------------------------------
# Buddy Up Certification application
# ---------------------------------------------------------------------------

class ShopVerificationApplication(TimestampedModel):
    STATUS_CHOICES = [
        ('draft', 'Draft'),
        ('submitted', 'Submitted'),
        ('under_review', 'Under Review'),
        ('approved', 'Approved'),
        ('rejected', 'Rejected'),
        ('more_info_needed', 'More Info Needed'),
    ]
    SERVICE_TYPE_CHOICES = [
        ('fitness_trainer', 'Fitness Trainer / Coach'),
        ('nutritionist', 'Nutritionist / Dietitian'),
        ('wellness_coach', 'Wellness Coach'),
        ('physiotherapist', 'Physiotherapist'),
        ('sports_doctor', 'Sports Doctor'),
        ('gym_owner', 'Gym Owner / Operator'),
        ('content_creator', 'Fitness Content Creator'),
        ('equipment_retailer', 'Equipment Retailer'),
        ('other', 'Other'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    shop = models.ForeignKey(Shop, on_delete=models.CASCADE, related_name='verification_applications')
    submitted_by = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='cert_applications')
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='draft')
    service_type = models.CharField(max_length=25, choices=SERVICE_TYPE_CHOICES, blank=True)

    # Step 1: Business details
    legal_name = models.CharField(max_length=200, blank=True)
    business_registration_number = models.CharField(max_length=100, blank=True)
    country = models.CharField(max_length=100, blank=True)
    phone = models.CharField(max_length=30, blank=True)

    # Step 2: Professional documents (Cloudinary + fallback URL)
    id_document = CloudinaryField('raw', folder='certs/id_docs', blank=True, null=True)
    id_document_url = models.URLField(blank=True)
    professional_cert = CloudinaryField('raw', folder='certs/prof_certs', blank=True, null=True)
    professional_cert_url = models.URLField(blank=True)
    additional_docs = models.JSONField(default=list)    # [{url, label}, ...]

    # Step 3: Social proof
    website_url = models.URLField(blank=True)
    social_proof_links = models.JSONField(default=list)   # [url, ...]
    years_of_experience = models.IntegerField(null=True, blank=True)
    specializations = models.JSONField(default=list)
    bio_statement = models.TextField(blank=True)

    # Step 4: Policy agreement
    agreed_to_creator_policy = models.BooleanField(default=False)
    agreed_at = models.DateTimeField(null=True, blank=True)

    # Review fields
    reviewed_by = models.ForeignKey('profiles.Profile', null=True, blank=True,
                                    on_delete=models.SET_NULL, related_name='reviewed_applications')
    reviewed_at = models.DateTimeField(null=True, blank=True)
    reviewer_notes = models.TextField(blank=True)
    rejection_reason = models.TextField(blank=True)

    class Meta:
        db_table = 'marketplace_shop_verification_application'
        ordering = ['-created_at']

    def __str__(self):
        return f'Cert app for {self.shop.name} ({self.status})'


# ---------------------------------------------------------------------------
# Push notification devices
# ---------------------------------------------------------------------------

class PushDevice(TimestampedModel):
    PLATFORM_CHOICES = [
        ('fcm', 'Firebase Cloud Messaging (Android/iOS)'),
        ('web', 'Web Push (Browser / PWA)'),
        ('apns', 'Apple Push Notification (APNS)'),
    ]
    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    profile = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='push_devices')
    platform = models.CharField(max_length=10, choices=PLATFORM_CHOICES)
    token = models.TextField()   # FCM token, web push subscription JSON, or APNS token
    device_name = models.CharField(max_length=100, blank=True)
    is_active = models.BooleanField(default=True)

    class Meta:
        db_table = 'marketplace_push_device'
        unique_together = ('profile', 'token')
        indexes = [
            models.Index(fields=['profile', 'platform']),
            models.Index(fields=['is_active']),
        ]


# ---------------------------------------------------------------------------
# Meal Plans
# ---------------------------------------------------------------------------

class MealPlan(TimestampedModel):
    DIET_TYPES = [
        ('vegan', 'Vegan'), ('keto', 'Keto'), ('balanced', 'Balanced'),
        ('high_protein', 'High Protein'), ('weight_loss', 'Weight Loss'),
        ('muscle_gain', 'Muscle Gain'), ('diabetic', 'Diabetic-Friendly'),
        ('vegetarian', 'Vegetarian'), ('paleo', 'Paleo'),
        ('gluten_free', 'Gluten-Free'), ('other', 'Other'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    creator = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='meal_plans')
    shop = models.ForeignKey(Shop, null=True, blank=True, on_delete=models.SET_NULL, related_name='meal_plans')
    title = models.CharField(max_length=200)
    description = models.TextField(blank=True)
    cover_image = CloudinaryField('image', folder='marketplace/covers', blank=True, null=True)
    cover_image_url = models.URLField(blank=True)   # fallback (old data or Django media)
    trailer_video_url = models.URLField(blank=True)
    diet_type = models.CharField(max_length=20, choices=DIET_TYPES)
    duration_weeks = models.IntegerField(default=4)
    meals_per_day = models.IntegerField(default=3)
    calorie_range = models.CharField(max_length=50, blank=True)
    macro_targets = models.JSONField(default=dict)   # {protein_pct, carbs_pct, fat_pct}
    allergen_flags = models.JSONField(default=list)  # ['gluten', 'dairy', ...]
    rest_days = models.JSONField(default=list)        # [0, 6] = Sunday+Saturday
    content_rating = models.CharField(
        max_length=10, choices=CONTENT_RATING_CHOICES, default=CONTENT_RATING_DEFAULT,
    )
    price_artifacts = models.JSONField(default=dict)
    preview_day = models.JSONField(default=dict)
    full_plan = models.JSONField(default=dict)        # {week: {day: {meal_slot: {...}}}}
    shopping_list = models.JSONField(default=list)
    # Reminder settings (creator-defined defaults)
    reminder_settings = models.JSONField(default=dict)   # {enabled, time_of_day, message_template}
    is_published = models.BooleanField(default=True)
    is_draft = models.BooleanField(default=False)
    VISIBILITY_CHOICES = [
        ('public', 'Public'),
        ('buddies', 'Buddies Only'),
        ('private', 'Only Me'),
    ]
    visibility = models.CharField(max_length=15, choices=VISIBILITY_CHOICES, default='public')
    purchase_count = models.IntegerField(default=0)
    average_rating = models.FloatField(default=0.0)
    review_count = models.IntegerField(default=0)

    class Meta:
        db_table = 'marketplace_meal_plan'
        indexes = [
            models.Index(fields=['creator']),
            models.Index(fields=['shop']),
            models.Index(fields=['diet_type']),
            models.Index(fields=['is_published', '-purchase_count']),
        ]


class MealPlanPurchase(TimestampedModel):
    meal_plan = models.ForeignKey(MealPlan, on_delete=models.CASCADE, related_name='purchases')
    buyer = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='meal_plan_purchases')
    tx_id = models.CharField(max_length=100, blank=True)
    is_personalised = models.BooleanField(default=False)
    personalised_data = models.JSONField(null=True, blank=True)
    # Subscriber-specific reminder overrides
    reminder_settings = models.JSONField(default=dict)  # {enabled, time_of_day, message}

    class Meta:
        db_table = 'marketplace_meal_plan_purchase'
        unique_together = ('meal_plan', 'buyer')


class MealCheckIn(TimestampedModel):
    """One meal slot marked done/skipped against a purchased meal plan.

    Minimal adherence logging (not a nutrition diary): slot is the plan's
    own slot label (breakfast/lunch/…), unique per purchase+date+slot so
    re-tapping a slot updates the same row. ``client_id`` makes offline
    retries idempotent.
    """

    STATUS_CHOICES = [('done', 'Done'), ('skipped', 'Skipped')]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    purchase = models.ForeignKey(
        MealPlanPurchase, on_delete=models.CASCADE, related_name='checkins',
    )
    date = models.DateField()
    slot = models.CharField(max_length=60)
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='done')
    note = models.CharField(max_length=200, blank=True)
    client_id = models.CharField(max_length=120, blank=True, default='')

    class Meta:
        db_table = 'marketplace_meal_checkin'
        ordering = ['date', 'slot']
        indexes = [
            models.Index(fields=['purchase', 'date']),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['purchase', 'date', 'slot'],
                name='unique_meal_checkin_slot',
            ),
            models.UniqueConstraint(
                fields=['purchase', 'client_id'],
                condition=models.Q(client_id__gt=''),
                name='unique_meal_checkin_client',
            ),
        ]

    def __str__(self):
        return f'{self.slot} {self.status} on {self.date}'


class MealPlanReview(TimestampedModel):
    purchase = models.OneToOneField(MealPlanPurchase, on_delete=models.CASCADE, related_name='review')
    buyer = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='meal_plan_reviews')
    meal_plan = models.ForeignKey(MealPlan, on_delete=models.CASCADE, related_name='reviews_list')
    rating = models.IntegerField()
    body = models.TextField(blank=True, max_length=500)

    class Meta:
        db_table = 'marketplace_meal_plan_review'
        unique_together = ('purchase', 'buyer')


# ---------------------------------------------------------------------------
# Training Programmes
# ---------------------------------------------------------------------------

class TrainingProgramme(TimestampedModel):
    DIFFICULTY_CHOICES = [
        ('beginner', 'Beginner'),
        ('intermediate', 'Intermediate'),
        ('advanced', 'Advanced'),
        ('all_levels', 'All Levels'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    creator = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='marketplace_programmes')
    shop = models.ForeignKey(Shop, null=True, blank=True, on_delete=models.SET_NULL, related_name='programmes')
    title = models.CharField(max_length=200)
    description = models.TextField(blank=True)
    cover_image = CloudinaryField('image', folder='marketplace/covers', blank=True, null=True)
    cover_image_url = models.URLField(blank=True)
    trailer_video_url = models.URLField(blank=True)
    category = models.CharField(max_length=50)
    difficulty = models.CharField(max_length=15, choices=DIFFICULTY_CHOICES, default='all_levels')
    fitness_goals = models.JSONField(default=list)       # ['weight_loss', 'muscle_gain', ...]
    duration_weeks = models.IntegerField(default=8)
    sessions_per_week = models.IntegerField(default=3)
    rest_days_pattern = models.JSONField(default=list)   # [0, 6]
    equipment_list = models.JSONField(default=list)      # ['resistance bands', 'dumbbells', ...]
    prerequisites = models.TextField(blank=True)
    content_rating = models.CharField(
        max_length=10, choices=CONTENT_RATING_CHOICES, default=CONTENT_RATING_DEFAULT,
    )
    # Structured activity schedule: [{week, day, time_of_day, duration_min, activity:{...}}, ...]
    schedule = models.JSONField(default=list)
    # Default notification config (creators set defaults; subscribers can override)
    notification_config = models.JSONField(default=dict)  # {remind_30min, remind_15min, custom_msg}
    price_artifacts = models.JSONField(default=dict)
    is_published = models.BooleanField(default=True)
    is_draft = models.BooleanField(default=False)
    purchase_count = models.IntegerField(default=0)

    class Meta:
        db_table = 'marketplace_programme'
        indexes = [
            models.Index(fields=['creator']),
            models.Index(fields=['shop']),
            models.Index(fields=['category']),
            models.Index(fields=['is_published', '-purchase_count']),
        ]


class TrainingProgrammePurchase(TimestampedModel):
    programme = models.ForeignKey(TrainingProgramme, on_delete=models.CASCADE, related_name='purchases')
    buyer = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='programme_purchases')
    tx_id = models.CharField(max_length=100, blank=True)
    # Subscriber-level notification preferences (overrides programme defaults)
    notification_config = models.JSONField(default=dict)  # {remind_30min, remind_15min, custom_msg}

    class Meta:
        db_table = 'marketplace_programme_purchase'
        unique_together = ('programme', 'buyer')


class TrainingProgrammeReview(TimestampedModel):
    purchase = models.OneToOneField(TrainingProgrammePurchase, on_delete=models.CASCADE, related_name='review')
    buyer = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='programme_reviews')
    programme = models.ForeignKey(TrainingProgramme, on_delete=models.CASCADE, related_name='reviews_list')
    rating = models.IntegerField()
    body = models.TextField(blank=True, max_length=500)

    class Meta:
        db_table = 'marketplace_programme_review'
        unique_together = ('purchase', 'buyer')


class ProgrammeActivityProgress(TimestampedModel):
    """Tracks subscriber progress on individual activities within a programme."""
    STATUS_CHOICES = [
        ('pending', 'Pending'),
        ('in_progress', 'In Progress'),
        ('completed', 'Completed'),
        ('skipped', 'Skipped'),
    ]
    purchase = models.ForeignKey(TrainingProgrammePurchase, on_delete=models.CASCADE, related_name='activity_progress')
    activity_key = models.CharField(max_length=50)   # e.g., "w1_d3_morning_0" (week/day/slot/index)
    status = models.CharField(max_length=15, choices=STATUS_CHOICES, default='pending')
    completed_at = models.DateTimeField(null=True, blank=True)
    notes = models.TextField(blank=True)

    class Meta:
        db_table = 'marketplace_programme_activity_progress'
        unique_together = ('purchase', 'activity_key')
        indexes = [
            models.Index(fields=['purchase', 'status']),
        ]


# ---------------------------------------------------------------------------
# Products
# ---------------------------------------------------------------------------

class Product(TimestampedModel):
    CATEGORIES = [
        ('supplement', 'Supplement'),
        ('equipment', 'Equipment'),
        ('gear', 'Gear'),
        ('apparel', 'Apparel'),
        ('book', 'Book / Guide'),
        ('digital', 'Digital Product'),
        ('other', 'Other'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    name = models.CharField(max_length=200)
    brand = models.CharField(max_length=100)
    description = models.TextField(blank=True)
    highlights = models.JSONField(default=list)   # bullet-point feature list
    category = models.CharField(max_length=20, choices=CATEGORIES, default='supplement')
    cover_image = CloudinaryField('image', folder='marketplace/products', blank=True, null=True)
    image_url = models.URLField(blank=True)       # fallback / old data
    gallery_urls = models.JSONField(default=list)  # additional images
    content_rating = models.CharField(
        max_length=10, choices=CONTENT_RATING_CHOICES, default=CONTENT_RATING_DEFAULT,
    )
    variants = models.JSONField(default=list)      # [{size, color, sku, price_display}, ...]
    barcode = models.CharField(max_length=64, blank=True, db_index=True)
    affiliate_url = models.URLField()
    price_display = models.CharField(max_length=50, blank=True)
    shop = models.ForeignKey(Shop, null=True, blank=True, on_delete=models.SET_NULL, related_name='products')
    recommended_by = models.ForeignKey('profiles.Profile', null=True, blank=True,
        on_delete=models.SET_NULL, related_name='recommended_products')
    is_active = models.BooleanField(default=True)
    click_count = models.IntegerField(default=0)
    average_rating = models.FloatField(default=0.0)
    review_count = models.PositiveIntegerField(default=0)
    stock_quantity = models.PositiveIntegerField(default=0)
    stock_tracking_enabled = models.BooleanField(default=False)
    # Fulfillment: allowed modes subset of digital|pickup|delivery (+ details).
    # Delivery availability depends on store coverage (see fulfillment_details).
    delivery_modes = models.JSONField(default=list, blank=True)
    fulfillment_details = models.JSONField(default=dict, blank=True)
    supplement_registration_number = models.CharField(max_length=100, blank=True)
    supplement_registration_expiry = models.DateField(null=True, blank=True)
    supplement_claims_reviewed = models.BooleanField(default=False)
    supplement_label_url = models.URLField(blank=True)

    class Meta:
        db_table = 'marketplace_product'
        indexes = [
            models.Index(fields=['category']),
            models.Index(fields=['shop']),
            models.Index(fields=['is_active']),
        ]


class InventoryAdjustment(TimestampedModel):
    """Audited stock change made by an authorised shop operator."""

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    product = models.ForeignKey(Product, on_delete=models.CASCADE, related_name='inventory_adjustments')
    shop = models.ForeignKey(Shop, on_delete=models.CASCADE, related_name='inventory_adjustments')
    actor = models.ForeignKey('profiles.Profile', on_delete=models.PROTECT, related_name='inventory_adjustments')
    previous_quantity = models.PositiveIntegerField()
    quantity = models.PositiveIntegerField()
    delta = models.IntegerField()
    reason = models.CharField(max_length=200, blank=True)

    class Meta:
        db_table = 'marketplace_inventory_adjustment'
        indexes = [
            models.Index(fields=['shop', '-created_at']),
            models.Index(fields=['product', '-created_at']),
        ]


class InventoryImportBatch(TimestampedModel):
    """One uploaded stock sheet, previewed before it is applied.

    The file is parsed once into ``InventoryImportRow`` rows. The preview is
    what the operator reviews; ``confirm`` applies that exact stored batch, so
    what was reviewed is what is applied even if the file changes on disk.
    Nothing touches stock until the batch is applied, and an applied batch is
    terminal (re-confirming is a conflict, not a double adjustment).
    """

    STATUS_CHOICES = [
        ('preview', 'Preview'),
        ('applied', 'Applied'),
        ('failed', 'Failed'),
        ('cancelled', 'Cancelled'),
    ]
    MODE_CHOICES = [
        ('absolute', 'Set stock to'),
        ('delta', 'Adjust by'),
    ]
    SOURCE_FORMATS = [
        ('csv', 'CSV'),
        ('xlsx', 'Excel (XLSX)'),
        ('pdf', 'PDF'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    shop = models.ForeignKey(Shop, on_delete=models.CASCADE, related_name='inventory_imports')
    actor = models.ForeignKey('profiles.Profile', on_delete=models.PROTECT,
                              related_name='inventory_imports')
    source_filename = models.CharField(max_length=255)
    source_format = models.CharField(max_length=10, choices=SOURCE_FORMATS)
    default_mode = models.CharField(max_length=10, choices=MODE_CHOICES, default='absolute')
    status = models.CharField(max_length=12, choices=STATUS_CHOICES, default='preview')
    summary = models.JSONField(default=dict)
    applied_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'marketplace_inventory_import_batch'
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['shop', '-created_at']),
            models.Index(fields=['shop', 'status']),
        ]

    def __str__(self):
        return f'Inventory import {self.source_filename} ({self.status})'


class InventoryImportRow(TimestampedModel):
    """One parsed line of an import batch, with its match and preview result.

    ``error`` is the reason the row will be skipped: unknown product, ambiguous
    name, malformed quantity, or a delta that would drive stock negative. The
    preview stores the computed ``previous_quantity``/``resulting_quantity`` so
    the operator sees exactly what confirm will do.
    """

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    batch = models.ForeignKey(InventoryImportBatch, on_delete=models.CASCADE, related_name='rows')
    line_number = models.PositiveIntegerField()
    raw = models.JSONField(default=dict)
    barcode = models.CharField(max_length=64, blank=True)
    name = models.CharField(max_length=200, blank=True)
    mode = models.CharField(max_length=10, choices=InventoryImportBatch.MODE_CHOICES,
                            default='absolute')
    quantity = models.IntegerField(null=True, blank=True)
    matched_product = models.ForeignKey(Product, null=True, blank=True,
                                       on_delete=models.SET_NULL, related_name='+')
    previous_quantity = models.IntegerField(null=True, blank=True)
    resulting_quantity = models.IntegerField(null=True, blank=True)
    error = models.CharField(max_length=300, blank=True)

    class Meta:
        db_table = 'marketplace_inventory_import_row'
        ordering = ['line_number']
        indexes = [
            models.Index(fields=['batch', 'line_number']),
        ]

    def __str__(self):
        return f'Import row {self.line_number} ({self.error or "ok"})'


class StockTransfer(TimestampedModel):
    """Stock moved between two shops, with both sides audited.

    Only a profile that manages *both* shops may create one today. That is the
    multi-branch operator case; a transfer between different owners would need
    an offer/accept flow, which the ``status`` field leaves room for but does
    not pretend to implement.

    Gyms and pickup stations are deliberately not transfer targets: neither
    holds product inventory, so moving stock to one would move nothing real.
    """

    STATUS_CHOICES = [
        ('completed', 'Completed'),
        ('cancelled', 'Cancelled'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    from_shop = models.ForeignKey(Shop, on_delete=models.CASCADE, related_name='stock_transfers_out')
    to_shop = models.ForeignKey(Shop, on_delete=models.CASCADE, related_name='stock_transfers_in')
    requested_by = models.ForeignKey('profiles.Profile', on_delete=models.PROTECT,
                                     related_name='stock_transfers')
    status = models.CharField(max_length=12, choices=STATUS_CHOICES, default='completed')
    notes = models.CharField(max_length=200, blank=True)

    class Meta:
        db_table = 'marketplace_stock_transfer'
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['from_shop', '-created_at'], name='mkt_stocktrans_from_idx'),
            models.Index(fields=['to_shop', '-created_at'], name='mkt_stocktrans_to_idx'),
        ]

    def __str__(self):
        return f'Stock transfer {self.from_shop_id} → {self.to_shop_id} ({self.status})'


class StockTransferItem(TimestampedModel):
    """One product line of a transfer, with both sides' before/after counts."""

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    transfer = models.ForeignKey(StockTransfer, on_delete=models.CASCADE, related_name='items')
    source_product = models.ForeignKey(Product, on_delete=models.PROTECT,
                                      related_name='stock_transfers_out')
    destination_product = models.ForeignKey(Product, on_delete=models.PROTECT,
                                            related_name='stock_transfers_in')
    quantity = models.PositiveIntegerField()
    source_previous = models.PositiveIntegerField()
    source_resulting = models.PositiveIntegerField()
    destination_previous = models.PositiveIntegerField()
    destination_resulting = models.PositiveIntegerField()

    class Meta:
        db_table = 'marketplace_stock_transfer_item'


class ProductReview(TimestampedModel):
    """One review from a buyer for each purchased product line."""
    purchase = models.OneToOneField('OrderItem', on_delete=models.CASCADE, related_name='product_review')
    buyer = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='product_reviews')
    product = models.ForeignKey(Product, on_delete=models.CASCADE, related_name='reviews_list')
    rating = models.PositiveSmallIntegerField(validators=[MinValueValidator(1), MaxValueValidator(5)])
    body = models.TextField(blank=True, max_length=500)

    class Meta:
        db_table = 'marketplace_product_review'
        unique_together = ('purchase', 'buyer')


# ---------------------------------------------------------------------------
# Events
# ---------------------------------------------------------------------------

class MarketplaceEvent(TimestampedModel):
    EVENT_TYPES = [
        ('in_person', 'In Person'),
        ('online', 'Online'),
        ('hybrid', 'Hybrid'),
    ]
    RECURRENCE_CHOICES = [
        ('none', 'One-Time'),
        ('daily', 'Daily'),
        ('weekly', 'Weekly'),
        ('monthly', 'Monthly'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    creator = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='created_events')
    shop = models.ForeignKey(Shop, null=True, blank=True, on_delete=models.SET_NULL, related_name='events')
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='events')
    # Community-owned events. A community event is never simultaneously a gym
    # event; see the constraint below. Events with neither owner keep working.
    community = models.ForeignKey(
        'messaging.Conversation', null=True, blank=True,
        on_delete=models.SET_NULL, related_name='events',
    )
    title = models.CharField(max_length=200)
    description = models.TextField(blank=True)
    cover_image = CloudinaryField('image', folder='marketplace/events', blank=True, null=True)
    cover_image_url = models.URLField(blank=True)
    promo_video_url = models.URLField(blank=True)
    gallery_urls = models.JSONField(default=list)
    event_type = models.CharField(max_length=15, choices=EVENT_TYPES, default='in_person')
    location = models.CharField(max_length=300, blank=True)
    location_lat = models.FloatField(null=True, blank=True)
    location_lng = models.FloatField(null=True, blank=True)
    online_url = models.URLField(blank=True)
    start_datetime = models.DateTimeField()
    end_datetime = models.DateTimeField()
    timezone = models.CharField(max_length=60, default='UTC')
    recurrence = models.CharField(max_length=10, choices=RECURRENCE_CHOICES, default='none')
    agenda = models.JSONField(default=list)   # [{time, title, description, speaker}, ...]
    capacity = models.IntegerField(default=0)  # 0 = unlimited
    ticket_tiers = models.JSONField(default=list)  # [{name, price_artifacts, capacity, description}, ...]
    ticket_price_artifacts = models.JSONField(default=dict)
    # Gym-owned event price split: applied on join when the buyer is (not) a
    # gym member. Both empty = free. Legacy ticket price still applies to
    # non-gym events.
    member_price_artifacts = models.JSONField(null=True, blank=True)
    non_member_price_artifacts = models.JSONField(null=True, blank=True)
    # Optional live session attached to the event (e.g. "Gym live @ 6pm during
    # the open house"). Navigation only — the event remains the source of truth.
    linked_live = models.ForeignKey(
        'lives.BuddyLive', null=True, blank=True,
        on_delete=models.SET_NULL, related_name='linked_events',
    )
    # Visibility ladder for gym-attached events:
    #   public      — discoverable on the gym's public page and the marketplace roll
    #   gym_members — only active members of the attached gym (and gym owners) see it
    #   hidden      — only the gym's owners/co-owners see it (work-in-progress drafts)
    VISIBILITY_CHOICES = [
        ('public', 'Public'),
        ('gym_members', 'Gym members only'),
        ('hidden', 'Hidden'),
    ]
    visibility = models.CharField(max_length=15, choices=VISIBILITY_CHOICES, default='public')
    is_free = models.BooleanField(default=True)
    early_bird_enabled = models.BooleanField(default=False)
    early_bird_deadline = models.DateTimeField(null=True, blank=True)
    early_bird_price_artifacts = models.JSONField(default=dict)
    cancellation_policy = models.TextField(blank=True)
    is_published = models.BooleanField(default=True)
    is_draft = models.BooleanField(default=False)
    is_cancelled = models.BooleanField(default=False)
    attendee_count = models.IntegerField(default=0)
    tags = models.JSONField(default=list)
    category = models.CharField(max_length=50, choices=EVENT_CATEGORIES_CHOICES, blank=True)
    content_rating = models.CharField(
        max_length=10, choices=CONTENT_RATING_CHOICES, default=CONTENT_RATING_DEFAULT,
    )

    class Meta:
        db_table = 'marketplace_event'
        ordering = ['start_datetime']
        indexes = [
            models.Index(fields=['creator']),
            models.Index(fields=['shop']),
            models.Index(fields=['gym']),
            models.Index(fields=['community']),
            models.Index(fields=['start_datetime', 'is_published']),
        ]
        constraints = [
            models.CheckConstraint(
                condition=~(
                    models.Q(gym__isnull=False) & models.Q(community__isnull=False)
                ),
                name='mkt_event_not_both_gym_and_community',
            ),
        ]

    def __str__(self):
        return self.title


class EventTicket(TimestampedModel):
    STATUS_CHOICES = [
        ('active', 'Active'),
        ('cancelled', 'Cancelled'),
        ('refunded', 'Refunded'),
        ('used', 'Used'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    event = models.ForeignKey(MarketplaceEvent, on_delete=models.CASCADE, related_name='tickets')
    holder = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='event_tickets')
    ticket_code = models.UUIDField(default=uuid4, unique=True, editable=False)
    tier = models.CharField(max_length=50, default='Standard')
    price_paid_artifacts = models.JSONField(default=dict)
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='active')
    is_checked_in = models.BooleanField(default=False)
    checked_in_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'marketplace_event_ticket'
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['holder']),
            models.Index(fields=['event', 'holder']),
            models.Index(fields=['ticket_code']),
        ]

    def __str__(self):
        return f'Ticket {self.ticket_code} for {self.event.title}'


# A ticket in one of these states represents a sale that stands. A cancelled or
# refunded ticket does not: the attendee has no right to be at the door, so
# every "sold"/"checked in" count an organiser sees excludes them.
SOLD_TICKET_STATUSES = ('active', 'used')


class EventReminder(TimestampedModel):
    """A user's reminder preference for an event (minutes before start).

    Mirrors ``lives.LiveRSVP.reminder_minutes``: 0 = no reminder. Rows are
    deleted when the user opts out instead of storing 0 forever, so the
    sweep only ever sees live preferences.
    """

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    event = models.ForeignKey(MarketplaceEvent, on_delete=models.CASCADE, related_name='reminders')
    user = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='event_reminders')
    reminder_minutes = models.PositiveIntegerField(default=30)
    reminder_sent = models.JSONField(default=list)

    class Meta:
        db_table = 'marketplace_event_reminder'
        unique_together = ('event', 'user')
        indexes = [
            models.Index(fields=['event']),
            models.Index(fields=['user']),
        ]

    def __str__(self):
        return f'{self.user.username} reminded {self.reminder_minutes}m before {self.event.title}'


# ---------------------------------------------------------------------------
# Event carousel media
# ---------------------------------------------------------------------------

class EventMedia(TimestampedModel):
    MEDIA_TYPES = [
        ('image', 'Image'),
        ('video', 'Video'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    event = models.ForeignKey(MarketplaceEvent, on_delete=models.CASCADE, related_name='media')
    media_type = models.CharField(max_length=10, choices=MEDIA_TYPES)
    file = CloudinaryField('file', folder='marketplace/events/media', blank=True, null=True)
    url = models.URLField(blank=True)
    thumbnail_url = models.URLField(blank=True)
    alt_text = models.CharField(max_length=200, blank=True)
    sort_order = models.IntegerField(default=0)

    class Meta:
        db_table = 'marketplace_event_media'
        ordering = ['sort_order', '-created_at']
        indexes = [
            models.Index(fields=['event', 'sort_order']),
        ]

    def __str__(self):
        return f'{self.media_type} for {self.event.title}'


# ---------------------------------------------------------------------------
# Discount codes
# ---------------------------------------------------------------------------

class DiscountCode(TimestampedModel):
    DISCOUNT_TYPES = [
        ('percentage', 'Percentage'),
        ('fixed_artifacts', 'Fixed Artifacts'),
    ]
    CODE_TYPES = [
        ('text', 'Text Code'),
        ('qr', 'QR Code'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    creator = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='discount_codes')
    code = models.CharField(max_length=50, unique=True)
    discount_type = models.CharField(max_length=20, choices=DISCOUNT_TYPES, default='percentage')
    discount_pct = models.IntegerField(default=0)
    discount_artifacts = models.JSONField(default=dict)
    code_type = models.CharField(max_length=10, choices=CODE_TYPES, default='text')
    qr_code = models.TextField(blank=True)
    description = models.TextField(blank=True, max_length=500)
    campaign = models.CharField(max_length=100, blank=True)
    valid_from = models.DateTimeField(null=True, blank=True)
    valid_until = models.DateTimeField(null=True, blank=True)
    usage_limit = models.IntegerField(default=0)
    max_uses_per_user = models.IntegerField(default=0)
    times_used = models.IntegerField(default=0)
    min_purchase_artifacts = models.JSONField(default=dict)
    is_active = models.BooleanField(default=True)
    is_retired = models.BooleanField(default=False)
    retired_at = models.DateTimeField(null=True, blank=True)
    retired_reason = models.CharField(max_length=200, blank=True)
    share_count = models.IntegerField(default=0)

    class Meta:
        db_table = 'marketplace_discount_code'
        indexes = [
            models.Index(fields=['code']),
            models.Index(fields=['creator']),
            models.Index(fields=['campaign']),
            models.Index(fields=['valid_until']),
        ]

    def __str__(self):
        return self.code


class DiscountUsage(TimestampedModel):
    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    discount = models.ForeignKey(DiscountCode, on_delete=models.CASCADE, related_name='usages')
    user = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='discount_usages')
    cart = models.ForeignKey('Cart', null=True, blank=True, on_delete=models.SET_NULL, related_name='discount_usages')
    order_artifacts = models.JSONField(default=dict)
    discount_pct_applied = models.IntegerField(default=0)
    discount_artifacts_applied = models.JSONField(default=dict)
    savings_artifacts = models.JSONField(default=dict)
    savings_usd = models.DecimalField(max_digits=10, decimal_places=2, default=0)
    was_successful = models.BooleanField(default=True)

    class Meta:
        db_table = 'marketplace_discount_usage'
        indexes = [
            models.Index(fields=['discount']),
            models.Index(fields=['user']),
            models.Index(fields=['created_at']),
        ]

    def __str__(self):
        return f'{self.discount.code} - {self.user.display_name}'


class Cart(TimestampedModel):
    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    buyer = models.OneToOneField('profiles.Profile', on_delete=models.CASCADE, related_name='marketplace_cart')
    discount_code = models.ForeignKey(DiscountCode, null=True, blank=True, on_delete=models.SET_NULL)

    class Meta:
        db_table = 'marketplace_cart'


class CartItem(TimestampedModel):
    ITEM_TYPES = [
        ('meal_plan', 'Meal Plan'),
        ('programme', 'Training Programme'),
        ('product', 'Product'),
        ('event_ticket', 'Event Ticket'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    cart = models.ForeignKey(Cart, on_delete=models.CASCADE, related_name='items')
    item_type = models.CharField(max_length=20, choices=ITEM_TYPES)

    # Target item foreign keys
    meal_plan = models.ForeignKey(MealPlan, null=True, blank=True, on_delete=models.CASCADE)
    programme = models.ForeignKey(TrainingProgramme, null=True, blank=True, on_delete=models.CASCADE)
    product = models.ForeignKey(Product, null=True, blank=True, on_delete=models.CASCADE)
    event = models.ForeignKey(MarketplaceEvent, null=True, blank=True, on_delete=models.CASCADE)

    quantity = models.IntegerField(default=1)
    # Variant info, e.g. {'tier': 'VIP'} for event tickets.
    meta = models.JSONField(default=dict, blank=True)

    class Meta:
        db_table = 'marketplace_cart_item'
        unique_together = ('cart', 'item_type', 'meal_plan', 'programme', 'product', 'event', 'meta')


# ---------------------------------------------------------------------------
# Fulfillment logistics: pickup stations, delivery couriers, applications
# ---------------------------------------------------------------------------

# One status vocabulary for every "apply, then staff review" flow in the app.
# Deliberately identical to ShopVerificationApplication.STATUS_CHOICES so staff
# only ever learn one set of states; test_fulfillment_models.py asserts the two
# stay in lockstep.
APPLICATION_STATUS_CHOICES = [
    ('draft', 'Draft'),
    ('submitted', 'Submitted'),
    ('under_review', 'Under Review'),
    ('approved', 'Approved'),
    ('rejected', 'Rejected'),
    ('more_info_needed', 'More Info Needed'),
]

# The complete set of vehicles a courier may ride or drive. Both
# DeliveryPersonnel (the vetted, assignable record) and
# DeliveryPersonnelApplication (the applicant's claim) point at this list so the
# two can never drift.
DELIVERY_VEHICLE_TYPES = [
    ('bike', 'Bicycle'),
    ('motorbike', 'Motorbike'),
    ('tuktuk', 'Tuk-tuk'),
    ('car', 'Car'),
    ('pickup', 'Pickup Truck'),
    ('lorry', 'Lorry / Truck'),
]


class PickupStation(TimestampedModel):
    """A physical place a buyer collects a pickup order from.

    Shops *and* gyms can both operate stations, so ownership is polymorphic:
    exactly one of ``shop`` / ``gym`` must be set. That invariant is a database
    CHECK rather than a Python ``clean()`` — ``objects.create()``, raw SQL and
    bulk imports all go through it.

    ``name`` is deliberately NOT unique: unrelated shops legitimately share a
    building ("Level 2, Westlands Mall"), so identity comes from the owner, not
    the label.
    """

    OWNER_TYPE_CHOICES = [
        ('shop', 'Shop'),
        ('gym', 'Gym'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    name = models.CharField(max_length=120)
    description = models.TextField(blank=True)
    address = models.TextField(blank=True)
    city = models.CharField(max_length=100, blank=True)
    country = models.CharField(max_length=100, blank=True)
    latitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    longitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    opening_hours = models.JSONField(default=dict)    # {monday: {open: '08:00', close: '20:00'}}
    phone = models.CharField(max_length=30, blank=True)
    instructions = models.TextField(blank=True)        # "buzz 4B at the east gate"
    is_active = models.BooleanField(default=True)
    is_primary = models.BooleanField(default=False)
    # Denormalised owner discriminator, kept in sync by save()/clean() so the
    # station list can be filtered without a JOIN or a polymorphic dispatch.
    owner_type = models.CharField(max_length=10, choices=OWNER_TYPE_CHOICES, blank=True)

    shop = models.ForeignKey(Shop, null=True, blank=True, on_delete=models.SET_NULL,
                             related_name='pickup_stations')
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL,
                            related_name='pickup_stations')

    class Meta:
        db_table = 'marketplace_pickup_station'
        constraints = [
            # Exactly one owner. A station with neither has nobody accountable
            # when a parcel goes missing; one with both makes it ambiguous whose
            # inventory is being handed over.
            models.CheckConstraint(
                check=Q(shop__isnull=False, gym__isnull=True) | Q(shop__isnull=True, gym__isnull=False),
                name='mkt_pickstation_one_owner',
            ),
            # "At most one primary station per owner" is a cross-row rule, which a
            # CHECK constraint cannot express (each CHECK sees one row only) —
            # partial unique indexes can. SQL treats NULLs as distinct, so
            # gym-owned primaries don't collide with shop-owned ones, which is
            # exactly the intent.
            models.UniqueConstraint(fields=['shop'], condition=Q(is_primary=True),
                                    name='mkt_pickstation_pri_shop_uniq'),
            models.UniqueConstraint(fields=['gym'], condition=Q(is_primary=True),
                                    name='mkt_pickstation_pri_gym_uniq'),
        ]
        indexes = [
            # Mirrors gyms.VenueLocation's geo index: "active stations near me".
            models.Index(fields=['is_active', 'latitude', 'longitude'],
                         name='mkt_pickstation_geo_idx'),
        ]

    def __str__(self):
        return self.name

    def clean(self):
        if self.shop_id and self.gym_id:
            raise ValidationError({'gym': 'A station belongs to a shop OR a gym, not both.'})
        if not self.shop_id and not self.gym_id:
            raise ValidationError({'shop': 'A station needs either a shop or a gym owner.'})
        expected = 'shop' if self.shop_id else 'gym'
        if self.owner_type and self.owner_type != expected:
            raise ValidationError({'owner_type': f'owner_type must be {expected!r} for this station.'})
        self.owner_type = expected

    def save(self, *args, **kwargs):
        if not self.owner_type:
            if self.shop_id and not self.gym_id:
                self.owner_type = 'shop'
            elif self.gym_id and not self.shop_id:
                self.owner_type = 'gym'
        super().save(*args, **kwargs)


class StationApplication(TimestampedModel):
    """A shop or gym applying to become a pickup / delivery station.

    Mirrors ShopVerificationApplication: the applicant fills in the form, staff
    move it through the status vocabulary in a review PATCH, and approval is
    what eventually creates the PickupStation itself.
    """

    STATUS_CHOICES = APPLICATION_STATUS_CHOICES

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    shop = models.ForeignKey(Shop, null=True, blank=True, on_delete=models.SET_NULL,
                             related_name='station_applications')
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL,
                            related_name='station_applications')
    submitted_by = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE,
                                     related_name='station_applications')
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='draft')

    # Business + site details
    # The station name the applicant asked for (e.g. gym creation's
    # pickup_station.name). Approval uses it as the PickupStation's name.
    station_name = models.CharField(max_length=120, blank=True)
    business_registration_number = models.CharField(max_length=100, blank=True)
    contact_phone = models.CharField(max_length=30, blank=True)
    address = models.TextField(blank=True)
    city = models.CharField(max_length=100, blank=True)
    country = models.CharField(max_length=100, blank=True)
    latitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    longitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    opening_hours = models.JSONField(default=dict)    # {monday: {open, close}}
    documents = models.JSONField(default=list)        # [{url, label}, ...]

    # Policy agreement
    agreed_to_policy = models.BooleanField(default=False)
    agreed_at = models.DateTimeField(null=True, blank=True)

    # Review fields
    reviewed_by = models.ForeignKey('profiles.Profile', null=True, blank=True,
                                   on_delete=models.SET_NULL,
                                   related_name='reviewed_station_applications')
    reviewed_at = models.DateTimeField(null=True, blank=True)
    reviewer_notes = models.TextField(blank=True)
    rejection_reason = models.TextField(blank=True)

    class Meta:
        db_table = 'marketplace_station_application'
        ordering = ['-created_at']
        constraints = [
            models.CheckConstraint(
                check=Q(shop__isnull=False, gym__isnull=True) | Q(shop__isnull=True, gym__isnull=False),
                name='mkt_stationapp_one_owner',
            ),
        ]
        indexes = [
            models.Index(fields=['status', '-created_at'], name='mkt_stationapp_status_idx'),
        ]

    def __str__(self):
        owner = self.shop.name if self.shop_id else (self.gym.name if self.gym_id else '—')
        return f'Station application: {owner} ({self.status})'


class DeliveryPersonnel(TimestampedModel):
    """A vetted courier who can be assigned to deliver an order.

    Created from an approved DeliveryPersonnelApplication — one row per person,
    hence the OneToOne. ``service_zones`` are free-text area names so new
    neighbourhoods do not need a migration.

    ``commission_rate`` is the *displayed* share of an order's artifacts that the
    courier dashboard estimates for a completed delivery. It is not money:
    nothing in the wallet ledger pays it out, and it is read only by the
    informational earnings endpoint. It lives on the row (rather than in a
    settings constant) so it can be negotiated per courier, and it is a
    fraction — ``0.15`` means 15% — with ``0 <= rate <= 1`` enforced by a
    database CHECK as well as the validators.
    """

    VEHICLE_TYPE_CHOICES = DELIVERY_VEHICLE_TYPES

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    profile = models.OneToOneField('profiles.Profile', on_delete=models.CASCADE,
                                  related_name='delivery_personnel')
    vehicle_type = models.CharField(max_length=10, choices=VEHICLE_TYPE_CHOICES, default='bike')
    service_zones = models.JSONField(default=list)   # ['Westlands', 'Kilimani', ...]
    is_active = models.BooleanField(default=True)
    rating = models.DecimalField(max_digits=3, decimal_places=2, null=True, blank=True)
    commission_rate = models.DecimalField(
        max_digits=4, decimal_places=2, default=Decimal('0.15'),
        validators=[MinValueValidator(Decimal('0')), MaxValueValidator(Decimal('1'))],
    )
    bio = models.TextField(blank=True)

    class Meta:
        db_table = 'marketplace_delivery_personnel'
        constraints = [
            # max_digits=4 / decimal_places=2 admits 99.99, so the upper bound is
            # a genuine constraint rather than something the column width implies.
            models.CheckConstraint(
                check=Q(commission_rate__gte=Decimal('0')) & Q(commission_rate__lte=Decimal('1')),
                name='mkt_deliverypers_commission_rate_range',
            ),
        ]
        indexes = [
            models.Index(fields=['is_active', 'vehicle_type'], name='mkt_deliverypers_active_idx'),
        ]

    def __str__(self):
        return f'Courier: {self.profile.display_name} ({self.vehicle_type})'


class DeliveryPersonnelApplication(TimestampedModel):
    """A user applying to be approved as delivery personnel."""

    STATUS_CHOICES = APPLICATION_STATUS_CHOICES
    VEHICLE_TYPE_CHOICES = DELIVERY_VEHICLE_TYPES

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    profile = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE,
                                related_name='delivery_personnel_applications')
    vehicle_type = models.CharField(max_length=10, choices=VEHICLE_TYPE_CHOICES, default='bike')
    service_zones = models.JSONField(default=list)   # ['Westlands', 'Kilimani', ...]
    id_document_url = models.URLField(blank=True)
    licence_document_url = models.URLField(blank=True)
    phone = models.CharField(max_length=30, blank=True)
    bio = models.TextField(blank=True)
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='draft')

    # Review fields
    reviewed_by = models.ForeignKey('profiles.Profile', null=True, blank=True,
                                   on_delete=models.SET_NULL,
                                   related_name='reviewed_delivery_personnel_applications')
    reviewed_at = models.DateTimeField(null=True, blank=True)
    reviewer_notes = models.TextField(blank=True)
    rejection_reason = models.TextField(blank=True)

    class Meta:
        db_table = 'marketplace_delivery_personnel_application'
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['status', '-created_at'], name='mkt_delapp_status_idx'),
        ]

    def __str__(self):
        return f'Delivery application: {self.profile.display_name} ({self.status})'


class EventOrganiserApplication(TimestampedModel):
    """A profile applying for the right to create events.

    Separate from shop/gym verification on purpose: operating a storefront or
    a gym says nothing about running an event, and an organiser may be an
    individual with neither. Approval is what ``creator_gates.event_gate``
    checks, so the status field is the single source of truth.

    A shop or gym may be named as the organising entity, but it is optional --
    the applicant is always the profile, and the profile is who is reviewed.
    """

    STATUS_CHOICES = APPLICATION_STATUS_CHOICES
    ORG_TYPE_CHOICES = [
        ('individual', 'Individual'),
        ('shop', 'Shop / Business'),
        ('gym', 'Gym'),
        ('company', 'Company / Organisation'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE,
        related_name='event_organiser_applications',
    )
    org_type = models.CharField(max_length=12, choices=ORG_TYPE_CHOICES, default='individual')
    shop = models.ForeignKey(Shop, null=True, blank=True, on_delete=models.SET_NULL,
                             related_name='event_organiser_applications')
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL,
                            related_name='event_organiser_applications')
    business_name = models.CharField(max_length=200, blank=True)
    business_registration_number = models.CharField(max_length=100, blank=True)
    contact_phone = models.CharField(max_length=30, blank=True)
    city = models.CharField(max_length=100, blank=True)
    country = models.CharField(max_length=100, blank=True)
    website_url = models.URLField(blank=True)
    bio = models.TextField(blank=True)
    documents = models.JSONField(default=list)      # [{url, label}, ...]
    status = models.CharField(
        max_length=20, choices=APPLICATION_STATUS_CHOICES, default='draft',
    )
    agreed_to_policy = models.BooleanField(default=False)
    agreed_at = models.DateTimeField(null=True, blank=True)

    # Review fields
    reviewed_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='reviewed_event_organiser_applications',
    )
    reviewed_at = models.DateTimeField(null=True, blank=True)
    reviewer_notes = models.TextField(blank=True)
    rejection_reason = models.TextField(blank=True)

    class Meta:
        db_table = 'marketplace_event_organiser_application'
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['status', '-created_at'], name='mkt_evtorg_status_idx'),
            models.Index(fields=['profile'], name='mkt_evtorg_profile_idx'),
        ]

    def __str__(self):
        return f'Event organiser application: {self.profile.username} ({self.status})'


# ---------------------------------------------------------------------------
# Orders & fulfillment
# ---------------------------------------------------------------------------

class Order(TimestampedModel):
    """A persisted purchase. Created when checkout completes (or a single item is bought)."""
    STATUS_CHOICES = [
        ('pending', 'Pending'),
        ('paid', 'Paid'),
        ('processing', 'Processing'),
        ('shipped', 'Shipped'),
        ('out_for_delivery', 'Out for Delivery'),
        ('ready_for_pickup', 'Ready for Pickup'),
        ('delivered', 'Delivered'),
        ('completed', 'Completed'),
        ('cancelled', 'Cancelled'),
    ]
    FULFILLMENT_CHOICES = [
        ('digital', 'Digital / Instant'),
        ('pickup', 'Pickup'),
        ('delivery', 'Delivery'),
    ]
    # Real money is opt-in: 'artifacts' is the historical settlement path and
    # stays first so existing orders read correctly.
    PAYMENT_METHOD_CHOICES = [
        ('artifacts', 'Artifacts (in-app)'),
        ('mpesa', 'M-Pesa'),
        ('card', 'Card'),
    ]
    PAYMENT_STATUS_CHOICES = [
        ('unpaid', 'Unpaid'),
        ('pending', 'Pending'),
        ('paid', 'Paid'),
        ('failed', 'Failed'),
        ('refunded', 'Refunded'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    buyer = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='orders')
    order_number = models.CharField(max_length=40, unique=True)
    fulfillment_type = models.CharField(max_length=10, choices=FULFILLMENT_CHOICES, default='digital')
    delivery_address = models.JSONField(default=dict)   # {line1, line2, city, postal_code, country, phone, notes}
    pickup_details = models.JSONField(default=dict)     # {venue, location, instructions}
    # Physical logistics. Both are nullable so historical artifact-only orders
    # migrate untouched; they are only meaningful for pickup/delivery orders.
    pickup_station = models.ForeignKey('PickupStation', null=True, blank=True,
                                       on_delete=models.SET_NULL, related_name='orders')
    delivery_personnel = models.ForeignKey('DeliveryPersonnel', null=True, blank=True,
                                          on_delete=models.SET_NULL, related_name='orders')
    # Real-money settlement. payment_method is nullable (not defaulted to
    # 'artifacts') so "unknown" stays distinguishable from "paid with artifacts".
    payment_method = models.CharField(max_length=10, choices=PAYMENT_METHOD_CHOICES,
                                      null=True, blank=True)
    payment_status = models.CharField(max_length=10, choices=PAYMENT_STATUS_CHOICES, default='unpaid')
    payment_reference = models.CharField(max_length=120, blank=True)
    payment_provider = models.CharField(max_length=40, blank=True)
    # Artifact ledger (original totals -> discounts -> final paid)
    items_total_artifacts = models.JSONField(default=dict)
    discount_artifacts = models.JSONField(default=dict)
    total_artifacts = models.JSONField(default=dict)
    spent_usd = models.DecimalField(max_digits=10, decimal_places=2, default=0)
    discount_code = models.ForeignKey(DiscountCode, null=True, blank=True, on_delete=models.SET_NULL)
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='paid')
    status_history = models.JSONField(default=list)     # [{status, at, note}]
    paid_at = models.DateTimeField(null=True, blank=True)
    # Set once the purchases/tickets/stock/creator credits for this order have
    # been granted. Real-money orders provision at settlement, not checkout, so
    # this marker is what makes settlement replay-safe.
    entitlements_provisioned_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'marketplace_order'
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['buyer']),
            models.Index(fields=['status']),
            models.Index(fields=['order_number']),
            models.Index(fields=['payment_status'], name='mkt_order_payment_status_idx'),
        ]

    def __str__(self):
        return self.order_number

    def save(self, *args, **kwargs):
        if not self.order_number:
            created = self.created_at or timezone.now()
            self.order_number = f"BU-{created.strftime('%y%m%d')}-{uuid4().hex[:8].upper()}"
        super().save(*args, **kwargs)

    def set_status(self, new_status, note='', commit=True):
        """Transition status and record history. Also touches the fulfillment timeline."""
        self.status = new_status
        entry = {'status': new_status, 'at': self.updated_at.isoformat() if self.updated_at else None, 'note': note}
        history = list(self.status_history)
        history.append(entry)
        self.status_history = history
        if commit:
            self.save(update_fields=['status', 'status_history'])

    @property
    def fulfillment(self):
        """The OrderFulfillment row, or None if the order has none.

        Read-only by design. This used to be ``get_or_create(order=self)``, so
        merely *reading* ``order.fulfillment`` inserted a row — a GET request
        mutated the database, and every caller silently depended on that. Code
        that needs the record to exist must now create it explicitly, e.g.
        ``OrderFulfillment.objects.get_or_create(order=order)[0]``.
        """
        try:
            return self.fulfillment_record
        except OrderFulfillment.DoesNotExist:
            return None


# ---------------------------------------------------------------------------
# Courier-facing order vocabulary
# ---------------------------------------------------------------------------
# `Order.status` is a shared vocabulary: sellers pack, couriers ride, buyers
# confirm. The courier map below is *narrower* than what a seller may do (see
# `ORDER_TRANSITIONS_BY_FULFILLMENT` in views.py) in two ways.
#
#   1. It omits most of what a seller can do. A courier is on the road, not in
#      the warehouse. They pick an order up ("out_for_delivery") and drop it off
#      ("delivered"); they do not decide that a payment cleared, that a parcel
#      was packed, or that an order is cancelled or completed.
#   2. It adds exactly one move, which is the only backward edge in the whole
#      system: `out_for_delivery -> processing`, the parcel that could not be
#      handed over going back to the shop, where it legitimately restarts. It
#      terminates in a state the seller owns.
COURIER_TRANSITIONS = {
    'processing': ('out_for_delivery',),
    'shipped': ('out_for_delivery',),
    'out_for_delivery': ('delivered', 'processing'),
}

# The courier's own vocabulary, projected out of `Order.status`. A courier app
# branches on what to *do* — wait for the shop, collect the parcel, deliver it,
# it's done — which the shared seller/buyer status does not say.
COURIER_FULFILLMENT_STATUS = {
    'pending': 'awaiting_payment',
    'paid': 'awaiting_shop',
    'processing': 'ready_to_collect',
    'shipped': 'ready_to_collect',
    'out_for_delivery': 'out_for_delivery',
    'delivered': 'delivered',
    'completed': 'completed',
    'cancelled': 'cancelled',
}


class OrderItem(TimestampedModel):
    ITEM_TYPES = CartItem.ITEM_TYPES

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    order = models.ForeignKey(Order, on_delete=models.CASCADE, related_name='items')
    item_type = models.CharField(max_length=20, choices=ITEM_TYPES)
    # Target item foreign keys (nullable because items may be deleted later)
    meal_plan = models.ForeignKey(MealPlan, null=True, blank=True, on_delete=models.SET_NULL)
    programme = models.ForeignKey(TrainingProgramme, null=True, blank=True, on_delete=models.SET_NULL)
    product = models.ForeignKey(Product, null=True, blank=True, on_delete=models.SET_NULL)
    event = models.ForeignKey(MarketplaceEvent, null=True, blank=True, on_delete=models.SET_NULL)
    creator = models.ForeignKey('profiles.Profile', null=True, blank=True,
                                on_delete=models.SET_NULL, related_name='order_items')
    title = models.CharField(max_length=200)
    quantity = models.IntegerField(default=1)
    price_artifacts = models.JSONField(default=dict)   # original per-unit price
    paid_artifacts = models.JSONField(default=dict)    # per-unit after discount
    seller_split_artifacts = models.JSONField(default=dict)
    fulfillment_status = models.CharField(max_length=20, default='pending')

    class Meta:
        db_table = 'marketplace_order_item'
        indexes = [
            models.Index(fields=['order']),
            models.Index(fields=['item_type']),
            models.Index(fields=['creator']),
        ]

    def __str__(self):
        return f'{self.title} x{self.quantity} in {self.order.order_number}'


class OrderFulfillment(TimestampedModel):
    """Shipping / pickup / delivery tracking for an order."""
    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    order = models.OneToOneField(Order, on_delete=models.CASCADE, related_name='fulfillment_record')
    carrier = models.CharField(max_length=100, blank=True)
    tracking_number = models.CharField(max_length=120, blank=True)
    tracking_url = models.URLField(blank=True)
    pickup_location = models.CharField(max_length=300, blank=True)
    notes = models.TextField(blank=True)
    timeline = models.JSONField(default=list)           # [{status, at, note}]
    # Milestones
    shipped_at = models.DateTimeField(null=True, blank=True)
    out_for_delivery_at = models.DateTimeField(null=True, blank=True)
    ready_for_pickup_at = models.DateTimeField(null=True, blank=True)
    delivered_at = models.DateTimeField(null=True, blank=True)
    seller_split_artifacts = models.JSONField(default=dict)

    class Meta:
        db_table = 'marketplace_order_fulfillment'

    def __str__(self):
        return f'Fulfillment for {self.order.order_number}'

    def add_timeline_entry(self, status, note='', commit=True):
        entry = {'status': status, 'at': self.updated_at.isoformat() if self.updated_at else None, 'note': note}
        timeline = list(self.timeline)
        timeline.append(entry)
        self.timeline = timeline
        if commit:
            self.save(update_fields=['timeline'])


class InventoryReservation(TimestampedModel):
    STATUS_CHOICES = [('reserved', 'Reserved'), ('released', 'Released'), ('consumed', 'Consumed'), ('expired', 'Expired')]
    product = models.ForeignKey(Product, on_delete=models.CASCADE, related_name='inventory_reservations')
    order = models.ForeignKey(Order, null=True, blank=True, on_delete=models.CASCADE, related_name='inventory_reservations')
    quantity = models.PositiveIntegerField()
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='reserved')
    expires_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'marketplace_inventory_reservation'
        indexes = [models.Index(fields=['product', 'status'], name='marketplace_product_2a0f6f_idx')]


class CourierPayout(TimestampedModel):
    """The courier's commission for one delivered order, paid exactly once.

    The OneToOne on the order is the idempotency guarantee: a replayed
    "delivered" transition finds the row and credits nothing again. The wallet
    credits carry a matching idempotency key as a second line of defence.
    """

    STATUS_CHOICES = [('paid', 'Paid'), ('reversed', 'Reversed')]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    order = models.OneToOneField(Order, on_delete=models.CASCADE, related_name='courier_payout')
    courier = models.ForeignKey(DeliveryPersonnel, on_delete=models.PROTECT,
                                related_name='payouts')
    commission_rate = models.DecimalField(max_digits=4, decimal_places=2)
    artifacts = models.JSONField(default=dict)
    total_usd = models.DecimalField(max_digits=12, decimal_places=2, default=Decimal('0'))
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='paid')
    paid_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'marketplace_courier_payout'
        indexes = [
            models.Index(fields=['courier', '-created_at'], name='mkt_courierpayout_idx'),
        ]

    def __str__(self):
        return f'Courier payout for order {self.order_id} ({self.status})'


class OrderRefund(TimestampedModel):
    """One completed refund for one order, with every money leg recorded.

    The OneToOne is the idempotency guarantee: an order is refunded once.
    ``rail`` says whether the buyer was paid by the provider (real money) or
    from their wallet (artifacts), so a refund can never both return artifacts
    and pretend the card was reversed.

    ``creator_clawback`` and ``platform_absorbed`` are stored separately
    because "who paid for the refund" is exactly the question an audit asks.
    """

    RAIL_CHOICES = [
        ('provider', 'Provider (M-Pesa / card)'),
        ('artifacts', 'Artifacts wallet'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    order = models.OneToOneField(Order, on_delete=models.CASCADE, related_name='refund_record')
    actor = models.ForeignKey('profiles.Profile', on_delete=models.PROTECT,
                              related_name='order_refunds')
    rail = models.CharField(max_length=12, choices=RAIL_CHOICES)
    reason = models.TextField()
    amount_artifacts = models.JSONField(default=dict)      # credited back to the buyer
    creator_clawback = models.JSONField(default=dict)      # {username: {artifact: qty}}
    platform_absorbed = models.JSONField(default=dict)
    provider_reference = models.CharField(max_length=120, blank=True)
    courier_payout_reversed = models.BooleanField(default=False)

    class Meta:
        db_table = 'marketplace_order_refund'
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['rail', '-created_at'], name='mkt_orderrefund_idx'),
        ]

    def __str__(self):
        return f'Refund for {self.order_id} ({self.rail})'


class OrderCase(TimestampedModel):
    CASE_TYPES = [('refund', 'Refund'), ('return', 'Return'), ('dispute', 'Dispute')]
    STATUS_CHOICES = [('requested', 'Requested'), ('under_review', 'Under Review'), ('approved', 'Approved'), ('rejected', 'Rejected'), ('resolved', 'Resolved')]
    order = models.ForeignKey(Order, on_delete=models.CASCADE, related_name='cases')
    requester = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='marketplace_cases')
    case_type = models.CharField(max_length=10, choices=CASE_TYPES)
    status = models.CharField(max_length=15, choices=STATUS_CHOICES, default='requested')
    reason = models.TextField()
    evidence = models.JSONField(default=list)
    resolution = models.TextField(blank=True)
    resolved_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'marketplace_order_case'
        indexes = [
            models.Index(fields=['order', 'status'], name='marketplace_order_i_b76ca1_idx'),
            models.Index(fields=['requester', '-created_at'], name='marketplace_request_4b95aa_idx'),
        ]


class CreatorPayoutSetup(TimestampedModel):
    profile = models.OneToOneField('profiles.Profile', on_delete=models.CASCADE, related_name='payout_setup')
    provider = models.CharField(max_length=30, default='flutterwave')
    account_reference = models.CharField(max_length=120, blank=True)
    is_verified = models.BooleanField(default=False)
    terms_accepted_at = models.DateTimeField(null=True, blank=True)
    setup_status = models.CharField(max_length=20, default='not_started')

    class Meta:
        db_table = 'marketplace_creator_payout_setup'


# ---------------------------------------------------------------------------
# Real-money order payments
# ---------------------------------------------------------------------------

class PaymentIntent(TimestampedModel):
    """One attempt to pay for an order with real money.

    A row is created when the buyer is sent to the provider, *not* when the
    order is marked paid. The order only flips to ``payment_status='paid'``
    once the provider confirms, so a redirected-and-abandoned checkout never
    looks settled. Several intents per order is normal (a failed card attempt
    is followed by M-Pesa), hence a plain FK rather than a OneToOne.

    Webhook binding: the provider echoes the reference we sent it, so the
    Flutterwave webhook must be able to resolve a PaymentIntent by
    ``provider_reference`` — that is what the ``db_index`` on that column is
    for. Note that ``FlutterwaveWebhookView`` in ``apps/wallet/views.py:455``
    today resolves only ``event.data['tx_ref']`` against a *pending*
    ArtifactTransaction (see ``apps/wallet/views.py:342``) and is scoped to
    wallet top-ups, so it will not match a PaymentIntent; binding it to an
    order needs a ``provider_reference`` -> ``order`` mapping added there
    (out of scope for the marketplace app, which must not edit wallet/). ``provider_reference`` is intentionally NOT
    unique so retries of the same reference can be recorded and audited rather
    than raising IntegrityError on the webhook path.
    """

    PROVIDER_CHOICES = [
        ('flutterwave', 'Flutterwave'),
        ('daraja', 'M-Pesa Daraja'),
    ]
    METHOD_CHOICES = [
        ('mpesa', 'M-Pesa'),
        ('card', 'Card'),
    ]
    STATUS_CHOICES = [
        ('initiated', 'Initiated'),
        ('awaiting_confirmation', 'Awaiting Confirmation'),
        ('succeeded', 'Succeeded'),
        ('failed', 'Failed'),
        ('cancelled', 'Cancelled'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    order = models.ForeignKey(Order, on_delete=models.CASCADE, related_name='payment_intents')
    provider = models.CharField(max_length=30, choices=PROVIDER_CHOICES, default='flutterwave')
    method = models.CharField(max_length=10, choices=METHOD_CHOICES)
    amount = models.DecimalField(max_digits=10, decimal_places=2)
    currency = models.CharField(max_length=5, default='KES')
    provider_reference = models.CharField(max_length=120, blank=True, db_index=True)
    status = models.CharField(max_length=25, choices=STATUS_CHOICES, default='initiated')
    # Exact KES figure sent to Daraja (the intent amount stays the order's
    # USD figure for reporting); verified against the callback's amount.
    provider_amount_kes = models.DecimalField(max_digits=12, decimal_places=2, null=True, blank=True)
    raw_response = models.JSONField(default=dict)    # last provider payload, for disputes
    created_by = models.ForeignKey('profiles.Profile', null=True, blank=True,
                                  on_delete=models.SET_NULL, related_name='payment_intents')

    class Meta:
        db_table = 'marketplace_payment_intent'
        ordering = ['-created_at']
        constraints = [
            # A zero or negative "intent" is never legitimate — it would create
            # a refund-shaped row that no settlement report can sum.
            models.CheckConstraint(check=Q(amount__gt=0), name='mkt_paymentintent_amt_gt0'),
        ]
        indexes = [
            models.Index(fields=['order', '-created_at'], name='mkt_paymentintent_order_idx'),
            models.Index(fields=['status'], name='mkt_paymentintent_status_idx'),
        ]

    def __str__(self):
        return f'{self.get_method_display()} {self.amount} {self.currency} for {self.order.order_number} ({self.status})'

    def mark_succeeded(self, provider_reference='', raw_response=None, commit=True):
        """Record a confirmed charge. The caller is responsible for flipping
        ``order.payment_status`` — this only records what the provider said."""
        self.status = 'succeeded'
        if provider_reference:
            self.provider_reference = provider_reference
        if raw_response is not None:
            self.raw_response = raw_response
        if commit:
            self.save(update_fields=['status', 'provider_reference', 'raw_response', 'updated_at'])


class EventFeedback(TimestampedModel):
    """Post-event quality signal. One row per (event, user)."""

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    event = models.ForeignKey(MarketplaceEvent, on_delete=models.CASCADE, related_name='feedback')
    user = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='event_feedback')
    rating = models.PositiveSmallIntegerField(choices=[(1, '1'), (2, '2'), (3, '3'), (4, '4'), (5, '5')])
    tags = models.JSONField(default=list)
    note = models.TextField(blank=True, default='')

    class Meta:
        db_table = 'marketplace_event_feedback'
        unique_together = ('event', 'user')
        ordering = ['-created_at']
