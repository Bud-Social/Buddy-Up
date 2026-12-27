import os

from celery import Celery

from common.celery_schedule import CELERY_BEAT_SCHEDULE

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'config.settings.development')

app = Celery('buddyup')
app.config_from_object('django.conf:settings', namespace='CELERY')
app.autodiscover_tasks()

__all__ = ('app', 'CELERY_BEAT_SCHEDULE')
