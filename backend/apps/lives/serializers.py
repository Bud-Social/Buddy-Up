from django.core.files.storage import default_storage

from rest_framework import serializers
from apps.gyms.models import Gym
from .models import BuddyLive, LiveAttendee
from .access import replay_admitted as _replay_admitted
from .gifts import live_gift_totals


class EndLiveInputSerializer(serializers.Serializer):
    save_replay = serializers.BooleanField(default=False)


class CoHostInputSerializer(serializers.Serializer):
    username = serializers.CharField()


class RecordingChunkInputSerializer(serializers.Serializer):
    chunk_index = serializers.IntegerField(min_value=0)


class BuddyLiveSerializer(serializers.ModelSerializer):
    host = serializers.SerializerMethodField()
    viewer_count = serializers.SerializerMethodField()
    is_joined = serializers.SerializerMethodField()
    has_rsvped = serializers.SerializerMethodField()
    rsvp_reminder_minutes = serializers.SerializerMethodField()
    rsvp_count = serializers.SerializerMethodField()
    unique_viewers = serializers.SerializerMethodField()
    replay_views = serializers.SerializerMethodField()
    community_name = serializers.SerializerMethodField()
    watermarked_replay_url = serializers.SerializerMethodField()
    gift_totals = serializers.SerializerMethodField()

    class Meta:
        model = BuddyLive
        fields = [
            'id', 'title', 'audience_note', 'live_type', 'media_mode', 'category', 'content_rating', 'access',
            'artifact_fee', 'member_fee_artifacts', 'non_member_fee_artifacts',
            'linked_event_id',
            'gym_id', 'community_id', 'community_name', 'status', 'started_at',
            'ended_at', 'viewer_peak',
            'unique_viewers', 'replay_views',
            'replay_url', 'replay_saved', 'co_hosts', 'scheduled_for',
            'is_recurring', 'recurrence_rule', 'equipment_list',
            'recording_consent',
            'recording_status', 'mux_status',
            'watermark_status', 'watermarked_replay_url', 'gift_totals',
            'host', 'viewer_count', 'is_joined', 'has_rsvped', 'rsvp_reminder_minutes', 'rsvp_count',
            'created_at', 'updated_at',
        ]
        read_only_fields = ['id', 'status', 'started_at', 'ended_at', 'viewer_peak', 'created_at', 'updated_at', 'watermark_status', 'watermarked_replay_url']

    def get_community_name(self, obj):
        if not obj.community_id:
            return ''
        return obj.community.group_name or ''

    def get_gift_totals(self, obj):
        # Derived from the settled gift ledger, so it is correct both
        # mid-live and after the live ends (Redis totals are volatile).
        return live_gift_totals(obj.id)

    def get_host(self, obj):
        return {
            'user_id': str(obj.host.user_id),
            'username': obj.host.username,
            'display_name': obj.host.display_name,
            'avatar_url': obj.host.avatar_url,
            'verification_status': obj.host.verification_status,
        }

    def to_representation(self, instance):
        data = super().to_representation(instance)
        request = self.context.get('request')
        viewer = getattr(getattr(request, 'user', None), 'profile', None) if request else None
        if viewer is None or not _replay_admitted(instance, viewer):
            # A live marked for a small audience must not publish its
            # recording to the world through the serializer.
            data['replay_url'] = ''
            data['recording_status'] = 'not_recorded'
            data['mux_status'] = 'not_created'
        return data

    def get_watermarked_replay_url(self, obj):
        if getattr(obj, 'watermark_status', '') != 'ready' or not getattr(obj, 'watermarked_replay_key', ''):
            return ''
        try:
            return default_storage.url(obj.watermarked_replay_key)
        except Exception:  # noqa: BLE001 — a broken storage url must not 500 reads
            return ''

    def get_viewer_count(self, obj):
        return getattr(obj, 'viewer_count_cache', obj.viewer_peak)

    def get_is_joined(self, obj):
        request = self.context.get('request')
        if not (request and request.user.is_authenticated):
            return False
        from django.core.cache import cache
        try:
            return cache.sismember(f'live_viewers:{obj.id}', str(request.user.profile.user_id))
        except (AttributeError, TypeError):
            return False

    def get_has_rsvped(self, obj):
        request = self.context.get('request')
        if not (request and request.user.is_authenticated):
            return False
        return obj.rsvps.filter(user=request.user.profile).exists()

    def get_rsvp_reminder_minutes(self, obj):
        request = self.context.get('request')
        if not (request and request.user.is_authenticated):
            return None
        rsvp = obj.rsvps.filter(user=request.user.profile).first()
        return rsvp.reminder_minutes if rsvp else None

    def get_rsvp_count(self, obj):
        return obj.rsvps.count()

    def get_unique_viewers(self, obj):
        cached = getattr(obj, 'unique_viewers_count', None)
        if cached is not None:
            return cached
        return obj.attendees.values('user').distinct().count()

    def get_replay_views(self, obj):
        cached = getattr(obj, 'replay_views_count', None)
        if cached is not None:
            return cached
        return obj.replay_views.values('viewer').distinct().count()


class CreateLiveSerializer(serializers.ModelSerializer):
    title = serializers.CharField(required=False, allow_blank=True, max_length=80)
    # Write the gym FK via an explicit field named gym_id (the serializer knows
    # it as ReadOnlyField via the model attname, which is why no serializer
    # code sets it).
    gym_id = serializers.PrimaryKeyRelatedField(
        source='gym', queryset=Gym.objects.all(),
        required=False, allow_null=True,
    )

    class Meta:
        model = BuddyLive
        fields = [
            'title', 'audience_note', 'live_type', 'media_mode', 'category', 'content_rating', 'access',
            'artifact_fee', 'member_fee_artifacts', 'non_member_fee_artifacts',
            'gym_id', 'co_hosts', 'scheduled_for', 'is_recurring',
            'recurrence_rule', 'equipment_list', 'recording_consent',
        ]

    def validate_title(self, value):
        value = (value or '').strip()
        if len(value) > 80:
            raise serializers.ValidationError('Title must be 80 characters or fewer.')
        return value


class RandomDropRequestSerializer(serializers.Serializer):
    activity_type = serializers.ChoiceField(choices=[
        'weights', 'cardio', 'hiit', 'yoga', 'pilates', 'crossfit',
        'martial_arts', 'swimming', 'running', 'cycling', 'other',
    ])
    duration = serializers.ChoiceField(choices=[15, 30, 45])
    fee = serializers.ChoiceField(choices=['free', 'dumbbell_1', 'barbell_1'], default='free')


class LiveAttendeeSerializer(serializers.ModelSerializer):
    display_name = serializers.CharField(source='user.display_name', read_only=True)
    avatar_url = serializers.URLField(source='user.avatar_url', read_only=True)
    username = serializers.CharField(source='user.username', read_only=True)

    class Meta:
        model = LiveAttendee
        fields = ['id', 'live', 'user', 'role', 'display_name', 'avatar_url', 'username', 'joined_at', 'left_at']
        read_only_fields = ['id', 'joined_at']
