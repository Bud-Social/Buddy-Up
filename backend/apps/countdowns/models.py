"""Countdowns & streaks for sobriety, diet, gym attendance, walking days, etc.

A countdown tracks a streak or days-since counter for a specific reason.
Reasons can be platform templates (sobriety, no artificial sugars, no animal
proteins, gym attendance, walking days, no drugs, etc.) or user-defined
custom reasons.

Each countdown is either:
- ``manual`` — the user checks in / resets it themselves.
- ``automatic`` — derived from another signal (logged activity, GPS gym
  check-in, etc.) and advances without manual intervention.

Every change to a countdown is written to a :class:`CountdownEvent` stream, so
the history of a countdown survives the resets that clear its counter. The
stream is what the analytics page reads.
"""

import uuid
from datetime import timedelta

from django.db import models
from django.utils import timezone
from common.models import TimestampedModel


class CountdownTemplate(TimestampedModel):
    """A predefined countdown reason offered to all users."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    code = models.CharField(max_length=40, unique=True, help_text='Machine slug, e.g. sobriety, no_artificial_sugars')
    title = models.CharField(max_length=100, help_text='Human-readable reason, e.g. "Sobriety"')
    description = models.TextField(blank=True, help_text='What this countdown tracks')
    unit = models.CharField(
        max_length=20,
        choices=[('days', 'Days'), ('hours', 'Hours')],
        default='days',
    )
    default_target = models.PositiveIntegerField(
        default=0, help_text='Target value (0 = indefinite streak / days since)'
    )
    category = models.CharField(
        max_length=20, default='habits',
        help_text='Grouping for template pickers: health, habits, challenge, ...',
    )
    icon = models.CharField(max_length=40, default='📅', help_text='Emoji icon')
    color = models.CharField(max_length=20, default='#6366f1', help_text='Hex color for UI')
    is_active = models.BooleanField(default=True)
    sort_order = models.IntegerField(default=0)

    class Meta:
        db_table = 'countdowns_template'
        ordering = ['sort_order', 'title']

    def __str__(self):
        return self.title


def default_start_date():
    """Default start date for a new countdown: today's date."""
    return timezone.now().date()


class UserCountdown(TimestampedModel):
    """A user's active countdown for a specific reason."""

    COUNTDOWN_TYPES = [
        ('manual', 'Manual'),
        ('automatic', 'Automatic'),
    ]

    UNIT_CHOICES = [
        ('days', 'Days'),
        ('hours', 'Hours'),
    ]

    VISIBILITY_CHOICES = [
        ('public', 'Public'),
        ('followers', 'Followers'),
        ('buddies', 'Buddies'),
        ('private', 'Private'),
    ]

    DIRECTION_CHOICES = [
        ('forward', 'Counting up'),
        ('backward', 'Counting down'),
    ]

    #: How long a unit lasts. A manual countdown can only be checked in once
    #: per unit, so an hourly one unlocks every hour and a daily one every
    #: 24 hours.
    UNIT_SECONDS = {
        'days': 24 * 60 * 60,
        'hours': 60 * 60,
    }

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='user_countdowns',
    )
    template = models.ForeignKey(
        CountdownTemplate, null=True, blank=True, on_delete=models.SET_NULL,
        related_name='user_instances',
        help_text='Null for fully custom countdowns.',
    )
    custom_reason = models.CharField(
        max_length=120, blank=True,
        help_text='Free-text reason when template is null.',
    )
    countdown_type = models.CharField(max_length=15, choices=COUNTDOWN_TYPES, default='manual')
    unit = models.CharField(max_length=20, choices=UNIT_CHOICES, default='days')
    current_count = models.PositiveIntegerField(default=0, help_text='Current streak / days counter')
    target_count = models.PositiveIntegerField(default=0, help_text='Goal target (0 = no fixed target)')
    target_date = models.DateTimeField(
        null=True, blank=True,
        help_text='Optional calendar target date; when set it wins over target_count.',
    )
    highest_count = models.PositiveIntegerField(
        default=0, help_text='Highest counter value ever reached (survives resets)',
    )
    visibility = models.CharField(
        max_length=12, choices=VISIBILITY_CHOICES, default='private',
        help_text='Who can see this countdown on the owner profile / shared tabs',
    )
    direction = models.CharField(
        max_length=10, choices=DIRECTION_CHOICES, default='forward',
        help_text='forward = counting up from 0, backward = counting down to a target',
    )
    start_date = models.DateField(default=default_start_date, help_text='Day counting began')
    last_checkin_at = models.DateTimeField(null=True, blank=True, help_text='Last manual check-in')
    last_auto_advance_at = models.DateTimeField(
        null=True, blank=True, help_text='Last time an automatic signal advanced this countdown'
    )
    auto_advance_signal = models.CharField(
        max_length=40, blank=True,
        help_text='Signal key for automatic advance, e.g. activity_walk, gym_checkin',
    )
    is_active = models.BooleanField(default=True)
    seeking_partner = models.BooleanField(
        default=False,
        help_text='Owner is looking for an accountability partner; countdown can be joined directly.',
    )
    completed_at = models.DateTimeField(null=True, blank=True)
    # When the current run began. Null means the run started when the
    # countdown was created; a reset moves it forward and the previous run
    # stays in the event stream.
    last_reset_at = models.DateTimeField(null=True, blank=True)


    # Client-generated id for offline replay. A queued create is re-sent
    # after a lost response, so the server must return the same row instead
    # of writing a duplicate. Blank for clients that do not send one.
    client_id = models.CharField(max_length=64, blank=True, default='', db_index=True)

    class Meta:
        db_table = 'countdowns_user_countdown'
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['user', '-created_at']),
            models.Index(fields=['user', 'is_active']),
            models.Index(fields=['user', 'countdown_type']),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['user', 'template'], name='countdowns_user_template_unique',
                condition=models.Q(template__isnull=False),
            ),
            models.UniqueConstraint(
                fields=['user', 'client_id'],
                condition=models.Q(client_id__gt=''),
                name='countdowns_user_client_id_unique',
            ),
        ]

    def __str__(self):
        label = self.custom_reason or (self.template.title if self.template else 'Countdown')
        return f'{label}: {self.current_count} {self.unit}'

    @property
    def display_reason(self):
        return self.custom_reason or (self.template.title if self.template else 'Custom Countdown')

    @property
    def display_icon(self):
        return self.template.icon if self.template else '📅'

    @property
    def target_mode(self):
        """'date' when a target_date is set, else 'count'/'none' from target_count."""
        if self.target_date:
            return 'date'
        if self.target_count:
            return 'count'
        return 'none'

    @property
    def days_since_start(self):
        if not self.start_date:
            return 0
        return (timezone.now().date() - self.start_date).days

    @property
    def run_started_at(self):
        """When the current streak began."""
        return self.last_reset_at or self.created_at

    @property
    def elapsed_units(self):
        """Whole units completed since the current streak began.

        This is the wall-clock length of the streak, which is not the same
        thing as the counter: a manual countdown's counter only moves when
        the user checks in, and an automatic one only moves when its signal
        fires.
        """
        started = self.run_started_at
        if not started:
            return 0
        delta = timezone.now() - started
        if self.unit == 'hours':
            return int(delta.total_seconds() // 3600)
        return delta.days

    @property
    def run_elapsed_seconds(self):
        started = self.run_started_at
        if not started:
            return 0
        return int((timezone.now() - started).total_seconds())

    def _last_event(self):
        return self.events.order_by('-occurred_at').first()

    def next_checkin_at(self):
        """When the next check-in unlocks, or None when it is already open."""
        if not self.last_checkin_at:
            return None
        interval = self.UNIT_SECONDS.get(self.unit, self.UNIT_SECONDS['days'])
        return self.last_checkin_at + timedelta(seconds=interval)

    def checkin_ready_at(self, now=None):
        """Whether a check-in is unlocked, and when it next opens."""
        now = now or timezone.now()
        unlock = self.next_checkin_at()
        if unlock is None or unlock <= now:
            return True, None
        return False, unlock

    def _write_event(self, event_type, now=None, note=''):
        """Append to the countdown's stream.

        The gap since the previous event is what the cadence analytics reads,
        and the run length is what the "how long did this streak last" chart
        reads.
        """
        now = now or timezone.now()
        previous = self._last_event()
        elapsed = int((now - previous.occurred_at).total_seconds()) if previous else 0
        run_elapsed = int((now - self.run_started_at).total_seconds())
        return CountdownEvent.objects.create(
            countdown=self,
            user=self.user,
            event_type=event_type,
            count_after=self.current_count,
            elapsed_seconds=max(0, elapsed),
            run_elapsed_seconds=max(0, run_elapsed),
            unit=self.unit,
            note=note,
            occurred_at=now,
        )

    def auto_cadence_open(self, now=None):
        """Whether an automatic signal may advance this countdown now.

        Cadence syncs to the unit: a daily countdown advances at most once
        per local day and an hourly one at most once per hour, however many
        matching activities are logged inside the window.
        """
        if not self.last_auto_advance_at:
            return True
        now = now or timezone.now()
        interval = self.UNIT_SECONDS.get(self.unit, self.UNIT_SECONDS['days'])
        return now >= self.last_auto_advance_at + timedelta(seconds=interval)

    def advance(self, amount=1, signal=None, note=''):
        """Advance the countdown by ``amount`` (manual or automatic)."""
        now = timezone.now()
        if signal and not self.auto_cadence_open(now):
            return self
        self.current_count = (self.current_count or 0) + amount
        self.highest_count = max(self.highest_count or 0, self.current_count)
        if signal:
            self.auto_advance_signal = signal
            self.last_auto_advance_at = now
        else:
            self.last_checkin_at = now
        reached_target = bool(
            self.target_count and self.current_count >= self.target_count and not self.completed_at
        )
        if reached_target:
            self.completed_at = now
        self.save(update_fields=[
            'current_count', 'highest_count', 'last_checkin_at', 'last_auto_advance_at',
            'auto_advance_signal', 'completed_at', 'updated_at',
        ])
        self._write_event('auto_advance' if signal else 'checkin', now=now, note=note)
        if reached_target:
            self._write_event('complete', now=now)
        return self

    def reset(self, note=''):
        """Reset the counter and start a new run.

        The previous run is not lost: it stays in the event stream, and the
        reset that ended it is recorded there too.
        """
        now = timezone.now()
        self.current_count = 0
        self.completed_at = None
        self.last_checkin_at = None
        self.last_auto_advance_at = None
        self.last_reset_at = now
        self.save(update_fields=[
            'current_count', 'completed_at', 'last_checkin_at',
            'last_auto_advance_at', 'last_reset_at', 'updated_at',
        ])
        self._write_event('reset', now=now, note=note)
        return self


class CountdownEvent(TimestampedModel):
    """One entry in a countdown's stream.

    Every change to a countdown is recorded here — creation, check-ins,
    automatic advances, resets and completions. The stream is what makes a
    reset non-destructive: the counter goes back to zero, but the history of
    how the user got there is still there to analyse.
    """

    EVENT_TYPES = [
        ('create', 'Created'),
        ('checkin', 'Checked in'),
        ('reset', 'Reset'),
        ('auto_advance', 'Advanced automatically'),
        ('complete', 'Completed'),
        ('edit', 'Edited'),
        ('note', 'Note'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    countdown = models.ForeignKey(
        UserCountdown, on_delete=models.CASCADE, related_name='events',
    )
    user = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='countdown_events',
    )
    event_type = models.CharField(max_length=20, choices=EVENT_TYPES)
    #: The counter's value right after this event.
    count_after = models.PositiveIntegerField(default=0)
    #: Seconds since the previous event on this countdown — the gap that
    #: drives the cadence analytics.
    elapsed_seconds = models.IntegerField(default=0)
    #: Seconds since the current streak began — how long this run has lasted.
    run_elapsed_seconds = models.IntegerField(default=0)
    unit = models.CharField(max_length=20, default='days')
    note = models.CharField(max_length=200, blank=True)
    occurred_at = models.DateTimeField(default=timezone.now)

    class Meta:
        db_table = 'countdowns_countdown_event'
        ordering = ['-occurred_at']
        indexes = [
            models.Index(fields=['countdown', '-occurred_at']),
            models.Index(fields=['user', '-occurred_at']),
            models.Index(fields=['user', 'event_type']),
        ]

    def __str__(self):
        return f'{self.countdown_id}: {self.event_type} @ {self.occurred_at}'


class CountdownPartner(TimestampedModel):
    """A confirmed buddy attached to a countdown for shared accountability.

    Mirrors :class:`RoutinePartner` so countdowns get the same invite /
    accept / missed-alert lifecycle routines already have.
    """

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    STATUS_CHOICES = [('pending', 'Pending'), ('accepted', 'Accepted'), ('declined', 'Declined')]
    countdown = models.ForeignKey(UserCountdown, on_delete=models.CASCADE, related_name='partners')
    partner = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='accountability_countdowns',
    )
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='pending')
    notify_on_miss = models.BooleanField(default=True)
    last_notified_for = models.DateField(null=True, blank=True)
    joined_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'countdowns_countdown_partner'
        constraints = [
            models.UniqueConstraint(fields=['countdown', 'partner'], name='unique_countdown_partner'),
        ]
        indexes = [
            models.Index(fields=['partner', 'status'], name='countdowns_cp_partner_idx'),
        ]


class Routine(TimestampedModel):
    """A recurring habit routine (walk, run, cycle, hike, workout, gym, other)."""

    ROUTINE_TYPES = [
        ('walk', 'Walking'),
        ('run', 'Running'),
        ('cycle', 'Cycling'),
        ('hike', 'Hiking'),
        ('workout', 'Workout'),
        ('gym', 'Gym'),
        ('other', 'Other'),
    ]
    # ``week``/``month``/``holiday`` is the activation selector: which calendar
    # window the routine is meant to be judged over.
    ACTIVATION_CHOICES = [
        ('week', 'Weekly'),
        ('month', 'Monthly'),
        ('holiday', 'Holiday'),
        ('special', 'Special dates'),
    ]
    TRACKING_CHOICES = [
        ('app', 'In-app'),
        ('manual', 'Manual / off-app'),
    ]
    VISIBILITY_CHOICES = [
        ('private', 'Private'),
        ('followers', 'Followers'),
        ('buddies', 'Buddies'),
        ('public', 'Public'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='routines',
    )
    type = models.CharField(max_length=15, choices=ROUTINE_TYPES)
    # Free-text name for ``other`` routines; blank for the built-in types,
    # which show their label instead.
    custom_name = models.CharField(max_length=60, blank=True)
    name = models.CharField(max_length=120)
    target = models.PositiveIntegerField(default=30, help_text='Target value per session')
    unit = models.CharField(max_length=20, default='min', help_text='steps, km, min')
    # Active days of week, Monday=0 … Sunday=6. The model used to document
    # Sunday=0; the UI has always sent Monday=0, so the contract is now
    # explicit and consistent everywhere.
    days = models.JSONField(default=list, help_text='Active days of week [0-6, 0=Monday]')
    # The day the routine is judged on (a long run, a weekly weigh-in).
    target_day = models.PositiveSmallIntegerField(null=True, blank=True)
    time_of_day = models.TimeField(null=True, blank=True)
    # Minutes before the session to fire a reminder, e.g. [60, 15].
    reminder_minutes = models.JSONField(default=list)
    reminder_mode = models.CharField(
        max_length=10,
        choices=[('ping', 'Ping'), ('alarm', 'Alarm')],
        default='ping',
    )
    activation = models.CharField(max_length=10, choices=ACTIVATION_CHOICES, default='week')
    # Monthly activation: which month (1-12) and optionally which day of it.
    # Null day_of_month = every active weekday in that month (see
    # services.routine_matches_date).
    month_of_year = models.PositiveSmallIntegerField(null=True, blank=True)
    day_of_month = models.PositiveSmallIntegerField(null=True, blank=True)
    # Holiday activation: recurring "MM-DD" strings ("02-29" is legal).
    holiday_dates = models.JSONField(default=list, blank=True)
    # Special activation: one-off "YYYY-MM-DD" strings.
    special_dates = models.JSONField(default=list, blank=True)
    # ``manual`` routines are things the app cannot observe (mobility, cold
    # shower); they are checked in by hand instead of being auto-completed.
    tracking = models.CharField(max_length=10, choices=TRACKING_CHOICES, default='app')
    visibility = models.CharField(max_length=10, choices=VISIBILITY_CHOICES, default='private')
    sort_order = models.IntegerField(default=0)
    streak = models.PositiveIntegerField(default=0)
    completed_today = models.BooleanField(default=False)
    last_checkin_at = models.DateTimeField(null=True, blank=True)
    last_reminded_at = models.DateTimeField(null=True, blank=True)
    seeking_partner = models.BooleanField(
        default=False,
        help_text='Owner is looking for an accountability partner; routine appears in public partner discovery and can be joined directly.',
    )
    is_active = models.BooleanField(default=True)
    # Set when the routine came from a repeated activity pattern rather than
    # the user building it. The UI badges it and the user can remove it.
    auto_generated = models.BooleanField(default=False)


    # Client-generated id for offline replay. A queued create is re-sent
    # after a lost response, so the server must return the same row instead
    # of writing a duplicate. Blank for clients that do not send one.
    client_id = models.CharField(max_length=64, blank=True, default='', db_index=True)

    class Meta:
        db_table = 'countdowns_routine'
        ordering = ['sort_order', '-created_at']
        indexes = [
            models.Index(fields=['user', '-created_at']),
            models.Index(fields=['user', 'is_active']),
            models.Index(fields=['user', 'sort_order']),
        ]
        constraints = [
            # One active routine per built-in type per user ("other" routines
            # are free-form, so they stay unlimited). Migration 0015
            # deactivates later duplicates before adding this.
            models.UniqueConstraint(
                fields=['user', 'type'],
                condition=models.Q(is_active=True) & ~models.Q(type='other'),
                name='unique_active_routine_type',
            ),
            models.UniqueConstraint(
                fields=['user', 'client_id'],
                condition=models.Q(client_id__gt=''),
                name='countdowns_routine_client_id_unique',
            ),
        ]

    def __str__(self):
        return f'{self.name}: {self.target} {self.unit}'

    @property
    def display_name(self):
        if self.type == 'other' and self.custom_name:
            return self.custom_name
        return self.name or dict(self.ROUTINE_TYPES).get(self.type, self.type)


class RoutineCheckIn(TimestampedModel):
    """A completed routine session.

    In-app routines are checked in from the app; ``manual`` routines (cold
    showers, mobility, off-app training) are logged here by hand. Both feed the
    same streak and the same analytics.
    """

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    routine = models.ForeignKey(Routine, on_delete=models.CASCADE, related_name='check_ins')
    #: Who logged it. Null = the routine owner. An accepted accountability
    #: partner logging their own session must not move the owner's streak.
    logged_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True, on_delete=models.CASCADE,
        related_name='routine_checkins_logged',
    )
    STATUS_CHOICES = [
        ('done', 'Done'),
        ('skipped', 'Skipped'),
    ]

    value = models.PositiveIntegerField(null=True, blank=True)
    note = models.CharField(max_length=300, blank=True)
    # A skipped row records the miss without moving streak/completed_today.
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='done')
    source = models.CharField(max_length=15, default='app')
    occurred_at = models.DateTimeField(default=timezone.now)
    # Offline replay key: a check-in re-sent after a lost response must not
    # move the streak twice.
    client_id = models.CharField(max_length=64, blank=True, default='', db_index=True)

    class Meta:
        db_table = 'countdowns_routine_checkin'
        ordering = ['-occurred_at']
        indexes = [
            models.Index(fields=['routine', '-occurred_at']),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['routine', 'client_id'],
                condition=models.Q(client_id__gt=''),
                name='countdowns_routine_checkin_client_id_unique',
            ),
        ]

    def __str__(self):
        return f'{self.routine_id} check-in at {self.occurred_at:%Y-%m-%d %H:%M}'


class RoutinePartner(TimestampedModel):
    """A confirmed buddy attached to a routine for shared accountability."""

    # Explicit UUID pk like every sibling model here. Without it the model
    # falls back to DEFAULT_AUTO_FIELD (BigAuto) while migration 0011 created
    # a UUID column — a mismatch Postgres rejects and SQLite silently hid.
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    STATUS_CHOICES = [('pending', 'Pending'), ('accepted', 'Accepted'), ('declined', 'Declined')]
    routine = models.ForeignKey(Routine, on_delete=models.CASCADE, related_name='partners')
    partner = models.ForeignKey('profiles.Profile', on_delete=models.CASCADE, related_name='accountability_routines')
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='pending')
    notify_on_miss = models.BooleanField(default=True)
    last_notified_for = models.DateField(null=True, blank=True)
    joined_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'countdowns_routine_partner'
        constraints = [models.UniqueConstraint(fields=['routine', 'partner'], name='unique_routine_partner')]
        indexes = [models.Index(fields=['partner', 'status'])]


class RoutineHighlight(TimestampedModel):
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    """A photo, voice note or video attached to a routine.

    Highlights are the material the routine's share sheet uses, and they are
    kept in their own tabs so a routine can accumulate evidence without
    flooding the feed.
    """

    KIND_CHOICES = [
        ('photo', 'Photo'),
        ('voice', 'Voice'),
        ('video', 'Video'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    routine = models.ForeignKey(Routine, on_delete=models.CASCADE, related_name='highlights')
    kind = models.CharField(max_length=10, choices=KIND_CHOICES)
    file_url = models.URLField(max_length=1000)
    thumbnail_url = models.URLField(max_length=1000, blank=True)
    caption = models.CharField(max_length=200, blank=True)
    duration_ms = models.PositiveIntegerField(null=True, blank=True)
    # Offline replay key, mirroring ActivityHighlight/DayHighlightMedia: a
    # highlight re-uploaded after a lost response must not duplicate.
    client_id = models.CharField(max_length=120, blank=True, default='')

    class Meta:
        db_table = 'countdowns_routine_highlight'
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['routine', 'kind']),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['routine', 'client_id'],
                condition=models.Q(client_id__gt=''),
                name='countdowns_routine_highlight_client_id_unique',
            ),
        ]

    def __str__(self):
        return f'{self.kind} highlight for {self.routine_id}'


class DayLog(TimestampedModel):
    """One journal entry. A day may hold several entries (mood/text/media);
    the day's mood is the latest entry's mood."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='day_logs',
    )
    date = models.DateField()
    mood = models.CharField(max_length=20, blank=True)
    text = models.TextField(blank=True)
    client_id = models.CharField(max_length=64, blank=True, default='', db_index=True)

    class Meta:
        db_table = 'countdowns_day_log'
        ordering = ['-date', '-created_at']
        indexes = [
            models.Index(fields=['user', '-date']),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['user', 'client_id'],
                condition=models.Q(client_id__gt=''),
                name='countdowns_day_log_client_id_unique',
            ),
        ]

    def __str__(self):
        return f'DayLog {self.user_id} {self.date}'


class DayHighlightMedia(TimestampedModel):
    """A photo/video/voice note attached to a :class:`DayLog`."""

    KIND_CHOICES = [
        ('photo', 'Photo'),
        ('video', 'Video'),
        ('voice', 'Voice'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    day_log = models.ForeignKey(
        DayLog, on_delete=models.CASCADE, related_name='media',
    )
    user = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE, related_name='day_highlight_media',
    )
    kind = models.CharField(max_length=10, choices=KIND_CHOICES)
    file_url = models.URLField(max_length=1000)
    thumbnail_url = models.URLField(max_length=1000, blank=True)
    caption = models.CharField(max_length=200, blank=True)
    duration_ms = models.PositiveIntegerField(null=True, blank=True)
    captured_at = models.DateTimeField(default=timezone.now)
    client_id = models.CharField(max_length=120, blank=True, default='')

    class Meta:
        db_table = 'countdowns_day_highlight_media'
        ordering = ['-captured_at', '-created_at']
        indexes = [
            models.Index(fields=['day_log', '-captured_at']),
            models.Index(fields=['user', '-created_at']),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['user', 'client_id'],
                condition=models.Q(client_id__gt=''),
                name='unique_day_highlight_client_id',
            ),
        ]

    def __str__(self):
        return f'{self.kind} day media for {self.day_log_id}'
