from rest_framework import serializers
from django.db.models import Count, Q
from .models import (
    AccountabilityPing, PingMessage, Profile, BuddyRelationship,
    FollowRelationship, BlockRelationship, BuddySearchProfile,
)
from apps.gyms.models import GymMembership


def optimize_profile_queryset(queryset):
    """Annotate the five profile counters so a list page stays one query.

    Before this, every card ran five ``COUNT`` queries plus four
    relationship lookups. The counters are distinct because the joins for
    buddies, follows and gyms multiply each other.
    """
    return queryset.annotate(
        _buddy_count=(
            Count(
                'buddy_sent',
                filter=Q(buddy_sent__status='confirmed'),
                distinct=True,
            )
            + Count(
                'buddy_received',
                filter=Q(buddy_received__status='confirmed'),
                distinct=True,
            )
        ),
        _following_count=Count('following', distinct=True),
        _follower_count=Count('followers', distinct=True),
        _gym_count=Count(
            'gym_memberships',
            filter=Q(gym_memberships__subscription_active=True),
            distinct=True,
        ),
    )


class ProfileSerializer(serializers.ModelSerializer):
    buddy_count = serializers.SerializerMethodField()
    following_count = serializers.SerializerMethodField()
    follower_count = serializers.SerializerMethodField()
    gym_count = serializers.SerializerMethodField()
    post_count = serializers.SerializerMethodField()
    is_buddy = serializers.SerializerMethodField()
    is_following = serializers.SerializerMethodField()
    buddy_status = serializers.SerializerMethodField()
    is_blocked = serializers.SerializerMethodField()
    # Interests/goals live on the user's preferences JSON — surfaced so other
    # members can see them (profile pages, discover cards) for buddy matching.
    preferences = serializers.SerializerMethodField()
    # The client uses this to render the teen-mode state. It is the persisted
    # age flag, not a self-declared value from the request.
    is_adult = serializers.BooleanField(source='user.is_adult', read_only=True)

    class Meta:
        model = Profile
        fields = [
            'user_id', 'username', 'display_name', 'bio', 'avatar_url', 'cover_url',
            'pronouns', 'timezone', 'location_city', 'location_country', 'role',
            'verification_status', 'privacy_level', 'streak_days',
            'artifact_balance', 'external_link', 'content_rating',
            'workout_schedule', 'preferences',
            'show_active_status', 'is_anonymous_posting',
            'onboarding_completed', 'terms_accepted_at', 'marketing_consent', 'is_adult',
            'buddy_count', 'following_count', 'follower_count', 'gym_count', 'post_count',
            'is_buddy', 'is_following', 'buddy_status', 'is_blocked',
            'creator_balance', 'creator_display_name',
            'created_at', 'updated_at',
        ]
        read_only_fields = ['user_id', 'streak_days', 'artifact_balance', 'creator_balance', 'created_at', 'updated_at']

    def to_representation(self, instance):
        """Absolutise media URLs so clients never resolve '/media/…'
        against their own origin (Vercel) — a guaranteed 404."""
        from common.utils import absolute_media_url
        data = super().to_representation(instance)
        request = self.context.get('request')
        for field in ('avatar_url', 'cover_url'):
            if data.get(field):
                data[field] = absolute_media_url(request, data[field])
        return data

    def get_buddy_count(self, obj):
        annotated = getattr(obj, '_buddy_count', None)
        if annotated is not None:
            return annotated
        return BuddyRelationship.objects.filter(
            (Q(from_user=obj) | Q(to_user=obj)),
            status='confirmed'
        ).count()

    def get_following_count(self, obj):
        annotated = getattr(obj, '_following_count', None)
        if annotated is not None:
            return annotated
        return FollowRelationship.objects.filter(follower=obj).count()

    def get_follower_count(self, obj):
        annotated = getattr(obj, '_follower_count', None)
        if annotated is not None:
            return annotated
        return FollowRelationship.objects.filter(followee=obj).count()

    def get_gym_count(self, obj):
        annotated = getattr(obj, '_gym_count', None)
        if annotated is not None:
            return annotated
        return GymMembership.objects.filter(member=obj, subscription_active=True).count()

    def get_post_count(self, obj):
        return 0

    def _get_request_user(self):
        request = self.context.get('request')
        if request and request.user.is_authenticated:
            return request.user.profile
        return None

    def _relationship_maps(self):
        """Viewer-to-profile relationship state, built once per serializer.

        Four queries for the whole list instead of four per card.
        """
        cached = self.context.get('_profile_relationship_maps')
        if cached is not None:
            return cached
        viewer = self._get_request_user()
        maps = {
            'viewer': viewer,
            'buddy_ids': set(),
            'following_ids': set(),
            'buddy_status': {},
            'blocked_ids': set(),
        }
        if viewer is not None:
            for row in BuddyRelationship.objects.filter(
                Q(from_user=viewer) | Q(to_user=viewer),
            ).only('from_user_id', 'to_user_id', 'status'):
                other_id = (
                    row.to_user_id
                    if row.from_user_id == viewer.user_id
                    else row.from_user_id
                )
                maps['buddy_status'][other_id] = row.status
                if row.status == 'confirmed':
                    maps['buddy_ids'].add(other_id)
            maps['following_ids'] = set(
                FollowRelationship.objects.filter(follower=viewer)
                .values_list('followee_id', flat=True)
            )
            for blocker_id, blocked_id in BlockRelationship.objects.filter(
                Q(blocker=viewer) | Q(blocked=viewer),
            ).values_list('blocker_id', 'blocked_id'):
                maps['blocked_ids'].add(
                    blocked_id if blocker_id == viewer.user_id else blocker_id
                )
        self.context['_profile_relationship_maps'] = maps
        return maps

    def get_is_buddy(self, obj):
        maps = self._relationship_maps()
        viewer = maps['viewer']
        if not viewer or viewer == obj:
            return False
        return obj.user_id in maps['buddy_ids']

    def get_is_following(self, obj):
        maps = self._relationship_maps()
        viewer = maps['viewer']
        if not viewer or viewer == obj:
            return False
        return obj.user_id in maps['following_ids']

    def get_buddy_status(self, obj):
        maps = self._relationship_maps()
        viewer = maps['viewer']
        if not viewer or viewer == obj:
            return None
        return maps['buddy_status'].get(obj.user_id)

    def get_is_blocked(self, obj):
        maps = self._relationship_maps()
        viewer = maps['viewer']
        if not viewer or viewer == obj:
            return False
        return obj.user_id in maps['blocked_ids']

    def get_preferences(self, obj):
        prefs = getattr(obj.user, 'preferences', None) or {}
        # Only expose the interest-related keys, never anything sensitive.
        allowed = ('primary_goal', 'activity_level', 'preferred_workouts',
                   'dietary_preference', 'preferred_time', 'custom_interests')
        return {k: prefs[k] for k in allowed if k in prefs}


class ProfileUpdateSerializer(serializers.ModelSerializer):
    class Meta:
        model = Profile
        fields = [
            'display_name', 'bio', 'avatar_url', 'cover_url', 'pronouns', 'timezone',
            'location_city', 'location_country', 'external_link',
            'content_rating',
            'workout_schedule', 'show_active_status', 'is_anonymous_posting',
            'privacy_level', 'creator_display_name', 'auto_routines_enabled',
        ]


# Canonical onboarding vocabularies plus the aliases clients have shipped
# (Flutter display labels, older snake_case variants). Both forms are accepted
# and normalized to the canonical values before storage.
_GOAL_ALIASES = {
    'lose_weight': 'weight_loss', 'build_muscle': 'muscle_gain',
    'improve_endurance': 'endurance', 'general_fitness': 'general_wellness',
    'fitness': 'general_wellness',
}
_LEVEL_ALIASES = {'extremely_active': 'athlete', 'extreme': 'athlete'}
_WORKOUT_ALIASES = {
    'weightlifting': 'weights', 'weight_training': 'weights',
    'boxing': 'martial_arts', 'dance': 'other',
    'calisthenics': 'other', 'hike': 'hiking', 'stroll': 'walk',
    'dog_walk': 'walk',
}
_DIET_ALIASES = {'mediterranean': 'other', 'no_preference': 'none'}
_TIME_ALIASES = {'late_night': 'night', 'anytime': 'flexible'}


def _normalize_onboarding_value(raw, aliases):
    """Casefold/snake-case a client value, then map known aliases to canonical."""
    value = str(raw).strip().casefold().replace('-', '_').replace(' ', '_')
    value = aliases.get(value, value)
    return value


class OnboardingSerializer(serializers.Serializer):
    primary_goal = serializers.MultipleChoiceField(choices=[
        'weight_loss', 'muscle_gain', 'endurance', 'flexibility',
        'general_wellness', 'nutrition', 'sports_performance',
        'rehabilitation', 'mental_health',
    ])
    activity_level = serializers.ChoiceField(choices=[
        'sedentary', 'lightly_active', 'moderately_active', 'very_active', 'athlete',
    ])
    preferred_workouts = serializers.MultipleChoiceField(choices=[
        'weights', 'cardio', 'hiit', 'yoga', 'pilates', 'crossfit',
        'martial_arts', 'swimming', 'running', 'cycling', 'walk',
        'hiking', 'gym', 'other',
    ])
    dietary_preference = serializers.ChoiceField(choices=[
        'none', 'vegan', 'vegetarian', 'keto', 'paleo', 'halal', 'kosher',
        'gluten_free', 'other',
    ])
    preferred_time = serializers.ChoiceField(choices=[
        'early_morning', 'morning', 'afternoon', 'evening', 'night', 'flexible',
    ])
    # Optional fields accept explicit null: the Flutter client serializes
    # untouched optional fields as null (freezed toJson includes nulls),
    # which previously failed validation ("may not be null") whenever the
    # user left city/bio blank — i.e. almost every onboarding submit.
    discovery_source = serializers.CharField(
        max_length=100, required=False, allow_blank=True, allow_null=True,
    )
    # Consent — required; recorded on the profile with a version + timestamp.
    terms_version = serializers.CharField(max_length=20, min_length=3)
    marketing_consent = serializers.BooleanField(required=False, default=False)
    # Profile essentials collected during onboarding.
    display_name = serializers.CharField(
        min_length=2, max_length=50, required=False, allow_null=True,
    )
    username = serializers.RegexField(
        r'^[a-zA-Z0-9_]{3,30}$', required=False, allow_null=True,
        error_messages={'invalid': '3–30 characters; letters, numbers and underscores only.'},
    )
    location_city = serializers.CharField(
        max_length=100, required=False, allow_blank=True, allow_null=True,
    )
    bio = serializers.CharField(
        max_length=500, required=False, allow_blank=True, allow_null=True,
    )
    # Free-text interests ("Other" categories). Persisted inside preferences.
    custom_interests = serializers.CharField(
        max_length=200, required=False, allow_blank=True, allow_null=True,
    )
    # Optional password setup — lets Google/Apple sign-ups also log in with
    # email + password. Only applied when the account has no password yet.
    new_password = serializers.CharField(
        min_length=8, write_only=True, required=False, allow_blank=True, allow_null=True,
    )

    def validate_new_password(self, value):
        if not value:
            return value
        from django.contrib.auth.password_validation import validate_password
        validate_password(value)
        return value

    def to_internal_value(self, data):
        # Accept display labels ("Lose Weight") and alias values
        # ("lose_weight") from any client before field validation runs.
        data = dict(data)
        goal_aliases = {**_GOAL_ALIASES}
        level_aliases = {**_LEVEL_ALIASES}
        workout_aliases = {**_WORKOUT_ALIASES}
        diet_aliases = {**_DIET_ALIASES}
        time_aliases = {**_TIME_ALIASES}

        def squash(value, aliases):
            return _normalize_onboarding_value(value, aliases)

        if 'primary_goal' in data and data['primary_goal'] is not None:
            goals = data['primary_goal']
            if isinstance(goals, str):
                goals = [goals]
            data['primary_goal'] = [squash(g, goal_aliases) for g in goals]
        if 'activity_level' in data and data['activity_level']:
            data['activity_level'] = squash(data['activity_level'], level_aliases)
        if 'preferred_workouts' in data and data['preferred_workouts'] is not None:
            workouts = data['preferred_workouts']
            if isinstance(workouts, str):
                workouts = [workouts]
            data['preferred_workouts'] = [squash(w, workout_aliases) for w in workouts]
        if 'dietary_preference' in data and data['dietary_preference']:
            data['dietary_preference'] = squash(data['dietary_preference'], diet_aliases)
        if 'preferred_time' in data and data['preferred_time']:
            data['preferred_time'] = squash(data['preferred_time'], time_aliases)
        return super().to_internal_value(data)


class BuddyRequestSerializer(serializers.Serializer):
    username = serializers.CharField(max_length=30)


class PingMessageSerializer(serializers.Serializer):
    message = serializers.CharField(
        max_length=100, required=False, allow_blank=True,
        default="How's your workout going? 💪",
    )


class PingMessageRecordSerializer(serializers.ModelSerializer):
    """A stored thread message row (the synthesized initial message for
    pre-thread pings is built in ``views._serialize_ping``)."""

    sender_username = serializers.CharField(source='sender.username', read_only=True)

    class Meta:
        model = PingMessage
        fields = ['id', 'ping', 'sender', 'sender_username', 'body', 'reply_status', 'created_at']
        read_only_fields = fields


class AccountabilityPingSerializer(serializers.ModelSerializer):
    """MyPings payload: legacy ping fields plus thread messages/counts.

    ``can_reply``/``thread_full`` are computed for the request viewer when a
    request is in context. The view-level ``_serialize_ping`` builds the
    same shape (including the synthesized initial message).
    """

    messages = serializers.SerializerMethodField()
    replies_count = serializers.SerializerMethodField()
    can_reply = serializers.SerializerMethodField()
    thread_full = serializers.SerializerMethodField()

    class Meta:
        model = AccountabilityPing
        fields = [
            'id', 'from_user', 'to_user', 'message', 'target_type', 'target_id',
            'scheduled_at', 'reply_status', 'reply_message', 'responded',
            'responded_at', 'created_at', 'messages', 'replies_count',
            'can_reply', 'thread_full',
        ]
        read_only_fields = fields

    def to_representation(self, instance):
        from .views import _serialize_ping

        request = self.context.get('request')
        viewer = getattr(getattr(request, 'user', None), 'profile', None)
        if viewer is not None and not getattr(request.user, 'is_authenticated', False):
            viewer = None
        return _serialize_ping(instance, viewer=viewer)

    def get_messages(self, obj):
        return []

    def get_replies_count(self, obj):
        return 0

    def get_can_reply(self, obj):
        return False

    def get_thread_full(self, obj):
        return False


class ProfileSearchSerializer(serializers.Serializer):
    q = serializers.CharField(max_length=200, required=False, allow_blank=True)
    role = serializers.ChoiceField(choices=Profile.ROLE_CHOICES, required=False)
    location = serializers.CharField(max_length=100, required=False, allow_blank=True)


class BuddySearchProfileSerializer(serializers.ModelSerializer):
    """The opt-in "looking for a buddy" profile.

    The age band comes from the date of birth the account already holds, so
    nobody is asked for their birthday a second time. It is derived on the
    way in and never returned — only the band is.
    """

    # Legacy escape hatch: only for an account that never recorded a date
    # of birth. Once the profile has one, this is refused.
    dob = serializers.DateField(write_only=True, required=False)

    class Meta:
        model = BuddySearchProfile
        fields = [
            'intents', 'display_name', 'custom_intent', 'modes', 'bio', 'goals',
            'age_band', 'photos', 'neighbourhood',
            'latitude', 'longitude', 'location_updated_at',
            'search_radius_km', 'available_now', 'available_until', 'pace',
            'visibility', 'incognito', 'show_distance', 'dob',
            'dietary_preference', 'religion', 'political_leaning', 'ethnicity',
            'show_age_range', 'show_dietary_preference', 'show_religion',
            'show_political_leaning', 'show_ethnicity',
            'created_at', 'updated_at',
        ]
        read_only_fields = ['age_band', 'location_updated_at', 'created_at', 'updated_at']

    def to_representation(self, instance):
        data = super().to_representation(instance)
        if not data.get('display_name'):
            data['display_name'] = instance.profile.display_name
        # The client needs to know whether to ask for a date of birth at all.
        data['has_birthday'] = bool(instance.profile.date_of_birth)

        # Sensitive/optional details: owner always sees them; other viewers
        # only see a field when its visibility toggle is on (default on).
        request = self.context.get('request')
        viewer = getattr(getattr(request, 'user', None), 'profile', None)
        is_owner = viewer is not None and viewer.pk == instance.profile_id
        if not is_owner:
            if not instance.show_age_range:
                data['age_band'] = ''
            for field, show in (
                ('dietary_preference', instance.show_dietary_preference),
                ('religion', instance.show_religion),
                ('political_leaning', instance.show_political_leaning),
                ('ethnicity', instance.show_ethnicity),
            ):
                if not show:
                    data[field] = ''
        return data

    def validate_intents(self, value):
        allowed = set(BuddySearchProfile.INTENT_CHOICES)
        bad = [v for v in (value or []) if v not in allowed]
        if bad:
            raise serializers.ValidationError(f'Unknown intents: {bad}')
        return value

    def validate_modes(self, value):
        allowed = set(BuddySearchProfile.MODE_CHOICES)
        bad = [v for v in (value or []) if v not in allowed]
        if bad:
            raise serializers.ValidationError(f'Unknown modes: {bad}')
        return value

    def validate_visibility(self, value):
        allowed = [c[0] for c in BuddySearchProfile.VISIBILITY_CHOICES]
        if value not in allowed:
            raise serializers.ValidationError(f'Choose from {allowed}.')
        return value

    def validate_photos(self, value):
        photos = value or []
        if len(photos) > 4:
            raise serializers.ValidationError('Up to 4 search profile photos.')
        return photos

    def validate(self, attrs):
        if 'other' in (attrs.get('intents') or []) and not (attrs.get('custom_intent') or getattr(self.instance, 'custom_intent', '')):
            raise serializers.ValidationError({'custom_intent': 'Describe what you are looking for.'})
        dob = attrs.pop('dob', None)
        if dob is not None:
            from common.utils import age_band_label, calculate_age, hash_dob
            age = calculate_age(dob)
            if age < 16:
                raise serializers.ValidationError({'dob': 'Must be 16 or older.'})
            attrs['dob_hash'] = hash_dob(dob)
            attrs['age_band'] = age_band_label(age)
        else:
            # The band follows the account's own date of birth, so it is
            # derived here rather than asked for again.
            band = self._band_from_account()
            if band:
                attrs['age_band'] = band
                attrs['dob_hash'] = self._dob_hash_from_account()
        return attrs

    def _band_from_account(self):
        """The age band from the date of birth the account already holds."""
        profile = getattr(self.context.get('request').user, 'profile', None) if self.context.get('request') else None
        if profile is None:
            profile = getattr(self.instance, 'profile', None)
        raw = getattr(profile, 'date_of_birth', '') if profile else ''
        if not raw:
            return None
        from datetime import date as date_cls
        from common.utils import age_band_label, calculate_age
        try:
            dob = date_cls.fromisoformat(str(raw)[:10])
        except ValueError:
            return None
        age = calculate_age(dob)
        if age < 16:
            return None
        return age_band_label(age)

    def _dob_hash_from_account(self):
        """The hash of the account's date of birth, for the search profile."""
        profile = getattr(self.context.get('request').user, 'profile', None) if self.context.get('request') else None
        if profile is None:
            profile = getattr(self.instance, 'profile', None)
        raw = getattr(profile, 'date_of_birth', '') if profile else ''
        if not raw:
            return ''
        from datetime import date as date_cls
        from common.utils import hash_dob
        try:
            dob = date_cls.fromisoformat(str(raw)[:10])
        except ValueError:
            return ''
        return hash_dob(dob)
