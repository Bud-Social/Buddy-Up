from uuid import uuid4
from django.db import models
from django.utils import timezone
from common.models import TimestampedModel, SoftDeleteModel


class Conversation(TimestampedModel):
    ORIGIN_CHOICES = [
        ('direct', 'Direct'),
        ('discovery', 'Discovery'),
        ('buddy', 'Buddy'),
        ('group', 'Group'),
        ('community', 'Community'),
    ]

    KIND_CHOICES = [
        ('main', 'Main'),
        ('buddy', 'Buddy'),
        ('gym', 'Gym'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    participants = models.ManyToManyField('profiles.Profile', related_name='conversations')
    is_group = models.BooleanField(default=False)
    # Canonical key for 1:1 conversations (sorted pair). Populated on save;
    # enforces that only one main/buddy thread exists between any two
    # profiles. Empty for group/community/gym threads.
    pair_key = models.CharField(max_length=100, blank=True, default='', db_index=True)
    # How this conversation came about: opened directly, via discovery/buddy
    # search, auto-created on buddy confirmation, group, or community.
    origin = models.CharField(max_length=20, choices=ORIGIN_CHOICES, default='direct', db_index=True)
    # Which inbox this conversation belongs to. Buddy chats live in their own
    # inbox so they never mix with the rest of the messaging, and promoting a
    # chat to a buddy relationship moves it rather than duplicating it.
    kind = models.CharField(max_length=10, choices=KIND_CHOICES, default='main', db_index=True)
    # Set when a discovery DM is promoted to a buddy relationship.
    promoted_at = models.DateTimeField(null=True, blank=True)
    group_name = models.CharField(max_length=100, blank=True)
    group_avatar_url = models.URLField(blank=True)
    group_gym = models.ForeignKey(
        'gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='group_chats'
    )
    last_message_text = models.CharField(max_length=200, blank=True)
    last_message_at = models.DateTimeField(null=True, blank=True)
    created_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True, on_delete=models.SET_NULL, related_name='created_conversations'
    )
    sub_channel = models.CharField(max_length=50, blank=True)
    # A flag set while a call is active in this DM
    call_in_progress = models.BooleanField(default=False)
    # Community (community group chat) extras
    is_community = models.BooleanField(default=False)
    description = models.TextField(blank=True)
    cover_url = models.URLField(blank=True)
    invite_code = models.CharField(max_length=12, blank=True, db_index=True)
    is_public = models.BooleanField(default=False)

    class Meta:
        db_table = 'messaging_conversation'
        indexes = [
            models.Index(fields=['is_group', 'last_message_at']),
            models.Index(fields=['group_gym']),
            models.Index(fields=['pair_key']),
        ]
        constraints = [
            # Only non-empty pair_keys are deduplicated — group/community/gym
            # threads keep whatever uniqueness the app gives them.
            models.UniqueConstraint(
                fields=['pair_key'],
                condition=models.Q(pair_key__gt=''),
                name='unique_conversation_pair_key',
            ),
        ]

    @property
    def member_count(self):
        return self.memberships.count()

    @staticmethod
    def pair_key_for(profile_a, profile_b):
        parts = sorted([str(profile_a.user_id), str(profile_b.user_id)])
        return '|'.join(parts)

    def save(self, *args, **kwargs):
        super().save(*args, **kwargs)

    @classmethod
    def get_or_create_1to1(cls, profile_a, profile_b, **defaults):
        """Fetch or create the canonical main/buddy thread between two profiles.

        Also guarantees the `participants` M2M is populated exactly once.
        """
        key = cls.pair_key_for(profile_a, profile_b)
        match = cls.objects.filter(pair_key=key).first()
        if match:
            if match.participants.count() == 0:
                match.participants.set([profile_a, profile_b])
            return match, False
        defaults.setdefault('is_group', False)
        defaults.setdefault('pair_key', key)
        match, created = cls.objects.get_or_create(pair_key=key, defaults=defaults)
        if created:
            match.participants.set([profile_a, profile_b])
        return match, created

    def __str__(self):
        return f'Conversation {self.id}'


class ConversationPreference(TimestampedModel):
    """Per-user view state for a conversation (archive/mute/pin).

    Kept on its own model so a group thread can be archived for one member
    without affecting anyone else.
    """

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    conversation = models.ForeignKey(
        Conversation, on_delete=models.CASCADE, related_name='preferences'
    )
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='conversation_preferences'
    )
    is_archived = models.BooleanField(default=False, db_index=True)
    is_muted = models.BooleanField(default=False)
    is_pinned = models.BooleanField(default=False)

    class Meta:
        db_table = 'messaging_conversation_preference'
        constraints = [
            models.UniqueConstraint(
                fields=['conversation', 'profile'],
                name='unique_conversation_preference',
            ),
        ]
        indexes = [
            models.Index(fields=['profile', 'is_archived']),
        ]

    def __str__(self):
        return f'{self.profile_id}:{self.conversation_id} archived={self.is_archived}'


class ConversationPromotion(TimestampedModel):
    """A mutual-consent request to promote a DM into a buddy relationship.

    Both participants must agree: the requester opens it, the other participant
    responds. Accepting creates the confirmed BuddyRelationship and stamps the
    conversation as promoted.
    """

    STATUS_CHOICES = [
        ('pending', 'Pending'),
        ('accepted', 'Accepted'),
        ('declined', 'Declined'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    conversation = models.OneToOneField(
        Conversation, on_delete=models.CASCADE, related_name='promotion'
    )
    requested_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='conversation_promotions',
    )
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='pending')
    responded_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'messaging_conversation_promotion'

    def __str__(self):
        return f'Promotion for {self.conversation_id} ({self.status})'


def _generate_invite_code() -> str:
    """Short, unguessable 6-character uppercase invite code for community joining."""
    import secrets
    alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'
    for _ in range(100):
        code = ''.join(secrets.choice(alphabet) for _ in range(6))
        if not Conversation.objects.filter(invite_code=code).exists():
            return code
    return ''.join(secrets.choice(alphabet) for _ in range(6))


class ConversationMembership(TimestampedModel):
    ROLE_CHOICES = [
        ('owner', 'Owner'),
        ('admin', 'Admin'),
        ('member', 'Member'),
    ]

    conversation = models.ForeignKey(
        Conversation, on_delete=models.CASCADE, related_name='memberships'
    )
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='conversation_memberships'
    )
    role = models.CharField(max_length=10, choices=ROLE_CHOICES, default='member')

    class Meta:
        db_table = 'messaging_conversation_membership'
        unique_together = ('conversation', 'profile')

    def __str__(self):
        return f'{self.profile} @ {self.conversation} ({self.role})'


class Message(TimestampedModel, SoftDeleteModel):
    MESSAGE_TYPES = [
        ('text', 'Text'),
        ('photo', 'Photo'),
        ('video', 'Video'),
        ('voice', 'Voice Note'),
        ('document', 'Document'),
        ('location', 'Location'),
        ('poll', 'Poll'),
        ('event', 'Event'),
        ('workout_log', 'Workout Log'),
        ('meal_plan', 'Meal Plan'),
        ('artifact_tip', 'Artifact Tip'),
        ('accountability_ping', 'Accountability Ping'),
        ('call_log', 'Call Log'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    conversation = models.ForeignKey(Conversation, on_delete=models.CASCADE, related_name='messages')
    sender = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='sent_messages')
    message_type = models.CharField(max_length=25, choices=MESSAGE_TYPES, default='text')
    body = models.TextField(blank=True)
    media_url = models.URLField(blank=True, max_length=1000)
    media_mime = models.CharField(max_length=100, blank=True)  # e.g. image/jpeg
    file_name = models.CharField(max_length=255, blank=True)
    reply_to = models.ForeignKey('self', null=True, blank=True, on_delete=models.SET_NULL, related_name='replies')
    metadata = models.JSONField(default=dict)
    is_read = models.BooleanField(default=False)
    # View-once media (photo/video/voice/audio): the recipient may open the
    # payload exactly once. The sender keeps their own copy.
    view_once = models.BooleanField(default=False)
    view_once_opened_at = models.DateTimeField(null=True, blank=True)
    # E2E (client-side) envelope flag. The body holds an opaque ciphertext
    # envelope; the server stores and relays it but never decrypts it.
    is_encrypted = models.BooleanField(default=False)
    # Per-user soft delete: list of user_ids who have deleted this message for themselves
    deleted_for = models.JSONField(default=list)

    class Meta:
        db_table = 'messaging_message'
        ordering = ['created_at']
        indexes = [
            models.Index(fields=['conversation', '-created_at']),
            models.Index(fields=['sender']),
        ]


class E2EKey(TimestampedModel):
    """A user's X25519 E2E public key (registered by the client).

    Only the PUBLIC key lives here; the private key stays on the client's
    secure storage. The server uses these to relay envelopes but never
    holds the material needed to decrypt them.
    """
    profile = models.OneToOneField(
        'profiles.Profile', on_delete=models.CASCADE, related_name='e2e_key',
    )
    key_id = models.CharField(max_length=64, unique=True)
    # Base64-encoded raw X25519 public key (32 bytes).
    public_key = models.TextField()
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = 'messaging_e2e_key'

    def __str__(self):
        return f'E2EKey {self.profile.username} ({self.key_id})'


class MessageReaction(TimestampedModel):
    message = models.ForeignKey(Message, on_delete=models.CASCADE, related_name='reactions')
    user = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='message_reactions')
    emoji = models.CharField(max_length=10)

    class Meta:
        db_table = 'messaging_message_reaction'
        unique_together = ('message', 'user', 'emoji')


class CallLog(TimestampedModel):
    CALL_TYPES = [('audio', 'Audio'), ('video', 'Video')]
    CALL_STATUS = [
        ('initiated', 'Initiated'),
        ('ringing', 'Ringing'),
        ('answered', 'Answered'),
        ('declined', 'Declined'),
        ('missed', 'Missed'),
        ('ended', 'Ended'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    conversation = models.ForeignKey(Conversation, on_delete=models.CASCADE, related_name='call_logs')
    caller = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='calls_made'
    )
    callee = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='calls_received'
    )
    call_type = models.CharField(max_length=10, choices=CALL_TYPES, default='audio')
    status = models.CharField(max_length=15, choices=CALL_STATUS, default='initiated')
    duration_seconds = models.IntegerField(default=0)
    ended_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'messaging_call_log'
        indexes = [
            models.Index(fields=['conversation', '-created_at']),
            models.Index(fields=['caller']),
            models.Index(fields=['callee']),
        ]


class CallSession(TimestampedModel):
    """A multi-party LiveKit call inside a conversation (DM, group, or community).

    One live session per conversation at a time. Any member can join an
    existing ringing/active session instead of starting a second one.
    """
    CALL_TYPES = [('audio', 'Audio'), ('video', 'Video')]
    CALL_STATUS = [
        ('ringing', 'Ringing'),
        ('active', 'Active'),
        ('ended', 'Ended'),
        ('missed', 'Missed'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    conversation = models.ForeignKey(Conversation, on_delete=models.CASCADE, related_name='call_sessions')
    initiated_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True, on_delete=models.SET_NULL, related_name='initiated_call_sessions'
    )
    call_type = models.CharField(max_length=10, choices=CALL_TYPES, default='audio')
    status = models.CharField(max_length=15, choices=CALL_STATUS, default='ringing')
    # Stable LiveKit room name shared by every participant of this session.
    room_name = models.CharField(max_length=80, blank=True, db_index=True)
    started_at = models.DateTimeField(null=True, blank=True)
    ended_at = models.DateTimeField(null=True, blank=True)
    # ── LiveKit room-composite egress recording ────────────────────────
    RECORDING_STATUS_CHOICES = [
        ('not_recorded', 'Not Recorded'),
        ('recording', 'Recording'),
        ('stopped', 'Stopped'),
        ('processing', 'Processing'),
        ('ready', 'Ready'),
        ('failed', 'Failed'),
    ]
    egress_id = models.CharField(max_length=100, blank=True)
    recording_status = models.CharField(
        max_length=15, choices=RECORDING_STATUS_CHOICES, default='not_recorded',
    )
    recording_key = models.CharField(max_length=255, blank=True)

    class Meta:
        db_table = 'messaging_call_session'
        indexes = [
            models.Index(fields=['conversation', '-created_at']),
            models.Index(fields=['status']),
        ]

    def __str__(self):
        return f'Call {self.call_type} in {self.conversation_id} ({self.status})'

    @property
    def duration_seconds(self) -> int:
        if not self.started_at:
            return 0
        end = self.ended_at or timezone.now()
        return max(0, int((end - self.started_at).total_seconds()))


class CallParticipant(TimestampedModel):
    """Membership of a profile in a specific CallSession."""
    session = models.ForeignKey(CallSession, on_delete=models.CASCADE, related_name='participants')
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='call_participations'
    )
    joined_at = models.DateTimeField(null=True, blank=True)
    left_at = models.DateTimeField(null=True, blank=True)
    # Set when this participant declined an invitation while it was ringing.
    declined = models.BooleanField(default=False)

    class Meta:
        db_table = 'messaging_call_participant'
        unique_together = ('session', 'profile')

    def __str__(self):
        return f'{self.profile} in {self.session_id}'


class CommunityPostRepost(models.Model):
    """Link table: a user reposted a community post."""

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    post = models.ForeignKey(
        'CommunityPost', on_delete=models.CASCADE, related_name='reposts'
    )
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='community_post_reposts'
    )
    # Gym-actor reposts same pattern as feed's PostRepost — acting member
    # retained as audit trail, gym row is the displayed identity.
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='community_post_reposts')
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = 'messaging_community_post_repost'
        unique_together = ('post', 'profile')
        indexes = [
            models.Index(fields=['post', '-created_at']),
            models.Index(fields=['profile', '-created_at']),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['post', 'gym'],
                condition=models.Q(gym__isnull=False),
                name='unique_community_gym_repost',
            ),
        ]


class CommunityPostSave(models.Model):
    """Link table: a user saved a community post."""

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    post = models.ForeignKey(
        'CommunityPost', on_delete=models.CASCADE, related_name='saves'
    )
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='community_post_saves'
    )
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='community_post_saves')
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = 'messaging_community_post_save'
        unique_together = ('post', 'profile')
        indexes = [
            models.Index(fields=['post', '-created_at']),
            models.Index(fields=['profile', '-created_at']),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['post', 'gym'],
                condition=models.Q(gym__isnull=False),
                name='unique_community_gym_save',
            ),
        ]


class CommunityPostReaction(models.Model):
    """Link table: a user reacted to a community post (beyond like)."""

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    post = models.ForeignKey(
        'CommunityPost', on_delete=models.CASCADE, related_name='reactions'
    )
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='community_post_reactions'
    )
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='community_post_reactions')
    reaction_type = models.CharField(max_length=20, default='fire')
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = 'messaging_community_post_reaction'
        unique_together = ('post', 'profile', 'reaction_type')
        indexes = [
            models.Index(fields=['post', 'reaction_type']),
            models.Index(fields=['profile', '-created_at']),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['post', 'gym', 'reaction_type'],
                condition=models.Q(gym__isnull=False),
                name='unique_community_gym_reaction',
            ),
        ]


class CommunityPost(TimestampedModel):
    """A post in a community's feed (announcements, updates, discussions)."""

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    conversation = models.ForeignKey(
        Conversation, on_delete=models.CASCADE, related_name='community_posts'
    )
    author = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='community_posts'
    )
    body = models.TextField(blank=True)
    media_url = models.URLField(blank=True, max_length=1000)
    media_mime = models.CharField(max_length=100, blank=True)
    is_pinned = models.BooleanField(default=False)
    # Denormalised for cheap feed sorting/filtering
    like_count = models.PositiveIntegerField(default=0)
    comment_count = models.PositiveIntegerField(default=0)
    repost_count = models.PositiveIntegerField(default=0)
    share_count = models.PositiveIntegerField(default=0)
    save_count = models.PositiveIntegerField(default=0)
    view_count = models.PositiveIntegerField(default=0)
    is_repost = models.BooleanField(default=False)
    original_post_id = models.UUIDField(null=True, blank=True)
    is_anonymous = models.BooleanField(default=False)
    # Pre-review visibility marker, mirroring feed.Post.moderation_status.
    # 'limited' means the author and moderators still see it while a flag is
    # reviewed; 'removed' mirrors a standing takedown. The takedown table stays
    # authoritative for removals; this column is the cheap listing filter.
    MODERATION_STATUS_CHOICES = [
        ('clean', 'Clean'),
        ('limited', 'Limited pending review'),
        ('removed', 'Removed'),
    ]
    moderation_status = models.CharField(
        max_length=20,
        choices=MODERATION_STATUS_CHOICES,
        default='clean',
        db_index=True,
    )
    moderation_reason = models.CharField(max_length=50, blank=True, default='')
    # Author-supplied context: personal-experience disclosure and links to
    # evidence for health/performance claims. Shown on the card so a personal
    # anecdote is distinguishable from a professional claim.
    is_personal_experience = models.BooleanField(default=False)
    evidence_links = models.JSONField(default=list, blank=True)

    def __str__(self):
        return f'Post {self.id} in {self.conversation}'

    class Meta:
        db_table = 'messaging_community_post'
        ordering = ['-is_pinned', '-created_at']
        indexes = [
            models.Index(fields=['conversation', '-created_at']),
            models.Index(fields=['conversation', 'author']),
            models.Index(fields=['conversation', 'is_repost']),
        ]


class CommunityPostLike(TimestampedModel):
    post = models.ForeignKey(CommunityPost, on_delete=models.CASCADE, related_name='likes')
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='community_post_likes'
    )
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='community_post_likes')

    class Meta:
        db_table = 'messaging_community_post_like'
        unique_together = ('post', 'profile')
        indexes = [
            models.Index(fields=['post', 'profile']),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['post', 'gym'],
                condition=models.Q(gym__isnull=False),
                name='unique_community_gym_like',
            ),
        ]


class CommunityPostComment(TimestampedModel):
    MEDIA_TYPE_CHOICES = [
        ('text', 'Text'),
        ('image', 'Image'),
        ('gif', 'GIF'),
        ('sticker', 'Sticker'),
        ('video', 'Video'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    post = models.ForeignKey(
        CommunityPost, on_delete=models.CASCADE, related_name='comments'
    )
    author = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='community_post_comments'
    )
    # Set when the comment is written as a gym; acting staff stays in `author`.
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='community_post_comments')
    body = models.TextField(blank=True)
    media_type = models.CharField(max_length=10, choices=MEDIA_TYPE_CHOICES, default='text')
    media_url = models.URLField(blank=True, max_length=1000)
    sticker_pack = models.CharField(max_length=50, blank=True)
    reply_to = models.ForeignKey(
        'self', null=True, blank=True, on_delete=models.CASCADE, related_name='replies'
    )

    class Meta:
        db_table = 'messaging_community_post_comment'
        ordering = ['created_at']
        indexes = [
            models.Index(fields=['post', 'created_at']),
        ]


class CommunityPostCommentLike(TimestampedModel):
    comment = models.ForeignKey(
        CommunityPostComment, on_delete=models.CASCADE, related_name='likes'
    )
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='community_post_comment_likes'
    )
    # Set when the like is given as a gym; acting staff stays in `profile`.
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='community_post_comment_likes')

    class Meta:
        db_table = 'messaging_community_post_comment_like'
        unique_together = ('comment', 'profile')
        constraints = [
            models.UniqueConstraint(
                fields=['comment', 'gym'],
                condition=models.Q(gym__isnull=False),
                name='unique_community_gym_comment_like',
            ),
        ]


class CommunityPostShare(TimestampedModel):
    post = models.ForeignKey(
        CommunityPost, on_delete=models.CASCADE, related_name='shares'
    )
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='community_post_shares'
    )

    class Meta:
        db_table = 'messaging_community_post_share'
        unique_together = ('post', 'profile')
