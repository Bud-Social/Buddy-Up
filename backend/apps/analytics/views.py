import os
import re
import uuid
import json
import logging
from datetime import datetime, time as dt_time
from django.conf import settings

from django.core.files.storage import default_storage
from django.core.files.base import ContentFile
from django.db import IntegrityError
from django.db.models import Q
from django.shortcuts import get_object_or_404
from django.utils import timezone
from django.utils.dateparse import parse_date, parse_datetime

from rest_framework import views, permissions, status
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.response import Response

from .models import (
    ActivityHighlight, ActivityRecord, WorkoutLog, BodyMetric, AnalyticsReport,
    WORKOUT_TYPE_SPECS, all_category_keys, VideoWatermark,
)
from .serializers import (
    ActivityHighlightSerializer, ActivityRecordSerializer, WorkoutLogSerializer,
    BodyMetricSerializer,
)
from . import engine
from . import report as report_service
from .tasks import watermark_video
from common.upload_security import inspect_upload

logger = logging.getLogger(__name__)


class BaseOwnedView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]
    model = None
    serializer_class = None

    def get_object(self, pk):
        return get_object_or_404(self.model, id=pk, user=self.request.user.profile)

    def get(self, request, pk=None):
        if pk:
            obj = self.get_object(pk)
            return Response({
                'success': True, 'data': self.serializer_class(obj).data,
                'message': 'OK', 'errors': None, 'pagination': None,
            })
        qs = self.model.objects.filter(user=request.user.profile)
        activity_type = request.query_params.get('activity_type')
        if activity_type and self.model is ActivityRecord:
            qs = qs.filter(activity_type=activity_type)
        category = request.query_params.get('category')
        if category and self.model is WorkoutLog:
            qs = qs.filter(category=category)
        start = request.query_params.get('start')
        end = request.query_params.get('end')
        if start:
            qs = qs.filter(**{f'{self.date_field}__gte': start})
        if end:
            qs = qs.filter(**{f'{self.date_field}__lte': end})
        serializer = self.serializer_class(qs, many=True)
        return Response({
            'success': True, 'data': serializer.data,
            'message': 'OK', 'errors': None, 'pagination': {'count': len(serializer.data)},
        })

    def delete(self, request, pk):
        obj = self.get_object(pk)
        obj.delete()
        return Response({
            'success': True, 'data': None,
            'message': 'Deleted.', 'errors': None, 'pagination': None,
        })


def _complete_linked_routine(obj):
    """Log a RoutineCheckIn when a saved activity/workout links a routine.

    The link arrives in provenance (``links.routine_id`` / top-level mirror)
    from the timer/GPS finish flow. Idempotency is inherited from the
    caller's created-only gate + source_event_id dedupe on the parent row.
    Best-effort: never fails the activity/workout save that triggered it.
    """
    try:
        from django.db.models import F

        from apps.countdowns.models import (
            Routine, RoutineCheckIn, RoutinePartner,
        )

        provenance = obj.provenance or {}
        links = provenance.get('links') or {}
        routine_id = links.get('routine_id') or provenance.get('routine_id')
        if not routine_id:
            return
        routine = Routine.objects.filter(
            id=routine_id, user=obj.user, is_active=True,
        ).first()
        if routine is None:
            return

        if isinstance(obj, ActivityRecord):
            if routine.unit == 'steps':
                value = obj.steps or None
            elif routine.unit == 'km':
                km = (obj.distance_meters or 0) / 1000
                value = int(round(km)) if km else None
            elif routine.unit == 'min':
                value = int(round((obj.duration_seconds or 0) / 60)) or None
            else:
                value = None
            occurred_at = obj.started_at or timezone.now()
            note = 'Completed from tracked activity'
        else:
            value = obj.duration_minutes if routine.unit == 'min' else None
            occurred_at = obj.performed_at or timezone.now()
            note = 'Completed from workout timer'

        RoutineCheckIn.objects.create(
            routine=routine, value=value, note=note,
            source='app', occurred_at=occurred_at,
        )
        Routine.objects.filter(pk=routine.pk).update(
            streak=F('streak') + 1,
            completed_today=True,
            last_checkin_at=occurred_at,
        )

        from apps.notifications.tasks import create_notification

        actor = obj.user.display_name or obj.user.username
        for partner in RoutinePartner.objects.filter(
            routine=routine, status='accepted',
        ).select_related('partner'):
            create_notification.delay(
                str(partner.partner.user_id), 'accountability_ping',
                f'{routine.display_name} check-in',
                f'{actor} checked in.',
                {'routine_id': str(routine.id), 'event': 'checkin', 'value': value},
                f'routine:{routine.id}:checkin:{timezone.localdate()}:{partner.partner_id}',
            )
    except Exception:  # noqa: BLE001
        logger.warning('could not complete linked routine for %s', getattr(obj, 'id', None), exc_info=True)


class ActivityRecordView(BaseOwnedView):
    model = ActivityRecord
    serializer_class = ActivityRecordSerializer
    date_field = 'started_at'

    #: The signal each activity type raises, so an automatic countdown can
    #: follow it (e.g. a "Walking Days" countdown that advances on a walk).
    ACTIVITY_SIGNALS = {
        'walk': 'activity_walk',
        'run': 'activity_run',
        'hike': 'activity_hike',
        'cycle': 'activity_cycle',
    }

    def post(self, request, pk=None):
        if pk:
            obj = self.get_object(pk)
            action = request.data.get('action')
            if action not in ('pause', 'resume'):
                return Response({'detail': 'action must be pause or resume'}, status=400)
            if action == 'pause' and not obj.is_paused:
                obj.is_paused, obj.paused_at = True, timezone.now()
            elif action == 'resume' and obj.is_paused:
                obj.total_pause_seconds += int((timezone.now() - obj.paused_at).total_seconds())
                obj.is_paused, obj.paused_at = False, None
            obj.save(update_fields=['is_paused', 'paused_at', 'total_pause_seconds', 'updated_at'])
            return Response({'success': True, 'data': ActivityRecordSerializer(obj).data})
        serializer = ActivityRecordSerializer(data=request.data, context={'request': request})
        serializer.is_valid(raise_exception=True)
        if serializer.validated_data.get('source_event_id'):
            obj, created = ActivityRecord.objects.get_or_create(user=request.user.profile, source_event_id=serializer.validated_data['source_event_id'], defaults=serializer.validated_data)
        else:
            obj, created = serializer.save(user=request.user.profile), True
        if created:
            # The activity is what an automatic countdown waits for.
            self._advance_countdowns(obj)
            _complete_linked_routine(obj)
            self._detect_routine(obj)
        return Response({'success': True, 'data': ActivityRecordSerializer(obj).data, 'message': 'Activity recorded.', 'errors': None, 'pagination': None}, status=status.HTTP_201_CREATED if created else status.HTTP_200_OK)

    @staticmethod
    def _detect_routine(activity):
        """Offer a routine when this activity completes a repeated pattern."""
        from apps.countdowns.services import maybe_create_activity_routine

        try:
            maybe_create_activity_routine(activity)
        except Exception:  # noqa: BLE001 — detection must never fail the save
            logger.warning('could not auto-create a routine for %s', activity.id, exc_info=True)

    @staticmethod
    def _advance_countdowns(activity):
        """Move any automatic countdown bound to this activity's signal."""
        from apps.countdowns.services import advance_matching_countdowns

        signal = ActivityRecordView.ACTIVITY_SIGNALS.get(activity.activity_type)
        if not signal:
            return
        try:
            advance_matching_countdowns(activity.user, signal)
        except Exception:  # noqa: BLE001 — a countdown must never fail the activity
            logger.warning('could not advance countdowns for %s', signal, exc_info=True)


class WorkoutLogView(BaseOwnedView):
    model = WorkoutLog
    serializer_class = WorkoutLogSerializer
    date_field = 'performed_at'

    def post(self, request):
        serializer = WorkoutLogSerializer(data=request.data, context={'request': request})
        serializer.is_valid(raise_exception=True)
        event_id = serializer.validated_data.get('source_event_id')
        obj, created = WorkoutLog.objects.get_or_create(
            user=request.user.profile, source_event_id=event_id,
            defaults=serializer.validated_data,
        ) if event_id else (serializer.save(user=request.user.profile), True)
        if created:
            from apps.countdowns.services import (
                advance_matching_countdowns, maybe_create_workout_routine,
            )

            try:
                advance_matching_countdowns(obj.user, 'workout_logged')
            except Exception:  # noqa: BLE001 — a countdown must never fail the workout
                logger.warning('could not advance countdowns for workout_logged', exc_info=True)
            _complete_linked_routine(obj)
            try:
                maybe_create_workout_routine(obj)
            except Exception:  # noqa: BLE001 — detection must never fail the save
                logger.warning('could not auto-create a workout routine', exc_info=True)
        return Response({
            'success': True, 'data': WorkoutLogSerializer(obj).data,
            'message': 'Workout logged.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED if created else status.HTTP_200_OK)


_FULL_DAY_NAMES = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
]
_DAY_NAME_INDEX = {
    **{name.lower(): i for i, name in enumerate(_FULL_DAY_NAMES)},
    **{name[:3].lower(): i for i, name in enumerate(_FULL_DAY_NAMES)},
}
_HIGHLIGHT_EXTENSIONS = {
    'photo': {'.jpg', '.jpeg', '.png', '.webp', '.gif'},
    'voice': {'.mp3', '.wav', '.ogg', '.m4a'},
    'video': {'.mp4', '.mov', '.webm', '.m4v'},
}


def _clamp_limit(request, default):
    raw = request.query_params.get('limit')
    try:
        limit = int(raw) if raw not in (None, '') else default
    except (TypeError, ValueError):
        limit = default
    return max(1, min(100, limit))


def _optional_int_value(data, field):
    """Return ``(value, error)`` for an optional whole-number form field."""
    raw = data.get(field)
    if raw is None or (isinstance(raw, str) and not raw.strip()):
        return None, None
    try:
        return int(raw), None
    except (TypeError, ValueError):
        pass
    try:
        return int(float(raw)), None
    except (TypeError, ValueError):
        return None, f'{field} must be a whole number.'


def _optional_datetime_value(data, field):
    """Return ``(value, error)`` for an optional captured-at form field."""
    raw = data.get(field)
    if raw is None or (isinstance(raw, str) and not raw.strip()):
        return None, None
    if isinstance(raw, datetime):
        parsed = raw
    else:
        parsed = parse_datetime(str(raw).strip())
        if parsed is None:
            parsed_date = parse_date(str(raw).strip())
            if parsed_date is not None:
                parsed = datetime.combine(parsed_date, dt_time.min)
    if parsed is None:
        return None, f'{field} must be an ISO 8601 date-time.'
    if timezone.is_naive(parsed):
        parsed = timezone.make_aware(parsed, timezone.get_current_timezone())
    return parsed, None


def _owned_activity_or_none(request, pk):
    return ActivityRecord.objects.filter(
        id=pk, user=request.user.profile,
    ).select_related('user').first()


def _week_key_candidates(week):
    candidates = []
    for key in (
        str(week), f'week_{week}', f'week{week}',
        str(week - 1), f'week_{week - 1}', f'week{week - 1}',
        week, week - 1,
    ):
        if key not in candidates:
            candidates.append(key)
    return candidates


def _day_key_candidates(weekday):
    full = _FULL_DAY_NAMES[weekday]
    candidates = []
    for key in (
        full, full.lower(), full[:3], full[:3].lower(),
        str(weekday), str(weekday + 1),
        f'day_{weekday}', f'day_{weekday + 1}', f'day{weekday}', f'day{weekday + 1}',
        weekday, weekday + 1,
    ):
        if key not in candidates:
            candidates.append(key)
    return candidates


def _dict_get_first(mapping, keys):
    for key in keys:
        if key in mapping:
            return mapping[key], True
    return None, False


def _extract_dict_day_value(container, week, weekday):
    """Raw ``schedule[week][day]`` value from a dict schedule, or None.

    Week keys may be 1-based (``"1"``/``"week_1"``) or 0-based (the
    mobile client's ``schedule[weekIndex][day]`` with full day names);
    day keys may be full names, abbreviations, 0-based or 1-based
    indexes. Every variant is tried, 1-based first.
    """
    if not isinstance(container, dict):
        return None
    week_data, found = _dict_get_first(container, _week_key_candidates(week))
    if not found:
        day_value, found = _dict_get_first(container, _day_key_candidates(weekday))
        return day_value if found else None
    if isinstance(week_data, dict):
        day_value, found = _dict_get_first(week_data, _day_key_candidates(weekday))
        return day_value if found else None
    if isinstance(week_data, list) and 0 <= weekday < len(week_data):
        return week_data[weekday]
    return None


def _parse_schedule_int(value):
    if isinstance(value, bool):
        return None
    if isinstance(value, int):
        return value
    if value is None:
        return None
    text = str(value).strip().lower()
    for prefix in ('week_', 'day_', 'week', 'day'):
        if text.startswith(prefix):
            text = text[len(prefix):].strip()
            break
    try:
        return int(text)
    except (TypeError, ValueError):
        try:
            return int(float(text))
        except (TypeError, ValueError):
            return None


def _schedule_entry_matches_week(value, week):
    parsed = _parse_schedule_int(value)
    return parsed is not None and parsed in (week, week - 1)


def _schedule_entry_matches_day(value, weekday):
    if isinstance(value, str):
        named = _DAY_NAME_INDEX.get(value.strip().lower())
        if named is not None:
            return named == weekday
    parsed = _parse_schedule_int(value)
    return parsed is not None and parsed in (weekday, weekday + 1)


def _coerce_entry_list(raw):
    if raw is None:
        return []
    if isinstance(raw, list):
        return raw
    if isinstance(raw, dict):
        if any(key in raw for key in (
            'title', 'name', 'activity', 'activity_title',
            'duration_minutes', 'duration_mins', 'activity_key',
        )):
            return [raw]
        entries = []
        for value in raw.values():
            if isinstance(value, list):
                entries.extend(value)
            elif isinstance(value, (dict, str)):
                entries.append(value)
        return entries
    if isinstance(raw, str):
        return [raw] if raw.strip() else []
    return []


def _marketplace_day_entries(schedule, week, weekday):
    """Today's activity entries from either marketplace schedule shape."""
    if isinstance(schedule, dict):
        return _coerce_entry_list(_extract_dict_day_value(schedule, week, weekday))
    if isinstance(schedule, list):
        entries = []
        for entry in schedule:
            if not isinstance(entry, dict):
                continue
            week_value = entry.get('week', entry.get('week_number', week))
            day_value = entry.get('day', entry.get('weekday', weekday))
            if (
                _schedule_entry_matches_week(week_value, week)
                and _schedule_entry_matches_day(day_value, weekday)
            ):
                entries.append(entry)
        return entries
    return []


def _activity_entry_parts(entry):
    """Split a schedule entry into (entry, nested activity) dicts."""
    if isinstance(entry, str):
        return {}, {'title': entry}
    if not isinstance(entry, dict):
        return {}, {}
    activity = entry.get('activity')
    return entry, activity if isinstance(activity, dict) else {}


def _entry_title(entry, activity, fallback=''):
    for source in (entry, activity):
        for key in ('title', 'name', 'activity_title'):
            value = source.get(key)
            if value:
                return str(value)
    return fallback or ''


def _entry_duration_minutes(entry, activity):
    for source in (entry, activity):
        for key in ('duration_minutes', 'duration_mins', 'duration_min', 'duration'):
            if key not in source or source.get(key) in (None, ''):
                continue
            try:
                return int(source[key])
            except (TypeError, ValueError):
                try:
                    return int(float(source[key]))
                except (TypeError, ValueError):
                    continue
    return None


def _entry_starts_at(entry, activity, today):
    for source in (entry, activity):
        for key in ('starts_at', 'scheduled_at', 'start_at', 'datetime'):
            value = source.get(key)
            if not value:
                continue
            if isinstance(value, datetime):
                return value.isoformat()
            parsed = parse_datetime(str(value).strip())
            return parsed.isoformat() if parsed is not None else str(value)
    for source in (entry, activity):
        for key in ('time_of_day', 'start_time'):
            value = source.get(key)
            match = re.fullmatch(r'(\d{1,2}):(\d{2})(?::(\d{2}))?', str(value or '').strip())
            if match:
                hour, minute = int(match.group(1)), int(match.group(2))
                second = int(match.group(3) or 0)
                if hour <= 23 and minute <= 59 and second <= 59:
                    starts = datetime.combine(today, dt_time(hour, minute, second))
                    return timezone.make_aware(
                        starts, timezone.get_current_timezone(),
                    ).isoformat()
                return None
    return None


def _programme_week_for_date(start_date, today, duration_weeks):
    week = (today - start_date).days // 7 + 1
    week = max(1, week)
    if duration_weeks:
        week = min(week, duration_weeks)
    return week


def _owned_workout_or_none(request, pk):
    return WorkoutLog.objects.filter(
        id=pk, user=request.user.profile,
    ).select_related('user').first()


def _create_highlight_response(request, profile, activity=None, workout=None):
    """Shared create path for activity/workout highlights (idempotent by
    client_id so offline queues can safely retry after a lost response)."""
    parent_id = (activity or workout).id
    client_id = str(request.data.get('client_id') or '').strip()
    if client_id:
        existing = ActivityHighlight.objects.filter(
            user=profile, client_id=client_id,
        ).select_related('activity', 'workout').first()
        if existing is not None:
            return Response({
                'success': True, 'data': ActivityHighlightSerializer(existing).data,
                'message': 'Highlight already saved.', 'errors': None, 'pagination': None,
            }, status=status.HTTP_200_OK)

    kind = str(request.data.get('kind') or 'photo').strip().lower()
    if kind not in _HIGHLIGHT_EXTENSIONS:
        return Response({
            'success': False, 'data': None,
            'message': 'kind must be photo, voice or video.',
            'errors': {'kind': ['kind must be photo, voice or video.']},
            'pagination': None,
        }, status=status.HTTP_400_BAD_REQUEST)

    upload = request.FILES.get('file') or request.FILES.get('media')
    file_url = str(request.data.get('file_url') or '').strip()
    if upload:
        safe, reason, payload = inspect_upload(upload, _HIGHLIGHT_EXTENSIONS[kind])
        if not safe:
            return Response({
                'success': False, 'data': None,
                'message': reason, 'upload_flag': 'unsafe_file',
                'errors': {'file': [reason]}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        ext = os.path.splitext(upload.name)[1].lower()
        saved_name = default_storage.save(
            f'analytics/highlights/{parent_id}/{uuid.uuid4()}{ext}',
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

    errors = {}
    duration_ms, err = _optional_int_value(request.data, 'duration_ms')
    if err:
        errors['duration_ms'] = [err]
    elapsed_seconds, err = _optional_int_value(request.data, 'elapsed_seconds')
    if err:
        errors['elapsed_seconds'] = [err]
    set_number, err = _optional_int_value(request.data, 'set_number')
    if err:
        errors['set_number'] = [err]
    captured_at, err = _optional_datetime_value(request.data, 'captured_at')
    if err:
        errors['captured_at'] = [err]
    for field, value in (
        ('duration_ms', duration_ms), ('elapsed_seconds', elapsed_seconds),
    ):
        if value is not None and value < 0:
            errors[field] = [f'{field} cannot be negative.']
    if errors:
        return Response({
            'success': False, 'data': None,
            'message': 'Invalid highlight fields.', 'errors': errors, 'pagination': None,
        }, status=status.HTTP_400_BAD_REQUEST)

    create_kwargs = {
        'activity': activity,
        'workout': workout,
        'user': profile,
        'kind': kind,
        'file_url': file_url,
        'thumbnail_url': str(request.data.get('thumbnail_url') or '').strip()[:1000],
        'caption': str(request.data.get('caption') or '').strip()[:200],
        'duration_ms': duration_ms,
        'elapsed_seconds': elapsed_seconds,
        'exercise': str(request.data.get('exercise') or '').strip()[:120],
        'set_number': set_number,
        'client_id': client_id[:120],
    }
    if captured_at is not None:
        create_kwargs['captured_at'] = captured_at
    try:
        highlight = ActivityHighlight.objects.create(**create_kwargs)
    except IntegrityError:
        if client_id:
            existing = ActivityHighlight.objects.filter(
                user=profile, client_id=client_id,
            ).select_related('activity', 'workout').first()
            if existing is not None:
                return Response({
                    'success': True, 'data': ActivityHighlightSerializer(existing).data,
                    'message': 'Highlight already saved.', 'errors': None, 'pagination': None,
                }, status=status.HTTP_200_OK)
        raise
    return Response({
        'success': True, 'data': ActivityHighlightSerializer(highlight).data,
        'message': 'Highlight saved.', 'errors': None, 'pagination': None,
    }, status=status.HTTP_201_CREATED)


def _highlight_not_found(message='Activity not found.'):
    return Response({
        'success': False, 'data': None,
        'message': message, 'errors': None, 'pagination': None,
    }, status=status.HTTP_404_NOT_FOUND)


class ActivityHighlightListView(views.APIView):
    """List/create highlights on one owned activity."""

    permission_classes = [permissions.IsAuthenticated]
    parser_classes = (MultiPartParser, FormParser, JSONParser)

    def get(self, request, pk):
        activity = _owned_activity_or_none(request, pk)
        if activity is None:
            return _highlight_not_found()
        qs = activity.highlights.select_related('activity', 'workout', 'user')
        kind = request.query_params.get('kind')
        if kind in _HIGHLIGHT_EXTENSIONS:
            qs = qs.filter(kind=kind)
        limit = _clamp_limit(request, default=100)
        data = ActivityHighlightSerializer(qs[:limit], many=True).data
        return Response({
            'success': True, 'data': data,
            'message': 'OK', 'errors': None, 'pagination': {'count': len(data)},
        })

    def post(self, request, pk):
        activity = _owned_activity_or_none(request, pk)
        if activity is None:
            return _highlight_not_found()
        return _create_highlight_response(
            request, request.user.profile, activity=activity,
        )


class WorkoutHighlightListView(views.APIView):
    """List/create highlights on one owned timer workout."""

    permission_classes = [permissions.IsAuthenticated]
    parser_classes = (MultiPartParser, FormParser, JSONParser)

    def get(self, request, pk):
        workout = _owned_workout_or_none(request, pk)
        if workout is None:
            return _highlight_not_found('Workout not found.')
        qs = workout.highlights.select_related('activity', 'workout', 'user')
        kind = request.query_params.get('kind')
        if kind in _HIGHLIGHT_EXTENSIONS:
            qs = qs.filter(kind=kind)
        limit = _clamp_limit(request, default=100)
        data = ActivityHighlightSerializer(qs[:limit], many=True).data
        return Response({
            'success': True, 'data': data,
            'message': 'OK', 'errors': None, 'pagination': {'count': len(data)},
        })

    def post(self, request, pk):
        workout = _owned_workout_or_none(request, pk)
        if workout is None:
            return _highlight_not_found('Workout not found.')
        return _create_highlight_response(
            request, request.user.profile, workout=workout,
        )


class ActivityHighlightDetailView(views.APIView):
    """Delete one highlight from an owned activity."""
    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request, pk, highlight_id):
        activity = _owned_activity_or_none(request, pk)
        if activity is None:
            return Response({
                'success': False, 'data': None,
                'message': 'Activity not found.', 'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)
        highlight = activity.highlights.filter(id=highlight_id).first()
        if highlight is None:
            return Response({
                'success': False, 'data': None,
                'message': 'Highlight not found.', 'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)
        highlight.delete()
        return Response({
            'success': True, 'data': None,
            'message': 'Highlight removed.', 'errors': None, 'pagination': None,
        })


class WorkoutHighlightDetailView(views.APIView):
    """Delete one highlight from an owned workout."""

    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request, pk, highlight_id):
        workout = _owned_workout_or_none(request, pk)
        if workout is None:
            return _highlight_not_found('Workout not found.')
        highlight = workout.highlights.filter(id=highlight_id).first()
        if highlight is None:
            return _highlight_not_found('Highlight not found.')
        highlight.delete()
        return Response({
            'success': True, 'data': None,
            'message': 'Highlight removed.', 'errors': None, 'pagination': None,
        })


class RecentActivityHighlightsView(views.APIView):
    """The caller's most recent highlights across all activities."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        qs = ActivityHighlight.objects.filter(
            user=request.user.profile,
        ).select_related('activity', 'workout')
        activity_id = (
            request.query_params.get('activity_id') or request.query_params.get('activity')
        )
        if activity_id:
            qs = qs.filter(activity_id=activity_id)
        kind = request.query_params.get('kind')
        if kind in _HIGHLIGHT_EXTENSIONS:
            qs = qs.filter(kind=kind)
        limit = _clamp_limit(request, default=20)
        data = ActivityHighlightSerializer(qs[:limit], many=True).data
        return Response({
            'success': True, 'data': data,
            'message': 'OK', 'errors': None, 'pagination': {'count': len(data)},
        })


class TodayDashboardView(views.APIView):
    """Everything due today, in one payload: routines, countdowns,
    programme activities, the next booking, today's meal plan and any
    pending accountability pings. Each section fails soft to its empty
    value so one broken source never blanks the whole screen."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        profile = request.user.profile
        today = timezone.localdate()
        pending_pings = self._pending_pings(profile)
        data = {
            'date': today.isoformat(),
            'routines_due': self._routines_due(request, profile, today),
            'countdowns_ready': self._countdowns_ready(request, profile),
            'programme_today': (
                self._marketplace_programme_today(profile, today)
                + self._sessions_programme_today(profile, today)
            ),
            'next_booking': self._next_booking(profile),
            'meal_plan_today': self._meal_plan_today(profile, today),
            'pending_pings': pending_pings,
            'pending_pings_count': len(pending_pings),
        }
        return Response({
            'success': True, 'data': data,
            'message': 'Today.', 'errors': None, 'pagination': None,
        })

    @staticmethod
    def _routines_due(request, profile, today):
        from apps.countdowns.models import Routine
        from apps.countdowns.serializers import RoutineSerializer

        weekday = today.weekday()
        qs = Routine.objects.filter(is_active=True).filter(
            Q(user=profile)
            | Q(partners__partner=profile, partners__status='accepted'),
        ).distinct()
        due = []
        for routine in qs:
            if routine.completed_today:
                continue
            days = []
            for day in routine.days or []:
                try:
                    days.append(int(day))
                except (TypeError, ValueError):
                    continue
            # An empty days list means "every day" (see countdowns.tasks).
            if days and weekday not in days:
                continue
            due.append(routine)
        return RoutineSerializer(
            due, many=True, context={'request': request},
        ).data

    @staticmethod
    def _countdowns_ready(request, profile):
        from apps.countdowns.models import UserCountdown
        from apps.countdowns.serializers import UserCountdownSerializer

        now = timezone.now()
        qs = UserCountdown.objects.filter(
            user=profile, countdown_type='manual', is_active=True,
            completed_at__isnull=True,
        )
        ready = [
            countdown for countdown in qs
            if countdown.checkin_ready_at(now=now)[0]
        ]
        return UserCountdownSerializer(
            ready, many=True, context={'request': request},
        ).data

    @staticmethod
    def _next_booking(profile):
        try:
            from apps.sessions.models import BookingSession

            booking = BookingSession.objects.filter(
                client=profile, scheduled_at__gte=timezone.now(),
            ).exclude(
                status__in=('cancelled_by_client', 'cancelled_by_trainer'),
            ).select_related('trainer').order_by('scheduled_at', 'created_at').first()
        except Exception:  # noqa: BLE001 — today must not blank on one section
            logger.warning('today: next_booking unavailable', exc_info=True)
            return None
        if booking is None:
            return None
        trainer = getattr(booking, 'trainer', None)
        return {
            'id': str(booking.id),
            'session_type': booking.session_type,
            'status': booking.status,
            'scheduled_at': (
                booking.scheduled_at.isoformat() if booking.scheduled_at else None
            ),
            'duration_minutes': booking.duration_minutes,
            'trainer': {
                'username': getattr(trainer, 'username', None),
                'display_name': getattr(trainer, 'display_name', None),
            } if trainer is not None else None,
        }

    @staticmethod
    def _marketplace_programme_today(profile, today):
        rows = []
        try:
            from apps.marketplace.models import TrainingProgrammePurchase
        except Exception:  # noqa: BLE001
            logger.warning('today: marketplace unavailable', exc_info=True)
            return rows
        weekday = today.weekday()
        purchases = TrainingProgrammePurchase.objects.filter(
            buyer=profile,
        ).select_related('programme').order_by('created_at')
        for purchase in purchases:
            try:
                programme = getattr(purchase, 'programme', None)
                if programme is None:
                    continue
                duration_weeks = int(getattr(programme, 'duration_weeks', 0) or 0)
                start_date = (
                    timezone.localtime(purchase.created_at).date()
                    if getattr(purchase, 'created_at', None) else today
                )
                week = _programme_week_for_date(start_date, today, duration_weeks)
                entries = _marketplace_day_entries(
                    getattr(programme, 'schedule', None), week, weekday,
                )
                for idx, entry in enumerate(entries):
                    entry_dict, activity_dict = _activity_entry_parts(entry)
                    rows.append({
                        'source_kind': 'marketplace',
                        'programme_id': str(programme.id),
                        'purchase_id': str(purchase.id),
                        'title': getattr(programme, 'title', '') or '',
                        'activity_title': _entry_title(
                            entry_dict, activity_dict, getattr(programme, 'title', ''),
                        ),
                        'activity': entry if isinstance(entry, (dict, str)) else {},
                        'week': week,
                        'day': _FULL_DAY_NAMES[weekday],
                        'weekday': weekday,
                        'activity_key': str(
                            entry_dict.get('activity_key')
                            or activity_dict.get('activity_key')
                            or f'w{week}_d{weekday + 1}_{idx}'
                        ),
                        'duration_minutes': _entry_duration_minutes(entry_dict, activity_dict),
                        'starts_at': _entry_starts_at(entry_dict, activity_dict, today),
                    })
            except Exception:  # noqa: BLE001 — one purchase must not blank today
                logger.warning('today: marketplace programme skipped', exc_info=True)
        return rows

    @staticmethod
    def _sessions_programme_today(profile, today):
        rows = []
        try:
            from apps.sessions.models import ProgrammeEnrollment
        except Exception:  # noqa: BLE001
            logger.warning('today: sessions unavailable', exc_info=True)
            return rows
        weekday = today.weekday()
        enrollments = ProgrammeEnrollment.objects.filter(
            client=profile,
        ).select_related('programme').order_by('created_at')
        for enrollment in enrollments:
            try:
                programme = getattr(enrollment, 'programme', None)
                if programme is None:
                    continue
                completed_weeks = set()
                for week_number in enrollment.completed_weeks or []:
                    try:
                        completed_weeks.add(int(week_number))
                    except (TypeError, ValueError):
                        continue
                week_obj = None
                for candidate in programme.weeks.all().order_by('week_number'):
                    if candidate.week_number not in completed_weeks:
                        week_obj = candidate
                        break
                if week_obj is None:
                    continue
                entries = _coerce_entry_list(getattr(week_obj, 'exercises', None))
                for idx, entry in enumerate(entries):
                    entry_dict, activity_dict = _activity_entry_parts(entry)
                    rows.append({
                        'source_kind': 'sessions',
                        'programme_id': str(programme.id),
                        'enrollment_id': str(enrollment.id),
                        'programme_week_id': str(week_obj.id),
                        'title': getattr(programme, 'title', '') or '',
                        'activity_title': _entry_title(
                            entry_dict, activity_dict, getattr(programme, 'title', ''),
                        ),
                        'activity': entry if isinstance(entry, (dict, str)) else {},
                        'week': int(week_obj.week_number),
                        'day': _FULL_DAY_NAMES[weekday],
                        'weekday': weekday,
                        'activity_key': str(
                            entry_dict.get('activity_key')
                            or activity_dict.get('activity_key')
                            or f'w{week_obj.week_number}_exercise_{idx}'
                        ),
                        'duration_minutes': _entry_duration_minutes(entry_dict, activity_dict),
                        'starts_at': _entry_starts_at(entry_dict, activity_dict, today),
                    })
            except Exception:  # noqa: BLE001 — one enrollment must not blank today
                logger.warning('today: sessions programme skipped', exc_info=True)
        return rows

    @staticmethod
    def _meal_plan_today(profile, today):
        try:
            from apps.marketplace.models import MealPlanPurchase

            purchase = MealPlanPurchase.objects.filter(
                buyer=profile,
            ).select_related('meal_plan').order_by('created_at').first()
        except Exception:  # noqa: BLE001
            logger.warning('today: meal plan unavailable', exc_info=True)
            return None
        if purchase is None:
            return None
        meal_plan = getattr(purchase, 'meal_plan', None)
        if meal_plan is None:
            return None
        duration_weeks = int(getattr(meal_plan, 'duration_weeks', 0) or 0)
        start_date = (
            timezone.localtime(purchase.created_at).date()
            if getattr(purchase, 'created_at', None) else today
        )
        week = _programme_week_for_date(start_date, today, duration_weeks)
        weekday = today.weekday()
        slots = _extract_dict_day_value(
            getattr(meal_plan, 'full_plan', None), week, weekday,
        )
        if slots in (None, '', [], {}):
            slots = getattr(meal_plan, 'preview_day', None) or {}
        return {
            'purchase_id': str(purchase.id),
            'meal_plan_id': str(meal_plan.id),
            'title': getattr(meal_plan, 'title', '') or '',
            'week': week,
            'day': _FULL_DAY_NAMES[weekday],
            'weekday': weekday,
            'slots': slots,
        }

    @staticmethod
    def _pending_pings(profile):
        try:
            from apps.profiles.models import AccountabilityPing

            pings = AccountabilityPing.objects.filter(
                to_user=profile, responded=False,
            ).select_related('from_user').order_by('-created_at')[:5]
            rows = []
            for ping in pings:
                from_user = getattr(ping, 'from_user', None)
                target_id = getattr(ping, 'target_id', None)
                rows.append({
                    'id': str(ping.id),
                    'from_username': getattr(from_user, 'username', None),
                    'message': getattr(ping, 'message', '') or '',
                    # getattr-guarded: older AccountabilityPing rows/schema
                    # may not carry target columns at all.
                    'target_type': getattr(ping, 'target_type', None) or None,
                    'target_id': str(target_id) if target_id else None,
                    'created_at': (
                        ping.created_at.isoformat() if ping.created_at else None
                    ),
                })
            return rows
        except Exception:  # noqa: BLE001 — pings are best-effort on today
            logger.warning('today: pending pings unavailable', exc_info=True)
            return []


class WorkoutTypeTaxonomyView(views.APIView):
    """Read-only workout taxonomy.

    Public on purpose: the web and mobile onboarding/logging forms need the
    type list before they have a session, so this is how they stop
    hardcoding (and drifting from) the backend taxonomy.
    """

    permission_classes = [permissions.AllowAny]
    throttle_scope = 'analytics'

    def get(self, request):
        return Response({
            'success': True,
            'data': {
                'workout_types': WORKOUT_TYPE_SPECS,
                'categories': all_category_keys(),
            },
            'message': 'Workout taxonomy.', 'errors': None, 'pagination': None,
        })


class BodyMetricView(BaseOwnedView):
    model = BodyMetric
    serializer_class = BodyMetricSerializer
    date_field = 'measured_at'
    parser_classes = (MultiPartParser, FormParser)

    def post(self, request):
        data = request.data.copy()
        photo = request.FILES.get('photo')
        if photo:
            safe, reason, payload = inspect_upload(photo, {'.jpg', '.jpeg', '.png', '.webp', '.gif'})
            if not safe:
                return Response({'success': False, 'data': None, 'message': reason,
                                 'errors': {'photo': [reason]}, 'upload_flag': 'unsafe_file', 'pagination': None}, status=400)
            ext = os.path.splitext(photo.name)[1].lower() or '.jpg'
            filename = f'body_snaps/{uuid.uuid4().hex}{ext}'
            saved = default_storage.save(filename, ContentFile(payload))
            data['photo_url'] = request.build_absolute_uri(default_storage.url(saved))

        scale_photo = request.FILES.get('scale_photo')
        if scale_photo:
            safe, reason, payload = inspect_upload(scale_photo, {'.jpg', '.jpeg', '.png', '.webp', '.gif'})
            if not safe:
                return Response({'success': False, 'data': None, 'message': reason,
                                 'errors': {'scale_photo': [reason]}, 'upload_flag': 'unsafe_file', 'pagination': None}, status=400)
            ext = os.path.splitext(scale_photo.name)[1].lower() or '.jpg'
            filename = f'body_snaps/{uuid.uuid4().hex}{ext}'
            saved = default_storage.save(filename, ContentFile(payload))
            data['scale_photo_url'] = request.build_absolute_uri(default_storage.url(saved))
            # Auto-read the weight from the scale display when not provided manually.
            if not data.get('weight_kg'):
                scale_photo.seek(0)
                reading = engine.read_weight_from_photo(request, scale_photo)
                if reading and reading.get('weight_kg'):
                    data['weight_kg'] = reading['weight_kg']

        serializer = BodyMetricSerializer(data=data)
        serializer.is_valid(raise_exception=True)
        obj = serializer.save(user=request.user.profile)
        return Response({
            'success': True, 'data': BodyMetricSerializer(obj).data,
            'message': 'Body metric recorded.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class BodyReadWeightView(views.APIView):
    """Proxies a scale-display photo to the AI service and returns the weight."""

    permission_classes = [permissions.IsAuthenticated]
    parser_classes = (MultiPartParser, FormParser)

    def post(self, request):
        scale_photo = request.FILES.get('scale_photo') or request.FILES.get('photo')
        if not scale_photo:
            return Response({
                'success': False, 'data': None,
                'message': 'No scale photo provided.',
                'errors': 'scale_photo field is required.', 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        safe, reason, _payload = inspect_upload(
            scale_photo, {'.jpg', '.jpeg', '.png', '.webp', '.gif'},
        )
        if not safe:
            return Response({'success': False, 'data': None, 'message': reason,
                             'errors': {'scale_photo': [reason]}, 'upload_flag': 'unsafe_file', 'pagination': None}, status=400)

        reading = engine.read_weight_from_photo(request, scale_photo)
        if reading is None:
            return Response({
                'success': False, 'data': None,
                'message': 'Weight reading service unavailable.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_503_SERVICE_UNAVAILABLE)

        return Response({
            'success': True, 'data': reading,
            'message': 'Weight reading complete.', 'errors': None, 'pagination': None,
        })


class AnalyticsSummaryView(views.APIView):
    """Comprehensive analytics across all categories for one period."""

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        period = request.query_params.get('period', 'all')
        if period not in engine.PERIOD_DAYS:
            period = 'all'
        summary = engine.build_summary(request.user.profile, period)
        return Response({
            'success': True, 'data': summary,
            'message': 'Analytics summary generated.', 'errors': None, 'pagination': None,
        })


#: Wrapped window metrics helper, re-exported from the engine for tests/callers.
_window_metrics = engine._window_metrics


class AnalyticsWrappedView(views.APIView):
    """Current vs previous window ("wrapped") for one period.

    ``period`` is one of week|month|quarter|half|year (default ``month``);
    anything else — including ``all`` — is a 400 in the standard envelope.
    """

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        period = request.query_params.get('period') or 'month'
        if period not in engine.WRAPPED_PERIODS:
            return Response({
                'success': False, 'data': None,
                'message': 'Invalid period for wrapped analytics.',
                'errors': {
                    'period': [
                        'period must be one of: week, month, quarter, half, year.',
                    ],
                },
                'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        data = engine.build_wrapped(request.user.profile, period)
        return Response({
            'success': True, 'data': data,
            'message': 'Wrapped analytics generated.', 'errors': None, 'pagination': None,
        })


class IngestEventsView(views.APIView):
    """Behavioral-event ingestion (batch).

    Authenticated or anonymous (anonymous_id required when anonymous).
    Events lacking consent.analytics=true are skipped, never stored.
    """

    permission_classes = [permissions.AllowAny]
    throttle_scope = 'analytics'

    def post(self, request):
        from .event_ingest import build_event_rows, record_events
        from .models import AnalyticsEvent

        events = request.data.get('events') if isinstance(request.data, dict) else None
        if not isinstance(events, list) or not events:
            return Response({
                'success': False, 'data': None,
                'message': "Body must include a non-empty 'events' list (max 50).",
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if len(events) > 50:
            return Response({
                'success': False, 'data': None,
                'message': 'Too many events per batch (max 50).',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        actor = request.user.profile if request.user.is_authenticated else None
        # Client queues stamp identity per event; accept the first event's
        # identity as the batch default when top-level fields are absent.
        first = events[0] if isinstance(events[0] if events else None, dict) else {}
        request_anonymous_id = str(
            request.data.get('anonymous_id') or first.get('anonymous_id') or '',
        ).strip()
        if actor is None and not request_anonymous_id:
            return Response({
                'success': False, 'data': None,
                'message': 'Anonymous events require an anonymous_id.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        # Client-level identity/session fields apply to every event in the batch.
        defaults = {
            'anonymous_id': request_anonymous_id,
            'session_id': str(request.data.get('session_id') or first.get('session_id') or ''),
            'platform': str(request.data.get('platform') or first.get('platform') or ''),
        }
        stamped = [
            {**defaults, **event} if isinstance(event, dict) else event
            for event in events
        ]

        rows, skipped = build_event_rows(stamped, actor_profile=actor)
        if rows:
            if len(rows) >= 10:
                record_events.delay(events, actor.user_id if actor else None)
                accepted = len(rows)
            else:
                AnalyticsEvent.objects.bulk_create(rows)
                accepted = len(rows)
        else:
            accepted = 0

        return Response({
            'success': True,
            'data': {'accepted': accepted, 'skipped': skipped},
            'message': 'Events accepted.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_202_ACCEPTED)


class AnalyticsReportView(views.APIView):
    """Generate the comprehensive report (JSON + watermarked PNG)."""

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        period = request.query_params.get('period', 'all')
        if period not in engine.PERIOD_DAYS:
            period = 'all'
        profile = request.user.profile
        summary, image_url = report_service.generate_report_file(profile, period)

        report = AnalyticsReport.objects.create(
            user=profile, period=period, data=summary, image_url=image_url,
        )
        return Response({
            'success': True, 'data': {'id': str(report.id), 'period': period, 'data': summary, 'image_url': image_url},
            'message': 'Report generated.', 'errors': None, 'pagination': None,
        })


class AnalyticsReportDownloadView(views.APIView):
    """Return the watermarked report PNG as a direct download."""

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        report_id = request.query_params.get('id')
        if report_id:
            report = get_object_or_404(AnalyticsReport, id=report_id, user=request.user.profile)
            summary, image_url = report.data, report.image_url
        else:
            period = request.query_params.get('period', 'all')
            if period not in engine.PERIOD_DAYS:
                period = 'all'
            summary, image_url = report_service.generate_report_file(request.user.profile, period)

        return Response({
            'success': True, 'data': {'image_url': image_url},
            'message': 'Report ready.', 'errors': None, 'pagination': None,
        })


def _downsample_route(route, limit=500):
    """Keep a route small enough to live in a post's JSON blob.

    A long session can record thousands of GPS points; the feed card and the
    share card only need the shape of the path. Sampling keeps the start and
    end exactly and preserves the corners in between.
    """
    if not isinstance(route, list):
        return []
    points = [
        list(point) for point in route
        if isinstance(point, (list, tuple)) and len(point) >= 2
    ]
    if len(points) <= limit:
        return points
    step = len(points) / limit
    sampled = [points[int(i * step)] for i in range(limit)]
    sampled[-1] = points[-1]
    return sampled


def _activity_metrics(obj, source='activity_share'):
    """The real numbers and route for an activity, ready for a feed post."""
    return {
        'source': source,
        'source_kind': 'activity',
        'activity_type': obj.activity_type,
        'distance_km': round((obj.distance_meters or 0) / 1000, 2),
        'distance_meters': obj.distance_meters or 0,
        'duration_seconds': obj.duration_seconds or 0,
        'duration_minutes': round((obj.duration_seconds or 0) / 60),
        'calories': obj.calories_burned,
        'steps': obj.steps,
        'avg_pace': obj.avg_pace,
        'avg_speed_kmh': obj.avg_speed_kmh,
        'elevation_gain_m': obj.elevation_gain_m,
        'started_at': obj.started_at.isoformat() if obj.started_at else None,
        'route': _downsample_route(obj.route),
    }


class ActivityShareView(views.APIView):
    """Share one walk/run/hike/cycle or workout log as a feed post."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, kind, obj_id):
        from apps.feed.models import Post

        profile = request.user.profile
        if kind == 'activity':
            from .models import ActivityRecord
            obj = ActivityRecord.objects.filter(id=obj_id, user=profile).first()
            if obj is None:
                return Response({'success': False, 'data': None,
                                 'message': 'Activity not found.', 'errors': None, 'pagination': None},
                                status=status.HTTP_404_NOT_FOUND)
            km = round((obj.distance_meters or 0) / 1000, 2)
            mins = round((obj.duration_seconds or 0) / 60)
            body = request.data.get('body', '').strip() or (
                f'🏃 Just finished a {obj.get_activity_type_display().lower()} — '
                f'{km} km in {mins} min.'
            )
            post = Post.objects.create(
                author=profile, post_type='workout_log',
                body=body,
                workout_log_data=_activity_metrics(obj),
                source_activity=obj, source_kind='activity',
            )
        elif kind == 'workout':
            from .models import WorkoutLog
            obj = WorkoutLog.objects.filter(id=obj_id, user=profile).first()
            if obj is None:
                return Response({'success': False, 'data': None,
                                 'message': 'Workout not found.', 'errors': None, 'pagination': None},
                                status=status.HTTP_404_NOT_FOUND)
            body = request.data.get('body', '').strip() or (
                f'💪 Logged {obj.exercise} — {obj.sets or 0}×{obj.reps or 0}'
                + (f' @ {obj.weight_kg}kg' if obj.weight_kg else '')
            )
            post = Post.objects.create(
                author=profile, post_type='workout_log',
                body=body,
                workout_log_data={
                    'exercise': obj.exercise,
                    'sets': obj.sets,
                    'reps': obj.reps,
                    'weight_kg': obj.weight_kg,
                    'calories': getattr(obj, 'calories_burned', None),
                    'source': 'workout_share',
                },
                source_workout=obj, source_kind='workout',
            )
        else:
            return Response({'success': False, 'data': None,
                             'message': 'kind must be activity or workout.',
                             'errors': None, 'pagination': None},
                            status=status.HTTP_400_BAD_REQUEST)
        visibility = request.data.get('visibility', 'public')
        if visibility in ('public', 'followers', 'buddies', 'gym_members', 'private'):
            post.visibility = visibility
            post.save(update_fields=['visibility'])
        return Response({'success': True, 'data': {'post_id': str(post.id)},
                         'message': 'Shared to feed.', 'errors': None, 'pagination': None},
                        status=status.HTTP_201_CREATED)


class AnalyticsReportShareView(views.APIView):
    """Share the comprehensive report as a `progress` feed post."""

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        from apps.feed.models import Post

        period = request.data.get('period', 'all')
        if period not in engine.PERIOD_DAYS:
            period = 'all'
        profile = request.user.profile

        summary, image_url = report_service.generate_report_file(profile, period)

        body = request.data.get('body', '').strip()
        if not body:
            body = (
                f"📊 My {period} BuddyUp Fit progress report — "
                f"{summary['workouts']['count']} workouts, "
                f"{summary['activity']['total_distance_km']}km walked/run."
            )

        requested_visibility = request.data.get('visibility', 'public')
        if requested_visibility not in ('public', 'followers', 'buddies', 'gym_members', 'private'):
            requested_visibility = 'public'

        post = Post.objects.create(
            author=profile,
            post_type='photo',
            body=body,
            media_urls=[image_url] if image_url else [],
            visibility=requested_visibility,
        )

        report, _ = AnalyticsReport.objects.update_or_create(
            user=profile, period=period,
            defaults={'data': summary, 'image_url': image_url, 'feed_post': post},
        )

        return Response({
            'success': True,
            'data': {'report_id': str(report.id), 'post_id': str(post.id), 'image_url': image_url},
            'message': 'Report shared to your feed.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class PrepareShareView(views.APIView):
    """Prepare a share draft from an activity or workout log.

    Creates a feed ``Draft`` pre-filled with the activity/workout data so the
    user can edit caption, attach media, and choose visibility before
    publishing. Nothing is posted to the feed yet.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        profile = request.user.profile
        kind = request.data.get('kind')
        obj_id = request.data.get('obj_id')

        if kind not in ('activity', 'workout', 'countdown', 'live', 'routine') or not obj_id:
            return Response({'success': False, 'data': None,
                             'message': 'kind (activity|workout|countdown|live|routine) and obj_id are required.',
                             'errors': None, 'pagination': None},
                            status=status.HTTP_400_BAD_REQUEST)

        if kind == 'live':
            draft, obj = self._prepare_live(request, profile, obj_id)
        elif kind == 'countdown':
            draft, obj = self._prepare_countdown(request, profile, obj_id)
        elif kind == 'routine':
            draft, obj = self._prepare_routine(request, profile, obj_id)
        else:
            draft, obj = self._prepare_activity_or_workout(profile, kind, obj_id)
            # A caption the share sheet wrote wins over the generated one.
            body = (request.data.get('body') or '').strip()
            if body:
                draft.body = body

        # A location travels with the source when it has one. An activity
        # keeps a route rather than a single point, so there is nothing to
        # copy here — reading a field it does not have used to raise.
        lat = getattr(obj, 'location_lat', None)
        lng = getattr(obj, 'location_lng', None)
        if lat and lng:
            draft.location_lat = lat
            draft.location_lng = lng
            draft.location_label = getattr(obj, 'notes', '') or ''

        draft.save()
        return Response({
            'success': True,
            'data': {
                'draft_id': str(draft.id),
                'body': draft.body,
                'visibility': draft.visibility,
                'source_kind': draft.source_kind,
                'post_type': draft.post_type,
                'tags': draft.tags,
            },
            'message': 'Share draft prepared. Edit and publish when ready.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)

    def _prepare_activity_or_workout(self, profile, kind, obj_id):
        from apps.feed.models import Draft
        from .models import ActivityRecord, WorkoutLog

        draft = Draft(
            author=profile,
            post_type='workout_log',
            visibility='public',
            source_kind=kind,
        )
        if kind == 'activity':
            obj = get_object_or_404(ActivityRecord, id=obj_id, user=profile)
            draft.source_activity = obj
            km = round((obj.distance_meters or 0) / 1000, 2)
            mins = round((obj.duration_seconds or 0) / 60)
            draft.body = (
                f'🏃 Just finished a {obj.get_activity_type_display().lower()} — '
                f'{km} km in {mins} min.'
            )
            draft.tags = ['activity', obj.activity_type]
        else:
            obj = get_object_or_404(WorkoutLog, id=obj_id, user=profile)
            draft.source_workout = obj
            draft.body = (
                f'💪 Logged {obj.exercise} — {obj.sets or 0}×{obj.reps or 0}'
                + (f' @ {obj.weight_kg}kg' if obj.weight_kg else '')
            )
            draft.tags = ['workout', obj.workout_type]
        return draft, obj

    def _prepare_live(self, request, profile, obj_id):
        """A live replay shares as a video post, carrying the room's numbers."""
        from apps.feed.models import Draft
        from apps.lives.models import BuddyLive
        from apps.lives.access import is_host_or_cohost

        obj = get_object_or_404(BuddyLive, id=obj_id)
        if not is_host_or_cohost(obj, profile):
            from rest_framework.exceptions import PermissionDenied
            raise PermissionDenied('Only the host or a co-host can share this live.')

        duration_minutes = 0
        if obj.started_at and obj.ended_at:
            duration_minutes = max(1, round((obj.ended_at - obj.started_at).total_seconds() / 60))

        draft = Draft(
            author=profile,
            post_type='long_video',
            visibility=request.data.get('visibility', 'public'),
            source_kind='live',
            source_live=obj,
        )
        if obj.replay_url:
            draft.media_urls = [obj.replay_url]
        body = (request.data.get('body') or '').strip()
        draft.body = body or (
            f'🎥 Replay: {obj.title}'
            + (f' — {duration_minutes} min' if duration_minutes else '')
            + (f' · peak {obj.viewer_peak} viewers.' if obj.viewer_peak else '.')
        )
        draft.tags = ['live', obj.live_type]
        return draft, obj

    def _prepare_countdown(self, request, profile, obj_id):
        """A countdown shares as its own post type, carrying its streak."""
        from apps.countdowns.models import UserCountdown
        from apps.feed.models import Draft

        obj = get_object_or_404(UserCountdown, id=obj_id, user=profile)
        draft = Draft(
            author=profile,
            post_type='countdown',
            visibility=request.data.get('visibility', 'public'),
            source_kind='countdown',
        )
        draft.source_countdown = obj
        count = obj.current_count
        # The unit is stored plural ('days'); singularise it for a count of 1.
        unit = obj.unit[:-1] if count == 1 and obj.unit.endswith('s') else obj.unit
        body = (request.data.get('body') or '').strip()
        draft.body = body or (
            f'⏳ {obj.display_reason} — {count} {unit}'
            + (f' of {obj.target_count}' if obj.target_count else '')
            + '.'
        )
        draft.tags = ['countdown', obj.countdown_type]
        return draft, obj

    def _prepare_routine(self, request, profile, obj_id):
        """A routine shares as a workout_log post, carrying its streak."""
        from apps.countdowns.models import Routine
        from apps.feed.models import Draft

        obj = get_object_or_404(Routine, id=obj_id, user=profile)
        visibility = request.data.get('visibility', 'public')
        if visibility not in ('public', 'followers', 'buddies', 'gym_members', 'private'):
            visibility = 'public'
        draft = Draft(
            author=profile,
            post_type='workout_log',
            visibility=visibility,
            source_kind='routine',
        )
        draft.source_routine = obj
        body = (request.data.get('body') or '').strip()
        draft.body = body or (
            f'{obj.display_name} — {obj.streak} day streak '
            f'({obj.target} {obj.unit}).'
        )
        draft.tags = ['routine', obj.type]
        return draft, obj


class PublishDraftView(views.APIView):
    """Publish a prepared share draft as a feed Post.

    The user has already edited the draft (caption, media, visibility).
    This converts it into a real Post, copying the draft's source links
    onto the post so its metrics card stays live; the draft keeps its own
    links too.
    """
    permission_classes = [permissions.IsAuthenticated]
    parser_classes = (JSONParser, MultiPartParser, FormParser)

    def post(self, request, draft_id):
        from apps.feed.models import Draft, Post

        profile = request.user.profile
        draft = get_object_or_404(Draft, id=draft_id, author=profile)

        body = request.data.get('body', draft.body or '').strip()
        visibility = request.data.get('visibility', draft.visibility or 'public')
        media_urls = request.data.get('media_urls', draft.media_urls or [])
        tags = request.data.get('tags', draft.tags or [])

        # A multipart client sends the list as JSON; a plain JSON client sends
        # a real list. Normalise both before appending uploaded files.
        if isinstance(media_urls, str):
            try:
                media_urls = json.loads(media_urls)
            except (TypeError, ValueError):
                media_urls = [media_urls] if media_urls else []
        media_urls = list(media_urls or [])

        # Photos/videos attached in the composer arrive as files, not URLs.
        uploads = request.FILES.getlist('media')
        if uploads:
            from apps.feed.views import _handle_media_uploads

            try:
                media_urls.extend(_handle_media_uploads(uploads))
            except RuntimeError:
                return Response({
                    'success': False, 'data': None,
                    'message': 'Could not store the attached media.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)

        if isinstance(tags, str):
            try:
                tags = json.loads(tags)
            except (TypeError, ValueError):
                tags = [tags] if tags else []

        # Sharing to a gym feed is a tag, and only members may tag it.
        gym_tag_id = None
        gym_id = (request.data.get('gym_id') or '').strip()
        if gym_id:
            from apps.gyms.models import GymMembership

            if not GymMembership.objects.filter(gym_id=gym_id, member=profile).exists():
                return Response({
                    'success': False, 'data': None,
                    'message': 'Join the gym before sharing to its feed.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_403_FORBIDDEN)
            gym_tag_id = gym_id

        # Sharing into a community is a CommunityPost link, and only
        # members may post there. Resolve it BEFORE creating the Post so
        # a bad slug (404) or a non-member (403) leaves nothing behind.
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

        if visibility not in ('public', 'followers', 'buddies', 'gym_members', 'private'):
            visibility = 'public'

        post = Post.objects.create(
            author=profile,
            post_type=draft.post_type or 'workout_log',
            body=body,
            visibility=visibility,
            media_urls=media_urls,
            tags=tags,
            gym_tag_id=gym_tag_id,
            workout_log_data=_source_metrics(draft),
            location_label=draft.location_label or '',
            location_lat=draft.location_lat,
            location_lng=draft.location_lng,
            # Copy the draft's source links onto the post: the snapshot in
            # workout_log_data is day-one numbers, and the serializer
            # refreshes them live from these FKs from now on.
            source_activity=draft.source_activity,
            source_workout=draft.source_workout,
            source_countdown=draft.source_countdown,
            source_routine=getattr(draft, 'source_routine', None),
            source_live=draft.source_live,
            source_kind=draft.source_kind or '',
        )

        if community is not None:
            from apps.communities.services import attach_post_to_community

            attach_post_to_community(community, post, profile)

        data = {
            'post_id': str(post.id),
            'draft_id': str(draft.id),
            'media_urls': media_urls,
        }
        if community_slug:
            data['community_slug'] = community_slug
        return Response({
            'success': True,
            'data': data,
            'message': 'Published to feed.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


def _source_metrics(draft):
    """The source's real numbers, so the post card can show them.

    A shared activity or workout used to publish a placeholder that carried
    no metrics at all, so the card could not show what was actually done.
    """
    if draft.source_kind == 'activity' and draft.source_activity:
        return _activity_metrics(draft.source_activity, source='share_draft')
    if draft.source_kind == 'workout' and draft.source_workout:
        obj = draft.source_workout
        return {
            'source': 'share_draft',
            'source_kind': 'workout',
            'workout_type': obj.workout_type,
            'exercise': obj.exercise,
            'sets': obj.sets,
            'reps': obj.reps,
            'weight_kg': obj.weight_kg,
            'duration_minutes': obj.duration_minutes,
            'calories': obj.calories_burned,
        }
    if draft.source_kind == 'live' and draft.source_live:
        obj = draft.source_live
        duration_minutes = 0
        if obj.started_at and obj.ended_at:
            duration_minutes = max(1, round((obj.ended_at - obj.started_at).total_seconds() / 60))
        return {
            'source': 'share_draft',
            'source_kind': 'live',
            'title': obj.title,
            'live_type': obj.live_type,
            'viewer_peak': obj.viewer_peak,
            'unique_viewers': obj.replay_views.values('viewer').distinct().count(),
            'duration_minutes': duration_minutes,
        }
    if draft.source_kind == 'countdown' and draft.source_countdown:
        obj = draft.source_countdown
        return {
            'source': 'share_draft',
            'source_kind': 'countdown',
            'countdown_reason': obj.display_reason,
            'countdown_type': obj.countdown_type,
            'countdown_unit': obj.unit,
            'count': obj.current_count,
            'target_count': obj.target_count,
            'elapsed_units': obj.elapsed_units,
        }
    if draft.source_kind == 'routine' and getattr(draft, 'source_routine', None):
        obj = draft.source_routine
        return {
            'source': 'share_draft',
            'source_kind': 'routine',
            'routine_id': str(obj.id),
            'routine_name': obj.display_name,
            'type': obj.type,
            'streak': obj.streak,
            'target': obj.target,
            'unit': obj.unit,
            'activation': obj.activation,
            'checkin_count': obj.check_ins.count(),
        }
    if draft.source_kind:
        return {'source': 'share_draft', 'source_kind': draft.source_kind}
    return None


class CaptionCorrectView(views.APIView):
    """Correct grammar in a social caption via the AI microservice.

    Keyless / rule-based fallback if the AI service is unavailable.
    """
    permission_classes = [permissions.IsAuthenticated]
    throttle_scope = 'analytics'

    def post(self, request):
        caption = request.data.get('caption', '').strip()
        context = request.data.get('context', 'post')
        if not caption:
            return Response({'success': False, 'data': None,
                             'message': 'caption is required.',
                             'errors': None, 'pagination': None},
                            status=status.HTTP_400_BAD_REQUEST)

        from apps.ai.client import ai_post
        try:
            resp = ai_post(
                f'{settings.AI_SERVICE_URL}/api/v1/feed/correct-caption',
                json={'caption': caption, 'context': context},
                timeout=5.0,
            )
            if resp.status_code == 200:
                data = resp.json()
                return Response({
                    'success': True,
                    'data': data,
                    'message': 'Caption corrected.', 'errors': None, 'pagination': None,
                })
        except Exception:  # noqa: BLE001 — fall back to local correction
            pass

        # Local rule-based fallback (no network, no API key needed)
        from .caption_engine import correct_caption
        result = correct_caption(caption, context)
        return Response({
            'success': True,
            'data': result,
            'message': 'Caption corrected (local fallback).', 'errors': None, 'pagination': None,
        })


class VideoDownloadView(views.APIView):
    """Download a video attached to a post (activity/workout share).

    Returns the watermarked video URL. The first request triggers an async
    ffmpeg watermark job; subsequent requests return the ready watermarked file.
    """
    permission_classes = [permissions.IsAuthenticated]
    throttle_scope = 'analytics'

    def get(self, request, post_id):
        from apps.feed.models import Post

        profile = request.user.profile
        post = get_object_or_404(Post, id=post_id, author=profile)

        video_urls = [
            u for u in (post.media_urls or [])
            if u.lower().endswith(('.mp4', '.mov', '.webm', '.m4v', '.avi'))
        ]
        if not video_urls:
            return Response({'success': False, 'data': None,
                             'message': 'No video attached to this post.',
                             'errors': None, 'pagination': None},
                            status=status.HTTP_404_NOT_FOUND)

        video_url = video_urls[0]

        # Get or create the watermark record.
        vw, created = VideoWatermark.objects.get_or_create(
            post=post, original_video_url=video_url,
            defaults={'status': 'pending'},
        )

        if vw.status == 'ready':
            return Response({
                'success': True,
                'data': {
                    'video_url': vw.watermarked_video_url,
                    'download': True,
                    'watermark': 'BuddyUp Fit',
                    'post_id': str(post.id),
                    'status': 'ready',
                },
                'message': 'Watermarked video ready.', 'errors': None, 'pagination': None,
            })

        if vw.status == 'failed':
            return Response({
                'success': False, 'data': None,
                'message': f'Watermarking failed: {vw.error_message or "unknown error"}',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)

        # pending or processing: kick off (or re-kick) the async watermark job.
        if created or vw.status == 'pending':
            watermark_video.delay(str(vw.id))

        return Response({
            'success': True,
            'data': {
                'video_url': video_url,
                'download': True,
                'watermark': 'BuddyUp Fit',
                'post_id': str(post.id),
                'status': 'processing',
                'message': 'Watermarking in progress — poll this endpoint for the ready URL.',
            },
            'message': 'Watermarking started.', 'errors': None, 'pagination': None,
            'status_code': status.HTTP_202_ACCEPTED,
        }, status=status.HTTP_202_ACCEPTED)


class ActivityDetectionView(views.APIView):
    """Automatically detect activity type from GPS route or summary stats.

    Keyless, server-side heuristics — no ML model or external API needed.
    Accepts either a full route (list of [lat, lng, timestamp, elevation?])
    or summary stats (duration, distance, avg_speed, elevation_gain).
    """
    permission_classes = [permissions.IsAuthenticated]
    throttle_scope = 'analytics'

    def post(self, request):
        from .activity_detection import detect_activity_type, detect_activity_type_from_summary

        route = request.data.get('route')
        duration_seconds = request.data.get('duration_seconds', 0)
        distance_meters = request.data.get('distance_meters', 0)
        avg_speed_kmh = request.data.get('avg_speed_kmh')
        elevation_gain_m = request.data.get('elevation_gain_m')

        if route:
            detected = detect_activity_type(
                route=route,
                duration_seconds=duration_seconds,
                distance_meters=distance_meters,
                elevation_gain_m=elevation_gain_m,
            )
            method = 'route'
        else:
            detected = detect_activity_type_from_summary(
                duration_seconds=duration_seconds,
                distance_meters=distance_meters,
                avg_speed_kmh=avg_speed_kmh,
                elevation_gain_m=elevation_gain_m,
            )
            method = 'summary'

        # Confidence heuristic: more trackpoints = higher confidence
        confidence = 'high' if route and len(route) >= 10 else (
            'medium' if route else 'low'
        )

        return Response({
            'success': True,
            'data': {
                'activity_type': detected,
                'confidence': confidence,
                'method': method,
            },
            'message': 'Activity detected.', 'errors': None, 'pagination': None,
        })




