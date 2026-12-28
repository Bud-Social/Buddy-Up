from datetime import timedelta
from uuid import uuid4

from django.conf import settings
from django.db import models
from django.utils import timezone
from common.models import TimestampedModel
from common.age_gating import CONTENT_RATING_CHOICES, CONTENT_RATING_DEFAULT
from apps.accounts.crypto import EncryptedCharField


class Profile(TimestampedModel):
    ROLE_CHOICES = [
        ('user', 'Regular User'),
        ('trainer', 'Personal Trainer'),
        ('coach', 'Coach'),
        ('practitioner', 'Health Practitioner'),
        ('therapist', 'Therapist'),
        ('distributor', 'Product Distributor'),
    ]
    VERIFICATION_CHOICES = [
        ('none', 'None'),
        ('email', 'Email Verified'),
        ('id', 'ID Verified'),
        ('trainer', 'Certified Trainer'),
        ('coach', 'Certified Coach'),
        ('practitioner', 'Health Practitioner'),
        ('therapist', 'Certified Therapist'),
        ('distributor', 'Verified Distributor'),
        ('shop', 'Verified Shop'),
        ('gym', 'Verified Gym'),
        # Category-application outcomes. These are verifications of a *person*,
        # not of a business, so they do not map onto a ROLE_CHOICES value — a
        # gym owner is still role='user' with a verified 'gym_owner' status.
        ('gym_owner', 'Verified Gym Owner'),
        ('shop_owner', 'Verified Shop Owner'),
        ('delivery_partner', 'Verified Delivery Partner'),
    ]

    # The verification_status that certifies each elevated role, read from what
    # ``apps.verification`` actually writes on approval: approving a
    # ``trainer``/``practitioner`` submission sets ``Profile.role`` *and*
    # ``Profile.verification_status`` to the same value.
    #
    # A role with no entry here can never be "verified" — it has no verification
    # vocabulary of its own, and treating it as verified by default would be
    # exactly the self-declaration hole this map exists to close.
    ROLE_VERIFICATION_STATUSES = {
        'trainer': 'trainer',
        'coach': 'coach',
        'practitioner': 'practitioner',
        'therapist': 'therapist',
        'distributor': 'distributor',
    }
    PRIVACY_CHOICES = [
        ('public', 'Public'),
        ('private', 'Private'),
    ]

    user = models.OneToOneField('accounts.User', on_delete=models.CASCADE, primary_key=True, related_name='profile')
    username = models.CharField(max_length=30, unique=True)
    display_name = models.CharField(max_length=50)
    bio = models.CharField(max_length=500, blank=True)
    avatar_url = models.URLField(blank=True)
    cover_url = models.URLField(blank=True)
    pronouns = models.CharField(max_length=30, blank=True)
    # IANA timezone name (e.g. "Africa/Nairobi") used for calendar-day
    # countdowns. Defaults to the server timezone.
    timezone = models.CharField(max_length=64, blank=True, default=settings.TIME_ZONE)
    location_city = models.CharField(max_length=100, blank=True)
    location_country = models.CharField(max_length=100, blank=True)
    role = models.CharField(max_length=20, choices=ROLE_CHOICES, default='user')
    is_anonymous_posting = models.BooleanField(default=False)
    show_active_status = models.BooleanField(default=True)
    streak_days = models.IntegerField(default=0)
    streak_last_activity = models.DateField(null=True, blank=True)
    artifact_balance = models.JSONField(default=dict)
    locked_balance = models.JSONField(default=dict)
    creator_balance = models.JSONField(default=dict)
    creator_display_name = models.CharField(max_length=50, blank=True)
    verification_status = models.CharField(max_length=20, choices=VERIFICATION_CHOICES, default='none')
    privacy_level = models.CharField(max_length=10, choices=PRIVACY_CHOICES, default='public')
    # Onboarding & consent. onboarding_completed defaults True so accounts
    # created before the pipeline existed are never gated; registration and
    # social-provisioning set it False for new users.
    onboarding_completed = models.BooleanField(default=True)
    terms_version = models.CharField(max_length=20, blank=True)
    terms_accepted_at = models.DateTimeField(null=True, blank=True)
    marketing_consent = models.BooleanField(default=False)
    external_link = models.URLField(blank=True)
    location_consent = models.BooleanField(default=False)
    # Opt-out for routine auto-detection: when the same activity repeats on
    # three separate days the app offers a routine instead of making the user
    # build one by hand. Turning this off stops new automatic routines; it
    # never deletes existing ones.
    auto_routines_enabled = models.BooleanField(default=True)
    device_name = models.CharField(max_length=200, blank=True)
    content_rating = models.CharField(
        max_length=10, choices=CONTENT_RATING_CHOICES, default=CONTENT_RATING_DEFAULT,
    )
    workout_schedule = models.JSONField(null=True, blank=True)
    saved_payment_methods = models.JSONField(default=list, blank=True)
    last_seen = models.DateTimeField(null=True, blank=True)
    # The DOB the user entered at registration, Fernet-encrypted at rest via
    # EncryptedCharField (ISO yyyy-mm-dd in the ciphertext). One-way
    # ``User.dob_hash`` stays the age gate; this reversible copy exists only so
    # "find a buddy" can pre-fill the date instead of asking for it a third
    # time. Populated at registration / social sign-up; readable by the owner
    # through the buddy-search profile serializer and never shown publicly.
    date_of_birth = EncryptedCharField(max_length=255, blank=True)

    class Meta:
        db_table = 'profiles_profile'
        indexes = [
            models.Index(fields=['username']),
            models.Index(fields=['role']),
            models.Index(fields=['verification_status']),
            models.Index(fields=['location_city', 'location_country']),
        ]

    def __str__(self):
        return f'@{self.username}'

    def is_verified_role(self):
        """True only when this profile's elevated role has actually been verified.

        ``role`` on its own proves nothing and must never be treated as proof.
        It was client-declared at registration until the self-declared-role hole
        was closed, so on a row that predates that fix it is an unverified
        claim. ``verification_status`` is the other half of the pair, and it is
        only ever written by an approved two-person verification decision.

        So the rule is a conjunction: an elevated role *and* the verification
        status that certifies it. Anything else — ``role='user'``, a blank
        status, a status that certifies a different role, or a role this map
        does not know — is False.

        This is the single definition of "verified"; ``apps.verification``
        permissions classes call it rather than re-deriving the comparison.
        """
        expected_status = self.ROLE_VERIFICATION_STATUSES.get(self.role)
        if expected_status is None:
            # role == 'user', or a role with no verification vocabulary.
            return False
        return self.verification_status == expected_status


class BuddyRelationship(TimestampedModel):
    STATUS_CHOICES = [
        ('pending', 'Pending'),
        ('confirmed', 'Confirmed'),
        ('declined', 'Declined'),
    ]

    from_user = models.ForeignKey(Profile, on_delete=models.CASCADE, related_name='buddy_sent')
    to_user = models.ForeignKey(Profile, on_delete=models.CASCADE, related_name='buddy_received')
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='pending')

    class Meta:
        db_table = 'profiles_buddy_relationship'
        unique_together = ('from_user', 'to_user')
        indexes = [
            models.Index(fields=['from_user', 'status']),
            models.Index(fields=['to_user', 'status']),
        ]


class BuddyInterest(TimestampedModel):
    """One-way interest signal on a buddy-search profile (a 'like').

    Deliberately NOT a mutual relationship: A liking B is independent of B
    liking A. The "liked you" back-signal is derived from the reverse row
    (`to_user=self`), so there is no reciprocal state to keep in sync.
    """
    from_user = models.ForeignKey(Profile, on_delete=models.CASCADE, related_name='interests_sent')
    to_user = models.ForeignKey(Profile, on_delete=models.CASCADE, related_name='interests_received')

    class Meta:
        db_table = 'profiles_buddy_interest'
        unique_together = ('from_user', 'to_user')
        constraints = [
            models.CheckConstraint(
                condition=~models.Q(from_user=models.F('to_user')),
                name='buddy_interest_not_self',
            ),
        ]
        indexes = [
            models.Index(fields=['to_user']),
            models.Index(fields=['from_user']),
        ]

    def __str__(self):
        return f'@{self.from_user.username} -> @{self.to_user.username}'


class FollowRelationship(TimestampedModel):
    follower = models.ForeignKey(Profile, on_delete=models.CASCADE, related_name='following')
    followee = models.ForeignKey(Profile, on_delete=models.CASCADE, related_name='followers')

    class Meta:
        db_table = 'profiles_follow_relationship'
        unique_together = ('follower', 'followee')
        indexes = [
            models.Index(fields=['follower']),
            models.Index(fields=['followee']),
        ]


class BlockRelationship(TimestampedModel):
    blocker = models.ForeignKey(Profile, on_delete=models.CASCADE, related_name='blocks_made')
    blocked = models.ForeignKey(Profile, on_delete=models.CASCADE, related_name='blocks_received')

    class Meta:
        db_table = 'profiles_block_relationship'
        unique_together = ('blocker', 'blocked')


class RecommendationFeedback(TimestampedModel):
    FEEDBACK_CHOICES = [
        ('not_interested', 'Not Interested'),
        ('irrelevant', 'Irrelevant'),
        ('already_connected', 'Already Connected'),
        ('helpful', 'Helpful'),
    ]

    viewer = models.ForeignKey(
        Profile, on_delete=models.CASCADE, related_name='recommendation_feedback_given'
    )
    target = models.ForeignKey(
        Profile, on_delete=models.CASCADE, related_name='recommendation_feedback_received'
    )
    feedback = models.CharField(max_length=20, choices=FEEDBACK_CHOICES)
    # Append-only history of {feedback, at} — the current value must never
    # erase what the user said before (needed for ranking evaluation).
    history = models.JSONField(default=list, blank=True)

    class Meta:
        db_table = 'profiles_recommendation_feedback'
        constraints = [
            models.UniqueConstraint(
                fields=['viewer', 'target'], name='unique_profile_recommendation_feedback'
            ),
            models.CheckConstraint(
                condition=~models.Q(viewer=models.F('target')),
                name='recommendation_feedback_not_self',
            ),
        ]
        indexes = [models.Index(fields=['viewer', 'feedback'], name='profiles_re_viewer__4ce10b_idx')]


class AccountabilityPing(TimestampedModel):
    TARGET_TYPE_CHOICES = [
        ('routine', 'Routine'),
        ('countdown', 'Countdown'),
        ('activity', 'Activity'),
        ('workout', 'Workout'),
        ('programme', 'Programme'),
        ('session', 'Session'),
        ('general', 'General'),
    ]
    REPLY_STATUS_CHOICES = [
        ('accepted', 'Accepted'),
        ('declined', 'Declined'),
        ('done', 'Done'),
        ('later', 'Later'),
    ]

    from_user = models.ForeignKey(Profile, on_delete=models.CASCADE, related_name='pings_sent')
    to_user = models.ForeignKey(Profile, on_delete=models.CASCADE, related_name='pings_received')
    message = models.CharField(max_length=100, default="How's your workout going? 💪")
    responded = models.BooleanField(default=False)
    target_type = models.CharField(max_length=20, choices=TARGET_TYPE_CHOICES, blank=True, default='')
    target_id = models.CharField(max_length=64, blank=True, default='')
    scheduled_at = models.DateTimeField(null=True, blank=True)
    reply_status = models.CharField(max_length=20, choices=REPLY_STATUS_CHOICES, blank=True, default='')
    reply_message = models.CharField(max_length=200, blank=True, default='')
    responded_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'profiles_accountability_ping'
        indexes = [
            models.Index(fields=['to_user', '-created_at']),
        ]

    def save(self, *args, **kwargs):
        # ``responded`` is the legacy boolean clients already read; keep it
        # in sync with the richer reply_status so the two never disagree.
        if self.reply_status:
            self.responded = True
        update_fields = kwargs.get('update_fields')
        if update_fields is not None and self.reply_status and 'responded' not in update_fields:
            kwargs['update_fields'] = [*update_fields, 'responded']
        super().save(*args, **kwargs)


#: Replies allowed on a ping thread, excluding the initial message. Senders
#: must alternate (see PingThreadMessagesView in views.py).
MAX_PING_REPLIES = 6


class PingMessage(TimestampedModel):
    """One message in an accountability ping thread.

    The first row (created by SendPing) is the initial ping itself; later
    rows are replies. Pings that predate threads have no rows — serializers
    synthesize the initial message from ``AccountabilityPing.message`` /
    ``from_user`` in that case, so no backfill is needed.
    """

    ping = models.ForeignKey(
        AccountabilityPing, on_delete=models.CASCADE, related_name='messages',
    )
    sender = models.ForeignKey(
        Profile, on_delete=models.CASCADE, related_name='ping_messages_sent',
    )
    body = models.CharField(max_length=200)
    reply_status = models.CharField(
        max_length=20, choices=AccountabilityPing.REPLY_STATUS_CHOICES,
        blank=True, default='',
    )

    class Meta:
        db_table = 'profiles_ping_message'
        ordering = ['created_at', 'id']
        indexes = [
            models.Index(fields=['ping', 'created_at']),
        ]

    def __str__(self):
        return f'PingMessage {self.id} on ping {self.ping_id}'


class SharedGoal(TimestampedModel):
    title = models.CharField(max_length=100)
    description = models.CharField(max_length=300, blank=True)
    target = models.CharField(max_length=100)
    buddies = models.ManyToManyField(Profile, related_name='shared_goals')
    created_by = models.ForeignKey(Profile, on_delete=models.CASCADE, related_name='goals_created')
    is_active = models.BooleanField(default=True)

    class Meta:
        db_table = 'profiles_shared_goal'


class BuddyMeetup(TimestampedModel):
    """A plan to meet up with a buddy, and whether it happened.

    Marking a meetup as met is what opens the rating: each person then says
    how it went, and their rating reaches the other after a few days so a
    rating cannot be written in the heat of the moment.
    """

    STATE_CHOICES = [
        ('planned', 'Planned'),
        ('met', 'Met'),
        ('cancelled', 'Cancelled'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    participants = models.ManyToManyField(Profile, related_name='buddy_meetups')
    state = models.CharField(max_length=12, choices=STATE_CHOICES, default='planned')
    scheduled_at = models.DateTimeField(null=True, blank=True)
    place = models.CharField(max_length=140, blank=True)
    note = models.CharField(max_length=280, blank=True)
    created_by = models.ForeignKey(
        Profile, on_delete=models.CASCADE, related_name='meetups_created',
    )
    met_at = models.DateTimeField(null=True, blank=True)
    met_by = models.ForeignKey(
        Profile, null=True, blank=True, on_delete=models.SET_NULL,
        related_name='meetups_marked',
    )

    class Meta:
        db_table = 'profiles_buddy_meetup'
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['state', '-created_at']),
            models.Index(fields=['created_by', '-created_at']),
        ]

    def __str__(self):
        return f'Meetup {self.pk} ({self.state})'

    def partner_for(self, profile):
        """The other person in the meetup, or None."""
        if profile is None:
            return None
        # A profile's primary key is its user, so its id is the user's.
        return next(
            (p for p in self.participants.all() if p.user_id != profile.user_id),
            None,
        )


class BuddyMeetupRating(TimestampedModel):
    """One person's rating of a meetup they attended.

    Each side rates independently. A rating is written the moment the
    meetup is marked as met, but it only reaches the other person after a
    few days — ``visible_at`` — so the rating reflects a considered view
    rather than the mood of the moment.
    """

    #: How long a rating waits before the other person sees it.
    VISIBLE_AFTER_DAYS = 3

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    meetup = models.ForeignKey(
        BuddyMeetup, on_delete=models.CASCADE, related_name='ratings',
    )
    rater = models.ForeignKey(
        Profile, on_delete=models.CASCADE, related_name='meetup_ratings',
    )
    score = models.PositiveSmallIntegerField(help_text='1 to 5 stars')
    note = models.CharField(max_length=280, blank=True)
    rated_at = models.DateTimeField(auto_now_add=True)
    visible_at = models.DateTimeField(
        help_text='When the other participant can see this rating.',
    )

    class Meta:
        db_table = 'profiles_buddy_meetup_rating'
        ordering = ['-rated_at']
        constraints = [
            models.UniqueConstraint(
                fields=['meetup', 'rater'], name='profiles_meetup_rating_once',
            ),
        ]
        indexes = [
            models.Index(fields=['meetup', '-rated_at']),
            models.Index(fields=['rater', '-rated_at']),
        ]

    def __str__(self):
        return f'{self.score} stars by @{self.rater.username}'

    def save(self, *args, **kwargs):
        if not self.visible_at:
            self.visible_at = timezone.now() + timedelta(days=self.VISIBLE_AFTER_DAYS)
        if self.score is not None:
            self.score = max(1, min(5, int(self.score)))
        super().save(*args, **kwargs)

    def visible_to(self, profile) -> bool:
        """Whether ``profile`` may see this rating."""
        if profile is None:
            return False
        if profile.user_id == self.rater_id:
            return True
        return self.visible_at <= timezone.now()


class BuddySearchProfile(TimestampedModel):
    """Opt-in 'looking for a buddy' profile (walk/run/gym/hike/...).

    Location is radius-only: lat/lng are stored for distance computation but
    never exposed for other users — APIs return banded distance_km only.
    Dating/romance intents are intentionally excluded (deferred).
    """

    INTENT_CHOICES = [
        'walk', 'run', 'gym', 'hike', 'cycle', 'swim', 'football', 'other',
        'live_cohost', 'trainer', 'coach', 'book_club', 'friend',
    ]
    MODE_CHOICES = ['virtual', 'hybrid', 'in_person', 'neighbourhood']
    VISIBILITY_CHOICES = [
        ('public', 'Public'),
        ('buddies', 'Buddies only'),
        ('hidden', 'Hidden'),
    ]

    profile = models.OneToOneField(
        Profile, on_delete=models.CASCADE, primary_key=True, related_name='search_profile'
    )
    intents = models.JSONField(default=list, blank=True)
    display_name = models.CharField(max_length=50, blank=True)
    custom_intent = models.CharField(max_length=100, blank=True)
    modes = models.JSONField(default=list, blank=True)
    bio = models.CharField(max_length=500, blank=True)
    goals = models.JSONField(default=list, blank=True)
    # Opt-in age only: hashed DOB + derived 3-5y band label (no raw date stored).
    dob_hash = models.CharField(max_length=64, blank=True)
    age_band = models.CharField(max_length=10, blank=True)
    photos = models.JSONField(default=list, blank=True)
    neighbourhood = models.CharField(max_length=100, blank=True)
    latitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    longitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    location_updated_at = models.DateTimeField(null=True, blank=True)
    # Null = auto (5 km dense / 10 km sparse, see common.geo).
    search_radius_km = models.FloatField(null=True, blank=True)
    available_now = models.BooleanField(default=False)
    available_until = models.DateTimeField(null=True, blank=True)
    pace = models.CharField(max_length=20, blank=True)
    visibility = models.CharField(max_length=10, choices=VISIBILITY_CHOICES, default='public')
    incognito = models.BooleanField(default=False)
    # The viewer's distance to this profile is derived server-side from
    # coords and never exposes raw coordinates. Users can hide the distance
    # label on their profile while still being discoverable by location.
    show_distance = models.BooleanField(default=True)

    # Optional self-described details. Sensitive fields are visible by default
    # but each has its own visibility toggle (owner can hide per field).
    dietary_preference = models.CharField(max_length=120, blank=True)
    religion = models.CharField(max_length=120, blank=True)
    political_leaning = models.CharField(max_length=120, blank=True)
    ethnicity = models.CharField(max_length=120, blank=True)
    show_age_range = models.BooleanField(default=True)
    show_dietary_preference = models.BooleanField(default=True)
    show_religion = models.BooleanField(default=True)
    show_political_leaning = models.BooleanField(default=True)
    show_ethnicity = models.BooleanField(default=True)

    class Meta:
        db_table = 'profiles_buddy_search_profile'
        indexes = [
            models.Index(fields=['available_now']),
            models.Index(fields=['latitude', 'longitude']),
        ]

    def __str__(self):
        return f'search:{self.profile.username}'
