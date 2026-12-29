from django.conf import settings
from django.shortcuts import get_object_or_404
from django.db import IntegrityError, models as db_models, transaction
from django.utils import timezone
from django.core.cache import cache
import json
import logging

from rest_framework import views, permissions, status
from rest_framework.response import Response

from common.pagination import CursorPagination
from apps.moderation.visibility import hide_taken_down
# Safe at module scope: apps.moderation.visibility imports no models, only
# django.utils, so it cannot close an app-load cycle.
from common.age_gating import gate_mature_queryset, can_view_content
from apps.moderation.teen_safety import gate_for_teen
from .models import BuddyLive, LiveAttendee, LiveReplayView, LIVE_CATEGORIES
from .serializers import (
    BuddyLiveSerializer, CreateLiveSerializer, RandomDropRequestSerializer,
    LiveAttendeeSerializer, EndLiveInputSerializer, CoHostInputSerializer,
    RecordingChunkInputSerializer,
)
from .provider_service import get_live_credentials, generate_live_channel_id, livekit_credentials_usable
from .access import (
    can_access_live, has_live_admission, may_publish_media,
    replay_visibility_q, muted_host_ids,
)
from apps.profiles.models import Profile
from apps.wallet.models import ArtifactTransaction

logger = logging.getLogger(__name__)


def get_live_viewer_count(live_id):
    try:
        return cache.scard(f'live_viewers:{live_id}')
    except (AttributeError, TypeError):
        return 0


def broadcast_live_event(live_id, event_type, data=None):
    """Relay an event to everyone connected to a live room.

    Best-effort by design: a failed broadcast must never fail the request
    that triggered it (the push notification / REST response still stands).
    """
    try:
        from asgiref.sync import async_to_sync
        from channels.layers import get_channel_layer

        payload = dict(data or {})
        payload['type'] = event_type
        async_to_sync(get_channel_layer().group_send)(f'live_{live_id}', {
            'type': event_type,
            'data': payload,
        })
    except Exception:  # noqa: BLE001 - broadcast delivery is best-effort
        logger.exception('Could not broadcast %s for live %s', event_type, live_id)


def grant_livekit_speaker_permission(live, profile):
    """Update an already-connected speaker after a host approval."""
    if live.status != 'live':
        return False
    try:
        from asgiref.sync import async_to_sync
        from livekit import api as lk_api

        async def grant():
            url = getattr(settings, 'LIVEKIT_URL', '').replace('wss://', 'https://').replace('ws://', 'http://')
            lk = lk_api.LiveKitAPI(url, getattr(settings, 'LIVEKIT_API_KEY', ''), getattr(settings, 'LIVEKIT_API_SECRET', ''))
            try:
                sources = [lk_api.TrackSource.MICROPHONE]
                if live.media_mode != 'audio_only':
                    if live.media_mode in ('speaker_stage', 'everyone_av'):
                        sources.append(lk_api.TrackSource.CAMERA)
                    # Both call sites of this helper promote co-hosts, whose UI
                    # has a Share Screen button — keep those tracks publishable
                    # after the permission overwrite. Audio-only lives have no
                    # screen and no camera to share.
                    sources.append(lk_api.TrackSource.SCREEN_SHARE)
                    sources.append(lk_api.TrackSource.SCREEN_SHARE_AUDIO)
                await lk.room.update_participant(lk_api.UpdateParticipantRequest(
                    room=str(live.id),
                    identity=str(profile.user_id),
                    permission=lk_api.ParticipantPermission(
                        can_subscribe=True,
                        can_publish=True,
                        can_publish_data=True,
                        can_publish_sources=sources,
                    ),
                ))
            finally:
                await lk.aclose()

        async_to_sync(grant)()
        return True
    except Exception:  # noqa: BLE001 - rejoining issues a fresh scoped token
        logger.exception('Could not update LiveKit speaker permission for live %s', live.id)
        return False


class LiveCategoriesView(views.APIView):
    """GET /api/v1/lives/categories/ — canonical live categories for pickers."""

    permission_classes = [permissions.IsAuthenticatedOrReadOnly]

    def get(self, request):
        return Response({
            'success': True,
            'data': LIVE_CATEGORIES,
            'message': 'Live categories.',
            'errors': None,
            'pagination': None,
        })


class LiveBrowserView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        tab = request.query_params.get('tab', 'live')
        category = request.query_params.get('category', '')
        mine = request.query_params.get('mine') == '1'

        if tab == 'live':
            queryset = BuddyLive.objects.filter(status='live').order_by('-viewer_peak')
        elif tab == 'scheduled':
            queryset = BuddyLive.objects.filter(status='scheduled', scheduled_for__gte=timezone.now()).order_by('scheduled_for')
        elif tab == 'replays':
            queryset = BuddyLive.objects.filter(status='ended', replay_saved=True).order_by('-ended_at')
            queryset = queryset.filter(
                replay_visibility_q(request.user.profile),
            ).distinct()
            if mine:
                queryset = queryset.filter(
                    db_models.Q(host=request.user.profile) | db_models.Q(co_hosts=request.user.profile)
                ).distinct()
        elif tab == 'upcoming':
            queryset = BuddyLive.objects.filter(status='scheduled', scheduled_for__gte=timezone.now()).order_by('scheduled_for')
        else:
            queryset = BuddyLive.objects.filter(status='live').order_by('-viewer_peak')

        if category:
            queryset = queryset.filter(category=category)

        # Lives the viewer asked not to see again ("never recommend this host",
        # "not interested in this one").
        queryset = queryset.exclude(host_id__in=muted_host_ids(request.user.profile))
        if tab in ('live', 'upcoming', 'scheduled'):
            from .models import LiveNotInterested
            hidden_ids = LiveNotInterested.objects.filter(
                user=request.user.profile,
            ).values_list('live_id', flat=True)
            queryset = queryset.exclude(id__in=hidden_ids)

        # A taken-down live -- including its recording and replay -- must not sit
        # in the browser or replays tab. `status` is the broadcast lifecycle
        # (scheduled/live/ended) and deliberately not reused for moderation, so
        # the exclusion is explicit.
        queryset = hide_taken_down(
            queryset, 'lives.buddy_live', viewer=request.user,
        )[0]

        queryset = gate_mature_queryset(request, queryset)
        queryset = gate_for_teen(request, queryset, 'lives.buddylive')

        count = queryset.count()
        paginator = CursorPagination()
        page = paginator.paginate_queryset(queryset.select_related('host'), request)
        serializer = BuddyLiveSerializer(page, many=True, context={'request': request})

        return Response({
            'success': True,
            'data': serializer.data,
            'message': 'OK',
            'errors': None,
            'pagination': {
                'count': count,
                'next': paginator.get_next_link(),
                'previous': paginator.get_previous_link(),
            },
        })


class LiveDetailView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, live_id):
        live = get_object_or_404(
            BuddyLive.objects.select_related('host'),
            id=live_id,
        )
        if not can_view_content(request, live):
            return Response({
                'success': False, 'data': None,
                'message': 'Not found.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)
        live.viewer_count_cache = get_live_viewer_count(str(live.id))
        serializer = BuddyLiveSerializer(live, context={'request': request})
        data = dict(serializer.data)
        data['can_publish_media'] = may_publish_media(live, request.user.profile)
        return Response({
            'success': True,
            'data': data,
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })


class StartLiveView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        # Prevent starting a second concurrent live session
        existing_live = BuddyLive.objects.filter(
            host=request.user.profile, status='live'
        ).first()
        if existing_live:
            return Response({
                'success': False,
                'data': {
                    'live': {
                        'id': str(existing_live.id),
                        'title': existing_live.title,
                        'status': existing_live.status,
                    },
                },
                'message': 'You already have an active live session. End it before starting a new one.',
                'errors': None,
                'pagination': None,
            }, status=status.HTTP_409_CONFLICT)

        serializer = CreateLiveSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        channel_id = generate_live_channel_id()

        title = (data.get('title') or '').strip() or 'Instant Live'
        if data.get('live_type') == 'audio':
            title = (data.get('title') or '').strip() or 'Audio Live'

        live = BuddyLive.objects.create(
            host=request.user.profile,
            title=title,
            audience_note=data.get('audience_note', ''),
            live_type=data.get('live_type', 'open_sweat'),
            media_mode='audio_only' if data.get('live_type') == 'audio' else data.get('media_mode', 'host_video'),
            category=data.get('category', 'other'),
            access=data.get('access', 'public'),
            artifact_fee=data.get('artifact_fee'),
            member_fee_artifacts=data.get('member_fee_artifacts'),
            non_member_fee_artifacts=data.get('non_member_fee_artifacts'),
            gym=data.get('gym') if data.get('gym') else None,
            scheduled_for=data.get('scheduled_for'),
            is_recurring=data.get('is_recurring', False),
            recurrence_rule=data.get('recurrence_rule', ''),
            equipment_list=data.get('equipment_list', []),
            recording_consent=data.get('recording_consent', 'auto_record'),
            content_rating=data.get('content_rating', 'general'),
            status='live' if not data.get('scheduled_for') else 'scheduled',
            started_at=timezone.now() if not data.get('scheduled_for') else None,
            agora_channel=channel_id,
        )

        if 'co_hosts' in data:
            live.co_hosts.set(data['co_hosts'])

        credentials = get_live_credentials(
            live, request, can_publish=may_publish_media(live, request.user.profile),
        )
        if live.status == 'live' and not livekit_credentials_usable(credentials):
            livekit = (credentials or {}).get('livekit') or {}
            message = livekit.get('error') or 'Live video is temporarily unavailable.'
            logger.warning(
                'Live start credentials unavailable (live_id=%s user_id=%s configured=%s has_url=%s has_token=%s)',
                live.id,
                getattr(request.user.profile, 'user_id', None),
                livekit.get('configured'),
                bool(livekit.get('url')),
                bool(livekit.get('token')),
            )
            return Response({
                'success': False,
                'data': {'live': BuddyLiveSerializer(live, context={'request': request}).data, 'credentials': credentials},
                'message': message,
                'errors': {'livekit': [message]},
                'pagination': None,
            }, status=status.HTTP_503_SERVICE_UNAVAILABLE)

        if live.status == 'live':
            from apps.notifications.tasks import send_live_started_notification
            send_live_started_notification.delay(str(live.id), str(request.user.profile.user_id))

        # Moderation-first: every live is recorded server-side so staff always
        # have a durable master for review. `recording_consent` only governs
        # whether the master is *published* as a public replay (see
        # EndLiveView + process_live_replay). `live.recording_status` tracks
        # the recording lifecycle.
        if live.status == 'live' and getattr(settings, 'LIVE_MODERATION_RECORDING', True):
            from .tasks import start_livekit_recording
            start_livekit_recording.delay(str(live.id))

        output = BuddyLiveSerializer(live, context={'request': request})
        return Response({
            'success': True,
            'data': {
                'live': output.data,
                'credentials': credentials,
            },
            'message': 'Live session created.',
            'errors': None,
            'pagination': None,
        }, status=status.HTTP_201_CREATED)


class StartScheduledLiveView(views.APIView):
    """Flip a scheduled live to 'live' and notify the RSVPed audience.

    The gym UI gates the button to when the scheduled time arrives (or 30
    minutes before); the backend permits host/co-host to flip at any time.
    Every RSVP user — not the host's buddies/followers — gets a 'has started'
    notification with a deep link, matching the product promise.
    """

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        user = request.user.profile
        is_host = user == live.host
        is_co_host = live.co_hosts.filter(pk=user.pk).exists()
        if not (is_host or is_co_host):
            return Response({
                'success': False, 'data': None,
                'message': 'Only the host or a co-host can start this live.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        if live.status == 'live':
            return Response({
                'success': False,
                'data': {
                    'live': {
                        'id': str(live.id),
                        'title': live.title,
                        'status': live.status,
                    },
                },
                'message': 'This live has already started.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_409_CONFLICT)
        if live.status != 'scheduled':
            return Response({
                'success': False, 'data': None,
                'message': 'This live has ended.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        live.status = 'live'
        live.started_at = timezone.now()
        live.save(update_fields=['status', 'started_at'])

        # Start server-side moderation recording, same as immediate-start lives.
        if getattr(settings, 'LIVE_MODERATION_RECORDING', True):
            from .tasks import start_livekit_recording
            start_livekit_recording.delay(str(live.id))

        from apps.notifications.tasks import _deliver_notification, send_live_started_notification
        send_live_started_notification.delay(str(live.id), str(request.user.profile.user_id))
        from .models import LiveRSVP
        rsvp_user_ids = LiveRSVP.objects.filter(live=live).exclude(user=user).values_list('user_id', flat=True)
        for rid in set(rsvp_user_ids):
            _deliver_notification(
                str(rid), 'live_starting',
                f'{live.host.display_name}: "{live.title}" has started',
                'The live you RSVPed to is live now — tap to join.',
                {'live_id': str(live.id), 'host_display_name': live.host.display_name,
                 'host_username': live.host.username, 'host_avatar_url': live.host.avatar_url},
            )

        credentials = get_live_credentials(
            live, request, can_publish=True,
        )
        if not livekit_credentials_usable(credentials):
            livekit = (credentials or {}).get('livekit') or {}
            message = livekit.get('error') or 'Live video is temporarily unavailable.'
            logger.warning(
                'Live scheduled-start credentials unavailable (live_id=%s user_id=%s configured=%s has_url=%s has_token=%s)',
                live.id,
                getattr(request.user.profile, 'user_id', None),
                livekit.get('configured'),
                bool(livekit.get('url')),
                bool(livekit.get('token')),
            )
            return Response({
                'success': False,
                'data': {'credentials': credentials},
                'message': message,
                'errors': {'livekit': [message]},
                'pagination': None,
            }, status=status.HTTP_503_SERVICE_UNAVAILABLE)
        output = BuddyLiveSerializer(live, context={'request': request})
        return Response({
            'success': True,
            'data': {'live': output.data, 'credentials': credentials},
            'message': 'Live started. RSVPed members were notified.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_200_OK)


class EndLiveView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id, host=request.user.profile)
        if live.status != 'live' and live.status != 'scheduled':
            return Response({
                'success': False, 'data': None,
                'message': 'This live has already ended.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        live.status = 'ended'
        live.ended_at = timezone.now()
        serializer = EndLiveInputSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        live.replay_saved = serializer.validated_data['save_replay']
        live.save(update_fields=['status', 'ended_at', 'replay_saved'])

        # Everyone still connected must learn the room is over, or they sit
        # in a dead room until their own socket times out.
        broadcast_live_event(live.id, 'live_ended', {
            'live_id': str(live.id),
            'ended_at': live.ended_at.isoformat(),
            'replay_saved': live.replay_saved,
        })

        # Moderation-first: always finalize the staff archive. Public
        # publishing is gated on consent inside process_live_replay, so the
        # host toggle no longer controls whether a recording is kept — only
        # whether it is published.
        from .tasks import process_live_replay
        process_live_replay.delay(str(live.id))

        return Response({
            'success': True,
            'data': None,
            'message': 'Live session ended.',
            'errors': None,
            'pagination': None,
        })


class JoinLiveView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)

        if live.status == 'ended':
            return Response({
                'success': False, 'data': None,
                'message': 'This live has ended.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        user = request.user.profile
        if live.attendees.filter(user=user, is_removed=True).exists():
            return Response({'success': False, 'data': None, 'message': 'You were removed from this live.', 'errors': None, 'pagination': None}, status=status.HTTP_403_FORBIDDEN)
        if not can_access_live(live, user):
            return Response({
                'success': False, 'data': None,
                'message': 'You do not have access to this live session.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        # Rejoining must never charge the entry fee twice.
        already_admitted = has_live_admission(live, user)

        if live.artifact_fee and not already_admitted:
            from apps.wallet.utils import deduct_artifacts, credit_artifacts, platform_cut
            from apps.wallet.models import ArtifactTransaction

            for art_type, qty in live.artifact_fee.items():
                if qty > 0:
                    if not deduct_artifacts(request.user.profile, art_type, qty):
                        return Response({
                            'success': False, 'data': None,
                            'message': f'Insufficient {art_type} artifacts. Need {qty}.',
                            'errors': None, 'pagination': None,
                        }, status=status.HTTP_402_PAYMENT_REQUIRED)
                    cut = platform_cut('live_fee', art_type, qty)
                    host_credit = qty - cut
                    if host_credit > 0:
                        credit_artifacts(live.host, art_type, host_credit)
                    ArtifactTransaction.objects.create(
                        user=request.user.profile, transaction_type='live_fee',
                        artifact_type=art_type, quantity=qty, direction='debit',
                        counterparty=live.host, status='completed',
                    )
                    if host_credit > 0:
                        ArtifactTransaction.objects.create(
                            user=live.host, transaction_type='live_fee',
                            artifact_type=art_type, quantity=host_credit, direction='credit',
                            counterparty=request.user.profile, status='completed',
                        )

        credentials = get_live_credentials(
            live, request, can_publish=may_publish_media(live, user),
        )
        if not livekit_credentials_usable(credentials):
            livekit = (credentials or {}).get('livekit') or {}
            message = livekit.get('error') or 'Live video is temporarily unavailable.'
            logger.warning(
                'Live join credentials unavailable (live_id=%s user_id=%s configured=%s has_url=%s has_token=%s)',
                live.id,
                getattr(user, 'user_id', None),
                livekit.get('configured'),
                bool(livekit.get('url')),
                bool(livekit.get('token')),
            )
            return Response({
                'success': False,
                'data': {'credentials': credentials},
                'message': message,
                'errors': {'livekit': [message]},
                'pagination': None,
            }, status=status.HTTP_503_SERVICE_UNAVAILABLE)

        # Track attendee — rejoins are idempotent, never a duplicate row.
        # The host rejoins through this same endpoint (media reconnect,
        # second tab), so a uniqueness race here must degrade to the
        # existing row, never a duplicate-participant 500.
        role = 'host' if user == live.host else ('co_host' if live.co_hosts.filter(pk=user.pk).exists() else 'attendee')
        try:
            attendee, created = LiveAttendee.objects.get_or_create(live=live, user=user, defaults={'role': role})
        except IntegrityError:
            attendee = LiveAttendee.objects.filter(live=live, user=user).first()
            created = attendee is None
            if created:
                attendee = LiveAttendee.objects.create(live=live, user=user, role=role)
        if not created:
            attendee.role = role
            attendee.left_at = None
            attendee.save(update_fields=['role', 'left_at'])

        # Analytics: lives-joined pickup (best-effort, never fatal).
        try:
            from apps.analytics.event_ingest import build_event_rows
            from apps.analytics.models import AnalyticsEvent
            rows, _ = build_event_rows([{
                'event_name': 'live.joined',
                'object_type': 'live',
                'object_id': str(live.id),
                'properties': {'role': role, 'live_type': live.live_type},
                'consent': {'analytics': True},
            }], actor_profile=user)
            AnalyticsEvent.objects.bulk_create(rows)
        except Exception:  # noqa: BLE001
            pass

        return Response({
            'success': True,
            'data': {
                'live_id': str(live.id),
                'credentials': credentials,
                'live_type': live.live_type,
                'media_mode': live.media_mode,
                'audience_note': live.audience_note,
                'host_name': live.host.display_name,
                'host_user_id': str(live.host.user_id),
            },
            'message': 'Joined live session.',
            'errors': None,
            'pagination': None,
        })


class RandomDropStartView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        serializer = RandomDropRequestSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        pool_key = f"random_drop:{data['activity_type']}"
        profile = request.user.profile
        entry = {
            'user_id': str(profile.user_id),
            'username': profile.username,
            'display_name': profile.display_name,
            'avatar_url': profile.avatar_url,
            'duration': data['duration'],
            'timestamp': timezone.now().isoformat(),
            'timezone': str(timezone.get_current_timezone()),
        }
        from .redis_client import get_raw_redis
        client = get_raw_redis()
        if client is None:
            return Response({
                'success': False, 'data': None,
                'message': 'Live matching is temporarily unavailable. Please try again shortly.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_503_SERVICE_UNAVAILABLE)
        client.zadd(pool_key, {json.dumps(entry): timezone.now().timestamp()})
        cache.set(
            f"random_drop_user:{request.user.profile.user_id}",
            json.dumps(entry),
            timeout=300,
        )

        return Response({
            'success': True,
            'data': {
                'status': 'searching',
                'timeout_seconds': 180,
                'activity_type': data['activity_type'],
            },
            'message': 'Searching for workout buddies...',
            'errors': None,
            'pagination': None,
        })


class RandomDropStatusView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        import json

        user_data = cache.get(f"random_drop_user:{request.user.profile.user_id}")
        if not user_data:
            return Response({
                'success': True,
                'data': {'status': 'not_searching'},
                'message': 'Not in match pool.',
                'errors': None,
                'pagination': None,
            })

        match_data = cache.get(f"random_drop_match:{request.user.profile.user_id}")
        if match_data:
            match = json.loads(match_data) if isinstance(match_data, str) else match_data
            return Response({
                'success': True,
                'data': {
                    'status': 'matched',
                    'live_id': match.get('live_id'),
                    'credentials': {
                        'agora': match.get('agora', {}),
                        'livekit': match.get('livekit', {}),
                    },
                },
                'message': 'Match found!',
                'errors': None,
                'pagination': None,
            })

        return Response({
            'success': True,
            'data': {'status': 'searching'},
            'message': 'Still searching...',
            'errors': None,
            'pagination': None,
        })

    def delete(self, request):
        cache.delete(f"random_drop_user:{request.user.profile.user_id}")
        return Response({
            'success': True, 'data': None,
            'message': 'Left the matching pool.',
            'errors': None, 'pagination': None,
        })


class GymScheduleView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, gym_id):
        lives = BuddyLive.objects.filter(
            gym_id=gym_id,
            scheduled_for__gte=timezone.now(),
        ).order_by('scheduled_for').select_related('host')

        serializer = BuddyLiveSerializer(lives, many=True, context={'request': request})
        return Response({
            'success': True,
            'data': serializer.data,
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })


class RSVPLiveView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def _cancel(self, request, live, rsvp):
        """Refund the committed fee (if any) and drop the RSVP."""
        from apps.wallet.utils import credit_artifacts
        from apps.wallet.models import ArtifactTransaction

        fee_paid = rsvp.fee_paid or {}
        for artifact_type, quantity in fee_paid.items():
            if quantity and int(quantity) > 0:
                credit_artifacts(request.user.profile, artifact_type, int(quantity))
                if live.gym_id:
                    from apps.gyms.capacity import debit_gym_wallet
                    from apps.gyms.models import Gym
                    live_gym = Gym.objects.filter(id=live.gym_id).first()
                    if live_gym:
                        debit_gym_wallet(
                            live_gym, artifact_type, int(quantity),
                            kind='live_fee', reference_id=f'refund:live:{live.id}',
                            note=f'RSVP fee refund for {live.title}',
                        )
                ArtifactTransaction.objects.create(
                    user=request.user.profile, transaction_type='refund',
                    artifact_type=artifact_type, quantity=int(quantity),
                    direction='credit', counterparty=live.host,
                    status='completed', reference_id=f'live_rsvp_refund_{live.id}',
                    description=f'Refunded {quantity} {artifact_type} from RSVP cancellation for "{live.title}"',
                )
        rsvp.delete()
        return Response({
            'success': True,
            'data': None,
            'message': 'RSVP cancelled and any paid fee was refunded.',
            'errors': None, 'pagination': None,
        })

    @transaction.atomic
    def delete(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id, status__in=['scheduled', 'live'])
        from .models import LiveRSVP
        rsvp = LiveRSVP.objects.filter(live=live, user=request.user.profile).first()
        if rsvp is None:
            return Response({'success': False, 'data': None,
                             'message': 'You have no RSVP for this live.'},
                            status=status.HTTP_404_NOT_FOUND)
        return self._cancel(request, live, rsvp)

    @transaction.atomic
    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id, status='scheduled')
        from .models import LiveRSVP
        from apps.wallet.utils import deduct_artifacts

        rsvp, created = LiveRSVP.objects.get_or_create(
            live=live, user=request.user.profile,
        )
        if not created:
            return self._cancel(request, live, rsvp)

        reminder = request.data.get('reminder_minutes', None)
        if reminder is not None:
            try:
                reminder = max(0, min(7 * 24 * 60, int(reminder)))
                rsvp.reminder_minutes = reminder
                rsvp.save(update_fields=['reminder_minutes'])
            except (TypeError, ValueError):
                pass

        # Paid gym lives charge member vs non-member prices; legacy public
        # lives keep the single artifact_fee path. Empty dict = free.
        member_fee = {k: v for k, v in (live.member_fee_artifacts or {}).items() if v}
        non_member_fee = {k: v for k, v in (live.non_member_fee_artifacts or {}).items() if v}
        legacy_fee = {k: v for k, v in (live.artifact_fee or {}).items() if v}

        if live.gym_id and (member_fee or non_member_fee):
            from apps.gyms.models import GymMembership
            is_member = GymMembership.objects.filter(
                gym_id=live.gym_id, member=request.user.profile,
                subscription_active=True,
            ).exists()
            fee = member_fee if is_member else non_member_fee
        else:
            is_member = False
            fee = legacy_fee

        if fee:
            from apps.wallet.models import ArtifactTransaction
            for artifact_type, quantity in fee.items():
                if not deduct_artifacts(request.user.profile, artifact_type, int(quantity)):
                    rsvp.delete()
                    return Response({
                        'success': False, 'data': None,
                        'message': f'Insufficient {artifact_type} artifacts to RSVP. Commit the entry fee first.',
                        'errors': None, 'pagination': None,
                    }, status=status.HTTP_400_BAD_REQUEST)
            rsvp.fee_paid = {k: int(v) for k, v in fee.items()}
            rsvp.save(update_fields=['fee_paid'])
            for artifact_type, quantity in fee.items():
                ArtifactTransaction.objects.create(
                    user=request.user.profile, transaction_type='live_rsvp',
                    artifact_type=artifact_type, quantity=int(quantity),
                    direction='debit', counterparty=live.host,
                    status='completed', reference_id=f'live_rsvp_{live_id}',
                    description=f'Entry fee to join "{live.title}"',
                )
            if live.gym_id:
                from apps.gyms.capacity import credit_gym_wallet
                from apps.gyms.models import Gym
                live_gym = Gym.objects.filter(id=live.gym_id).first()
                if live_gym:
                    for artifact_type, quantity in fee.items():
                        credit_gym_wallet(
                            live_gym, artifact_type, int(quantity),
                            kind='live_fee', reference_id=f'live:{live.id}',
                            note=f'Member charged RSVP for {live.title}' if is_member else f'Non-member charged RSVP for {live.title}',
                        )

        return Response({
            'success': True,
            'data': None,
            'message': 'RSVP confirmed! You will be notified when the live starts.',
            'errors': None,
            'pagination': None,
        })


class RefundGiftView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id, tx_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if live.host != request.user.profile:
            return Response({
                'success': False, 'data': None,
                'message': 'Only the host can refund gifts.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        # The transaction must belong to THIS live: gift settlements are keyed
        # by reference_id=live_<id> with the live's host as counterparty, so a
        # host can never refund a transaction from another live (or another
        # host's revenue) by iterating transaction ids.
        tx = get_object_or_404(
            ArtifactTransaction,
            id=tx_id,
            status='completed',
            transaction_type='tip_sent',
            reference_id=f'live_{live_id}',
            counterparty=live.host,
        )

        counterparty = tx.counterparty
        if not counterparty:
            return Response({
                'success': False, 'data': None,
                'message': 'Cannot refund — no counterparty found.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        from apps.wallet.utils import deduct_artifacts, credit_artifacts

        if not deduct_artifacts(live.host, tx.artifact_type, tx.quantity):
            return Response({
                'success': False, 'data': None,
                'message': 'Insufficient artifacts to refund.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        credit_artifacts(counterparty, tx.artifact_type, tx.quantity)

        tx.status = 'refunded'
        tx.save(update_fields=['status'])

        # The room's gift totals and the sender's chat line must reflect the
        # refund, otherwise viewers keep seeing a gift that no longer stands.
        broadcast_live_event(live.id, 'live_gift_refund', {
            'live_id': str(live.id),
            'tx_id': str(tx.id),
            'sender_id': str(counterparty.user_id),
            'sender_name': counterparty.display_name,
            'artifact_type': tx.artifact_type,
            'quantity': tx.quantity,
        })

        ArtifactTransaction.objects.create(
            user=live.host, transaction_type='refund',
            artifact_type=tx.artifact_type, quantity=tx.quantity,
            direction='debit', counterparty=counterparty,
            status='completed', reference_id=f'live_refund_{live_id}',
            description=f'Refund of {tx.quantity} {tx.artifact_type} to @{counterparty.username}',
        )
        ArtifactTransaction.objects.create(
            user=counterparty, transaction_type='refund',
            artifact_type=tx.artifact_type, quantity=tx.quantity,
            direction='credit', counterparty=live.host,
            status='completed', reference_id=f'live_refund_{live_id}',
            description=f'Refund from @{live.host.username}',
        )

        return Response({
            'success': True, 'data': None,
            'message': f'Refunded {tx.quantity} {tx.artifact_type} to @{counterparty.username}.',
            'errors': None, 'pagination': None,
        })


class AddCoHostView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if live.host != request.user.profile:
            return Response({
                'success': False, 'data': None,
                'message': 'Only the host can add co-hosts.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        serializer = CoHostInputSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        profile = get_object_or_404(Profile, username=serializer.validated_data['username'])

        if profile == live.host:
            return Response({
                'success': False, 'data': None,
                'message': 'You are already the host.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        live.co_hosts.add(profile)
        # A direct add must re-grant a connected participant too — their token
        # still carries the old (subscriber-only) claims until they rejoin.
        media_permission_updated = grant_livekit_speaker_permission(live, profile)
        broadcast_live_event(live.id, 'live_cohost_response', {
            'user_id': str(profile.user_id),
            'username': profile.username,
            'display_name': profile.display_name,
            'avatar_url': profile.avatar_url,
            'action': 'approve',
            'direct': True,
            'media_permission_updated': media_permission_updated,
        })
        return Response({
            'success': True, 'data': None,
            'message': f'@{profile.username} is now a co-host.',
            'errors': None, 'pagination': None,
        })

    def delete(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if live.host != request.user.profile:
            return Response({
                'success': False, 'data': None,
                'message': 'Only the host can remove co-hosts.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        serializer = CoHostInputSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        profile = get_object_or_404(Profile, username=serializer.validated_data['username'])
        live.co_hosts.remove(profile)
        # The demoted user's UI must drop their co-host controls immediately;
        # without this broadcast they keep a stale crown until a reload.
        broadcast_live_event(live.id, 'live_cohost_removed', {
            'user_id': str(profile.user_id),
            'username': profile.username,
            'display_name': profile.display_name,
        })
        return Response({
            'success': True, 'data': None,
            'message': f'@{profile.username} is no longer a co-host.',
            'errors': None, 'pagination': None,
        })


class CohostInviteView(views.APIView):
    """Host invites a user to co-host. The invite is delivered via notification and can be accepted/declined."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if live.host != request.user.profile:
            return Response({
                'success': False, 'data': None,
                'message': 'Only the host can invite co-hosts.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        serializer = CoHostInputSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        profile = get_object_or_404(Profile, username=serializer.validated_data['username'])

        if profile == live.host:
            return Response({
                'success': False, 'data': None,
                'message': 'You are already the host.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if live.co_hosts.filter(pk=profile.pk).exists():
            return Response({
                'success': False, 'data': None,
                'message': f'@{profile.username} is already a co-host.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        # Track the pending invite so accept/decline can be validated later.
        try:
            cache.sadd(f'live_cohost_invites:{live_id}', str(profile.user_id))
            cache.expire(f'live_cohost_invites:{live_id}', 60 * 60 * 6)
        except (AttributeError, TypeError):
            pass

        from apps.notifications.tasks import send_cohost_invite_notification
        send_cohost_invite_notification.delay(
            str(request.user.profile.user_id), str(profile.user_id), str(live.id),
        )
        try:
            from asgiref.sync import async_to_sync
            from channels.layers import get_channel_layer
            async_to_sync(get_channel_layer().group_send)(f'live_{live.id}', {
                'type': 'live_cohost_invite',
                'data': {
                    'type': 'live_cohost_invite',
                    'user_id': str(profile.user_id),
                    'username': profile.username,
                    'display_name': profile.display_name,
                    'avatar_url': profile.avatar_url,
                },
            })
        except Exception:  # noqa: BLE001 - push notification is also queued above
            logger.exception('Could not broadcast co-host invite for live %s', live.id)

        return Response({
            'success': True, 'data': None,
            'message': f'Invited @{profile.username} to co-host.',
            'errors': None, 'pagination': None,
        })

    def delete(self, request, live_id):
        """Cancel a pending invite (host only)."""
        live = get_object_or_404(BuddyLive, id=live_id)
        if live.host != request.user.profile:
            return Response({
                'success': False, 'data': None,
                'message': 'Only the host can cancel invites.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        serializer = CoHostInputSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        profile = get_object_or_404(Profile, username=serializer.validated_data['username'])
        try:
            cache.srem(f'live_cohost_invites:{live_id}', str(profile.user_id))
        except (AttributeError, TypeError):
            pass
        return Response({
            'success': True, 'data': None,
            'message': f'Invite to @{profile.username} cancelled.',
            'errors': None, 'pagination': None,
        })


class RespondCohostInviteView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        profile = request.user.profile

        action = request.data.get('action', '')
        if action not in ('accept', 'decline'):
            return Response({
                'success': False, 'data': None,
                'message': 'action must be "accept" or "decline".',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        pending = False
        try:
            pending = cache.sismember(f'live_cohost_invites:{live_id}', str(profile.user_id))
        except (AttributeError, TypeError):
            pending = False

        if not pending:
            return Response({
                'success': False, 'data': None,
                'message': 'You have no pending co-host invite for this live.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        if live.attendees.filter(user=profile, is_removed=True).exists():
            try:
                cache.srem(f'live_cohost_invites:{live_id}', str(profile.user_id))
            except (AttributeError, TypeError):
                pass
            return Response({
                'success': False, 'data': None,
                'message': 'You were removed from this live and cannot accept an invite.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        try:
            cache.srem(f'live_cohost_invites:{live_id}', str(profile.user_id))
        except (AttributeError, TypeError):
            pass

        if action == 'accept':
            live.co_hosts.add(profile)
            live.attendees.filter(user=profile).update(role='co_host')
            media_permission_updated = grant_livekit_speaker_permission(live, profile)
            broadcast_live_event(live.id, 'live_cohost_response', {
                'user_id': str(profile.user_id),
                'username': profile.username,
                'display_name': profile.display_name,
                'avatar_url': profile.avatar_url,
                'action': 'approve',
                'media_permission_updated': media_permission_updated,
            })
        else:
            # The host must learn their invite was declined; until now the
            # decline only answered the invitee and left the host hanging.
            broadcast_live_event(live.id, 'live_cohost_response', {
                'user_id': str(profile.user_id),
                'username': profile.username,
                'display_name': profile.display_name,
                'avatar_url': profile.avatar_url,
                'action': 'decline',
            })

        return Response({
            'success': True, 'data': None,
            'message': f'You accepted the co-host invite for "{live.title}".' if action == 'accept'
                       else f'You declined the co-host invite for "{live.title}".',
            'errors': None, 'pagination': None,
        })


class RequestToSpeakView(views.APIView):
    """Attendee raises their hand to become a co-host / speaker."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        profile = request.user.profile

        if live.status != 'live' or not has_live_admission(live, profile):
            return Response({
                'success': False, 'data': None,
                'message': 'Join the live before requesting to speak.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        if live.media_mode == 'everyone_av':
            return Response({
                'success': False, 'data': None,
                'message': 'This live already allows everyone to speak.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        if live.host == profile:
            return Response({
                'success': False, 'data': None,
                'message': 'You are already the host.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if live.co_hosts.filter(pk=profile.pk).exists():
            return Response({
                'success': False, 'data': None,
                'message': 'You are already a co-host.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        try:
            if cache.sismember(f'live_cohost_requests:{live_id}', str(profile.user_id)):
                return Response({
                    'success': True, 'data': None,
                    'message': 'Request already sent.',
                    'errors': None, 'pagination': None,
                })
            cache.sadd(f'live_cohost_requests:{live_id}', str(profile.user_id))
            cache.expire(f'live_cohost_requests:{live_id}', 60 * 60 * 6)
        except (AttributeError, TypeError):
            pass

        from apps.notifications.tasks import send_cohost_request_notification
        send_cohost_request_notification.delay(str(profile.user_id), str(live.id))

        # The room must learn about a hand-raise even when the raising user's
        # socket is down: the client-side relay only reaches peers who are
        # still connected to the socket.
        broadcast_live_event(live.id, 'live_cohost_request', {
            'user_id': str(profile.user_id),
            'username': profile.username,
            'display_name': profile.display_name,
            'avatar_url': profile.avatar_url,
        })

        return Response({
            'success': True, 'data': None,
            'message': 'Request sent to the host.',
            'errors': None, 'pagination': None,
        })


class CohostRequestsView(views.APIView):
    """Host views pending speaker requests."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if live.host != request.user.profile and not live.co_hosts.filter(pk=request.user.profile.pk).exists():
            return Response({
                'success': False, 'data': [],
                'message': 'Only hosts and co-hosts can view speaker requests.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        user_ids = []
        try:
            raw = cache.smembers(f'live_cohost_requests:{live_id}')
            user_ids = [u.decode() if isinstance(u, bytes) else u for u in raw]
        except (AttributeError, TypeError):
            user_ids = []

        profiles = Profile.objects.filter(user_id__in=user_ids)
        profile_map = {str(p.user_id): p for p in profiles}
        ordered = []
        for uid in user_ids:
            p = profile_map.get(uid)
            if p:
                ordered.append({
                    'user_id': p.user_id,
                    'username': p.username,
                    'display_name': p.display_name,
                    'avatar_url': p.avatar_url,
                })

        return Response({
            'success': True, 'data': ordered,
            'message': 'OK', 'errors': None, 'pagination': None,
        })


class RespondToSpeakRequestView(views.APIView):
    """Host approves or denies an attendee's request to speak."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if live.host != request.user.profile and not live.co_hosts.filter(pk=request.user.profile.pk).exists():
            return Response({
                'success': False, 'data': None,
                'message': 'Only the host can respond to speaker requests.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        serializer = CoHostInputSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        profile = get_object_or_404(Profile, username=serializer.validated_data['username'])
        action = request.data.get('action', 'approve')
        if action not in ('approve', 'deny'):
            return Response({
                'success': False, 'data': None,
                'message': 'action must be "approve" or "deny".',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        try:
            cache.srem(f'live_cohost_requests:{live_id}', str(profile.user_id))
        except (AttributeError, TypeError):
            pass

        if action == 'approve':
            live.co_hosts.add(profile)
            live.attendees.filter(user=profile).update(role='co_host')

        media_permission_updated = (
            grant_livekit_speaker_permission(live, profile)
            if action == 'approve' else False
        )

        try:
            from asgiref.sync import async_to_sync
            from channels.layers import get_channel_layer
            async_to_sync(get_channel_layer().group_send)(f'live_{live.id}', {
                'type': 'live_cohost_response',
                'data': {
                    'type': 'live_cohost_response',
                    'user_id': str(profile.user_id),
                    'username': profile.username,
                    'display_name': profile.display_name,
                    'avatar_url': profile.avatar_url,
                    'action': action,
                    'media_permission_updated': media_permission_updated,
                },
            })
        except Exception:  # noqa: BLE001 - notification delivery is best-effort
            logger.exception('Could not broadcast speaker response for live %s', live.id)

        return Response({
            'success': True, 'data': None,
            'message': f'@{profile.username} can now speak.' if action == 'approve'
                       else f'@{profile.username}\'s request was denied.',
            'errors': None, 'pagination': None,
        })


class LiveParticipantModerationView(views.APIView):
    """Host-only media moderation backed by LiveKit's room service."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if live.host_id != request.user.profile.pk:
            return Response({'success': False, 'data': None, 'message': 'Only the host can moderate participants.', 'errors': None, 'pagination': None}, status=status.HTTP_403_FORBIDDEN)
        identity = str(request.data.get('user_id', '')).strip()
        action = request.data.get('action')
        if action not in ('mute', 'unmute', 'remove') or not identity:
            return Response({'success': False, 'data': None, 'message': 'A participant and valid moderation action are required.', 'errors': None, 'pagination': None}, status=status.HTTP_400_BAD_REQUEST)
        if identity == str(live.host.user_id):
            return Response({'success': False, 'data': None, 'message': 'The host cannot moderate themselves.', 'errors': None, 'pagination': None}, status=status.HTTP_400_BAD_REQUEST)

        from asgiref.sync import async_to_sync
        from django.conf import settings
        from livekit import api as lk_api

        async def moderate():
            url = getattr(settings, 'LIVEKIT_URL', '').replace('wss://', 'https://').replace('ws://', 'http://')
            lk = lk_api.LiveKitAPI(url, getattr(settings, 'LIVEKIT_API_KEY', ''), getattr(settings, 'LIVEKIT_API_SECRET', ''))
            try:
                if action == 'remove':
                    await lk.room.remove_participant(lk_api.RoomParticipantIdentity(room=str(live.id), identity=identity))
                else:
                    result = await lk.room.list_participants(lk_api.ListParticipantsRequest(room=str(live.id)))
                    participant = next((p for p in result.participants if p.identity == identity), None)
                    if participant is None:
                        raise ValueError('Participant is no longer connected.')
                    audio_tracks = [track.sid for track in participant.tracks if track.type == lk_api.TrackType.AUDIO]
                    if not audio_tracks:
                        raise ValueError('Participant has no published microphone track.')
                    for sid in audio_tracks:
                        await lk.room.mute_published_track(lk_api.MuteRoomTrackRequest(room=str(live.id), identity=identity, track_sid=sid, muted=(action == 'mute')))
            finally:
                await lk.aclose()

        try:
            async_to_sync(moderate)()
        except ValueError as exc:
            return Response({'success': False, 'data': None, 'message': str(exc), 'errors': None, 'pagination': None}, status=status.HTTP_409_CONFLICT)
        except Exception:  # noqa: BLE001 - provider failures should not leak secrets
            logger.exception('LiveKit moderation failed for live %s', live.id)
            return Response({'success': False, 'data': None, 'message': 'LiveKit could not apply that moderation action.', 'errors': None, 'pagination': None}, status=status.HTTP_502_BAD_GATEWAY)

        if action == 'remove':
            LiveAttendee.objects.filter(live=live, user__user_id=identity).update(is_removed=True, left_at=timezone.now())
            live.co_hosts.filter(user_id=identity).delete()
        # Viewers need to know an existing participant changed state.
        moderated_profile = Profile.objects.filter(user__user_id=identity).first()
        broadcast_live_event(live.id, 'live_moderated', {
            'user_id': identity,
            'username': moderated_profile.username if moderated_profile else '',
            'action': action,
        })
        return Response({'success': True, 'data': None, 'message': f'Participant {action} applied.', 'errors': None, 'pagination': None})


class LiveCredentialsView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        profile = request.user.profile
        if not can_access_live(live, profile) or not has_live_admission(live, profile):
            return Response({
                'success': False, 'data': None,
                'message': 'Join the live session before requesting media credentials.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        credentials = get_live_credentials(
            live, request, can_publish=may_publish_media(live, profile),
        )
        if not livekit_credentials_usable(credentials):
            livekit = (credentials or {}).get('livekit') or {}
            message = livekit.get('error') or 'Live video is temporarily unavailable.'
            logger.warning(
                'Live credentials unavailable (live_id=%s user_id=%s configured=%s has_url=%s has_token=%s)',
                live.id,
                getattr(profile, 'user_id', None),
                livekit.get('configured'),
                bool(livekit.get('url')),
                bool(livekit.get('token')),
            )
            return Response({
                'success': False,
                'data': {'credentials': credentials},
                'message': message,
                'errors': {'livekit': [message]},
                'pagination': None,
            }, status=status.HTTP_503_SERVICE_UNAVAILABLE)
        viewer_count = get_live_viewer_count(str(live.id))
        return Response({
            'success': True,
            'data': {
                'credentials': credentials,
                'live_type': live.live_type,
                'media_mode': live.media_mode,
                'title': live.title,
                'host_name': live.host.display_name,
                'host_user_id': live.host.user_id,
                'host_avatar': live.host.avatar_url,
                'status': live.status,
                'recording_status': live.recording_status,
                'mux_status': live.mux_status,
                'mux_playback_id': live.mux_playback_id,
                'viewer_count': viewer_count,
                'co_hosts': [
                    {'user_id': p.user_id, 'display_name': p.display_name, 'avatar_url': p.avatar_url}
                    for p in live.co_hosts.all()
                ],
            },
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })


class LivePreviewCredentialsView(views.APIView):
    """Subscriber-only preview token for active public lives.

    Used by the live list to show an inline muted preview when a card is in
    focus. No attendee record, no publish rights, no fee side effects.
    """

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        profile = request.user.profile
        if live.status != 'live':
            return Response({
                'success': False, 'data': None,
                'message': 'Live is not active.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if not can_access_live(live, profile):
            return Response({
                'success': False, 'data': None,
                'message': 'You do not have access to this live session.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        credentials = get_live_credentials(live, request, can_publish=False)
        if not livekit_credentials_usable(credentials):
            livekit = (credentials or {}).get('livekit') or {}
            message = livekit.get('error') or 'Live preview is temporarily unavailable.'
            return Response({
                'success': False, 'data': {'credentials': credentials},
                'message': message,
                'errors': {'livekit': [message]},
                'pagination': None,
            }, status=status.HTTP_503_SERVICE_UNAVAILABLE)
        return Response({
            'success': True,
            'data': {'credentials': credentials},
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })


class UserLivesView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, username):
        profile = get_object_or_404(Profile, username=username)
        tab = request.query_params.get('tab', 'all')

        if tab == 'live':
            queryset = BuddyLive.objects.filter(host=profile, status='live')
        elif tab == 'scheduled':
            queryset = BuddyLive.objects.filter(host=profile, status='scheduled')
        elif tab == 'replays':
            queryset = BuddyLive.objects.filter(host=profile, status='ended', replay_saved=True)
            queryset = queryset.filter(replay_visibility_q(request.user.profile)).distinct()
        elif tab == 'co_hosted':
            queryset = BuddyLive.objects.filter(co_hosts=profile)
        else:
            queryset = BuddyLive.objects.filter(
                db_models.Q(host=profile) | db_models.Q(co_hosts=profile)
            ).distinct()

        queryset = queryset.select_related('host')

        queryset = gate_mature_queryset(request, queryset)
        queryset = gate_for_teen(request, queryset, 'lives.buddylive')

        count = queryset.count()
        paginator = CursorPagination()
        page = paginator.paginate_queryset(queryset, request)
        serializer = BuddyLiveSerializer(page, many=True, context={'request': request})

        return Response({
            'success': True,
            'data': serializer.data,
            'message': 'OK',
            'errors': None,
            'pagination': {
                'count': count,
                'next': paginator.get_next_link(),
                'previous': paginator.get_previous_link(),
            },
        })


class InitiateClientRecordingView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if live.host != request.user.profile and not live.co_hosts.filter(pk=request.user.profile.pk).exists():
            return Response({
                'success': False, 'data': None,
                'message': 'Only the host or co-host can initiate recording.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        if live.status != 'live':
            return Response({
                'success': False, 'data': None,
                'message': 'Live is not active.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        from uuid import uuid4
        session_id = uuid4().hex[:16]
        live.client_recording_session_id = session_id
        live.save(update_fields=['client_recording_session_id'])

        return Response({
            'success': True, 'data': {'session_id': session_id},
            'message': 'Recording session initialized.',
            'errors': None, 'pagination': None,
        })


class UploadReplayChunkView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if live.host != request.user.profile and not live.co_hosts.filter(pk=request.user.profile.pk).exists():
            return Response({
                'success': False, 'data': None,
                'message': 'Only the host or co-host can upload recording chunks.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        if not live.client_recording_session_id:
            return Response({
                'success': False, 'data': None,
                'message': 'No recording session active.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        input_serializer = RecordingChunkInputSerializer(data=request.data)
        input_serializer.is_valid(raise_exception=True)
        chunk_index = input_serializer.validated_data['chunk_index']
        chunk_file = request.FILES.get('chunk')
        if not chunk_file:
            return Response({
                'success': False, 'data': None,
                'message': 'chunk file is required.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        if chunk_file.size > 50 * 1024 * 1024:
            return Response({
                'success': False, 'data': None,
                'message': 'Chunk size exceeds 50 MB limit.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        ext = chunk_file.name.split('.')[-1].lower() if '.' in chunk_file.name else ''
        if ext not in ('webm', 'mp4'):
            return Response({
                'success': False, 'data': None,
                'message': 'Only WebM and MP4 chunks are accepted.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        from .recording import save_client_replay_chunk
        ok = save_client_replay_chunk(
            str(live.id), int(chunk_index), chunk_file.read(),
            live.client_recording_session_id,
        )
        if not ok:
            return Response({
                'success': False, 'data': None,
                'message': 'Failed to save chunk.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)

        return Response({
            'success': True, 'data': None,
            'message': f'Chunk {chunk_index} saved.',
            'errors': None, 'pagination': None,
        })


class CompleteClientReplayView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if live.host != request.user.profile and not live.co_hosts.filter(pk=request.user.profile.pk).exists():
            return Response({
                'success': False, 'data': None,
                'message': 'Only the host or co-host can complete a replay.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        recording = request.FILES.get('recording') or request.FILES.get('file')
        if recording:
            ext = (recording.name.rsplit('.', 1)[-1].lower() if '.' in (recording.name or '') else 'mp4')
            if ext not in ('webm', 'mp4', 'mov', 'mkv'):
                return Response({
                    'success': False, 'data': None,
                    'message': 'Only video recordings are accepted.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)
            if recording.size > 500 * 1024 * 1024:
                return Response({
                    'success': False, 'data': None,
                    'message': 'Recording exceeds 500 MB limit.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)

            key = f'replays/{live.id}/upload.{ext}'
            try:
                from django.core.files.storage import default_storage
                saved_key = default_storage.save(key, recording)
                from common.s3_utils import generate_presigned_url
                replay_url = generate_presigned_url(saved_key, expiration_seconds=7 * 24 * 3600) or saved_key
                live.recording_archive_key = saved_key
                live.replay_url = replay_url
                live.replay_saved = True
                live.recording_status = 'ready'
                live.client_recording_session_id = ''
                live.save(update_fields=['recording_archive_key', 'replay_url', 'replay_saved', 'recording_status', 'client_recording_session_id'])
            except Exception:
                logger.exception('Failed to store uploaded replay for live %s', live.id)
                return Response({
                    'success': False, 'data': None,
                    'message': 'Failed to store replay recording.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)

            # Still run post-processing (Mux/transcription) best-effort.
            from .tasks import process_live_replay
            try:
                process_live_replay.delay(str(live.id))
            except Exception:
                logger.warning('Could not queue replay post-processing for live %s', live.id)
            return Response({
                'success': True,
                'data': {'replay_url': live.replay_url},
                'message': 'Replay uploaded.',
                'errors': None, 'pagination': None,
            })

        if not live.client_recording_session_id:
            return Response({
                'success': False, 'data': None,
                'message': 'No recording session active.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        from .tasks import process_live_replay
        process_live_replay.delay(str(live.id))

        return Response({
            'success': True, 'data': None,
            'message': 'Replay processing started.',
            'errors': None, 'pagination': None,
        })


class LiveAttendeesView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if not can_access_live(live, request.user.profile):
            return Response({
                'success': False, 'data': None,
                'message': 'You do not have access to this live session.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        attendees = LiveAttendee.objects.filter(
            live=live, left_at__isnull=True,
        ).select_related('user').order_by('joined_at')

        serializer = LiveAttendeeSerializer(attendees, many=True)
        return Response({
            'success': True,
            'data': serializer.data,
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })


class LiveGiftSummaryView(views.APIView):
    """GET /api/v1/lives/<live_id>/gifts/ — durable gift totals + top givers.

    The Redis totals only live while the live is running; this reads the
    settled transaction ledger so ended lives and replays keep them.
    """
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if not can_access_live(live, request.user.profile):
            return Response({
                'success': False, 'data': None,
                'message': 'You do not have access to this live session.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        from .gifts import live_gift_summary

        return Response({
            'success': True,
            'data': live_gift_summary(str(live.id)),
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })


class ReplayViewRecordView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if live.status != 'ended' or not live.replay_saved:
            return Response({
                'success': False, 'data': None,
                'message': 'No saved replay for this live session.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)
        viewer = request.user.profile
        if viewer.user_id == live.host_id:
            return Response({
                'success': True,
                'data': {'unique_viewers': live.replay_views.values('viewer').distinct().count()},
                'message': 'Host views are not counted.',
                'errors': None, 'pagination': None,
            })
        _, created = LiveReplayView.objects.get_or_create(live=live, viewer=viewer)
        if not created:
            LiveReplayView.objects.filter(live=live, viewer=viewer).update(views=db_models.F('views') + 1)
        return Response({
            'success': True,
            'data': {'unique_viewers': live.replay_views.values('viewer').distinct().count()},
            'message': 'Replay view recorded.' if created else 'Replay view already counted.',
            'errors': None, 'pagination': None,
        })


class WatermarkedReplayView(views.APIView):
    """POST /api/v1/lives/<id>/watermarked-replay/ — render the watermarked replay.

    Host/co-host only, on an ended live that has a master recording or a
    public replay. Idempotent while ``processing`` or ``ready``.
    """

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        profile = getattr(request.user, 'profile', None)
        from .access import is_host_or_cohost
        if profile is None or not is_host_or_cohost(live, profile):
            return Response({
                'success': False, 'data': None,
                'message': 'Only the host or a co-host can render the watermarked replay.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        if live.status != 'ended' or not (live.recording_archive_key or live.replay_url):
            return Response({
                'success': False, 'data': None,
                'message': 'A watermarked replay needs an ended live with a recording.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if live.watermark_status in ('processing', 'ready'):
            return Response({
                'success': True,
                'data': {'status': live.watermark_status},
                'message': 'Watermarked replay already ' + (
                    'rendering.' if live.watermark_status == 'processing' else 'ready.'
                ),
                'errors': None, 'pagination': None,
            }, status=status.HTTP_202_ACCEPTED)

        BuddyLive.objects.filter(pk=live.pk).update(watermark_status='processing')
        from .tasks import render_watermarked_replay
        render_watermarked_replay.delay(str(live.id))
        return Response({
            'success': True,
            'data': {'status': 'processing'},
            'message': 'Watermarked replay rendering started.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_202_ACCEPTED)


class LiveRecordingView(views.APIView):
    """Staff-only master recording surface for a live.

    Returns the recording lifecycle fields plus a **fresh** presigned archive URL
    on every request — staff always have a durable, non-expired link to review or
    download the master, regardless of the public `replay_url` lifetime.
    """
    permission_classes = [permissions.IsAdminUser]

    def get(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if not live.recording_archive_key:
            return Response({
                'success': False, 'data': None,
                'message': 'No server-side recording exists for this live.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)

        from .recording import generate_archive_presigned_url
        return Response({
            'success': True,
            'data': {
                'recording_status': live.recording_status,
                'mux_status': live.mux_status,
                'mux_playback_id': live.mux_playback_id or '',
                'mux_processing_error': live.mux_processing_error or '',
                'replay_url': live.replay_url or '',
                'archive_url': generate_archive_presigned_url(live) or '',
            },
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })


class LiveRecordingDownloadView(views.APIView):
    """Staff-only direct download of the master recording via a 302 redirect
    to a fresh presigned URL."""
    permission_classes = [permissions.IsAdminUser]

    def get(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        if not live.recording_archive_key:
            return Response({
                'success': False, 'data': None,
                'message': 'No recording is attached to this live.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)

        from .recording import generate_archive_presigned_url
        archive_url = generate_archive_presigned_url(live)
        if not archive_url:
            return Response({
                'success': False, 'data': None,
                'message': 'Recording storage is not configured.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_503_SERVICE_UNAVAILABLE)
        return Response(status=status.HTTP_302_FOUND, headers={'Location': archive_url})


# ─── Live visibility, feedback, polls, mutes ──────────────────────────────────

from django.db.models import Count  # noqa: E402

from .models import LiveFeedback, LiveHostMute, LiveNotInterested, LivePoll, LivePollVote  # noqa: E402
from .access import is_host_or_cohost  # noqa: E402


def _profile(request):
    profile = getattr(request.user, 'profile', None)
    return profile


def _admitted_to(live, profile, host_ok=True):
    if host_ok and is_host_or_cohost(live, profile):
        return True
    return can_access_live(live, profile) or has_live_admission(live, profile)


class LiveVisibilityView(views.APIView):
    """PATCH /lives/<live_id>/visibility/ — host flips the audience, live and replay."""
    permission_classes = [permissions.IsAuthenticated]

    def patch(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        profile = _profile(request)
        if not is_host_or_cohost(live, profile):
            return Response({
                'success': False, 'data': None,
                'message': 'Only the host or a co-host can change visibility.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        access = (request.data.get('access') or '').strip()
        valid = ('public', 'buddies', 'gym_members', 'private')
        if access not in valid:
            return Response({
                'success': False, 'data': None,
                'message': f"access must be one of {', '.join(valid)}.",
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        live.access = access
        live.save(update_fields=['access', 'updated_at'])
        return Response({
            'success': True,
            'data': {'access': live.access},
            'message': 'Visibility updated.',
            'errors': None, 'pagination': None,
        })


class LiveFeedbackView(views.APIView):
    """POST a 1-5 star rating (upsert). GET the host aggregate, or your own row."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        profile = _profile(request)
        if not _admitted_to(live, profile):
            return Response({
                'success': False, 'data': None,
                'message': 'Join the live before leaving feedback.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        try:
            rating = int(request.data.get('rating'))
        except (TypeError, ValueError):
            rating = 0
        if rating < 1 or rating > 5:
            return Response({
                'success': False, 'data': None,
                'message': 'rating must be between 1 and 5.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        comment = (request.data.get('comment') or '').strip()[:500]
        tags = request.data.get('tags') or []
        if not isinstance(tags, list):
            tags = []
        tags = [str(t).strip().lower() for t in tags if isinstance(t, (str, int))]
        tags = [t for t in tags if t][:5]
        obj, _ = LiveFeedback.objects.update_or_create(
            live=live, user=profile,
            defaults={'rating': rating, 'comment': comment, 'tags': tags},
        )
        return Response({
            'success': True,
            'data': {'rating': obj.rating, 'comment': obj.comment, 'tags': obj.tags},
            'message': 'Feedback saved.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)

    def get(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        profile = _profile(request)
        if is_host_or_cohost(live, profile):
            rows = live.feedback.select_related('user').order_by('-created_at')
            agg = rows.aggregate(count=Count('id'))
            avg = rows.aggregate(avg=db_models.Avg('rating'))['avg'] or 0
            recent = [
                {
                    'rating': r.rating,
                    'comment': r.comment,
                    'tags': r.tags,
                    'display_name': r.user.display_name,
                    'avatar_url': r.user.avatar_url or '',
                }
                for r in rows[:20]
            ]
            return Response({
                'success': True,
                'data': {'count': agg['count'], 'average': round(avg, 2), 'recent': recent},
                'message': 'OK', 'errors': None, 'pagination': None,
            })
        own = live.feedback.filter(user=profile).first()
        return Response({
            'success': True,
            'data': {'rating': own.rating, 'comment': own.comment} if own else None,
            'message': 'OK', 'errors': None, 'pagination': None,
        })


def _poll_payload(poll, live=None):
    data = {
        'poll_id': str(poll.id),
        'question': poll.question,
        'options': poll.options,
        'duration_seconds': poll.duration_seconds,
        'dispatched_at': poll.dispatched_at.isoformat() if poll.dispatched_at else None,
        'ends_at': poll.ends_at.isoformat() if poll.ends_at else None,
    }
    if poll.dispatched_at:
        votes = list(poll.votes.values_list('option', flat=True))
        tally = [0] * len(poll.options)
        for v in votes:
            if 0 <= v < len(tally):
                tally[v] += 1
        data['tally'] = tally
        data['total_votes'] = len(votes)
    return data


class LivePollCreateView(views.APIView):
    """POST /lives/<live_id>/polls/ — host schedules an audience poll."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        profile = _profile(request)
        if not is_host_or_cohost(live, profile):
            return Response({
                'success': False, 'data': None,
                'message': 'Only the host or a co-host can create a poll.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        question = (request.data.get('question') or '').strip()[:200]
        options = request.data.get('options') or []
        if not isinstance(options, list) or len(options) < 2 or len(options) > 6:
            return Response({
                'success': False, 'data': None,
                'message': 'options must be a list of 2-6 choices.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        options = [str(o).strip()[:80] for o in options if str(o).strip()]
        if len(options) < 2:
            return Response({
                'success': False, 'data': None,
                'message': 'Every option needs text.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        try:
            show_after = int(request.data.get('show_after_seconds', 300))
            duration = int(request.data.get('duration_seconds', 60))
        except (TypeError, ValueError):
            show_after, duration = 300, 60
        show_after = max(10, min(show_after, 3600))
        duration = max(15, min(duration, 600))

        poll = LivePoll.objects.create(
            live=live, host=profile, question=question, options=options,
            show_after_seconds=show_after, duration_seconds=duration,
        )
        from .tasks import broadcast_live_poll
        broadcast_live_poll.apply_async(args=[str(live.id), str(poll.id)], countdown=show_after)
        return Response({
            'success': True,
            'data': _poll_payload(poll),
            'message': 'Poll scheduled.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class LivePollCurrentView(views.APIView):
    """GET /lives/<live_id>/polls/current/ — the poll the room is seeing right now."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        profile = _profile(request)
        if not _admitted_to(live, profile):
            return Response({
                'success': False, 'data': None,
                'message': 'Join the live to see its poll.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        poll = (
            live.polls.filter(dispatched_at__isnull=False)
            .order_by('-dispatched_at')
            .first()
        )
        if poll and poll.ends_at and poll.ends_at > timezone.now():
            data = _poll_payload(poll, live)
            own = poll.votes.filter(user=profile).first()
            data['your_vote'] = own.option if own else None
            return Response({
                'success': True, 'data': data,
                'message': 'OK', 'errors': None, 'pagination': None,
            })
        return Response({
            'success': True, 'data': None,
            'message': 'No active poll.', 'errors': None, 'pagination': None,
        })


class LivePollVoteView(views.APIView):
    """POST /lives/<live_id>/polls/<poll_id>/vote/ {option}"""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id, poll_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        profile = _profile(request)
        if not _admitted_to(live, profile):
            return Response({
                'success': False, 'data': None,
                'message': 'Join the live to vote.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        poll = get_object_or_404(LivePoll, id=poll_id, live=live)
        if not poll.dispatched_at or not poll.ends_at or poll.ends_at <= timezone.now():
            return Response({
                'success': False, 'data': None,
                'message': 'This poll is closed.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_409_CONFLICT)
        try:
            option = int(request.data.get('option'))
        except (TypeError, ValueError):
            option = -1
        if option < 0 or option >= len(poll.options):
            return Response({
                'success': False, 'data': None,
                'message': 'option is out of range.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        LivePollVote.objects.update_or_create(
            poll=poll, user=profile, defaults={'option': option},
        )
        votes = list(poll.votes.values_list('option', flat=True))
        tally = [0] * len(poll.options)
        for v in votes:
            if 0 <= v < len(tally):
                tally[v] += 1
        # Everyone in the room sees the numbers move, not just the voter.
        try:
            from asgiref.sync import async_to_sync
            from channels.layers import get_channel_layer
            channel_layer = get_channel_layer()
            async_to_sync(channel_layer.group_send)(f'live_{live.id}', {
                'type': 'live_poll_update',
                'data': {
                    'type': 'live_poll_update',
                    'poll_id': str(poll.id),
                    'tally': tally,
                    'total_votes': len(votes),
                },
            })
        except Exception:  # noqa: BLE001 - tally delivery is best-effort
            pass
        return Response({
            'success': True,
            'data': {'tally': tally, 'total_votes': len(votes), 'your_vote': option},
            'message': 'Vote recorded.',
            'errors': None, 'pagination': None,
        })


class LiveNotInterestedView(views.APIView):
    """POST toggles "not interested in this live" for the browser listing."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        profile = _profile(request)
        obj, created = LiveNotInterested.objects.get_or_create(live=live, user=profile)
        if not created:
            obj.delete()
        return Response({
            'success': True,
            'data': {'not_interested': created},
            'message': 'Noted. We will show this live less.' if created else 'Restored.',
            'errors': None, 'pagination': None,
        })


class LiveHostMuteView(views.APIView):
    """POST toggles "never recommend lives from this host"."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, live_id):
        live = get_object_or_404(BuddyLive, id=live_id)
        profile = _profile(request)
        if profile == live.host:
            return Response({
                'success': False, 'data': None,
                'message': "You cannot mute yourself.",
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        obj, created = LiveHostMute.objects.get_or_create(host=live.host, user=profile)
        if not created:
            obj.delete()
        return Response({
            'success': True,
            'data': {'muted': created},
            'message': "You will not be recommended lives from this host." if created else 'Restored.',
            'errors': None, 'pagination': None,
        })
