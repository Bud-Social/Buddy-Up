"""Routine reminders + missed-session accountability alerts.

These tasks make ``reminder_minutes`` / ``reminder_mode`` and
``RoutinePartner.notify_on_miss`` real. Before this, both were stored and
never read: no beat entry, no scanner, so a "ping" or "alarm" routine simply
never fired server-side (the clients' local scheduling covers the device
being open; this covers it being closed).

Delivery goes through ``notifications.tasks.create_notification`` — the same
path check-ins already use — which writes the DB row and pushes over the
user websocket group. The dedupe keys below make the 5-minute beat safe to
run even if a slot is picked up twice.
"""

from datetime import datetime, time, timedelta

from celery import shared_task
from django.utils import timezone

from .models import CountdownPartner, Routine, RoutinePartner, UserCountdown
from .services import CALENDAR_SIGNALS, advance_calendar_countdowns


def _today_weekday():
    """Monday=0 … Sunday=6, matching Routine.days."""
    return timezone.localdate().weekday()


@shared_task
def advance_all_calendar_countdowns():
    """Catch up every profile's calendar countdowns (15-min beat)."""
    now = timezone.now()
    profile_ids = set(
        UserCountdown.objects.filter(
            is_active=True,
            countdown_type='automatic',
            auto_advance_signal__in=CALENDAR_SIGNALS,
        ).values_list('user_id', flat=True)
    ) | set(
        UserCountdown.objects.filter(
            is_active=True,
            target_date__isnull=False,
            target_date__lte=now,
            completed_at__isnull=True,
        ).values_list('user_id', flat=True)
    )
    from apps.profiles.models import Profile

    advanced = 0
    for profile in Profile.objects.filter(pk__in=profile_ids):
        try:
            moved = advance_calendar_countdowns(profile, now=now)
        except Exception:  # noqa: BLE001 — one profile must not stop the sweep
            continue
        advanced += len(moved)
    return advanced


@shared_task
def dispatch_routine_reminders():
    """Fire ping/alarm reminders whose offset slot falls in the last 10 min."""
    from apps.notifications.tasks import create_notification

    now = timezone.now()
    today = timezone.localdate()
    weekday = _today_weekday()
    fired = 0
    routines = Routine.objects.filter(
        is_active=True, time_of_day__isnull=False,
    ).select_related('user')
    for routine in routines:
        if routine.days and weekday not in routine.days:
            continue
        offsets = routine.reminder_minutes or [0]
        for offset in offsets or [0]:
            try:
                offset = int(offset)
            except (TypeError, ValueError):
                continue
            due_time = (
                datetime.combine(today, routine.time_of_day) - timedelta(minutes=offset)
            ).time()
            due_dt = timezone.make_aware(
                datetime.combine(today, due_time), timezone.get_current_timezone(),
            )
            # Beat runs every 5 minutes; a 10-minute trailing window plus the
            # notification dedupe key absorbs scheduling jitter without
            # double-firing.
            if not (due_dt <= now < due_dt + timedelta(minutes=10)):
                continue
            mode = routine.reminder_mode or 'ping'
            create_notification.delay(
                str(routine.user.user_id),
                'accountability_ping',
                f'{routine.display_name} reminder',
                (
                    f'Your {mode} is set for {routine.time_of_day:%H:%M} — starting soon.'
                    if mode == 'alarm'
                    else f'Time for {routine.display_name} ({routine.target} {routine.unit}).'
                ),
                {
                    'routine_id': str(routine.id),
                    'event': 'reminder',
                    'reminder_mode': mode,
                    'minutes_before': offset,
                },
                f'routine:{routine.id}:reminder:{today}:{offset}',
            )
            fired += 1
        routine.last_reminded_at = now
        routine.save(update_fields=['last_reminded_at', 'updated_at'])
    return fired


@shared_task
def dispatch_missed_routine_alerts():
    """Notify accountability partners when the owner misses a scheduled day.

    A routine counts as missed for today when: today is one of its active
    days, its scheduled time has passed (or it has a target_day of today and
    the day is nearly over), and the owner has no check-in today. Each
    partner with ``notify_on_miss`` is notified once per day
    (``last_notified_for`` is the guard that was previously dead).
    """
    from apps.notifications.tasks import create_notification

    now = timezone.now()
    today = timezone.localdate()
    weekday = _today_weekday()
    alerted = 0
    routines = Routine.objects.filter(is_active=True).select_related('user')
    for routine in routines:
        if routine.days and weekday not in routine.days:
            continue
        if routine.target_day is not None and weekday != routine.target_day and routine.time_of_day is None:
            continue
        scheduled = routine.time_of_day or time(23, 0)
        scheduled_dt = timezone.make_aware(
            datetime.combine(today, scheduled), timezone.get_current_timezone(),
        )
        if now < scheduled_dt:
            continue
        checked_in_today = routine.check_ins.filter(
            logged_by__isnull=True, occurred_at__date=today,
        ).exists()
        if checked_in_today or (
            routine.last_checkin_at and routine.last_checkin_at.date() == today
        ):
            continue
        partners = RoutinePartner.objects.filter(
            routine=routine, status='accepted', notify_on_miss=True,
        ).exclude(last_notified_for=today).select_related('partner')
        for partner in partners:
            create_notification.delay(
                str(partner.partner.user_id),
                'accountability_ping',
                f'{routine.display_name} missed today',
                f'{routine.user.display_name or routine.user.username} has not checked in yet.',
                {'routine_id': str(routine.id), 'event': 'missed'},
                f'routine:{routine.id}:missed:{today}:{partner.partner_id}',
            )
            partner.last_notified_for = today
            partner.save(update_fields=['last_notified_for', 'updated_at'])
            alerted += 1
    return alerted


@shared_task
def dispatch_missed_countdown_alerts():
    """Notify countdown partners when the owner has not checked in today.

    A manual, active countdown counts as missed for today when it has no
    check-in / auto-advance event today (the event stream, not wall-clock
    elapsed time, is the source of truth — a reset also writes an event but
    that is not a check-in). Each accepted partner with ``notify_on_miss``
    is notified once per day, guarded by ``last_notified_for``.
    """
    from apps.notifications.tasks import create_notification

    today = timezone.localdate()
    alerted = 0
    countdowns = (
        UserCountdown.objects.filter(
            is_active=True, countdown_type='manual',
        )
        .select_related('user')
        .prefetch_related('partners')
    )
    for countdown in countdowns:
        checked_in_today = countdown.events.filter(
            event_type__in=('checkin', 'auto_advance'),
            occurred_at__date=today,
        ).exists()
        if checked_in_today:
            continue
        partners = CountdownPartner.objects.filter(
            countdown=countdown, status='accepted', notify_on_miss=True,
        ).exclude(last_notified_for=today).select_related('partner')
        for partner in partners:
            create_notification.delay(
                str(partner.partner.user_id),
                'accountability_ping',
                f'{countdown.display_reason} missed today',
                f'{countdown.user.display_name or countdown.user.username} has not checked in yet.',
                {'countdown_id': str(countdown.id), 'event': 'countdown_missed'},
                f'countdown:{countdown.id}:missed:{today}:{partner.partner_id}',
            )
            partner.last_notified_for = today
            partner.save(update_fields=['last_notified_for', 'updated_at'])
            alerted += 1
    return alerted
