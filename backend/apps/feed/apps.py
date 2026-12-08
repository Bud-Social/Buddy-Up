from django.apps import AppConfig


class FeedConfig(AppConfig):
    default_auto_field = 'django.db.models.BigAutoField'
    name = 'apps.feed'
    label = 'feed'

    def ready(self):
        # Live source cards: when a linked countdown or routine moves,
        # tell the post's author so their clients re-fetch the post.
        # Imports stay inside ready()/the handlers — countdowns imports
        # feed models at view time, so top-level imports here could cycle.
        from django.db.models.signals import post_save

        from .services import broadcast_source_updated

        def _on_countdown_event(sender, instance, **kwargs):
            from .models import Post

            broadcast_source_updated(
                Post.objects.filter(source_countdown_id=instance.countdown_id)
            )

        def _on_routine_checkin(sender, instance, **kwargs):
            from .models import Post

            broadcast_source_updated(
                Post.objects.filter(source_routine_id=instance.routine_id)
            )

        try:
            from apps.countdowns.models import CountdownEvent, RoutineCheckIn
        except Exception:  # noqa: BLE001 — countdowns app unavailable; helper stays callable directly
            return
        post_save.connect(
            _on_countdown_event, sender=CountdownEvent,
            dispatch_uid='feed_broadcast_on_countdown_event',
        )
        post_save.connect(
            _on_routine_checkin, sender=RoutineCheckIn,
            dispatch_uid='feed_broadcast_on_routine_checkin',
        )
