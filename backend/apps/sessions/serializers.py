from rest_framework import serializers
from .models import (
    TrainerProfile, Availability, AvailabilityException, BookingSession, Review,
    AsyncProgramme, ProgrammeWeek, ProgrammeEnrollment,
)


#: verification_status values that certify a directory professional.
CERTIFIED_VERIFICATION_STATUSES = ('trainer', 'coach', 'practitioner', 'therapist')


class TrainerProfileSerializer(serializers.ModelSerializer):
    profile_data = serializers.SerializerMethodField()
    affiliated_gyms = serializers.SerializerMethodField()
    role = serializers.CharField(source='profile.role', read_only=True)
    verification_status = serializers.CharField(
        source='profile.verification_status', read_only=True,
    )
    professional_role = serializers.CharField(read_only=True)
    is_certified = serializers.SerializerMethodField()
    endorsed_by_gyms = serializers.SerializerMethodField()
    serving_gym = serializers.SerializerMethodField()
    serving_venue = serializers.SerializerMethodField()
    distance_km = serializers.SerializerMethodField()

    class Meta:
        model = TrainerProfile
        fields = ['profile_id', 'specialties', 'certifications', 'years_experience',
                   'languages', 'session_types', 'pricing', 'average_rating',
                   'review_count', 'total_sessions_completed',
                   'is_mobile', 'is_virtual', 'intro_video_url',
                   'latitude', 'longitude',
                   'role', 'professional_role', 'verification_status', 'is_certified',
                   'endorsed_by_gyms', 'serving_gym', 'serving_venue', 'distance_km',
                   'affiliated_gyms', 'profile_data']
        read_only_fields = ['profile_id', 'average_rating', 'review_count',
                            'total_sessions_completed', 'affiliated_gyms', 'profile_data',
                            'role', 'professional_role', 'verification_status',
                            'is_certified', 'endorsed_by_gyms', 'serving_gym',
                            'serving_venue', 'distance_km']

    def get_is_certified(self, obj):
        return obj.profile.verification_status in CERTIFIED_VERIFICATION_STATUSES

    def get_endorsed_by_gyms(self, obj):
        from apps.gyms.models import GymTrainerEndorsement
        endorsements = GymTrainerEndorsement.objects.filter(
            trainer=obj.profile, is_active=True,
        ).select_related('gym')
        return [
            {
                'name': e.gym.name,
                'handle': e.gym.handle,
                'logo_url': e.gym.logo_url or '',
            }
            for e in endorsements
        ]

    def get_serving_gym(self, obj):
        gym = getattr(obj, 'serving_gym', None)
        if gym is None:
            return None
        return {'id': str(gym.id), 'name': gym.name, 'handle': gym.handle}

    def get_serving_venue(self, obj):
        venue = getattr(obj, 'serving_venue', None)
        if venue is None:
            return None
        return {'id': str(venue.id), 'name': venue.name, 'city': venue.city}

    def get_distance_km(self, obj):
        """Distance from the viewer point supplied by TrainerListView (nearby).

        Null unless the view passed nearby lat/lng in context or a precomputed
        per-trainer distance map. Venue coords win over trainer lat/lng.
        """
        context = self.context or {}
        precomputed = context.get('distance_km_by_trainer_id') or {}
        key = str(obj.id) if getattr(obj, 'id', None) is not None else None
        if key is not None and key in precomputed:
            value = precomputed[key]
            return round(value, 2) if value is not None else None
        lat = context.get('nearby_lat')
        lng = context.get('nearby_lng')
        if lat is None or lng is None:
            return None
        t_lat = t_lng = None
        venue = getattr(obj, 'serving_venue', None)
        if venue is not None and venue.latitude is not None and venue.longitude is not None:
            t_lat, t_lng = venue.latitude, venue.longitude
        elif obj.latitude is not None and obj.longitude is not None:
            t_lat, t_lng = obj.latitude, obj.longitude
        if t_lat is None or t_lng is None:
            return None
        from common.geo import haversine_km
        return round(haversine_km(float(lat), float(lng), float(t_lat), float(t_lng)), 2)

    def get_affiliated_gyms(self, obj):
        from apps.gyms.models import GymMembership
        memberships = GymMembership.objects.filter(
            member=obj.profile, role='trainer', subscription_active=True,
        ).select_related('gym')
        return [{'handle': m.gym.handle, 'name': m.gym.name} for m in memberships]

    def get_profile_data(self, obj):
        return {
            'username': obj.profile.username,
            'display_name': obj.profile.display_name,
            'avatar_url': obj.profile.avatar_url,
            'bio': obj.profile.bio,
            'location_city': obj.profile.location_city,
            'location_country': obj.profile.location_country,
            'verification_status': obj.profile.verification_status,
        }


class AvailabilitySerializer(serializers.ModelSerializer):
    activity_label = serializers.CharField(source='get_activity_display', read_only=True)
    mode_label = serializers.CharField(source='get_mode_display', read_only=True)

    class Meta:
        model = Availability
        fields = ['id', 'trainer_id', 'day_of_week', 'start_time', 'end_time',
                  'buffer_minutes', 'is_active', 'activity', 'activity_label',
                  'duration_minutes', 'mode', 'mode_label', 'valid_from',
                  'valid_to', 'member_rate', 'guest_rate']


class AvailabilityExceptionSerializer(serializers.ModelSerializer):
    class Meta:
        model = AvailabilityException
        fields = ['id', 'trainer_id', 'date', 'reason', 'created_at']
        read_only_fields = ['id', 'trainer_id', 'created_at']


class BookingSerializer(serializers.ModelSerializer):
    client_data = serializers.SerializerMethodField()
    trainer_data = serializers.SerializerMethodField()

    class Meta:
        model = BookingSession
        fields = ['id', 'client_id', 'trainer_id', 'session_type', 'activity', 'status',
                   'scheduled_at', 'duration_minutes', 'artifact_fee', 'notes',
                   'escrow_tx_id', 'client_data', 'trainer_data', 'completed_at',
                   'cancelled_at', 'created_at', 'parent_series', 'recurrence_pattern',
                   'completion_evidence', 'completion_confirmed_by_client', 'completed_by',
                   'recurring_charge_status']

    def get_client_data(self, obj):
        return {
            'user_id': str(obj.client.user_id),
            'username': obj.client.username,
            'display_name': obj.client.display_name,
            'avatar_url': obj.client.avatar_url,
            'verification_status': obj.client.verification_status,
        }

    def get_trainer_data(self, obj):
        return {
            'user_id': str(obj.trainer.user_id),
            'username': obj.trainer.username,
            'display_name': obj.trainer.display_name,
            'avatar_url': obj.trainer.avatar_url,
            'verification_status': obj.trainer.verification_status,
        }


class CreateBookingSerializer(serializers.Serializer):
    session_type = serializers.ChoiceField(choices=BookingSession.SESSION_TYPES)
    scheduled_at = serializers.DateTimeField()
    duration_minutes = serializers.IntegerField(min_value=15, max_value=180)
    activity = serializers.CharField(max_length=20, required=False, allow_blank=True, default='')
    availability_id = serializers.IntegerField(required=False, allow_null=True, default=None)
    notes = serializers.CharField(max_length=300, required=False, allow_blank=True)
    recurrence_pattern = serializers.ChoiceField(choices=[('daily', 'Daily'), ('weekly', 'Weekly'), ('monthly', 'Monthly')], required=False, allow_null=True)
    recurring_weeks = serializers.IntegerField(min_value=1, max_value=52, required=False, default=1)


class ReviewSerializer(serializers.ModelSerializer):
    client_data = serializers.SerializerMethodField()

    class Meta:
        model = Review
        fields = ['id', 'session_id', 'client_id', 'trainer_id', 'rating', 'body',
                   'client_data', 'created_at']
        read_only_fields = ['id', 'created_at']

    def get_client_data(self, obj):
        return {
            'username': obj.client.username,
            'display_name': obj.client.display_name,
            'avatar_url': obj.client.avatar_url,
        }


class BookingActionSerializer(serializers.Serializer):
    action = serializers.ChoiceField(choices=['start', 'complete', 'cancel'])
    evidence = serializers.JSONField(required=False, default=dict)


class AvailabilityCreateSerializer(serializers.Serializer):
    day_of_week = serializers.IntegerField(min_value=0, max_value=6)
    start_time = serializers.TimeField()
    end_time = serializers.TimeField()
    buffer_minutes = serializers.IntegerField(default=0, min_value=0, max_value=120)
    activity = serializers.ChoiceField(
        choices=Availability.ACTIVITY_CHOICES, required=False, default='general',
    )
    duration_minutes = serializers.IntegerField(
        required=False, default=60, min_value=15, max_value=240,
    )
    mode = serializers.ChoiceField(
        choices=Availability.MODE_CHOICES, required=False, default='online',
    )
    valid_from = serializers.DateField(required=False, allow_null=True, default=None)
    valid_to = serializers.DateField(required=False, allow_null=True, default=None)
    member_rate = serializers.DecimalField(
        max_digits=10, decimal_places=2, required=False, allow_null=True, default=None,
    )
    guest_rate = serializers.DecimalField(
        max_digits=10, decimal_places=2, required=False, allow_null=True, default=None,
    )

    def validate(self, data):
        start = data.get('start_time')
        end = data.get('end_time')
        if start and end and end <= start:
            raise serializers.ValidationError('end_time must be after start_time.')
        valid_from = data.get('valid_from')
        valid_to = data.get('valid_to')
        if valid_from and valid_to and valid_to < valid_from:
            raise serializers.ValidationError('valid_to must be on or after valid_from.')
        for key in ('member_rate', 'guest_rate'):
            if data.get(key) is not None and data[key] < 0:
                raise serializers.ValidationError(f'{key} cannot be negative.')
        return data


class ReviewCreateSerializer(serializers.Serializer):
    rating = serializers.IntegerField(default=5, min_value=1, max_value=5)
    body = serializers.CharField(max_length=500, required=False, allow_blank=True)


class ProgrammeSerializer(serializers.ModelSerializer):
    trainer_data = serializers.SerializerMethodField()

    class Meta:
        model = AsyncProgramme
        fields = ['id', 'trainer_id', 'title', 'description', 'duration_weeks',
                   'price_artifacts', 'is_active', 'enrolled_count', 'trainer_data',
                   'created_at']

    def get_trainer_data(self, obj):
        return {
            'username': obj.trainer.username,
            'display_name': obj.trainer.display_name,
            'avatar_url': obj.trainer.avatar_url,
        }


class ProgrammeWeekSerializer(serializers.ModelSerializer):
    class Meta:
        model = ProgrammeWeek
        fields = ['id', 'programme_id', 'week_number', 'title', 'description',
                   'video_url', 'pdf_url', 'exercises', 'created_at']
        read_only_fields = ['id', 'created_at']


class ProgrammeEnrollmentSerializer(serializers.ModelSerializer):
    programme_data = serializers.SerializerMethodField()

    class Meta:
        model = ProgrammeEnrollment
        fields = ['id', 'client_id', 'programme_id', 'programme_data',
                   'completed_weeks', 'progress_pct', 'created_at']
        read_only_fields = ['id', 'client_id', 'progress_pct', 'created_at']

    def get_programme_data(self, obj):
        return {
            'id': str(obj.programme.id),
            'title': obj.programme.title,
            'description': obj.programme.description,
            'duration_weeks': obj.programme.duration_weeks,
        }
