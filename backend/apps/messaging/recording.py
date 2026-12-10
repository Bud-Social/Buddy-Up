"""LiveKit room-composite egress recording for call sessions.

Generalised copy of the pattern in ``apps.lives.recording``: a call's
recording is written to S3-compatible storage at ``calls/<session_id>.mp4``
and its lifecycle is tracked on the :class:`CallSession` row
(``egress_id`` / ``recording_status`` / ``recording_key``). Nothing here
touches ``BuddyLive`` rows.
"""
import asyncio
import logging

from django.conf import settings

from common.s3_utils import generate_presigned_url
from .models import CallSession


logger = logging.getLogger(__name__)


def _run_async(coro):
    loop = asyncio.new_event_loop()
    try:
        asyncio.set_event_loop(loop)
        return loop.run_until_complete(coro)
    finally:
        loop.close()


def _resolve_session(session):
    """Accept a CallSession row or a session id; return the row (or None)."""
    if isinstance(session, CallSession):
        return session
    return CallSession.objects.filter(pk=session).first()


def _recording_key(session) -> str:
    return f'calls/{session.id}.mp4'


def _archive_bucket():
    return getattr(settings, 'LIVE_ARCHIVE_BUCKET', '') or getattr(
        settings, 'LIVE_RECORDING_S3_BUCKET', '')


def _livekit_configured() -> bool:
    return bool(
        getattr(settings, 'LIVEKIT_API_KEY', '')
        and getattr(settings, 'LIVEKIT_API_SECRET', '')
        and getattr(settings, 'LIVEKIT_INTERNAL_URL', '')
    )


def recording_url(session) -> str:
    """Presigned URL for a finished call recording ('' until ready)."""
    row = _resolve_session(session)
    if row is None or row.recording_status != 'ready' or not row.recording_key:
        return ''
    return generate_presigned_url(
        row.recording_key,
        expiration_seconds=int(getattr(settings, 'LIVE_REPLAY_TTL', 7 * 24 * 3600)),
        bucket=_archive_bucket() or None,
    ) or ''


def start_call_egress(session, room_name: str | None = None) -> str | None:
    """Start a room-composite egress for a call session to S3.

    Marks the session ``recording_status='recording'`` and records the
    egress id + object key on success. Returns the egress id or None.
    """
    row = _resolve_session(session)
    if row is None:
        return None
    if row.recording_status == 'recording' and row.egress_id:
        return row.egress_id

    room = room_name or row.room_name or str(row.id)
    api_key = getattr(settings, 'LIVEKIT_API_KEY', '')
    api_secret = getattr(settings, 'LIVEKIT_API_SECRET', '')
    livekit_url = getattr(settings, 'LIVEKIT_INTERNAL_URL', '')
    archive_bucket = _archive_bucket()

    if not all((
        api_key, api_secret, livekit_url,
        getattr(settings, 'LIVE_RECORDING_S3_ENDPOINT', ''),
        getattr(settings, 'LIVE_RECORDING_S3_ACCESS_KEY', ''),
        getattr(settings, 'LIVE_RECORDING_S3_SECRET_KEY', ''),
        archive_bucket,
    )):
        logger.warning('LiveKit Egress or recording storage is not configured — skipping call recording')
        return None

    http_url = livekit_url.replace('wss://', 'https://').replace('ws://', 'http://')
    key = _recording_key(row)

    async def _start():
        from livekit.api import (
            LiveKitAPI, RoomCompositeEgressRequest, EncodedFileOutput,
            EncodedFileType, S3Upload,
        )
        api = LiveKitAPI(http_url, api_key, api_secret)
        try:
            egress = await api.egress_service.start_room_composite_egress(
                RoomCompositeEgressRequest(
                    room_name=room,
                    file_outputs=[EncodedFileOutput(
                        file_type=EncodedFileType.MP4,
                        filepath=key,
                        s3=S3Upload(
                            endpoint=settings.LIVE_RECORDING_S3_ENDPOINT,
                            bucket=archive_bucket,
                            access_key=settings.LIVE_RECORDING_S3_ACCESS_KEY,
                            secret=settings.LIVE_RECORDING_S3_SECRET_KEY,
                            force_path_style=True,
                        ),
                    )],
                )
            )
            logger.info('Started call egress %s for room %s', egress.egress_id, room)
            return egress.egress_id
        except Exception as e:  # noqa: BLE001
            logger.error('Failed to start call egress for room %s: %s', room, e)
            CallSession.objects.filter(pk=row.id).update(recording_status='failed')
            return None
        finally:
            await api.aclose()

    egress_id = _run_async(_start())
    if egress_id:
        CallSession.objects.filter(pk=row.id).update(
            egress_id=egress_id,
            recording_status='recording',
            recording_key=key,
        )
        row.refresh_from_db()
    return egress_id


def _extract_egress_url(egress_info) -> str | None:
    if getattr(egress_info, 'file_results', None):
        for f in egress_info.file_results:
            if getattr(f, 'filename', None):
                return f.filename
    if getattr(egress_info, 'file_outputs', None):
        for f in egress_info.file_outputs:
            if getattr(f, 'filepath', None):
                return f.filepath
    return None


def stop_call_egress(session, egress_id: str | None = None) -> str | None:
    """Stop a running call egress and seal the recording.

    Sets ``recording_status='ready'`` when the egress stops cleanly and
    returns a presigned URL for ``calls/<session_id>.mp4``; otherwise marks
    ``failed`` and returns None. A session with no running egress is a no-op.
    """
    row = _resolve_session(session)
    if row is None:
        return None
    egress_id = egress_id or row.egress_id
    if not egress_id:
        return None
    if row.recording_status == 'ready':
        return recording_url(row)

    key = _recording_key(row)
    CallSession.objects.filter(pk=row.id).update(recording_key=key)

    api_key = getattr(settings, 'LIVEKIT_API_KEY', '')
    api_secret = getattr(settings, 'LIVEKIT_API_SECRET', '')
    livekit_url = getattr(settings, 'LIVEKIT_INTERNAL_URL', '')

    if not _livekit_configured() or not (api_key and api_secret and livekit_url):
        logger.warning('LiveKit not configured — cannot stop call egress %s', egress_id)
        CallSession.objects.filter(pk=row.id).update(recording_status='failed')
        return None

    http_url = livekit_url.replace('wss://', 'https://').replace('ws://', 'http://')

    async def _stop():
        from livekit.api import LiveKitAPI, StopEgressRequest
        api = LiveKitAPI(http_url, api_key, api_secret)
        try:
            info = await api.egress_service.stop_egress(StopEgressRequest(egress_id=egress_id))
            logger.info('Stopped call egress %s, status=%s', egress_id, getattr(info, 'status', ''),)
            return info
        except Exception as e:  # noqa: BLE001
            logger.error('Failed to stop call egress %s: %s', egress_id, e)
            return None
        finally:
            await api.aclose()

    info = _run_async(_stop())
    if info is not None:
        # A clean stop seals the MP4 at the known key; the egress info's
        # file list is advisory, not the readiness signal.
        CallSession.objects.filter(pk=row.id).update(recording_status='ready')
        row.refresh_from_db()
        return recording_url(row) or _extract_egress_url(info) or key
    CallSession.objects.filter(pk=row.id).update(recording_status='failed')
    return None


# Aliases mirroring the lives recording helpers' names.
start_livekit_egress = start_call_egress
stop_livekit_egress = stop_call_egress
start_recording = start_call_egress
stop_recording = stop_call_egress
