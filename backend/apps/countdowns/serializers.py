import math
import re
from datetime import date as date_cls
from datetime import datetime, time

from django.utils import timezone

from rest_framework import serializers
from .models import (
    CountdownEvent, CountdownTemplate, DayHighlightMedia, DayLog, UserCountdown,
    Routine, RoutineCheckIn, RoutineHighlight, RoutinePartner,
)
from .services import KNOWN_SIGNALS


class CountdownTemplateSerializer(serializers.ModelSerializer):
    class Meta:
        model = CountdownTemplate
        fields = [
            'id', 'code', 'title', 'description', 'unit', 'default_target',
            'category', 'icon', 'color', 'is_active', 'sort_order', 'created_at', 'updated_at',
        ]
        read_only_fields = ['id', 'created_at', 'updated_at']


class CountdownEventSerializer(serializers.ModelSerializer):
    """One entry in a countdown's stream."""

    class Meta:
        model = CountdownEvent
        fields = [
            'id', 'countdown', 'event_type', 'count_after', 'elapsed_seconds',
            'run_elapsed_seconds', 'unit', 'note', 'occurred_at',
        ]
        read_only_fields = fields


class UserCountdownSerializer(serializers.ModelSerializer):
    template_detail = CountdownTemplateSerializer(source='template', read_only=True)
    days_since_start = serializers.ReadOnlyField()
    display_reason = serializers.ReadOnlyField()
    display_icon = serializers.ReadOnlyField()
    elapsed_units = serializers.ReadOnlyField()
    run_started_at = serializers.ReadOnlyField()
    run_elapsed_seconds = serializers.ReadOnlyField()
    next_checkin_at = serializers.SerializerMethodField()
    missed_checkins = serializers.SerializerMethodField()
    current_run_checkins = serializers.SerializerMethodField()
    checkin_count = serializers.SerializerMethodField()
    resets_count = serializers.SerializerMethodField()
    is_owner = serializers.SerializerMethodField()
    partners_count = serializers.SerializerMethodField()
    target_mode = serializers.SerializerMethodField()

    class Meta:
        model = UserCountdown
        fields = [
            'id', 'client_id', 'template', 'template_detail', 'custom_reason', 'countdown_type',
            'unit', 'current_count', 'target_count', 'target_date', 'target_mode', 'highest_count',
            'visibility', 'direction', 'start_date',
            'last_checkin_at', 'last_auto_advance_at', 'auto_advance_signal',
            'is_active', 'seeking_partner', 'completed_at', 'days_since_start', 'display_reason',
            'display_icon', 'created_at', 'updated_at',
            # Streak window + when the next check-in opens. checkin_count is
            # the real number of advances (manual + automatic) — NOT elapsed
            # days; resets_count is the number of reset events in the stream.
            'elapsed_units', 'run_started_at', 'run_elapsed_seconds',
            'missed_checkins', 'current_run_checkins',
            'next_checkin_at', 'last_reset_at', 'checkin_count', 'resets_count',
            'is_owner', 'partners_count',
        ]
        read_only_fields = [
            'target_mode',
            'id', 'current_count', 'highest_count', 'last_checkin_at', 'last_auto_advance_at',
            'completed_at', 'days_since_start',
            'display_reason', 'display_icon', 'created_at', 'updated_at',
            'elapsed_units', 'run_started_at', 'run_elapsed_seconds',
            'missed_checkins', 'current_run_checkins',
            'next_checkin_at', 'last_reset_at', 'checkin_count', 'resets_count',
            'is_owner', 'partners_count',
        ]

    def get_is_owner(self, obj):
        # Mirror RoutineSerializer: no request in context = owner-shaped
        # payload (legacy call sites serialize the owner's own workspace).
        request = self.context.get('request')
        if request is None or not getattr(request, 'user', None) or not request.user.is_authenticated:
            return True
        try:
            return obj.user_id == request.user.profile.pk
        except Exception:  # noqa: BLE001
            return True

    def get_partners_count(self, obj):
        return obj.partners.filter(status='accepted').count()

    def get_target_mode(self, obj):
        return obj.target_mode

    def _current_run_checkins(self, obj):
        started = obj.run_started_at
        if not started:
            return 0
        return obj.events.filter(
            occurred_at__gte=started,
            event_type__in=('checkin', 'auto_advance'),
        ).count()

    def get_current_run_checkins(self, obj):
        return self._current_run_checkins(obj)

    def get_missed_checkins(self, obj):
        # Automatic countdowns advance on signals, not on the owner showing
        # up, so they can never be "missed".
        if obj.countdown_type != 'manual':
            return 0
        return max(0, obj.elapsed_units - self._current_run_checkins(obj))

    def get_checkin_count(self, obj):
        return obj.events.filter(event_type__in=('checkin', 'auto_advance')).count()

    def get_resets_count(self, obj):
        return obj.events.filter(event_type='reset').count()

    def get_next_checkin_at(self, obj):
        """When the next manual check-in unlocks (null when it is open)."""
        unlock = obj.next_checkin_at()
        return unlock.isoformat() if unlock else None

    def validate(self, attrs):
        template = attrs.get('template') or getattr(self.instance, 'template', None)
        custom_reason = attrs.get('custom_reason') or getattr(self.instance, 'custom_reason', '')
        if not template and not custom_reason:
            raise serializers.ValidationError({
                'custom_reason': 'A custom reason is required when no template is selected.',
            })

        # An automatic countdown only advances when something in the app
        # raises its signal, so the signal is part of what it *is*. A manual
        # one is advanced by the user and must not carry one.
        countdown_type = (
            attrs.get('countdown_type')
            or getattr(self.instance, 'countdown_type', 'manual')
        )
        signal = attrs.get('auto_advance_signal')
        if signal is None:
            signal = getattr(self.instance, 'auto_advance_signal', '') or ''

        if countdown_type == 'automatic':
            if not signal:
                raise serializers.ValidationError({
                    'auto_advance_signal': 'An automatic countdown needs a signal to advance on.',
                })
            if signal not in KNOWN_SIGNALS:
                raise serializers.ValidationError({
                    'auto_advance_signal': f'Unknown signal. Choose one of: {", ".join(KNOWN_SIGNALS)}.',
                })
        elif signal:
            raise serializers.ValidationError({
                'auto_advance_signal': 'Only automatic countdowns carry a signal.',
            })

        # One active countdown per reason: the DB unique constraint on
        # (user, template) would otherwise surface as a 500 on duplicates,
        # and custom reasons need the same guard (normalized).
        is_active = attrs.get('is_active')
        if is_active is None:
            is_active = getattr(self.instance, 'is_active', True)
        if is_active:
            profile = None
            request = self.context.get('request')
            if request is not None and getattr(request, 'user', None) is not None and request.user.is_authenticated:
                profile = request.user.profile
            elif self.instance is not None:
                profile = self.instance.user
            if profile is not None:
                qs = UserCountdown.objects.filter(user=profile, is_active=True)
                if self.instance is not None:
                    qs = qs.exclude(pk=self.instance.pk)
                if template is not None and qs.filter(template=template).exists():
                    raise serializers.ValidationError({
                        'template': 'You already have an active countdown for this reason.',
                    })
                normalized = (custom_reason or '').strip().lower()
                if normalized:
                    for existing in qs.exclude(custom_reason=''):
                        if (existing.custom_reason or '').strip().lower() == normalized:
                            raise serializers.ValidationError({
                                'custom_reason': 'You already have an active countdown with this reason.',
                            })

        # ── target_date: future only, and date wins over target_count ───
        if 'target_date' in attrs and attrs.get('target_date') is not None:
            target = attrs['target_date']
            now = timezone.now()
            if timezone.is_naive(target):
                target = timezone.make_aware(target, timezone.get_current_timezone())
                attrs['target_date'] = target
            if target <= now:
                raise serializers.ValidationError({
                    'target_date': 'Target date must be in the future.',
                })

            unit = attrs.get('unit') or getattr(self.instance, 'unit', 'days')
            profile = None
            request = self.context.get('request')
            if request is not None and getattr(request, 'user', None) is not None and request.user.is_authenticated:
                profile = getattr(request.user, 'profile', None)
            if profile is None and self.instance is not None:
                profile = self.instance.user
            try:
                from zoneinfo import ZoneInfo

                tz = ZoneInfo((getattr(profile, 'timezone', '') or '').strip() or 'UTC')
            except Exception:  # noqa: BLE001
                tz = timezone.get_current_timezone()

            initial = self.initial_data if isinstance(self.initial_data, dict) else {}
            try:
                start_date_explicit = 'start_date' in self.initial_data
            except Exception:  # noqa: BLE001
                start_date_explicit = 'start_date' in initial
            if self.instance is not None and not start_date_explicit and self.instance.run_started_at:
                start_dt = self.instance.run_started_at
            elif start_date_explicit:
                explicit_start = attrs.get('start_date') or getattr(self.instance, 'start_date', None)
                if explicit_start is None:
                    start_dt = now
                else:
                    start_dt = timezone.make_aware(
                        datetime.combine(explicit_start, time.min), tz,
                    )
            elif self.instance is not None and self.instance.run_started_at:
                start_dt = self.instance.run_started_at
            else:
                # A brand-new run starts now (its created_at/run_started_at);
                # this keeps now+N-units targets deriving to exactly N.
                start_dt = now

            unit_seconds = 3600 if unit == 'hours' else 24 * 3600
            delta_seconds = (target - start_dt).total_seconds()
            if delta_seconds <= 0:
                raise serializers.ValidationError({
                    'target_date': 'Target date must be after the countdown start.',
                })
            # Ceil, with a few seconds of tolerance so a target generated as
            # exactly start+N units (plus test/transport milliseconds)
            # derives to N rather than N+1.
            attrs['target_count'] = max(
                1, int(math.ceil((delta_seconds - 10) / unit_seconds)),
            )

        return attrs


class RoutinePartnerSummarySerializer(serializers.ModelSerializer):
    """The accountability partner as the routine card needs it.

    Embedded in the routine list so the client does not have to issue one
    request per routine just to draw the avatars.
    """

    username = serializers.CharField(source='partner.username', read_only=True)
    display_name = serializers.CharField(source='partner.display_name', read_only=True)
    avatar_url = serializers.CharField(source='partner.avatar_url', read_only=True)

    class Meta:
        model = RoutinePartner
        fields = ['id', 'username', 'display_name', 'avatar_url', 'status']


class RoutineSerializer(serializers.ModelSerializer):
    display_name = serializers.CharField(read_only=True)
    type_label = serializers.SerializerMethodField()
    highlights = serializers.SerializerMethodField()
    checkin_count = serializers.SerializerMethodField()
    is_owner = serializers.SerializerMethodField()
    partners = RoutinePartnerSummarySerializer(many=True, read_only=True)

    name = serializers.CharField(required=False, allow_blank=True, max_length=120)
    month_of_year = serializers.IntegerField(
        min_value=1, max_value=12, required=False, allow_null=True,
    )
    day_of_month = serializers.IntegerField(
        min_value=1, max_value=31, required=False, allow_null=True,
    )
    holiday_dates = serializers.JSONField(required=False, default=list)
    special_dates = serializers.JSONField(required=False, default=list)

    class Meta:
        model = Routine
        fields = [
            'id', 'client_id', 'type', 'type_label', 'custom_name', 'display_name', 'name',
            'target', 'unit', 'days', 'target_day', 'time_of_day',
            'month_of_year', 'day_of_month', 'holiday_dates', 'special_dates',
            'reminder_minutes', 'reminder_mode', 'activation', 'tracking', 'visibility', 'sort_order',
            'streak', 'completed_today', 'last_checkin_at', 'is_active', 'seeking_partner',
            'auto_generated', 'checkin_count', 'highlights', 'partners', 'created_at', 'updated_at',
            'is_owner',
        ]
        read_only_fields = [
            'id', 'streak', 'completed_today', 'last_checkin_at',
            'auto_generated', 'checkin_count', 'highlights', 'created_at', 'updated_at',
            'is_owner',
        ]

    def get_is_owner(self, obj):
        # Partner-joined routines appear in the list too; clients hide
        # edit/delete for them. No request in context = owner-shaped payload
        # (legacy call sites serialize the owner's own workspace).
        request = self.context.get('request')
        if request is None or not getattr(request, 'user', None) or not request.user.is_authenticated:
            return True
        try:
            return obj.user_id == request.user.profile.pk
        except Exception:
            return True

    def get_type_label(self, obj):
        return dict(Routine.ROUTINE_TYPES).get(obj.type, obj.type)

    def get_checkin_count(self, obj):
        return obj.check_ins.count()

    def get_highlights(self, obj):
        # Only used by the routine detail; the list view keeps the payload
        # small by not loading media for every row.
        if not self.context.get('include_highlights'):
            return []
        return RoutineHighlightSerializer(obj.highlights.all()[:30], many=True).data

    def validate_days(self, value):
        if not isinstance(value, list):
            raise serializers.ValidationError('days must be a list of weekday indexes.')
        cleaned = []
        for day in value:
            try:
                day = int(day)
            except (TypeError, ValueError):
                raise serializers.ValidationError('days must be integers.')
            if day < 0 or day > 6:
                raise serializers.ValidationError('Weekday indexes run 0 (Monday) to 6 (Sunday).')
            if day not in cleaned:
                cleaned.append(day)
        return sorted(cleaned)

    def validate_target_day(self, value):
        if value is None:
            return value
        if value < 0 or value > 6:
            raise serializers.ValidationError('target_day runs 0 (Monday) to 6 (Sunday).')
        return value

    def validate_reminder_minutes(self, value):
        if value is None:
            return []
        if not isinstance(value, list):
            raise serializers.ValidationError('reminder_minutes must be a list of minutes.')
        cleaned = []
        for minute in value:
            try:
                minute = int(minute)
            except (TypeError, ValueError):
                raise serializers.ValidationError('Reminder minutes must be integers.')
            if minute < 0 or minute > 1440:
                raise serializers.ValidationError('Reminder minutes must be between 0 and 1440.')
            if minute not in cleaned:
                cleaned.append(minute)
        return sorted(cleaned)

    def validate_holiday_dates(self, value):
        if value is None:
            return []
        if not isinstance(value, list):
            raise serializers.ValidationError('holiday_dates must be a list of "MM-DD" strings.')
        cleaned = []
        for entry in value:
            entry = str(entry).strip()
            if not re.fullmatch(r'\d{2}-\d{2}', entry):
                raise serializers.ValidationError('holiday_dates entries must look like "MM-DD".')
            month, day = (int(part) for part in entry.split('-'))
            try:
                # 2024 is a leap year, so "02-29" is accepted as recurring.
                date_cls(2024, month, day)
            except ValueError:
                raise serializers.ValidationError(f'"{entry}" is not a valid month/day.')
            if entry not in cleaned:
                cleaned.append(entry)
        return cleaned

    def validate_special_dates(self, value):
        if value is None:
            return []
        if not isinstance(value, list):
            raise serializers.ValidationError('special_dates must be a list of "YYYY-MM-DD" strings.')
        cleaned = []
        for entry in value:
            entry = str(entry).strip()
            if not re.fullmatch(r'\d{4}-\d{2}-\d{2}', entry):
                raise serializers.ValidationError('special_dates entries must look like "YYYY-MM-DD".')
            try:
                date_cls.fromisoformat(entry)
            except ValueError:
                raise serializers.ValidationError(f'"{entry}" is not a valid date.')
            if entry not in cleaned:
                cleaned.append(entry)
        return cleaned

    def validate(self, attrs):
        routine_type = attrs.get('type') or getattr(self.instance, 'type', None)
        custom_name = attrs.get('custom_name')
        if custom_name is None:
            custom_name = self.instance.custom_name if self.instance else ''
        custom_name = (custom_name or '').strip()

        name = attrs.get('name')
        if name is None:
            name = self.instance.name if self.instance else ''
        name = name.strip()

        if routine_type == 'other' and not custom_name and not name:
            raise serializers.ValidationError({
                'custom_name': 'Name your custom routine.',
            })
        if not name:
            attrs['name'] = custom_name or dict(Routine.ROUTINE_TYPES).get(routine_type, 'Routine')

        def effective(field, default=None):
            if field in attrs:
                return attrs[field]
            return getattr(self.instance, field, default)

        activation = effective('activation', 'week') or 'week'
        if activation == 'month' and effective('month_of_year') is None:
            raise serializers.ValidationError({
                'month_of_year': 'Monthly routines need a month_of_year (1-12).',
            })
        if activation == 'holiday' and not effective('holiday_dates', []):
            # Legacy holiday routines judged by target_day (pre-holiday_dates
            # rows) may still be patched; new ones must carry dates.
            legacy = self.instance is not None and effective('target_day') is not None
            if not legacy:
                raise serializers.ValidationError({
                    'holiday_dates': 'Holiday routines need at least one holiday date ("MM-DD").',
                })
        if activation == 'special' and not effective('special_dates', []):
            raise serializers.ValidationError({
                'special_dates': 'Special-date routines need at least one date ("YYYY-MM-DD").',
            })

        # Friendly singleton check ahead of the DB partial unique constraint:
        # one active routine per built-in type per user ('other' excluded).
        is_active = effective('is_active', True)
        if routine_type and routine_type != 'other' and is_active:
            owner = getattr(self.instance, 'user', None)
            if owner is None:
                request = self.context.get('request')
                owner = getattr(getattr(request, 'user', None), 'profile', None)
            if owner is not None:
                qs = Routine.objects.filter(user=owner, type=routine_type, is_active=True)
                if self.instance is not None:
                    qs = qs.exclude(pk=self.instance.pk)
                if qs.exists():
                    raise serializers.ValidationError({
                        'type': 'You already have an active routine of this type.',
                    })
        return attrs


class RoutineCheckInSerializer(serializers.ModelSerializer):
    logged_by_username = serializers.CharField(source='logged_by.username', read_only=True, default=None)

    status = serializers.ChoiceField(
        choices=RoutineCheckIn.STATUS_CHOICES, required=False, default='done',
    )

    class Meta:
        model = RoutineCheckIn
        fields = ['id', 'client_id', 'routine', 'logged_by', 'logged_by_username', 'value', 'note', 'status', 'source', 'occurred_at', 'created_at']
        read_only_fields = ['id', 'routine', 'logged_by', 'created_at']


class RoutineHighlightSerializer(serializers.ModelSerializer):
    class Meta:
        model = RoutineHighlight
        fields = [
            'id', 'client_id', 'routine', 'kind', 'file_url', 'thumbnail_url',
            'caption', 'duration_ms', 'created_at',
        ]
        read_only_fields = ['id', 'routine', 'created_at']


class DayHighlightMediaSerializer(serializers.ModelSerializer):
    class Meta:
        model = DayHighlightMedia
        fields = [
            'id', 'day_log', 'user', 'kind', 'file_url', 'thumbnail_url',
            'caption', 'duration_ms', 'captured_at', 'client_id',
            'created_at', 'updated_at',
        ]
        read_only_fields = ['id', 'day_log', 'user', 'created_at', 'updated_at']


class DayLogSerializer(serializers.ModelSerializer):
    media = DayHighlightMediaSerializer(many=True, read_only=True)

    class Meta:
        model = DayLog
        fields = [
            'id', 'client_id', 'user', 'date', 'mood', 'text', 'media',
            'created_at', 'updated_at',
        ]
        read_only_fields = ['id', 'user', 'media', 'created_at', 'updated_at']


class RoutineReorderSerializer(serializers.Serializer):
    ordered_ids = serializers.ListField(child=serializers.UUIDField(), allow_empty=False)
