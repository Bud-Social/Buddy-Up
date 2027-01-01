import logging
import mimetypes
import os
import uuid
import ipaddress
import socket
from datetime import timedelta
from pathlib import PurePosixPath
from urllib.parse import quote, unquote, urlparse

from django.conf import settings
from django.shortcuts import get_object_or_404
from django.db import models as db_models, transaction
from django.db.models.functions import Coalesce
from django.http import FileResponse, Http404
from django.utils import timezone
from django.core.cache import cache
from django.core.files.storage import default_storage
from django.core.files.base import ContentFile
from django.core import signing

from apps.moderation.teen_safety import gate_for_teen

from rest_framework import views, permissions, status
from rest_framework.parsers import MultiPartParser, FormParser
from rest_framework.pagination import PageNumberPagination
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle

from common.utils import validate_file_signature
from common.upload_security import inspect_upload
from .models import (
    Conversation, ConversationPreference, ConversationPromotion, Message,
    MessageReaction, CallLog,
    ConversationMembership, CommunityPost, CommunityPostLike, CommunityPostComment,
    CommunityPostCommentLike,
    CommunityPostRepost, CommunityPostSave, CommunityPostReaction, CommunityPostShare,
    CallSession, CallParticipant, E2EKey,
)
from .serializers import (
    ConversationSerializer, MessageSerializer,
    StartConversationInputSerializer, SendMessageInputSerializer,
    MessageReactionSerializer, CallLogSerializer,
    CommunityMemberSerializer, CommunityPostSerializer, CommunityPostCommentSerializer,
)
from apps.guardians.services import guardian_blocks_new_dms
from apps.profiles.models import (
    BlockRelationship, BuddyRelationship, Profile, BuddySearchProfile,
)
from .blocking import is_blocked_pair, is_conversation_blocked, other_participant
from . import recording as call_recording


def _hide_taken_down(qs, content_type, viewer):
    """Local import keeps `apps.moderation` out of app-load time.

    moderation imports models from several of the apps that import this one.
    """
    from apps.moderation.visibility import hide_taken_down

    return hide_taken_down(qs, content_type, viewer=viewer)


def _hide_limited_posts(qs, viewer):
    """Drop posts held for review from everyone except author and staff.

    The author keeps seeing their own post (with a notice), moderators need it
    for the review, and everyone else must not receive content a pending flag
    says may be harmful.
    """
    if viewer is not None and getattr(viewer, 'is_authenticated', False):
        if viewer.is_staff:
            return qs
        profile = getattr(viewer, 'profile', None)
        if profile is not None:
            return qs.filter(
                db_models.Q(moderation_status='clean')
                | db_models.Q(author=profile)
            )
    return qs.filter(moderation_status='clean')


def _can_view_limited(post, viewer):
    if post.moderation_status == 'clean':
        return True
    if viewer is not None and getattr(viewer, 'is_authenticated', False):
        if viewer.is_staff:
            return True
        profile = getattr(viewer, 'profile', None)
        return profile is not None and post.author_id == profile.user_id
    return False


def _moderation_badges_by_post(post_ids):
    """One query for the check chips of a whole page of community posts."""
    if not post_ids:
        return {}
    from apps.moderation.models import ContentFlag

    out = {}
    rows = ContentFlag.objects.filter(
        content_type='messaging.community_post',
        content_id__in=[str(i) for i in post_ids],
    ).order_by('-created_at')
    for row in rows:
        bucket = out.setdefault(row.content_id, [])
        if len(bucket) < 3:
            bucket.append({
                'reason': row.flag_reason,
                'bias_assessed': row.bias_assessed,
            })
    return out

logger = logging.getLogger(__name__)


def _safe_media_url(value) -> str:
    """Normalise a client-supplied media URL: only http(s), no credentials."""
    if not value or not isinstance(value, str):
        return ''
    cleaned = value.strip()
    if not cleaned:
        return ''
    parsed = urlparse(cleaned)
    if parsed.scheme not in ('http', 'https') or not parsed.hostname:
        return ''
    if parsed.username or parsed.password:
        return ''
    return cleaned[:1000]


def _clean_evidence_links(value):
    """Up to three http(s) links supporting a claim; anything else dropped."""
    if not isinstance(value, (list, tuple)):
        return []
    out = []
    for entry in value:
        if not isinstance(entry, str):
            continue
        url = _safe_media_url(entry)
        if url and url not in out:
            out.append(url)
        if len(out) == 3:
            break
    return out


def _allowed_to_message(requester: Profile, other: Profile) -> bool:
    """Return True if requester can message other."""
    if requester.user_id == other.user_id:
        # Self-messaging ("Message yourself") is always allowed — it's how a
        # personal note/journal channel works.
        return True
    if other.role in ('trainer', 'practitioner') or requester.role in ('trainer', 'practitioner'):
        return True
    is_buddy = BuddyRelationship.objects.filter(
        (db_models.Q(from_user=requester, to_user=other) |
         db_models.Q(from_user=other, to_user=requester)),
        status='confirmed',
    ).exists()
    if is_buddy:
        return True
    # Buddy-search exception: people who meet via Find-a-Buddy can text.
    # Requires BOTH to have opted in, recipient visible to the requester,
    # and no block in either direction.
    recipient_sp = BuddySearchProfile.objects.filter(profile=other).first()
    if recipient_sp is None:
        return False
    if (recipient_sp.visibility or 'public') == 'hidden':
        return False
    if (recipient_sp.visibility or 'public') == 'buddies' and not is_buddy:
        return False
    if not BuddySearchProfile.objects.filter(profile=requester).exists():
        return False
    if is_blocked_pair(requester, other):
        return False
    return True


def _is_confirmed_buddy(a: Profile, b: Profile) -> bool:
    """Symmetric confirmed-buddy check (unique_together is directional)."""
    return BuddyRelationship.objects.filter(
        (db_models.Q(from_user=a, to_user=b) | db_models.Q(from_user=b, to_user=a)),
        status='confirmed',
    ).exists()


def _blocked_conversation_response(conversation, profile):
    """Standard 403 envelope when the DM partner has blocked either party."""
    return Response({
        'success': False, 'data': None,
        'message': 'Messaging is unavailable between you and this person.',
        'errors': None, 'pagination': None,
    }, status=status.HTTP_403_FORBIDDEN)


def _is_public_preview_url(value: str) -> bool:
    """Reject URLs that could make the server request an internal service."""
    from urllib.parse import urlparse

    if len(value) > 2048:
        return False
    parsed = urlparse(value)
    if parsed.scheme not in ('http', 'https') or not parsed.hostname:
        return False
    if parsed.username or parsed.password:
        return False
    try:
        addresses = {
            info[4][0] for info in socket.getaddrinfo(
                parsed.hostname, parsed.port or (443 if parsed.scheme == 'https' else 80),
                type=socket.SOCK_STREAM,
            )
        }
    except (socket.gaierror, ValueError):
        return False
    if not addresses:
        return False
    for address in addresses:
        ip = ipaddress.ip_address(address)
        if (ip.is_private or ip.is_loopback or ip.is_link_local or ip.is_multicast
                or ip.is_reserved or ip.is_unspecified):
            return False
    return True


class _NoRedirectHandler(__import__('urllib.request', fromlist=['HTTPRedirectHandler']).HTTPRedirectHandler):
    """A redirect can turn a safe public URL into an internal request."""
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


class ConversationListView(views.APIView):
    """The conversations in one inbox.

    The inbox is chosen with ``?kind=buddy``: buddy chats live in their own
    inbox so they never mix with the rest of the messaging.
    """
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        kind = request.query_params.get('kind') or 'main'
        profile = request.user.profile
        if kind == 'communities':
            # Community chats the viewer belongs to (is_community conversations).
            conversations = Conversation.objects.filter(
                participants=profile, is_community=True,
            )
        else:
            if kind not in ('main', 'buddy'):
                kind = 'main'
            conversations = Conversation.objects.filter(
                participants=profile,
                kind=kind,
            )
        return self._respond(request, conversations, profile)

    def _respond(self, request, conversations, profile):
        """One annotated, paginated inbox page.

        The old implementation loaded every conversation, every preference
        and then walked every message twice to build unread counts and the
        last-message preview. This keeps the work bounded: blocked DMs and
        archived threads are filtered in SQL, counts are annotations, and the
        latest message is a subquery.
        """
        blocked_ids = set(
            BlockRelationship.objects.filter(
                db_models.Q(blocker=profile) | db_models.Q(blocked=profile),
            ).values_list('blocked_id', flat=True)
        ) | set(
            BlockRelationship.objects.filter(
                db_models.Q(blocker=profile) | db_models.Q(blocked=profile),
            ).values_list('blocker_id', flat=True)
        )
        blocked_ids.discard(profile.user_id)

        archived_ids = ConversationPreference.objects.filter(
            profile=profile, is_archived=True,
        ).values('conversation_id')
        if request.query_params.get('archived') == 'true':
            conversations = conversations.filter(id__in=archived_ids)
        else:
            conversations = conversations.exclude(id__in=archived_ids)

        latest = Message.objects.filter(
            conversation=db_models.OuterRef('pk'), is_deleted=False,
        ).order_by('-created_at')

        # A blocked pair must disappear from the DM inbox, but a blocked
        # member must not hide a group/community conversation from everyone
        # else. Apply the exclusion only to one-to-one conversations; this is
        # also clearer and avoids relying on an aggregate alias in a HAVING
        # clause, which behaved differently across Django/database versions.
        if blocked_ids:
            # Exclude via a subquery computed on a fresh queryset: joining
            # `participants` a second time on this one (already filtered by
            # participant above) raises MultiJoin in Django.
            blocked_dm_ids = Conversation.objects.filter(
                is_group=False,
                is_community=False,
                participants__pk__in=blocked_ids,
            ).values('pk')
            conversations = conversations.exclude(id__in=blocked_dm_ids)

        conversations = conversations.annotate(
            annotated_member_count=db_models.Count('memberships', distinct=True),
            _unread_count=db_models.Count(
                'messages',
                filter=db_models.Q(
                    messages__is_deleted=False, messages__is_read=False,
                ) & ~db_models.Q(messages__sender=profile),
                distinct=True,
            ),
            _viewer_pinned=db_models.Subquery(
                ConversationPreference.objects.filter(
                    conversation=db_models.OuterRef('pk'), profile=profile,
                ).values('is_pinned')[:1]
            ),
            _last_message_body=db_models.Subquery(latest.values('body')[:1]),
            _last_message_type=db_models.Subquery(latest.values('message_type')[:1]),
            _last_message_media_url=db_models.Subquery(latest.values('media_url')[:1]),
            _last_message_sender_name=db_models.Subquery(
                latest.values('sender__display_name')[:1]
            ),
        ).prefetch_related(
            'participants',
            db_models.Prefetch(
                'preferences',
                queryset=ConversationPreference.objects.filter(profile=profile),
                to_attr='_viewer_prefs',
            ),
            db_models.Prefetch(
                'memberships',
                queryset=ConversationMembership.objects.filter(profile=profile),
                to_attr='_viewer_membership',
            ),
            'promotion',
        ).annotate(
            _pinned_sort=Coalesce('_viewer_pinned', db_models.Value(False)),
        ).order_by(
            db_models.F('_pinned_sort').desc(),
            db_models.F('last_message_at').desc(nulls_last=True),
            '-created_at',
        ).distinct()

        paginator = PageNumberPagination()
        paginator.page_size = 50
        page = paginator.paginate_queryset(conversations, request)
        serializer = ConversationSerializer(page, many=True, context={'request': request})
        return Response({
            'success': True,
            'data': serializer.data,
            'message': 'OK',
            'errors': None,
            'pagination': {
                'count': paginator.page.paginator.count,
                'next': paginator.get_next_link(),
                'previous': paginator.get_previous_link(),
            },
        })


class StartConversationView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        if guardian_blocks_new_dms(request.user.profile):
            return Response({
                'success': False, 'data': None,
                'message': 'Your parental co-owner has disabled new conversations.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        input_serializer = StartConversationInputSerializer(data=request.data)
        input_serializer.is_valid(raise_exception=True)
        participant_usernames = input_serializer.validated_data['participants']

        participant_map = {}
        for value in participant_usernames:
            profile = Profile.objects.filter(username=value).first()
            if profile is None:
                try:
                    profile = Profile.objects.filter(user_id=value).first()
                except (TypeError, ValueError):
                    profile = None
            if profile is not None:
                participant_map[str(value)] = profile
        if len(participant_map) != len(set(participant_usernames)):
            return Response({
                'success': False, 'data': None,
                'message': 'One or more users not found.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        participants = [participant_map[value] for value in participant_usernames]
        all_participants = [request.user.profile] + [p for p in participants if p != request.user.profile]

        unauthorized = [
            p for p in all_participants
            if p != request.user.profile and not _allowed_to_message(request.user.profile, p)
        ]
        if unauthorized:
            return Response({
                'success': False, 'data': None,
                'message': 'You can only add confirmed buddies or professionals to a conversation.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        if len(all_participants) == 2:
            other = all_participants[1]
            if not _allowed_to_message(request.user.profile, other):
                return Response({
                    'success': False, 'data': None,
                    'message': 'You must be buddies or interacting with a professional to message.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_403_FORBIDDEN)

            requested_origin = input_serializer.validated_data.get('origin') or 'direct'
            # Only a 1:1 thread can be a discovery thread, and it may only be
            # labelled 'discovery' when the buddy-finder rules actually allow it.
            origin = requested_origin if requested_origin in ('direct', 'discovery', 'buddy') else 'direct'
            kind = 'buddy' if origin == 'discovery' else 'main'
            if origin == 'discovery' and not other:  # defensive
                origin = 'direct'
                kind = 'main'
            conv, created = Conversation.get_or_create_1to1(
                request.user.profile, other, origin=origin, kind=kind,
            )
            return Response({
                'success': True,
                'data': ConversationSerializer(conv, context={'request': request}).data,
                'message': 'Conversation already exists.' if not created else 'Conversation started.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_201_CREATED if created else status.HTTP_200_OK)

        requested_origin = input_serializer.validated_data.get('origin') or 'direct'
        # Only a 1:1 thread can be a discovery thread, and it may only be
        # labelled 'discovery' when the buddy-finder rules actually allow it.
        origin = 'direct'
        kind = 'main'
        if requested_origin == 'discovery' and len(all_participants) == 2:
            origin = 'discovery'
            # A chat opened from the buddy finder belongs to the buddy
            # inbox, not the general one.
            kind = 'buddy'

        conv = Conversation.objects.create(
            is_group=len(all_participants) > 2,
            group_name=input_serializer.validated_data.get('group_name', ''),
            created_by=request.user.profile,
            origin=origin,
            kind=kind,
        )
        conv.participants.set(all_participants)

        return Response({
            'success': True,
            'data': ConversationSerializer(conv, context={'request': request}).data,
            'message': 'Conversation started.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class ConversationDetailView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, conversation_id):
        conv = get_object_or_404(Conversation, id=conversation_id, participants=request.user.profile)
        Message.objects.filter(conversation=conv).exclude(sender=request.user.profile).update(is_read=True)
        serializer = ConversationSerializer(conv, context={'request': request})
        return Response({
            'success': True, 'data': serializer.data, 'message': 'OK',
            'errors': None, 'pagination': None,
        })


class ConversationPreferenceView(views.APIView):
    """Per-user archive/mute/pin state for one conversation."""

    permission_classes = [permissions.IsAuthenticated]

    def patch(self, request, conversation_id):
        conv = get_object_or_404(
            Conversation, id=conversation_id, participants=request.user.profile
        )
        from .models import ConversationPreference

        pref, _ = ConversationPreference.objects.get_or_create(
            conversation=conv, profile=request.user.profile,
        )
        for field in ('is_archived', 'is_muted', 'is_pinned'):
            if field in request.data:
                setattr(pref, field, bool(request.data[field]))
        pref.save()
        serializer = ConversationSerializer(conv, context={'request': request})
        return Response({
            'success': True, 'data': serializer.data,
            'message': 'Conversation preferences updated.',
            'errors': None, 'pagination': None,
        })


class ConversationRenameView(views.APIView):
    """Rename a GROUP conversation. Owner/admin only; 1:1 names are not
    user-settable (they always reflect the partner's profile)."""

    permission_classes = [permissions.IsAuthenticated]

    def patch(self, request, conversation_id):
        conv = get_object_or_404(
            Conversation, id=conversation_id, participants=request.user.profile,
        )
        if not conv.is_group and not conv.is_community:
            return Response({
                'success': False, 'data': None,
                'message': 'Only group conversations can be renamed.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        membership = _get_membership(conv, request.user.profile)
        if not _is_community_manager(membership):
            return Response({
                'success': False, 'data': None,
                'message': 'Only group admins/owners can rename this conversation.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        name = (request.data.get('group_name') or '').strip()
        if not name:
            return Response({
                'success': False, 'data': None,
                'message': 'group_name is required.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if len(name) > 100:
            return Response({
                'success': False, 'data': None,
                'message': 'group_name must be at most 100 characters.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        conv.group_name = name[:100]
        conv.save(update_fields=['group_name'])

        serializer = ConversationSerializer(conv, context={'request': request})
        # Fan out a rename event so other members see the new title live.
        try:
            from asgiref.sync import async_to_sync
            from channels.layers import get_channel_layer
            channel_layer = get_channel_layer()
            group_id = f'conv_{conversation_id}'
            async_to_sync(channel_layer.group_send)(
                group_id,
                {'type': 'conversation_renamed',
                 'data': {'conversation_id': str(conv.id), 'group_name': conv.group_name}},
            )
        except Exception:  # pragma: no cover - best-effort live update
            pass

        return Response({
            'success': True, 'data': serializer.data,
            'message': 'Conversation renamed.',
            'errors': None, 'pagination': None,
        })


# E2E envelope prefix produced by clients (X25519 + AEAD). The server only
# detects/relays it — it never holds private keys or decrypts.
E2E_ENVELOPE_PREFIX = 'e2e:v2:'


def _is_e2e_envelope(body) -> bool:
    return isinstance(body, str) and body.startswith(E2E_ENVELOPE_PREFIX)


class MessageListView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, conversation_id):
        conv = get_object_or_404(Conversation, id=conversation_id, participants=request.user.profile)
        if is_conversation_blocked(conv, request.user.profile):
            return _blocked_conversation_response(conv, request.user.profile)
        before = request.query_params.get('before')
        attachment_type = request.query_params.get('attachment_type', '')
        messages = conv.messages.filter(is_deleted=False).select_related(
            'sender', 'reply_to__sender',
        ).prefetch_related('reactions')
        if before:
            messages = messages.filter(created_at__lt=before)
        if attachment_type:
            type_map = {
                'photo': 'photo',
                'video': 'video',
                'audio': 'voice',
                'document': 'document',
                'link': 'text',
                'location': 'location',
                'poll': 'poll',
                'event': 'event',
            }
            mapped = type_map.get(attachment_type)
            if mapped == 'text':
                messages = messages.filter(message_type='text', media_url='', body__regex=r'https?://')
            elif mapped:
                messages = messages.filter(message_type=mapped)
        # Scan a bounded recent window, not the entire thread. `deleted_for`
        # is a JSON list, so this stays portable across Postgres and SQLite
        # test databases.
        viewer_id = str(request.user.profile.user_id)
        recent = list(messages.order_by('-created_at')[:200])
        messages = [
            message for message in recent
            if viewer_id not in (message.deleted_for or [])
        ][:50]

        serializer = MessageSerializer(
            list(reversed(list(messages))), many=True, context={'request': request}
        )
        return Response({
            'success': True, 'data': serializer.data, 'message': 'OK',
            'errors': None, 'pagination': None,
        })

    def delete(self, request, conversation_id):
        """Clear chat (delete-for-me): hide every message in the thread
        from the caller only, via the per-message ``deleted_for`` list the
        GET above already filters on. Other participants keep their copies.
        """
        conv = get_object_or_404(
            Conversation, id=conversation_id, participants=request.user.profile,
        )
        viewer_id = str(request.user.profile.user_id)
        cleared = 0
        for msg in conv.messages.filter(is_deleted=False).iterator():
            deleted_for = msg.deleted_for or []
            if viewer_id not in deleted_for:
                msg.deleted_for = [*deleted_for, viewer_id]
                msg.save(update_fields=['deleted_for'])
                cleared += 1
        return Response({
            'success': True,
            'data': {'cleared': cleared},
            'message': 'Chat cleared.',
            'errors': None, 'pagination': None,
        })

    def post(self, request, conversation_id):
        conv = get_object_or_404(Conversation, id=conversation_id, participants=request.user.profile)
        if is_conversation_blocked(conv, request.user.profile):
            return _blocked_conversation_response(conv, request.user.profile)
        input_serializer = SendMessageInputSerializer(data=request.data)
        input_serializer.is_valid(raise_exception=True)
        data = input_serializer.validated_data

        reply_to_id = data.get('reply_to_id')
        if reply_to_id and not Message.objects.filter(id=reply_to_id, conversation=conv).exists():
            return Response({
                'success': False, 'data': None,
                'message': 'A reply must reference a message in this conversation.',
                'errors': {'reply_to_id': ['Invalid reply target.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        msg = Message.objects.create(
            conversation=conv,
            sender=request.user.profile,
            message_type=data.get('message_type', 'text'),
            body=data.get('body', ''),
            media_url=data.get('media_url', ''),
            media_mime=data.get('media_mime', ''),
            file_name=data.get('file_name', ''),
            reply_to_id=reply_to_id,
            metadata=data.get('metadata', {}),
            view_once=bool(data.get('view_once')),
            is_encrypted=_is_e2e_envelope(data.get('body', '')),
        )
        conv.last_message_text = msg.body[:200] if msg.body else msg.message_type
        conv.last_message_at = timezone.now()
        conv.save(update_fields=['last_message_text', 'last_message_at'])

        serializer = MessageSerializer(msg, context={'request': request})
        # The write is already committed. A channel-layer outage must not turn
        # this into a 500 or the client retries and sends the message twice.
        _notify_conversation_participants(
            conv, serializer.data, exclude_user_id=request.user.profile.user_id,
        )

        return Response({
            'success': True,
            'data': serializer.data,
            'message': 'Message sent.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class E2EKeyRegisterView(views.APIView):
    """Register/refresh the caller's X25519 E2E public key (public only)."""

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        profile = request.user.profile
        key_id = (request.data.get('key_id') or '').strip()
        public_key = (request.data.get('public_key') or '').strip()
        if not key_id or not public_key:
            return Response({
                'success': False, 'data': None,
                'message': 'key_id and public_key are required.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        E2EKey.objects.update_or_create(
            profile=profile,
            defaults={'key_id': key_id, 'public_key': public_key},
        )
        return Response({
            'success': True, 'data': {'key_id': key_id},
            'message': 'E2E public key registered.', 'errors': None, 'pagination': None,
        })


class E2EKeyByUsernameView(views.APIView):
    """Fetch another user's E2E public key (public only)."""

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, username):
        profile = Profile.objects.filter(username=username).first()
        if profile is None:
            return Response({
                'success': False, 'data': None,
                'message': 'User not found.', 'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)
        key = E2EKey.objects.filter(profile=profile).first()
        if key is None:
            return Response({
                'success': False, 'data': None,
                'message': 'No E2E key for this user yet.', 'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)
        return Response({
            'success': True,
            'data': {'key_id': key.key_id, 'public_key': key.public_key},
            'message': 'OK', 'errors': None, 'pagination': None,
        })


class ConversationKeysView(views.APIView):
    """Public E2E keys of every participant in a conversation (public only)."""

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, conversation_id):
        conv = get_object_or_404(
            Conversation, id=conversation_id, participants=request.user.profile,
        )
        keys = []
        for p in conv.participants.all():
            k = E2EKey.objects.filter(profile=p).first()
            if k is not None:
                keys.append({'username': p.username, 'key_id': k.key_id, 'public_key': k.public_key})
        return Response({
            'success': True, 'data': {'keys': keys},
            'message': 'OK', 'errors': None, 'pagination': None,
        })


def _ensure_confirmed_buddy(a: Profile, b: Profile) -> bool:
    """Create a confirmed BuddyRelationship between a and b if none exists.

    The unique_together is directional, so check both (a,b) and (b,a).
    """
    existing = BuddyRelationship.objects.filter(
        db_models.Q(from_user=a, to_user=b) | db_models.Q(from_user=b, to_user=a),
    ).first()
    if existing is None:
        existing = BuddyRelationship.objects.create(from_user=a, to_user=b, status='confirmed')
    elif existing.status != 'confirmed':
        existing.status = 'confirmed'
        existing.save(update_fields=['status'])
    return True


class ConversationPromoteView(views.APIView):
    """Request that a DM becomes a buddy relationship. Requires the other party to accept."""

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, conversation_id):
        conv = get_object_or_404(Conversation, id=conversation_id, participants=request.user.profile)
        profile = request.user.profile

        other = other_participant(conv, profile)
        if other is None:
            return Response({
                'success': False, 'data': None,
                'message': 'Only one-to-one conversations can become buddies.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        if is_blocked_pair(profile, other):
            return _blocked_conversation_response(conv, profile)

        if _is_confirmed_buddy(profile, other):
            return Response({
                'success': False, 'data': None,
                'message': 'You are already buddies.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_409_CONFLICT)

        promotion, created = ConversationPromotion.objects.get_or_create(
            conversation=conv,
            defaults={'requested_by': profile, 'status': 'pending'},
        )
        if not created and promotion.status != 'pending':
            promotion.status = 'pending'
            promotion.requested_by = profile
            promotion.responded_at = None
            promotion.save(update_fields=['status', 'requested_by', 'responded_at'])

        data = {
            'id': str(promotion.id),
            'conversation_id': str(conv.id),
            'status': promotion.status,
            'requested_by': str(profile.user_id),
            'created_at': promotion.created_at,
        }
        return Response({
            'success': True, 'data': data,
            'message': 'Buddy request sent.' if created else 'Buddy request already pending.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED if created else status.HTTP_200_OK)


class ConversationPromotionRespondView(views.APIView):
    """Accept or decline a pending promotion. Only the other participant may respond."""

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, pk):
        promotion = get_object_or_404(ConversationPromotion, pk=pk)
        conv = promotion.conversation
        profile = request.user.profile

        if not conv.participants.filter(pk=profile.pk).exists():
            return Response({
                'success': False, 'data': None,
                'message': 'You are not a participant in this conversation.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        requester = promotion.requested_by
        other = next(
            (p for p in conv.participants.all() if p.pk != profile.pk), None,
        )
        if other is None or requester is None or requester.pk != other.pk:
            return Response({
                'success': False, 'data': None,
                'message': 'Only the other participant can respond to this request.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        if promotion.status != 'pending':
            return Response({
                'success': False, 'data': None,
                'message': f'This request was already {promotion.status}.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_409_CONFLICT)

        accept = bool(request.data.get('accept', False))
        now = timezone.now()

        if not accept:
            promotion.status = 'declined'
            promotion.responded_at = now
            promotion.save(update_fields=['status', 'responded_at'])
            return Response({
                'success': True,
                'data': {
                    'id': str(promotion.id), 'conversation_id': str(conv.id),
                    'status': promotion.status, 'origin': conv.origin,
                    'promoted_at': conv.promoted_at,
                },
                'message': 'Request declined.', 'errors': None, 'pagination': None,
            })

        with transaction.atomic():
            _ensure_confirmed_buddy(requester, profile)
            promotion.status = 'accepted'
            promotion.responded_at = now
            promotion.save(update_fields=['status', 'responded_at'])
            conv.origin = 'buddy'
            conv.promoted_at = now
            # The chat moves to the buddy inbox rather than sitting in both.
            conv.kind = 'buddy'
            conv.save(update_fields=['origin', 'promoted_at', 'kind'])

        from apps.profiles.buddy_notifications import notify_buddy_accepted
        notify_buddy_accepted(requester.user_id, profile.user_id)

        return Response({
            'success': True,
            'data': {
                'id': str(promotion.id), 'conversation_id': str(conv.id),
                'status': promotion.status, 'origin': conv.origin,
                'promoted_at': conv.promoted_at,
            },
            'message': 'You are now buddies.', 'errors': None, 'pagination': None,
        })


class DeleteMessageView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request, message_id):
        msg = get_object_or_404(Message, id=message_id)
        get_object_or_404(Conversation, id=msg.conversation_id, participants=request.user.profile)
        user_id = str(request.user.profile.user_id)
        delete_for_everyone = request.data.get('for_everyone', False)

        if delete_for_everyone and str(msg.sender.user_id) == user_id:
            msg.soft_delete()
        else:
            if user_id not in msg.deleted_for:
                msg.deleted_for.append(user_id)
                msg.save(update_fields=['deleted_for'])

        return Response({
            'success': True, 'data': None,
            'message': 'Message deleted.',
            'errors': None, 'pagination': None,
        })


class UploadAttachmentView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]
    parser_classes = [MultiPartParser, FormParser]
    throttle_scope = 'upload_attachment'
    throttle_classes = [ScopedRateThrottle]

    ALLOWED_EXTENSIONS = {
        '.jpg', '.jpeg', '.png', '.gif', '.webp', '.heic',
        '.mp4', '.mov', '.webm', '.m4v', '.mpeg', '.mkv',
        '.mp3', '.ogg', '.m4a', '.wav',
        '.pdf', '.doc', '.docx', '.xls', '.xlsx', '.ppt', '.pptx', '.txt',
    }
    MAX_SIZE_MB = 50

    def post(self, request):
        file = request.FILES.get('file')
        if not file:
            logger.warning('UploadAttachmentView: no file provided')
            return Response({
                'success': False, 'data': None,
                'message': 'No file provided.',
                'errors': 'file field is required.', 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        if file.size > self.MAX_SIZE_MB * 1024 * 1024:
            logger.warning('UploadAttachmentView: file too large (%s bytes > %s MB)', file.size, self.MAX_SIZE_MB)
            return Response({
                'success': False, 'data': None,
                'message': f'File exceeds {self.MAX_SIZE_MB} MB limit.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        ext = os.path.splitext(file.name)[1].lower()
        if ext not in self.ALLOWED_EXTENSIONS:
            logger.warning('UploadAttachmentView: extension %s not allowed for file %s', ext, file.name)
            return Response({
                'success': False, 'data': None,
                'message': 'File type not allowed.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        safe, reason, payload = inspect_upload(file, self.ALLOWED_EXTENSIONS)
        if not safe:
            logger.warning('UploadAttachmentView: unsafe file %s: %s', file.name, reason)
            return Response({
                'success': False, 'data': None, 'message': reason,
                'errors': {'file': [reason]}, 'upload_flag': 'unsafe_file', 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        # ── Magic byte validation ────────────────────────────────────────
        chunk = file.read(512)
        file.seek(0)
        if ext in ('.jpg', '.jpeg', '.png', '.gif', '.webp', '.mp4', '.mov', '.webm',
                    '.mp3', '.ogg', '.m4a', '.wav', '.pdf'):
            if not validate_file_signature(chunk, ext):
                logger.warning('UploadAttachmentView: magic bytes mismatch for file %s (ext=%s, chunk[:8]=%s)',
                               file.name, ext, chunk[:8].hex())
                return Response({
                    'success': False, 'data': None,
                    'message': 'File content does not match its extension.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)

        # ── MIME type enforcement ────────────────────────────────────────
        declared_mime = file.content_type or ''
        if declared_mime:
            allowed_prefixes = ('image/', 'video/', 'audio/', 'application/', 'text/')
            if not declared_mime.startswith(allowed_prefixes):
                logger.warning('UploadAttachmentView: MIME %s not allowed for file %s', declared_mime, file.name)
                return Response({
                    'success': False, 'data': None,
                    'message': 'Declared MIME type not allowed.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)

        # ── Stream to storage (avoid full read into memory) ──────────────
        filename = f'messaging/{uuid.uuid4().hex}{ext}'
        saved_name = default_storage.save(filename, ContentFile(payload))
        url = default_storage.url(saved_name)

        return Response({
            'success': True,
            'data': {
                'url': url,
                'mime': declared_mime or '',
                'file_name': file.name,
                'size': file.size,
            },
            'message': 'Uploaded.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


def _storage_path_for_url(url):
    """Return the storage-relative path for one of our own media URLs."""
    if not url:
        return None
    storage_base_path = urlparse(default_storage.url('')).path.rstrip('/') + '/'
    media_path = urlparse(url).path
    if not media_path.startswith(storage_base_path):
        return None
    relative = unquote(media_path[len(storage_base_path):]).lstrip('/')
    parts = PurePosixPath(relative)
    if (not relative.startswith('messaging/') or '..' in parts.parts
            or parts.is_absolute()):
        return None
    return relative


def _view_once_token(message_id, user_id):
    return signing.dumps(
        {'message_id': str(message_id), 'user_id': str(user_id)},
        salt='view-once',
    )


class ServeMessageFileView(views.APIView):
    """
    Authenticated file proxy for message attachments.
    Serves files with security headers instead of exposing raw storage URLs.
    """
    permission_classes = [permissions.IsAuthenticated]

    # View-once links carry their own signed, recipient-bound token because
    # an <img>/<video> tag cannot send an Authorization header.
    permission_classes = [permissions.AllowAny]

    def get(self, request, message_id):
        msg = get_object_or_404(Message, id=message_id)
        is_view_once = bool(msg.view_once)
        if is_view_once:
            token = request.query_params.get('token', '')
            try:
                claims = signing.loads(token, salt='view-once', max_age=120)
            except signing.BadSignature:
                raise Http404('This view-once link has expired.')
            if str(claims.get('message_id')) != str(msg.id):
                raise Http404('Invalid view-once link.')
            owner_id = str(claims.get('user_id', ''))
            if not Conversation.objects.filter(
                id=msg.conversation_id, participants__user_id=owner_id,
            ).exists():
                raise Http404('Invalid view-once link.')
        else:
            if not request.user.is_authenticated:
                return Response({
                    'success': False, 'data': None,
                    'message': 'Authentication credentials were not provided.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_403_FORBIDDEN)
            get_object_or_404(
                Conversation, id=msg.conversation_id, participants=request.user.profile,
            )

        if not msg.media_url:
            raise Http404('No attachment on this message.')
        relative_path = _storage_path_for_url(msg.media_url)
        if not relative_path:
            raise Http404('Attachment is not available through the secure proxy.')

        try:
            attachment = default_storage.open(relative_path, 'rb')
        except (FileNotFoundError, OSError):
            raise Http404('File not found.')

        guessed_type, _ = mimetypes.guess_type(relative_path)
        content_type = guessed_type or 'application/octet-stream'
        response = FileResponse(attachment, content_type=content_type)
        # Office documents and unknown types must download rather than render.
        if content_type.startswith(('image/', 'video/', 'audio/')) or content_type == 'application/pdf':
            response['Content-Disposition'] = 'inline'
        else:
            response['Content-Disposition'] = 'attachment'
        response['X-Content-Type-Options'] = 'nosniff'
        response['X-Frame-Options'] = 'DENY'
        response['Content-Security-Policy'] = "default-src 'none'; media-src 'self'; img-src 'self'"
        if is_view_once:
            # One serve only. Remove the stored object and drop the URL from
            # the message, so cached copies of the old URL are dead too.
            response['Cache-Control'] = 'no-store'
            default_storage.delete(relative_path)
            msg.media_url = ''
            msg.save(update_fields=['media_url', 'updated_at'])
            _notify_conversation_participants(Conversation.objects.get(id=msg.conversation_id), {
                'type': 'view_once_consumed',
                'conversation_id': str(msg.conversation_id),
                'message_id': str(msg.id),
            })
        else:
            response['Cache-Control'] = 'private, max-age=3600'
        return response


class MessageReactionView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, message_id):
        msg = get_object_or_404(Message, id=message_id)
        get_object_or_404(Conversation, id=msg.conversation_id, participants=request.user.profile)
        input_serializer = MessageReactionSerializer(data=request.data)
        input_serializer.is_valid(raise_exception=True)
        emoji = input_serializer.validated_data['emoji']
        obj, created = MessageReaction.objects.get_or_create(
            message=msg, user=request.user.profile, emoji=emoji[:10],
        )
        if not created:
            obj.delete()

        from collections import Counter
        reactions = dict(Counter(msg.reactions.values_list('emoji', flat=True)))
        return Response({
            'success': True, 'data': {'reactions': reactions},
            'message': 'Reaction toggled.',
            'errors': None, 'pagination': None,
        })


class MarkReadView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, conversation_id):
        conv = get_object_or_404(Conversation, id=conversation_id, participants=request.user.profile)
        count = Message.objects.filter(
            conversation=conv,
        ).exclude(sender=request.user.profile).update(is_read=True)
        return Response({
            'success': True,
            'data': {'marked_read': count},
            'message': 'Messages marked as read.',
            'errors': None, 'pagination': None,
        })


class CallLogView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, conversation_id):
        conv = get_object_or_404(Conversation, id=conversation_id, participants=request.user.profile)
        logs = conv.call_logs.select_related('caller', 'callee').order_by('-created_at')[:20]
        serializer = CallLogSerializer(logs, many=True)
        return Response({
            'success': True, 'data': serializer.data, 'message': 'OK',
            'errors': None, 'pagination': None,
        })

    def post(self, request, conversation_id):
        conv = get_object_or_404(Conversation, id=conversation_id, participants=request.user.profile)
        callee_id = request.data.get('callee_id')
        callee = get_object_or_404(Profile, user_id=callee_id)
        if callee == request.user.profile or not conv.participants.filter(pk=callee.pk).exists():
            return Response({
                'success': False, 'data': None,
                'message': 'The callee must be another participant in this conversation.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        call_type = request.data.get('call_type', 'audio')
        call_status = request.data.get('status', 'initiated')
        duration = request.data.get('duration_seconds', 0)

        log = CallLog.objects.create(
            conversation=conv,
            caller=request.user.profile,
            callee=callee,
            call_type=call_type,
            status=call_status,
            duration_seconds=int(duration),
            ended_at=timezone.now() if call_status in ('ended', 'missed', 'declined') else None,
        )
        serializer = CallLogSerializer(log)
        return Response({
            'success': True, 'data': serializer.data, 'message': 'Call log saved.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


def _active_call_session(conv):
    cutoff = timezone.now() - timedelta(hours=6)
    return (
        CallSession.objects
        .filter(conversation=conv, status__in=('ringing', 'active'), created_at__gte=cutoff)
        .select_related('initiated_by')
        .first()
    )


def _notify_conversation_participants(conv, payload, exclude_user_id=None):
    """Best-effort realtime fan-out for a committed conversation event.

    Never let a channel-layer failure turn a successful DB write into a 500:
    clients already have the REST response and will show the message. Losing a
    push is recoverable (the next poll/refetch picks it up); a false 500 makes
    clients retry and duplicate messages.
    """
    from asgiref.sync import async_to_sync
    from channels.layers import get_channel_layer

    try:
        layer = get_channel_layer()
        if layer is None:
            return
        async_to_sync(layer.group_send)(
            f'conversation_{conv.id}',
            {'type': 'chat_message', 'data': payload},
        )
        recipients = conv.participants.all()
        if exclude_user_id:
            recipients = recipients.exclude(user_id=exclude_user_id)
        for participant in recipients:
            async_to_sync(layer.group_send)(
                f'user_{participant.user_id}',
                {'type': 'event_message', 'data': {'type': 'new_message', **payload}},
            )
    except Exception:  # noqa: BLE001
        logger.exception('realtime fan-out failed for conversation=%s', conv.id)


def _canonical_user_id(value):
    """Canonical auth-user id string for a Profile/UUID/str id.

    A Profile's pk IS its ``user`` OneToOne FK, so profile pk, the
    ``user_id`` attname and the auth ``User.id`` are one and the same UUID.
    Clients nevertheless present it in varying textual forms (upper-case,
    hyphen-less hex, profile-pk spelling), so normalise through UUID
    parsing wherever an id is compared or a channel group is named:
    ``UserConsumer`` joins ``user_<canonical auth id>`` and every notify
    path must name that exact group or the event reaches nobody.
    """
    raw = getattr(value, 'user_id', None)
    if raw is None:
        raw = getattr(value, 'pk', value)
    text = str(raw).strip()
    try:
        return str(uuid.UUID(text))
    except (ValueError, TypeError, AttributeError):
        return text


def _user_group_names(participant):
    """Channel group name(s) for one participant, canonicalised + deduped."""
    names = []
    for candidate in (getattr(participant, 'user_id', None), getattr(participant, 'pk', None)):
        if candidate is None:
            continue
        name = f'user_{_canonical_user_id(candidate)}'
        if name not in names:
            names.append(name)
    return names


def _notify_call_members(conv, payload, exclude_user_id=None, only_user_id=None):
    """Push a call event to each intended participant's personal user channel.

    Recipient selection is done on canonical id strings (not ORM
    ``filter(user_id=...)``) so a caller passing a UUID object, a string,
    or a profile-pk spelling all behave identically. One recipient's
    channel-layer failure must not starve the rest of the ring.
    """
    import json

    from asgiref.sync import async_to_sync
    from channels.layers import get_channel_layer
    recipients = []
    wire_payload = {}
    try:
        layer = get_channel_layer()
        if layer is None:
            raise RuntimeError('no channel layer')
        # The channel layer packs with msgpack, which refuses UUID objects.
        wire_payload = json.loads(json.dumps(payload, default=str))
        exclude = _canonical_user_id(exclude_user_id) if exclude_user_id else None
        only = _canonical_user_id(only_user_id) if only_user_id else None
        recipients = []
        for participant in list(conv.participants.all()):
            participant_id = _canonical_user_id(participant)
            if only:
                # A ring invitation is aimed at one person — the added buddy —
                # never at everyone already in the call.
                if participant_id != only:
                    continue
            elif exclude and participant_id == exclude:
                continue
            recipients.append(participant)
            for group in _user_group_names(participant):
                try:
                    async_to_sync(layer.group_send)(
                        group,
                        {'type': 'event_notification', 'data': wire_payload},
                    )
                except Exception:  # noqa: BLE001
                    logger.exception(
                        'call notify failed for conversation=%s group=%s', conv.id, group,
                    )
    except Exception:  # noqa: BLE001
        logger.exception('call notify failed for conversation=%s', conv.id)

    # Device push for rings: the websocket above only reaches a live socket.
    # A callee whose app is backgrounded or killed still gets an FCM push
    # (type 'incoming_call') so the app can ring via CallKeep / on tap.
    if wire_payload.get('type') == 'incoming_call':
        try:
            from apps.notifications.tasks import create_notification

            caller_name = (
                wire_payload.get('from_display_name')
                or wire_payload.get('from_username')
                or 'Someone'
            )
            for recipient in recipients:
                try:
                    create_notification.delay(
                        str(recipient.user_id),
                        'incoming_call',
                        'Incoming call',
                        f'{caller_name} is calling you',
                        {
                            'conversation_id': wire_payload.get('conversation_id', ''),
                            'session_id': wire_payload.get('session_id', ''),
                            'call_type': wire_payload.get('call_type', 'audio'),
                            'from_user_id': wire_payload.get('from_user_id', ''),
                            'from_username': wire_payload.get('from_username', ''),
                            'from_display_name': caller_name,
                            'from_avatar_url': wire_payload.get('from_avatar_url', ''),
                        },
                        dedupe_key=(
                            f"incoming_call:{wire_payload.get('session_id', '')}"
                            f":{recipient.user_id}"
                        ),
                    )
                except Exception:  # noqa: BLE001
                    logger.exception('incoming_call push failed for user=%s', recipient.user_id)
        except Exception:  # noqa: BLE001
            logger.exception('incoming_call push fan-out failed for conversation=%s', conv.id)

class ConversationCallSessionView(views.APIView):
    """Secure multi-party LiveKit calls for a conversation.

    POST   – start or join the conversation's live call; returns short-lived
             LiveKit credentials scoped to this room and membership-verified.
    GET    – fetch the current live session + fresh credentials (rejoin/refresh).
    DELETE – leave the call; ends the session when the last participant leaves,
             or immediately when a two-person call drops to one. A log message
             is written to the chat on the caller's side.
    """
    permission_classes = [permissions.IsAuthenticated]

    MAX_SESSION_AGE = timedelta(hours=6)

    def _active_session(self, conv):
        return _active_call_session(conv)

    @staticmethod
    def _notify_members(conv, payload, exclude_user_id=None):
        """Push a call event to every member's personal user channel."""
        _notify_call_members(conv, payload, exclude_user_id=exclude_user_id)

    def _credentials(self, profile, session, conv):
        from apps.lives.provider_service import generate_livekit_token, get_livekit_url
        token = generate_livekit_token(
            session.room_name,
            identity=str(profile.user_id),
            display_name=profile.display_name,
            avatar_url=getattr(profile, 'avatar_url', '') or '',
            can_publish=True,
            token_expire_sec=int(getattr(settings, 'REALTIME_TOKEN_TTL', 900)),
        )
        participants = (
            session.participants.filter(left_at__isnull=True)
            .select_related('profile')
        )
        return {
            'session_id': str(session.id),
            'status': session.status,
            'call_type': session.call_type,
            'livekit': {
                'provider': getattr(settings, 'REALTIME_TRANSPORT', 'livekit'),
                'url': get_livekit_url(),
                'room': session.room_name,
                'token': token,
                'identity': str(profile.user_id),
            },
            'participants': [
                {
                    'user_id': str(p.profile.user_id),
                    'display_name': p.profile.display_name,
                    'username': p.profile.username,
                    'avatar_url': p.profile.avatar_url or '',
                    'joined_at': p.joined_at.isoformat() if p.joined_at else None,
                }
                for p in participants
            ],
            'conversation': {
                'id': str(conv.id),
                'is_group': conv.is_group,
                'is_community': conv.is_community,
                'group_name': conv.group_name,
                'group_avatar_url': conv.group_avatar_url,
            },
        }

    def post(self, request, conversation_id):
        conv = get_object_or_404(Conversation, id=conversation_id, participants=request.user.profile)
        requested_type = request.data.get('call_type')
        call_type = requested_type if requested_type in ('audio', 'video') else 'audio'

        session = self._active_session(conv)
        is_new = session is None
        if is_new:
            session = CallSession.objects.create(
                conversation=conv,
                initiated_by=request.user.profile,
                call_type=call_type,
                status='ringing',
                room_name=f'convo_{conv.id}',
            )
            conv.call_in_progress = True
            conv.save(update_fields=['call_in_progress'])

        participant, created = CallParticipant.objects.get_or_create(
            session=session, profile=request.user.profile,
        )
        if created or participant.joined_at is None:
            participant.joined_at = timezone.now()
            participant.left_at = None
            participant.declined = False
            participant.save(update_fields=['joined_at', 'left_at', 'declined'])

        # A second active participant promotes ringing → active.
        active_count = session.participants.filter(left_at__isnull=True).count()
        if session.status == 'ringing' and active_count >= 2:
            session.status = 'active'
            session.started_at = session.started_at or timezone.now()
            session.save(update_fields=['status', 'started_at'])

        data = self._credentials(request.user.profile, session, conv)
        data['created'] = is_new

        # Ring everyone else (new session) or announce the join.
        self._notify_members(conv, {
            'type': 'incoming_call' if is_new else 'call_participant_joined',
            'session_id': str(session.id),
            'conversation_id': str(conv.id),
            'call_type': session.call_type,
            'from_user_id': str(request.user.profile.user_id),
            'from_username': request.user.profile.username,
            'from_display_name': request.user.profile.display_name,
            'from_avatar_url': getattr(request.user.profile, 'avatar_url', '') or '',
            'participant_count': active_count,
        }, exclude_user_id=request.user.profile.user_id)

        return Response({'success': True, 'data': data, 'message': 'Joined call.',
                         'errors': None, 'pagination': None})

    def get(self, request, conversation_id):
        conv = get_object_or_404(Conversation, id=conversation_id, participants=request.user.profile)
        session = self._active_session(conv)
        if not session:
            return Response({
                'success': True, 'data': None, 'message': 'No live call.',
                'errors': None, 'pagination': None,
            })
        return Response({
            'success': True,
            'data': self._credentials(request.user.profile, session, conv),
            'message': 'OK', 'errors': None, 'pagination': None,
        })

    @transaction.atomic
    def delete(self, request, conversation_id):
        conv = get_object_or_404(Conversation, id=conversation_id, participants=request.user.profile)
        session = self._active_session(conv)
        if not session:
            return Response({'success': True, 'data': None, 'message': 'No live call.',
                             'errors': None, 'pagination': None})
        now = timezone.now()
        CallParticipant.objects.filter(session=session, profile=request.user.profile).update(left_at=now)

        remaining = session.participants.filter(left_at__isnull=True).count()
        ended = remaining < 2
        if ended:
            # Nobody is left alone on a line to nowhere — the call ends when
            # fewer than two people remain.
            if remaining == 1:
                CallParticipant.objects.filter(session=session, left_at__isnull=True).update(left_at=now)
            session.status = 'ended'
            session.ended_at = now
            session.save(update_fields=['status', 'ended_at'])
            conv.call_in_progress = False
            conv.save(update_fields=['call_in_progress'])
            # Best-effort: seal a running call recording when the call ends.
            try:
                if session.egress_id and session.recording_status == 'recording':
                    call_recording.stop_call_egress(session)
            except Exception:  # noqa: BLE001 — recording must never break hang-up
                logger.exception('failed to stop call recording for session=%s', session.id)
            # Summary row so call history keeps working for DMs and groups alike.
            initiator_id = session.initiated_by_id
            other = (session.participants.exclude(profile_id=initiator_id)
                     .select_related('profile').first())
            # A start only exists once two people were on the line together,
            # so it doubles as the "was the call actually answered" signal.
            was_answered = bool(session.started_at)
            CallLog.objects.create(
                conversation=conv,
                caller=session.initiated_by or request.user.profile,
                callee=(other.profile if other
                        else request.user.profile),
                call_type=session.call_type,
                status='answered' if was_answered else 'missed',
                duration_seconds=session.duration_seconds,
                ended_at=now,
            )
            _write_call_log_message(conv, session, was_answered)
        self._notify_members(conv, {
            'type': 'call_ended' if ended else 'call_participant_left',
            'session_id': str(session.id),
            'conversation_id': str(conv.id),
            'from_user_id': str(request.user.profile.user_id),
            'participant_count': remaining,
        })
        return Response({'success': True, 'data': {'ended': ended}, 'message': 'Left call.',
                         'errors': None, 'pagination': None})


class CallSessionRecordingView(views.APIView):
    """POST /calls/session/<id>/recording/ {action: start|stop}; GET status.

    Participants only. Starting is restricted to the session initiator (or,
    when there is none, the first participant — the host); stopping is open
    to any participant. GET returns the recording status and a presigned
    ``recording_url`` once the recording is ready.
    """
    permission_classes = [permissions.IsAuthenticated]

    def _get_session(self, request, session_id):
        session = get_object_or_404(CallSession, id=session_id)
        profile = getattr(request.user, 'profile', None)
        is_participant = bool(
            profile and session.participants.filter(profile=profile).exists()
        )
        return session, profile, is_participant

    @staticmethod
    def _payload(session):
        status_value = session.recording_status or 'not_recorded'
        return {
            'session_id': str(session.id),
            'status': status_value,
            'recording_status': status_value,
            'recording_url': call_recording.recording_url(session),
            'recording_key': session.recording_key or '',
            'egress_id': session.egress_id or '',
        }

    @staticmethod
    def _forbidden(message):
        return Response({
            'success': False, 'data': None, 'message': message,
            'errors': None, 'pagination': None,
        }, status=status.HTTP_403_FORBIDDEN)

    def get(self, request, session_id):
        session, profile, is_participant = self._get_session(request, session_id)
        if not is_participant:
            return self._forbidden('You are not a participant in this call.')
        return Response({
            'success': True, 'data': self._payload(session), 'message': 'OK',
            'errors': None, 'pagination': None,
        })

    def post(self, request, session_id):
        session, profile, is_participant = self._get_session(request, session_id)
        if not is_participant:
            return self._forbidden('You are not a participant in this call.')
        action = str(request.data.get('action') or '').strip().lower()
        if action not in ('start', 'stop'):
            return Response({
                'success': False, 'data': None,
                'message': "action must be 'start' or 'stop'.",
                'errors': {'action': ["Must be 'start' or 'stop'."]},
                'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        if action == 'start':
            host_profile_id = session.initiated_by_id
            if not host_profile_id:
                first = session.participants.order_by('created_at', 'id').first()
                host_profile_id = first.profile_id if first else None
            if profile.pk != host_profile_id:
                return self._forbidden(
                    'Only the call initiator/host can start recording.'
                )
            try:
                call_recording.start_call_egress(session)
            except Exception:  # noqa: BLE001
                logger.exception('start call egress failed session=%s', session.id)
        else:
            try:
                call_recording.stop_call_egress(session)
            except Exception:  # noqa: BLE001
                logger.exception('stop call egress failed session=%s', session.id)

        session.refresh_from_db()
        return Response({
            'success': True, 'data': self._payload(session),
            'message': 'Recording started.' if action == 'start' else 'Recording stopped.',
            'errors': None, 'pagination': None,
        })


class LinkPreviewView(views.APIView):
    """Fetch Open Graph metadata for a URL to generate link previews."""
    permission_classes = [permissions.IsAuthenticated]
    throttle_scope = 'link_preview'
    throttle_classes = [ScopedRateThrottle]

    def post(self, request):
        url = request.data.get('url', '').strip()
        if not url:
            return Response({'success': False, 'message': 'URL required.'}, status=400)
        if not _is_public_preview_url(url):
            return Response({
                'success': False, 'data': None,
                'message': 'Only public HTTP(S) links can be previewed.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        import urllib.request
        import urllib.parse
        import urllib.error
        import re as re_module

        preview = {'url': url, 'title': '', 'description': '', 'image': '', 'domain': ''}
        try:
            parsed = urllib.parse.urlparse(url)
            preview['domain'] = parsed.netloc or parsed.hostname or url

            req = urllib.request.Request(url, headers={
                'User-Agent': 'BuddyUp/1.0 (+https://buddyup.app)',
                'Accept': 'text/html,application/xhtml+xml',
            })
            opener = urllib.request.build_opener(_NoRedirectHandler())
            with opener.open(req, timeout=5) as resp:
                content_type = (resp.headers.get_content_type() or '').lower()
                content_length = resp.headers.get('Content-Length')
                if content_type not in ('text/html', 'application/xhtml+xml'):
                    raise ValueError('Preview response is not HTML')
                if content_length and int(content_length) > 128 * 1024:
                    raise ValueError('Preview response is too large')
                html = resp.read(128 * 1024).decode('utf-8', errors='ignore')

            og_title = re_module.search(r'<meta\s+[^>]*property=["\']og:title["\'][^>]*content=["\']([^"\']+)["\']', html, re_module.I)
            og_desc = re_module.search(r'<meta\s+[^>]*property=["\']og:description["\'][^>]*content=["\']([^"\']+)["\']', html, re_module.I)
            og_img = re_module.search(r'<meta\s+[^>]*property=["\']og:image["\'][^>]*content=["\']([^"\']+)["\']', html, re_module.I)
            html_title = re_module.search(r'<title>([^<]+)</title>', html, re_module.I)

            if og_title:
                preview['title'] = og_title.group(1)
            elif html_title:
                preview['title'] = html_title.group(1)
            else:
                preview['title'] = preview['domain']

            if og_desc:
                preview['description'] = og_desc.group(1)[:300]
            if og_img:
                preview['image'] = og_img.group(1)
        except Exception:  # noqa: BLE001
            preview['title'] = url

        return Response({
            'success': True, 'data': preview, 'message': 'OK',
            'errors': None, 'pagination': None,
        })


class ForwardMessageView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, message_id):
        original = get_object_or_404(Message, id=message_id, is_deleted=False)
        get_object_or_404(Conversation, id=original.conversation_id, participants=request.user.profile)

        target_conversation_id = request.data.get('conversation_id')
        if not target_conversation_id:
            return Response({'success': False, 'message': 'target conversation_id required.'}, status=400)
        target_conv = get_object_or_404(
            Conversation, id=target_conversation_id, participants=request.user.profile
        )

        msg = Message.objects.create(
            conversation=target_conv,
            sender=request.user.profile,
            message_type=original.message_type,
            body=original.body,
            media_url=original.media_url,
            media_mime=original.media_mime,
            file_name=original.file_name,
            metadata={
                **(original.metadata or {}),
                'forwarded_from': {
                    'message_id': str(original.id),
                    'sender_name': original.sender.display_name,
                    'conversation_id': str(original.conversation_id),
                },
            },
        )
        target_conv.last_message_text = msg.body[:200] or msg.message_type
        target_conv.last_message_at = timezone.now()
        target_conv.save(update_fields=['last_message_text', 'last_message_at'])

        serializer = MessageSerializer(msg, context={'request': request})
        from asgiref.sync import async_to_sync
        from channels.layers import get_channel_layer
        channel_layer = get_channel_layer()
        async_to_sync(channel_layer.group_send)(
            f'conversation_{target_conversation_id}',
            {'type': 'chat_message', 'data': serializer.data},
        )
        for participant in target_conv.participants.exclude(user_id=request.user.profile.user_id):
            async_to_sync(channel_layer.group_send)(
                f'user_{participant.user_id}',
                {'type': 'event_message', 'data': {'type': 'new_message', **serializer.data}},
            )

        return Response({
            'success': True, 'data': serializer.data, 'message': 'Message forwarded.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class CreateGroupConversationView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        participant_ids = request.data.get('participant_ids', [])
        group_name = request.data.get('group_name', 'New Group')
        
        if not participant_ids:
            return Response({'success': False, 'message': 'Participants required.'}, status=400)
            
        profiles = list(Profile.objects.filter(user_id__in=participant_ids))
        unauthorized = [
            profile for profile in profiles
            if profile != request.user.profile and not _allowed_to_message(request.user.profile, profile)
        ]
        if unauthorized:
            return Response({
                'success': False, 'data': None,
                'message': 'You can only add confirmed buddies or professionals to a group.',
            }, status=status.HTTP_403_FORBIDDEN)
        if request.user.profile not in profiles:
            profiles.append(request.user.profile)
            
        conv = Conversation.objects.create(
            is_group=True,
            group_name=group_name,
            created_by=request.user.profile,
            last_message_at=timezone.now(),
        )
        conv.participants.set(profiles)
        
        serializer = ConversationSerializer(conv, context={'request': request})
        return Response({
            'success': True, 'data': serializer.data, 'message': 'Group created.',
        }, status=201)


def _community_roles() -> set:
    return {'owner', 'admin', 'member'}


def _get_membership(conv: Conversation, profile: Profile):
    return ConversationMembership.objects.filter(conversation=conv, profile=profile).first()


def _is_community_manager(membership) -> bool:
    return membership is not None and membership.role in ('owner', 'admin')


def _notify_community_members(conv, payload):
    """Fan out an event to every community participant's user channel."""
    from asgiref.sync import async_to_sync
    from channels.layers import get_channel_layer
    channel_layer = get_channel_layer()
    for participant in conv.participants.all():
        async_to_sync(channel_layer.group_send)(
            f'user_{participant.user_id}',
            {'type': 'event_message', 'data': payload},
        )


def _push_community_notification(recipient_id, notification_type, title, body='', metadata=None):
    from apps.notifications.tasks import create_notification
    create_notification.delay(
        str(recipient_id), notification_type, title, body, metadata or {}
    )


class CommunityListView(views.APIView):
    """List communities I'm in + discoverable public communities; create a community."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        profile = request.user.profile
        # One aggregate for the whole page: member_count must not be N+1.
        annotate = db_models.Count('memberships', distinct=True)
        mine = Conversation.objects.filter(
            is_community=True, participants=profile,
        ).annotate(annotated_member_count=annotate).order_by('-last_message_at')
        discoverable = gate_for_teen(request, Conversation.objects.filter(
            is_community=True, is_public=True,
        ).exclude(participants=profile).annotate(
            annotated_member_count=annotate,
        ), 'messaging.conversation').order_by('-created_at')

        my_data = ConversationSerializer(mine, many=True, context={'request': request}).data
        discover_data = ConversationSerializer(discoverable, many=True, context={'request': request}).data
        return Response({
            'success': True, 'data': {'mine': my_data, 'discover': discover_data},
            'message': 'OK', 'errors': None, 'pagination': None,
        })

    def post(self, request):
        name = (request.data.get('name') or '').strip()
        description = (request.data.get('description') or '').strip()
        cover_url = _safe_media_url(request.data.get('cover_url'))
        group_avatar_url = _safe_media_url(request.data.get('group_avatar_url'))
        group_gym_id = request.data.get('group_gym_id') or request.data.get('gym_id')
        is_public = bool(request.data.get('is_public'))

        if not name:
            return Response({
                'success': False, 'data': None,
                'message': 'A community name is required.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        gym = None
        if group_gym_id:
            from apps.gyms.models import Gym
            gym = Gym.objects.filter(id=group_gym_id).first()

        from .models import _generate_invite_code
        conv = Conversation.objects.create(
            is_group=True,
            is_community=True,
            group_name=name[:100],
            description=description,
            cover_url=cover_url,
            group_avatar_url=group_avatar_url,
            group_gym=gym,
            is_public=is_public,
            invite_code=_generate_invite_code(),
            created_by=request.user.profile,
            last_message_at=timezone.now(),
        )
        conv.participants.add(request.user.profile)
        ConversationMembership.objects.create(
            conversation=conv, profile=request.user.profile, role='owner',
        )

        return Response({
            'success': True,
            'data': ConversationSerializer(conv, context={'request': request}).data,
            'message': 'Community created.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class CommunityDetailView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def _get_community(self, request, community_id):
        conv = get_object_or_404(
            Conversation.objects.annotate(
                annotated_member_count=db_models.Count('memberships', distinct=True),
            ),
            id=community_id, is_community=True,
        )
        return conv

    def get(self, request, community_id):
        conv = self._get_community(request, community_id)
        membership = _get_membership(conv, request.user.profile)
        if not membership and not conv.is_public:
            return Response({
                'success': False, 'data': None,
                'message': 'You are not a member of this community.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        data = ConversationSerializer(conv, context={'request': request}).data
        # The roster is member-only even for public communities; non-members
        # get the count only.
        if membership is not None:
            members = conv.memberships.select_related('profile').order_by(
                db_models.Case(
                    db_models.When(role='owner', then=0),
                    db_models.When(role='admin', then=1),
                    default=2,
                ), 'created_at',
            )
            data['members'] = CommunityMemberSerializer(members, many=True).data
        # Always present, for members and non-members alike.
        data['member_count'] = conv.annotated_member_count
        data['my_role'] = membership.role if membership else None
        return Response({
            'success': True, 'data': data, 'message': 'OK',
            'errors': None, 'pagination': None,
        })

    def patch(self, request, community_id):
        conv = self._get_community(request, community_id)
        membership = _get_membership(conv, request.user.profile)
        if not _is_community_manager(membership):
            return Response({
                'success': False, 'data': None,
                'message': 'Only admins can update community settings.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        if 'name' in request.data:
            name = (request.data.get('name') or '').strip()
            if not name:
                return Response({'success': False, 'message': 'Name required.'}, status=400)
            conv.group_name = name[:100]
        if 'description' in request.data:
            conv.description = (request.data.get('description') or '').strip()
        if 'cover_url' in request.data:
            conv.cover_url = _safe_media_url(request.data.get('cover_url'))
        if 'is_public' in request.data:
            conv.is_public = bool(request.data.get('is_public'))
        if 'group_gym_id' in request.data:
            from apps.gyms.models import Gym
            gym_id = request.data.get('group_gym_id')
            conv.group_gym = Gym.objects.filter(id=gym_id).first() if gym_id else None
        if 'group_avatar_url' in request.data:
            conv.group_avatar_url = _safe_media_url(request.data.get('group_avatar_url'))
        conv.save()

        return Response({
            'success': True,
            'data': ConversationSerializer(conv, context={'request': request}).data,
            'message': 'Community updated.',
            'errors': None, 'pagination': None,
        })


class CommunityJoinView(views.APIView):
    """Join a community by invite code or via a public community's id."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, community_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        profile = request.user.profile

        invite_code = (request.data.get('invite_code') or '').strip().upper()
        if not conv.is_public and conv.invite_code != invite_code:
            return Response({
                'success': False, 'data': None,
                'message': 'Invalid or missing invite code.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        existing = _get_membership(conv, profile)
        if existing:
            return Response({
                'success': True,
                'data': ConversationSerializer(conv, context={'request': request}).data,
                'message': 'Already a member.',
                'errors': None, 'pagination': None,
            })

        conv.participants.add(profile)
        ConversationMembership.objects.create(conversation=conv, profile=profile, role='member')

        _notify_community_members(conv, {
            'type': 'community_member_joined',
            'community_id': str(conv.id),
            'community_name': conv.group_name,
            'user_id': str(profile.user_id),
            'display_name': profile.display_name,
        })
        return Response({
            'success': True,
            'data': ConversationSerializer(conv, context={'request': request}).data,
            'message': 'Joined the community.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class CommunityJoinByCodeView(views.APIView):
    """Join a community using just its invite code."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        invite_code = (request.data.get('invite_code') or '').strip().upper()
        if not invite_code:
            return Response({'success': False, 'message': 'Invite code required.'}, status=400)
        conv = Conversation.objects.filter(is_community=True, invite_code=invite_code).first()
        if not conv:
            return Response({
                'success': False, 'data': None,
                'message': 'No community found for that invite code.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)
        return CommunityJoinView().post(request, str(conv.id))


class CommunityLeaveView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, community_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        profile = request.user.profile
        membership = _get_membership(conv, profile)

        if not membership:
            return Response({'success': False, 'message': 'Not a member.'}, status=400)

        if membership.role == 'owner':
            other_owners = conv.memberships.filter(role='owner').exclude(id=membership.id).exists()
            if not other_owners and conv.memberships.count() > 1:
                return Response({
                    'success': False, 'data': None,
                    'message': 'Transfer ownership before leaving.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)

        membership.delete()
        conv.participants.remove(profile)
        _notify_community_members(conv, {
            'type': 'community_member_left',
            'community_id': str(conv.id),
            'user_id': str(profile.user_id),
        })
        return Response({
            'success': True, 'data': None, 'message': 'Left the community.',
            'errors': None, 'pagination': None,
        })


class CommunityMemberManagementView(views.APIView):
    """Add/remove members and manage roles (manager permission)."""
    permission_classes = [permissions.IsAuthenticated]

    def _conv(self, request, community_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not _is_community_manager(membership):
            return conv, None
        return conv, membership

    def post(self, request, community_id):
        conv, my_membership = self._conv(request, community_id)
        if my_membership is None:
            return Response({'success': False, 'message': 'Admins only.'}, status=403)

        user_ids = request.data.get('user_ids', [])
        if not isinstance(user_ids, list) or not user_ids:
            return Response({'success': False, 'message': 'user_ids required.'}, status=400)

        profiles = list(Profile.objects.filter(user_id__in=user_ids))
        if len(profiles) != len(set(user_ids)):
            return Response({'success': False, 'message': 'Some users not found.'}, status=400)

        added = []
        for profile in profiles:
            if profile.user_id == request.user.profile.user_id or conv.participants.filter(user_id=profile.user_id).exists():
                continue
            conv.participants.add(profile)
            ConversationMembership.objects.create(conversation=conv, profile=profile, role='member')
            added.append(str(profile.user_id))
            _push_community_notification(
                profile.user_id, 'community_invite',
                f'You were added to {conv.group_name}',
                f'{request.user.profile.display_name} added you to a community.',
                {'community_id': str(conv.id), 'community_name': conv.group_name},
            )

        return Response({
            'success': True,
            'data': {'added_user_ids': added},
            'message': 'Members added.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)

    def delete(self, request, community_id, user_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        my_membership = _get_membership(conv, request.user.profile)
        if not _is_community_manager(my_membership):
            return Response({'success': False, 'message': 'Admins only.'}, status=403)

        target_profile = get_object_or_404(Profile, user_id=user_id)
        target_membership = _get_membership(conv, target_profile)
        if not target_membership:
            return Response({'success': False, 'message': 'Not a member.'}, status=400)
        if target_membership.role == 'owner':
            return Response({'success': False, 'message': 'Cannot remove the owner.'}, status=400)
        if target_membership.role == 'admin' and my_membership.role != 'owner':
            return Response({'success': False, 'message': 'Only the owner can remove admins.'}, status=403)

        target_membership.delete()
        conv.participants.remove(target_profile)
        return Response({
            'success': True, 'data': None, 'message': 'Member removed.',
            'errors': None, 'pagination': None,
        })


class CommunityRoleView(views.APIView):
    """Owner-only: promote/demote a member between admin and member."""
    permission_classes = [permissions.IsAuthenticated]

    def patch(self, request, community_id, user_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        my_membership = _get_membership(conv, request.user.profile)
        if my_membership is None or my_membership.role != 'owner':
            return Response({'success': False, 'message': 'Owner only.'}, status=403)

        role = request.data.get('role')
        if role not in ('admin', 'member'):
            return Response({'success': False, 'message': 'role must be admin or member.'}, status=400)

        target = get_object_or_404(ConversationMembership, conversation=conv, profile__user_id=user_id)
        if target.role == 'owner':
            return Response({'success': False, 'message': 'Cannot change the owner role.'}, status=400)
        target.role = role
        target.save(update_fields=['role', 'updated_at'])
        return Response({
            'success': True,
            'data': CommunityMemberSerializer(target).data,
            'message': 'Role updated.',
            'errors': None, 'pagination': None,
        })


class CommunityTransferOwnershipView(views.APIView):
    """Owner-only: transfer ownership to another member."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, community_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        my_membership = _get_membership(conv, request.user.profile)
        if my_membership is None or my_membership.role != 'owner':
            return Response({'success': False, 'message': 'Owner only.'}, status=403)

        target = get_object_or_404(
            ConversationMembership, conversation=conv, profile__user_id=request.data.get('user_id')
        )
        if target.id == my_membership.id:
            return Response({'success': False, 'message': 'You already own this community.'}, status=400)
        my_membership.role = 'admin'
        my_membership.save(update_fields=['role', 'updated_at'])
        target.role = 'owner'
        target.save(update_fields=['role', 'updated_at'])
        return Response({
            'success': True, 'data': None, 'message': 'Ownership transferred.',
            'errors': None, 'pagination': None,
        })


class CommunityInviteView(views.APIView):
    """Owner/admin: rotate the community invite code."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, community_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not _is_community_manager(membership):
            return Response({'success': False, 'message': 'Admins only.'}, status=403)
        from .models import _generate_invite_code
        conv.invite_code = _generate_invite_code()
        conv.save(update_fields=['invite_code', 'updated_at'])
        return Response({
            'success': True, 'data': {'invite_code': conv.invite_code},
            'message': 'Invite code rotated.',
            'errors': None, 'pagination': None,
        })


class CommunityPostListView(views.APIView):
    """Feed of a community's posts; create a post."""
    permission_classes = [permissions.IsAuthenticated]

    def _conv(self, request, community_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        return conv, membership

    def get(self, request, community_id):
        conv, membership = self._conv(request, community_id)
        if membership is None and not conv.is_public:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)

        posts = conv.community_posts.select_related('author').prefetch_related('likes')
        author_id = request.query_params.get('author_id')
        if author_id:
            posts = posts.filter(author__user_id=author_id)
        only_pinned = request.query_params.get('pinned') in ('true', '1')
        if only_pinned:
            posts = posts.filter(is_pinned=True)

        # A community post takedown used to hard-delete the row, so there was
        # nothing to gate. Now it is a visibility state and this listing has to
        # honour it, or a moderator can remove a post that keeps being served.
        posts = _hide_limited_posts(posts, request.user)
        posts, _taken = _hide_taken_down(posts, 'messaging.community_post', request.user)
        post_list = list(posts[:50])

        serializer = CommunityPostSerializer(
            post_list, many=True,
            context={
                'request': request,
                'include_comments': True,
                'moderation_badges_by_post': _moderation_badges_by_post(
                    [p.id for p in post_list]
                ),
            },
        )
        return Response({
            'success': True, 'data': serializer.data, 'message': 'OK',
            'errors': None, 'pagination': None,
        })

    def post(self, request, community_id):
        conv, membership = self._conv(request, community_id)
        if membership is None:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)

        body = (request.data.get('body') or '').strip()
        media_url = (request.data.get('media_url') or '').strip()
        is_pinned = bool(request.data.get('is_pinned'))
        if is_pinned and not _is_community_manager(membership):
            return Response({'success': False, 'message': 'Admins only can pin.'}, status=403)
        if not body and not media_url:
            return Response({'success': False, 'message': 'Body or media required.'}, status=400)

        post = CommunityPost.objects.create(
            conversation=conv,
            author=request.user.profile,
            body=body,
            media_url=media_url,
            media_mime=(request.data.get('media_mime') or '').strip(),
            is_pinned=is_pinned,
            is_personal_experience=bool(request.data.get('is_personal_experience')),
            evidence_links=_clean_evidence_links(request.data.get('evidence_links')),
        )
        _notify_community_members(conv, {
            'type': 'community_post',
            'community_id': str(conv.id),
            'post_id': str(post.id),
            'author_name': request.user.profile.display_name,
        })
        serializer = CommunityPostSerializer(post, context={'request': request})
        return Response({
            'success': True, 'data': serializer.data, 'message': 'Post created.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class CommunityPostDetailView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def _post(self, request, community_id, post_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not membership and not conv.is_public:
            return None, None
        post = get_object_or_404(CommunityPost, id=post_id, conversation=conv)
        if not _can_view_limited(post, request.user):
            return None, membership
        return post, membership

    def get(self, request, community_id, post_id):
        post, membership = self._post(request, community_id, post_id)
        if post is None:
            return Response({'success': False, 'message': 'Post unavailable.'}, status=404)
        serializer = CommunityPostSerializer(
            post, context={'request': request, 'include_comments': True}
        )
        return Response({'success': True, 'data': serializer.data, 'message': 'OK',
                         'errors': None, 'pagination': None})

    def patch(self, request, community_id, post_id):
        post, membership = self._post(request, community_id, post_id)
        if post is None or membership is None:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        is_author = post.author_id == request.user.profile.user_id
        if not is_author and not _is_community_manager(membership):
            return Response({'success': False, 'message': 'Authors or admins only.'}, status=403)

        if 'body' in request.data:
            post.body = (request.data.get('body') or '').strip()
        if 'media_url' in request.data:
            post.media_url = (request.data.get('media_url') or '').strip()
        if 'is_personal_experience' in request.data:
            post.is_personal_experience = bool(request.data.get('is_personal_experience'))
        if 'evidence_links' in request.data:
            post.evidence_links = _clean_evidence_links(request.data.get('evidence_links'))
        if 'is_pinned' in request.data and _is_community_manager(membership):
            post.is_pinned = bool(request.data.get('is_pinned'))
        post.save()

        serializer = CommunityPostSerializer(post, context={'request': request})
        return Response({'success': True, 'data': serializer.data, 'message': 'Post updated.',
                         'errors': None, 'pagination': None})

    def delete(self, request, community_id, post_id):
        post, membership = self._post(request, community_id, post_id)
        if post is None or membership is None:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        is_author = post.author_id == request.user.profile.user_id
        if not is_author and not _is_community_manager(membership):
            return Response({'success': False, 'message': 'Authors or admins only.'}, status=403)
        post.delete()
        return Response({'success': True, 'data': None, 'message': 'Post deleted.',
                         'errors': None, 'pagination': None})


class CommunityPostLikeView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, community_id, post_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not membership and not conv.is_public:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        post = get_object_or_404(CommunityPost, id=post_id, conversation=conv)

        like = CommunityPostLike.objects.filter(post=post, profile=request.user.profile).first()
        if like:
            like.delete()
            post.like_count = max(0, post.like_count - 1)
            post.save(update_fields=['like_count', 'updated_at'])
            liked = False
        else:
            CommunityPostLike.objects.create(post=post, profile=request.user.profile)
            post.like_count += 1
            post.save(update_fields=['like_count', 'updated_at'])
            liked = True
            if post.author_id != request.user.profile.user_id:
                _push_community_notification(
                    post.author.user_id, 'community_reaction',
                    f'{request.user.profile.display_name} reacted to your post',
                    post.body[:100],
                    {'community_id': str(conv.id), 'post_id': str(post.id)},
                )
        return Response({
            'success': True, 'data': {'is_liked': liked, 'like_count': post.like_count},
            'message': 'Like toggled.', 'errors': None, 'pagination': None,
        })


class CommunityPostCommentView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def _post(self, request, community_id, post_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not membership and not conv.is_public:
            return None, None
        post = get_object_or_404(CommunityPost, id=post_id, conversation=conv)
        return post, membership

    def get(self, request, community_id, post_id):
        post, _membership = self._post(request, community_id, post_id)
        if post is None:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        comments = post.comments.select_related('author').prefetch_related('replies').order_by('created_at')
        serializer = CommunityPostCommentSerializer(comments, many=True, context={'request': request})
        return Response({'success': True, 'data': serializer.data, 'message': 'OK',
                         'errors': None, 'pagination': None})

    def post(self, request, community_id, post_id):
        post, _membership = self._post(request, community_id, post_id)
        if post is None:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        body = (request.data.get('body') or '').strip()
        media_type = request.data.get('media_type') or ('text' if body else '')
        if media_type not in {'text', 'image', 'gif', 'sticker', 'video'}:
            media_type = 'text'
        media_url = _safe_media_url(request.data.get('media_url'))
        sticker_pack = (request.data.get('sticker_pack') or '')[:50]
        if media_type == 'text' and not body:
            return Response({'success': False, 'message': 'Comment body required.'}, status=400)
        if media_type in {'image', 'gif', 'video'} and not media_url:
            return Response({'success': False, 'message': 'A media URL is required.'}, status=400)
        if media_type == 'sticker' and not (media_url or body):
            return Response({'success': False, 'message': 'A sticker is required.'}, status=400)
        reply_to_id = request.data.get('reply_to_id')
        if reply_to_id and not post.comments.filter(id=reply_to_id).exists():
            return Response({'success': False, 'message': 'Invalid reply target.'}, status=400)

        comment = CommunityPostComment.objects.create(
            post=post, author=request.user.profile, body=body,
            media_type=media_type, media_url=media_url, sticker_pack=sticker_pack,
            reply_to_id=reply_to_id,
        )
        post.comment_count += 1
        post.save(update_fields=['comment_count', 'updated_at'])

        if post.author_id != request.user.profile.user_id:
            _push_community_notification(
                post.author.user_id, 'community_comment',
                f'{request.user.profile.display_name} commented on your post',
                body[:100] or f'[{media_type} attachment]',
                {'community_id': str(post.conversation_id),
                 'post_id': str(post.id), 'comment_id': str(comment.id)},
            )
        serializer = CommunityPostCommentSerializer(comment, context={'request': request})
        return Response({
            'success': True, 'data': serializer.data, 'message': 'Comment added.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)

    def delete(self, request, community_id, post_id, comment_id):
        post, membership = self._post(request, community_id, post_id)
        if membership is None:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        comment = get_object_or_404(CommunityPostComment, id=comment_id, post=post)
        is_author = comment.author_id == request.user.profile.user_id
        if not is_author and not _is_community_manager(membership):
            return Response({'success': False, 'message': 'Authors or admins only.'}, status=403)
        comment.delete()
        post.comment_count = max(0, post.comment_count - 1)
        post.save(update_fields=['comment_count', 'updated_at'])
        return Response({'success': True, 'data': None, 'message': 'Comment deleted.',
                         'errors': None, 'pagination': None})


class CommunityPostCommentLikeView(views.APIView):
    """Toggle a like on a community post comment."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, community_id, post_id, comment_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not membership and not conv.is_public:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        comment = get_object_or_404(
            CommunityPostComment, id=comment_id, post_id=post_id, post__conversation=conv
        )

        like = CommunityPostCommentLike.objects.filter(
            comment=comment, profile=request.user.profile
        ).first()
        if like:
            like.delete()
            liked = False
        else:
            CommunityPostCommentLike.objects.create(comment=comment, profile=request.user.profile)
            liked = True

        like_count = comment.likes.count()
        return Response({
            'success': True,
            'data': {
                'is_liked': liked,
                'like_count': like_count,
                'reaction_counts': {'❤️': like_count} if like_count else {},
                'user_reaction': '❤️' if liked else None,
            },
            'message': 'Comment like toggled.', 'errors': None, 'pagination': None,
        })


class CommunityPostRepostView(views.APIView):
    """Repost or unrepost a community post."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, community_id, post_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not membership and not conv.is_public:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        post = get_object_or_404(CommunityPost, id=post_id, conversation=conv)

        # Cannot repost your own post
        if post.author_id == request.user.profile.user_id:
            return Response({
                'success': False,
                'message': 'Cannot repost your own post.',
                'errors': None, 'pagination': None,
            }, status=403)

        repost = CommunityPostRepost.objects.filter(
            post=post, profile=request.user.profile
        ).first()
        if repost:
            repost.delete()
            post.repost_count = max(0, post.repost_count - 1)
            post.save(update_fields=['repost_count', 'updated_at'])
            reposted = False
        else:
            CommunityPostRepost.objects.create(post=post, profile=request.user.profile)
            post.repost_count += 1
            post.save(update_fields=['repost_count', 'updated_at'])
            reposted = True
            if post.author_id != request.user.profile.user_id:
                _push_community_notification(
                    post.author.user_id, 'community_repost',
                    f'{request.user.profile.display_name} reposted your post',
                    post.body[:100],
                    {'community_id': str(conv.id), 'post_id': str(post.id)},
                )
        return Response({
            'success': True,
            'data': {
                'is_reposted': reposted,
                'repost_count': post.repost_count,
                'is_self': post.author_id == request.user.profile.user_id,
                'is_buddy': _is_confirmed_buddy(request.user.profile, post.author),
            },
            'message': 'Repost toggled.', 'errors': None, 'pagination': None,
        })


class CommunityPostSaveView(views.APIView):
    """Save or unsave a community post."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, community_id, post_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not membership and not conv.is_public:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        post = get_object_or_404(CommunityPost, id=post_id, conversation=conv)

        save = CommunityPostSave.objects.filter(
            post=post, profile=request.user.profile
        ).first()
        if save:
            save.delete()
            post.save_count = max(0, post.save_count - 1)
            post.save(update_fields=['save_count', 'updated_at'])
            saved = False
        else:
            CommunityPostSave.objects.create(post=post, profile=request.user.profile)
            post.save_count += 1
            post.save(update_fields=['save_count', 'updated_at'])
            saved = True
        return Response({
            'success': True,
            'data': {'is_saved': saved, 'save_count': post.save_count},
            'message': 'Save toggled.', 'errors': None, 'pagination': None,
        })



class CommunityPostReactView(views.APIView):
    """React or unreact to a community post (reaction types beyond like)."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, community_id, post_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not membership and not conv.is_public:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        post = get_object_or_404(CommunityPost, id=post_id, conversation=conv)

        reaction_type = request.data.get('reaction_type', 'fire')
        reaction = CommunityPostReaction.objects.filter(
            post=post, profile=request.user.profile, reaction_type=reaction_type
        ).first()
        if reaction:
            reaction.delete()
            reacted = False
        else:
            CommunityPostReaction.objects.create(
                post=post, profile=request.user.profile, reaction_type=reaction_type
            )
            reacted = True
            if post.author_id != request.user.profile.user_id:
                _push_community_notification(
                    post.author.user_id, 'community_reaction',
                    f'{request.user.profile.display_name} reacted to your post',
                    post.body[:100],
                    {'community_id': str(conv.id), 'post_id': str(post.id)},
                )
        reaction_count = post.reactions.filter(reaction_type=reaction_type).count()
        return Response({
            'success': True,
            'data': {
                'is_reacted': reacted,
                'reaction_type': reaction_type,
                'reaction_count': reaction_count,
            },
            'message': 'Reaction toggled.', 'errors': None, 'pagination': None,
        })



class CommunityPostViewView(views.APIView):
    """Record a view impression for a community post."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, community_id, post_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not membership and not conv.is_public:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        post = get_object_or_404(CommunityPost, id=post_id, conversation=conv)

        # Unique view per user: count once per 24h window, like feed posts
        viewer_profile = request.user.profile
        if viewer_profile.user_id == post.author_id:
            return Response({
                'success': True,
                'data': {'view_count': post.view_count},
                'message': 'View recorded.', 'errors': None, 'pagination': None,
            })
        key = f'community:post_view:{post.id}:{viewer_profile.user_id}'
        first_in_window = cache.add(key, 1, timeout=24 * 60 * 60)
        if not first_in_window:
            return Response({
                'success': True,
                'data': {'view_count': post.view_count},
                'message': 'View recorded.', 'errors': None, 'pagination': None,
            })
        post.view_count += 1
        post.save(update_fields=['view_count', 'updated_at'])
        return Response({
            'success': True,
            'data': {'view_count': post.view_count},
            'message': 'View recorded.', 'errors': None, 'pagination': None,
        })


class CommunityPostShareView(views.APIView):
    """Share a community post."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, community_id, post_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not membership and not conv.is_public:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        post = get_object_or_404(CommunityPost, id=post_id, conversation=conv)

        share = CommunityPostShare.objects.filter(post=post, profile=request.user.profile).first()
        if share:
            # Sharing is an action, not a toggle: repeat shares must not
            # decrement the counter.
            shared = True
        else:
            CommunityPostShare.objects.create(post=post, profile=request.user.profile)
            post.share_count += 1
            post.save(update_fields=['share_count', 'updated_at'])
            shared = True
            if post.author_id != request.user.profile.user_id:
                _push_community_notification(
                    post.author.user_id, 'community_share',
                    f'{request.user.profile.display_name} shared your post',
                    post.body[:100],
                    {'community_id': str(conv.id), 'post_id': str(post.id)},
                )
        return Response({
            'success': True,
            'data': {'shared': shared, 'share_count': post.share_count},
            'message': 'Share recorded.', 'errors': None, 'pagination': None,
        })


class CommunityPostSharesView(views.APIView):
    """GET /messaging/communities/<id>/posts/<id>/shares/ — who shared this post.

    Mirrors the feed share list (recent first, followed accounts floated up) so
    the share sheet can show familiar faces for community posts too.
    """
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, community_id, post_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not membership and not conv.is_public:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        post = get_object_or_404(CommunityPost, id=post_id, conversation=conv)

        profile = request.user.profile
        followed_ids = set(
            profile.following.values_list('followee_id', flat=True)
        ) if hasattr(profile, 'following') else set()

        records = list(
            post.shares.select_related('profile').order_by('-created_at')[:20]
        )
        records.sort(
            key=lambda r: (r.profile_id not in followed_ids, -r.created_at.timestamp())
        )
        return Response({
            'success': True,
            'data': {
                'sharers': [{
                    'username': r.profile.username or '',
                    'display_name': r.profile.display_name or '',
                    'avatar_url': r.profile.avatar_url or '',
                    'channel': 'link',
                    'shared_at': r.created_at.isoformat(),
                    'followed_by_viewer': r.profile_id in followed_ids,
                } for r in records],
            },
            'message': 'OK', 'errors': None, 'pagination': None,
        })


class CommunityPostMediaView(views.APIView):
    """GET /messaging/communities/<id>/posts/<id>/media/ — download post media.

    Proxies the attachment through the backend (CORS-free) and watermarks
    images, matching the feed's download behaviour.
    """
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, community_id, post_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not membership and not conv.is_public:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        post = get_object_or_404(CommunityPost, id=post_id, conversation=conv)
        if not post.media_url:
            return Response({
                'success': False, 'data': None,
                'message': 'No media available to download.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)

        media_type = 'video' if any(
            ext in post.media_url.lower() for ext in ('.mp4', '.mov', '.webm', '.m4v')
        ) else 'image'
        from common.media_download import build_download_response
        return build_download_response(post.media_url, media_type, filename_stem=post.id)


class CommunityPostVideoCardView(views.APIView):
    """POST /messaging/communities/<id>/posts/<id>/video-card/ — video card.

    Mirrors the feed's video card: the client uploads the rendered chrome and
    this endpoint composites the community post's clip into it with ffmpeg,
    keeping the whole clip and its original audio.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, community_id, post_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not membership and not conv.is_public:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        post = get_object_or_404(CommunityPost, id=post_id, conversation=conv)
        if not post.media_url or not any(
            ext in post.media_url.lower() for ext in ('.mp4', '.mov', '.webm', '.m4v', '.mkv')
        ):
            return Response({
                'success': False, 'data': None,
                'message': 'No video available to compose.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)

        from common.video_card import (
            VideoCardError, new_job_id, parse_radius, parse_rect,
            submit_video_card,
        )

        base_png = request.FILES.get('base')
        if not base_png:
            return Response({
                'success': False, 'data': None,
                'message': 'Missing card artwork.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        over_png = request.FILES.get('over')

        safe, reason, base_bytes = inspect_upload(base_png, {'.png', '.jpg', '.jpeg', '.webp'})
        if not safe:
            return Response({'success': False, 'data': None, 'message': reason,
                             'errors': {'base': [reason]}, 'upload_flag': 'unsafe_file', 'pagination': None}, status=400)
        over_bytes = None
        if over_png:
            safe, reason, over_bytes = inspect_upload(over_png, {'.png', '.jpg', '.jpeg', '.webp'})
            if not safe:
                return Response({'success': False, 'data': None, 'message': reason,
                                 'errors': {'over': [reason]}, 'upload_flag': 'unsafe_file', 'pagination': None}, status=400)

        try:
            rect = parse_rect(request.data.get('rect'))
        except VideoCardError as exc:
            return Response({
                'success': False, 'data': None,
                'message': str(exc),
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        radius = parse_radius(request.data.get('radius'))
        link = f"{request.build_absolute_uri('/')[:-1]}/communities/{conv.id}?post={post.id}"
        caption = post.body or ''
        author = post.author.username

        def render():
            from common.video_card import compose_video_card

            return compose_video_card(
                post.media_url, base_bytes, over_bytes, rect, radius=radius,
                link=link, caption=caption, author=author,
            )

        job_id = new_job_id()
        submit_video_card(job_id, render)
        return Response({
            'success': True,
            'data': {'job_id': job_id, 'status': 'pending'},
            'message': 'Rendering the video card.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_202_ACCEPTED)


class CommunityPostVideoCardStatusView(views.APIView):
    """GET /messaging/communities/<id>/posts/<id>/video-card/<job_id>/ — progress."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, community_id, post_id, job_id):
        conv = get_object_or_404(Conversation, id=community_id, is_community=True)
        membership = _get_membership(conv, request.user.profile)
        if not membership and not conv.is_public:
            return Response({'success': False, 'message': 'Not a member.'}, status=403)
        post = get_object_or_404(CommunityPost, id=post_id, conversation=conv)

        from common.video_card import (
            video_card_path, video_card_response, video_card_status,
        )

        job = video_card_status(job_id)
        if not job:
            return Response({
                'success': False, 'data': None,
                'message': 'Unknown video card job.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)

        if job.get('status') == 'failed':
            return Response({
                'success': False, 'data': None,
                'message': job.get('error') or 'Video composition failed.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_503_SERVICE_UNAVAILABLE)

        if job.get('status') != 'ready':
            return Response({
                'success': True,
                'data': {'job_id': job_id, 'status': 'pending'},
                'message': 'Still rendering.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_202_ACCEPTED)

        path = video_card_path(job_id)
        if not path:
            return Response({
                'success': False, 'data': None,
                'message': 'The rendered card is no longer available.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)

        return video_card_response(path, post.id)



def _community_activity_gate(request, community_id):
    """Resolve a community plus the viewer's membership for activity routes.

    Returns ``(conv, membership, error_response)``. Members see everything;
    non-members may read a public community's calendar but never write to it.
    """
    conv = get_object_or_404(Conversation, id=community_id, is_community=True)
    membership = _get_membership(conv, request.user.profile)
    if membership is None and not conv.is_public:
        return conv, membership, Response({
            'success': False, 'data': None,
            'message': 'You are not a member of this community.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_403_FORBIDDEN)
    return conv, membership, None


def _community_manager_required(membership):
    return Response({
        'success': False, 'data': None,
        'message': 'Only community admins can manage activities.',
        'errors': None, 'pagination': None,
    }, status=status.HTTP_403_FORBIDDEN) if not _is_community_manager(membership) else None


class CommunityEventListView(views.APIView):
    """Community calendar events. Read by members (and public visitors), written by admins."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, community_id):
        conv, _membership, error = _community_activity_gate(request, community_id)
        if error:
            return error
        from apps.marketplace.models import MarketplaceEvent
        from apps.marketplace.serializers import MarketplaceEventSerializer

        qs = MarketplaceEvent.objects.filter(
            community=conv, is_cancelled=False,
        ).select_related('creator', 'gym', 'community').order_by('start_datetime')
        if request.query_params.get('scope') != 'all':
            qs = qs.filter(start_datetime__gte=timezone.now())
        return Response({
            'success': True,
            'data': MarketplaceEventSerializer(
                qs[:100], many=True, context={'request': request},
            ).data,
            'message': 'OK', 'errors': None, 'pagination': None,
        })

    def post(self, request, community_id):
        conv, membership, error = _community_activity_gate(request, community_id)
        if error:
            return error
        denied = _community_manager_required(membership)
        if denied:
            return denied

        from .serializers import CommunityEventInputSerializer
        from apps.marketplace.models import MarketplaceEvent
        from apps.marketplace.serializers import MarketplaceEventSerializer

        ser = CommunityEventInputSerializer(data=request.data)
        if not ser.is_valid():
            return Response({
                'success': False, 'data': None, 'message': 'Invalid event.',
                'errors': ser.errors, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        event = MarketplaceEvent.objects.create(
            creator=request.user.profile, community=conv, **ser.validated_data,
        )
        _notify_community_members(conv, {
            'type': 'community_event',
            'community_id': str(conv.id),
            'event_id': str(event.id),
            'title': event.title,
        })
        return Response({
            'success': True,
            'data': MarketplaceEventSerializer(event, context={'request': request}).data,
            'message': 'Event added to the community.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class CommunityEventDetailView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request, community_id, event_id):
        conv, membership, error = _community_activity_gate(request, community_id)
        if error:
            return error
        from apps.marketplace.models import MarketplaceEvent

        event = get_object_or_404(MarketplaceEvent, id=event_id, community=conv)
        if not _is_community_manager(membership) and event.creator_id != request.user.profile.pk:
            return Response({
                'success': False, 'data': None, 'message': 'Only admins can remove activities.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        # Soft-cancel: tickets and history stay intact.
        event.is_cancelled = True
        event.is_published = False
        event.save(update_fields=['is_cancelled', 'is_published'])
        return Response({
            'success': True, 'data': None, 'message': 'Event removed.',
            'errors': None, 'pagination': None,
        })


class CommunityLiveListView(views.APIView):
    """Community lives, both upcoming/scheduled and the ones currently live."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, community_id):
        conv, _membership, error = _community_activity_gate(request, community_id)
        if error:
            return error
        from apps.lives.models import BuddyLive
        from apps.lives.serializers import BuddyLiveSerializer

        qs = BuddyLive.objects.filter(
            community=conv,
        ).select_related('host', 'community').order_by('-scheduled_for', '-created_at')
        if request.query_params.get('scope') != 'all':
            qs = qs.exclude(status='ended')
        return Response({
            'success': True,
            'data': BuddyLiveSerializer(qs[:100], many=True, context={'request': request}).data,
            'message': 'OK', 'errors': None, 'pagination': None,
        })

    def post(self, request, community_id):
        conv, membership, error = _community_activity_gate(request, community_id)
        if error:
            return error
        denied = _community_manager_required(membership)
        if denied:
            return denied

        from .serializers import CommunityLiveInputSerializer
        from apps.lives.models import BuddyLive
        from apps.lives.serializers import BuddyLiveSerializer

        ser = CommunityLiveInputSerializer(data=request.data)
        if not ser.is_valid():
            return Response({
                'success': False, 'data': None, 'message': 'Invalid live.',
                'errors': ser.errors, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        data = ser.validated_data
        live = BuddyLive.objects.create(
            host=request.user.profile,
            community=conv,
            title=data['title'],
            live_type=data['live_type'],
            category=data['category'],
            access=data['access'],
            scheduled_for=data.get('scheduled_for'),
            status='scheduled',
        )
        _notify_community_members(conv, {
            'type': 'community_live',
            'community_id': str(conv.id),
            'live_id': str(live.id),
            'title': live.title,
        })
        return Response({
            'success': True,
            'data': BuddyLiveSerializer(live, context={'request': request}).data,
            'message': 'Live scheduled for the community.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class CommunityLiveDetailView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request, community_id, live_id):
        conv, membership, error = _community_activity_gate(request, community_id)
        if error:
            return error
        from apps.lives.models import BuddyLive

        live = get_object_or_404(BuddyLive, id=live_id, community=conv)
        if not _is_community_manager(membership) and live.host_id != request.user.profile.pk:
            return Response({
                'success': False, 'data': None, 'message': 'Only admins can remove activities.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        if live.status == 'live':
            return Response({
                'success': False, 'data': None,
                'message': 'End the live before removing it.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_409_CONFLICT)
        live.status = 'ended'
        live.save(update_fields=['status'])
        return Response({
            'success': True, 'data': None, 'message': 'Live removed.',
            'errors': None, 'pagination': None,
        })


class CommunityScheduleListView(views.APIView):
    """Community schedule slots (the routines vocabulary, community-scoped)."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, community_id):
        conv, _membership, error = _community_activity_gate(request, community_id)
        if error:
            return error
        from apps.gyms.models import GymRoutinePost
        from apps.gyms.serializers import GymRoutinePostSerializer

        qs = GymRoutinePost.objects.filter(
            community=conv,
        ).select_related('author', 'community').order_by('start_time', '-created_at')
        if request.query_params.get('scope') != 'all':
            qs = qs.filter(start_time__gte=timezone.now())
        return Response({
            'success': True,
            'data': GymRoutinePostSerializer(
                qs[:100], many=True, context={'request': request},
            ).data,
            'message': 'OK', 'errors': None, 'pagination': None,
        })

    def post(self, request, community_id):
        conv, membership, error = _community_activity_gate(request, community_id)
        if error:
            return error
        denied = _community_manager_required(membership)
        if denied:
            return denied

        from .serializers import CommunityScheduleInputSerializer
        from apps.gyms.models import GymRoutinePost
        from apps.gyms.serializers import GymRoutinePostSerializer

        ser = CommunityScheduleInputSerializer(data=request.data)
        if not ser.is_valid():
            return Response({
                'success': False, 'data': None, 'message': 'Invalid schedule.',
                'errors': ser.errors, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        post = GymRoutinePost.objects.create(
            community=conv, author=request.user.profile, **ser.validated_data,
        )
        # Attaching a live stream slot creates the matching BuddyLive, just as
        # the gym schedule does, so a community slot is tappable end to end.
        if post.activity_type == 'live_stream':
            from apps.lives.models import BuddyLive
            live = BuddyLive.objects.create(
                host=request.user.profile,
                community=conv,
                title=post.title or f'{conv.group_name} Live',
                live_type='buddy_circle',
                category='fitness',
                scheduled_for=post.start_time,
                status='scheduled',
            )
            post.linked_live = live
            post.save(update_fields=['linked_live'])
        _notify_community_members(conv, {
            'type': 'community_schedule',
            'community_id': str(conv.id),
            'schedule_id': str(post.id),
            'title': post.title or 'New session',
        })
        return Response({
            'success': True,
            'data': GymRoutinePostSerializer(post, context={'request': request}).data,
            'message': 'Session added to the community schedule.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class CommunityScheduleDetailView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request, community_id, schedule_id):
        conv, membership, error = _community_activity_gate(request, community_id)
        if error:
            return error
        from apps.gyms.models import GymRoutinePost

        post = get_object_or_404(GymRoutinePost, id=schedule_id, community=conv)
        if not _is_community_manager(membership) and post.author_id != request.user.profile.pk:
            return Response({
                'success': False, 'data': None, 'message': 'Only admins can remove activities.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        post.delete()
        return Response({
            'success': True, 'data': None, 'message': 'Session removed.',
            'errors': None, 'pagination': None,
        })


def _write_call_log_message(conv, session, was_answered):
    """Record the call in the chat as one event message on the caller's side.

    The sender is the caller, so it lands on their sent side (green/right)
    and on the recipient's received side — both colours come free from the
    existing bubble styles. Tapping the bubble offers call-back actions.
    """
    initiator = session.initiated_by
    if initiator is None:
        first = session.participants.select_related('profile').first()
        initiator = first.profile if first else None
    if initiator is None:
        return
    duration = int(session.duration_seconds or 0)
    kind = 'Video' if session.call_type == 'video' else 'Voice'
    if was_answered:
        body = f'{kind} call · {duration // 60}:{duration % 60:02d}'
        status_label = 'answered'
    else:
        body = f'Missed {kind.lower()} call'
        status_label = 'missed'
    msg = Message.objects.create(
        conversation=conv,
        sender=initiator,
        message_type='event',
        body=body,
        metadata={'call': {
            'call_type': session.call_type,
            'duration_seconds': duration,
            'status': status_label,
            'session_id': str(session.id),
        }},
    )
    conv.last_message_text = body
    conv.last_message_at = timezone.now()
    conv.save(update_fields=['last_message_text', 'last_message_at'])

    from .serializers import MessageSerializer
    from asgiref.sync import async_to_sync
    from channels.layers import get_channel_layer
    channel_layer = get_channel_layer()
    # The channel layer packs with msgpack, which refuses UUID objects.
    # Round-trip through JSON to flatten everything to wire-safe types.
    import json
    payload = json.loads(json.dumps(MessageSerializer(msg).data, default=str))
    async_to_sync(channel_layer.group_send)(
        f'conversation_{conv.id}', {'type': 'chat_message', 'data': payload},
    )
    for participant in conv.participants.exclude(user_id=initiator.user_id):
        async_to_sync(channel_layer.group_send)(
            f'user_{participant.user_id}',
            {'type': 'event_message', 'data': {'type': 'new_message', **payload}},
        )


class CallSessionAddView(views.APIView):
    """POST /conversations/<id>/calls/session/add/ — pull a confirmed buddy into the live call.

    If the buddy is not a member of this conversation they are added as one,
    and the ring they receive carries the two profiles already in the call
    plus an is_buddies_call flag. Only the added buddy is notified — the
    people already in the call keep talking.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, conversation_id):
        conv = get_object_or_404(Conversation, id=conversation_id, participants=request.user.profile)
        requester = request.user.profile
        session = _active_call_session(conv)
        if not session:
            return Response({'success': False, 'data': None,
                             'message': 'No live call in this conversation.',
                             'errors': None, 'pagination': None},
                            status=status.HTTP_409_CONFLICT)
        # Clients spell the invitee id three ways in the wild (web sends
        # buddy_user_id; other clients send user_id or buddy_id). Coerce
        # whatever arrives to str before the lookup — a non-string value
        # used to crash on .strip() and 500 the ring.
        raw_buddy_id = None
        for key in ('buddy_user_id', 'user_id', 'buddy_id'):
            value = request.data.get(key)
            if value not in (None, ''):
                raw_buddy_id = value
                break
        buddy_id = str(raw_buddy_id).strip() if raw_buddy_id is not None else ''
        if not buddy_id:
            return Response({'success': False, 'data': None,
                             'message': 'buddy_user_id is required.',
                             'errors': {'buddy_user_id': ['Required.']},
                             'pagination': None},
                            status=status.HTTP_400_BAD_REQUEST)
        from django.core.exceptions import ValidationError as DjangoValidationError
        try:
            buddy = (
                Profile.objects.filter(user_id=buddy_id).first()
                or Profile.objects.filter(pk=buddy_id).first()
            )
        except (DjangoValidationError, TypeError, ValueError):
            buddy = None
        if buddy is None:
            return Response({'success': False, 'data': None,
                             'message': 'Buddy not found.',
                             'errors': None, 'pagination': None},
                            status=status.HTTP_404_NOT_FOUND)
        if buddy == requester:
            return Response({'success': False, 'data': None,
                             'message': 'You are already in the call.',
                             'errors': None, 'pagination': None},
                            status=status.HTTP_400_BAD_REQUEST)
        from apps.profiles.models import BuddyRelationship
        is_buddy = BuddyRelationship.objects.filter(
            status='confirmed',
        ).filter(
            db_models.Q(from_user=requester, to_user=buddy)
            | db_models.Q(from_user=buddy, to_user=requester),
        ).exists()
        if not is_buddy:
            return Response({'success': False, 'data': None,
                             'message': 'You can only add confirmed buddies to a call.',
                             'errors': None, 'pagination': None},
                            status=status.HTTP_403_FORBIDDEN)

        if not conv.participants.filter(pk=buddy.pk).exists():
            conv.participants.add(buddy)
        participant, created = CallParticipant.objects.get_or_create(session=session, profile=buddy)
        if not created and participant.left_at is not None:
            participant.left_at = None
            participant.declined = False
            participant.save(update_fields=['left_at', 'declined'])

        participants = [
            {
                'user_id': str(p.profile.user_id),
                'display_name': p.profile.display_name,
                'username': p.profile.username,
                'avatar_url': p.profile.avatar_url or '',
            }
            for p in session.participants.filter(left_at__isnull=True).select_related('profile')
        ]
        _notify_call_members(conv, {
            'type': 'incoming_call',
            'session_id': str(session.id),
            'conversation_id': str(conv.id),
            'call_type': session.call_type,
            'from_user_id': str(requester.user_id),
            'from_username': requester.username,
            'from_display_name': requester.display_name,
            'from_avatar_url': requester.avatar_url or '',
            'is_buddies_call': True,
            'participant_count': len(participants),
            'participants': participants,
        }, only_user_id=buddy.user_id)
        return Response({
            'success': True,
            'data': {
                'session_id': str(session.id),
                'buddy_user_id': str(buddy.user_id),
                'participants': participants,
                'conversation_id': str(conv.id),
            },
            'message': 'Ringing your buddy.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


def _broadcast_call_switch(conv, payloads):
    """Fan a voice->video switch out on BOTH realtime surfaces.

    The conversation group is where both clients render an in-progress
    call (ChatConsumer ``call_signal`` handler forwards the payload), and
    each participant's user channel covers clients whose chat socket is
    not open on this conversation. The previous REST path sent only to
    user channels — and only a ``call_switched_to_video`` type the Flutter
    user socket does not parse — so a web-initiated switch never flipped
    the Flutter call screen. Every participant (answerer included) gets
    every payload; the handlers are idempotent.
    """
    import json

    from asgiref.sync import async_to_sync
    from channels.layers import get_channel_layer
    try:
        layer = get_channel_layer()
        if layer is None:
            return
        wire_payloads = [
            json.loads(json.dumps(payload, default=str)) for payload in payloads
        ]

        def _send(group, message):
            try:
                async_to_sync(layer.group_send)(group, message)
            except Exception:  # noqa: BLE001
                logger.exception('call switch broadcast failed group=%s', group)

        for wire_payload in wire_payloads:
            _send(
                f'conversation_{conv.id}',
                {'type': 'call_signal', 'data': wire_payload},
            )
            for participant in list(conv.participants.all()):
                for group in _user_group_names(participant):
                    _send(
                        group,
                        {'type': 'event_notification', 'data': wire_payload},
                    )
    except Exception:  # noqa: BLE001
        logger.exception('call switch broadcast failed for conversation=%s', conv.id)


class CallSessionSwitchView(views.APIView):
    """POST /conversations/<id>/calls/session/switch/ {accept: bool}

    Accepting flips the session's call_type to video for everyone — fresh
    joins then see a video call. Rejecting leaves it as voice.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, conversation_id):
        conv = get_object_or_404(Conversation, id=conversation_id, participants=request.user.profile)
        session = _active_call_session(conv)
        if not session:
            return Response({'success': False, 'data': None,
                             'message': 'No live call in this conversation.',
                             'errors': None, 'pagination': None},
                            status=status.HTTP_409_CONFLICT)
        if not session.participants.filter(profile=request.user.profile, left_at__isnull=True).exists():
            return Response({'success': False, 'data': None,
                             'message': 'You are not in this call.',
                             'errors': None, 'pagination': None},
                            status=status.HTTP_403_FORBIDDEN)
        def _coerce_accept(value):
            if isinstance(value, bool):
                return value
            if isinstance(value, (int, float)):
                return bool(value)
            if isinstance(value, str):
                return value.strip().lower() in ('true', '1', 'yes')
            return bool(value)

        # Both client shapes are in the wild: REST sends {accept: bool}
        # (web + Flutter repositories) while the WS signal shape carries
        # {accepted: bool} (sometimes nested under data). Accept all of
        # them; bool('false') on the raw value used to accept a decline.
        raw_accept = request.data.get('accept')
        if raw_accept is None:
            raw_accept = request.data.get('accepted')
        if raw_accept is None and isinstance(request.data.get('data'), dict):
            raw_accept = request.data['data'].get(
                'accepted', request.data['data'].get('accept'),
            )
        accept = _coerce_accept(raw_accept) if raw_accept is not None else False

        profile = request.user.profile
        if accept:
            session.call_type = 'video'
            session.save(update_fields=['call_type'])

        def _switch_payload(type_):
            # Flat fields for the web handlers (event.accepted,
            # event.from_display_name) AND a nested data.accepted for the
            # Flutter chat-socket parser (data['data']['accepted']).
            return {
                'type': type_,
                'conversation_id': str(conv.id),
                'session_id': str(session.id),
                'call_type': session.call_type,
                'accepted': accept,
                'accept': accept,
                'from_user_id': str(profile.user_id),
                'from_username': profile.username,
                'from_display_name': profile.display_name,
                'from_avatar_url': getattr(profile, 'avatar_url', '') or '',
                'data': {
                    'accepted': accept,
                    'accept': accept,
                    'call_type': session.call_type,
                },
            }

        payloads = [_switch_payload('call_switch_response')]
        if accept:
            payloads.append(_switch_payload('call_switched_to_video'))
        _broadcast_call_switch(conv, payloads)
        return Response({
            'success': True,
            'data': {
                'session_id': str(session.id),
                'call_type': session.call_type,
                'accepted': accept,
            },
            'message': 'Switched to video.' if accept else 'Call stays voice.',
            'errors': None, 'pagination': None,
        })


class ViewOnceOpenedView(views.APIView):
    """POST /messages/<id>/view-once/ — the recipient opened the payload.

    Marks the message as opened, after which the serializer withholds the
    media URL from everyone but the sender.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, message_id):
        msg = get_object_or_404(
            Message, id=message_id, conversation__participants=request.user.profile,
        )
        if not msg.view_once:
            return Response({
                'success': False, 'data': None,
                'message': 'This message is not view-once.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if msg.sender_id == request.user.profile.pk:
            return Response({
                'success': False, 'data': None,
                'message': 'You cannot open your own view-once message.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        # First open: rotate the stored object to a fresh path so any URL a
        # client captured earlier stops working, and return a short-lived
        # signed proxy URL for the one permitted view.
        media_url = ''
        if not msg.view_once_opened_at:
            old_path = _storage_path_for_url(msg.media_url)
            if old_path:
                extension = PurePosixPath(old_path).suffix
                new_path = f'messaging/viewonce/{uuid.uuid4().hex}{extension}'
                try:
                    with default_storage.open(old_path, 'rb') as source:
                        new_path = default_storage.save(new_path, source)
                    default_storage.delete(old_path)
                    msg.media_url = default_storage.url(new_path)
                except OSError:
                    logger.exception('view-once media rotation failed for message=%s', msg.id)
            msg.view_once_opened_at = timezone.now()
            msg.save(update_fields=['media_url', 'view_once_opened_at', 'updated_at'])
            media_url = request.build_absolute_uri(
                f'/api/v1/messaging/messages/{msg.id}/serve/'
                f'?token={quote(_view_once_token(msg.id, request.user.profile.user_id))}'
            )
            _notify_conversation_participants(Conversation.objects.get(id=msg.conversation_id), {
                'type': 'view_once_opened',
                'conversation_id': str(msg.conversation_id),
                'message_id': str(msg.id),
                'view_once_opened_at': msg.view_once_opened_at.isoformat(),
            })
        return Response({
            'success': True,
            'data': {
                'view_once': True,
                'view_once_opened_at': msg.view_once_opened_at.isoformat() if msg.view_once_opened_at else None,
                'media_url': media_url,
                'media_mime': msg.media_mime,
                'message_type': msg.message_type,
            },
            'message': 'Opened.',
            'errors': None, 'pagination': None,
        })


def _conversation_label(conv, viewer):
    """A readable title for a conversation from the viewer's perspective."""
    if conv.is_group or conv.is_community:
        return conv.group_name or ('Community' if conv.is_community else 'Group')
    other = conv.participants.exclude(pk=viewer.pk).first()
    return getattr(other, 'display_name', None) or 'Conversation'


class CallHistoryView(views.APIView):
    """GET /messaging/calls/ — every call touching the viewer, newest first."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        profile = request.user.profile
        logs = (
            CallLog.objects.filter(db_models.Q(caller=profile) | db_models.Q(callee=profile))
            .select_related('conversation', 'caller', 'callee')
            .order_by('-created_at')[:100]
        )
        # Which of those conversations has a live call right now — one query.
        convo_ids = {log.conversation_id for log in logs}
        active = {}
        if convo_ids:
            active = {
                s.conversation_id: s
                for s in CallSession.objects.filter(
                    conversation_id__in=convo_ids, status__in=('ringing', 'active'),
                ).only('id', 'conversation', 'call_type', 'status')
            }
        data = []
        for log in logs:
            is_outgoing = log.caller_id == profile.pk
            other = log.callee if is_outgoing else log.caller
            live = active.get(log.conversation_id)
            data.append({
                'id': str(log.id),
                'conversation_id': str(log.conversation_id),
                'conversation_label': _conversation_label(log.conversation, profile),
                'counterpart_name': getattr(other, 'display_name', ''),
                'counterpart_username': getattr(other, 'username', ''),
                'counterpart_avatar_url': getattr(other, 'avatar_url', ''),
                'call_type': log.call_type,
                'status': log.status,
                'duration_seconds': log.duration_seconds,
                'is_outgoing': is_outgoing,
                'active_call': {
                    'session_id': str(live.id),
                    'call_type': live.call_type,
                    'status': live.status,
                } if live else None,
                'created_at': log.created_at.isoformat(),
            })
        return Response({
            'success': True, 'data': data, 'message': 'OK',
            'errors': None, 'pagination': None,
        })


class StoriesView(views.APIView):
    """GET /messaging/stories/ — last 24h of moment posts from buddies + followed users.

    Returns authors (not posts), each with their unread-first story list, so
    the messages surface can render a story strip in one round trip.
    """
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        from apps.feed.models import Post
        from apps.profiles.models import BuddyRelationship, FollowRelationship
        from django.db.models import Q as _Q

        profile = request.user.profile
        since = timezone.now() - timedelta(hours=24)

        buddy_rows = BuddyRelationship.objects.filter(
            status='confirmed',
        ).filter(
            _Q(from_user=profile) | _Q(to_user=profile),
        ).values_list('from_user', 'to_user')
        peer_ids = set()
        for a, b in buddy_rows:
            peer_ids.add(a if b == profile.pk else b)
        following_ids = FollowRelationship.objects.filter(
            follower=profile,
        ).values_list('followee_id', flat=True)
        # Always include self so the user sees their own "add / view" slot first.
        ids = peer_ids | set(following_ids) | ({profile.pk} if profile.pk else set())

        if not ids:
            return Response({
                'success': True, 'data': [], 'message': 'OK',
                'errors': None, 'pagination': None,
            })

        from apps.feed.views import _audience_q
        posts = (
            Post.objects.filter(
                post_type='moment', is_deleted=False, moderation_status='clean',
                created_at__gte=since, author_id__in=ids,
            )
            .filter(_audience_q(profile))
            .select_related('author')
            .prefetch_related('reactions')
            .order_by('-created_at')
        )

        from apps.feed.serializers import normalize_reaction as _norm_reaction

        def _story_likes(post):
            liked = False
            count = 0
            for reaction in post.reactions.all():
                if _norm_reaction(reaction.reaction_type) == '💪':
                    count += 1
                    if reaction.author_id == profile.pk and reaction.gym_id is None:
                        liked = True
            return count, liked

        grouped = {}
        order = []
        for post in posts:
            aid = str(post.author_id)
            if aid not in grouped:
                grouped[aid] = {
                    'user': {
                        'user_id': str(post.author.user_id),
                        'username': post.author.username,
                        'display_name': post.author.display_name,
                        'avatar_url': post.author.avatar_url or '',
                        'verification_status': getattr(post.author, 'verification_status', 'none'),
                    },
                    'stories': [],
                    'latest_at': None,
                }
                order.append(aid)
            like_count, liked_by_me = _story_likes(post)
            grouped[aid]['stories'].append({
                'id': str(post.id),
                'body': post.body,
                'media_urls': post.media_urls or [],
                'visibility': post.visibility,
                'created_at': post.created_at.isoformat(),
                'like_count': like_count,
                'liked_by_me': liked_by_me,
            })
            if grouped[aid]['latest_at'] is None:
                grouped[aid]['latest_at'] = post.created_at.isoformat()

        # Pin my own reel to the front, then the rest newest-first.
        self_id = str(profile.pk)
        self_entry = grouped.get(self_id)
        ordered_ids = ([self_entry] if self_entry else []) + [grouped[aid] for aid in order if aid != self_id]
        data = ordered_ids
        return Response({
            'success': True, 'data': data, 'message': 'OK',
            'errors': None, 'pagination': None,
        })


class StoryLikeView(views.APIView):
    """POST /messaging/stories/<id>/like/ — toggle a 💪 like on a story.

    Stories are moment posts, so this toggles the same Reaction row the
    feed uses (reaction_type '💪', personal actor only). Returns the new
    liked state + liker count so clients can update instantly.
    """

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, story_id):
        from apps.feed.models import Post, Reaction
        from apps.feed.serializers import normalize_reaction

        post = get_object_or_404(
            Post, id=story_id, post_type='moment', is_deleted=False,
        )
        profile = request.user.profile
        existing = list(Reaction.objects.filter(
            post=post, author=profile, gym__isnull=True,
        ))
        liked = False
        for reaction in existing:
            if normalize_reaction(reaction.reaction_type) == '💪':
                reaction.delete()
            else:
                reaction.reaction_type = '💪'
                reaction.save(update_fields=['reaction_type', 'updated_at'])
                liked = True
        if not liked and not existing:
            Reaction.objects.create(post=post, author=profile, reaction_type='💪')
            liked = True
        elif existing and any(
            normalize_reaction(r.reaction_type) == '💪' for r in existing
        ) and liked:
            pass
        # Recompute from the DB so delete+create races can't skew the count.
        liked = Reaction.objects.filter(
            post=post, author=profile, gym__isnull=True,
        ).exists() and any(
            normalize_reaction(r.reaction_type) == '💪'
            for r in Reaction.objects.filter(
                post=post, author=profile, gym__isnull=True,
            )
        )
        like_count = sum(
            1 for r in post.reactions.all()
            if normalize_reaction(r.reaction_type) == '💪'
        )
        return Response({
            'success': True,
            'data': {'liked': liked, 'like_count': like_count},
            'message': 'OK', 'errors': None, 'pagination': None,
        })
