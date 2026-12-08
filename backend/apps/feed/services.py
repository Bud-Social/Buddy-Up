"""Live-source updates for feed posts.

A post linked to a countdown or routine (``Post.source_countdown`` /
``Post.source_routine``) is a live card: its numbers move after publish.
When the source changes, the author's clients should re-fetch those posts
instead of sitting on the snapshot they were rendered with.

``broadcast_source_updated`` is the one entry point: it groups the given
posts by author, pushes a ``post.updated`` channel-layer event to each
author's ``user_<id>`` group, and records a ``source_updated``
notification for the author. It is deliberately best-effort — a missing
channel layer or a notification failure must never break the countdown
write that triggered it — and lazy about its imports so it can be called
from signals registered in ``FeedConfig.ready`` without import cycles.
"""

import logging

logger = logging.getLogger(__name__)


def broadcast_source_updated(source_post_qs):
    """Notify each distinct author of ``source_post_qs`` their post(s) changed.

    ``source_post_qs`` is a queryset (or any iterable) of ``Post`` rows
    linked to the source that just changed. Returns the number of authors
    notified. Never raises.
    """
    try:
        posts = list(source_post_qs)
    except Exception:  # noqa: BLE001
        logger.exception('broadcast_source_updated: could not list posts')
        return 0
    if not posts:
        return 0

    by_author = {}
    for post in posts:
        by_author.setdefault(post.author_id, []).append(post)

    notified = 0
    for author_id, author_posts in by_author.items():
        post_ids = [str(post.id) for post in author_posts]
        _send_channel_event(author_id, post_ids)
        _notify_author(author_id, post_ids)
        notified += 1
    return notified


def _send_channel_event(author_id, post_ids):
    try:
        from asgiref.sync import async_to_sync
        from channels.layers import get_channel_layer

        channel_layer = get_channel_layer()
        if channel_layer is None:
            return
        async_to_sync(channel_layer.group_send)(
            f'user_{author_id}',
            {'type': 'post.updated', 'post_ids': post_ids},
        )
    except Exception:  # noqa: BLE001 — realtime is best-effort
        logger.exception('broadcast_source_updated: channel send failed')


def _notify_author(author_id, post_ids):
    try:
        from apps.notifications.tasks import create_notification

        from django.utils import timezone

        create_notification(
            str(author_id),
            'source_updated',
            'Your shared post updated',
            body='A countdown or routine linked to your post changed.',
            metadata={'post_ids': post_ids},
            # One advance can write several stream events (check-in +
            # complete) in the same second; bucket by minute so the author
            # gets one notification, not one per event.
            dedupe_key=(
                f'source_updated:{author_id}:'
                f'{",".join(sorted(post_ids))}:'
                f'{timezone.now().strftime("%Y%m%d%H%M")}'
            ),
        )
    except Exception:  # noqa: BLE001 — the write that triggered us already landed
        logger.exception('broadcast_source_updated: notification failed')
