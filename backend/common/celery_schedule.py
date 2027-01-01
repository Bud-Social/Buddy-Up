"""Celery beat entries owned by ``config/celery.py``.

Kept in a side-effect-free module so ``config.settings.base`` can merge them
into Django's ``CELERY_BEAT_SCHEDULE`` without importing ``config.celery``
while Django is still loading the ``config`` package.
"""
from celery.schedules import crontab

# Entries defined here take precedence over settings.CELERY_BEAT_SCHEDULE
# (base.py) when keys collide.
CELERY_BEAT_SCHEDULE = {
    'generate-feed-cache': {
        'task': 'apps.feed.tasks.generate_feed_cache',
        'schedule': crontab(minute='*/5'),
    },
    'expire-moments': {
        'task': 'apps.feed.tasks.expire_moments',
        'schedule': crontab(minute='0'),
    },
    'check-streaks': {
        'task': 'apps.profiles.tasks.check_streaks',
        'schedule': crontab(hour='0', minute='0'),
    },
    'send-streak-reminder': {
        'task': 'apps.profiles.tasks.send_streak_reminder',
        'schedule': crontab(hour='18', minute='0'),
    },
    'dispatch-routine-reminders': {
        'task': 'apps.countdowns.tasks.dispatch_routine_reminders',
        'schedule': crontab(minute='*/5'),
    },
    'dispatch-missed-routine-alerts': {
        'task': 'apps.countdowns.tasks.dispatch_missed_routine_alerts',
        'schedule': crontab(minute='5'),
    },
    'dispatch-missed-countdown-alerts': {
        'task': 'apps.countdowns.tasks.dispatch_missed_countdown_alerts',
        'schedule': crontab(hour=20, minute=5),
    },
    'clear-expired-sessions': {
        'task': 'apps.sessions.tasks.clear_expired_sessions',
        'schedule': crontab(minute='0'),
    },
    'generate-gym-schedule-notifications': {
        'task': 'apps.gyms.tasks.generate_schedule_notifications',
        'schedule': crontab(minute='0'),
    },
    'refresh-artifact-exchange-rates': {
        'task': 'apps.wallet.tasks.refresh_exchange_rates',
        'schedule': crontab(day_of_week='1'),
    },
    'sweep-tier-grace-periods': {
        'task': 'apps.gyms.tasks.sweep_tier_grace_periods',
        'schedule': crontab(hour='2', minute='45'),
    },
    'scan-random-drop-pool': {
        'task': 'apps.lives.tasks.scan_random_drop_pool',
        'schedule': 30.0,
    },
    'send-live-reminders': {
        'task': 'apps.lives.tasks.send_live_reminders',
        'schedule': 60.0,
    },
    'retry-failed-replays': {
        'task': 'apps.lives.tasks.retry_failed_replays',
        'schedule': crontab(minute='*/30'),
    },
    'clear-locked-balance': {
        'task': 'apps.wallet.tasks.clear_locked_balance',
        'schedule': crontab(hour='*/2'),
    },
    'process-pending-withdrawals': {
        'task': 'apps.wallet.tasks.process_pending_withdrawals',
        'schedule': crontab(minute='*/15'),
    },
    # Saved withdrawal automations (interval / minimum-balance rules). The task
    # itself decides which rules are due, so a frequent schedule is cheap.
    'run-withdrawal-automations': {
        'task': 'apps.wallet.tasks.run_withdrawal_automations',
        'schedule': crontab(minute='*/15'),
    },
    # Settles STK pushes whose Daraja callback never arrived; a no-op
    # until Daraja is configured on the deployment.
    'reconcile-pending-mpesa': {
        'task': 'apps.wallet.tasks.reconcile_pending_mpesa',
        'schedule': crontab(minute='*/2'),
    },
    # Analytics. Duplicate of the settings entries on purpose: celery.py is the
    # file an operator reads to see what the worker actually runs, and the merge
    # in settings treats these two as one schedule with these keys winning on
    # collision.
    'analytics-daily-rollup': {
        'task': 'apps.analytics.tasks.rollup_daily_platform_metrics',
        'schedule': crontab(hour='4', minute='20'),
    },
    'analytics-event-retention': {
        'task': 'apps.analytics.tasks.purge_expired_analytics_events',
        'schedule': crontab(hour='4', minute='40'),
    },
}
