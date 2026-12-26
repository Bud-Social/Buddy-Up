from uuid import uuid4

from django.db import models
from common.models import TimestampedModel
from common.age_gating import CONTENT_RATING_CHOICES, CONTENT_RATING_DEFAULT


# Canonical live categories returned by GET /api/v1/lives/categories/.
# ``icon`` values are Lucide icon names (kebab-case) for the Flutter client.
LIVE_CATEGORIES = [
    {'value': 'strength', 'label': 'Strength', 'icon': 'dumbbell', 'color': '#ef4444'},
    {'value': 'cardio', 'label': 'Cardio', 'icon': 'heart-pulse', 'color': '#ec4899'},
    {'value': 'hiit', 'label': 'HIIT', 'icon': 'zap', 'color': '#f97316'},
    {'value': 'yoga', 'label': 'Yoga', 'icon': 'flower-2', 'color': '#8b5cf6'},
    {'value': 'pilates', 'label': 'Pilates', 'icon': 'circle-dot', 'color': '#06b6d4'},
    {'value': 'stretching', 'label': 'Stretching', 'icon': 'stretch-horizontal', 'color': '#14b8a6'},
    {'value': 'nutrition_talk', 'label': 'Nutrition Talk', 'icon': 'salad', 'color': '#22c55e'},
    {'value': 'q&a', 'label': 'Q&A', 'icon': 'message-circle-question', 'color': '#3b82f6'},
    {'value': 'challenge', 'label': 'Challenge', 'icon': 'trophy', 'color': '#eab308'},
    {'value': 'other', 'label': 'Other', 'icon': 'layout-grid', 'color': '#6b7280'},
]


class BuddyLive(TimestampedModel):
    MEDIA_MODE_CHOICES = [
        ('audio_only', 'Audio only'),
        ('host_video', 'Host video; audience listens or requests to speak'),
        ('speaker_stage', 'Host video; approved speakers may use audio or video'),
        ('everyone_av', 'Video and audio available to everyone'),
    ]
    LIVE_TYPES = [
        ('open_sweat', 'Open Sweat'),
        ('buddy_circle', 'Buddy Circle'),
        ('gym_live', 'Gym Live'),
        ('pt_session_live', 'PT Session Live'),
        ('random_drop', 'Random Drop'),
        ('practitioner_live', 'Practitioner Live'),
        ('audio', 'Audio Live'),
    ]
    ACCESS_CHOICES = [
        ('public', 'Public'),
        ('buddies', 'Buddies Only'),
        ('gym_members', 'Gym Members'),
        ('private', 'Only Me'),
    ]
    STATUS_CHOICES = [
        ('scheduled', 'Scheduled'),
        ('live', 'Live'),
        ('ended', 'Ended'),
    ]
    RECORDING_CONSENT_CHOICES = [
        ('auto_record', 'Auto-record for replays'),
        ('opt_out', 'Opt out of auto-recording'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    host = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='hosted_lives')
    title = models.CharField(max_length=80)
    audience_note = models.CharField(
        max_length=240, blank=True,
        help_text='Optional prompt or short overlay shown to the live audience.',
    )
    live_type = models.CharField(max_length=20, choices=LIVE_TYPES)
    media_mode = models.CharField(
        max_length=20, choices=MEDIA_MODE_CHOICES, default='host_video',
    )
    category = models.CharField(max_length=50)
    content_rating = models.CharField(
        max_length=10, choices=CONTENT_RATING_CHOICES, default=CONTENT_RATING_DEFAULT,
    )
    access = models.CharField(max_length=15, choices=ACCESS_CHOICES, default='public')
    artifact_fee = models.JSONField(null=True, blank=True)
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='lives')
    # A live can belong to a community instead of a gym. The two owner FKs are
    # mutually exclusive; see the constraint below.
    community = models.ForeignKey(
        'messaging.Conversation', null=True, blank=True,
        on_delete=models.SET_NULL, related_name='lives',
    )
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='scheduled')
    started_at = models.DateTimeField(null=True, blank=True)
    ended_at = models.DateTimeField(null=True, blank=True)
    viewer_peak = models.IntegerField(default=0)
    replay_url = models.URLField(blank=True)
    replay_saved = models.BooleanField(default=False)
    agora_channel = models.CharField(max_length=100, blank=True)
    mux_asset_id = models.CharField(max_length=100, blank=True)
    mux_playback_id = models.CharField(max_length=100, blank=True)
    # Populated asynchronously once the replay exists; empty until the
    # transcription service has processed it. Moderators read this when a
    # recording is flagged, so it is deliberately not exposed on the public
    # live serializer.
    transcript = models.TextField(blank=True)
    livekit_egress_id = models.CharField(max_length=100, blank=True)
    client_recording_session_id = models.CharField(max_length=100, blank=True)
    # ── Recording / moderation archive ─────────────────────────────────
    # Server-authoritative lifecycle of the master recording (LiveKit
    # Egress MP4, or a stitched client replay). Deliberately separate from
    # `status`, which is the broadcast lifecycle: a live can be `ended`
    # while its recording is still `processing` or `ready` for review.
    RECORDING_STATUS_CHOICES = [
        ('not_recorded', 'Not Recorded'),
        ('recording', 'Recording'),
        ('stopped', 'Stopped'),
        ('processing', 'Processing'),
        ('ready', 'Ready'),
        ('failed', 'Failed'),
    ]
    recording_status = models.CharField(
        max_length=15, choices=RECORDING_STATUS_CHOICES, default='not_recorded',
    )
    # Mux adaptive-streaming (HLS) distribution lifecycle for replays.
    MUX_STATUS_CHOICES = [
        ('not_created', 'Not Created'),
        ('created', 'Created'),
        ('ready', 'Ready'),
        ('failed', 'Failed'),
    ]
    mux_status = models.CharField(
        max_length=15, choices=MUX_STATUS_CHOICES, default='not_created',
    )
    mux_processing_error = models.TextField(blank=True)
    # S3 object key of the durable master MP4 that backs both the public
    # replay (`replay_url`) and the staff moderation archive. The public
    # `replay_url` may be a short-lived presigned link; this key lets staff
    # always mint a fresh one for review regardless of link expiry.
    recording_archive_key = models.CharField(max_length=255, blank=True)
    # Watermarked derivative of the master recording (ffmpeg render; see
    # tasks.render_watermarked_replay). '' = never requested.
    WATERMARK_STATUS_CHOICES = [
        ('', 'Not Requested'),
        ('processing', 'Processing'),
        ('ready', 'Ready'),
        ('failed', 'Failed'),
    ]
    watermarked_replay_key = models.CharField(max_length=255, blank=True)
    watermark_status = models.CharField(
        max_length=15, choices=WATERMARK_STATUS_CHOICES, blank=True, default='',
    )
    co_hosts = models.ManyToManyField('profiles.Profile', blank=True, related_name='co_hosted_lives')
    scheduled_for = models.DateTimeField(null=True, blank=True)
    is_recurring = models.BooleanField(default=False)
    recurrence_rule = models.CharField(max_length=200, blank=True)
    equipment_list = models.JSONField(default=list)
    # Fee schedule for gym lives: both an empty dict means "free". A charged
    # gym live fills whichever applies — the join flow and the RSVP endpoint
    # pick between member/non-member price off the viewer's membership.
    member_fee_artifacts = models.JSONField(null=True, blank=True)
    non_member_fee_artifacts = models.JSONField(null=True, blank=True)
    # Link this live to the marketplace event it belongs to (the event row
    # also points here this direction is just an easy lookup from the room).
    linked_event = models.ForeignKey(
        'marketplace.MarketplaceEvent', null=True, blank=True,
        on_delete=models.SET_NULL, related_name='linked_lives',
    )
    recording_consent = models.CharField(
        max_length=20, choices=RECORDING_CONSENT_CHOICES, default='auto_record',
    )
    reminders_sent = models.JSONField(default=list)

    class Meta:
        db_table = 'lives_buddy_live'
        indexes = [
            models.Index(fields=['status', 'scheduled_for']),
            models.Index(fields=['live_type']),
            models.Index(fields=['host', '-created_at']),
            models.Index(fields=['gym', 'status']),
            models.Index(fields=['community', 'status']),
        ]
        constraints = [
            models.CheckConstraint(
                condition=~(
                    models.Q(gym__isnull=False) & models.Q(community__isnull=False)
                ),
                name='lives_live_not_both_gym_and_community',
            ),
        ]


class LiveRSVP(TimestampedModel):
    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    live = models.ForeignKey(BuddyLive, on_delete=models.CASCADE, related_name='rsvps')
    user = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='live_rsvps')
    fee_paid = models.JSONField(default=dict)
    # Reminder before start, in minutes. Default matches the product promise:
    # 30 minutes. 0 = no reminder; the viewer picks at RSVP time.
    reminder_minutes = models.PositiveIntegerField(default=30)
    # Minutes values already sent to this RSVP, so a re-saved preference does
    # not double-fire. Reset on cancel+re-RSVP.
    reminder_sent = models.JSONField(default=list)

    class Meta:
        db_table = 'lives_rsvp'
        unique_together = ['live', 'user']


class LiveAttendee(TimestampedModel):
    ROLE_CHOICES = [
        ('host', 'Host'),
        ('co_host', 'Co-Host'),
        ('attendee', 'Attendee'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    live = models.ForeignKey(BuddyLive, on_delete=models.CASCADE, related_name='attendees')
    user = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='live_attendances')
    role = models.CharField(max_length=10, choices=ROLE_CHOICES, default='attendee')
    joined_at = models.DateTimeField(auto_now_add=True)
    left_at = models.DateTimeField(null=True, blank=True)
    is_removed = models.BooleanField(default=False)

    class Meta:
        db_table = 'lives_attendee'
        verbose_name = 'Live Attendee'
        verbose_name_plural = 'Live Attendees'
        unique_together = ('live', 'user')
        indexes = [
            models.Index(fields=['live', '-joined_at']),
            models.Index(fields=['user', '-joined_at']),
        ]


class LiveReplayView(TimestampedModel):
    """Durable unique-viewer record for saved live replays.

    One row per (live, viewer), ever — repeats bump ``views`` without
    creating new unique viewers. The host's own replays are never counted.
    """

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    live = models.ForeignKey(BuddyLive, on_delete=models.CASCADE, related_name='replay_views')
    viewer = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='live_replay_views')
    last_seen = models.DateTimeField(auto_now=True)
    views = models.PositiveIntegerField(default=1)

    class Meta:
        db_table = 'lives_replay_view'
        unique_together = ('live', 'viewer')
        indexes = [
            models.Index(fields=['live', '-created_at']),
            models.Index(fields=['viewer', '-created_at']),
        ]

    def __str__(self):
        return f'{self.viewer_id} replayed {self.live_id} x{self.views}'


class LiveFeedback(TimestampedModel):
    """A viewer's rating of a live, upsertable while the host has it pinned.

    One row per (live, viewer) — feedback is one tap, not a form, so a
    second submission is an edit rather than a new vote. The host sees the
    aggregate and recent comments; the viewer sees only their own.
    """

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    live = models.ForeignKey(BuddyLive, on_delete=models.CASCADE, related_name='feedback')
    user = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='live_feedback')
    rating = models.PositiveSmallIntegerField()
    comment = models.CharField(max_length=500, blank=True)
    # Free-form tags like 'coaching'/'audio'/'equipment' for aggregated reporting.
    tags = models.JSONField(default=list)

    class Meta:
        db_table = 'lives_feedback'
        unique_together = ('live', 'user')
        indexes = [models.Index(fields=['live', '-created_at'])]

    def __str__(self):
        return f'{self.user_id} rated {self.live_id} {self.rating}'


class LivePoll(TimestampedModel):
    """A host-scheduled audience poll shown a few minutes into a live.

    ``show_after_seconds`` is the offset from creation; Celery fires the
    broadcast at that mark. ``dispatched_at`` is stamped when the poll goes
    out, so a late joiner can still fetch it and the vote window is anchored
    to when the audience actually saw it.
    """

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    live = models.ForeignKey(BuddyLive, on_delete=models.CASCADE, related_name='polls')
    host = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='hosted_polls')
    question = models.CharField(max_length=200)
    options = models.JSONField(default=list)
    show_after_seconds = models.PositiveIntegerField(default=300)
    duration_seconds = models.PositiveIntegerField(default=60)
    dispatched_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'lives_poll'
        ordering = ['-created_at']

    @property
    def ends_at(self):
        if not self.dispatched_at:
            return None
        from datetime import timedelta
        return self.dispatched_at + timedelta(seconds=self.duration_seconds)

    def __str__(self):
        return f'poll {self.question[:40]}'


class LivePollVote(TimestampedModel):
    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    poll = models.ForeignKey(LivePoll, on_delete=models.CASCADE, related_name='votes')
    user = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='live_poll_votes')
    option = models.PositiveSmallIntegerField()

    class Meta:
        db_table = 'lives_poll_vote'
        unique_together = ('poll', 'user')

    def __str__(self):
        return f'{self.user_id} -> {self.poll_id}:{self.option}'


class LiveNotInterested(TimestampedModel):
    """Viewer asked not to be shown this live in the browser again."""

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    live = models.ForeignKey(BuddyLive, on_delete=models.CASCADE, related_name='not_interested')
    user = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='lives_not_interested')

    class Meta:
        db_table = 'lives_not_interested'
        unique_together = ('live', 'user')


class LiveHostMute(TimestampedModel):
    """Viewer asked to never be recommended lives from this host again."""

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    host = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='host_mutes')
    user = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='muted_live_hosts')

    class Meta:
        db_table = 'lives_host_mute'
        unique_together = ('host', 'user')
