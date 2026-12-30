import logging

from celery import shared_task
from django.conf import settings
from django.core.mail import send_mail

logger = logging.getLogger(__name__)


@shared_task
def send_guardian_invite_existing_email(link_id, guardian_name, invite_email):
    """Invite an existing teen account holder to accept a guardian link."""
    subject = 'BuddyUp Fit family connection request'
    message = (
        f'Hi!\n\n'
        f'{guardian_name} wants to connect as your parental co-owner on BuddyUp Fit.\n\n'
        f'Open BuddyUp Fit, go to Settings > Family, and accept the connection.\n\n'
        f'— The BuddyUp Fit team'
    )
    try:
        send_mail(
            subject=subject,
            message=message,
            from_email=settings.DEFAULT_FROM_EMAIL,
            recipient_list=[invite_email],
            fail_silently=False,
        )
        logger.info('guardian invite (existing teen) email sent link=%s', link_id)
    except Exception:  # noqa: BLE001 — mail failure must never break the invite
        logger.exception('guardian invite (existing teen) email failed link=%s', link_id)


@shared_task
def send_guardian_registration_notice(user_id):
    """Tell a minor's guardian that their teen registered and needs linking.

    Registration records ``guardian_email`` but cannot create a GuardianLink
    (the foreign key needs the guardian's own account, and only an adult may
    invite). Without this mail the guardian never learns they are expected to
    act, and the teen waits at the linking screen with nothing to do.
    """
    from django.contrib.auth import get_user_model
    from django.core.exceptions import ValidationError

    User = get_user_model()
    try:
        user = User.objects.get(id=user_id)
    except User.DoesNotExist:
        logger.warning('guardian registration notice: user %s missing', user_id)
        return
    except (ValidationError, ValueError, TypeError):
        # A queued payload can carry a bad id; log, never raise.
        logger.warning('guardian registration notice: bad user id %r', user_id)
        return
    guardian_email = (user.guardian_email or '').strip()
    if not guardian_email:
        return
    frontend = getattr(settings, 'PUBLIC_FRONTEND_URL', 'https://buddyup.app').rstrip('/')
    teen_email = user.email
    subject = 'Your teen needs you on BuddyUp Fit'
    message = (
        f'Hi,\n\n'
        f'{teen_email} created a BuddyUp Fit account and listed you as their '
        f'parent or guardian. Accounts for 16-17 year olds need a guardian to '
        f'confirm them.\n\n'
        f'To link your accounts:\n'
        f'1. Sign in at {frontend} (or create your account with this email address).\n'
        f'2. Open Settings > Family.\n'
        f'3. Invite {teen_email} under "Link a kid\'s account".\n\n'
        f'Once they accept, their account is confirmed.\n\n'
        f'— The BuddyUp Fit team'
    )
    try:
        send_mail(
            subject=subject,
            message=message,
            from_email=settings.DEFAULT_FROM_EMAIL,
            recipient_list=[guardian_email],
            fail_silently=False,
        )
        logger.info('guardian registration notice sent user=%s', user_id)
    except Exception:  # noqa: BLE001 — mail failure must never break signup
        logger.exception('guardian registration notice failed user=%s', user_id)


@shared_task
def send_guardian_invite_new_email(link_id, guardian_name, invite_email, accept_url):
    """Welcome a newly provisioned teen account with its password-setup link."""
    subject = 'Your BuddyUp Fit teen account is ready'
    message = (
        f'Hi!\n\n'
        f'{guardian_name} created a BuddyUp Fit teen account for you. '
        f'Set your password: {accept_url}\n\n'
        f'The link can be used once.\n\n'
        f'— The BuddyUp Fit team'
    )
    try:
        send_mail(
            subject=subject,
            message=message,
            from_email=settings.DEFAULT_FROM_EMAIL,
            recipient_list=[invite_email],
            fail_silently=False,
        )
        logger.info('guardian invite (new teen) email sent link=%s', link_id)
    except Exception:  # noqa: BLE001 — mail failure must never break the invite
        logger.exception('guardian invite (new teen) email failed link=%s', link_id)
