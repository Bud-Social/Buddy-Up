import os
from datetime import timedelta
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent.parent

INSTALLED_APPS = [
    'daphne',
    'django.contrib.admin',
    'django.contrib.auth',
    'django.contrib.contenttypes',
    'django.contrib.sessions',
    'django.contrib.messages',
    'django.contrib.staticfiles',

    # Third-party
    'rest_framework',
    'rest_framework_simplejwt',
    'rest_framework_simplejwt.token_blacklist',
    'corsheaders',

    'django_filters',
    'drf_spectacular',
    'django_celery_beat',
    'django_celery_results',
    'social_django',
    'django_otp',
    'django_otp.plugins.otp_totp',
    'cloudinary_storage',
    'cloudinary',

    # Shared helpers — hosts the schema_status / validate_deploy
    # management commands; has no concrete models so no migrations.
    'common',

    # BuddyUp Fit apps
    'apps.accounts',
    'apps.profiles',
    'apps.feed',
    'apps.gyms',
    'apps.lives',
    'apps.sessions',
    'apps.messaging',
    'apps.marketplace',
    'apps.wallet',
    'apps.notifications',
    'apps.moderation',
    'apps.verification',
    'apps.ai',
    'apps.analytics',
    'apps.gamification',
    'apps.guardians',
    'apps.alarms',
    'apps.waitlist',
    'apps.countdowns',
    'apps.communities',
    # Staff read/act surface mounted at /api/v1/portal/. Deliberately NOT named
    # 'admin' — a top-level app called 'admin' would shadow django.contrib.admin.
    'apps.admin_portal',
    # Staff roles + two-person approvals, mounted at /api/v1/governance/.
    # Owns the scope definitions that admin_portal's ScopedPlatformAdmin
    # enforces, so it must load after admin_portal's permission class imports it.
    'apps.governance',
    # Self-hosted LiveKit control-plane webhooks and operator health probe.
    'apps.realtime',
]

MIDDLEWARE = [
    'corsheaders.middleware.CorsMiddleware',
    'django.middleware.security.SecurityMiddleware',
    'common.middleware.RequestIdMiddleware',
    'whitenoise.middleware.WhiteNoiseMiddleware',
    'django.contrib.sessions.middleware.SessionMiddleware',
    'django.middleware.common.CommonMiddleware',
    'django.middleware.csrf.CsrfViewMiddleware',
    'django.contrib.auth.middleware.AuthenticationMiddleware',
    'common.middleware.ConsentEnforcementMiddleware',
    'django.contrib.messages.middleware.MessageMiddleware',
    'django.middleware.clickjacking.XFrameOptionsMiddleware',
]

# django-cors-headers: allow the custom headers the clients send. Without
# 'idempotency-key' here, video/media uploads fail CORS preflight entirely.
# Without 'x-device-id' here, every client request (auth included) fails
# preflight because both web and Flutter clients send it on all calls.
# Without 'x-totp-enrolment-token' here, /auth/totp/setup/ and /auth/totp/verify/
# fail preflight: the browser gets a 200 on OPTIONS, decides the header is not
# allowed, and silently never sends the GET or POST. The 2FA page then renders,
# its setup fetch rejects, and the user is bounced to /login with no way in.
from corsheaders.defaults import default_headers  # noqa: E402

CORS_ALLOW_HEADERS = [
    *default_headers,
    'idempotency-key',
    'x-device-id',
    'x-totp-enrolment-token',
]

# The web client (buddyupfit.com) calls this API (api.buddyup.app) with
# credentials: the httpOnly refresh cookie set by the auth endpoints. Exact
# origin allowlist only — never combine credentials with a wildcard origin.
CORS_ALLOW_CREDENTIALS = True

ROOT_URLCONF = 'config.urls'

TEMPLATES = [
    {
        'BACKEND': 'django.template.backends.django.DjangoTemplates',
        'DIRS': [],
        'APP_DIRS': True,
        'OPTIONS': {
            'context_processors': [
                'django.template.context_processors.debug',
                'django.template.context_processors.request',
                'django.contrib.auth.context_processors.auth',
                'django.contrib.messages.context_processors.messages',
            ],
        },
    },
]

WSGI_APPLICATION = 'config.wsgi.application'
ASGI_APPLICATION = 'config.asgi.application'

AUTH_USER_MODEL = 'accounts.User'

# Database
# Railway provides a single postgres URL. Fall back to discrete DB_* vars for
# the docker-compose stack.
import urllib.parse as _urlparse  # noqa: E402

_DATABASE_URL = os.environ.get('DATABASE_URL', '')


def _database_from_url(url: str) -> dict:
    parsed = _urlparse.urlparse(url)
    return {
        'ENGINE': 'django.db.backends.postgresql',
        'NAME': parsed.path.lstrip('/') or 'postgres',
        'USER': parsed.username or 'postgres',
        'PASSWORD': parsed.password or '',
        'HOST': parsed.hostname or 'localhost',
        'PORT': parsed.port or '5432',
    }


if _DATABASE_URL:
    DATABASES = {'default': _database_from_url(_DATABASE_URL)}
else:
    DATABASES = {
        'default': {
            'ENGINE': 'django.db.backends.postgresql',
            'NAME': os.environ.get('DB_NAME', 'buddyup_dev'),
            'USER': os.environ.get('DB_USER', 'buddyup'),
            'PASSWORD': os.environ.get('DB_PASSWORD', 'devpassword'),
            'HOST': os.environ.get('DB_HOST', 'db'),
            'PORT': os.environ.get('DB_PORT', '5432'),
        }
    }

# Database connection handling: reuse connections within a worker instead of
# opening a new one per request, and verify health so a half-closed pool is
# recycled rather than accumulating.
DATABASES['default'].update({
    'CONN_MAX_AGE': int(os.environ.get('CONN_MAX_AGE', '60')),
    'CONN_HEALTH_CHECKS': True,
})

# Redis / Channels
REDIS_URL = os.environ.get('REDIS_URL', 'redis://redis:6379/0')

CHANNEL_LAYERS = {
    'default': {
        'BACKEND': 'channels_redis.core.RedisChannelLayer',
        'CONFIG': {
            'hosts': [REDIS_URL],
        },
    },
}

# Shared cache. Redis when available (multi-worker safe: passkey challenges,
# rate limits), otherwise local memory for dev.
if os.environ.get('REDIS_URL'):
    # Resilient wrapper: a Redis outage degrades to an empty cache instead of
    # 500ing every throttled endpoint (see common/cache.py).
    CACHES = {
        'default': {
            'BACKEND': 'common.cache.ResilientRedisCache',
            'LOCATION': REDIS_URL,
        }
    }
else:
    CACHES = {
        'default': {
            'BACKEND': 'django.core.cache.backends.locmem.LocMemCache',
        }
    }

# Celery
CELERY_BROKER_URL = REDIS_URL
CELERY_RESULT_BACKEND = 'django-db'
CELERY_ACCEPT_CONTENT = ['json']
CELERY_TASK_SERIALIZER = 'json'
CELERY_RESULT_SERIALIZER = 'json'
CELERY_TIMEZONE = 'UTC'
CELERY_TASK_DEFAULT_QUEUE = 'default'
CELERY_TASK_QUEUES = {
    'default': {},
    'high_priority': {},
    'media': {},
    'ai': {},
}
CELERY_TASK_ROUTES = {
    'apps.lives.tasks.*': {'queue': 'media'},
    'apps.ai.tasks.*': {'queue': 'ai'},
    'apps.feed.tasks.*': {'queue': 'high_priority'},
    'apps.marketplace.tasks.send_meal_plan_daily_reminders': {'queue': 'high_priority'},
    'apps.marketplace.tasks.send_programme_activity_reminder': {'queue': 'high_priority'},
    'apps.notifications.tasks.*': {'queue': 'high_priority'},
}

# Memory management: recycling workers prevents long-running memory leaks
CELERY_WORKER_MAX_MEMORY_PER_CHILD = 10000

# Beat entries: merged with the module entries from config/celery.py
# (module entries win on key collisions).
from celery.schedules import crontab  # noqa: E402
from common.celery_schedule import (  # noqa: E402
    CELERY_BEAT_SCHEDULE as _MODULE_CELERY_BEAT_SCHEDULE,
)

CELERY_BEAT_SCHEDULE = {
    # Daily 03:15 UTC sweep: hard-deletes accounts whose scheduled deletion
    # date has passed (safety net for the per-user ETA countdown task).
    'sweep-scheduled-deletions': {
        'task': 'apps.accounts.tasks.sweep_scheduled_deletions',
        'schedule': crontab(hour='3', minute='15'),
    },
    'cleanup-expired-otps': {
        'task': 'apps.accounts.tasks.cleanup_expired_otps',
        'schedule': crontab(hour='3', minute='45'),
    },
    'cleanup-expired-sessions': {
        'task': 'apps.accounts.tasks.cleanup_expired_sessions',
        'schedule': crontab(hour='4', minute='0'),
    },
    'wallet-pending-withdrawals': {
        'task': 'apps.wallet.tasks.process_pending_withdrawals',
        'schedule': 300.0,
    },
    'wallet-provider-reconciliation': {
        'task': 'apps.wallet.tasks.reconcile_flutterwave_transactions',
        'schedule': 86400.0,
    },
    'wallet-clearance-release': {
        'task': 'apps.wallet.tasks.clear_locked_balance',
        'schedule': 300.0,
    },
    'verification-document-retention': {
        'task': 'apps.verification.tasks.purge_expired_verification_documents',
        'schedule': 86400.0,
    },
    'advance-calendar-countdowns': {
        'task': 'apps.countdowns.tasks.advance_all_calendar_countdowns',
        'schedule': 900.0,  # every 15 minutes
    },
    # The only thing that deletes moderated content. A takedown hides; this is
    # what destroys it once the appeal window has closed unappealed.
    'moderation-takedown-purge': {
        'task': 'apps.moderation.tasks.purge_expired_takedowns',
        'schedule': 86400.0,
    },
    'meal-plan-daily-reminders': {
        'task': 'apps.marketplace.tasks.send_meal_plan_daily_reminders',
        'schedule': 3600.0,  # Run every hour; task checks if current hour matches subscriber preference
    },
    'event-ticket-reminders': {
        'task': 'apps.marketplace.tasks.send_event_ticket_reminders',
        'schedule': 900.0,  # Every 15 min; notifies holders of events starting within 24h
    },
    'visual-search-index-rebuild': {
        'task': 'apps.ai.tasks.embed_and_index_images',
        'schedule': 604800.0,  # Weekly marketplace image index rebuild
    },
    # Daily rollups for the staff analytics console. 04:20 UTC — after the
    # account/session/verification sweeps (03:15-04:00) so the day's numbers
    # include anything they cleaned up, and before the working day starts.
    'analytics-daily-rollup': {
        'task': 'apps.analytics.tasks.rollup_daily_platform_metrics',
        'schedule': crontab(hour='4', minute='20'),
    },
    # Behavioral-event retention. AnalyticsEvent grew forever until this entry
    # existed; it is the fastest-growing table in the platform and no other
    # beat entry touched it.
    'analytics-event-retention': {
        'task': 'apps.analytics.tasks.purge_expired_analytics_events',
        'schedule': crontab(hour='4', minute='40'),
    },
}

# Merge here, while Django is loading settings, so Celery's django.conf source
# reads the complete schedule regardless of which module imported config first.
CELERY_BEAT_SCHEDULE = {
    **CELERY_BEAT_SCHEDULE,
    **_MODULE_CELERY_BEAT_SCHEDULE,
}

# ---------------------------------------------------------------------------
# Platform analytics (staff console at /api/v1/portal/analytics/)
# ---------------------------------------------------------------------------

#: Longest window a single analytics query may cover. Above this the aggregates
#: degrade into full scans of every source table.
ANALYTICS_MAX_RANGE_DAYS = int(os.environ.get('ANALYTICS_MAX_RANGE_DAYS', '366'))

#: How many days back the daily rollup recomputes on every run. The overlap is
#: deliberate: it repairs a missed beat and picks up rows written late, so there
#: is no separate catch-up path.
ANALYTICS_ROLLUP_LOOKBACK_DAYS = int(
    os.environ.get('ANALYTICS_ROLLUP_LOOKBACK_DAYS', '7'))

#: Behavioral events older than this are hard-deleted by the retention task.
#: Behavioral events are not the durable record of anything — orders, posts,
#: sessions and notifications each have their own table — so ageing them out
#: costs a ranking signal and nothing else. This is retention, not GDPR
#: erasure: erasure on request is apps.accounts' job.
ANALYTICS_EVENT_RETENTION_DAYS = int(
    os.environ.get('ANALYTICS_EVENT_RETENTION_DAYS', '180'))
ANALYTICS_EVENT_PURGE_BATCH = int(os.environ.get('ANALYTICS_EVENT_PURGE_BATCH', '5000'))

#: Row cap for a single CSV/XLSX export. Over the cap is a 400 naming the row
#: count — never a silently truncated file, which would differ from the report
#: the user was looking at.
ANALYTICS_EXPORT_MAX_ROWS = int(os.environ.get('ANALYTICS_EXPORT_MAX_ROWS', '50000'))

# Where the emailed links point.
#
# This defaults to the canonical production host rather than to nothing: the
# staff-invitation email builds its accept URL from this, and a new hire who
# receives a link to localhost has been onboarded to nothing. Override it when
# staging on a different domain.
PUBLIC_FRONTEND_URL = os.environ.get('PUBLIC_FRONTEND_URL') or 'https://buddyup.app'
FRONTEND_BASE_URL = os.environ.get('FRONTEND_BASE_URL') or PUBLIC_FRONTEND_URL
EMAIL_LOGO_URL = os.environ.get('EMAIL_LOGO_URL') or (
    f"{PUBLIC_FRONTEND_URL.rstrip('/')}/icons/icon-512.png"
)

# Password validation
AUTH_PASSWORD_VALIDATORS = [
    {'NAME': 'django.contrib.auth.password_validation.UserAttributeSimilarityValidator'},
    {'NAME': 'django.contrib.auth.password_validation.MinimumLengthValidator', 'OPTIONS': {'min_length': 8}},
    {'NAME': 'django.contrib.auth.password_validation.CommonPasswordValidator'},
    {'NAME': 'django.contrib.auth.password_validation.NumericPasswordValidator'},
]

# Internationalization
LANGUAGE_CODE = 'en-us'
TIME_ZONE = 'UTC'
USE_I18N = True
USE_TZ = True

STATIC_URL = 'static/'
STATIC_ROOT = BASE_DIR / 'staticfiles'

# Whitenoise serves collected static files from the container itself — no
# separate static host required on Railway. The `default` storage backend is
# chosen below (Cloudinary with filesystem fallback).
STORAGES = {
    'staticfiles': {
        'BACKEND': 'whitenoise.storage.CompressedManifestStaticFilesStorage',
    },
}

MEDIA_URL = 'media/'
MEDIA_ROOT = BASE_DIR / 'media'

# Rendered video share cards (common/video_card.py). Finished cards are
# written here and streamed back through the authenticated status endpoint;
# they are pruned after VIDEO_CARD_TTL. Defaults to a sibling of MEDIA_ROOT.
VIDEO_CARD_TMP_DIR = os.environ.get('VIDEO_CARD_TMP_DIR', '') or str(BASE_DIR / 'tmp' / 'video_cards')
VIDEO_CARD_TTL = int(os.environ.get('VIDEO_CARD_TTL', 3600))

# Upload limits — allow larger post media (photos, videos, documents).
DATA_UPLOAD_MAX_MEMORY_SIZE = int(os.environ.get('DATA_UPLOAD_MAX_MEMORY_SIZE', 52428800))
FILE_UPLOAD_MAX_MEMORY_SIZE = int(os.environ.get('FILE_UPLOAD_MAX_MEMORY_SIZE', 52428800))
DATA_UPLOAD_MAX_NUMBER_FILES = int(os.environ.get('DATA_UPLOAD_MAX_NUMBER_FILES', 24))

# Messaging attachment storage (S3-compatible, falls back to FileSystemStorage)
MESSAGING_S3_ENDPOINT = os.environ.get('MESSAGING_S3_ENDPOINT', '')
MESSAGING_S3_BUCKET = os.environ.get('MESSAGING_S3_BUCKET', '')
MESSAGING_S3_ACCESS_KEY = os.environ.get('MESSAGING_S3_ACCESS_KEY', '')
MESSAGING_S3_SECRET_KEY = os.environ.get('MESSAGING_S3_SECRET_KEY', '')
MESSAGING_S3_REGION = os.environ.get('MESSAGING_S3_REGION', 'us-east-1')
MESSAGING_S3_PRESIGNED_EXPIRY = int(os.environ.get('MESSAGING_S3_PRESIGNED_EXPIRY', '3600'))

DEFAULT_AUTO_FIELD = 'django.db.models.BigAutoField'

# DRF
REST_FRAMEWORK = {
    'DEFAULT_AUTHENTICATION_CLASSES': (
        'common.authentication.SafeJWTAuthentication',
        'rest_framework_simplejwt.authentication.JWTAuthentication',
    ),
    'DEFAULT_PERMISSION_CLASSES': (
        'rest_framework.permissions.IsAuthenticatedOrReadOnly',
    ),
    'DEFAULT_PAGINATION_CLASS': 'common.pagination.CursorPagination',
    'DEFAULT_PAGE_SIZE': 20,
    'DEFAULT_FILTER_BACKENDS': (
        'django_filters.rest_framework.DjangoFilterBackend',
        'rest_framework.filters.SearchFilter',
        'rest_framework.filters.OrderingFilter',
    ),
    'DEFAULT_RENDERER_CLASSES': (
        'rest_framework.renderers.JSONRenderer',
    ),
    'EXCEPTION_HANDLER': 'common.exceptions.custom_exception_handler',
    'DEFAULT_SCHEMA_CLASS': 'drf_spectacular.openapi.AutoSchema',
    'DEFAULT_THROTTLE_CLASSES': [
        'rest_framework.throttling.ScopedRateThrottle',
    ],
    'DEFAULT_THROTTLE_RATES': {
        'registration': '10/h',
        'login': '30/h',
        'otp': '10/h',
        'password_reset': '3/h',
        'upload_attachment': '20/h',
        'ai_food_recognize': '30/h',
        'uploads': '60/h',
        'link_preview': '30/h',
        'checkout': '10/h',
        'webauthn': '10/h',
        'analytics': '120/min',
        'post_create': '30/h',
        'sounds_write': '20/h',
        'username_check': '30/min',
        'username_change': '3/day',
        'guardian_invite': '10/h',
    },
}

# JWT
SIMPLE_JWT = {
    # Access tokens are bearer credentials and must be short lived. Refresh
    # tokens are bound to a DeviceSession and are rotated on use.
    'ACCESS_TOKEN_LIFETIME': timedelta(minutes=15),
    # Refresh tokens live 180 days; rotation + blacklist-after-rotation
    # (below) still apply on every use.
    'REFRESH_TOKEN_LIFETIME': timedelta(days=180),
    'ROTATE_REFRESH_TOKENS': True,
    'BLACKLIST_AFTER_ROTATION': True,
    'AUTH_HEADER_TYPES': ('Bearer',),
    'AUTH_TOKEN_CLASSES': ('rest_framework_simplejwt.tokens.AccessToken',),
}

# Spectacular
SPECTACULAR_SETTINGS = {
    'TITLE': 'BuddyUp Fit API',
    'DESCRIPTION': 'Health & fitness social platform API',
    'VERSION': '1.0.0',
    'SERVE_INCLUDE_SCHEMA': False,
}

# Release metadata is deliberately environment supplied so deploys can identify
# the running artifact without coupling the application to a CI provider.
RELEASE_VERSION = os.environ.get('RELEASE_VERSION', 'development')
RELEASE_COMMIT = os.environ.get('RELEASE_COMMIT', os.environ.get('RAILWAY_GIT_COMMIT_SHA', 'unknown'))
METRICS_TOKEN = os.environ.get('METRICS_TOKEN', '')

# Email (Zoho SMTP only — SendGrid support has been removed)
EMAIL_BACKEND = os.environ.get('EMAIL_BACKEND', 'django.core.mail.backends.smtp.EmailBackend')
EMAIL_HOST = os.environ.get('EMAIL_HOST', 'smtp.zoho.com')
EMAIL_PORT = int(os.environ.get('EMAIL_PORT', 587))
EMAIL_HOST_USER = os.environ.get('EMAIL_HOST_USER', 'support@buddyupfit.com')
EMAIL_HOST_PASSWORD = os.environ.get('EMAIL_HOST_PASSWORD', '')
# Fallback password tried automatically if the primary password fails
# (e.g. after rotation or expiry). Keeps OTP delivery resilient.
EMAIL_HOST_PASSWORD_FALLBACK = os.environ.get('EMAIL_HOST_PASSWORD_FALLBACK', '')
EMAIL_USE_TLS = os.environ.get('EMAIL_USE_TLS', 'True').lower() in ('true', '1', 'yes')
DEFAULT_FROM_EMAIL = os.environ.get('DEFAULT_FROM_EMAIL', 'support@buddyupfit.com')

# Africa's Talking SMS (used only when both credentials are configured).
AFRICASTALKING_USERNAME = os.environ.get('AFRICASTALKING_USERNAME', '')
AFRICASTALKING_API_KEY = os.environ.get('AFRICASTALKING_API_KEY', '')
AFRICASTALKING_SMS_URL = os.environ.get(
    'AFRICASTALKING_SMS_URL', 'https://api.africastalking.com/version1/messaging'
)

# Social Auth
AUTHENTICATION_BACKENDS = (
    'social_core.backends.google.GoogleOAuth2',
    'social_core.backends.apple.AppleIdAuth',
    'django.contrib.auth.backends.ModelBackend',
)

SOCIAL_AUTH_GOOGLE_OAUTH2_KEY = os.environ.get('GOOGLE_CLIENT_ID', '')
SOCIAL_AUTH_GOOGLE_OAUTH2_SECRET = os.environ.get('GOOGLE_CLIENT_SECRET', '')

GOOGLE_PLACES_API_KEY = os.environ.get('GOOGLE_PLACES_API_KEY', '')

SOCIAL_AUTH_LOGIN_REDIRECT_URL = '/feed'

CSRF_TRUSTED_ORIGINS = os.environ.get(
    'CSRF_TRUSTED_ORIGINS',
    'https://buddyup.app,https://buddy-up-tan.vercel.app,https://*.up.railway.app,https://*.vercel.app,https://*.containers.snapdeploy.app',
).split(',')
SOCIAL_AUTH_LOGIN_ERROR_URL = '/login'
SOCIAL_AUTH_GOOGLE_OAUTH2_SCOPE = ['email', 'profile']
SOCIAL_AUTH_USER_FIELDS = ['email', 'username']
SOCIAL_AUTH_PIPELINE = (
    'social_core.pipeline.social_auth.social_details',
    'social_core.pipeline.social_auth.social_uid',
    'social_core.pipeline.social_auth.auth_allowed',
    'social_core.pipeline.social_auth.social_user',
    'social_core.pipeline.user.get_username',
    'social_core.pipeline.user.create_user',
    'social_core.pipeline.social_auth.associate_user',
    'social_core.pipeline.social_auth.load_extra_data',
    'social_core.pipeline.user.user_details',
)

# Agora RTC
AGORA_APP_ID = os.environ.get('AGORA_APP_ID', '')
AGORA_APP_CERTIFICATE = os.environ.get('AGORA_APP_CERTIFICATE', '')

# LiveKit
LIVEKIT_URL = os.environ.get('LIVEKIT_URL', '')
LIVEKIT_INTERNAL_URL = os.environ.get('LIVEKIT_INTERNAL_URL', LIVEKIT_URL)
LIVEKIT_API_KEY = os.environ.get('LIVEKIT_API_KEY', '')
LIVEKIT_API_SECRET = os.environ.get('LIVEKIT_API_SECRET', '')

# Self-hosted realtime policy. Clients receive the selected transport in each
# credential envelope; no provider secret is ever sent to them.
REALTIME_TRANSPORT = os.environ.get('REALTIME_TRANSPORT', 'livekit').lower()
REALTIME_TOKEN_TTL = int(os.environ.get('REALTIME_TOKEN_TTL', '900'))
REALTIME_WEBHOOK_ENABLED = os.environ.get('REALTIME_WEBHOOK_ENABLED', 'true').lower() == 'true'
REALTIME_HEALTH_TOKEN = os.environ.get('REALTIME_HEALTH_TOKEN', '')

# Self-hosted, S3-compatible replay storage (MinIO in the production compose stack).
LIVE_RECORDING_S3_ENDPOINT = os.environ.get('LIVE_RECORDING_S3_ENDPOINT', '')
LIVE_RECORDING_S3_BUCKET = os.environ.get('LIVE_RECORDING_S3_BUCKET', 'buddyup-replays')
LIVE_RECORDING_S3_ACCESS_KEY = os.environ.get('LIVE_RECORDING_S3_ACCESS_KEY', '')
LIVE_RECORDING_S3_SECRET_KEY = os.environ.get('LIVE_RECORDING_S3_SECRET_KEY', '')
LIVE_REPLAY_BASE_URL = os.environ.get('LIVE_REPLAY_BASE_URL', '')

# Durable admin-archive home for a live recording master file. Defaults to
# the same S3-compatible bucket the LiveKit egress writes to, but may point
# at a dedicated, long-retention bucket. Staff mint fresh presigned URLs
# from it on demand, so a recording never goes unreachable to moderators.
LIVE_ARCHIVE_BUCKET = os.environ.get('LIVE_ARCHIVE_BUCKET', LIVE_RECORDING_S3_BUCKET)
LIVE_ARCHIVE_TTL = int(os.environ.get('LIVE_ARCHIVE_TTL', '86400'))  # seconds a fresh staff link lives
# Moderation-first: every live is recorded server-side for staff review. This
# toggle exists for operators who want to disable server-side recording
# entirely (e.g. ephemeral dev stacks); public replay is still gated by
# `recording_consent`.
LIVE_MODERATION_RECORDING = os.environ.get('LIVE_MODERATION_RECORDING', 'true').lower() == 'true'
# Lifetime of the public replay presigned URL (Mux HLS supersedes it once ready).
LIVE_REPLAY_TTL = int(os.environ.get('LIVE_REPLAY_TTL', str(7 * 24 * 3600)))

# Mux (replay recording)
MUX_TOKEN_ID = os.environ.get('MUX_TOKEN_ID', '')
MUX_TOKEN_SECRET = os.environ.get('MUX_TOKEN_SECRET', '')

# Flutterwave (cards / PayPal / M-Pesa fallback / bank transfer)
# Set real/test keys via environment. Defaults are empty to avoid committing secrets.
FLUTTERWAVE_SECRET_KEY = os.environ.get('FLUTTERWAVE_SECRET_KEY', '')
FLUTTERWAVE_PUBLIC_KEY = os.environ.get('FLUTTERWAVE_PUBLIC_KEY', '')
FLUTTERWAVE_WEBHOOK_HASH = os.environ.get('FLUTTERWAVE_WEBHOOK_HASH', '')
FLUTTERWAVE_ENCRYPTION_KEY = os.environ.get('FLUTTERWAVE_ENCRYPTION_KEY', '')

# Paystack (cards / PayPal where enabled on account)
PAYSTACK_SECRET_KEY = os.environ.get('PAYSTACK_SECRET_KEY', '')
PAYSTACK_PUBLIC_KEY = os.environ.get('PAYSTACK_PUBLIC_KEY', '')
PAYSTACK_WEBHOOK_SECRET = os.environ.get('PAYSTACK_WEBHOOK_SECRET', '')
PAYSTACK_BASE_URL = os.environ.get('PAYSTACK_BASE_URL', 'https://api.paystack.co')

# Stripe (extra provider: cards / PayPal / wallets depending on account setup)
STRIPE_SECRET_KEY = os.environ.get('STRIPE_SECRET_KEY', '')
STRIPE_PUBLIC_KEY = os.environ.get('STRIPE_PUBLIC_KEY', '')
STRIPE_WEBHOOK_SECRET = os.environ.get('STRIPE_WEBHOOK_SECRET', '')

# IntaSend (payments + payouts: checkout, M-Pesa, cards, bank transfer)
# Sandbox by default; set INTASEND_TEST_MODE=false to use the live API.
INTASEND_TEST_MODE = os.environ.get('INTASEND_TEST_MODE', 'true').lower() == 'true'
INTASEND_PUBLISHABLE_KEY = os.environ.get('INTASEND_PUBLISHABLE_KEY', '')
INTASEND_SECRET_KEY = os.environ.get('INTASEND_SECRET_KEY', '')
INTASEND_WEBHOOK_SECRET = os.environ.get('INTASEND_WEBHOOK_SECRET', '')
INTASEND_API_URL = os.environ.get('INTASEND_API_URL', '')
INTASEND_CALLBACK_URL = os.environ.get('INTASEND_CALLBACK_URL', '')

# Creator cash payouts. The flow is implemented and safe (reserve → Flutterwave
# bank transfer → verified settlement via process_withdrawal, double-entry, or
# refund on failure), but it is OFF by default until the payout reconciliation
# the team flagged is finalized; flip PAYOUTS_ENABLED=true to go live.
PAYOUTS_ENABLED = os.environ.get('PAYOUTS_ENABLED', 'false').lower() == 'true'

# Payment behavior
PAYMENT_TEST_MODE = os.environ.get('PAYMENT_TEST_MODE', 'true').lower() == 'true'
PAYMENT_DEFAULT_PROVIDER = os.environ.get('PAYMENT_DEFAULT_PROVIDER', 'flutterwave')
PAYMENT_ENABLED_PROVIDERS = [
    p.strip() for p in os.environ.get(
        # intasend is listed so the provider picker can offer it; the wallet
        # view refuses it with a clear message when the keys are absent, since
        # `pick_provider` silently rewrites unknown providers to flutterwave.
        'PAYMENT_ENABLED_PROVIDERS', 'flutterwave,paystack,stripe,intasend'
    ).split(',') if p.strip()
]

# Direct M-Pesa via Daraja (Lipa Na M-Pesa / STK Push). Disabled unless
# explicitly enabled AND fully credentialed — otherwise the M-Pesa
# branches fall back to Flutterwave, so a half-configured deployment
# keeps working exactly as before.
MPESA_PROVIDER_ENABLED = os.environ.get('MPESA_PROVIDER_ENABLED', 'false').lower() == 'true'
MPESA_ENVIRONMENT = os.environ.get('MPESA_ENVIRONMENT', 'sandbox')
MPESA_CONSUMER_KEY = os.environ.get('MPESA_CONSUMER_KEY', '')
MPESA_CONSUMER_SECRET = os.environ.get('MPESA_CONSUMER_SECRET', '')
MPESA_BUSINESS_SHORTCODE = os.environ.get('MPESA_BUSINESS_SHORTCODE', '')
MPESA_PASSKEY = os.environ.get('MPESA_PASSKEY', '')
# Publicly reachable HTTPS URL Safaricom POSTs STK outcomes to.
MPESA_CALLBACK_URL = os.environ.get('MPESA_CALLBACK_URL', '')
MPESA_SANDBOX_BASE_URL = os.environ.get('MPESA_SANDBOX_BASE_URL', 'https://sandbox.safaricom.co.ke')
MPESA_PRODUCTION_BASE_URL = os.environ.get('MPESA_PRODUCTION_BASE_URL', 'https://api.safaricom.co.ke')
KES_PER_USD = float(os.environ.get('KES_PER_USD', '129.5'))

# AI microservice
AI_SERVICE_URL = os.environ.get('AI_SERVICE_URL', 'http://ai-service:8003')
# Enforced by the FastAPI dependency when set; Django callers attach it via
# apps.ai.client.ai_service_headers().
AI_API_KEY = os.environ.get('AI_API_KEY', '')

# Apple Sign-In (fail-closed: without APPLE_CLIENT_ID the /auth/apple/
# endpoint refuses any token — audience/issuer must always be verified).
APPLE_CLIENT_ID = os.environ.get('APPLE_CLIENT_ID', '')
APPLE_TEAM_ID = os.environ.get('APPLE_TEAM_ID', '')
APPLE_KEY_ID = os.environ.get('APPLE_KEY_ID', '')
APPLE_PRIVATE_KEY = os.environ.get('APPLE_PRIVATE_KEY', '')
SOCIAL_AUTH_APPLE_CLIENT_ID = APPLE_CLIENT_ID  # legacy alias used by views

# Minimum age
BUDDYUP_MINIMUM_AGE = 16

# ---------------------------------------------------------------------------
# Cloudinary (primary media storage) + Django media fallback
# ---------------------------------------------------------------------------
CLOUDINARY_CLOUD_NAME = os.environ.get('CLOUDINARY_CLOUD_NAME', '')
CLOUDINARY_API_KEY = os.environ.get('CLOUDINARY_API_KEY', '')
CLOUDINARY_API_SECRET = os.environ.get('CLOUDINARY_API_SECRET', '')
CLOUDINARY_URL = os.environ.get('CLOUDINARY_URL', '')  # cloudinary://<key>:<secret>@<cloud>

if CLOUDINARY_URL and not (CLOUDINARY_CLOUD_NAME and CLOUDINARY_API_KEY):
    # Parse the single-variable credential form into the discrete vars so
    # operators only need CLOUDINARY_URL set (dev compose and Railway both
    # pass exactly this one variable).
    from urllib.parse import urlparse
    _parsed = urlparse(CLOUDINARY_URL)
    if _parsed.scheme == 'cloudinary':
        CLOUDINARY_API_KEY = CLOUDINARY_API_KEY or (_parsed.username or '')
        CLOUDINARY_API_SECRET = CLOUDINARY_API_SECRET or (_parsed.password or '')
        CLOUDINARY_CLOUD_NAME = CLOUDINARY_CLOUD_NAME or (_parsed.hostname or '')

if CLOUDINARY_CLOUD_NAME and CLOUDINARY_API_KEY:
    import cloudinary
    cloudinary.config(
        cloud_name=CLOUDINARY_CLOUD_NAME,
        api_key=CLOUDINARY_API_KEY,
        api_secret=CLOUDINARY_API_SECRET,
        secure=True,
    )
    CLOUDINARY_STORAGE = {
        'CLOUD_NAME': CLOUDINARY_CLOUD_NAME,
        'API_KEY': CLOUDINARY_API_KEY,
        'API_SECRET': CLOUDINARY_API_SECRET,
        'SECURE': True,
        'MEDIA_TAG': 'buddyup-media',
        'INVALID_VIDEO_ERROR_MESSAGE': 'Please upload a valid video file.',
        'EXCLUDE_DELETE_ORPHANED_MEDIA_PATHS': [],
    }
    STORAGES['default'] = {'BACKEND': 'cloudinary_storage.storage.MediaCloudinaryStorage'}
else:
    # Fall back to local Django media when no Cloudinary credentials are configured
    # A dummy CLOUDINARY_STORAGE is still required: the cloudinary_storage app
    # lazily reads these credentials on first storage access and would crash
    # with a KeyError when the backend is unused-but-installed.
    CLOUDINARY_STORAGE = {
        'CLOUD_NAME': CLOUDINARY_CLOUD_NAME,
        'API_KEY': CLOUDINARY_API_KEY,
        'API_SECRET': CLOUDINARY_API_SECRET,
        'SECURE': True,
    }
    STORAGES['default'] = {'BACKEND': 'django.core.files.storage.FileSystemStorage'}
    # Local media must be addressed absolutely in deployed environments:
    # a relative '/media/…' URL resolves against whichever frontend origin
    # rendered it (e.g. Vercel), which serves no media. PUBLIC_API_URL lets
    # ops point clients at the API domain; nginx serves /media/ there.
    _public_api_url = os.environ.get('PUBLIC_API_URL', '').rstrip('/')
    if _public_api_url:
        MEDIA_URL = f'{_public_api_url}/media/'

# ---------------------------------------------------------------------------
# FCM / Firebase push notifications
# ---------------------------------------------------------------------------
FCM_SERVER_KEY = os.environ.get('FCM_SERVER_KEY', '')
FCM_PROJECT_ID = os.environ.get('FCM_PROJECT_ID', '')
FCM_SERVICE_ACCOUNT_FILE = os.environ.get('FCM_SERVICE_ACCOUNT_FILE', '')
# Full service-account JSON as a string (e.g. in a container env var).
# Takes precedence over the file path in the FCM HTTP v1 sender.
FIREBASE_SERVICE_ACCOUNT_JSON = os.environ.get('FIREBASE_SERVICE_ACCOUNT_JSON', '')

# ---------------------------------------------------------------------------
# Web Push (VAPID)
# ---------------------------------------------------------------------------
VAPID_PUBLIC_KEY = os.environ.get('VAPID_PUBLIC_KEY', '')
VAPID_PRIVATE_KEY = os.environ.get('VAPID_PRIVATE_KEY', '')
VAPID_CLAIM_EMAIL = os.environ.get('VAPID_CLAIM_EMAIL', 'admin@buddyup.app')
