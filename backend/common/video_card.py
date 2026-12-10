"""Server-side composition of branded BuddyUp video cards.

The browser renders the card chrome (background, post frame, author, caption,
metrics, footer) and the decorations that sit on top of the clip (fade,
badge, watermark) as two PNG layers. ffmpeg then places the *whole* clip
inside the media block and carries the source audio track across untouched —
so the shared file is the complete video, not a preview.

Rendering the chrome in the browser keeps one source of truth for the design
(Pillow cannot reproduce the web fonts), while ffmpeg on the server does the
video work a browser cannot: full duration, original audio, one clean encode.

The render takes roughly as long as the clip itself, so it runs on a worker
thread and the client polls for the result. Django's ASGI handler runs every
synchronous view on one shared thread, so a long render inline would stall
every other API request.
"""

from __future__ import annotations

import io
import logging
import os
import shutil
import subprocess
import tempfile
import threading
import uuid
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from django.core.cache import cache
from django.http import FileResponse, HttpResponse
from rest_framework import status
from rest_framework.response import Response

logger = logging.getLogger(__name__)

CARD_WIDTH = 1080
CARD_HEIGHT = 1350

#: Corner radius of the media block, matching the card chrome.
MEDIA_RADIUS = 36

#: Frames per second in the exported card.
CARD_FPS = 24

#: The longest a card may run, and the longest a render may take. A clip
#: longer than this is cut there rather than tying up a worker for minutes.
MAX_RENDER_SECONDS = 600

#: How long a finished render stays downloadable.
RESULT_TTL = 3600

#: How long a job may sit pending before it is considered lost.
PENDING_TTL = 900


def result_ttl() -> int:
    """How long a finished card stays downloadable."""
    from django.conf import settings

    return int(getattr(settings, 'VIDEO_CARD_TTL', RESULT_TTL) or RESULT_TTL)


class VideoCardError(Exception):
    """Raised when a video card cannot be composed."""


def ffmpeg_executable() -> str | None:
    """Locate an ffmpeg binary.

    A system install wins; otherwise fall back to the static binary that
    imageio-ffmpeg ships, which keeps slim Docker images working without an
    apt dependency.
    """
    system = shutil.which('ffmpeg')
    if system:
        return system
    try:
        import imageio_ffmpeg

        return imageio_ffmpeg.get_ffmpeg_exe()
    except Exception:
        return None


def _resolve_local_media(media_url: str) -> Path | None:
    """Map a stored '/media/…' path onto a file inside MEDIA_ROOT."""
    if not media_url or media_url.startswith(('http://', 'https://')):
        return None
    rel = media_url.lstrip('/')
    if rel.startswith('media/'):
        rel = rel[len('media/'):]
    if not rel:
        return None
    from django.conf import settings

    candidate = Path(settings.MEDIA_ROOT) / rel
    try:
        if candidate.is_file():
            return candidate
    except OSError:
        return None
    return None


def _resolve_source_input(media_url: str) -> str:
    """Return a path or URL ffmpeg can read the clip from directly.

    The source is handed to ffmpeg rather than copied: a clip can be
    hundreds of megabytes, and a copy would need that much scratch space.
    Local '/media/…' paths resolve to the file on disk; remote URLs are
    passed through for ffmpeg to fetch.
    """
    local = _resolve_local_media(media_url)
    if local is not None:
        return str(local)

    url = media_url
    if not url.startswith(('http://', 'https://')):
        # Relative path that is not on disk: try the public API origin.
        base = (os.environ.get('PUBLIC_API_URL') or '').rstrip('/')
        if not base:
            raise VideoCardError('Source media could not be located.')
        url = f"{base}{url if url.startswith('/') else '/' + url}"
    return url


def _rounded_mask(width: int, height: int, radius: int, shape: str = 'rounded') -> bytes:
    """A white shape on black — the clip's alpha mask.

    ``rounded`` is the card's media block; ``circle``/``rect`` replay the
    studio layer mask inside the block.
    """
    from PIL import Image, ImageDraw

    mask = Image.new('L', (width, height), 0)
    draw = ImageDraw.Draw(mask)
    if shape == 'circle':
        draw.ellipse([0, 0, width - 1, height - 1], fill=255)
    elif shape == 'rect':
        draw.rectangle([0, 0, width - 1, height - 1], fill=255)
    else:
        draw.rounded_rectangle(
            [0, 0, width - 1, height - 1],
            radius=max(0, min(radius, min(width, height) // 2)),
            fill=255,
        )
    buf = io.BytesIO()
    mask.save(buf, format='PNG')
    return buf.getvalue()


def _ffprobe_executable() -> str | None:
    system = shutil.which('ffprobe')
    if system:
        return system
    ffmpeg = ffmpeg_executable()
    if ffmpeg:
        sibling = str(Path(ffmpeg).with_name('ffprobe'))
        if Path(sibling).exists():
            return sibling
    return None


def _probe_duration(source: str) -> float | None:
    """Container duration in seconds, or None when it cannot be probed."""
    ffprobe = _ffprobe_executable()
    if not ffprobe:
        return None
    try:
        result = subprocess.run(
            [ffprobe, '-v', 'error', '-show_entries', 'format=duration',
             '-of', 'default=noprint_wrappers=1:nokey=1', source],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=20,
            check=False,
        )
        return float(result.stdout.decode().strip())
    except Exception:  # noqa: BLE001 — probing is best-effort
        return None


def _has_audio_stream(source: str) -> bool | None:
    """True/False when probed; None when unknown (caller assumes audio)."""
    ffprobe = _ffprobe_executable()
    if not ffprobe:
        return None
    try:
        result = subprocess.run(
            [ffprobe, '-v', 'error', '-select_streams', 'a',
             '-show_entries', 'stream=codec_type',
             '-of', 'default=noprint_wrappers=1:nokey=1', source],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=20,
            check=False,
        )
        return b'audio' in result.stdout
    except Exception:  # noqa: BLE001 — probing is best-effort
        return None


def parse_rect(value: str | None) -> tuple[int, int, int, int]:
    """Parse and validate the 'x,y,w,h' media rectangle from the client."""
    if not value:
        raise VideoCardError('Missing media rectangle.')
    try:
        parts = [int(p) for p in str(value).split(',')]
    except (TypeError, ValueError):
        raise VideoCardError('Invalid media rectangle.')
    if len(parts) != 4:
        raise VideoCardError('Invalid media rectangle.')
    x, y, w, h = parts
    if w <= 0 or h <= 0 or x < 0 or y < 0:
        raise VideoCardError('Invalid media rectangle.')
    if x + w > CARD_WIDTH or y + h > CARD_HEIGHT:
        raise VideoCardError('Invalid media rectangle.')
    return x, y, w, h


def parse_radius(value) -> int:
    try:
        radius = int(value)
    except (TypeError, ValueError):
        return MEDIA_RADIUS
    return max(0, min(radius, 200))


def trim_start_seconds(trim_start_ms: int | None) -> float | None:
    """Return the offset the post's clip starts at, in seconds.

    A post records where the author kept the video when they trimmed it in
    the studio, and the stored asset can still hold the footage before that
    point. The card starts at the same offset the feed player seeks to, so
    the shared file shows the same clip the post shows.

    The end is deliberately left alone: the player runs the clip out to its
    natural end, and cutting it short would drop footage the post still
    shows.
    """
    start_ms = max(0, int(trim_start_ms or 0))
    if start_ms <= 0:
        return None
    return start_ms / 1000.0


# ── Studio filter rendering ──────────────────────────────────────────────────
#
# The creative studio stores a preset id + manual adjustments in
# PostMedia.edit_meta and every client replays them parametrically (CSS on
# web, a colour matrix in Flutter). For the exported card the server must
# apply the same look in ffmpeg, so previews and downloads match.
#
# Preset factors are (saturation, contrast, brightness, hue°, sepia 0..1);
# identity is (1, 1, 0, 0, 0). Strength lerps every factor toward identity,
# and manual adjustments then multiply on top. Adjustments arrive either as
# the canonical dict (0..100, neutral 50, stored by the feed sanitizer) or
# as flat ``adjust_*`` deltas (-100..100) from the Flutter studio.
_STUDIO_PRESETS = {
    'vivid': (1.55, 1.10, 0.0, 0, 0.0),
    'muted': (0.45, 1.0, 0.0, 0, 0.0),
    'warm': (1.15, 1.0, 0.0, -10, 0.35),
    'cool': (1.15, 1.0, 0.03, 15, 0.0),
    'dramatic': (1.30, 1.28, -0.03, 0, 0.0),
    'mono': (0.0, 1.05, 0.0, 0, 0.0),
    'chrome': (1.25, 1.12, 0.04, 0, 0.0),
    'fade': (0.80, 0.88, 0.08, 0, 0.0),
    'nostalgia': (1.0, 0.95, 0.03, 0, 0.55),
    'electric': (1.70, 1.20, 0.0, -25, 0.0),
    'sunset': (1.40, 1.0, 0.02, -18, 0.20),
    'arctic': (0.75, 1.0, 0.08, 30, 0.0),
    'infrared': (1.90, 1.35, 0.0, -70, 0.0),
}

_SEPIA_MATRIX = (
    (0.393, 0.769, 0.189),
    (0.349, 0.686, 0.168),
    (0.272, 0.534, 0.131),
)


def _fmt(value: float) -> str:
    text = f'{value:.3f}'.rstrip('0').rstrip('.')
    return text if text not in ('-0', '') else '0'


def studio_filter_chain(filter_name='', filter_strength=100, adjust=None) -> str:
    """ffmpeg filter chain for a studio preset + adjustments ('' = identity)."""
    try:
        strength = max(0.0, min(100.0, float(filter_strength))) / 100.0
    except (TypeError, ValueError):
        strength = 1.0

    saturation, contrast, brightness, hue, sepia = _STUDIO_PRESETS.get(
        str(filter_name or '').strip().lower(), (1.0, 1.0, 0.0, 0, 0.0),
    )
    saturation = 1 + (saturation - 1) * strength
    contrast = 1 + (contrast - 1) * strength
    brightness *= strength
    hue *= strength
    sepia *= strength

    adjust = adjust if isinstance(adjust, dict) else {}
    for key, kind in (('brightness', 'b'), ('contrast', 'c'), ('saturation', 's')):
        flat = adjust.get(f'adjust_{key}')
        if flat is not None:
            try:
                delta = max(-100.0, min(100.0, float(flat)))
            except (TypeError, ValueError):
                continue
            if kind == 'b':
                brightness += delta / 200.0
            elif kind == 'c':
                contrast *= 1 + delta / 100.0
            else:
                saturation *= 1 + delta / 100.0
            continue
        value = adjust.get(key)
        if value is None:
            continue
        try:
            value = max(0.0, min(100.0, float(value)))
        except (TypeError, ValueError):
            continue
        if kind == 'b':
            brightness += (value - 50) / 100.0
        elif kind == 'c':
            contrast *= value / 50.0 if value > 0 else 0.0
        else:
            saturation *= value / 50.0 if value > 0 else 0.0

    parts = []
    if sepia > 0.001:
        rows = []
        names = (('rr', 'rg', 'rb'), ('gr', 'gg', 'gb'), ('br', 'bg', 'bb'))
        for row_idx, row in enumerate(_SEPIA_MATRIX):
            for col_idx, coeff in enumerate(row):
                blended = (1 - sepia) * (1.0 if row_idx == col_idx else 0.0) + sepia * coeff
                rows.append(f'{names[row_idx][col_idx]}={_fmt(blended)}')
        parts.append('colorchannelmixer=' + ':'.join(rows))
    eq = []
    if abs(brightness) > 0.001:
        eq.append(f'brightness={_fmt(brightness)}')
    if abs(contrast - 1) > 0.001:
        eq.append(f'contrast={_fmt(contrast)}')
    if abs(saturation - 1) > 0.001:
        eq.append(f'saturation={_fmt(saturation)}')
    if eq:
        parts.append('eq=' + ':'.join(eq))
    if abs(hue) > 0.01:
        parts.append(f'hue=h={_fmt(hue)}')
    return ','.join(parts)


# Voice-effect approximations (pitch via resample-rate + tempo restore):
_VOICE_EFFECT_CHAINS = {
    'chipmunk': 'asetrate=66000,aresample=44100,atempo=0.667',
    'deep': 'asetrate=30000,aresample=44100,atempo=1.470',
    'robot': 'tremolo=f=30:d=0.8,bandpass=f=1000:width_type=o:w=1',
    'echo': 'aecho=0.8:0.7:60:0.3',
}


def studio_audio_chain(
    speed: float = 1.0,
    reverse: bool = False,
    voice_effect: str = '',
    volume: int = 100,
    enhance: bool = False,
) -> str:
    """ffmpeg audio chain for studio speed/reverse/voice/volume/enhance.

    Returns '' for the identity chain. Order: reverse → tempo → voice
    effect → enhance (denoise + compressor) → volume.
    """
    parts: list[str] = []
    if reverse:
        parts.append('areverse')
    try:
        speed_value = float(speed)
    except (TypeError, ValueError):
        speed_value = 1.0
    if speed_value > 0 and abs(speed_value - 1.0) > 0.001:
        parts.append(f'atempo={_fmt(max(0.5, min(100.0, speed_value)))}')
    effect = _VOICE_EFFECT_CHAINS.get(str(voice_effect or '').strip().lower())
    if effect:
        parts.append(effect)
    if enhance:
        parts.append('afftdn')
        parts.append('acompressor=threshold=-18dB:ratio=3:attack=5:release=50')
    try:
        volume_value = int(volume)
    except (TypeError, ValueError):
        volume_value = 100
    if volume_value != 100:
        parts.append(f'volume={_fmt(max(0, min(200, volume_value)) / 100)}')
    return ','.join(parts)


def compose_video_card(
    media_url: str,
    base_png: bytes,
    over_png: bytes | None,
    rect: tuple[int, int, int, int],
    radius: int = MEDIA_RADIUS,
    link: str = '',
    caption: str = '',
    author: str = '',
    trim_start_ms: int | None = None,
    filter_name: str = '',
    filter_strength: int = 100,
    adjust: dict | None = None,
    speed: float = 1.0,
    reverse: bool = False,
    freeze_frame: bool = False,
    freeze_at_ms: int = 0,
    opacity: float = 1.0,
    mask: str = 'none',
    voice_effect: str = '',
    volume: int = 100,
    enhance: bool = False,
    reduce_noise: bool = False,
) -> bytes:
    """Return an MP4 of the clip composed into the BuddyUp card.

    The clip is *fitted* inside the media block: a blurred, darkened copy of
    the video fills the block and the full frame sits centred on top, so the
    viewer always sees the whole shot rather than a crop that may have cut
    the subject in half. The source audio is carried across in full.
    """
    ffmpeg = ffmpeg_executable()
    if not ffmpeg:
        raise VideoCardError('Video composition is not available on this server.')

    x, y, w, h = rect
    trim_start = trim_start_seconds(trim_start_ms)

    with tempfile.TemporaryDirectory() as tmp:
        tmpdir = Path(tmp)
        base_path = tmpdir / 'base.png'
        over_path = tmpdir / 'over.png'
        mask_path = tmpdir / 'mask.png'
        out_path = tmpdir / 'card.mp4'

        base_path.write_bytes(base_png)
        mask_shape = str(mask or '').strip().lower()
        mask_path.write_bytes(_rounded_mask(
            w, h, radius,
            shape=mask_shape if mask_shape in ('circle', 'rect') else 'rounded',
        ))
        if over_png:
            over_path.write_bytes(over_png)

        source = _resolve_source_input(media_url)

        command = [
            ffmpeg, '-y', '-hide_banner', '-loglevel', 'error',
        ]
        # An input seek is frame-accurate when the stream is re-encoded, and
        # it avoids decoding the footage before the post's start.
        if trim_start:
            command += ['-ss', f'{trim_start:.3f}']
        command += [
            '-i', source,
            '-i', str(base_path),
        ]
        base_index = 1
        over_index = None
        if over_png:
            command += ['-i', str(over_path)]
            over_index = 2
        command += ['-i', str(mask_path)]
        mask_index = (over_index + 1) if over_index is not None else base_index + 1

        # The clip is scaled once and reused: the blurred backdrop is derived
        # from that same scaled frame, which keeps the cost to a single
        # resample of the source instead of two.
        # The studio look (preset + adjustments stored in edit_meta) is
        # applied to the foreground plate only; the blurred backdrop stays
        # neutral so the clip keeps its framed-photo feel. Timeline FX burn
        # in on the same branch, in source-timeline order: colour →
        # denoise → freeze hold → reverse → speed → opacity. (Entrance
        # animations are client-only playback flavour, not export content.)
        studio_chain = studio_filter_chain(filter_name, filter_strength, adjust)
        fg_steps = [s for s in (studio_chain, 'hqdn3d=2:1:2:1' if reduce_noise else '') if s]
        try:
            speed_value = float(speed)
        except (TypeError, ValueError):
            speed_value = 1.0
        if speed_value <= 0:
            speed_value = 1.0
        try:
            opacity_value = max(0.0, min(1.0, float(opacity)))
        except (TypeError, ValueError):
            opacity_value = 1.0

        # Freeze-frame hold needs the probed duration to clone the tail;
        # without a probe (or a sane freeze point) it is skipped.
        freeze_graph = ''
        freeze_at_s = max(0, int(freeze_at_ms or 0)) / 1000.0
        if freeze_frame and freeze_at_s >= 0.04:
            duration = _probe_duration(source)
            if duration and duration > freeze_at_s + 0.15:
                frame_s = 1.0 / CARD_FPS
                remaining = duration - freeze_at_s
                freeze_graph = (
                    f"[fg1]split[fga][fgb];"
                    f"[fga]trim=end={freeze_at_s:.3f},setpts=PTS-STARTPTS[head];"
                    f"[fgb]trim=start={freeze_at_s:.3f}:end={freeze_at_s + frame_s:.3f},"
                    f"setpts=PTS-STARTPTS,"
                    f"tpad=stop_mode=clone:stop_duration={remaining:.3f}[still];"
                    f"[head][still]concat=n=2:v=1:a=0[fg2];"
                )

        tail_steps = []
        if reverse:
            tail_steps.append('reverse')
        if abs(speed_value - 1.0) > 0.001:
            tail_steps.append(f'setpts=PTS/{_fmt(speed_value)}')
        if opacity_value < 0.999:
            tail_steps.append(f'format=rgba,colorchannelmixer=aa={_fmt(opacity_value)}')

        fg_graph = 'split[fg0][bg0];'
        fg_label = 'fg0'
        if fg_steps:
            fg_graph += f"[fg0]{','.join(fg_steps)}[fg1];"
            fg_label = 'fg1'
        elif freeze_graph:
            fg_graph += '[fg0]null[fg1];'
            fg_label = 'fg1'
        if freeze_graph:
            fg_graph += freeze_graph
            fg_label = 'fg2'
        if tail_steps:
            fg_graph += f"[{fg_label}]{','.join(tail_steps)}[fg];"
        elif fg_label != 'fg':
            fg_graph += f'[{fg_label}]null[fg];'

        audio_chain = studio_audio_chain(
            speed=speed_value, reverse=reverse,
            voice_effect=voice_effect, volume=volume, enhance=enhance,
        )
        use_audio_filter = bool(audio_chain) and _has_audio_stream(source) is not False

        filter_complex = (
            f"[0:v]fps={CARD_FPS},"
            f"scale={w}:{h}:force_original_aspect_ratio=decrease:flags=bicubic,"
            f"setsar=1,{fg_graph}"
            f"[bg0]scale=64:48:force_original_aspect_ratio=increase:flags=fast_bilinear,"
            f"crop=64:48,gblur=sigma=4,scale={w}:{h}:flags=fast_bilinear,"
            f"eq=brightness=-0.3:saturation=1.1[bgv];"
            f"[bgv][fg]overlay=(W-w)/2:(H-h)/2[plate];"
            f"[{mask_index}:v]format=gray[msk];"
            f"[plate][msk]alphamerge[platea];"
            f"[{base_index}:v]format=rgba[base];"
            f"[base][platea]overlay={x}:{y}:format=auto[e1];"
        )
        if over_index is not None:
            filter_complex += (
                f"[{over_index}:v]format=rgba[over];"
                f"[e1][over]overlay=0:0:format=auto[outv];"
            )
        else:
            filter_complex += "[e1]null[outv];"
        if use_audio_filter:
            filter_complex += f"[0:a]{audio_chain}[aout];"

        command += [
            '-filter_complex', filter_complex,
            '-map', '[outv]',
            '-map', '[aout]' if use_audio_filter else '0:a?',
            '-c:v', 'libx264', '-preset', 'ultrafast', '-crf', '26',
            '-pix_fmt', 'yuv420p',
            '-c:a', 'aac', '-b:a', '128k',
            '-movflags', '+faststart',
        ]
        # The safety cap keeps a render bounded; a shorter clip keeps all of
        # it, so nothing the post shows is ever dropped.
        command += ['-t', f'{MAX_RENDER_SECONDS:.3f}', '-shortest']

        metadata = [
            '-metadata', f'title=BuddyUp Fit{(" — " + author) if author else ""}',
            '-metadata', 'artist=BuddyUp Fit',
            '-metadata', 'comment=Shared from BuddyUp Fit',
        ]
        if link:
            metadata += ['-metadata', f'description={link}']
        if caption:
            metadata += ['-metadata', f'synopsis={caption[:400]}']
        command += metadata

        command += [str(out_path)]

        try:
            result = subprocess.run(
                command,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                timeout=MAX_RENDER_SECONDS,
                check=False,
            )
        except subprocess.TimeoutExpired:
            raise VideoCardError('Timed out while composing the video card.')
        except Exception as exc:
            raise VideoCardError(f'Video composition failed: {exc}')

        if result.returncode != 0 or not out_path.exists():
            detail = result.stderr.decode('utf-8', 'replace').strip().splitlines()
            message = detail[-1] if detail else 'unknown error'
            raise VideoCardError(f'Video composition failed: {message}')

        data = out_path.read_bytes()

    if not data:
        raise VideoCardError('Video composition produced an empty file.')
    return data


# --- Job plumbing -----------------------------------------------------------
#
# A render takes about as long as the clip, so it cannot run inside the
# request: Django's ASGI handler runs synchronous views on one shared thread
# and a long render there stalls every other API request. The job runs on a
# worker thread instead and the client polls for the result.
#
# The rendered file is written to disk rather than kept in the cache: a card
# is several megabytes, and the cache is a small Redis with an LRU policy
# that other features depend on.

_render_pool = ThreadPoolExecutor(max_workers=2, thread_name_prefix='videocard')
_render_lock = threading.Lock()


def _render_dir() -> Path:
    """Where finished cards are written. Kept outside MEDIA_ROOT so the
    files are only reachable through the authenticated status endpoint."""
    from django.conf import settings

    configured = getattr(settings, 'VIDEO_CARD_TMP_DIR', '')
    path = (
        Path(configured)
        if configured
        else Path(settings.MEDIA_ROOT).parent / 'tmp' / 'video_cards'
    )
    path.mkdir(parents=True, exist_ok=True)
    return path


def _result_key(job_id: str) -> str:
    return f'videocard:result:{job_id}'


def _status_key(job_id: str) -> str:
    return f'videocard:status:{job_id}'


def _prune_old_cards() -> None:
    """Drop cards older than the result TTL so the directory cannot grow
    without bound on a server that never gets read."""
    import time

    cutoff = time.time() - result_ttl()
    try:
        for entry in _render_dir().iterdir():
            try:
                if entry.is_file() and entry.stat().st_mtime < cutoff:
                    entry.unlink()
            except OSError:
                continue
    except OSError:
        return


def submit_video_card(job_id: str, render) -> None:
    """Run `render()` on a worker thread and record the outcome."""

    def run() -> None:
        ttl = result_ttl()
        try:
            data = render()
        except Exception as exc:  # noqa: BLE001 — surfaced to the client
            logger.warning('video card render failed: %s', exc)
            cache.set(
                _status_key(job_id),
                {'status': 'failed', 'error': str(exc)},
                ttl,
            )
            return
        try:
            target = _render_dir() / f'{job_id}.mp4'
            target.write_bytes(data)
        except OSError as exc:
            logger.warning('could not store the rendered video card: %s', exc)
            cache.set(
                _status_key(job_id),
                {'status': 'failed', 'error': 'The rendered card could not be stored.'},
                ttl,
            )
            return
        cache.set(_result_key(job_id), str(target), ttl)
        cache.set(_status_key(job_id), {'status': 'ready', 'size': len(data)}, ttl)
        _prune_old_cards()

    with _render_lock:
        cache.set(_status_key(job_id), {'status': 'pending'}, PENDING_TTL)
    _render_pool.submit(run)


def video_card_status(job_id: str) -> dict | None:
    """Return the job's status, or None when the job is unknown."""
    return cache.get(_status_key(job_id))


def video_card_path(job_id: str) -> Path | None:
    """Return the path of the rendered card, or None when it is gone."""
    stored = cache.get(_result_key(job_id))
    if not stored:
        return None
    path = Path(stored)
    try:
        return path if path.is_file() else None
    except OSError:
        return None


def new_job_id() -> str:
    return uuid.uuid4().hex


def video_card_response(path: Path, filename_stem: str) -> HttpResponse:
    """Stream a rendered card back as a downloadable MP4."""
    response = FileResponse(
        path.open('rb'),
        content_type='video/mp4',
        as_attachment=True,
        filename=f'buddyup_{filename_stem}.mp4',
    )
    response['X-Content-Type-Options'] = 'nosniff'
    return response


def video_card_error_response(exc: VideoCardError) -> Response:
    return Response({
        'success': False, 'data': None,
        'message': str(exc),
        'errors': None, 'pagination': None,
    }, status=status.HTTP_503_SERVICE_UNAVAILABLE)
