import json

from django.core.exceptions import ValidationError as DjangoValidationError
from rest_framework import serializers

from .models import (
    ActivityHighlight, ActivityRecord, BodyMetric, WorkoutLog, WORKOUT_TYPE_SPECS,
)

# Type-specific extras that are not model columns. They are accepted as
# top-level write keys and folded into the provenance JSONField so the
# taxonomy can grow without a migration per new field.
PROVENANCE_EXTRAS = ('rounds', 'style', 'focus', 'sport')

# Cross-app provenance links (contract with the mobile clients). All of
# these are write-only top-level keys; nothing here is a model column.
# They are folded into ``provenance`` so reads stay a single JSONField:
# canonical ids land in ``provenance['links']`` (merged with any
# client-supplied ``links`` dict) and are also mirrored at the top level
# of provenance for easy reads. ``set_results`` mirrors at
# ``provenance['set_results']`` only — it is a list, not a link id, so it
# does not belong inside the id map.
PROVENANCE_LINK_FIELDS = (
    'routine_id',
    'training_programme_purchase_id',
    'programme_activity_key',
    'async_programme_id',
    'async_programme_week',
    'booking_session_id',
    'meal_plan_purchase_id',
    'together_session_id',
)
PROVENANCE_WRITE_KEYS = PROVENANCE_LINK_FIELDS + ('links', 'set_results')


def _lookup_link_object(model, raw_id):
    """Fetch by pk, treating malformed ids as "not found" (never a 500)."""
    try:
        return model.objects.filter(pk=raw_id).first()
    except (ValueError, TypeError, DjangoValidationError):
        return None


class ProvenanceLinksMixin(serializers.Serializer):
    """Shared write-key handling for activity/workout provenance links.

    Ownership is verified against the requesting user's profile when a
    request is in serializer context (the analytics views pass it). With
    no profile available (direct serializer use in scripts/tests) only
    existence is checked — there is no user to check against.
    """

    routine_id = serializers.CharField(
        required=False, allow_blank=True, allow_null=True, write_only=True, max_length=120,
    )
    training_programme_purchase_id = serializers.CharField(
        required=False, allow_blank=True, allow_null=True, write_only=True, max_length=120,
    )
    programme_activity_key = serializers.CharField(
        required=False, allow_blank=True, allow_null=True, write_only=True, max_length=200,
    )
    async_programme_id = serializers.CharField(
        required=False, allow_blank=True, allow_null=True, write_only=True, max_length=120,
    )
    async_programme_week = serializers.IntegerField(
        required=False, allow_null=True, write_only=True, min_value=1,
    )
    booking_session_id = serializers.CharField(
        required=False, allow_blank=True, allow_null=True, write_only=True, max_length=120,
    )
    meal_plan_purchase_id = serializers.CharField(
        required=False, allow_blank=True, allow_null=True, write_only=True, max_length=120,
    )
    together_session_id = serializers.CharField(
        required=False, allow_blank=True, allow_null=True, write_only=True, max_length=120,
    )
    links = serializers.JSONField(required=False, allow_null=True, write_only=True)
    set_results = serializers.JSONField(required=False, allow_null=True, write_only=True)

    def _request_profile(self):
        request = self.context.get('request') if getattr(self, 'context', None) else None
        user = getattr(request, 'user', None)
        if user is not None and getattr(user, 'is_authenticated', False):
            try:
                return user.profile
            except Exception:  # noqa: BLE001 — profile may not exist yet
                return None
        if self.instance is not None:
            return getattr(self.instance, 'user', None)
        return None

    def _checked_link(self, canonical, values, key, model, owner_attr, label, profile):
        raw_id = values[key]
        obj = _lookup_link_object(model, raw_id)
        if obj is None:
            raise serializers.ValidationError({key: f'{label} not found.'})
        if profile is not None and owner_attr:
            owner = getattr(obj, owner_attr, None)
            owner_pk = getattr(owner, 'pk', owner)
            if owner_pk != profile.pk:
                raise serializers.ValidationError(
                    {key: f'{label} does not belong to you.'},
                )
        canonical[key] = str(obj.pk)

    def _validate_provenance_links(self, values):
        """Existence (+ ownership where contracted) for the checked links.

        ``async_programme_id`` is existence-only by contract: an
        enrollment is not required to reference the programme id.
        Unchecked keys (``programme_activity_key``, ``async_programme_week``,
        ``together_session_id``) pass through canonicalised.
        """
        profile = self._request_profile()
        canonical = {}
        for key, value in values.items():
            if key == 'async_programme_week':
                canonical[key] = int(value)
            elif isinstance(value, str):
                canonical[key] = value.strip()
            else:
                canonical[key] = value

        if 'routine_id' in values:
            from apps.countdowns.models import Routine

            self._checked_link(
                canonical, values, 'routine_id', Routine, 'user', 'Routine', profile,
            )
        if 'training_programme_purchase_id' in values:
            from apps.marketplace.models import TrainingProgrammePurchase

            self._checked_link(
                canonical, values, 'training_programme_purchase_id',
                TrainingProgrammePurchase, 'buyer', 'Training programme purchase', profile,
            )
        if 'booking_session_id' in values:
            from apps.sessions.models import BookingSession

            self._checked_link(
                canonical, values, 'booking_session_id',
                BookingSession, 'client', 'Booking session', profile,
            )
        if 'meal_plan_purchase_id' in values:
            from apps.marketplace.models import MealPlanPurchase

            self._checked_link(
                canonical, values, 'meal_plan_purchase_id',
                MealPlanPurchase, 'buyer', 'Meal plan purchase', profile,
            )
        if 'async_programme_id' in values:
            from apps.sessions.models import AsyncProgramme

            # Existence only (see docstring) — no enrollment requirement.
            self._checked_link(
                canonical, values, 'async_programme_id',
                AsyncProgramme, None, 'Async programme', profile,
            )
        return canonical

    @staticmethod
    def _coerce_json_object(raw_links):
        if isinstance(raw_links, str):
            text = raw_links.strip()
            if not text:
                return None
            try:
                raw_links = json.loads(text)
            except (TypeError, ValueError):
                raise serializers.ValidationError(
                    {'links': 'links must be a JSON object.'},
                )
        if raw_links is not None and not isinstance(raw_links, dict):
            raise serializers.ValidationError({'links': 'links must be a JSON object.'})
        return raw_links

    @staticmethod
    def _coerce_json_list(raw_set_results):
        if isinstance(raw_set_results, str):
            text = raw_set_results.strip()
            if not text:
                return None
            try:
                raw_set_results = json.loads(text)
            except (TypeError, ValueError):
                raise serializers.ValidationError(
                    {'set_results': 'set_results must be a JSON list.'},
                )
        if raw_set_results is not None and not isinstance(raw_set_results, list):
            raise serializers.ValidationError({'set_results': 'set_results must be a JSON list.'})
        return raw_set_results

    def _fold_provenance_links(self, attrs, extras=None):
        raw_links = self._coerce_json_object(attrs.pop('links', None))
        raw_set_results = self._coerce_json_list(attrs.pop('set_results', None))

        link_values = {}
        for key in PROVENANCE_LINK_FIELDS:
            if key not in attrs:
                continue
            value = attrs.pop(key)
            if value is None:
                continue
            if isinstance(value, str):
                value = value.strip()
                if not value:
                    continue
            link_values[key] = value

        if link_values:
            link_values = self._validate_provenance_links(link_values)

        if not link_values and raw_links is None and raw_set_results is None and not extras:
            return attrs

        provenance = {}
        if self.instance is not None:
            provenance.update(getattr(self.instance, 'provenance', None) or {})
        if attrs.get('provenance'):
            provenance.update(attrs['provenance'])
        if extras:
            provenance.update(extras)

        links = {}
        existing_links = provenance.get('links')
        if isinstance(existing_links, dict):
            links.update(existing_links)
        if isinstance(raw_links, dict):
            links.update(raw_links)
        for key, value in link_values.items():
            provenance[key] = value
            links[key] = value
        if links or isinstance(raw_links, dict) or 'links' in provenance:
            provenance['links'] = links
        if raw_set_results is not None:
            provenance['set_results'] = raw_set_results

        attrs['provenance'] = provenance
        return attrs


class ActivityRecordSerializer(ProvenanceLinksMixin, serializers.ModelSerializer):
    distance_km = serializers.SerializerMethodField()
    pace_display = serializers.SerializerMethodField()
    duration_display = serializers.SerializerMethodField()
    highlights_count = serializers.SerializerMethodField()

    class Meta:
        model = ActivityRecord
        fields = [
            'id', 'activity_type', 'source', 'source_event_id', 'provenance', 'started_at', 'duration_seconds',
            'distance_meters', 'distance_km', 'avg_pace', 'avg_speed_kmh',
            'calories_burned', 'steps', 'elevation_gain_m', 'route', 'notes',
            'pace_display', 'duration_display', 'created_at', 'updated_at',
            'is_paused', 'paused_at', 'total_pause_seconds',
            'highlights_count',
            *PROVENANCE_WRITE_KEYS,
        ]
        read_only_fields = [
            'id', 'created_at', 'updated_at', 'is_paused', 'paused_at', 'highlights_count',
        ]

    def validate(self, attrs):
        for field in ('duration_seconds', 'distance_meters', 'total_pause_seconds'):
            if attrs.get(field, 0) is not None and attrs.get(field, 0) < 0:
                raise serializers.ValidationError({field: 'Value cannot be negative.'})
        attrs = super().validate(attrs)
        return self._fold_provenance_links(attrs)

    def get_highlights_count(self, obj):
        annotated = getattr(obj, 'highlights_count', None)
        if annotated is not None:
            return annotated
        try:
            return obj.highlights.count()
        except Exception:  # noqa: BLE001 — unsaved instances have no relation
            return 0

    def get_distance_km(self, obj):
        return round(obj.distance_meters / 1000, 2) if obj.distance_meters else 0.0

    def get_pace_display(self, obj):
        if obj.avg_pace:
            mins, secs = divmod(int(obj.avg_pace), 60)
            return f'{mins}:{secs:02d} /km'
        return None

    def get_duration_display(self, obj):
        hours, rem = divmod(int(obj.duration_seconds), 3600)
        mins, secs = divmod(rem, 60)
        if hours:
            return f'{hours}h {mins}m'
        return f'{mins}m {secs}s'


class WorkoutLogSerializer(ProvenanceLinksMixin, serializers.ModelSerializer):
    """Structured workout entry.

    `category` must belong to the chosen `workout_type` per
    WORKOUT_TYPE_SPECS (blank is always allowed). Type-specific extras
    (rounds/style/focus/sport) are write-only and persist in `provenance`.
    """

    rounds = serializers.IntegerField(required=False, min_value=0, write_only=True)
    style = serializers.CharField(required=False, max_length=60, write_only=True)
    focus = serializers.CharField(required=False, max_length=60, write_only=True)
    sport = serializers.CharField(required=False, max_length=60, write_only=True)

    class Meta:
        model = WorkoutLog
        fields = [
            'id', 'workout_type', 'category', 'source_event_id', 'provenance', 'exercise', 'sets', 'reps', 'weight_kg',
            'duration_minutes', 'calories_burned', 'distance_meters',
            'performed_at', 'notes', 'created_at', 'updated_at',
            *PROVENANCE_EXTRAS,
            *PROVENANCE_WRITE_KEYS,
        ]
        read_only_fields = ['id', 'created_at', 'updated_at']

    def validate(self, attrs):
        # Extras are not model fields: strip them before the base serializer
        # sees the payload, then fold them into provenance.
        extras = {key: attrs.pop(key) for key in PROVENANCE_EXTRAS if key in attrs}

        for field in ('sets', 'reps', 'duration_minutes'):
            if attrs.get(field) is not None and attrs[field] < 0:
                raise serializers.ValidationError({field: 'Value cannot be negative.'})

        attrs = super().validate(attrs)

        workout_type = attrs.get('workout_type')
        if workout_type is None:
            workout_type = getattr(self.instance, 'workout_type', None) or WorkoutLog._meta.get_field('workout_type').default
        spec = WORKOUT_TYPE_SPECS.get(workout_type)
        if spec is None:
            raise serializers.ValidationError({'workout_type': f'Unknown workout_type "{workout_type}".'})

        category = attrs.get('category')
        if category is None:
            category = getattr(self.instance, 'category', '') or ''
        if category and category not in spec['categories']:
            allowed = ', '.join(spec['categories']) or 'none'
            raise serializers.ValidationError({
                'category': f'"{category}" is not a valid category for {workout_type}. Allowed: {allowed}.',
            })

        return self._fold_provenance_links(attrs, extras=extras)


class ActivityHighlightSerializer(serializers.ModelSerializer):
    """One captured moment on an activity.

    ``activity`` is the nested summary the recent-highlights feed reads;
    ``activity_id`` carries the plain id for clients that only need the FK.
    """

    activity = serializers.SerializerMethodField()
    activity_id = serializers.CharField(read_only=True)
    workout = serializers.SerializerMethodField()
    workout_id = serializers.CharField(read_only=True)

    class Meta:
        model = ActivityHighlight
        fields = [
            'id', 'activity', 'activity_id', 'workout', 'workout_id', 'kind',
            'file_url', 'thumbnail_url', 'caption', 'duration_ms', 'captured_at',
            'elapsed_seconds', 'exercise', 'set_number', 'client_id',
            'created_at', 'updated_at',
        ]
        read_only_fields = ['id', 'created_at', 'updated_at']

    def get_workout(self, obj):
        workout = getattr(obj, 'workout', None)
        if workout is None:
            return None
        return {
            'id': str(workout.id),
            'workout_type': workout.workout_type,
            'exercise': workout.exercise,
            'duration_minutes': workout.duration_minutes,
            'performed_at': workout.performed_at.isoformat() if workout.performed_at else None,
        }

    def get_activity(self, obj):
        activity = getattr(obj, 'activity', None)
        if activity is None:
            return None
        return {
            'id': str(activity.id),
            'activity_type': activity.activity_type,
            'started_at': activity.started_at.isoformat() if activity.started_at else None,
            'duration_seconds': activity.duration_seconds,
            'distance_meters': activity.distance_meters,
        }


class BodyMetricSerializer(serializers.ModelSerializer):
    class Meta:
        model = BodyMetric
        fields = [
            'id', 'weight_kg', 'body_fat_pct', 'photo_url', 'scale_photo_url',
            'notes', 'measured_at', 'created_at', 'updated_at',
        ]
        read_only_fields = ['id', 'created_at', 'updated_at']
