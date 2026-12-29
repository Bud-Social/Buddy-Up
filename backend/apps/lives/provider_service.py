import time
import secrets
import hmac
import hashlib
import base64
import struct
import zlib
import logging
import datetime

from django.conf import settings

logger = logging.getLogger(__name__)


def _pack_uint16(x):
    return struct.pack('<H', int(x))


def _pack_uint32(x):
    return struct.pack('<I', int(x))


def _pack_string(s):
    if isinstance(s, bytes):
        data = s
    else:
        data = s.encode('utf-8')
    return _pack_uint16(len(data)) + data


def _pack_map_uint32(m):
    ret = _pack_uint16(len(m))
    for k, v in m.items():
        ret += _pack_uint16(k) + _pack_uint32(v)
    return ret


SERVICE_TYPE_RTC = 1

PRIVILEGE_JOIN_CHANNEL = 1
PRIVILEGE_PUBLISH_AUDIO = 2
PRIVILEGE_PUBLISH_VIDEO = 3
PRIVILEGE_PUBLISH_DATA = 4


def _build_rtc_service(channel_name, uid, role, expire_ts):
    privileges = {PRIVILEGE_JOIN_CHANNEL: expire_ts}
    if role == 1:
        privileges[PRIVILEGE_PUBLISH_AUDIO] = expire_ts
        privileges[PRIVILEGE_PUBLISH_VIDEO] = expire_ts
        privileges[PRIVILEGE_PUBLISH_DATA] = expire_ts

    uid_str = '' if uid == 0 else str(uid)
    return _pack_uint16(SERVICE_TYPE_RTC) + _pack_map_uint32(privileges) + _pack_string(channel_name) + _pack_string(uid_str)


def generate_agora_token(channel_name, uid=0, role='publisher', token_expire_sec=86400):
    app_id = getattr(settings, 'AGORA_APP_ID', '')
    app_certificate = getattr(settings, 'AGORA_APP_CERTIFICATE', '')

    if not app_id:
        logger.warning('AGORA_APP_ID not configured')
        return None
    if not app_certificate:
        logger.warning(
            'AGORA_APP_CERTIFICATE not set — non-secure mode: RTC channels are '
            'open to anyone holding the App ID (deploy check lives.W001 also '
            'flags this at startup).'
        )
        return None

    role_int = 1 if role == 'publisher' else 2

    now = int(time.time())
    expire_ts = now + token_expire_sec
    salt = secrets.SystemRandom().randint(1, 99999999)

    services_bytes = _build_rtc_service(channel_name, uid, role_int, expire_ts)

    signing = hmac.new(_pack_uint32(now), app_certificate.encode('utf-8'), hashlib.sha256).digest()
    signing = hmac.new(_pack_uint32(salt), signing, hashlib.sha256).digest()

    signing_info = _pack_string(app_id) + _pack_uint32(now) + _pack_uint32(expire_ts) + _pack_uint32(salt) + _pack_uint16(1) + services_bytes

    signature = hmac.new(signing, signing_info, hashlib.sha256).digest()

    message = _pack_string(signature) + signing_info

    compressed = zlib.compress(message)
    return '007' + base64.b64encode(compressed).decode('utf-8')


def _livekit_source_keys(sources):
    """Normalize track sources for the JWT ``canPublishSources`` claim.

    LiveKit unmarshals this claim as a list of lowercase enum names
    (``"microphone"``, ``"camera"``, ``"screen_share"``). A JSON array of
    protobuf enum ints fails to unmarshal server-side and the whole token is
    rejected with HTTP 401 on join — hosts could not enter their own live.
    """
    keys = []
    for source in sources or []:
        if isinstance(source, str):
            key = source.strip().lower()
        else:
            try:
                from livekit import api as livekit_api
                key = livekit_api.TrackSource.Name(int(source)).lower()
            except (ValueError, TypeError, AttributeError):
                logger.warning('Unknown LiveKit track source %r in token grant', source)
                continue
        if key and key != 'unknown' and key not in keys:
            keys.append(key)
    return keys


def generate_livekit_token(
    room_name, identity, display_name='', avatar_url='', metadata='',
    can_publish=False, can_publish_sources=None, token_expire_sec=None,
):
    api_key = getattr(settings, 'LIVEKIT_API_KEY', '')
    api_secret = getattr(settings, 'LIVEKIT_API_SECRET', '')

    if not api_key or not api_secret:
        logger.warning('LIVEKIT_API_KEY or LIVEKIT_API_SECRET not configured')
        return ''

    if token_expire_sec is None:
        token_expire_sec = int(getattr(settings, 'REALTIME_TOKEN_TTL', 900))

    from livekit import api as livekit_api

    token = (
        livekit_api.AccessToken(api_key, api_secret)
        .with_identity(identity)
        .with_name(display_name or identity)
        .with_grants(
            livekit_api.VideoGrants(
                room_join=True,
                room=room_name,
                can_publish=can_publish,
                can_subscribe=True,
                can_publish_sources=_livekit_source_keys(can_publish_sources) if can_publish else [],
            )
        )
        .with_ttl(datetime.timedelta(seconds=token_expire_sec))
    )

    if avatar_url:
        token.with_metadata(avatar_url)
    elif metadata:
        token.with_metadata(metadata)

    return token.to_jwt()


def get_livekit_url():
    return getattr(settings, 'LIVEKIT_URL', '')


def livekit_credentials_usable(credentials):
    """True when livekit credentials are present and usable."""
    livekit = (credentials or {}).get('livekit') or {}
    if livekit.get('url') and livekit.get('token'):
        return True
    # Completely unconfigured environments (tests/local dev) have no LiveKit
    # values at all; do not block existing flows there.
    if not get_livekit_url() and not getattr(settings, 'LIVEKIT_API_KEY', '') and not getattr(settings, 'LIVEKIT_API_SECRET', ''):
        return True
    return False


def get_livekit_config_error():
    """Return a user-safe config error when LiveKit is not usable.

    Returns None when fully configured, or when completely unconfigured
    (all values missing) so existing dev/test flows are not broken.
    Partial config is treated as an error.
    """
    url = getattr(settings, 'LIVEKIT_URL', '')
    key = getattr(settings, 'LIVEKIT_API_KEY', '')
    secret = getattr(settings, 'LIVEKIT_API_SECRET', '')
    missing = []
    if not url:
        missing.append('LIVEKIT_URL')
    if not key:
        missing.append('LIVEKIT_API_KEY')
    if not secret:
        missing.append('LIVEKIT_API_SECRET')
    if not missing:
        return None
    if len(missing) == 3:
        return None
    return f'Live video is not configured ({", ".join(missing)} missing).'


def generate_live_channel_id():
    return f"live_{secrets.token_hex(8)}"


def get_live_credentials(live, request=None, uid=None, can_publish=False):
    agora_channel = live.agora_channel
    livekit_room = str(live.id)

    display_name = ''
    avatar_url = ''
    if uid:
        identity = str(uid)
        profile = None
    elif request and request.user.is_authenticated:
        profile = request.user.profile
        identity = str(profile.user_id)
        display_name = profile.display_name
        avatar_url = profile.avatar_url
    else:
        identity = f"anon_{secrets.token_hex(4)}"
        profile = None

    publish_sources = []
    if can_publish:
        from livekit import api as livekit_api

        # audio_only lives are microphone-only for every role. Granting a
        # camera or screen share there would contradict the mode the host
        # picked, so the claim is gated on the mode, not on who is asking.
        is_audio_only = live.media_mode == 'audio_only'
        publish_sources = [livekit_api.TrackSource.MICROPHONE]
        is_host = profile is not None and profile.pk == live.host_id
        if not is_audio_only and (is_host or live.media_mode in ('speaker_stage', 'everyone_av')):
            publish_sources.append(livekit_api.TrackSource.CAMERA)
        if not is_audio_only and profile is not None:
            from .access import is_host_or_cohost

            if is_host_or_cohost(live, profile):
                # The UI exposes the Share Screen button to host/co-host only;
                # the claim must allow it or LiveKit rejects those tracks.
                publish_sources.append(livekit_api.TrackSource.SCREEN_SHARE)
                publish_sources.append(livekit_api.TrackSource.SCREEN_SHARE_AUDIO)

    config_error = get_livekit_config_error()
    livekit_url = get_livekit_url()
    fully_configured = bool(livekit_url and getattr(settings, 'LIVEKIT_API_KEY', '') and getattr(settings, 'LIVEKIT_API_SECRET', ''))
    # Agora is deliberately no longer issued to clients. LiveKit is the
    # self-hosted WebRTC transport for all new rooms.
    livekit_token = None if config_error else generate_livekit_token(
        livekit_room, identity=identity, display_name=display_name,
        avatar_url=avatar_url, can_publish=can_publish,
        can_publish_sources=publish_sources,
        token_expire_sec=int(getattr(settings, 'REALTIME_TOKEN_TTL', 900)),
    )
    if not config_error and fully_configured and not livekit_token:
        config_error = 'Live video token could not be generated.'
        logger.error(
            'LiveKit token generation returned empty token (room=%s identity=%s url_configured=%s)',
            livekit_room,
            identity,
            bool(livekit_url),
        )

    return {
        'agora': {
            'app_id': '', 'channel': agora_channel, 'token': None,
        },
        'livekit': {
            'provider': getattr(settings, 'REALTIME_TRANSPORT', 'livekit'),
            'url': livekit_url,
            'room': livekit_room,
            'token': livekit_token,
            'can_publish': can_publish,
            'configured': fully_configured and config_error is None and bool(livekit_token),
            'error': config_error,
        },
    }
