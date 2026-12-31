"""
Unified WebSocket consumers for BuddyUp Fit messaging, live rooms, and gym chat.
"""
import hashlib
import time
import logging
from uuid import UUID, uuid4
from channels.generic.websocket import AsyncJsonWebsocketConsumer
from channels.db import database_sync_to_async
from django.core.cache import cache
from django.utils import timezone
from .auth import get_user_from_token, get_token_from_scope
from apps.lives.models import BuddyLive
from apps.lives.access import can_access_live, has_live_admission
from apps.wallet.models import ArtifactTransaction


_viewer_sets: dict[str, set] = {}
logger = logging.getLogger(__name__)

# ─── Per-connection rate limiting (in-memory token bucket) ──────────────────
RATE_LIMITS = {
    'message': (30, 10),          # 30 messages per 10s window
    'call_signal': (60, 10),      # signaling is chatty during ICE negotiation
    'react': (20, 10),
    'read': (30, 10),
    'typing': (20, 10),
    'live_chat': (20, 10),
    'live_reaction': (10, 10),
    'live_gift': (2, 10),
    'live_cohost': (10, 10),
}


class _RateLimiter:
    """Sliding-window limiter scoped to a single socket connection."""

    def __init__(self):
        self._events: dict[str, list[float]] = {}

    def allow(self, key: str) -> bool:
        limit, window = RATE_LIMITS.get(key, (60, 10))
        import time as _time
        now = _time.monotonic()
        bucket = [t for t in self._events.get(key, []) if now - t < window]
        if len(bucket) >= limit:
            self._events[key] = bucket
            return False
        bucket.append(now)
        self._events[key] = bucket
        return True


MAX_BODY_LEN = 4000
MAX_METADATA_BYTES = 8192
ALLOWED_MESSAGE_TYPES = {'text', 'photo', 'video', 'voice', 'document', 'location', 'poll', 'event'}


# ─── Handshake rejection ──────────────────────────────────────────────────────

class HandshakeRejectMixin:
    """Reject a handshake in a way the client can actually read.

    Daphne routes *any* ``websocket.close`` received while the connection is
    still CONNECTING through ``serverReject()``, which discards the close code
    and answers a bare ``HTTP/1.1 403 Access denied``. A client therefore could
    not tell "your token is bad" (4001) from "you are not in this conversation"
    (4003) from "this path does not exist" — every rejection looked identical,
    and every rejection surfaced in the browser as an abnormal close (1006).
    That opacity is what made the mobile handshake failure so slow to find.

    Accepting first and closing immediately afterwards completes the handshake
    with a real 101 and then delivers the close code, so the client sees 4001
    or 4003 and can react (refresh the token, or stop retrying). The trade-off
    is deliberate and worth stating plainly: for the few microseconds between
    the accept and the close the peer holds an open socket. Nothing is joined
    to a group, no handler is registered and no frame is read before the close,
    so that socket is inert — and it is only ever granted to a peer we are
    already refusing.

    Browsers also require the 101 to echo one of the subprotocols they
    offered: a browser sending ``['bearer', <token>]`` that gets a 101 *without*
    a ``Sec-WebSocket-Protocol`` header kills the handshake itself and surfaces
    it as an abnormal close (1006), with no chance to read the close code. So
    no accept in this module is ever called with no arguments when the client
    offered ``bearer`` — every accept selects it (see :meth:`accept_ws`).
    """

    rejected = False

    def accept_ws(self):
        """Accept the socket, echoing ``bearer`` when the client offered it.

        Native clients that send no subprotocols keep the plain accept;
        autobahn refuses to select a protocol the client did not offer, so the
        only protocol ever selected is ``bearer``.
        """
        subs = self.scope.get('subprotocols') or []
        offered = [s.decode() if isinstance(s, bytes) else str(s) for s in subs]
        if 'bearer' in offered:
            return self.accept('bearer')
        return self.accept()

    async def reject(self, code: int, reason: str, **context) -> None:
        """Log why the handshake is being refused, then close with ``code``.

        ``context`` is free-form identifying detail (conversation id, user id)
        so ``podman logs`` answers "who was refused and why" without needing the
        tokens, which are never logged.
        """
        detail = ' '.join(f'{key}={value}' for key, value in context.items())
        logger.warning(
            '%s ws rejected: %s (%s)', type(self).__name__, reason, detail or 'no context',
        )
        self.rejected = True
        await self.accept_ws()
        await self.close(code=code)


# ─── Viewer helpers ───────────────────────────────────────────────────────────

async def _viewer_add(live_id, user_id):
    try:
        cache.sadd(f'live_viewers:{live_id}', user_id)
        cache.expire(f'live_viewers:{live_id}', 3600)
        return cache.scard(f'live_viewers:{live_id}')
    except (AttributeError, TypeError):
        _viewer_sets.setdefault(live_id, set()).add(user_id)
        return len(_viewer_sets[live_id])


async def _viewer_remove(live_id, user_id):
    try:
        cache.srem(f'live_viewers:{live_id}', user_id)
        return cache.scard(f'live_viewers:{live_id}')
    except (AttributeError, TypeError):
        _viewer_sets.get(live_id, set()).discard(user_id)
        return len(_viewer_sets.get(live_id, set()))


# ─── User presence consumer ──────────────────────────────────────────────────

def _canonical_id_text(value):
    """Canonical text form of an id (UUID-normalised when it parses).

    Clients present the same user UUID in varying forms — auth id,
    profile pk (Profile's pk IS its user FK), upper-case or hyphen-less
    spellings. Notify paths address ``user_<canonical auth id>``, so the
    consumer must join exactly that group whatever form arrived in the URL.
    """
    text = str(value).strip()
    try:
        return str(UUID(text))
    except (ValueError, TypeError, AttributeError):
        return text


class UserConsumer(HandshakeRejectMixin, AsyncJsonWebsocketConsumer):
    async def connect(self):
        raw_user_id = str(self.scope['url_route']['kwargs']['user_id']).strip()
        token = get_token_from_scope(self.scope)
        user = await get_user_from_token(token) if token else None
        if not user or user.is_anonymous:
            await self.reject(4001, 'bad token', user_id=raw_user_id)
            return
        auth_id = _canonical_id_text(user.id)
        accepted_ids = {auth_id}
        profile = await database_sync_to_async(
            lambda: getattr(user, 'profile', None)
        )()
        if profile is not None:
            accepted_ids.add(_canonical_id_text(profile.pk))
            profile_user_id = getattr(profile, 'user_id', None)
            if profile_user_id is not None:
                accepted_ids.add(_canonical_id_text(profile_user_id))
        if _canonical_id_text(raw_user_id) not in accepted_ids:
            await self.reject(4001, 'bad token', user_id=raw_user_id)
            return
        # Join under the canonical auth id — the group every REST notify
        # path (incoming_call, switch, add-buddy) sends to.
        self.user_id = auth_id
        self.group_name = f'user_{auth_id}'
        await self.channel_layer.group_add(self.group_name, self.channel_name)
        await self.accept_ws()

        # Mark user as online in cache
        from django.core.cache import cache
        cache.set(f'user_online_{self.user_id}', True, timeout=86400)
        
        # Broadcast presence
        await self.channel_layer.group_send('presence', {
            'type': 'event_presence',
            'data': {'type': 'presence', 'user_id': self.user_id, 'status': 'online'}
        })

    async def disconnect(self, close_code):
        if getattr(self, 'rejected', False):
            return
        if hasattr(self, 'group_name'):
            await self.channel_layer.group_discard(self.group_name, self.channel_name)
        
        if hasattr(self, 'user_id'):
            from django.core.cache import cache
            cache.delete(f'user_online_{self.user_id}')
            await database_sync_to_async(self._update_last_seen)()
            
            await self.channel_layer.group_send('presence', {
                'type': 'event_presence',
                'data': {'type': 'presence', 'user_id': self.user_id, 'status': 'offline'}
            })

    def _update_last_seen(self):
        try:
            from apps.profiles.models import BuddySearchProfile, Profile
            from django.utils import timezone
            if BuddySearchProfile.objects.filter(profile_id=self.user_id, incognito=True).exists():
                return
            Profile.objects.filter(user_id=self.user_id).update(last_seen=timezone.now())
        except Exception:  # noqa: BLE001
            pass

    async def receive_json(self, content, **kwargs):
        pass

    async def event_notification(self, event):
        await self.send_json(event['data'])

    async def post_updated(self, event):
        # Live-linked feed cards (feed/services.broadcast_source_updated):
        # the author's clients re-fetch these post ids instead of keeping
        # the publish-time snapshot.
        await self.send_json({
            'type': 'post.updated',
            'post_ids': event.get('post_ids', []),
        })

    async def event_message(self, event):
        await self.send_json(event['data'])

    async def event_presence(self, event):
        await self.send_json(event['data'])


# ─── Chat consumer (messages + typing + WebRTC signaling) ────────────────────

class ChatConsumer(HandshakeRejectMixin, AsyncJsonWebsocketConsumer):
    """
    Single consumer per conversation handling:
    - Real-time messages
    - Typing start/stop
    - Read receipts
    - Message reactions
    - WebRTC call signaling (offer, answer, ice-candidate, hang-up)
    """

    async def connect(self):
        # Read the route before any auth check so every rejection below can name
        # the conversation it was for.
        self.conversation_id = self.scope['url_route']['kwargs']['conversation_id']

        token = get_token_from_scope(self.scope)
        user = await get_user_from_token(token) if token else None
        if not user or user.is_anonymous:
            await self.reject(
                4001, 'bad token',
                conversation=self.conversation_id,
            )
            return

        self.user = user
        self.user_id = str(user.id)
        self.profile = await database_sync_to_async(
            lambda: getattr(user, 'profile', None)
        )()
        if not self.profile:
            await self.reject(
                4001, 'no profile',
                conversation=self.conversation_id, user=self.user_id,
            )
            return

        # Verify membership
        is_member = await self._is_member()
        if not is_member:
            await self.reject(
                4003, 'not a member',
                conversation=self.conversation_id, user=self.user_id,
            )
            return

        self.group_name = f'conversation_{self.conversation_id}'
        await self.channel_layer.group_add(self.group_name, self.channel_name)
        self._limiter = _RateLimiter()
        await self.accept_ws()

    async def disconnect(self, close_code):
        # A rejected handshake was never added to a group, so there is no
        # presence to announce and nothing to clean up.
        if getattr(self, 'rejected', False):
            return
        if hasattr(self, 'group_name'):
            # Auto-stop typing on disconnect
            await self.channel_layer.group_send(self.group_name, {
                'type': 'typing_event',
                'data': {
                    'type': 'typing_stop',
                    'user_id': str(self.profile.user_id) if hasattr(self, 'profile') and self.profile else '',
                    'username': getattr(self.profile, 'username', '') if hasattr(self, 'profile') else '',
                }
            })
            await self.channel_layer.group_discard(self.group_name, self.channel_name)

    async def receive_json(self, content, **kwargs):
        msg_type = content.get('type', 'message')

        if msg_type == 'message':
            await self._guarded('message', self._handle_message, content)
        elif msg_type == 'typing_start':
            await self._guarded('typing', self._handle_typing, True)
        elif msg_type == 'typing_stop':
            await self._guarded('typing', self._handle_typing, False)
        elif msg_type == 'read':
            await self._guarded('read', self._handle_read, content)
        elif msg_type == 'react':
            await self._guarded('react', self._handle_react, content)
        elif msg_type in ('call_offer', 'call_answer', 'call_ice', 'call_end', 'call_decline', 'call_ringing',
                          'call_switch_request', 'call_switch_response'):
            await self._guarded('call_signal', self._handle_call_signal, msg_type, content)

    async def _guarded(self, limit_key: str, handler, *args):
        """Run a receive handler under the per-connection rate limiter."""
        if not self._limiter.allow(limit_key):
            logger.warning('Rate limited %s from user=%s in conversation=%s',
                           limit_key, getattr(self.profile, 'user_id', '?'), self.conversation_id)
            return
        try:
            await handler(*args)
        except Exception:  # noqa: BLE001
            logger.exception('Error in %s handler for conversation=%s', limit_key, self.conversation_id)

    # ── Message handling ──────────────────────────────────────────────────────

    async def _handle_message(self, content):
        data = content.get('data', {})
        if not isinstance(data, dict):
            return
        body = (data.get('body') or '').strip()[:MAX_BODY_LEN]
        message_type = data.get('message_type', 'text')
        # Validate message_type to allowed values
        if message_type not in ALLOWED_MESSAGE_TYPES:
            message_type = 'text'
        media_url = str(data.get('media_url') or '')[:1000]
        media_mime = str(data.get('media_mime') or '')[:100]
        file_name = str(data.get('file_name') or '')[:255]
        reply_to_id = data.get('reply_to_id') or None
        view_once = bool(data.get('view_once'))
        metadata = data.get('metadata', {})
        if not isinstance(metadata, dict):
            metadata = {}
        if len(str(metadata)) > MAX_METADATA_BYTES:
            metadata = {}

        if not body and not media_url:
            return

        msg = await self._save_message(
            body=body,
            message_type=message_type,
            media_url=media_url,
            media_mime=media_mime,
            file_name=file_name,
            reply_to_id=reply_to_id,
            metadata=metadata,
            view_once=view_once,
        )
        if not msg:
            return

        payload = await self._serialize_message(msg)

        # Broadcast to conversation group
        await self.channel_layer.group_send(self.group_name, {
            'type': 'chat_message',
            'data': payload,
        })

        # Also push to each recipient's user channel for notification badge
        await self._push_to_recipients(payload)

    async def _handle_typing(self, is_typing: bool):
        await self.channel_layer.group_send(self.group_name, {
            'type': 'typing_event',
            'data': {
                'type': 'typing_start' if is_typing else 'typing_stop',
                'user_id': str(self.profile.user_id),
                'username': self.profile.username,
                'display_name': self.profile.display_name,
                'avatar_url': getattr(self.profile, 'avatar_url', ''),
                'conversation_id': self.conversation_id,
            }
        })

    async def _handle_read(self, content):
        message_id = content.get('message_id')
        count = await self._mark_read(message_id)
        await self.channel_layer.group_send(self.group_name, {
            'type': 'read_receipt',
            'data': {
                'type': 'read',
                'conversation_id': self.conversation_id,
                'reader_id': str(self.profile.user_id),
                'message_id': message_id,
                'count': count,
            }
        })

    async def _handle_react(self, content):
        message_id = content.get('message_id')
        emoji = content.get('emoji', '')
        if not message_id or not emoji:
            return
        reactions = await self._toggle_reaction(message_id, emoji)
        await self.channel_layer.group_send(self.group_name, {
            'type': 'reaction_event',
            'data': {
                'type': 'react',
                'conversation_id': self.conversation_id,
                'message_id': message_id,
                'reactions': reactions,
            }
        })

    async def _handle_call_signal(self, signal_type: str, content: dict):
        """Relay WebRTC signaling data to all other members of the conversation."""
        data = content.get('data', {})
        if not isinstance(data, dict):
            return
        # Cap and sanity-check signaling payloads (SDP offers/answers, ICE).
        sdp = data.get('sdp')
        if sdp is not None:
            if not isinstance(sdp, dict) or 'type' not in sdp or len(str(sdp.get('sdp', ''))) > 32_000:
                return
        candidate = data.get('candidate')
        if candidate is not None:
            if isinstance(candidate, dict) and len(str(candidate)) > 2_000:
                return

        payload = {
            'type': signal_type,
            'conversation_id': self.conversation_id,
            'from_user_id': str(self.profile.user_id),
            'from_username': self.profile.username,
            'from_display_name': self.profile.display_name,
            'from_avatar_url': getattr(self.profile, 'avatar_url', ''),
            'data': data,
            'call_type': content.get('call_type') if content.get('call_type') in ('audio', 'video') else 'audio',
        }
        await self.channel_layer.group_send(self.group_name, {
            'type': 'call_signal',
            'data': payload,
            'sender_channel': self.channel_name,
        })
        if signal_type in ('call_offer', 'call_switch_request', 'call_switch_response'):
            await self._push_call_signal_to_recipients(payload)

    # ── Channel layer handlers (broadcast receivers) ──────────────────────────

    async def chat_message(self, event):
        await self.send_json({'type': 'message', **event['data']})

    async def typing_event(self, event):
        # Don't echo typing events back to the sender
        if event['data'].get('user_id') == str(self.profile.user_id):
            return
        await self.send_json(event['data'])

    async def read_receipt(self, event):
        await self.send_json(event['data'])

    async def reaction_event(self, event):
        await self.send_json(event['data'])

    async def call_signal(self, event):
        # Don't relay back to the sender's own channel
        if event.get('sender_channel') == self.channel_name:
            return
        await self.send_json(event['data'])

    # ── DB helpers ────────────────────────────────────────────────────────────

    @database_sync_to_async
    def _is_member(self):
        from .models import Conversation
        from .blocking import any_blocked_with_others
        user_id = self.profile.user_id
        # One query for membership + peer ids, one for the block check.
        participant_ids = list(
            Conversation.objects.filter(id=self.conversation_id)
            .values_list('participants__user_id', flat=True)
        )
        if user_id not in participant_ids:
            return False
        others = [pid for pid in participant_ids if pid != user_id]
        return not any_blocked_with_others(user_id, others)

    @database_sync_to_async
    def _save_message(self, body, message_type, media_url, media_mime, file_name, reply_to_id, metadata, view_once=False):
        from .models import Conversation, Message
        try:
            conv = Conversation.objects.get(id=self.conversation_id)
            if reply_to_id and not Message.objects.filter(
                id=reply_to_id, conversation=conv,
            ).exists():
                logger.warning('Rejected cross-conversation reply target in conversation=%s', self.conversation_id)
                return None
            msg = Message.objects.create(
                conversation=conv,
                sender=self.profile,
                message_type=message_type,
                body=body,
                media_url=media_url,
                media_mime=media_mime,
                file_name=file_name,
                reply_to_id=reply_to_id,
                metadata=metadata or {},
                view_once=view_once,
            )
            conv.last_message_text = body[:200] if body else message_type
            conv.last_message_at = timezone.now()
            conv.save(update_fields=['last_message_text', 'last_message_at'])
            return msg
        except Exception as exc:  # noqa: BLE001
            logger.exception('ChatConsumer._save_message error: %s', exc)
            return None

    @database_sync_to_async
    def _serialize_message(self, msg):
        reply_data = None
        if msg.reply_to_id:
            try:
                r = msg.reply_to
                reply_data = {
                    'id': str(r.id),
                    'body': r.body[:100],
                    'sender_name': r.sender.display_name,
                }
            except Exception:  # noqa: BLE001
                pass
        return {
            'id': str(msg.id),
            'conversation_id': str(msg.conversation_id),
            'sender_id': str(msg.sender.user_id),
            'message_type': msg.message_type,
            'body': msg.body,
            # View-once media is only handed out by the consume endpoint.
            'media_url': '' if msg.view_once else msg.media_url,
            'media_mime': msg.media_mime,
            'file_name': msg.file_name,
            'reply_to_id': str(msg.reply_to_id) if msg.reply_to_id else None,
            'reply_data': reply_data,
            'metadata': msg.metadata,
            'is_read': msg.is_read,
            'view_once': msg.view_once,
            'view_once_opened_at': msg.view_once_opened_at.isoformat() if msg.view_once_opened_at else None,
            'reactions': {},
            'sender_data': {
                'username': msg.sender.username,
                'display_name': msg.sender.display_name,
                'avatar_url': msg.sender.avatar_url or '',
                'verification_status': msg.sender.verification_status or 'none',
                'role': msg.sender.role or 'user',
            },
            'created_at': msg.created_at.isoformat(),
        }

    @database_sync_to_async
    def _push_to_recipients(self, payload):
        from .models import Conversation
        from asgiref.sync import async_to_sync
        from channels.layers import get_channel_layer
        channel_layer = get_channel_layer()
        try:
            conv = Conversation.objects.prefetch_related('participants').get(id=self.conversation_id)
            for participant in conv.participants.exclude(user_id=self.profile.user_id):
                async_to_sync(channel_layer.group_send)(
                    f'user_{participant.user_id}',
                    {'type': 'event_message', 'data': {'type': 'new_message', **payload}},
                )
        except Exception:  # noqa: BLE001
            pass

    @database_sync_to_async
    def _push_call_signal_to_recipients(self, payload):
        from .models import Conversation
        from asgiref.sync import async_to_sync
        from channels.layers import get_channel_layer
        channel_layer = get_channel_layer()
        try:
            conv = Conversation.objects.prefetch_related('participants').get(id=self.conversation_id)
            for participant in conv.participants.exclude(user_id=self.profile.user_id):
                async_to_sync(channel_layer.group_send)(
                    f'user_{participant.user_id}',
                    {'type': 'event_notification', 'data': {'type': 'incoming_call', **payload}},
                )
        except Exception:  # noqa: BLE001
            pass

    @database_sync_to_async
    def _mark_read(self, message_id=None):
        from .models import Conversation, Message
        conv = Conversation.objects.get(id=self.conversation_id)
        qs = Message.objects.filter(conversation=conv).exclude(sender=self.profile)
        if message_id:
            qs = qs.filter(id=message_id)
        return qs.update(is_read=True)

    @database_sync_to_async
    def _toggle_reaction(self, message_id, emoji):
        from .models import Message, MessageReaction
        from collections import Counter
        try:
            msg = Message.objects.get(id=message_id, conversation_id=self.conversation_id)
            obj, created = MessageReaction.objects.get_or_create(
                message=msg, user=self.profile, emoji=emoji[:10]
            )
            if not created:
                obj.delete()
            return dict(Counter(msg.reactions.values_list('emoji', flat=True)))
        except Exception:  # noqa: BLE001
            return {}


# ─── Live stream consumer ────────────────────────────────────────────────────

class LiveConsumer(HandshakeRejectMixin, AsyncJsonWebsocketConsumer):
    # Event types a live-room client may send. Anything else is dropped.
    ALLOWED_EVENT_TYPES = {
        'chat', 'reaction', 'gift', 'cohost_invite', 'cohost_request',
        'cohost_response', 'cohost_removed', 'feedback_pin',
    }
    # Only the live's host may broadcast these (verified against DB records).
    HOST_ONLY_EVENT_TYPES = {'cohost_invite', 'cohost_removed'}
    # Host or a registered co-host.
    COHOST_EVENT_TYPES = {'cohost_response'}

    async def connect(self):
        self.live_id = self.scope['url_route']['kwargs']['live_id']
        self.group_name = f'live_{self.live_id}'
        self.viewer_key = f'live_viewers:{self.live_id}'

        token = get_token_from_scope(self.scope)
        self.user = await get_user_from_token(token) if token else None

        if not self.user or self.user.is_anonymous:
            await self.reject(4001, 'bad token', live=self.live_id)
            return

        self.user_id = str(self.user.id)
        self._limiter = _RateLimiter()
        self.profile = await database_sync_to_async(lambda: getattr(self.user, 'profile', None))()
        if not await database_sync_to_async(self._may_connect)():
            await self.reject(4003, 'not allowed to view live', live=self.live_id, user=self.user_id)
            return

        await self.channel_layer.group_add(self.group_name, self.channel_name)
        await self.accept_ws()

        viewer_count = await _viewer_add(self.live_id, self.user_id)
        await self.channel_layer.group_send(self.group_name, {
            'type': 'live_viewer_count',
            'data': {'type': 'live_viewer_count', 'count': viewer_count},
        })
        await database_sync_to_async(self._update_viewer_peak)(viewer_count)
        await self.send_json({
            'type': 'connected',
            'data': {'user_id': self.user_id, 'live_id': self.live_id, 'viewer_count': viewer_count},
        })
        # A first-time viewer is announced in the chat as a system line, the
        # way a doorman nods. Hosts and co-hosts are skipped — they are not
        # "joining", and the host must not badge themselves.
        welcome = await database_sync_to_async(self._welcome_if_first_join)()
        if welcome:
            await self.channel_layer.group_send(self.group_name, {
                'type': 'live_chat',
                'data': {
                    'type': 'live_chat',
                    'system': 'join',
                    'user_id': None,
                    'display_name': '',
                    'avatar_url': '',
                    'message': welcome,
                    'timestamp': time.time(),
                },
            })

    async def disconnect(self, close_code):
        if getattr(self, 'rejected', False):
            return
        await self.channel_layer.group_discard(self.group_name, self.channel_name)
        if hasattr(self, 'user_id'):
            viewer_count = await _viewer_remove(self.live_id, self.user_id)
            await self.channel_layer.group_send(self.group_name, {
                'type': 'live_viewer_count',
                'data': {'type': 'live_viewer_count', 'count': viewer_count},
            })
            await database_sync_to_async(self._mark_attendee_left)()

    def _mark_attendee_left(self):
        try:
            from apps.lives.models import LiveAttendee
            LiveAttendee.objects.filter(
                live_id=self.live_id, user=self.profile, left_at__isnull=True,
            ).update(left_at=timezone.now())
        except Exception:  # noqa: BLE001
            pass

    def _may_connect(self):
        try:
            live = BuddyLive.objects.prefetch_related('co_hosts', 'attendees').get(id=self.live_id)
        except BuddyLive.DoesNotExist:
            return False
        return can_access_live(live, self.profile) and has_live_admission(live, self.profile)

    def _welcome_if_first_join(self):
        """Return the welcome line, or None. First join per (live, user) only."""
        profile = getattr(self, 'profile', None)
        if profile is None:
            return None
        try:
            live = BuddyLive.objects.only('id', 'host_id').get(id=self.live_id)
        except BuddyLive.DoesNotExist:
            return None
        if live.host_id == profile.pk:
            return None
        if live.co_hosts.filter(pk=profile.pk).exists():
            return None
        name = profile.display_name or profile.username or 'Someone'
        key = f'live_welcomed:{self.live_id}:{profile.pk}'
        try:
            first = cache.add(key, '1', timeout=21600)
        except Exception:  # noqa: BLE001 - locmem fallback behaves the same
            first = self._viewer_sets_add(key)
        return f'{name} joined the live' if first else None

    @staticmethod
    def _viewer_sets_add(key):
        global _viewer_sets
        bucket = _viewer_sets.setdefault(f'welcomes:{key}', set())
        if key in bucket:
            return False
        bucket.add(key)
        return True

    def _update_viewer_peak(self, viewer_count):
        try:
            live = BuddyLive.objects.get(id=self.live_id)
            if viewer_count > live.viewer_peak:
                live.viewer_peak = viewer_count
                live.save(update_fields=['viewer_peak'])
        except BuddyLive.DoesNotExist:
            pass

    async def _process_gift(self, artifact_type: str, quantity, gift_key=None):
        return await database_sync_to_async(self._settle_gift)(artifact_type, quantity, gift_key)

    def _settle_gift(self, artifact_type: str, quantity, gift_key=None):
        """Atomically settle a live-room gift.

        Balance debit, host credit and the transaction rows all commit in a
        single transaction. The sender's debit row carries a deterministic
        ``tx_ref`` (unique constraint) so a replayed WebSocket event is
        recognised and returned without charging the sender a second time.
        """
        from django.db import IntegrityError, transaction as db_transaction
        from apps.wallet.utils import platform_cut, transfer_artifacts
        from apps.wallet.serializers import ARTIFACT_VALUES, PLATFORM_CUTS

        if not isinstance(quantity, int) or quantity <= 0 or quantity > 10000:
            return None
        if artifact_type not in ARTIFACT_VALUES:
            return None
        if not self.profile:
            return None
        try:
            live = BuddyLive.objects.select_related('host').get(id=self.live_id)
        except BuddyLive.DoesNotExist:
            return None
        host = live.host
        if not host or host.user_id == self.user_id:
            return None

        # Idempotency key: client-supplied when present, otherwise this event
        # settles exactly once under a fresh key (atomicity still guaranteed).
        key = str(gift_key)[:64] if gift_key else uuid4().hex
        digest = hashlib.sha256(f'{self.live_id}:{self.user_id}:{key}'.encode()).hexdigest()
        tx_ref = f'gift:{digest}'

        with db_transaction.atomic():
            if gift_key:
                existing = ArtifactTransaction.objects.filter(
                    tx_ref=tx_ref, transaction_type='tip_sent',
                ).first()
                if existing:
                    return self._gift_result(existing, replayed=True)

            cut = platform_cut('tip', artifact_type, quantity)
            host_credit = quantity - cut
            # The same balanced transfer the wallet gift/tip endpoints use:
            # sender debit, host credit, platform fee credit in one entry.
            settled = transfer_artifacts(
                self.profile, host, artifact_type, quantity,
                operation='live_gift', idempotency_key=tx_ref,
                reference_id=f'live_{self.live_id}', platform_fee=cut,
            )
            if settled is None:
                return None
            entry, created = settled

            try:
                tx = ArtifactTransaction.objects.create(
                    user=self.profile, transaction_type='tip_sent',
                    artifact_type=artifact_type, quantity=quantity,
                    direction='debit', counterparty=host,
                    status='completed', reference_id=f'live_{self.live_id}',
                    tx_ref=tx_ref, journal_entry=entry,
                )
            except IntegrityError:
                # A concurrent replay of the same gift event settled first.
                existing = ArtifactTransaction.objects.get(
                    tx_ref=tx_ref, transaction_type='tip_sent',
                )
                return self._gift_result(existing, replayed=True)
            if not created:
                # Ledger already had this key but the reporting row was
                # missing (crash between the two). The row above repairs it;
                # nothing was charged twice.
                pass
            if host_credit > 0:
                ArtifactTransaction.objects.create(
                    user=host, transaction_type='tip_received',
                    artifact_type=artifact_type, quantity=host_credit,
                    direction='credit', counterparty=self.profile,
                    status='completed', reference_id=f'live_{self.live_id}',
                    journal_entry=entry,
                )
            if cut > 0:
                ArtifactTransaction.objects.create(
                    user=host, transaction_type='platform_cut',
                    artifact_type=artifact_type, quantity=cut,
                    direction='debit', status='completed',
                    description=f'Platform fee ({int(PLATFORM_CUTS["tip"] * 100)}%)',
                    journal_entry=entry,
                )
        result = self._gift_result(tx)
        try:
            result['total'] = cache.hincrby(f'live_gifts:{self.live_id}', artifact_type, quantity)
        except (AttributeError, TypeError):
            pass
        return result

    def _gift_result(self, tx, replayed=False):
        total = tx.quantity
        if replayed:
            try:
                totals = cache.hgetall(f'live_gifts:{self.live_id}')
                if totals:
                    raw = totals.get(tx.artifact_type, totals.get(tx.artifact_type.encode()))
                    if raw is not None:
                        total = int(raw)
            except (AttributeError, TypeError):
                total = tx.quantity
        return {
            'tx_id': str(tx.id), 'artifact_type': tx.artifact_type, 'quantity': tx.quantity,
            'sender_id': self.user_id,
            'sender_name': getattr(self.profile, 'display_name', 'Anonymous'),
            'total': total,
        }

    def _load_live_role(self):
        """Resolve the sender's privilege in this live from DB records."""
        profile = getattr(self, 'profile', None)
        if not profile:
            return 'viewer'
        try:
            live = BuddyLive.objects.get(id=self.live_id)
        except BuddyLive.DoesNotExist:
            return 'viewer'
        if live.host_id == profile.pk:
            return 'host'
        if live.co_hosts.filter(pk=profile.pk).exists():
            return 'cohost'
        return 'viewer'

    def _has_pending_cohost_request(self):
        try:
            return cache.sismember(f'live_cohost_requests:{self.live_id}', self.user_id)
        except Exception:  # noqa: BLE001
            return False

    async def receive_json(self, content, **kwargs):
        event_type = content.get('type', 'chat')
        if event_type not in self.ALLOWED_EVENT_TYPES:
            logger.warning('Dropped unexpected live event %r from user=%s live=%s',
                           event_type, getattr(self, 'user_id', '?'), self.live_id)
            return

        if event_type == 'chat':
            if not self._limiter.allow('live_chat'):
                logger.warning('Rate limited live chat from user=%s live=%s', self.user_id, self.live_id)
                return
            await self._handle_chat(content)
        elif event_type == 'reaction':
            if not self._limiter.allow('live_reaction'):
                logger.warning('Rate limited live reaction from user=%s live=%s', self.user_id, self.live_id)
                return
            await self._handle_reaction(content)
        elif event_type == 'gift':
            if not self._limiter.allow('live_gift'):
                logger.warning('Rate limited live gift from user=%s live=%s', self.user_id, self.live_id)
                return
            await self._handle_gift(content)
        elif event_type == 'feedback_pin':
            if not self._limiter.allow('live_cohost'):
                return
            role = await database_sync_to_async(self._load_live_role)()
            if role != 'host':
                logger.warning('Dropped feedback_pin from user=%s role=%s live=%s',
                               self.user_id, role, self.live_id)
                return
            pinned = bool((content.get('data') or {}).get('pinned')) if isinstance(content.get('data'), dict) else False
            await self.channel_layer.group_send(self.group_name, {
                'type': 'live_feedback_pin',
                'data': {'type': 'live_feedback_pin', 'pinned': pinned},
            })
        else:
            if not self._limiter.allow('live_cohost'):
                return
            role = await database_sync_to_async(self._load_live_role)()
            pending_request = (
                event_type == 'cohost_request'
                and await database_sync_to_async(self._has_pending_cohost_request)()
            )
            if (role == 'viewer' and not pending_request) or (
                event_type in self.HOST_ONLY_EVENT_TYPES and role != 'host'
            ):
                logger.warning('Dropped cohost event %r from user=%s role=%s live=%s',
                               event_type, self.user_id, role, self.live_id)
                return
            await self._handle_cohost_event(event_type, content)

    async def _handle_chat(self, content):
        chat_data = content.get('data', {})
        if not isinstance(chat_data, dict):
            chat_data = {}
        enriched = {
            'type': 'live_chat',
            'data': {
                'type': 'live_chat',
                'user_id': self.user_id,
                'display_name': getattr(self.profile, 'display_name', 'Anonymous'),
                'avatar_url': getattr(self.profile, 'avatar_url', ''),
                'message': str(chat_data.get('message') or '')[:MAX_BODY_LEN],
                'timestamp': time.time(),
            },
        }
        # Reply-to support: attach the quoted message so UIs can render a reply thread
        reply_to = chat_data.get('reply_to')
        if reply_to and isinstance(reply_to, dict):
            enriched['data']['reply_data'] = {
                'message': str(reply_to.get('message', ''))[:MAX_BODY_LEN],
                'sender_name': str(reply_to.get('sender_name', ''))[:120],
                'user_id': reply_to.get('user_id', ''),
            }
        gift = chat_data.get('gift')
        if gift and isinstance(gift, dict) and self._limiter.allow('live_gift'):
            gift_result = await self._process_gift(
                gift.get('artifact_type', ''), gift.get('quantity', 0),
                gift.get('gift_key') or gift.get('id') or gift.get('timestamp'),
            )
            if gift_result:
                enriched['data']['gift'] = gift_result
                enriched['data']['priority'] = True
        await self.channel_layer.group_send(self.group_name, enriched)

    async def _handle_reaction(self, content):
        reaction_data = content.get('data', {})
        emoji = reaction_data.get('emoji', '🔥') if isinstance(reaction_data, dict) else '🔥'
        await self.channel_layer.group_send(self.group_name, {
            'type': 'live_reaction',
            'data': {
                'type': 'live_reaction',
                'user_id': self.user_id,
                'display_name': getattr(self.profile, 'display_name', 'Anonymous'),
                'emoji': str(emoji)[:10],
                'timestamp': time.time(),
            },
        })

    async def _handle_gift(self, content):
        gift_data = content.get('data', {})
        if not isinstance(gift_data, dict):
            return
        if self.profile and self.live_id:
            gift_result = await self._process_gift(
                gift_data.get('artifact_type', ''), gift_data.get('quantity', 0),
                gift_data.get('gift_key') or gift_data.get('id') or gift_data.get('timestamp'),
            )
            if gift_result:
                try:
                    totals = cache.hgetall(f'live_gifts:{self.live_id}')
                    totals = {k.decode(): int(v) for k, v in totals.items()} if totals else {}
                except (AttributeError, TypeError):
                    totals = {}
                await self.channel_layer.group_send(self.group_name, {
                    'type': 'live_gift',
                    'data': {'type': 'live_gift', 'gift': gift_result, 'totals': totals},
                })

    async def _handle_cohost_event(self, event_type, content):
        data = content.get('data', {})
        if not isinstance(data, dict):
            data = {}
        # Server-side identity: a client may never claim another user's identity.
        data['user_id'] = self.user_id
        if 'username' in data:
            data['username'] = getattr(self.profile, 'username', '')
        if 'display_name' in data:
            data['display_name'] = getattr(self.profile, 'display_name', '')
        # Relay live cohost management events to everyone in the room so the
        # host panel and attendee UI stay in sync in real time.
        await self.channel_layer.group_send(self.group_name, {
            'type': f'live_{event_type}',
            'data': {'type': f'live_{event_type}', **data},
        })

    async def live_chat(self, event): await self.send_json(event)
    async def live_reaction(self, event): await self.send_json(event)
    async def live_viewer_count(self, event): await self.send_json(event)
    async def live_gift(self, event): await self.send_json(event)
    async def live_rep_counter(self, event): await self.send_json(event)
    async def live_cohost_invite(self, event): await self.send_json(event)
    async def live_cohost_request(self, event): await self.send_json(event)
    async def live_cohost_response(self, event): await self.send_json(event)
    async def live_cohost_removed(self, event): await self.send_json(event)
    async def live_ended(self, event): await self.send_json(event)
    async def live_moderated(self, event): await self.send_json(event)
    async def live_gift_refund(self, event): await self.send_json(event)
    async def live_poll(self, event): await self.send_json(event)
    async def live_poll_update(self, event): await self.send_json(event)
    async def live_feedback_pin(self, event): await self.send_json(event)


# ─── Gym group chat consumer ─────────────────────────────────────────────────

class GymChatConsumer(HandshakeRejectMixin, AsyncJsonWebsocketConsumer):
    async def connect(self):
        self.gym_id = self.scope['url_route']['kwargs']['gym_id']
        token = get_token_from_scope(self.scope)
        user = await get_user_from_token(token) if token else None
        if not user or user.is_anonymous:
            await self.reject(4001, 'bad token', gym=self.gym_id)
            return
        self.user_id = str(user.id)
        self.profile = await database_sync_to_async(lambda: getattr(user, 'profile', None))()
        if not self.profile:
            await self.reject(4001, 'no profile', gym=self.gym_id, user=self.user_id)
            return
        # Authorization: only gym members may read/write gym chat.
        if not await database_sync_to_async(self._is_gym_member)():
            await self.reject(4003, 'not a gym member', gym=self.gym_id, user=self.user_id)
            return
        self.group_name = f'gym_chat_{self.gym_id}'
        await self.channel_layer.group_add(self.group_name, self.channel_name)
        self._limiter = _RateLimiter()
        await self.accept_ws()

    def _is_gym_member(self):
        from apps.gyms.models import Gym, GymMembership
        try:
            gym = Gym.objects.get(id=self.gym_id)
        except Exception:  # noqa: BLE001
            return False
        return GymMembership.objects.filter(
            gym=gym, member=self.profile, subscription_active=True,
        ).exists()

    async def disconnect(self, close_code):
        if getattr(self, 'rejected', False):
            return
        if hasattr(self, 'group_name'):
            await self.channel_layer.group_discard(self.group_name, self.channel_name)

    async def receive_json(self, content, **kwargs):
        if not self._limiter.allow('message'):
            logger.warning('Rate limited gym chat from user=%s gym=%s', self.user_id, self.gym_id)
            return
        # Sanitise relayed content: cap sizes and strip unknown fields.
        safe = {
            'type': 'gym_message',
            'data': {
                'user_id': self.user_id,
                'display_name': getattr(self.profile, 'display_name', ''),
                'avatar_url': getattr(self.profile, 'avatar_url', ''),
                'message': str(content.get('data', {}).get('message', ''))[:MAX_BODY_LEN]
                            if isinstance(content.get('data'), dict) else '',
            },
        }
        await self.channel_layer.group_send(self.group_name, {'type': 'gym_message', 'data': safe})

    async def gym_message(self, event):
        await self.send_json(event['data'])


# ─── Random drop pool consumer ───────────────────────────────────────────────

RANDOM_DROP_EVENTS = {'join_pool', 'leave_pool', 'ready', 'match_found'}


class RandomDropConsumer(HandshakeRejectMixin, AsyncJsonWebsocketConsumer):
    async def connect(self):
        token = get_token_from_scope(self.scope)
        user = await get_user_from_token(token) if token else None
        if not user or user.is_anonymous:
            await self.reject(4001, 'bad token')
            return
        self.user_id = str(user.id)
        self.profile = await database_sync_to_async(lambda: getattr(user, 'profile', None))()
        self.group_name = 'random_drop_pool'
        await self.channel_layer.group_add(self.group_name, self.channel_name)
        self._limiter = _RateLimiter()
        await self.accept_ws()

    async def disconnect(self, close_code):
        if getattr(self, 'rejected', False):
            return
        if hasattr(self, 'group_name'):
            await self.channel_layer.group_discard(self.group_name, self.channel_name)

    async def receive_json(self, content, **kwargs):
        event_type = content.get('type', 'join_pool')
        if event_type not in RANDOM_DROP_EVENTS:
            return  # ignore unexpected event types
        if not self._limiter.allow('call_signal'):
            return
        content.setdefault('data', {})
        if isinstance(content['data'], dict):
            # Server-side identity: a client may never broadcast another
            # user's id, username or display name.
            data = content['data']
            data['user_id'] = self.user_id
            if 'username' in data:
                data['username'] = getattr(self.profile, 'username', '')
            if 'display_name' in data:
                data['display_name'] = getattr(self.profile, 'display_name', '')
        else:
            content['data'] = {'user_id': self.user_id}
        await self.channel_layer.group_send(self.group_name, {
            'type': f'random_drop_{event_type}', 'data': content,
        })

    async def random_drop_join_pool(self, event): await self.send_json(event['data'])
    async def random_drop_leave_pool(self, event): await self.send_json(event['data'])
    async def random_drop_ready(self, event): await self.send_json(event['data'])
    async def random_drop_match_found(self, event): await self.send_json(event['data'])
