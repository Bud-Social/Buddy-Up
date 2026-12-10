from uuid import uuid4

from django.db import models
from django.db.models import Q
from common.models import TimestampedModel, SoftDeleteModel
from common.age_gating import CONTENT_RATING_CHOICES, CONTENT_RATING_DEFAULT


class Post(TimestampedModel, SoftDeleteModel):
    POST_TYPES = [
        ('text', 'Text'),
        ('photo', 'Photo'),
        ('short_video', 'Short Video (BuddyClip)'),
        ('long_video', 'Long Video (BuddySession)'),
        ('workout_log', 'Workout Log'),
        ('countdown', 'Countdown'),
        ('moment', 'Moment (Story)'),
        ('poll', 'Poll'),
    ]
    VISIBILITY_CHOICES = [
        ('public', 'Public'),
        ('followers', 'Followers'),
        ('buddies', 'Buddies Only'),
        ('gym_members', 'Gym Members'),
        ('private', 'Private'),
    ]
    MODERATION_CHOICES = [
        ('clean', 'Clean'),
        ('flagged', 'Flagged'),
        ('removed', 'Removed'),
        ('reviewed', 'Reviewed'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    author = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='posts')
    post_type = models.CharField(max_length=20, choices=POST_TYPES)
    body = models.TextField(blank=True)
    is_anonymous = models.BooleanField(default=False)
    gym_tag = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='tagged_posts')
    # When set, the post is authored by the gym, not just tagged with it.
    # The ``author`` is the member who pushed publish; the gym identity is
    # what the UI renders. Only gym staff (owner/co-owner/moderator) may set this.
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='feed_posts')
    visibility = models.CharField(max_length=15, choices=VISIBILITY_CHOICES, default='public')
    location_label = models.CharField(max_length=200, blank=True)
    location_lat = models.FloatField(null=True, blank=True)
    location_lng = models.FloatField(null=True, blank=True)
    workout_log_data = models.JSONField(null=True, blank=True)
    media_urls = models.JSONField(default=list)
    tags = models.JSONField(default=list)
    view_count = models.IntegerField(default=0)
    share_count = models.IntegerField(default=0)
    is_pinned = models.BooleanField(default=False)
    content_rating = models.CharField(
        max_length=10, choices=CONTENT_RATING_CHOICES, default=CONTENT_RATING_DEFAULT,
    )
    moderation_status = models.CharField(max_length=15, choices=MODERATION_CHOICES, default='clean')
    comments_disabled = models.BooleanField(default=False)
    pinned_comment = models.ForeignKey('Comment', null=True, blank=True, on_delete=models.SET_NULL, related_name='pinned_on')
    mentioned_profiles = models.ManyToManyField('profiles.Profile', blank=True, related_name='mention_posts')
    ai_analysis = models.JSONField(default=dict, blank=True)
    client_request_id = models.CharField(max_length=128, null=True, blank=True)
    # Live source links, copied from the share Draft at publish time. When
    # set, ``workout_log_data`` is a snapshot: the serializer merges fresh
    # values from the source over it, so a shared countdown/routine card
    # keeps moving after the post is published. ``SET_NULL`` keeps the post
    # (and its snapshot) alive if the source is deleted.
    source_activity = models.ForeignKey(
        'analytics.ActivityRecord', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='feed_posts',
    )
    source_workout = models.ForeignKey(
        'analytics.WorkoutLog', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='feed_posts',
    )
    source_countdown = models.ForeignKey(
        'countdowns.UserCountdown', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='feed_posts',
    )
    source_routine = models.ForeignKey(
        'countdowns.Routine', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='feed_posts',
    )
    source_live = models.ForeignKey(
        'lives.BuddyLive', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='feed_posts',
    )
    source_kind = models.CharField(
        max_length=20, blank=True,
        help_text='"activity", "workout", "countdown", "routine" or "live" — which source this post previews.',
    )

    class Meta:
        db_table = 'feed_post'
        indexes = [
            models.Index(fields=['author', '-created_at']),
            models.Index(fields=['created_at']),
            models.Index(fields=['post_type']),
            models.Index(fields=['visibility', 'moderation_status']),
            models.Index(fields=['gym_tag', '-created_at']),
            models.Index(fields=['gym', '-created_at']),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['author', 'client_request_id'],
                condition=models.Q(client_request_id__isnull=False),
                name='unique_post_client_request',
            ),
        ]


class PostRepost(TimestampedModel, SoftDeleteModel):
    """One log row per (profile, post) pair of who reposted a post.

    Reposts are properties of the post, never separate posts: the ribbon the
    UI renders ("You reposted" / reposter avatars) and the ``repost_count``
    are both derived from this table. Reposting a post that was itself
    reposted always resolves to the same root ``post`` id, so there is no
    chain to conflict with, and the original post keeps its own view counts
    and interaction logs because nothing new was ever created.
    """

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='post_reposts',
    )
    # related_name='reposts' deliberately keeps the old accessor so aggregate
    # queries like ``Count('reposts')`` on Post keep working against the log.
    post = models.ForeignKey(Post, on_delete=models.CASCADE, related_name='reposts')
    # Set when the repost is done *as* a gym; the acting staff member is
    # still recorded in ``profile`` for audit.
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='reposts')
    # Optional quoted commentary kept from the previous repost UX; unused by
    # the plain ribbon but accepted so old clients don't 400.
    quote_body = models.TextField(blank=True)

    class Meta:
        db_table = 'feed_post_repost'
        constraints = [
            # Personal reposts keep the original (profile, post) uniqueness;
            # gym-identity reposts run off the (post, gym) constraint instead,
            # so the same staff member can repost as several gyms without
            # colliding with either the personal row or another gym's row.
            models.UniqueConstraint(
                fields=['profile', 'post'],
                condition=Q(gym__isnull=True),
                name='unique_post_repost_per_profile',
            ),
            models.UniqueConstraint(
                fields=['post', 'gym'],
                condition=Q(gym__isnull=False),
                name='unique_post_repost_per_gym',
            ),
        ]
        indexes = [
            models.Index(fields=['post', '-created_at']),
            models.Index(fields=['profile', '-created_at']),
        ]

    def __str__(self):
        return f'@{self.profile.username} reposted {self.post_id}'

class FeedPostManager(models.Manager):
    def get_queryset(self):
        # Moments are stories: they live in the stories strip/viewer for
        # 24h and must never surface as normal feed posts.
        return super().get_queryset().filter(gym_tag__isnull=True).exclude(
            post_type='moment',
        )

class GymPostManager(models.Manager):
    def get_queryset(self):
        return super().get_queryset().filter(gym_tag__isnull=False)

class FeedPost(Post):
    objects = FeedPostManager()

    class Meta:
        proxy = True

class GymPost(Post):
    objects = GymPostManager()

    class Meta:
        proxy = True


class Comment(TimestampedModel):
    MEDIA_TYPE_CHOICES = [
        ('text', 'Text'),
        ('image', 'Image'),
        ('gif', 'GIF'),
        ('sticker', 'Sticker'),
        ('video', 'Video'),
        ('voice', 'Voice'),
        ('audio', 'Audio'),
    ]

    post = models.ForeignKey(Post, on_delete=models.CASCADE, related_name='comments')
    author = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='comments')
    # Set when the comment is engaged *as* a gym; the acting staff member is
    # still recorded in ``author`` for audit. Public renderers surface the gym.
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='comments')
    body = models.TextField(blank=True)
    media_type = models.CharField(max_length=10, choices=MEDIA_TYPE_CHOICES, default='text')
    media_url = models.URLField(blank=True, max_length=1000)
    sticker_pack = models.CharField(max_length=50, blank=True)
    is_anonymous = models.BooleanField(default=False)
    parent = models.ForeignKey('self', null=True, blank=True, on_delete=models.CASCADE, related_name='replies')

    class Meta:
        db_table = 'feed_comment'
        indexes = [
            models.Index(fields=['post', '-created_at']),
        ]


class Reaction(TimestampedModel):
    post = models.ForeignKey(Post, on_delete=models.CASCADE, related_name='reactions', null=True, blank=True)
    comment = models.ForeignKey(Comment, on_delete=models.CASCADE, related_name='reactions', null=True, blank=True)
    author = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='reactions')
    # Set when the engagement is done *as* a gym; the acting staff member is
    # still recorded in ``author`` for audit.
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='reactions')
    reaction_type = models.CharField(max_length=20)

    class Meta:
        db_table = 'feed_reaction'
        constraints = [
            models.UniqueConstraint(fields=['post', 'author', 'reaction_type'], name='unique_post_reaction'),
            models.UniqueConstraint(fields=['comment', 'author', 'reaction_type'], name='unique_comment_reaction'),
            models.UniqueConstraint(
                fields=['post', 'gym', 'reaction_type'],
                condition=Q(gym__isnull=False),
                name='unique_gym_post_reaction',
            ),
            models.UniqueConstraint(
                fields=['comment', 'gym', 'reaction_type'],
                condition=Q(gym__isnull=False),
                name='unique_gym_comment_reaction',
            ),
        ]


class Save(TimestampedModel):
    user = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='saves')
    # Gym-actor applies the same pattern as Reaction/Comment/PostRepost: a gym
    # can keep its own saved list, acting staff stays the audit trail.
    gym = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='saves')
    post = models.ForeignKey(Post, on_delete=models.CASCADE, related_name='saves')
    collection = models.CharField(max_length=100, blank=True)

    class Meta:
        db_table = 'feed_save'
        unique_together = ('user', 'post')
        constraints = [
            models.UniqueConstraint(
                fields=['post', 'gym'],
                condition=Q(gym__isnull=False),
                name='unique_gym_save',
            ),
        ]


class Poll(TimestampedModel):
    """A poll attached to a Post (post_type='poll')."""
    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    post = models.OneToOneField(Post, on_delete=models.CASCADE, related_name='poll')
    question = models.CharField(max_length=300)
    closes_at = models.DateTimeField(null=True, blank=True)
    allow_multiple = models.BooleanField(default=False)
    # Multi-select bounds. When allow_multiple is False both are 1 and the
    # voter UI renders radios; otherwise checkboxes with min/max enforced
    # server-side at vote time.
    min_selections = models.PositiveSmallIntegerField(default=1)
    max_selections = models.PositiveSmallIntegerField(default=1)

    class Meta:
        db_table = 'feed_poll'

    @property
    def total_votes(self):
        return self.votes.count()

    @property
    def is_closed(self):
        from django.utils import timezone
        return self.closes_at is not None and self.closes_at <= timezone.now()


class PollOption(TimestampedModel):
    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    poll = models.ForeignKey(Poll, on_delete=models.CASCADE, related_name='options')
    text = models.CharField(max_length=200)
    order = models.PositiveSmallIntegerField(default=0)

    class Meta:
        db_table = 'feed_poll_option'
        ordering = ['order']


class PollVote(TimestampedModel):
    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    poll = models.ForeignKey(Poll, on_delete=models.CASCADE, related_name='votes')
    option = models.ForeignKey(PollOption, on_delete=models.CASCADE, related_name='votes')
    voter = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='poll_votes')

    class Meta:
        db_table = 'feed_poll_vote'
        unique_together = ('poll', 'voter', 'option')


class Draft(TimestampedModel):
    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    author = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='drafts')
    post_type = models.CharField(max_length=20, choices=Post.POST_TYPES, default='text')
    body = models.TextField(blank=True)
    visibility = models.CharField(max_length=15, choices=Post.VISIBILITY_CHOICES, default='public')
    gym_tag = models.ForeignKey('gyms.Gym', null=True, blank=True, on_delete=models.SET_NULL, related_name='drafts')
    location_label = models.CharField(max_length=200, blank=True)
    location_lat = models.FloatField(null=True, blank=True)
    location_lng = models.FloatField(null=True, blank=True)
    media_urls = models.JSONField(default=list)
    tags = models.JSONField(default=list)
    poll_question = models.CharField(max_length=300, blank=True)
    poll_options = models.JSONField(default=list)
    poll_allow_multiple = models.BooleanField(default=False)
    poll_min_selections = models.PositiveSmallIntegerField(default=1)
    poll_max_selections = models.PositiveSmallIntegerField(default=1)
    mentioned_user_ids = models.JSONField(default=list)
    is_anonymous = models.BooleanField(default=False)
    # Optional link to the activity/workout being shared. When set, the draft
    # is a "pre-share" that the user edits before publishing to a Post.
    source_activity = models.ForeignKey(
        'analytics.ActivityRecord', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='share_drafts',
    )
    source_workout = models.ForeignKey(
        'analytics.WorkoutLog', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='share_drafts',
    )
    source_countdown = models.ForeignKey(
        'countdowns.UserCountdown', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='share_drafts',
    )
    source_live = models.ForeignKey(
        'lives.BuddyLive', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='share_drafts',
    )
    source_routine = models.ForeignKey(
        'countdowns.Routine', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='share_drafts',
    )
    source_kind = models.CharField(
        max_length=20, blank=True,
        help_text='"activity", "workout", "countdown", "routine" or "live" — which source this draft previews.',
    )

    class Meta:
        db_table = 'feed_draft'
        indexes = [
            models.Index(fields=['author', '-updated_at']),
            models.Index(fields=['author', 'source_kind', '-updated_at']),
        ]


class Sound(TimestampedModel):
    """A reusable audio track for Bud Press video posts."""
    SOURCE_CHOICES = [
        ('curated', 'Curated'),
        ('original', 'Original'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    name = models.CharField(max_length=120)
    artist = models.CharField(max_length=120, blank=True)
    audio_url = models.URLField(blank=True)
    duration_ms = models.PositiveIntegerField(null=True, blank=True)
    source = models.CharField(max_length=20, choices=SOURCE_CHOICES, default='curated')
    license = models.CharField(max_length=60, default='CC0')
    original_post = models.ForeignKey(
        Post, null=True, blank=True, on_delete=models.SET_NULL, related_name='derived_sounds',
    )
    usage_count = models.PositiveIntegerField(default=0)
    is_active = models.BooleanField(default=True)

    class Meta:
        db_table = 'feed_sound'
        indexes = [
            models.Index(fields=['source']),
            models.Index(fields=['usage_count']),
        ]

    def __str__(self):
        return self.name


class PostMedia(TimestampedModel):
    """Structured media attached to a Post (Bud Press creation studio)."""
    MEDIA_TYPE_CHOICES = [
        ('image', 'Image'),
        ('video', 'Video'),
        ('audio', 'Audio'),
        ('text', 'Text'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    post = models.ForeignKey(Post, on_delete=models.CASCADE, related_name='media')
    order = models.PositiveIntegerField(default=0)
    media_type = models.CharField(max_length=10, choices=MEDIA_TYPE_CHOICES, default='image')
    url = models.URLField(max_length=1000)
    poster_url = models.URLField(blank=True, max_length=1000)
    width = models.PositiveIntegerField(null=True, blank=True)
    height = models.PositiveIntegerField(null=True, blank=True)
    duration_ms = models.PositiveIntegerField(null=True, blank=True)
    trim_start_ms = models.PositiveIntegerField(null=True, blank=True)
    trim_end_ms = models.PositiveIntegerField(null=True, blank=True)
    sound = models.ForeignKey(Sound, null=True, blank=True, on_delete=models.SET_NULL, related_name='post_media')
    sound_volume = models.PositiveSmallIntegerField(default=100)
    captions = models.JSONField(default=list, blank=True)
    captions_vtt = models.TextField(blank=True)
    alt_text = models.CharField(max_length=255, blank=True)
    # Creative-studio edits: {filter, speed, volume, enhance, text_overlays[]}
    edit_meta = models.JSONField(default=dict, blank=True)
    # Text media items: styled body (text-only posts, text layers) and its
    # style: {background, font, color, effect, size, alignment, ...}.
    text_content = models.TextField(blank=True)
    text_style = models.JSONField(default=dict, blank=True)

    class Meta:
        db_table = 'feed_post_media'
        ordering = ['order']
        indexes = [
            models.Index(fields=['post', 'order']),
        ]

    def __str__(self):
        return f'{self.media_type}:{self.url[:60]}'


def _share_code():
    import secrets
    return secrets.token_urlsafe(6)


class PostShare(TimestampedModel):
    """Outbound share attribution: who shared which post, where, and how
    often the tracked link was opened. One row per (post, sharer) so each
    sharer keeps a stable referral code across repeat shares."""

    CHANNEL_CHOICES = [
        ('native', 'Native sheet'),
        ('copy', 'Copy link'),
        ('whatsapp', 'WhatsApp'),
        ('x', 'X'),
        ('facebook', 'Facebook'),
        ('telegram', 'Telegram'),
        ('other', 'Other'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    post = models.ForeignKey(Post, on_delete=models.CASCADE, related_name='share_records')
    sharer = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='post_shares')
    code = models.CharField(max_length=16, unique=True, default=_share_code)
    channel = models.CharField(max_length=20, choices=CHANNEL_CHOICES, default='other')
    clicks = models.PositiveIntegerField(default=0)

    class Meta:
        db_table = 'feed_post_share'
        constraints = [
            models.UniqueConstraint(fields=['post', 'sharer'], name='unique_post_sharer'),
        ]
        indexes = [
            models.Index(fields=['post', '-created_at']),
            models.Index(fields=['code']),
        ]

    def __str__(self):
        return f'{self.code} → {self.post_id}'


class HiddenPost(TimestampedModel):
    """Viewer-scoped post hide ("Not interested") for Bud Press discovery.

    Hides the post from ALL FeedView discovery tabs for this viewer only.
    The post itself is untouched (no counters, no moderation side effects).
    """

    viewer = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='hidden_posts')
    post = models.ForeignKey(Post, on_delete=models.CASCADE, related_name='hidden_by')

    class Meta:
        db_table = 'feed_hidden_post'
        unique_together = ('viewer', 'post')
        indexes = [
            models.Index(fields=['viewer', '-created_at']),
            models.Index(fields=['post']),
        ]

    def __str__(self):
        return f'{self.viewer_id} hides {self.post_id}'


class MutedAuthor(TimestampedModel):
    """Viewer-scoped author mute ("Don't suggest this creator").

    Lighter than block: no buddy/follow relationship is touched — the
    muted author's posts are only excluded from the muter's FeedView
    discovery tabs (same pool as HiddenPost).
    """

    muter = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='authors_muted')
    muted = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='muted_by')

    class Meta:
        db_table = 'feed_muted_author'
        unique_together = ('muter', 'muted')
        indexes = [
            models.Index(fields=['muter', '-created_at']),
            models.Index(fields=['muted']),
        ]

    def __str__(self):
        return f'{self.muter_id} mutes {self.muted_id}'


class PostView(TimestampedModel):
    """Durable unique-viewer record: one row per (post, viewer), ever.

    ``Post.view_count`` counts unique viewers only — the first-ever view by
    a viewer increments it; repeats update ``last_seen`` without incrementing.
    Author self-views are never recorded. Historical view_count values
    predating this table are 24h-throttled hit counts, not uniques.
    """

    post = models.ForeignKey(Post, on_delete=models.CASCADE, related_name='unique_views')
    viewer = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='post_views')
    last_seen = models.DateTimeField(auto_now=True)
    views = models.PositiveIntegerField(default=1)

    class Meta:
        db_table = 'feed_post_view'
        unique_together = ('post', 'viewer')
        indexes = [
            models.Index(fields=['post', '-created_at']),
            models.Index(fields=['viewer', '-created_at']),
        ]

    def __str__(self):
        return f'{self.viewer_id} viewed {self.post_id} x{self.views}'


class Tag(TimestampedModel):
    """A normalised hashtag.

    ``Post.tags`` is a ``JSONField`` that predates any query surface: the web
    composer never populates it, and typed hashtags are only text inside
    ``Post.body``, so "which hashtags are trending" had no data source at all.
    This table is that source.

    Normalisation is the whole point, so it happens on write in exactly one
    place (:func:`apps.feed.tags.normalise_tag`) and the database enforces the
    invariant: ``name`` is stored lowercased with a leading ``#`` stripped, and
    is unique. So ``#Gym``, ``gym`` and ``#GYM`` are one row, not three, and a
    trending query cannot be defeated by casing.

    ``Post.tags`` is deliberately *not* removed. It stays as-is for the existing
    API contract and for historical rows the backfill has not reached yet; the
    join table is written alongside it. See ``apps.feed.tasks.sync_post_tags``.
    """

    # 50 chars is generous for a hashtag and leaves room for a normalisation
    # suffix (see apps.feed.tags) without a silent truncation.
    name = models.CharField(max_length=64, unique=True)

    class Meta:
        db_table = 'feed_tag'
        ordering = ['name']
        indexes = [
            models.Index(fields=['name']),
        ]

    def __str__(self):
        return f'#{self.name}'


class PostTag(TimestampedModel):
    """Join row: one hashtag applied to one post.

    ``source`` records where the association came from (``field`` = supplied in
    ``tags[]``, ``body`` = parsed out of the post text, ``backfill`` = one of the
    two above but recovered historically). Without it, a backfill that later
    disagrees with the composer would be indistinguishable from a user having
    typed the tag.

    ``unique(post, tag)`` makes the write idempotent, so the backfill can be
    re-run over a million rows without creating duplicates.
    """

    SOURCE_CHOICES = [
        ('field', 'Supplied in tags[]'),
        ('body', 'Parsed from post body'),
        ('backfill', 'Backfilled from tags[]'),
        ('backfill_body', 'Backfilled from post body'),
    ]

    post = models.ForeignKey(Post, on_delete=models.CASCADE, related_name='tag_links')
    tag = models.ForeignKey(Tag, on_delete=models.CASCADE, related_name='post_links')
    source = models.CharField(max_length=20, choices=SOURCE_CHOICES, default='field')

    class Meta:
        db_table = 'feed_post_tag'
        unique_together = ('post', 'tag')
        indexes = [
            # "posts tagged X, newest first" — the trending query.
            models.Index(fields=['tag', '-created_at'], name='feed_post_tag_trend_idx'),
        ]

    def __str__(self):
        return f'{self.post_id} #{self.tag_id}'


class StudioCaption(TimestampedModel):
    """Captions edited in the Bud Press studio for one clip item.

    Keyed by a client-generated ``item_id`` so captions survive between studio
    sessions and are published with the post as ``media[].captions`` without
    requiring a draft or a published post.
    """

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    user = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE,
        related_name='studio_captions',
    )
    item_id = models.CharField(max_length=64, db_index=True)
    captions = models.JSONField(default=list)  # [{start_ms, end_ms, text}]

    class Meta:
        db_table = 'feed_studio_caption'
        unique_together = (('user', 'item_id'),)
        indexes = [
            models.Index(
                fields=['user', 'item_id'], name='feed_studiocap_user_item_idx'
            ),
        ]

    def __str__(self):
        return f'{self.item_id} ({len(self.captions)} captions)'
