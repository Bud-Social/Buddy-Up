from rest_framework import serializers
from collections import Counter
from django.db.models import Count, Prefetch, Q
from common.utils import absolute_media_url
from .models import (
    Post, FeedPost, GymPost, Comment, Reaction, Save, Poll, PollOption,
    PollVote, Draft, PostMedia, PostRepost, Sound,
)
from apps.gyms.models import Gym
from common.age_gating import CONTENT_RATING_CHOICES

CONTENT_RATING_CHOICES_VALUES = {value for value, _label in CONTENT_RATING_CHOICES}

LEGACY_REACTION_EMOJI_MAP = {
    'pump': '💪',
    'fire': '🔥',
    'respect': '🤝',
    'grind': '😤',
    'lets_go': '🏋️',
    'haha': '😂',
    'too_hard': '💀',
    'heart': '❤️',
    'love': '❤️',
    'clap': '👏',
    'applause': '👏',
    'muscle': '💪',
    'strength': '💪',
}


def normalize_reaction(key):
    """Map legacy short-name reactions to emoji glyphs; pass through actual emoji."""
    if not key:
        return key
    return LEGACY_REACTION_EMOJI_MAP.get(key, key)


def _staffed_gym_ids(profile):
    """Gyms where this profile holds a staff role — the gym-identity actors."""
    if profile is None:
        return []
    try:
        from apps.gyms.models import GymMembership
        return list(
            GymMembership.objects.filter(
                member=profile,
                role__in=['owner', 'co_owner', 'moderator'],
                subscription_active=True,
            ).values_list('gym_id', flat=True)
        )
    except Exception:  # noqa: BLE001
        return []


def _viewer_context(request):
    """Viewer ids used by post serialization, computed once per request.

    Before this cache, every post re-ran the staffed-gym and following
    lookups. On a 20-post page that was 40 extra queries before the first
    reaction/save check.
    """
    if request is None:
        return {'viewer': None, 'staffed_gym_ids': set(), 'followed_ids': set()}
    cached = getattr(request, '_feed_viewer_ctx', None)
    if cached is not None:
        return cached
    viewer = None
    try:
        if request.user.is_authenticated:
            viewer = request.user.profile
    except Exception:  # noqa: BLE001
        viewer = None
    ctx = {
        'viewer': viewer,
        'staffed_gym_ids': set(_staffed_gym_ids(viewer)) if viewer else set(),
        'followed_ids': set(
            viewer.following.values_list('followee_id', flat=True)
        ) if viewer else set(),
    }
    request._feed_viewer_ctx = ctx
    return ctx


def optimize_post_queryset(queryset, request):
    """Attach the counts and viewer rows a post page needs in bulk.

    One annotated query plus a fixed number of prefetches replaces the
    per-post counts, save/repost checks, reaction scan, reposter ribbon and
    media lookups that made the feed serializer O(posts) in queries.
    """
    ctx = _viewer_context(request)
    queryset = queryset.select_related(
        'author', 'gym_tag', 'gym', 'poll',
        'source_activity', 'source_workout', 'source_countdown',
        'source_routine', 'source_live',
    ).prefetch_related(
        'media__sound',
        Prefetch(
            'poll__options',
            queryset=PollOption.objects.annotate(
                _vote_count=Count('votes', distinct=True),
            ),
            to_attr='_poll_options',
        ),
        'reactions',
    ).annotate(
        _comment_count=Count('comments', distinct=True),
        _repost_count=Count(
            'reposts', filter=Q(reposts__is_deleted=False), distinct=True,
        ),
        _save_count=Count('saves', distinct=True),
    )
    viewer = ctx['viewer']
    if viewer is not None:
        staffed = ctx['staffed_gym_ids']
        followed = ctx['followed_ids']
        queryset = queryset.prefetch_related(
            Prefetch(
                'poll__votes',
                queryset=PollVote.objects.filter(voter=viewer),
                to_attr='_viewer_poll_votes',
            ),
            Prefetch(
                'saves',
                queryset=Save.objects.filter(
                    Q(user=viewer) | Q(gym_id__in=staffed),
                ),
                to_attr='_viewer_saves',
            ),
            Prefetch(
                'reposts',
                queryset=PostRepost.objects.filter(is_deleted=False).filter(
                    Q(profile=viewer) | Q(gym_id__in=staffed),
                ),
                to_attr='_viewer_reposts',
            ),
            Prefetch(
                'reposts',
                queryset=PostRepost.objects.filter(
                    is_deleted=False, profile_id__in=followed,
                ).select_related('profile', 'gym'),
                to_attr='_followed_reposts',
            ),
            Prefetch(
                'reposts',
                queryset=PostRepost.objects.filter(
                    is_deleted=False,
                ).select_related('profile', 'gym'),
                to_attr='_reposters',
            ),
        )
    return queryset


class PollOptionSerializer(serializers.ModelSerializer):
    vote_count = serializers.SerializerMethodField()
    user_voted = serializers.SerializerMethodField()

    class Meta:
        model = PollOption
        fields = ['id', 'text', 'order', 'vote_count', 'user_voted']

    def get_vote_count(self, obj):
        annotated = getattr(obj, '_vote_count', None)
        if annotated is not None:
            return annotated
        return obj.votes.count()

    def get_user_voted(self, obj):
        voted_ids = self.context.get('voted_option_ids')
        if voted_ids is not None:
            return obj.id in voted_ids
        request = self.context.get('request')
        if not (request and request.user.is_authenticated):
            return False
        return obj.votes.filter(voter=request.user.profile).exists()


class PollSerializer(serializers.ModelSerializer):
    options = serializers.SerializerMethodField()
    total_votes = serializers.SerializerMethodField()
    is_closed = serializers.ReadOnlyField()
    user_voted_option_ids = serializers.SerializerMethodField()

    class Meta:
        model = Poll
        fields = ['id', 'question', 'closes_at', 'allow_multiple', 'min_selections',
                  'max_selections', 'total_votes', 'is_closed', 'options', 'user_voted_option_ids']

    def get_options(self, obj):
        options = getattr(obj, '_poll_options', None)
        if options is None:
            options = obj.options.all()
        context = {**self.context, 'voted_option_ids': set(self.get_user_voted_option_ids(obj))}
        return PollOptionSerializer(options, many=True, context=context).data

    def get_total_votes(self, obj):
        annotated = getattr(obj, '_total_votes', None)
        if annotated is not None:
            return annotated
        return obj.votes.count()

    def get_user_voted_option_ids(self, obj):
        request = self.context.get('request')
        if not (request and request.user.is_authenticated):
            return []
        votes = getattr(obj, '_viewer_poll_votes', None)
        if votes is not None:
            return [vote.option_id for vote in votes]
        return list(obj.votes.filter(voter=request.user.profile).values_list('option_id', flat=True))


class CommentSerializer(serializers.ModelSerializer):
    author_data = serializers.SerializerMethodField()
    gym_data = serializers.SerializerMethodField()
    reply_count = serializers.SerializerMethodField()
    reaction_counts = serializers.SerializerMethodField()
    user_reaction = serializers.SerializerMethodField()

    class Meta:
        model = Comment
        fields = ['id', 'post_id', 'author_id', 'author_data', 'gym_data', 'body', 'media_type',
                   'media_url', 'sticker_pack', 'parent_id',
                   'is_anonymous', 'reply_count', 'reaction_counts', 'user_reaction',
                   'created_at', 'updated_at']
        read_only_fields = ['id', 'author_id', 'created_at', 'updated_at']

    def get_gym_data(self, obj):
        if obj.gym_id is None:
            return None
        gym = obj.gym
        request = self.context.get('request')
        logo = absolute_media_url(request, getattr(gym, 'logo_url', '') or '')
        return {'id': str(gym.id), 'name': gym.name, 'handle': gym.handle, 'logo_url': logo,
                'is_verified': gym.is_verified, 'tier': gym.tier}

    def get_author_data(self, obj):
        if obj.is_anonymous:
            return {'display_name': 'Anonymous BuddyUp Fit Member', 'username': '', 'avatar_url': ''}
        # Human author always wins; a gym-acted comment carries the gym in
        # ``gym_data`` (see get_gym_data) so cards can show "via <gym>".
        request = self.context.get('request')
        ctx = _viewer_context(request)
        data = {
            'user_id': str(obj.author.user_id),
            'username': obj.author.username,
            'display_name': obj.author.display_name,
            'avatar_url': absolute_media_url(request, obj.author.avatar_url),
            'verification_status': obj.author.verification_status,
            'followed_by_viewer': obj.author.pk in ctx['followed_ids'],
        }
        if obj.gym_id is not None:
            data['gym_context'] = {
                'id': str(obj.gym_id),
                'name': obj.gym.name,
                'handle': obj.gym.handle,
                'is_verified': obj.gym.is_verified,
                'tier': obj.gym.tier,
            }
            data['is_gym'] = False
        return data

    def get_reply_count(self, obj):
        return obj.replies.count()

    def get_reaction_counts(self, obj):
        counts = Counter(obj.reactions.values_list('reaction_type', flat=True))
        normalized = {}
        for key, value in counts.items():
            normalized[normalize_reaction(key)] = normalized.get(normalize_reaction(key), 0) + value
        return normalized

    def get_user_reaction(self, obj):
        request = self.context.get('request')
        if not (request and request.user.is_authenticated):
            return None
        gym_ids = _staffed_gym_ids(request.user.profile)
        reaction = obj.reactions.filter(
            Q(author=request.user.profile) | Q(gym_id__in=gym_ids)
        ).first()
        return normalize_reaction(reaction.reaction_type) if reaction else None


class PostMediaSerializer(serializers.ModelSerializer):
    """Structured media row (Bud Press). Read-only; managed via create/media[]."""
    sound_audio_url = serializers.SerializerMethodField()

    class Meta:
        model = PostMedia
        fields = [
            'id', 'post', 'order', 'media_type', 'url', 'poster_url',
            'width', 'height', 'duration_ms', 'trim_start_ms', 'trim_end_ms',
            'sound', 'sound_volume', 'sound_audio_url', 'captions', 'captions_vtt', 'edit_meta', 'alt_text',
            'created_at', 'updated_at',
        ]
        read_only_fields = fields

    def get_sound_audio_url(self, obj):
        return obj.sound.audio_url if obj.sound_id and obj.sound else None


class PostSerializer(serializers.ModelSerializer):
    author_data = serializers.SerializerMethodField()
    reaction_counts = serializers.SerializerMethodField()
    user_reaction = serializers.SerializerMethodField()
    comment_count = serializers.SerializerMethodField()
    repost_count = serializers.SerializerMethodField()
    save_count = serializers.SerializerMethodField()
    is_saved = serializers.SerializerMethodField()
    is_reposted_by_me = serializers.SerializerMethodField()
    is_repost = serializers.SerializerMethodField()
    original_post_data = serializers.SerializerMethodField()
    poll = serializers.SerializerMethodField()
    gym_tag_name = serializers.SerializerMethodField()
    gym_id = serializers.PrimaryKeyRelatedField(read_only=True)
    gym_data = serializers.SerializerMethodField()
    reposters = serializers.SerializerMethodField()
    media = PostMediaSerializer(many=True, read_only=True)
    # ``workout_log_data`` is refreshed live from the linked source when the
    # post has one (see get_workout_log_data); the raw snapshot is never
    # mutated. source_kind/source_id/is_live say which source, if any, a
    # client can expect those fresh values to keep coming from.
    workout_log_data = serializers.SerializerMethodField()
    source_kind = serializers.SerializerMethodField()
    source_id = serializers.SerializerMethodField()
    is_live = serializers.SerializerMethodField()

    class Meta:
        model = Post
        fields = [
        'id', 'post_type', 'body', 'is_anonymous', 'gym_tag_id', 'gym_tag_name',
        'gym_id', 'gym_data',
        'visibility',
        'location_label', 'location_lat', 'location_lng', 'workout_log_data',
        'source_kind', 'source_id', 'is_live',
        'media_urls', 'media', 'tags', 'view_count', 'share_count', 'moderation_status',
        'content_rating', 'comments_disabled',
        'author_data', 'reaction_counts', 'user_reaction',
        'comment_count', 'repost_count', 'save_count', 'is_saved', 'is_reposted_by_me', 'is_repost', 'original_post_data', 'is_pinned',
        'poll', 'reposters', 'created_at', 'updated_at',
        'ai_analysis',
        ]
        read_only_fields = ['id', 'view_count', 'share_count', 'moderation_status', 'ai_analysis', 'created_at', 'updated_at']

    def get_author_data(self, obj):
        if obj.is_anonymous:
            return {'display_name': 'Anonymous BuddyUp Fit Member', 'username': '', 'avatar_url': ''}
        # Human author always wins. Posting "as the gym" is recorded on
        # ``gym``/``gym_data`` and surfaced via ``gym_context`` so a card
        # reads "Sam · via Karura Gym" instead of erasing Sam.
        request = self.context.get('request')
        ctx = _viewer_context(request)
        data = {
            'user_id': str(obj.author.user_id),
            'username': obj.author.username,
            'display_name': obj.author.display_name,
            'avatar_url': absolute_media_url(request, obj.author.avatar_url),
            'verification_status': obj.author.verification_status,
            'followed_by_viewer': obj.author.pk in ctx['followed_ids'],
            'is_verified': obj.author.verification_status != 'none',
            'is_gym': False,
        }
        if obj.gym_id is not None:
            data['gym_context'] = {
                'id': str(obj.gym_id),
                'name': obj.gym.name,
                'handle': obj.gym.handle,
                'is_verified': obj.gym.is_verified,
                'tier': obj.gym.tier,
            }
        return data

    def get_reaction_counts(self, obj):
        if 'reactions' in getattr(obj, '_prefetched_objects_cache', {}):
            keys = [reaction.reaction_type for reaction in obj.reactions.all()]
        else:
            keys = obj.reactions.values_list('reaction_type', flat=True)
        counts = Counter(keys)
        normalized = {}
        for key, value in counts.items():
            normalized[normalize_reaction(key)] = normalized.get(normalize_reaction(key), 0) + value
        return normalized

    def get_user_reaction(self, obj):
        ctx = _viewer_context(self.context.get('request'))
        viewer = ctx['viewer']
        if viewer is None:
            return None
        for reaction in obj.reactions.all():
            if reaction.author_id == viewer.user_id:
                return normalize_reaction(reaction.reaction_type)
            if reaction.gym_id and reaction.gym_id in ctx['staffed_gym_ids']:
                return normalize_reaction(reaction.reaction_type)
        return None

    def get_comment_count(self, obj):
        annotated = getattr(obj, '_comment_count', None)
        if annotated is not None:
            return annotated
        return obj.comments.count()

    def get_repost_count(self, obj):
        """Count the PostRepost log rows (reposts are post properties)."""
        annotated = getattr(obj, '_repost_count', None)
        if annotated is not None:
            return annotated
        return obj.reposts.filter(is_deleted=False).count()

    def get_save_count(self, obj):
        annotated = getattr(obj, '_save_count', None)
        if annotated is not None:
            return annotated
        return obj.saves.count()

    def get_is_saved(self, obj):
        ctx = _viewer_context(self.context.get('request'))
        if ctx['viewer'] is None:
            return False
        prefetched = getattr(obj, '_viewer_saves', None)
        if prefetched is not None:
            return bool(prefetched)
        return obj.saves.filter(
            Q(user=ctx['viewer']) | Q(gym_id__in=ctx['staffed_gym_ids']),
        ).exists()

    def get_is_reposted_by_me(self, obj):
        ctx = _viewer_context(self.context.get('request'))
        if ctx['viewer'] is None:
            return False
        prefetched = getattr(obj, '_viewer_reposts', None)
        if prefetched is not None:
            return bool(prefetched)
        return obj.reposts.filter(
            Q(profile=ctx['viewer']) | Q(gym_id__in=ctx['staffed_gym_ids']),
            is_deleted=False,
        ).exists()

    def get_is_repost(self, obj):
        """True when the viewer follows anyone who reposted this post."""
        ctx = _viewer_context(self.context.get('request'))
        if ctx['viewer'] is None:
            return False
        prefetched = getattr(obj, '_followed_reposts', None)
        if prefetched is not None:
            return bool(prefetched)
        return obj.reposts.filter(
            is_deleted=False, profile_id__in=ctx['followed_ids'],
        ).exists()

    def get_original_post_data(self, obj):
        """Original post data when this post appears as a repost in the feed."""
        if not self.get_is_repost(obj):
            return None
        return {
            'id': str(obj.id),
            'repost_count': self.get_repost_count(obj),
            'comment_count': self.get_comment_count(obj),
        }

    def get_poll(self, obj):
        if hasattr(obj, 'poll'):
            return PollSerializer(obj.poll, context=self.context).data
        return None

    def get_gym_tag_name(self, obj):
        return obj.gym_tag.name if obj.gym_tag else None

    def get_gym_data(self, obj):
        if obj.gym_id is None:
            return None
        gym = obj.gym
        return {
            'id': str(gym.id),
            'name': gym.name,
            'handle': gym.handle,
            'logo_url': gym.logo_url,
            'is_verified': gym.is_verified,
            'tier': gym.tier,
        }

    # -- Live source refresh -------------------------------------------------
    # A post published from a share draft carries a snapshot in
    # ``workout_log_data`` plus FK links to the thing it was shared from.
    # The snapshot is what the card showed on day one; the links are what
    # let it keep moving. Fresh values win over snapshot keys with the same
    # name, and every other snapshot key is kept, so older clients reading
    # e.g. ``count``/``countdown_reason`` keep working.

    _SOURCE_KIND_FKS = [
        ('countdown', 'source_countdown_id'),
        ('routine', 'source_routine_id'),
        ('activity', 'source_activity_id'),
        ('workout', 'source_workout_id'),
        ('live', 'source_live_id'),
    ]

    def _snapshot(self, obj):
        data = getattr(obj, 'workout_log_data', None)
        return dict(data) if isinstance(data, dict) else {}

    def _source_fk_id(self, obj, kind):
        field = dict(self._SOURCE_KIND_FKS).get(kind)
        return getattr(obj, field, None) if field else None

    def get_source_kind(self, obj):
        kind = (getattr(obj, 'source_kind', '') or '').strip()
        if kind:
            return kind
        for candidate, field in self._SOURCE_KIND_FKS:
            if getattr(obj, field, None):
                return candidate
        return self._snapshot(obj).get('source_kind', '') or ''

    def get_source_id(self, obj):
        kind = (getattr(obj, 'source_kind', '') or '').strip()
        source_id = self._source_fk_id(obj, kind) if kind else None
        if source_id:
            return str(source_id)
        for _candidate, field in self._SOURCE_KIND_FKS:
            source_id = getattr(obj, field, None)
            if source_id:
                return str(source_id)
        snapshot = self._snapshot(obj)
        for key in ('source_id', 'countdown_id', 'routine_id', 'id'):
            if snapshot.get(key):
                return str(snapshot[key])
        return None

    def get_is_live(self, obj):
        return any(
            getattr(obj, field, None) for _kind, field in self._SOURCE_KIND_FKS
        )

    def get_workout_log_data(self, obj):
        snapshot = self._snapshot(obj)
        if obj.source_countdown_id:
            try:
                countdown = obj.source_countdown
            except Exception:  # noqa: BLE001 — a broken link must not break the feed
                countdown = None
            if countdown is not None:
                snapshot.update({
                    'current_count': countdown.current_count,
                    'target_count': countdown.target_count,
                    'streak': countdown.current_count,
                    'elapsed_units': countdown.elapsed_units,
                    'days_since_start': countdown.days_since_start,
                    'unit': countdown.unit,
                    'display_reason': countdown.display_reason,
                    'checkin_count': countdown.events.filter(
                        event_type__in=('checkin', 'auto_advance'),
                    ).count(),
                    'resets_count': countdown.events.filter(event_type='reset').count(),
                    'highest_count': getattr(
                        countdown, 'highest_count', None,
                    ) if getattr(countdown, 'highest_count', None) is not None else countdown.current_count,
                })
        elif obj.source_routine_id:
            try:
                routine = obj.source_routine
            except Exception:  # noqa: BLE001
                routine = None
            if routine is not None:
                snapshot.update({
                    'streak': routine.streak,
                    'target': routine.target,
                    'unit': routine.unit,
                    'type': routine.type,
                    'checkin_count': routine.check_ins.count(),
                })
        elif obj.source_activity_id:
            try:
                from apps.analytics.views import _activity_metrics
                snapshot.update(_activity_metrics(obj.source_activity, source='share_draft'))
            except Exception:  # noqa: BLE001 — snapshot alone is still useful
                pass
        elif obj.source_workout_id:
            try:
                workout = obj.source_workout
                snapshot.update({
                    'source': 'share_draft',
                    'source_kind': 'workout',
                    'workout_type': workout.workout_type,
                    'exercise': workout.exercise,
                    'sets': workout.sets,
                    'reps': workout.reps,
                    'weight_kg': workout.weight_kg,
                    'duration_minutes': workout.duration_minutes,
                    'calories': workout.calories_burned,
                })
            except Exception:  # noqa: BLE001
                pass
        if self.get_is_live(obj):
            snapshot['source_kind'] = self.get_source_kind(obj) or snapshot.get('source_kind', '')
            snapshot['source_id'] = self.get_source_id(obj)
            snapshot['is_live'] = True
        return snapshot or None

    def get_reposters(self, obj):
        """Reposter ribbon, derived from PostRepost log rows on this post.

        The viewer's own repost is left out. The card draws the viewer's
        avatar separately as "you", so leaving it in the list would show
        them twice — once as themselves and once by name.
        """
        request = self.context.get('request')
        ctx = _viewer_context(request)
        if not self.get_repost_count(obj):
            return []
        viewer = ctx['viewer']
        followed_ids = ctx['followed_ids']
        prefetched = getattr(obj, '_reposters', None)
        if prefetched is not None:
            reposts = list(prefetched)
        else:
            reposts = list(
                obj.reposts.filter(is_deleted=False)
                .select_related('profile', 'gym')[:20]
            )
        if viewer is not None:
            # A profile's primary key is its user, so the repost row's
            # profile id is the user's id.
            reposts = [r for r in reposts if r.profile_id != viewer.user_id]
        reposts = reposts[:20]
        # TikTok-style attribution: accounts the viewer follows first.
        reposts.sort(key=lambda r: (r.profile_id not in followed_ids, r.created_at))
        rows = []
        for r in reposts:
            # The acting member is always the reposter; a gym-acted repost
            # additionally carries ``gym_context`` so the ribbon can say
            # "Sam · via Karura Gym" instead of erasing Sam behind the gym.
            row = {
                'user_id': str(r.profile.user_id),
                'username': r.profile.username,
                'display_name': r.profile.display_name,
                'avatar_url': absolute_media_url(request, r.profile.avatar_url),
                'followed_by_viewer': r.profile_id in followed_ids,
                'is_gym': False,
            }
            if r.gym_id is not None:
                row['gym_context'] = {
                    'id': str(r.gym_id),
                    'name': r.gym.name,
                    'handle': r.gym.handle,
                    'is_verified': r.gym.is_verified,
                    'tier': r.gym.tier,
                    'logo_url': absolute_media_url(
                        request, getattr(r.gym, 'logo_url', '') or ''
                    ),
                }
            rows.append(row)
        return rows


class CommentCreateSerializer(serializers.Serializer):
    # allow_null on the optional media fields: the Flutter client's
    # freezed toJson always emits media_url/sticker_pack keys (null for
    # text comments/replies), which previously 400'd every text reply
    # with "may not be null".
    body = serializers.CharField(
        max_length=500, required=False, allow_blank=True, allow_null=True, default='',
    )
    media_type = serializers.ChoiceField(
        choices=['text', 'image', 'gif', 'sticker', 'video', 'voice', 'audio'], default='text',
    )
    media_url = serializers.URLField(
        required=False, allow_blank=True, allow_null=True, default='',
    )
    sticker_pack = serializers.CharField(
        max_length=50, required=False, allow_blank=True, allow_null=True, default='',
    )
    parent_id = serializers.CharField(required=False, allow_null=True)
    is_anonymous = serializers.BooleanField(default=False)

    def validate(self, attrs):
        media_type = attrs.get('media_type', 'text')
        body = attrs.get('body') or ''
        media_url = attrs.get('media_url') or ''
        attrs['body'] = body
        attrs['media_url'] = media_url
        attrs['sticker_pack'] = attrs.get('sticker_pack') or ''
        if media_type == 'text' and not body.strip():
            raise serializers.ValidationError({
                'body': 'Text comments cannot be empty.'
            })
        if media_type in ('image', 'gif', 'video', 'voice', 'audio') and not media_url:
            raise serializers.ValidationError({
                'media_url': f'{media_type} comments require a media URL.'
            })
        if media_type == 'sticker' and not (media_url or body.strip()):
            raise serializers.ValidationError({
                'body': 'Sticker comments require a sticker.'
            })
        return attrs


class ReactionInputSerializer(serializers.Serializer):
    reaction_type = serializers.CharField(max_length=20, min_length=1)


class RepostSerializer(serializers.Serializer):
    quote_body = serializers.CharField(max_length=500, required=False, allow_blank=True, default='')


class SavePostSerializer(serializers.Serializer):
    collection = serializers.CharField(max_length=100, required=False, allow_blank=True, default='')


class PollCreateSerializer(serializers.Serializer):
    poll_question = serializers.CharField(max_length=300, required=False, allow_blank=True, default='')
    poll_options_json = serializers.CharField(required=False, allow_blank=True, default='[]')
    poll_closes_at = serializers.DateTimeField(required=False, allow_null=True)
    poll_allow_multiple = serializers.BooleanField(default=False)


class OptionVoteSerializer(serializers.Serializer):
    option_id = serializers.CharField(required=False, allow_null=True)
    option_ids = serializers.ListField(
        child=serializers.CharField(), required=False, default=list,
    )


class PostCreateSerializer(serializers.ModelSerializer):
    gym_tag = serializers.PrimaryKeyRelatedField(
        queryset=Gym.objects.all(), required=False, allow_null=True
    )
    # Posting as the gym (not just tagging it). Only gym staff may set this.
    gym = serializers.PrimaryKeyRelatedField(
        queryset=Gym.objects.all(), required=False, allow_null=True
    )
    comments_disabled = serializers.BooleanField(default=False, required=False)

    class Meta:
        model = Post
        fields = [
            'post_type', 'body', 'is_anonymous', 'gym_tag', 'gym', 'visibility',
            'location_label', 'location_lat', 'location_lng', 'workout_log_data',
            'media_urls', 'tags', 'content_rating', 'comments_disabled',
        ]

    def validate_body(self, value):
        max_length = 2200
        if len(value) > max_length:
            raise serializers.ValidationError(f'Body must be {max_length} characters or fewer.')
        return value

    def validate_content_rating(self, value):
        if value not in (CONTENT_RATING_CHOICES_VALUES):
            raise serializers.ValidationError('content_rating must be one of general/mature.')
        return value


class DraftSerializer(serializers.ModelSerializer):
    class Meta:
        model = Draft
        fields = [
            'id', 'post_type', 'body', 'visibility', 'gym_tag',
            'location_label', 'location_lat', 'location_lng',
            'media_urls', 'tags', 'poll_question',
            'poll_options', 'poll_allow_multiple', 'poll_min_selections',
            'poll_max_selections',
            'mentioned_user_ids', 'is_anonymous', 'created_at', 'updated_at',
        ]
        read_only_fields = ['id', 'created_at', 'updated_at']


class ReactionSerializer(serializers.ModelSerializer):
    class Meta:
        model = Reaction
        fields = ['post_id', 'comment_id', 'reaction_type']

    def validate(self, data):
        if not data.get('post_id') and not data.get('comment_id'):
            raise serializers.ValidationError('Must react to a post or comment.')
        return data


class SaveSerializer(serializers.ModelSerializer):
    class Meta:
        model = Save
        fields = ['post_id', 'collection']


class FeedPostSerializer(PostSerializer):
    class Meta(PostSerializer.Meta):
        model = FeedPost


class GymPostSerializer(PostSerializer):
    class Meta(PostSerializer.Meta):
        model = GymPost


class SoundSerializer(serializers.ModelSerializer):
    class Meta:
        model = Sound
        fields = [
            'id', 'name', 'artist', 'audio_url', 'duration_ms', 'source',
            'license', 'original_post', 'usage_count', 'is_active',
            'created_at', 'updated_at',
        ]
        read_only_fields = ['id', 'usage_count', 'is_active', 'created_at', 'updated_at']


class SoundCreateSerializer(serializers.Serializer):
    name = serializers.CharField(max_length=120)
    artist = serializers.CharField(max_length=120, required=False, allow_blank=True, default='')
    audio_url = serializers.URLField(required=False, allow_blank=True, default='')
    duration_ms = serializers.IntegerField(required=False, allow_null=True, min_value=0)
    original_post = serializers.PrimaryKeyRelatedField(
        queryset=Post.objects.all(), required=False, allow_null=True,
    )
