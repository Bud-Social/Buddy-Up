from uuid import uuid4

from django.db import models
from common.models import TimestampedModel, SoftDeleteModel
from common.age_gating import CONTENT_RATING_CHOICES, CONTENT_RATING_DEFAULT


class GymCategory(models.Model):
    name = models.CharField(max_length=50, unique=True)
    display_name = models.CharField(max_length=100)
    icon = models.CharField(max_length=50, blank=True, default='')
    is_active = models.BooleanField(default=True)

    class Meta:
        db_table = 'gyms_category'
        verbose_name_plural = 'gym categories'

    def __str__(self):
        return self.display_name


class Gym(TimestampedModel, SoftDeleteModel):
    ACCESS_CHOICES = [
        ('public', 'Public'),
        ('private', 'Private'),
        ('secret', 'Secret'),
    ]
    SUBSCRIPTION_CHOICES = [
        ('free', 'Free'),
        ('members_free', 'Free (Members Only)'),
        ('paid', 'Paid'),
        ('tiered', 'Tiered'),
    ]
    TIER_CHOICES = [
        ('regular', 'Regular'),
        ('midlevel', 'Mid-Level'),
        ('executive', 'Executive'),
    ]
    GYM_TYPE_CHOICES = [
        ('standard', 'Standard'),
        ('buddy', 'Buddy'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    name = models.CharField(max_length=60, unique=True)
    handle = models.CharField(max_length=60, unique=True)
    description = models.TextField(max_length=500, blank=True)
    logo_url = models.URLField(blank=True)
    cover_url = models.URLField(blank=True)
    category = models.CharField(max_length=50)
    content_rating = models.CharField(
        max_length=10, choices=CONTENT_RATING_CHOICES, default=CONTENT_RATING_DEFAULT,
    )
    categories = models.ManyToManyField(GymCategory, related_name='gyms', blank=True)
    access_type = models.CharField(max_length=8, choices=ACCESS_CHOICES, default='public')
    gym_type = models.CharField(max_length=10, choices=GYM_TYPE_CHOICES, default='standard')
    # 0 = unlimited. Buddy gyms default to 10 (see save()) and are
    # validated to 2..500 at the serializer boundary.
    member_limit = models.IntegerField(default=0)
    allow_member_posts = models.BooleanField(default=True)
    subscription_type = models.CharField(max_length=15, choices=SUBSCRIPTION_CHOICES, default='free')
    tier = models.CharField(max_length=12, choices=TIER_CHOICES, default='regular')
    # Delivery capacity. 0 = not declared / unlimited. The physical_serving
    # number is what the owner already serves at the physical space; the
    # member_count field is kept in sync by the normal join/leave flow.
    online_capacity = models.PositiveIntegerField(default=0)
    physical_capacity = models.PositiveIntegerField(default=0)
    currently_serving = models.PositiveIntegerField(default=0)
    monthly_fee_artifacts = models.JSONField(null=True, blank=True)
    join_fee_artifacts = models.JSONField(null=True, blank=True)
    wallet_balance = models.JSONField(default=dict)
    is_reviews_enabled = models.BooleanField(default=True)
    is_donations_enabled = models.BooleanField(default=False)
    is_verified = models.BooleanField(default=False)
    rules = models.JSONField(default=list)
    tags = models.JSONField(default=list)
    member_count = models.IntegerField(default=0)
    location_city = models.CharField(max_length=100, blank=True)
    location_country = models.CharField(max_length=100, blank=True)
    # Online delivery: a gym can sell remote coaching/workout sessions and
    # list which of its roster is available for them.
    offers_online_coaching = models.BooleanField(default=False)
    coaching_types = models.JSONField(default=list)
    # Events: a gym can run events as an organiser (gym members get a
    # gym-priced ticket and a members-only RSVP feed). Also surfaces the gym
    # in the marketplace events roll under "gym events".
    is_events_enabled = models.BooleanField(default=False)

    class Meta:
        db_table = 'gyms_gym'
        indexes = [
            models.Index(fields=['name']),
            models.Index(fields=['handle']),
            models.Index(fields=['category']),
            models.Index(fields=['access_type']),
            models.Index(fields=['location_city', 'location_country']),
        ]

    def save(self, *args, **kwargs):
        if self.gym_type == 'buddy' and not self.member_limit:
            self.member_limit = 10
        super().save(*args, **kwargs)

    def __str__(self):
        return self.name


class GymService(TimestampedModel):
    """A bookable/offered service listed on a (standard) gym's page."""

    gym = models.ForeignKey(Gym, on_delete=models.CASCADE, related_name='services')
    name = models.CharField(max_length=120)
    description = models.TextField(blank=True)
    price_artifacts = models.JSONField(default=dict)
    price_currency = models.CharField(max_length=3, blank=True)
    price_amount_minor = models.IntegerField(null=True, blank=True)
    duration_minutes = models.IntegerField(default=0)
    is_active = models.BooleanField(default=True)
    sort_order = models.IntegerField(default=0)

    class Meta:
        db_table = 'gyms_gym_service'
        ordering = ['sort_order', 'created_at']
        indexes = [
            models.Index(fields=['gym', 'is_active', 'sort_order']),
        ]

    def __str__(self):
        return f'{self.gym.name}: {self.name}'


class GymMembership(TimestampedModel):
    ROLE_CHOICES = [
        ('owner', 'Owner'),
        ('co_owner', 'Co-Owner'),
        ('trainer', 'Trainer'),
        ('moderator', 'Moderator'),
        ('member', 'Member'),
        ('guest', 'Guest'),
    ]

    gym = models.ForeignKey(Gym, on_delete=models.CASCADE, related_name='memberships')
    member = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='gym_memberships')
    role = models.CharField(max_length=15, choices=ROLE_CHOICES, default='member')
    subscription_active = models.BooleanField(default=True)
    subscription_expires_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'gyms_gym_membership'
        unique_together = ('gym', 'member')
        indexes = [
            models.Index(fields=['member', 'subscription_active']),
        ]


class GymOnboardingChecklist(TimestampedModel):
    """Partner launch checklist; completion is operational metadata, not access control."""
    gym = models.OneToOneField(Gym, on_delete=models.CASCADE, related_name='onboarding_checklist')
    completed_steps = models.JSONField(default=list)
    notes = models.TextField(blank=True)
    completed_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'gyms_onboarding_checklist'


class VenueLocation(TimestampedModel):
    gym = models.ForeignKey(Gym, on_delete=models.CASCADE, related_name='venues')
    name = models.CharField(max_length=120)
    address = models.TextField(blank=True)
    city = models.CharField(max_length=100, blank=True)
    country = models.CharField(max_length=100, blank=True)
    # Building-level precision: what the owner picked on the building picker,
    # so visitors see "Tower B, 3rd floor" instead of just a street address.
    building_name = models.CharField(max_length=160, blank=True, default='')
    floor = models.PositiveIntegerField(null=True, blank=True)
    latitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    longitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    instructions = models.TextField(blank=True)
    is_primary = models.BooleanField(default=False)
    is_active = models.BooleanField(default=True)

    class Meta:
        db_table = 'gyms_venue_location'
        indexes = [
            models.Index(fields=['gym', 'is_active'], name='gyms_venue_gym_id_8fe6c1_idx'),
            models.Index(fields=['is_active', 'latitude', 'longitude'], name='gyms_venue_geo_idx'),
        ]


class AttendanceRecord(TimestampedModel):
    STATUS_CHOICES = [('checked_in', 'Checked In'), ('checked_out', 'Checked Out'), ('absent', 'Absent')]
    member = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='gym_attendance')
    gym = models.ForeignKey(Gym, on_delete=models.CASCADE, related_name='attendance_records')
    routine_post = models.ForeignKey('GymRoutinePost', null=True, blank=True, on_delete=models.SET_NULL, related_name='attendance_records')
    venue = models.ForeignKey(VenueLocation, null=True, blank=True, on_delete=models.SET_NULL, related_name='attendance_records')
    status = models.CharField(max_length=15, choices=STATUS_CHOICES, default='checked_in')
    checked_in_at = models.DateTimeField(null=True, blank=True)
    checked_out_at = models.DateTimeField(null=True, blank=True)
    source = models.CharField(max_length=20, default='partner')
    notes = models.CharField(max_length=300, blank=True)

    class Meta:
        db_table = 'gyms_attendance_record'
        indexes = [
            models.Index(fields=['gym', '-checked_in_at'], name='gyms_atten_gym_id_19e13e_idx'),
            models.Index(fields=['member', '-checked_in_at'], name='gyms_atten_member__34012c_idx'),
        ]


class GymCategoryPricing(models.Model):
    gym = models.ForeignKey(Gym, on_delete=models.CASCADE, related_name='category_pricing')
    category = models.ForeignKey(GymCategory, on_delete=models.CASCADE)
    fee_per_day = models.DecimalField(max_digits=10, decimal_places=2, null=True, blank=True)
    fee_per_week = models.DecimalField(max_digits=10, decimal_places=2, null=True, blank=True)
    fee_per_month = models.DecimalField(max_digits=10, decimal_places=2, null=True, blank=True)
    fee_per_year = models.DecimalField(max_digits=10, decimal_places=2, null=True, blank=True)
    is_free = models.BooleanField(default=False)

    class Meta:
        db_table = 'gyms_category_pricing'
        unique_together = ('gym', 'category')

    def __str__(self):
        return f'{self.gym.name} - {self.category.display_name}'


class JoinRequest(TimestampedModel):
    STATUS_CHOICES = [
        ('pending', 'Pending'),
        ('approved', 'Approved'),
        ('rejected', 'Rejected'),
    ]

    gym = models.ForeignKey(Gym, on_delete=models.CASCADE, related_name='join_requests')
    requester = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='gym_join_requests')
    message = models.TextField(max_length=200, blank=True, default='')
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='pending')
    reviewed_by = models.ForeignKey('profiles.Profile', null=True, blank=True, on_delete=models.SET_NULL, related_name='reviewed_join_requests')
    reviewed_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'gyms_join_request'
        unique_together = ('gym', 'requester', 'status')

    def __str__(self):
        return f'{self.requester.username} -> {self.gym.name} ({self.status})'


class GymInvite(TimestampedModel):
    gym = models.ForeignKey(Gym, on_delete=models.CASCADE, related_name='invites')
    # Null for email invites until the invitee signs up and accepts; the row
    # (and its status) survives acceptance so the gym can track the outcome.
    invited_user = models.ForeignKey(
        'profiles.Profile', null=True, blank=True,
        on_delete=models.CASCADE, related_name='gym_invites',
    )
    invited_by = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='sent_gym_invites')
    email = models.EmailField(blank=True, default='')
    token = models.CharField(max_length=64, blank=True, default='', db_index=True)
    status = models.CharField(max_length=10, choices=[
        ('pending', 'Pending'),
        ('accepted', 'Accepted'),
        ('declined', 'Declined'),
    ], default='pending')

    class Meta:
        db_table = 'gyms_invite'
        unique_together = ('gym', 'invited_user')
        constraints = [
            models.UniqueConstraint(
                fields=['gym', 'email'],
                condition=models.Q(email__gt=''),
                name='unique_gym_email_invite',
            ),
        ]

    def __str__(self):
        target = self.invited_user.username if self.invited_user else self.email
        return f'{self.invited_by.username} invited {target} to {self.gym.name}'


class GymRoutinePost(TimestampedModel):
    ACTIVITY_CHOICES = [
        ('yoga', 'Yoga Class'),
        ('hiit', 'HIIT Session'),
        ('strength', 'Strength & Conditioning'),
        ('cardio', 'Cardio Class'),
        ('live_stream', 'Live Stream'),
        ('workshop', 'Workshop / Seminar'),
        ('event', 'Special Event'),
        ('session', 'Session'),
        ('other', 'Other'),
    ]
    LOCATION_CHOICES = [
        ('in_house', 'In House'),
        ('online', 'Online'),
        ('hybrid', 'Hybrid'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    gym = models.ForeignKey(
        Gym, null=True, blank=True, on_delete=models.CASCADE, related_name='routine_posts',
    )
    # Schedule posts live either inside a gym or inside a community, never
    # both. `community` keeps the same shape as the gym-owned rows so the
    # existing routine serializers/analytics work unchanged.
    community = models.ForeignKey(
        'messaging.Conversation', null=True, blank=True,
        on_delete=models.CASCADE, related_name='routine_posts',
    )
    author = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='gym_routine_posts')
    title = models.CharField(max_length=150, blank=True)
    content = models.TextField(max_length=2000, blank=True)
    activity_type = models.CharField(max_length=20, choices=ACTIVITY_CHOICES, default='other')
    custom_activity_type = models.CharField(max_length=50, blank=True)
    location_mode = models.CharField(max_length=15, choices=LOCATION_CHOICES, default='in_house')
    start_time = models.DateTimeField(null=True, blank=True)
    end_time = models.DateTimeField(null=True, blank=True)
    recurrence = models.CharField(max_length=10, choices=[
        ('none', 'None'), ('daily', 'Daily'), ('weekly', 'Weekly'),
        ('monthly', 'Monthly'), ('yearly', 'Yearly'),
    ], default='none')
    recurrence_end_date = models.DateField(null=True, blank=True)
    recurrence_days = models.JSONField(default=list)  # list of weekday ints 0=Mon
    max_slots = models.IntegerField(default=0)  # 0 = unlimited
    slots_taken = models.IntegerField(default=0)
    timezone = models.CharField(max_length=60, default='UTC')
    linked_live = models.ForeignKey('lives.BuddyLive', null=True, blank=True, on_delete=models.SET_NULL, related_name='routine_slots')

    class Meta:
        db_table = 'gyms_routine_post'
        ordering = ['-created_at']
        constraints = [
            models.CheckConstraint(
                condition=(
                    models.Q(gym__isnull=False, community__isnull=True)
                    | models.Q(gym__isnull=True, community__isnull=False)
                ),
                name='gyms_routinepost_exactly_one_owner',
            ),
        ]

    def __str__(self):
        owner = self.gym.name if self.gym_id else (
            self.community.group_name if self.community_id else 'no owner'
        )
        return f'Routine Post in {owner} by {self.author.username}'


class RoutineSlotEnrollment(TimestampedModel):
    RECURRENCE_CHOICES = [
        ('none', 'One-time'),
        ('weekly', 'Weekly'),
        ('monthly', 'Monthly'),
        ('yearly', 'Yearly'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    routine_post = models.ForeignKey(GymRoutinePost, on_delete=models.CASCADE, related_name='enrollments')
    member = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='routine_enrollments')
    recurrence = models.CharField(max_length=10, choices=RECURRENCE_CHOICES, default='none')
    recurrence_end_date = models.DateField(null=True, blank=True)
    reminder_minutes = models.JSONField(default=list)  # e.g. [30, 15]
    is_active = models.BooleanField(default=True)

    class Meta:
        db_table = 'gyms_routine_enrollment'
        unique_together = ('routine_post', 'member')
        ordering = ['-created_at']

    def __str__(self):
        return f'{self.member.username} enrolled in {self.routine_post.title}'


class GymReview(TimestampedModel):
    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    gym = models.ForeignKey(Gym, on_delete=models.CASCADE, related_name='reviews')
    reviewer = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='gym_reviews')
    rating = models.PositiveSmallIntegerField(choices=[(i, str(i)) for i in range(1, 6)])
    comment = models.TextField(max_length=1000, blank=True)
    reply_text = models.TextField(max_length=1000, blank=True)
    replied_by = models.ForeignKey('profiles.Profile', on_delete=models.SET_NULL, null=True, blank=True, related_name='gym_review_replies')
    replied_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'gyms_review'
        unique_together = ('gym', 'reviewer')
        ordering = ['-created_at']

    def __str__(self):
        return f'{self.rating} star by {self.reviewer.username} for {self.gym.name}'


class GymDonation(TimestampedModel):
    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    gym = models.ForeignKey(Gym, on_delete=models.CASCADE, related_name='donations')
    donor = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='gym_donations')
    amount = models.DecimalField(max_digits=10, decimal_places=2)
    message = models.TextField(max_length=500, blank=True)

    class Meta:
        db_table = 'gyms_donation'
        ordering = ['-created_at']

    def __str__(self):
        return f'Donation of {self.amount} by {self.donor.username} to {self.gym.name}'


class GymActionLog(TimestampedModel):
    """Append-only audit trail for privileged actions inside a gym.

    Every mutating action touching gyms — owner changes an access type,
    coach is added/removed, membership role changes, online coaching is
    switched on/off, venue is added/edited — lands here. Visible to
    moderators, owners and co-owners only (not members).

    `action` is a dotted verb so rows are filterable by kind
    (``'gym.member.role'``). ``before`` / ``after`` carry the state delta;
    they must never carry note/message/coaching_documents content.
    """

    ACTION_CHOICES = [
        ('gym.update', 'Gym updated'),
        ('gym.venue.add', 'Venue added'),
        ('gym.venue.edit', 'Venue edited'),
        ('gym.venue.delete', 'Venue removed'),
        ('gym.member.role', 'Member role changed'),
        ('gym.coach.add', 'Online coach added'),
        ('gym.coach.remove', 'Online coach removed'),
        ('gym.coach.respond', 'Coach invite responded'),
        ('gym.announce', 'Announcement sent'),
        ('gym.registration', 'Registration submitted'),
        ('gym.events.toggle', 'Events organiser toggled'),
        ('gym.events.create', 'Event created'),
        ('gym.events.cancel', 'Event cancelled'),
        ('gym.shops.link', 'Shop linked'),
        ('gym.shops.unlink', 'Shop unlinked'),
        ('gym.tier.activate', 'Tier activated'),
        ('gym.tier.cancel', 'Tier cancelled'),
    ]

    gym = models.ForeignKey(Gym, on_delete=models.CASCADE, related_name='action_logs')
    actor = models.ForeignKey(
        'profiles.Profile', null=True, blank=True,
        on_delete=models.SET_NULL, related_name='gym_action_logs',
    )
    actor_username = models.CharField(max_length=48, blank=True, default='')
    action = models.CharField(max_length=48, choices=ACTION_CHOICES)
    summary = models.TextField()
    target_type = models.CharField(max_length=24, blank=True, default='')
    target_id = models.CharField(max_length=64, blank=True, default='')
    before = models.JSONField(null=True, blank=True)
    after = models.JSONField(null=True, blank=True)

    class Meta:
        db_table = 'gyms_action_log'
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['gym', '-created_at']),
            models.Index(fields=['action']),
        ]

    def __str__(self):
        return f'{self.gym.handle}: {self.action} @ {self.created_at:%Y-%m-%d %H:%M}'


class GymMembershipException(TimestampedModel):
    """Owner-granted exception overriding subscription fees for a specific member."""

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    gym = models.ForeignKey(Gym, on_delete=models.CASCADE, related_name='membership_exceptions')
    member = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='gym_membership_exceptions')
    discount_pct = models.IntegerField(default=100)  # 100 = full discount (free), 0 = no discount
    reason = models.CharField(max_length=200, blank=True, default='')
    created_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='created_gym_membership_exceptions',
    )
    expires_at = models.DateTimeField(null=True, blank=True)
    is_active = models.BooleanField(default=True)

    class Meta:
        db_table = 'gyms_membership_exception'
        unique_together = ('gym', 'member')

    def __str__(self):
        return f'{self.member.username} exception on {self.gym.name} ({self.discount_pct}%)'


class RegisteredGymProfile(TimestampedModel):
    """Business-registration record for a gym with a physical business.

    The authoritative verification decision still lives in
    ``apps.verification`` (a ``VerificationSubmission`` of type ``gym``);
    this row carries the business metadata and mirrors the decision status so
    the partner dashboard can render it without a join. ``status`` is written
    by ``apps.verification.decisions`` when a decision is applied.
    """

    STATUS_CHOICES = [
        ('unverified', 'Not registered'),
        ('pending', 'Pending review'),
        ('verified', 'Verified'),
        ('rejected', 'Rejected'),
        ('suspended', 'Suspended'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    gym = models.OneToOneField(Gym, on_delete=models.CASCADE, related_name='registered_profile')
    legal_name = models.CharField(max_length=200, blank=True)
    registration_number = models.CharField(max_length=80, blank=True, default='')
    country = models.CharField(max_length=100, blank=True)
    tax_id = models.CharField(max_length=60, blank=True)
    website = models.URLField(blank=True)
    contact_email = models.EmailField(blank=True)
    contact_phone = models.CharField(max_length=40, blank=True)
    status = models.CharField(max_length=12, choices=STATUS_CHOICES, default='unverified')
    rejection_reason = models.TextField(blank=True)
    submitted_at = models.DateTimeField(null=True, blank=True)
    reviewed_at = models.DateTimeField(null=True, blank=True)
    reviewed_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='reviewed_registered_gyms',
    )

    class Meta:
        db_table = 'gyms_registered_profile'
        indexes = [
            models.Index(fields=['status']),
            models.Index(fields=['registration_number']),
        ]

    def __str__(self):
        return f'{self.gym.name} ({self.status})'


class GymMedia(TimestampedModel):
    """Public gallery photo or video for a gym.

    Verification paperwork deliberately does not live here: it goes through
    ``apps.verification`` so it keeps its retention, purge and access-audit
    path. Only member-facing gallery items are stored on this model.
    """

    KIND_CHOICES = [
        ('photo', 'Photo'),
        ('video', 'Video'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    gym = models.ForeignKey(Gym, on_delete=models.CASCADE, related_name='media')
    kind = models.CharField(max_length=8, choices=KIND_CHOICES, default='photo')
    file_url = models.URLField(max_length=1000)
    thumbnail_url = models.URLField(max_length=1000, blank=True)
    caption = models.CharField(max_length=240, blank=True)
    uploaded_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='uploaded_gym_media',
    )

    class Meta:
        db_table = 'gyms_media'
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['gym', 'kind']),
        ]

    def __str__(self):
        return f'{self.kind} for {self.gym.name}'


class GymOnlineCoach(TimestampedModel):
    """A roster trainer/coach the gym offers for online coaching."""

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    gym = models.ForeignKey(Gym, on_delete=models.CASCADE, related_name='online_coaches')
    coach = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='gym_online_coach_roles',
    )
    specialties = models.JSONField(default=list)
    # Approval gates the coach appearing as "coach" on the member list.
    # 'pending' until the coach accepts the invite; 'active' afterwards.
    approval_status = models.CharField(
        max_length=12,
        choices=[('pending', 'Pending approval'), ('active', 'Active')],
        default='active',
    )
    is_available = models.BooleanField(default=True)
    note = models.CharField(max_length=240, blank=True)
    added_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='added_gym_online_coaches',
    )

    class Meta:
        db_table = 'gyms_online_coach'
        unique_together = ('gym', 'coach')
        ordering = ['-created_at']

    def __str__(self):
        return f'{self.coach.username} online coaching at {self.gym.name}'


class GymTrainerEndorsement(TimestampedModel):
    """A verified registered gym vouching for a trainer/practitioner.

    Endorsement does not verify anybody by itself. It upgrades the person's
    pending verification submission to the fast-track queue and records which
    gym vouched, so a reviewer can weigh the reference. A human still decides.
    """

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    gym = models.ForeignKey(Gym, on_delete=models.CASCADE, related_name='endorsements')
    trainer = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='gym_endorsements',
    )
    endorsed_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='issued_gym_endorsements',
    )
    note = models.CharField(max_length=240, blank=True)
    is_active = models.BooleanField(default=True)

    class Meta:
        db_table = 'gyms_trainer_endorsement'
        unique_together = ('gym', 'trainer')
        ordering = ['-created_at']

    def __str__(self):
        return f'{self.gym.name} endorses {self.trainer.username}'


class GymWallet(TimestampedModel):
    """Per-gym artifact purse.

    Auto-created with every gym. Fed by join/subscription fees, charged live
    and event RSVPs and attributed shop sales; every movement also writes a
    ``GymWalletEntry`` so the Revenue tab can explain where the money went
    without reconstructing it from live tables. The gym's ``wallet_balance``
    JSONField on ``Gym`` is the legacy store and is migrated into this at
    gym creation for new gyms; old gyms keep the column until the backfill
    migration runs.
    """

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    gym = models.OneToOneField(Gym, on_delete=models.CASCADE, related_name='wallet')
    balance = models.JSONField(default=dict)

    class Meta:
        db_table = 'gyms_wallet'


class GymWalletEntry(TimestampedModel):
    CREDIT = 'credit'
    DEBIT = 'debit'
    DIRECTION_CHOICES = [(CREDIT, 'Credit'), (DEBIT, 'Debit')]

    KIND_JOIN_FEE = 'join_fee'
    KIND_SUBSCRIPTION_FEE = 'subscription_fee'
    KIND_LIVE_FEE = 'live_fee'
    KIND_EVENT_FEE = 'event_fee'
    KIND_SHOP_SALE = 'shop_sale'
    KIND_DONATION = 'donation'
    KIND_ADJUSTMENT = 'adjustment'
    KIND_CHOICES = [
        (KIND_JOIN_FEE, 'Join fee'),
        (KIND_SUBSCRIPTION_FEE, 'Subscription fee'),
        (KIND_LIVE_FEE, 'Charged live RSVP'),
        (KIND_EVENT_FEE, 'Charged event ticket'),
        (KIND_SHOP_SALE, 'Attributed shop sale'),
        (KIND_DONATION, 'Donation'),
        (KIND_ADJUSTMENT, 'Manual adjustment'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    wallet = models.ForeignKey(GymWallet, on_delete=models.CASCADE, related_name='entries')
    artifact_type = models.CharField(max_length=24)
    quantity = models.PositiveIntegerField(default=0)
    direction = models.CharField(max_length=6, choices=DIRECTION_CHOICES, default=CREDIT)
    kind = models.CharField(max_length=32, choices=KIND_CHOICES, default=KIND_ADJUSTMENT)
    # Loose reference: 'live:<uuid>' / 'event:<uuid>' / 'order:<uuid>' / 'member:<uuid>'.
    reference_id = models.CharField(max_length=64, blank=True, default='')
    note = models.TextField(blank=True, default='')

    class Meta:
        db_table = 'gyms_wallet_entry'
        indexes = [
            models.Index(fields=['wallet', '-created_at'], name='gyms_wallet_entries_idx'),
            models.Index(fields=['kind'], name='gyms_wallet_entry_kind_idx'),
        ]
        ordering = ['-created_at']


class GymTierPlan(TimestampedModel):
    """Price point for a verification tier in one currency.

    One row per (tier, currency). Seeded lazily from the default table on
    first use so deploys never need a data migration, and ops can override
    amounts in the database without a release. ``flutterwave_plan_id`` is
    filled in when a payment plan exists for recurring charges; otherwise
    checkout falls back to one-time inline payments.
    """

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    tier = models.CharField(max_length=12, choices=Gym.TIER_CHOICES)
    currency = models.CharField(max_length=8)
    amount_minor = models.PositiveIntegerField(default=0)
    # Explicit artifact price for wallet/artifacts checkout. Null means
    # "derive from amount_minor at the canonical artifact values" (the
    # legacy $0.10/dumbbell conversion); ops set these per plan instead.
    artifact_type = models.CharField(max_length=24, default='dumbbell')
    artifact_quantity = models.PositiveIntegerField(null=True, blank=True)
    flutterwave_plan_id = models.CharField(max_length=64, blank=True, default='')

    class Meta:
        db_table = 'gyms_tier_plan'
        unique_together = ('tier', 'currency')

    def __str__(self):
        return f'{self.tier} @ {self.currency} {self.amount_minor / 100:.2f}'


class GymTierSubscription(TimestampedModel):
    ACTIVE = 'active'
    GRACE = 'grace'
    CANCELLED = 'cancelled'
    STATUS_CHOICES = [(ACTIVE, 'Active'), (GRACE, 'Grace'), (CANCELLED, 'Cancelled')]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    gym = models.OneToOneField(Gym, on_delete=models.CASCADE, related_name='tier_subscription')
    tier = models.CharField(max_length=12, choices=Gym.TIER_CHOICES, default='regular')
    status = models.CharField(max_length=12, choices=STATUS_CHOICES, default=ACTIVE)
    currency = models.CharField(max_length=8, default='USD')
    amount_minor = models.PositiveIntegerField(default=0)
    current_period_end = models.DateTimeField(null=True, blank=True)
    grace_deadline = models.DateTimeField(null=True, blank=True)
    auto_renew = models.BooleanField(default=False)
    flutterwave_tx_ref = models.CharField(max_length=96, blank=True, default='')
    flutterwave_subscription_id = models.CharField(max_length=64, blank=True, default='')
    # Direct Daraja charge for the current tier payment: the STK
    # CheckoutRequestID the callback resolves by, the KES charged, and
    # when settlement landed (null = not yet settled by Daraja).
    mpesa_checkout_request_id = models.CharField(max_length=100, blank=True, default='')
    mpesa_amount_kes = models.PositiveIntegerField(null=True, blank=True)
    mpesa_settled_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'gyms_tier_subscription'

    def __str__(self):
        return f'{self.gym.name} → {self.tier} ({self.status})'


class GymCommunityLink(TimestampedModel):
    """Link a platform community to a gym.

    A gym may form its own community, or adopt an existing one (e.g. a local
    fitness collective). The link is bidirectional by intent: gym owners can
    publish posts there, and the community is shown on the gym's page for
    members to join.

    Points at ``messaging.Conversation`` because every platform community
    (whether created via ``/messaging/communities/`` or ``/communities/``)
    keeps a ``Conversation(is_community=True)`` row with the same id — the
    invariant that both creation paths share.
    """

    STATUS_CHOICES = [
        ('pending', 'Pending approval'),
        ('active', 'Active'),
        ('declined', 'Declined'),
    ]

    gym = models.ForeignKey('gyms.Gym', on_delete=models.CASCADE, related_name='community_links')
    community = models.ForeignKey('messaging.Conversation', on_delete=models.CASCADE, related_name='gym_links')
    is_primary = models.BooleanField(default=False)
    status = models.CharField(max_length=12, choices=STATUS_CHOICES, default='pending')
    requested_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True,
        on_delete=models.SET_NULL, related_name='requested_gym_communities',
    )
    decided_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True,
        on_delete=models.SET_NULL, related_name='decided_gym_communities',
    )

    class Meta:
        db_table = 'gyms_community_link'
        unique_together = ('gym', 'community')
