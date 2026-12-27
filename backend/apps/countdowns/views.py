from datetime import timedelta

from rest_framework import views, permissions, status
from rest_framework.response import Response
from rest_framework.parsers import JSONParser, MultiPartParser, FormParser
from django.core.files.base import ContentFile
from django.core.files.storage import default_storage
from django.db import IntegrityError
from django.db.models import F, Q
from django.shortcuts import get_object_or_404
from django.utils import timezone
from django.utils.dateparse import parse_date, parse_datetime
from common.upload_security import inspect_upload
from apps.moderation.teen_safety import gate_for_teen

from .models import (
    CountdownPartner, CountdownTemplate, DayHighlightMedia, DayLog, UserCountdown,
    Routine, RoutineCheckIn, RoutineHighlight, RoutinePartner,
)
from .serializers import (
    CountdownEventSerializer, CountdownTemplateSerializer, DayHighlightMediaSerializer,
    DayLogSerializer, UserCountdownSerializer, RoutineSerializer, RoutineCheckInSerializer,
    RoutineHighlightSerializer, RoutineReorderSerializer,
)
from .services import advance_calendar_countdowns, advance_matching_countdowns

import os
import uuid


def _accepted_partner(routine, profile):
    return RoutinePartner.objects.filter(
        routine=routine, partner=profile, status='accepted',
    ).first()


def _routine_accessible(pk, profile):
    """Owner, accepted accountability partner, or a public/seeking routine."""
    routine = get_object_or_404(Routine, id=pk)
    partner = _accepted_partner(routine, profile)
    if routine.user_id == profile.pk or partner or routine.visibility == 'public':
        return routine, partner
    return None, None


def _accepted_countdown_partner(countdown, profile):
    return CountdownPartner.objects.filter(
        countdown=countdown, partner=profile, status='accepted',
    ).first()


def _is_confirmed_buddy(owner_profile, partner_profile):
    from apps.profiles.models import BuddyRelationship

    return BuddyRelationship.objects.filter(
        Q(from_user=owner_profile, to_user=partner_profile) |
        Q(from_user=partner_profile, to_user=owner_profile),
        status='confirmed',
    ).exists()


def _resolve_profile(identifier, by_profile_id=False):
    """Resolve a Profile by user/profile id or username; None if absent/invalid."""
    from apps.profiles.models import Profile

    if identifier is None or (isinstance(identifier, str) and not identifier.strip()):
        return None
    identifier = str(identifier).strip()
    try:
        if by_profile_id:
            return Profile.objects.get(user_id=identifier)
        return Profile.objects.get(username=identifier)
    except (Profile.DoesNotExist, ValueError, TypeError):
        # A malformed UUID against a UUID pk raises ValidationError (a
        # ValueError subclass in practice) rather than DoesNotExist.
        return None
    except Exception:  # noqa: BLE001 — bulk invite must survive one bad identifier
        return None


def _invite_accountability_partner(
    *,
    partner_model,
    fk_name,
    fk_obj,
    owner_profile,
    partner_profile,
    notify_on_miss=True,
    notification_title='',
    notification_body='',
    notification_metadata=None,
    dedupe_key='',
):
    """Invite ``partner_profile`` to a routine/countdown; shared by single+bulk.

    Returns ``(row, error_message, error_status)`` — exactly one of row /
    error_message is set. Mirrors the original RoutinePartnerView.post rules:
    confirmed buddies only, already-accepted is a conflict.
    """
    if partner_profile.pk == owner_profile.pk or not _is_confirmed_buddy(owner_profile, partner_profile):
        return None, 'Only a confirmed buddy can be invited.', status.HTTP_400_BAD_REQUEST
    row, created = partner_model.objects.get_or_create(
        **{fk_name: fk_obj, 'partner': partner_profile},
    )
    if not created and row.status == 'accepted':
        return None, 'Already joined.', status.HTTP_409_CONFLICT
    row.status = 'pending'
    row.notify_on_miss = bool(notify_on_miss)
    row.save(update_fields=['status', 'notify_on_miss', 'updated_at'])
    from apps.notifications.tasks import create_notification

    create_notification.delay(
        str(partner_profile.user_id), 'accountability_ping',
        notification_title,
        notification_body,
        notification_metadata or {},
        dedupe_key,
    )
    return row, None, None


def _bulk_invite_partners(
    *,
    request,
    partner_model,
    fk_name,
    fk_obj,
    owner_profile,
    build_notification,
):
    """Invite every identifier in a bulk payload; never fails on one bad row.

    ``build_notification(partner_profile)`` returns
    ``(title, body, metadata, dedupe_key)``. Returns
    ``(invited_profile_ids, errors)`` where errors are
    ``{'identifier': ..., 'message': ...}`` dicts.
    """
    data = request.data if isinstance(request.data, dict) else {}
    profile_ids = data.get('profile_ids') or []
    usernames = data.get('usernames') or []
    if not isinstance(profile_ids, list):
        profile_ids = [profile_ids]
    if not isinstance(usernames, list):
        usernames = [usernames]
    notify_on_miss = data.get('notify_on_miss', True)

    invited = []
    errors = []
    seen_partner_ids = set()

    def _attempt(identifier, by_profile_id):
        partner = _resolve_profile(identifier, by_profile_id=by_profile_id)
        if partner is None:
            errors.append({'identifier': str(identifier), 'message': 'Buddy not found.'})
            return
        if partner.pk in seen_partner_ids:
            return
        seen_partner_ids.add(partner.pk)
        title, body, metadata, dedupe_key = build_notification(partner)
        row, error_message, _error_status = _invite_accountability_partner(
            partner_model=partner_model,
            fk_name=fk_name,
            fk_obj=fk_obj,
            owner_profile=owner_profile,
            partner_profile=partner,
            notify_on_miss=notify_on_miss,
            notification_title=title,
            notification_body=body,
            notification_metadata=metadata,
            dedupe_key=dedupe_key,
        )
        if error_message:
            errors.append({'identifier': str(identifier), 'message': error_message})
            return
        invited.append(str(partner.pk))

    for raw in profile_ids:
        _attempt(raw, by_profile_id=True)
    for raw in usernames:
        _attempt(raw, by_profile_id=False)
    return invited, errors


def _notify_countdown_partners(countdown, actor_profile, event, title, body):
    """Notify accepted countdown partners about a check-in/reset (not actor)."""
    from apps.notifications.tasks import create_notification

    for partner in CountdownPartner.objects.filter(
        countdown=countdown, status='accepted',
    ).select_related('partner'):
        if partner.partner_id == actor_profile.pk:
            continue
        create_notification.delay(
            str(partner.partner.user_id), 'accountability_ping',
            title,
            body,
            {'countdown_id': str(countdown.id), 'event': event},
            f'countdown:{countdown.id}:{event}:{timezone.localdate()}:{partner.partner_id}',
        )


def _truthy_flag(value) -> bool:
    if isinstance(value, str):
        return value.strip().lower() in ('true', '1', 'yes')
    return bool(value)


_DAY_HIGHLIGHT_EXTENSIONS = {
    'photo': {'.jpg', '.jpeg', '.png', '.webp', '.gif'},
    'video': {'.mp4', '.mov', '.webm', '.m4v'},
    'voice': {'.mp3', '.wav', '.ogg', '.m4a'},
}


def _recompute_routine_from_checkins(routine):
    """Rebuild streak/completed_today/last_checkin_at from remaining rows.

    Streak is recomputed as the number of distinct owner-logged ``done``
    dates (partner-logged sessions never moved the owner's streak, so they
    don't count here either). ``completed_today`` is whether any such row
    falls today.
    """
    done_qs = routine.check_ins.filter(status='done', logged_by__isnull=True)
    dates = set()
    last_checkin_at = None
    for occurred_at in done_qs.values_list('occurred_at', flat=True):
        dates.add(timezone.localtime(occurred_at).date())
        if last_checkin_at is None or occurred_at > last_checkin_at:
            last_checkin_at = occurred_at
    routine.streak = len(dates)
    routine.completed_today = timezone.localdate() in dates
    routine.last_checkin_at = last_checkin_at
    routine.save(update_fields=[
        'streak', 'completed_today', 'last_checkin_at', 'updated_at',
    ])
    return routine


def _format_remaining(delta: timedelta) -> str:
    """"23h 12m" — how long until the next check-in opens."""
    total = max(0, int(delta.total_seconds()))
    hours, remainder = divmod(total, 3600)
    minutes = remainder // 60
    if hours:
        return f'{hours}h {minutes}m'
    return f'{minutes}m'


class CountdownTemplateListView(views.APIView):
    """List active countdown templates offered to all users."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        qs = CountdownTemplate.objects.filter(is_active=True)
        return Response({
            'success': True,
            'data': CountdownTemplateSerializer(qs, many=True).data,
            'message': 'Templates.', 'errors': None, 'pagination': None,
        })


class UserCountdownListView(views.APIView):
    """List and create the authenticated user's countdowns."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        # Wall-clock countdowns catch up on read (bounded to this profile's
        # calendar-signal countdowns) so the list never shows stale counts.
        try:
            advance_calendar_countdowns(request.user.profile)
        except Exception:  # noqa: BLE001 — a failed catch-up must not break the list
            pass
        qs = UserCountdown.objects.filter(user=request.user.profile)
        is_active = request.query_params.get('is_active')
        if is_active is not None:
            qs = qs.filter(is_active=is_active.lower() == 'true')
        return Response({
            'success': True,
            'data': UserCountdownSerializer(qs, many=True).data,
            'message': 'Countdowns.', 'errors': None, 'pagination': {'count': qs.count()},
        })

    def post(self, request):
        # Offline replay: a queued create re-sent after a lost response must
        # return the same row instead of creating a duplicate.
        client_id = str(request.data.get('client_id') or '').strip()[:64]
        if client_id:
            existing = UserCountdown.objects.filter(
                user=request.user.profile, client_id=client_id,
            ).first()
            if existing is not None:
                return Response({
                    'success': True,
                    'data': UserCountdownSerializer(existing).data,
                    'message': 'Countdown already created.', 'errors': None, 'pagination': None,
                })
        serializer = UserCountdownSerializer(data=request.data, context={'request': request})
        serializer.is_valid(raise_exception=True)
        obj = serializer.save(user=request.user.profile)
        # The stream starts with the creation of the countdown.
        obj._write_event('create')
        return Response({
            'success': True,
            'data': UserCountdownSerializer(obj).data,
            'message': 'Countdown created.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class UserCountdownDetailView(views.APIView):
    """Retrieve, update, or delete a single user countdown."""
    permission_classes = [permissions.IsAuthenticated]

    def get_object(self, pk):
        return get_object_or_404(UserCountdown, id=pk, user=self.request.user.profile)

    def get(self, request, pk):
        obj = self.get_object(pk)
        return Response({
            'success': True,
            'data': UserCountdownSerializer(obj).data,
            'message': 'OK', 'errors': None, 'pagination': None,
        })

    def patch(self, request, pk):
        obj = self.get_object(pk)
        serializer = UserCountdownSerializer(obj, data=request.data, partial=True, context={'request': request})
        serializer.is_valid(raise_exception=True)
        obj = serializer.save()
        # An edit is part of the story too — record what changed.
        obj._write_event('edit', note=(request.data.get('custom_reason') or '')[:200])
        return Response({
            'success': True,
            'data': UserCountdownSerializer(obj).data,
            'message': 'Updated.', 'errors': None, 'pagination': None,
        })

    def delete(self, request, pk):
        obj = self.get_object(pk)
        obj.delete()
        return Response({
            'success': True, 'data': None,
            'message': 'Deleted.', 'errors': None, 'pagination': None,
        })


class CountdownSignalListView(views.APIView):
    """GET /countdowns/signals/ — the signals an automatic countdown can use.

    Each signal names something the app can observe, so the user picks what
    should move the countdown rather than typing a magic string.
    """
    permission_classes = [permissions.IsAuthenticated]

    SIGNALS = [
        {'key': 'activity_walk', 'label': 'A logged walk', 'unit': 'days'},
        {'key': 'activity_run', 'label': 'A logged run', 'unit': 'days'},
        {'key': 'activity_cycle', 'label': 'A logged cycle', 'unit': 'days'},
        {'key': 'activity_hike', 'label': 'A logged hike', 'unit': 'days'},
        {'key': 'gym_checkin', 'label': 'A gym check-in', 'unit': 'days'},
        {'key': 'workout_logged', 'label': 'A logged workout', 'unit': 'days'},
        {'key': 'calendar_day', 'label': 'Time passing — each day', 'unit': 'days'},
        {'key': 'calendar_hour', 'label': 'Time passing — each hour', 'unit': 'hours'},
    ]

    def get(self, request):
        return Response({
            'success': True,
            'data': self.SIGNALS,
            'message': 'Signals.', 'errors': None, 'pagination': None,
        })


class CountdownEventListView(views.APIView):
    """GET /countdowns/<id>/events/ — a countdown's stream.

    The stream is the history the analytics page reads: every check-in,
    automatic advance and reset, with the counter's value and the time gaps.
    """
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, pk):
        countdown = get_object_or_404(UserCountdown, id=pk, user=request.user.profile)
        qs = countdown.events.all()
        event_type = request.query_params.get('event_type')
        if event_type:
            qs = qs.filter(event_type=event_type)
        limit = min(int(request.query_params.get('limit', 100)), 500)
        return Response({
            'success': True,
            'data': CountdownEventSerializer(qs[:limit], many=True).data,
            'message': 'Events.', 'errors': None, 'pagination': {'count': qs.count()},
        })

    def post(self, request, pk):
        """Add a free-text note/highlight to the stream (does not move the counter)."""
        countdown = get_object_or_404(UserCountdown, id=pk, user=request.user.profile)
        note = (request.data.get('note') or '').strip()[:200]
        if not note:
            return Response({
                'success': False, 'data': None,
                'message': 'A note is required.', 'errors': {'note': ['This field may not be blank.']},
                'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        event = countdown._write_event('note', note=note)
        return Response({
            'success': True,
            'data': CountdownEventSerializer(event).data,
            'message': 'Note added.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class CountdownCheckInView(views.APIView):
    """Manual check-in: advance a manual countdown by one unit.

    A check-in unlocks once per unit — an hourly countdown unlocks every
    hour, a daily one every 24 hours — so the counter cannot be inflated by
    tapping repeatedly.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, pk):
        obj = get_object_or_404(UserCountdown, id=pk, user=request.user.profile)
        if obj.countdown_type != 'manual':
            return Response({
                'success': False, 'data': None,
                'message': 'Only manual countdowns can be checked in.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        ready, unlock = obj.checkin_ready_at()
        if not ready:
            remaining = unlock - timezone.now()
            return Response({
                'success': False,
                'data': {
                    'next_checkin_at': unlock.isoformat(),
                    'remaining_seconds': int(remaining.total_seconds()),
                },
                'message': (
                    f'Next check-in opens in {_format_remaining(remaining)} '
                    f'— a {obj.unit} countdown can be checked in once per {obj.unit[:-1]}.'
                ),
                'errors': None, 'pagination': None,
            }, status=status.HTTP_409_CONFLICT)

        obj.advance(amount=1, note=(request.data.get('note') or '').strip()[:200])
        actor = request.user.profile
        _notify_countdown_partners(
            obj, actor, 'countdown_checkin',
            f'{obj.display_reason} check-in',
            f'{actor.display_name or actor.username} checked in.',
        )
        return Response({
            'success': True,
            'data': UserCountdownSerializer(obj).data,
            'message': 'Checked in.', 'errors': None, 'pagination': None,
        })


class CountdownResetView(views.APIView):
    """Reset a countdown to zero."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, pk):
        obj = get_object_or_404(UserCountdown, id=pk, user=request.user.profile)
        obj.reset(note=(request.data.get('note') or '').strip()[:200])
        actor = request.user.profile
        _notify_countdown_partners(
            obj, actor, 'countdown_reset',
            f'{obj.display_reason} reset',
            f'{actor.display_name or actor.username} reset their countdown.',
        )
        return Response({
            'success': True,
            'data': UserCountdownSerializer(obj).data,
            'message': 'Reset.', 'errors': None, 'pagination': None,
        })


class CountdownPartnerView(views.APIView):
    """List, invite, accept, or decline countdown accountability partners."""

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, pk):
        countdown = get_object_or_404(UserCountdown, id=pk)
        viewer = request.user.profile
        if countdown.user_id != viewer.pk and not CountdownPartner.objects.filter(
            countdown=countdown, partner=viewer, status='accepted',
        ).exists():
            return Response({
                'success': False, 'data': None, 'message': 'Not allowed.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        rows = CountdownPartner.objects.filter(countdown=countdown).select_related('partner')
        return Response({'success': True, 'data': [
            {
                'id': str(row.id), 'profile_id': str(row.partner.pk),
                'username': row.partner.username,
                'display_name': row.partner.display_name,
                'avatar_url': row.partner.avatar_url or '',
                'status': row.status, 'notify_on_miss': row.notify_on_miss,
                'joined_at': row.joined_at.isoformat() if row.joined_at else None,
            }
            for row in rows
        ], 'message': 'Partners.', 'errors': None, 'pagination': None})

    def post(self, request, pk):
        countdown = get_object_or_404(UserCountdown, id=pk, user=request.user.profile)
        by_profile_id = bool(request.data.get('profile_id'))
        identifier = request.data.get('profile_id') or request.data.get('username')
        partner = _resolve_profile(identifier, by_profile_id=by_profile_id)
        if partner is None:
            return Response({
                'success': False, 'data': None, 'message': 'Buddy not found.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)
        actor = request.user.profile
        row, error_message, error_status = _invite_accountability_partner(
            partner_model=CountdownPartner,
            fk_name='countdown',
            fk_obj=countdown,
            owner_profile=countdown.user,
            partner_profile=partner,
            notify_on_miss=request.data.get('notify_on_miss', True),
            notification_title='Countdown accountability invite',
            notification_body=(
                f'{actor.display_name or actor.username} invited you to '
                f'{countdown.display_reason}.'
            ),
            notification_metadata={'countdown_id': str(countdown.id), 'event': 'invite'},
            dedupe_key=f'countdown:{countdown.id}:invite:{partner.pk}',
        )
        if error_message:
            return Response({
                'success': False, 'data': None, 'message': error_message,
                'errors': None, 'pagination': None,
            }, status=error_status)
        return Response({
            'success': True,
            'data': {
                'id': str(row.id), 'status': row.status,
                'profile_id': str(partner.pk),
            },
            'message': 'Invite sent.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)

    def patch(self, request, pk):
        row = get_object_or_404(
            CountdownPartner, countdown_id=pk, partner=request.user.profile,
        )
        status_value = request.data.get('status')
        if not status_value:
            action = str(request.data.get('action') or '').strip().lower()
            status_value = {'accept': 'accepted', 'decline': 'declined'}.get(action)
        elif status_value == 'accept':
            status_value = 'accepted'
        elif status_value == 'decline':
            status_value = 'declined'
        if status_value not in ('accepted', 'declined'):
            return Response({
                'success': False, 'data': None,
                'message': 'status must be accepted or declined.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        row.status = status_value
        row.joined_at = timezone.now() if status_value == 'accepted' else None
        row.save(update_fields=['status', 'joined_at', 'updated_at'])
        return Response({
            'success': True, 'data': {'status': row.status},
            'message': 'Updated.', 'errors': None, 'pagination': None,
        })


class CountdownPartnerBulkView(views.APIView):
    """Invite many buddies to a countdown partner role in one call."""

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, pk):
        countdown = get_object_or_404(UserCountdown, id=pk, user=request.user.profile)
        actor = request.user.profile

        def build_notification(partner):
            return (
                'Countdown accountability invite',
                f'{actor.display_name or actor.username} invited you to '
                f'{countdown.display_reason}.',
                {'countdown_id': str(countdown.id), 'event': 'invite'},
                f'countdown:{countdown.id}:invite:{partner.pk}',
            )

        invited, errors = _bulk_invite_partners(
            request=request,
            partner_model=CountdownPartner,
            fk_name='countdown',
            fk_obj=countdown,
            owner_profile=countdown.user,
            build_notification=build_notification,
        )
        return Response({
            'success': True,
            'data': {'invited': invited, 'errors': errors},
            'message': 'Bulk invite processed.', 'errors': None, 'pagination': None,
        })


class CountdownJoinView(views.APIView):
    """Join a public / partner-seeking countdown as an accountability partner.

    Mirrors RoutineJoinView: direct join (accepted immediately) is the point
    of seeking_partner / public visibility; anything else goes through the
    owner's invite flow.
    """

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, pk):
        countdown = get_object_or_404(UserCountdown, id=pk)
        viewer = request.user.profile
        if countdown.user_id == viewer.pk:
            return Response({
                'success': False, 'data': None, 'message': 'You own this countdown.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if countdown.visibility != 'public' and not countdown.seeking_partner:
            return Response({
                'success': False, 'data': None,
                'message': 'This countdown is not open for joining.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        row, created = CountdownPartner.objects.get_or_create(countdown=countdown, partner=viewer)
        if row.status == 'accepted' and not created:
            return Response({
                'success': True,
                'data': {'status': 'accepted', 'already_joined': True},
                'message': 'Already joined.', 'errors': None, 'pagination': None,
            })
        row.status = 'accepted'
        row.joined_at = timezone.now()
        row.save(update_fields=['status', 'joined_at', 'updated_at'])
        from apps.notifications.tasks import create_notification

        create_notification.delay(
            str(countdown.user.user_id), 'accountability_ping',
            'New accountability partner',
            f'{viewer.display_name or viewer.username} joined {countdown.display_reason}.',
            {'countdown_id': str(countdown.id), 'event': 'partner_joined'},
            f'countdown:{countdown.id}:joined:{viewer.pk}',
        )
        return Response({
            'success': True,
            'data': {'status': 'accepted', 'partner_id': str(row.id)},
            'message': 'Joined as accountability partner.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class CountdownAutoAdvanceView(views.APIView):
    """Server endpoint for automatic signals to advance a countdown.

    Called by activity/gps/workout handlers when an automatic countdown
    should advance (e.g. a logged walk advances the 'walking days' countdown).

    Staff only: a countdown that advances on a signal from the user's own
    activity is advanced by the activity handler, which calls
    ``services.advance_matching_countdowns`` directly. Letting the account
    owner call this would let them advance a streak by tapping a button.
    """
    permission_classes = [permissions.IsAdminUser]

    def post(self, request):
        signal = request.data.get('signal')
        if not signal:
            return Response({
                'success': False, 'data': None,
                'message': 'signal is required.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        advanced = advance_matching_countdowns(request.user.profile, signal)

        return Response({
            'success': True,
            'data': {'advanced_ids': advanced, 'count': len(advanced)},
            'message': 'Auto-advance processed.', 'errors': None, 'pagination': None,
        })


class CountdownSeedTemplatesView(views.APIView):
    """Seed the default countdown templates (idempotent). Dev/staff only."""
    permission_classes = [permissions.IsAdminUser]

    DEFAULT_TEMPLATES = [
        {
            'code': 'sobriety', 'title': 'Sobriety', 'unit': 'days',
            'description': 'Days since last drink.', 'icon': '🍻', 'color': '#ef4444',
            'default_target': 90, 'category': 'health', 'sort_order': 1,
        },
        {
            'code': 'no_artificial_sugars', 'title': 'No Artificial Sugars', 'unit': 'days',
            'description': 'Days without artificial sweeteners.', 'icon': '🍬', 'color': '#f59e0b',
            'default_target': 0, 'category': 'health', 'sort_order': 2,
        },
        {
            'code': 'no_animal_proteins', 'title': 'No Animal Proteins', 'unit': 'days',
            'description': 'Days without meat, fish, eggs, or dairy.', 'icon': '🌱', 'color': '#22c55e',
            'default_target': 0, 'category': 'health', 'sort_order': 3,
        },
        {
            'code': 'gym_attendance', 'title': 'Gym Attendance', 'unit': 'days',
            'description': 'Consecutive days with a gym visit.', 'icon': '🏋️', 'color': '#3b82f6',
            'default_target': 0, 'category': 'habits', 'sort_order': 4,
        },
        {
            'code': 'walking_days', 'title': 'Walking Days', 'unit': 'days',
            'description': 'Days with a logged walk.', 'icon': '🚶', 'color': '#10b981',
            'default_target': 0, 'category': 'habits', 'sort_order': 5,
        },
        {
            'code': 'no_drugs', 'title': 'No Drugs', 'unit': 'days',
            'description': 'Days drug-free.', 'icon': '💊', 'color': '#dc2626',
            'default_target': 0, 'category': 'health', 'sort_order': 6,
        },
        {
            'code': 'no_nut_month', "title": "No Nut Month", 'unit': 'days',
            'description': 'Days without nuts.', 'icon': '🥜', 'color': '#a855f7',
            'default_target': 30, 'category': 'habits', 'sort_order': 7,
        },
        {
            'code': 'dry_january', 'title': 'Dry January', 'unit': 'days',
            'description': '31 days alcohol-free in January.', 'icon': '🍸', 'color': '#0ea5e9',
            'default_target': 31, 'category': 'health', 'sort_order': 8,
        },
        {
            'code': 'sober_october', 'title': 'Sober October', 'unit': 'days',
            'description': '31 days alcohol-free in October.', 'icon': '🎃', 'color': '#f97316',
            'default_target': 31, 'category': 'health', 'sort_order': 9,
        },
        {
            'code': '75_hard', 'title': '75 Hard', 'unit': 'days',
            'description': '75 days of workouts, diet, reading and discipline.', 'icon': '🔥', 'color': '#dc2626',
            'default_target': 75, 'category': 'challenge', 'sort_order': 10,
        },
        {
            'code': 'no_sugar', 'title': 'No Sugar', 'unit': 'days',
            'description': 'Days without added sugar.', 'icon': '🍭', 'color': '#f59e0b',
            'default_target': 30, 'category': 'health', 'sort_order': 11,
        },
        {
            'code': 'caffeine_free', 'title': 'Caffeine Free', 'unit': 'days',
            'description': 'Days without caffeine.', 'icon': '☕', 'color': '#92400e',
            'default_target': 30, 'category': 'health', 'sort_order': 12,
        },
        {
            'code': 'alcohol_free', 'title': 'Alcohol Free', 'unit': 'days',
            'description': 'Days without alcohol.', 'icon': '🍺', 'color': '#ef4444',
            'default_target': 30, 'category': 'health', 'sort_order': 13,
        },
        {
            'code': 'smoke_free', 'title': 'Smoke Free', 'unit': 'days',
            'description': 'Days without smoking.', 'icon': '🚭', 'color': '#64748b',
            'default_target': 30, 'category': 'health', 'sort_order': 14,
        },
        {
            'code': 'nofap', 'title': 'NoFap', 'unit': 'days',
            'description': 'Days of sexual abstinence / self-control.', 'icon': '⚡', 'color': '#8b5cf6',
            'default_target': 30, 'category': 'habits', 'sort_order': 15,
        },
        {
            'code': 'weight_journey', 'title': 'Weight Journey', 'unit': 'days',
            'description': 'Days on your weight journey.', 'icon': '⚖️', 'color': '#06b6d4',
            'default_target': 0, 'category': 'health', 'sort_order': 16,
        },
        {
            'code': 'marathon_build', 'title': 'Marathon Build', 'unit': 'days',
            'description': '12-week marathon training build.', 'icon': '🏃', 'color': '#22c55e',
            'default_target': 84, 'category': 'challenge', 'sort_order': 17,
        },
        {
            'code': 'custom', 'title': 'Custom Reason', 'unit': 'days',
            'description': 'Your own countdown reason.', 'icon': '📅', 'color': '#6b7280',
            'default_target': 0, 'category': 'habits', 'sort_order': 99,
        },
    ]

    def post(self, request):
        created = 0
        for data in self.DEFAULT_TEMPLATES:
            obj, was_created = CountdownTemplate.objects.update_or_create(
                code=data['code'], defaults=data,
            )
            if was_created:
                created += 1
        return Response({
            'success': True,
            'data': {'created': created, 'total': CountdownTemplate.objects.count()},
            'message': 'Templates seeded.', 'errors': None, 'pagination': None,
        })


class RoutineListView(views.APIView):
    """List and create the authenticated user's routines."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        # Return the complete routine workspace.  The client separates active
        # and past routines; filtering here made the Past tab silently empty
        # and caused clients to treat a valid response as "no routines".
        # Own routines plus routines joined as an accepted accountability
        # partner (is_owner=False in the payload), so a joined routine shows
        # up in the same workspace with its shared log.
        qs = Routine.objects.filter(
            Q(user=request.user.profile)
            | Q(partners__partner=request.user.profile, partners__status='accepted'),
        ).distinct().prefetch_related('partners__partner')
        return Response({
            'success': True,
            'data': RoutineSerializer(qs, many=True, context={'request': request}).data,
            'message': 'Routines.', 'errors': None, 'pagination': {'count': qs.count()},
        })

    def post(self, request):
        # Offline replay: same client_id returns the row already written.
        client_id = str(request.data.get('client_id') or '').strip()[:64]
        if client_id:
            existing = Routine.objects.filter(
                user=request.user.profile, client_id=client_id,
            ).first()
            if existing is not None:
                return Response({
                    'success': True,
                    'data': RoutineSerializer(existing, context={'request': request}).data,
                    'message': 'Routine already created.', 'errors': None, 'pagination': None,
                })
        serializer = RoutineSerializer(data=request.data, context={'request': request})
        serializer.is_valid(raise_exception=True)
        serializer.save(user=request.user.profile)
        return Response({
            'success': True,
            'data': RoutineSerializer(serializer.instance).data,
            'message': 'Routine created.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class PublicRoutineListView(views.APIView):
    """Discover routines explicitly shared by their owners."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        # Public routines, plus any routine whose owner is explicitly seeking
        # an accountability partner — those are joinable even when not public.
        qs = Routine.objects.filter(is_active=True).filter(
            Q(visibility='public') | Q(seeking_partner=True),
        ).exclude(user=request.user.profile).exclude(
            partners__partner=request.user.profile, partners__status='accepted',
        )
        # Same teen pipeline as the other discovery surfaces.
        qs = gate_for_teen(request, qs, 'countdowns.routine').select_related('user')[:100]
        return Response({
            'success': True,
            'data': RoutineSerializer(qs, many=True).data,
            'message': 'Public routines.', 'errors': None,
            'pagination': {'count': qs.count()},
        })


class RoutineDetailView(views.APIView):
    """Retrieve, update, or delete a single routine."""
    permission_classes = [permissions.IsAuthenticated]

    def get_object(self, pk):
        return get_object_or_404(Routine, id=pk, user=self.request.user.profile)

    def get(self, request, pk):
        obj, partner = _routine_accessible(pk, request.user.profile)
        if obj is None:
            return Response({'success': False, 'data': None, 'message': 'Not allowed.', 'errors': None, 'pagination': None}, status=status.HTTP_403_FORBIDDEN)
        data = RoutineSerializer(obj, context={'request': request, 'include_highlights': True}).data
        data['my_partner_status'] = 'accepted' if partner else ('owner' if obj.user_id == request.user.profile.pk else None)
        return Response({
            'success': True,
            'data': data,
            'message': 'OK', 'errors': None, 'pagination': None,
        })

    def patch(self, request, pk):
        obj = self.get_object(pk)
        serializer = RoutineSerializer(
            obj, data=request.data, partial=True,
            context={'request': request},
        )
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response({
            'success': True,
            'data': RoutineSerializer(serializer.instance, context={'request': request}).data,
            'message': 'Updated.', 'errors': None, 'pagination': None,
        })

    def delete(self, request, pk):
        obj = self.get_object(pk)
        obj.is_active = False
        obj.save(update_fields=['is_active'])
        return Response({
            'success': True, 'data': None,
            'message': 'Deleted.', 'errors': None, 'pagination': None,
        })


class RoutineReorderView(views.APIView):
    """Persist a drag-and-drop order for the user's routines."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        serializer = RoutineReorderSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        profile = request.user.profile
        # Assign contiguous positions to OWNED ids only, in submitted order.
        # (Previously non-owned ids consumed vacation positions, so a list
        # containing partner routines left gaps/collisions and the client
        # saw the order snap back after refetch.)
        owned_ids = [
            rid for rid in serializer.validated_data['ordered_ids']
            if Routine.objects.filter(id=rid, user=profile).exists()
        ]
        for index, routine_id in enumerate(owned_ids):
            Routine.objects.filter(id=routine_id, user=profile).update(sort_order=index)
        # Normalise any owned active routines missing from the submitted
        # list after them, keeping their current relative order.
        missing = Routine.objects.filter(user=profile, is_active=True).exclude(
            id__in=owned_ids,
        )
        for offset, routine in enumerate(missing):
            Routine.objects.filter(id=routine.id).update(
                sort_order=len(owned_ids) + offset,
            )
        qs = Routine.objects.filter(user=profile, is_active=True)
        return Response({
            'success': True,
            'data': RoutineSerializer(qs, many=True).data,
            'message': 'Order saved.', 'errors': None, 'pagination': {'count': qs.count()},
        })


class RoutineCheckInView(views.APIView):
    """Check in a routine session, in-app or by hand."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, pk):
        routine, partner = _routine_accessible(pk, request.user.profile)
        if routine is None or (routine.user_id != request.user.profile.pk and not partner):
            return Response({
                'success': False, 'data': None,
                'message': 'Only the owner or an accepted accountability partner can log this routine.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        is_owner = routine.user_id == request.user.profile.pk
        value = request.data.get('value')
        if value is not None:
            try:
                value = int(value)
            except (TypeError, ValueError):
                return Response({
                    'success': False, 'data': None,
                    'message': 'value must be a whole number.', 'errors': None, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)
            if value < 0:
                value = 0

        occurred_raw = (request.data.get('occurred_at') or '').strip()
        occurred_at = parse_datetime(occurred_raw) if occurred_raw else timezone.now()
        if occurred_at is None:
            occurred_at = timezone.now()

        requested_status = str(request.data.get('status') or '').strip().lower()
        if requested_status and requested_status not in ('done', 'skipped'):
            return Response({
                'success': False, 'data': None,
                'message': 'status must be done or skipped.', 'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        skipped = requested_status == 'skipped' or _truthy_flag(request.data.get('skipped'))

        # Offline replay: a check-in re-sent after a lost response must not
        # move the streak a second time.
        client_id = str(request.data.get('client_id') or '').strip()[:64]
        if client_id:
            existing = RoutineCheckIn.objects.filter(
                routine=routine, client_id=client_id,
            ).first()
            if existing is not None:
                return Response({
                    'success': True,
                    'data': {
                        'routine': RoutineSerializer(routine, context={'request': request}).data,
                        'check_in': RoutineCheckInSerializer(existing).data,
                    },
                    'message': 'Check-in already recorded.',
                    'errors': None, 'pagination': None,
                })

        checkin = RoutineCheckIn.objects.create(
            routine=routine,
            logged_by=None if is_owner else request.user.profile,
            value=value,
            note=(request.data.get('note') or '').strip()[:300],
            status='skipped' if skipped else 'done',
            source='manual' if routine.tracking == 'manual' else 'app',
            occurred_at=occurred_at,
            client_id=client_id,
        )
        if skipped:
            # A skip is recorded for honesty/analytics but moves nothing:
            # no streak, completed_today, last_checkin_at or partner ping.
            return Response({
                'success': True,
                'data': {
                    'routine': RoutineSerializer(routine).data,
                    'check_in': RoutineCheckInSerializer(checkin).data,
                },
                'message': 'Skipped.', 'errors': None, 'pagination': None,
            }, status=status.HTTP_201_CREATED)
        # A partner logging their own session is visible in the shared log but
        # must not move the owner's streak/completion.
        if is_owner:
            Routine.objects.filter(pk=routine.pk).update(
                streak=F('streak') + 1,
                completed_today=True,
                last_checkin_at=occurred_at,
            )
            routine.refresh_from_db()
        from apps.notifications.tasks import create_notification
        if not is_owner:
            create_notification.delay(
                str(routine.user.user_id), 'accountability_ping',
                f'{routine.display_name} partner check-in',
                f'{request.user.profile.display_name or request.user.profile.username} logged a session.',
                {'routine_id': str(routine.id), 'event': 'partner_checkin', 'value': value},
                f'routine:{routine.id}:partner-checkin:{checkin.id}',
            )
        for partner in RoutinePartner.objects.filter(
            routine=routine, status='accepted',
        ).select_related('partner'):
            if partner.partner_id == request.user.profile.pk:
                continue
            create_notification.delay(
                str(partner.partner.user_id), 'accountability_ping',
                f'{routine.display_name} check-in',
                f'{request.user.profile.display_name or request.user.profile.username} checked in.',
                {'routine_id': str(routine.id), 'event': 'checkin', 'value': value},
                f'routine:{routine.id}:checkin:{timezone.localdate()}:{partner.partner_id}',
            )
        return Response({
            'success': True,
            'data': {
                'routine': RoutineSerializer(routine).data,
                'check_in': RoutineCheckInSerializer(checkin).data,
            },
            'message': 'Checked in.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class RoutinePartnerView(views.APIView):
    """List, invite, accept, or decline routine accountability partners."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, pk):
        routine = get_object_or_404(Routine, id=pk)
        viewer = request.user.profile
        if routine.user_id != viewer.pk and not RoutinePartner.objects.filter(
            routine=routine, partner=viewer, status='accepted',
        ).exists():
            return Response({'detail': 'Not allowed.'}, status=status.HTTP_403_FORBIDDEN)
        rows = RoutinePartner.objects.filter(routine=routine).select_related('partner')
        return Response({'success': True, 'data': [
            {
                'id': str(row.id), 'profile_id': str(row.partner.pk),
                'username': row.partner.username,
                'display_name': row.partner.display_name,
                'avatar_url': row.partner.avatar_url or '',
                'status': row.status, 'notify_on_miss': row.notify_on_miss,
            }
            for row in rows
        ], 'message': 'Partners.', 'errors': None, 'pagination': None})

    def post(self, request, pk):
        routine = get_object_or_404(Routine, id=pk, user=request.user.profile)
        by_profile_id = bool(request.data.get('profile_id'))
        identifier = request.data.get('profile_id') or request.data.get('username')
        partner = _resolve_profile(identifier, by_profile_id=by_profile_id)
        if partner is None:
            return Response({'detail': 'Buddy not found.'}, status=status.HTTP_404_NOT_FOUND)
        row, error_message, error_status = _invite_accountability_partner(
            partner_model=RoutinePartner,
            fk_name='routine',
            fk_obj=routine,
            owner_profile=routine.user,
            partner_profile=partner,
            notify_on_miss=request.data.get('notify_on_miss', True),
            notification_title='Routine accountability invite',
            notification_body=(
                f'{request.user.profile.display_name or request.user.profile.username} '
                f'invited you to {routine.display_name}.'
            ),
            notification_metadata={'routine_id': str(routine.id), 'event': 'invite'},
            dedupe_key=f'routine:{routine.id}:invite:{partner.pk}',
        )
        if error_message:
            return Response({'detail': error_message}, status=error_status)
        return Response({'success': True, 'data': {'id': str(row.id), 'status': row.status}, 'message': 'Invite sent.'}, status=status.HTTP_201_CREATED)

    def patch(self, request, pk):
        row = get_object_or_404(RoutinePartner, routine_id=pk, partner=request.user.profile)
        status_value = request.data.get('status')
        if status_value not in ('accepted', 'declined'):
            return Response({'detail': 'status must be accepted or declined.'}, status=status.HTTP_400_BAD_REQUEST)
        row.status = status_value
        row.joined_at = timezone.now() if status_value == 'accepted' else None
        row.save(update_fields=['status', 'joined_at', 'updated_at'])
        return Response({'success': True, 'data': {'status': row.status}, 'message': 'Updated.'})


class RoutinePartnerBulkView(views.APIView):
    """Invite many buddies to a routine partner role in one call."""

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, pk):
        routine = get_object_or_404(Routine, id=pk, user=request.user.profile)
        actor = request.user.profile

        def build_notification(partner):
            return (
                'Routine accountability invite',
                f'{actor.display_name or actor.username} invited you to {routine.display_name}.',
                {'routine_id': str(routine.id), 'event': 'invite'},
                f'routine:{routine.id}:invite:{partner.pk}',
            )

        invited, errors = _bulk_invite_partners(
            request=request,
            partner_model=RoutinePartner,
            fk_name='routine',
            fk_obj=routine,
            owner_profile=routine.user,
            build_notification=build_notification,
        )
        return Response({
            'success': True,
            'data': {'invited': invited, 'errors': errors},
            'message': 'Bulk invite processed.', 'errors': None, 'pagination': None,
        })


class RoutineCheckInListView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, pk):
        routine, partner = _routine_accessible(pk, request.user.profile)
        if routine is None or (routine.user_id != request.user.profile.pk and not partner):
            return Response({'success': False, 'data': None, 'message': 'Not allowed.', 'errors': None, 'pagination': None}, status=status.HTTP_403_FORBIDDEN)
        rows = routine.check_ins.all()[:50]
        return Response({
            'success': True, 'data': RoutineCheckInSerializer(rows, many=True).data,
            'message': 'OK', 'errors': None, 'pagination': {'count': routine.check_ins.count()},
        })


class RoutineCheckInDeleteView(views.APIView):
    """DELETE one check-in; owner or the partner who logged it only.

    Deleting recomputes the routine's streak/completed_today/
    last_checkin_at from the remaining done rows (see
    ``_recompute_routine_from_checkins``) so a mistaken tap can be undone.
    """
    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request, pk, checkin_id):
        routine = get_object_or_404(Routine, id=pk)
        checkin = get_object_or_404(RoutineCheckIn, id=checkin_id, routine=routine)
        viewer = request.user.profile
        if routine.user_id != viewer.pk and checkin.logged_by_id != viewer.pk:
            return Response({
                'success': False, 'data': None, 'message': 'Not allowed.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        checkin.delete()
        _recompute_routine_from_checkins(routine)
        return Response({
            'success': True,
            'data': {'routine': RoutineSerializer(routine).data},
            'message': 'Check-in removed.', 'errors': None, 'pagination': None,
        })


class RoutineHighlightListView(views.APIView):
    """Highlights (photo/voice/video) attached to a routine."""
    permission_classes = [permissions.IsAuthenticated]
    parser_classes = [MultiPartParser, FormParser]

    def get(self, request, pk):
        routine, partner = _routine_accessible(pk, request.user.profile)
        if routine is None or (routine.user_id != request.user.profile.pk and not partner):
            return Response({'success': False, 'data': None, 'message': 'Not allowed.', 'errors': None, 'pagination': None}, status=status.HTTP_403_FORBIDDEN)
        kind = request.query_params.get('kind')
        qs = routine.highlights.all()
        if kind in ('photo', 'voice', 'video'):
            qs = qs.filter(kind=kind)
        return Response({
            'success': True, 'data': RoutineHighlightSerializer(qs[:60], many=True).data,
            'message': 'OK', 'errors': None, 'pagination': {'count': qs.count()},
        })

    def post(self, request, pk):
        routine = get_object_or_404(Routine, id=pk, user=request.user.profile)
        # Offline replay: same client_id returns the row already written.
        client_id = str(request.data.get('client_id') or '').strip()
        if client_id:
            existing = RoutineHighlight.objects.filter(
                routine=routine, client_id=client_id[:120],
            ).first()
            if existing is not None:
                return Response({
                    'success': True,
                    'data': RoutineHighlightSerializer(existing).data,
                    'message': 'Highlight already saved.', 'errors': None, 'pagination': None,
                })
        kind = request.data.get('kind', 'photo')
        if kind not in ('photo', 'voice', 'video'):
            return Response({
                'success': False, 'data': None,
                'message': 'kind must be photo, voice or video.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        upload = request.FILES.get('file') or request.FILES.get('media')
        file_url = (request.data.get('file_url') or '').strip()
        if not upload and not file_url:
            return Response({
                'success': False, 'data': None,
                'message': 'A file or file_url is required.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        if upload:
            allowed = {
                '.jpg', '.jpeg', '.png', '.webp', '.gif',
            } if kind == 'photo' else {
                '.mp3', '.wav', '.ogg', '.m4a',
            } if kind == 'voice' else {
                '.mp4', '.mov', '.webm', '.m4v',
            }
            safe, reason, payload = inspect_upload(upload, allowed)
            if not safe:
                return Response({
                    'success': False, 'data': None,
                    'message': reason, 'upload_flag': 'unsafe_file',
                    'errors': {'file': [reason]}, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)
            ext = os.path.splitext(upload.name)[1].lower()
            saved_name = default_storage.save(
                f'routines/{routine.id}/highlights/{uuid.uuid4().hex}{ext}',
                ContentFile(payload),
            )
            file_url = default_storage.url(saved_name)

        try:
            duration_ms = int(request.data.get('duration_ms') or 0)
        except (TypeError, ValueError):
            duration_ms = None

        try:
            highlight = RoutineHighlight.objects.create(
                routine=routine,
                kind=kind,
                file_url=file_url,
                thumbnail_url=(request.data.get('thumbnail_url') or '').strip()[:1000],
                caption=(request.data.get('caption') or '').strip()[:200],
                duration_ms=duration_ms or None,
                client_id=client_id[:120],
            )
        except IntegrityError:
            if client_id:
                existing = RoutineHighlight.objects.filter(
                    routine=routine, client_id=client_id[:120],
                ).first()
                if existing is not None:
                    return Response({
                        'success': True,
                        'data': RoutineHighlightSerializer(existing).data,
                        'message': 'Highlight already saved.', 'errors': None, 'pagination': None,
                    })
            raise
        return Response({
            'success': True,
            'data': RoutineHighlightSerializer(highlight).data,
            'message': 'Highlight saved.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class RoutineHighlightDetailView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request, pk, highlight_id):
        routine = get_object_or_404(Routine, id=pk, user=request.user.profile)
        highlight = get_object_or_404(RoutineHighlight, id=highlight_id, routine=routine)
        highlight.delete()
        return Response({
            'success': True, 'data': None,
            'message': 'Highlight removed.', 'errors': None, 'pagination': None,
        })


class RoutineJoinView(views.APIView):
    """Join a public / partner-seeking routine as an accountability partner.

    Direct join (accepted immediately) is the point of seeking_partner: the
    owner uploaded/shared the routine explicitly looking for a buddy. Private
    routines still go through the invite flow in RoutinePartnerView.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, pk):
        routine = get_object_or_404(Routine, id=pk)
        viewer = request.user.profile
        if routine.user_id == viewer.pk:
            return Response({'success': False, 'data': None, 'message': 'You own this routine.', 'errors': None, 'pagination': None}, status=status.HTTP_400_BAD_REQUEST)
        if routine.visibility != 'public' and not routine.seeking_partner:
            return Response({'success': False, 'data': None, 'message': 'This routine is not open for joining.', 'errors': None, 'pagination': None}, status=status.HTTP_403_FORBIDDEN)
        row, created = RoutinePartner.objects.get_or_create(routine=routine, partner=viewer)
        if row.status == 'accepted' and not created:
            return Response({'success': True, 'data': {'status': 'accepted', 'already_joined': True}, 'message': 'Already joined.', 'errors': None, 'pagination': None})
        row.status = 'accepted'
        row.joined_at = timezone.now()
        row.save(update_fields=['status', 'joined_at', 'updated_at'])
        from apps.notifications.tasks import create_notification
        create_notification.delay(
            str(routine.user.user_id), 'accountability_ping',
            'New accountability partner',
            f'{viewer.display_name or viewer.username} joined {routine.display_name}.',
            {'routine_id': str(routine.id), 'event': 'partner_joined'},
            f'routine:{routine.id}:joined:{viewer.pk}',
        )
        return Response({
            'success': True,
            'data': {'status': 'accepted', 'partner_id': str(row.id)},
            'message': 'Joined as accountability partner.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class RoutineShareView(views.APIView):
    """Share a routine as a feed post or a moment (story).

    The metrics card is rendered by the client from ``workout_log_data``; the
    user-chosen overlay position travels with it so a story and a feed post
    can place the numbers differently.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, pk):
        from apps.feed.models import Post

        routine = get_object_or_404(Routine, id=pk, user=request.user.profile)
        profile = request.user.profile

        # Sharing to a gym feed is a tag, and only members may tag it
        # (same rule PublishDraftView enforces). Validate destinations
        # before creating the post so a rejection leaves nothing behind.
        gym_tag_id = None
        gym_id = str(request.data.get('gym_id') or '').strip()
        if gym_id:
            from apps.gyms.models import GymMembership

            if not GymMembership.objects.filter(gym_id=gym_id, member=profile).exists():
                return Response({
                    'success': False, 'data': None,
                    'message': 'Join the gym before sharing to its feed.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_403_FORBIDDEN)
            gym_tag_id = gym_id

        community = None
        community_slug = str(request.data.get('community_slug') or '').strip()
        if community_slug:
            from apps.communities.services import resolve_community_for_post

            community, error_status, error_message = resolve_community_for_post(
                community_slug, profile,
            )
            if community is None:
                return Response({
                    'success': False, 'data': None,
                    'message': error_message,
                    'errors': None, 'pagination': None,
                }, status=error_status)

        as_story = bool(request.data.get('as_story'))
        overlay = (request.data.get('overlay_position') or 'middle').strip().lower()
        if overlay not in ('top', 'middle', 'bottom'):
            overlay = 'middle'
        media_url = (request.data.get('media_url') or '').strip()
        visibility = request.data.get('visibility', 'public')
        if visibility not in ('public', 'followers', 'buddies', 'gym_members', 'private'):
            visibility = 'public'

        body = (request.data.get('body') or '').strip() or (
            f'{routine.display_name} — {routine.streak} day streak '
            f'({routine.target} {routine.unit}).'
        )
        metrics = {
            'routine_id': str(routine.id),
            'routine_name': routine.display_name,
            'type': routine.type,
            'streak': routine.streak,
            'target': routine.target,
            'unit': routine.unit,
            'activation': routine.activation,
            'overlay_position': overlay,
            'source': 'routine_share',
        }
        post = Post.objects.create(
            author=profile,
            post_type='moment' if as_story else 'workout_log',
            body=body,
            visibility=visibility,
            media_urls=[media_url] if media_url else [],
            workout_log_data=metrics,
            gym_tag_id=gym_tag_id,
        )
        # Live link: keep the source FK so feed reads re-resolve streak/target
        # instead of freezing the publish-time snapshot forever.
        if hasattr(post, 'source_routine'):
            post.source_routine = routine
            post.source_kind = 'routine'
            post.save(update_fields=['source_routine', 'source_kind', 'updated_at'])
        if community is not None:
            from apps.communities.services import attach_post_to_community

            attach_post_to_community(community, post, profile)
        data = {
            'post_id': str(post.id),
            'post_type': post.post_type,
            'overlay_position': overlay,
        }
        if gym_id:
            data['gym_id'] = gym_id
        if community_slug:
            data['community_slug'] = community_slug
        return Response({
            'success': True,
            'data': data,
            'message': 'Shared.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


def _parse_day_date(raw):
    if raw is None or (isinstance(raw, str) and not raw.strip()):
        return None
    try:
        return parse_date(str(raw).strip())
    except (TypeError, ValueError):
        return None


class DayLogListCreateView(views.APIView):
    """Day journal: GET one day / a range, POST a new entry.

    ``GET ?date=YYYY-MM-DD`` returns ``data`` = list of that day's entries
    (newest first). ``GET ?from=&to=`` (either bound optional) returns a
    list. ``POST`` creates a new entry for ``date`` ({date, mood, text});
    a day may hold many entries.
    """
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        qs = DayLog.objects.filter(
            user=request.user.profile,
        ).prefetch_related('media')
        date_param = request.query_params.get('date')
        if date_param:
            parsed = _parse_day_date(date_param)
            if parsed is None:
                return Response({
                    'success': False, 'data': None, 'message': 'Invalid date.',
                    'errors': {'date': ['Use YYYY-MM-DD.']}, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)
            data = DayLogSerializer(qs.filter(date=parsed)[:50], many=True).data
            return Response({
                'success': True,
                'data': data,
                'message': 'OK', 'errors': None,
                'pagination': {'count': len(data)},
            })
        from_param = request.query_params.get('from')
        to_param = request.query_params.get('to')
        from_date = _parse_day_date(from_param) if from_param else None
        to_date = _parse_day_date(to_param) if to_param else None
        if (from_param and from_date is None) or (to_param and to_date is None):
            return Response({
                'success': False, 'data': None, 'message': 'Invalid date range.',
                'errors': {'date': ['Use YYYY-MM-DD.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if from_date:
            qs = qs.filter(date__gte=from_date)
        if to_date:
            qs = qs.filter(date__lte=to_date)
        data = DayLogSerializer(qs[:366], many=True).data
        return Response({
            'success': True, 'data': data, 'message': 'OK',
            'errors': None, 'pagination': {'count': len(data)},
        })

    def post(self, request):
        parsed = _parse_day_date(request.data.get('date'))
        if parsed is None:
            return Response({
                'success': False, 'data': None, 'message': 'A valid date is required.',
                'errors': {'date': ['Use YYYY-MM-DD.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        client_id = str(request.data.get('client_id') or '').strip()[:64]
        if client_id:
            existing = DayLog.objects.filter(
                user=request.user.profile, client_id=client_id,
            ).prefetch_related('media').first()
            if existing is not None:
                return Response({
                    'success': True, 'data': DayLogSerializer(existing).data,
                    'message': 'Day log already saved.', 'errors': None, 'pagination': None,
                })
        serializer = DayLogSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        log = serializer.save(user=request.user.profile, date=parsed)
        return Response({
            'success': True, 'data': DayLogSerializer(log).data,
            'message': 'Day log saved.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)

    def delete(self, request):
        entry_id = request.data.get('id') or request.query_params.get('id')
        if not entry_id:
            return Response({
                'success': False, 'data': None,
                'message': 'An entry id is required.',
                'errors': {'id': ['This field is required.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        deleted, _ = DayLog.objects.filter(
            user=request.user.profile, id=entry_id,
        ).delete()
        if not deleted:
            return Response({
                'success': False, 'data': None,
                'message': 'Day log entry not found.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)
        return Response({
            'success': True, 'data': None,
            'message': 'Day log entry removed.',
            'errors': None, 'pagination': None,
        })


class DayLogDetailView(views.APIView):
    """Delete one journal entry (owner only)."""

    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request, pk):
        entry = DayLog.objects.filter(user=request.user.profile, id=pk).first()
        if entry is None:
            return Response({
                'success': False, 'data': None,
                'message': 'Day log entry not found.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)
        entry.delete()
        return Response({
            'success': True, 'data': None,
            'message': 'Day log entry removed.',
            'errors': None, 'pagination': None,
        })


class DayLogMediaListCreateView(views.APIView):
    """List/upload media on one owned day log (idempotent by client_id)."""
    permission_classes = [permissions.IsAuthenticated]
    parser_classes = [MultiPartParser, FormParser, JSONParser]

    def get(self, request, pk):
        day_log = get_object_or_404(DayLog, id=pk, user=request.user.profile)
        qs = day_log.media.all()
        kind = request.query_params.get('kind')
        if kind in _DAY_HIGHLIGHT_EXTENSIONS:
            qs = qs.filter(kind=kind)
        data = DayHighlightMediaSerializer(qs[:100], many=True).data
        return Response({
            'success': True, 'data': data, 'message': 'OK',
            'errors': None, 'pagination': {'count': len(data)},
        })

    def post(self, request, pk):
        day_log = get_object_or_404(DayLog, id=pk, user=request.user.profile)
        profile = request.user.profile
        client_id = str(request.data.get('client_id') or '').strip()
        if client_id:
            existing = DayHighlightMedia.objects.filter(
                user=profile, client_id=client_id,
            ).first()
            if existing is not None:
                return Response({
                    'success': True, 'data': DayHighlightMediaSerializer(existing).data,
                    'message': 'Media already saved.', 'errors': None, 'pagination': None,
                }, status=status.HTTP_200_OK)

        kind = str(request.data.get('kind') or 'photo').strip().lower()
        if kind not in _DAY_HIGHLIGHT_EXTENSIONS:
            return Response({
                'success': False, 'data': None,
                'message': 'kind must be photo, video or voice.',
                'errors': {'kind': ['kind must be photo, video or voice.']},
                'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        upload = request.FILES.get('file') or request.FILES.get('media')
        file_url = str(request.data.get('file_url') or '').strip()
        if upload:
            safe, reason, payload = inspect_upload(upload, _DAY_HIGHLIGHT_EXTENSIONS[kind])
            if not safe:
                return Response({
                    'success': False, 'data': None, 'message': reason,
                    'upload_flag': 'unsafe_file',
                    'errors': {'file': [reason]}, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)
            ext = os.path.splitext(upload.name)[1].lower()
            saved_name = default_storage.save(
                f'countdowns/day-logs/{day_log.id}/media/{uuid.uuid4().hex}{ext}',
                ContentFile(payload),
            )
            file_url = request.build_absolute_uri(default_storage.url(saved_name))
        elif not file_url:
            return Response({
                'success': False, 'data': None,
                'message': 'A file or file_url is required.',
                'errors': {'file': ['A file or file_url is required.']},
                'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        try:
            duration_ms = int(request.data.get('duration_ms'))
        except (TypeError, ValueError):
            duration_ms = None
        if duration_ms is not None and duration_ms < 0:
            return Response({
                'success': False, 'data': None, 'message': 'Invalid duration_ms.',
                'errors': {'duration_ms': ['duration_ms cannot be negative.']},
                'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        captured_raw = str(request.data.get('captured_at') or '').strip()
        captured_at = parse_datetime(captured_raw) if captured_raw else None

        create_kwargs = {
            'day_log': day_log,
            'user': profile,
            'kind': kind,
            'file_url': file_url,
            'thumbnail_url': str(request.data.get('thumbnail_url') or '').strip()[:1000],
            'caption': str(request.data.get('caption') or '').strip()[:200],
            'duration_ms': duration_ms,
            'client_id': client_id[:120],
        }
        if captured_at is not None:
            create_kwargs['captured_at'] = captured_at
        try:
            media = DayHighlightMedia.objects.create(**create_kwargs)
        except Exception:  # noqa: BLE001 — client_id race: return the winner
            if client_id:
                existing = DayHighlightMedia.objects.filter(
                    user=profile, client_id=client_id,
                ).first()
                if existing is not None:
                    return Response({
                        'success': True, 'data': DayHighlightMediaSerializer(existing).data,
                        'message': 'Media already saved.', 'errors': None, 'pagination': None,
                    }, status=status.HTTP_200_OK)
            raise
        return Response({
            'success': True, 'data': DayHighlightMediaSerializer(media).data,
            'message': 'Media saved.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class DayLogMediaDetailView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request, pk, media_id):
        day_log = get_object_or_404(DayLog, id=pk, user=request.user.profile)
        media = get_object_or_404(DayHighlightMedia, id=media_id, day_log=day_log)
        media.delete()
        return Response({
            'success': True, 'data': None, 'message': 'Media removed.',
            'errors': None, 'pagination': None,
        })
