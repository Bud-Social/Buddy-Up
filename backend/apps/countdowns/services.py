"""Countdown services.

The automatic countdowns advance from signals raised elsewhere in the app —
a logged walk, a gym check-in. Those callers use
:func:`advance_matching_countdowns` directly, so an advance happens as a
consequence of the user's activity rather than something they can poke.
"""

from __future__ import annotations

import logging
from datetime import date as date_cls
from datetime import datetime, time, timedelta

from django.conf import settings
from django.db import transaction
from django.db.models import Max
from django.utils import timezone

from .models import UserCountdown

logger = logging.getLogger(__name__)

#: How far back the routine detector looks, and how many separate days of the
#: same activity count as a habit. Three different days is a pattern; three
#: sessions in one afternoon is not.
AUTO_ROUTINE_WINDOW_DAYS = 14
AUTO_ROUTINE_MIN_DAYS = 3

#: Signals the app raises. The frontend offers these when an automatic
#: countdown is created.
KNOWN_SIGNALS = (
    'activity_walk',
    'activity_run',
    'activity_cycle',
    'activity_hike',
    'gym_checkin',
    'workout_logged',
    'calendar_day',
    'calendar_hour',
)

#: Signals that advance purely from the wall clock (see
#: :func:`advance_calendar_countdowns`) rather than from a logged activity.
CALENDAR_SIGNALS = ('calendar_day', 'calendar_hour')


def _weekday_set(values) -> set[int]:
    weekdays = set()
    for value in values or []:
        try:
            weekdays.add(int(value))
        except (TypeError, ValueError):
            continue
    return weekdays


def routine_matches_date(routine, on_date) -> bool:
    """Whether ``routine`` is scheduled to be judged on ``on_date``.

    ``week``: weekday in ``days`` (empty ``days`` = every day, matching
    countdowns.tasks). ``month``: ``month_of_year`` must match, then
    ``day_of_month`` if set else the weekday rule. ``holiday``:
    ``"%m-%d"`` in ``holiday_dates`` (legacy fallback: ``target_day`` set
    means ``date.day == target_day``). ``special``: ISO date in
    ``special_dates``.
    """
    if isinstance(on_date, datetime):
        on_date = on_date.date()
    if not isinstance(on_date, date_cls):
        return False
    activation = getattr(routine, 'activation', '') or 'week'
    days = _weekday_set(getattr(routine, 'days', None))

    if activation == 'month':
        month_of_year = getattr(routine, 'month_of_year', None)
        # Legacy month routines may have no month_of_year: any month matches.
        if month_of_year is not None and on_date.month != int(month_of_year):
            return False
        day_of_month = getattr(routine, 'day_of_month', None)
        if day_of_month is not None:
            return on_date.day == int(day_of_month)
        return not days or on_date.weekday() in days
    if activation == 'holiday':
        holiday_dates = [
            str(entry) for entry in (getattr(routine, 'holiday_dates', None) or [])
        ]
        if holiday_dates:
            return on_date.strftime('%m-%d') in holiday_dates
        target_day = getattr(routine, 'target_day', None)
        return target_day is not None and on_date.day == int(target_day)
    if activation == 'special':
        special_dates = [
            str(entry) for entry in (getattr(routine, 'special_dates', None) or [])
        ]
        return on_date.isoformat() in special_dates
    # 'week' (and any legacy/unknown activation) uses the weekday rule.
    return not days or on_date.weekday() in days


def routine_due_on(profile, on_date) -> list:
    """Active routines accessible to ``profile`` that are due on ``on_date``.

    Accessible = owned by the profile or joined as an accepted
    accountability partner (mirrors the routine workspace). Completion
    filtering (``completed_today``) is left to callers, so this stays a
    pure schedule query for any date.
    """
    from django.db.models import Q

    from .models import Routine

    qs = Routine.objects.filter(is_active=True).filter(
        Q(user=profile)
        | Q(partners__partner=profile, partners__status='accepted'),
    ).distinct()
    return [routine for routine in qs if routine_matches_date(routine, on_date)]


def advance_matching_countdowns(profile, signal: str, amount: int = 1) -> list[str]:
    """Advance every automatic countdown of ``profile`` bound to ``signal``.

    Returns the ids of the countdowns that moved. A countdown that has
    reached its target stops advancing — its completion is already recorded.
    """
    if not signal:
        return []

    qs = UserCountdown.objects.filter(
        user=profile,
        is_active=True,
        countdown_type='automatic',
        auto_advance_signal=signal,
    ).select_related('template')

    advanced: list[str] = []
    with transaction.atomic():
        for obj in qs:
            if not obj.auto_cadence_open():
                continue
            try:
                obj.advance(amount=amount, signal=signal)
            except Exception:  # noqa: BLE001 — one bad countdown must not stop the rest
                logger.warning('could not advance countdown %s for %s', obj.id, signal, exc_info=True)
                continue
            advanced.append(str(obj.id))
    return advanced


def _profile_timezone(profile):
    """The profile's IANA timezone, falling back to the server timezone."""
    tz_name = (getattr(profile, 'timezone', '') or '').strip() or getattr(settings, 'TIME_ZONE', 'UTC')
    try:
        from zoneinfo import ZoneInfo

        return ZoneInfo(tz_name)
    except Exception:  # noqa: BLE001 — an unknown stored name must not break lists
        return timezone.get_current_timezone()


def _complete_if_target_date_passed(obj, now) -> bool:
    """Complete ``obj`` when its target_date has passed. Idempotent."""
    if not obj.target_date or obj.completed_at or now < obj.target_date:
        return False
    obj.completed_at = now
    obj.save(update_fields=['completed_at', 'updated_at'])
    if not obj.events.filter(event_type='complete').exists():
        obj._write_event('complete', now=now)
    return True


def advance_calendar_countdowns(profile, now=None) -> list[str]:
    """Advance ``profile``'s wall-clock (calendar) countdowns to ``now``.

    For each active automatic countdown bound to ``calendar_day`` /
    ``calendar_hour`` the expected count is derived from the run start
    (``run_started_at``): local-date difference in the profile timezone for
    days, floored elapsed hours for hours. Any positive delta over
    ``current_count`` is applied in one ``advance`` call, so a profile that
    was away for a week catches up in a single pass and a repeat call is a
    no-op. A passed ``target_date`` completes the countdown exactly once
    (``completed_at`` + a single ``complete`` event).
    """
    if profile is None:
        return []
    now = now or timezone.now()
    tz = _profile_timezone(profile)

    advanced: list[str] = []
    qs = UserCountdown.objects.filter(
        user=profile,
        is_active=True,
        countdown_type='automatic',
        auto_advance_signal__in=CALENDAR_SIGNALS,
    ).select_related('template')

    with transaction.atomic():
        for obj in qs:
            try:
                started = obj.run_started_at
                if started:
                    if obj.auto_advance_signal == 'calendar_day':
                        expected = (
                            now.astimezone(tz).date() - started.astimezone(tz).date()
                        ).days
                    else:
                        expected = int((now - started).total_seconds() // 3600)
                    expected = max(0, expected)
                    delta = expected - (obj.current_count or 0)
                    if delta > 0:
                        before = obj.current_count or 0
                        # The expected-vs-current delta already encodes the
                        # cadence for a calendar signal, so a wall-clock
                        # catch-up must not be blocked by advance()'s
                        # activity cadence window.
                        obj.last_auto_advance_at = None
                        obj.advance(amount=delta, signal=obj.auto_advance_signal)
                        if (obj.current_count or 0) != before:
                            advanced.append(str(obj.id))
                obj.refresh_from_db()
                _complete_if_target_date_passed(obj, now)
            except Exception:  # noqa: BLE001 — one bad countdown must not stop the rest
                logger.warning('could not calendar-advance countdown %s', obj.id, exc_info=True)
                continue

        # Date-target completion is not signal-specific: a countdown whose
        # target_date has passed is complete even if it is manual.
        due = UserCountdown.objects.filter(
            user=profile,
            is_active=True,
            target_date__isnull=False,
            target_date__lte=now,
            completed_at__isnull=True,
        )
        for obj in due:
            try:
                _complete_if_target_date_passed(obj, now)
            except Exception:  # noqa: BLE001
                logger.warning('could not complete past-target countdown %s', obj.id, exc_info=True)

    return advanced


# ── Routine auto-detection ───────────────────────────────────────────────────
#
# A habit is the same activity on three separate days within a fortnight.
# When that happens the app offers a routine automatically instead of waiting
# for the user to build one by hand. Detection is strictly opt-out: it never
# touches an existing routine, never deletes anything, and never fails the
# activity that triggered it.

def _time_bucket(hour: int) -> str:
    if 5 <= hour < 12:
        return 'Morning'
    if 12 <= hour < 17:
        return 'Afternoon'
    if 17 <= hour < 22:
        return 'Evening'
    return 'Late'


def _next_sort_order(profile) -> int:
    from .models import Routine

    current = Routine.objects.filter(user=profile).aggregate(
        value=Max('sort_order'),
    )['value']
    return (current or 0) + 1


def _average(values: list[float]) -> float | None:
    usable = [value for value in values if value and value > 0]
    if not usable:
        return None
    return sum(usable) / len(usable)


def _build_auto_routine(profile, routine_type, local_times, *, distances=(), steps=(), durations=()):
    """Create the routine that the detected pattern implies."""
    from .models import Routine

    label = dict(Routine.ROUTINE_TYPES).get(routine_type, routine_type.title())
    minutes = [dt.hour * 60 + dt.minute for dt in local_times]
    avg_minutes = int(sum(minutes) / len(minutes))
    avg_minutes = round(avg_minutes / 15) * 15 % (24 * 60)
    at = time(avg_minutes // 60, avg_minutes % 60)

    if routine_type in ('walk',) and _average(list(steps)) is not None:
        target = max(500, round(_average(list(steps)) / 100) * 100)
        unit = 'steps'
    elif _average(list(distances)) is not None:
        target = max(1, round(_average(list(distances))))
        unit = 'km'
    else:
        target = max(5, round(_average(list(durations)) or 30))
        unit = 'min'

    days = sorted({dt.weekday() for dt in local_times})

    return Routine.objects.create(
        user=profile,
        type=routine_type,
        name=f'{_time_bucket(avg_minutes // 60)} {label}',
        target=target,
        unit=unit,
        days=days,
        time_of_day=at,
        activation='week',
        tracking='app',
        sort_order=_next_sort_order(profile),
        auto_generated=True,
    )


def maybe_create_activity_routine(activity):
    """Offer a routine when the user repeats the same activity.

    Returns the created routine, or ``None`` when there is no pattern (or the
    user opted out, or a routine for that activity already exists).
    """
    from apps.analytics.models import ActivityRecord
    from .models import Routine

    profile = activity.user
    if not getattr(profile, 'auto_routines_enabled', True):
        return None
    if Routine.objects.filter(
        user=profile, type=activity.activity_type, is_active=True,
    ).exists():
        return None

    since = timezone.now() - timedelta(days=AUTO_ROUTINE_WINDOW_DAYS)
    records = list(ActivityRecord.objects.filter(
        user=profile,
        activity_type=activity.activity_type,
        started_at__gte=since,
    ))
    local_times = [timezone.localtime(r.started_at) for r in records]
    if len({dt.date() for dt in local_times}) < AUTO_ROUTINE_MIN_DAYS:
        return None

    return _build_auto_routine(
        profile,
        activity.activity_type,
        local_times,
        distances=[(r.distance_meters or 0) / 1000 for r in records],
        steps=[r.steps or 0 for r in records],
        durations=[(r.duration_seconds or 0) / 60 for r in records],
    )


def maybe_create_workout_routine(log):
    """The strength-training equivalent: three logging days is a routine."""
    from apps.analytics.models import WorkoutLog
    from .models import Routine

    profile = log.user
    if not getattr(profile, 'auto_routines_enabled', True):
        return None
    if Routine.objects.filter(
        user=profile, type='workout', is_active=True,
    ).exists():
        return None

    since = timezone.now() - timedelta(days=AUTO_ROUTINE_WINDOW_DAYS)
    logs = list(WorkoutLog.objects.filter(
        user=profile,
        performed_at__gte=since,
    ))
    local_times = [timezone.localtime(log.performed_at) for log in logs if log.performed_at]
    if len({dt.date() for dt in local_times}) < AUTO_ROUTINE_MIN_DAYS:
        return None

    return _build_auto_routine(
        profile,
        'workout',
        local_times,
        durations=[log.duration_minutes or 0 for log in logs],
    )
