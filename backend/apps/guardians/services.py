import hashlib

from apps.guardians.models import GuardianLink


def _as_user(value):
    """Normalise a User or Profile argument to the underlying User."""
    if value is None:
        return None
    if hasattr(value, 'is_adult'):
        return value
    return getattr(value, 'user', None)


ACTIVATION_STATES = ('active', 'awaiting_email', 'awaiting_guardian')


def activation_state_for(user):
    """Where a user stands in activation.

    Derived from real state rather than stored, so it cannot drift:

    * ``awaiting_email`` -- the email is not verified yet;
    * ``awaiting_guardian`` -- a 16-17 year old whose email is verified but
      who has no ACTIVE guardian link;
    * ``active`` -- email verified and, for a minor, a guardian confirmed.
      Adults need only the email.
    """
    resolved = _as_user(user)
    if resolved is None:
        return 'awaiting_email'
    if not getattr(resolved, 'email_verified', False):
        return 'awaiting_email'
    if not resolved.is_adult and active_link_for_teen(resolved) is None:
        return 'awaiting_guardian'
    return 'active'


def hash_token(raw_token: str) -> str:
    return hashlib.sha256(raw_token.encode()).hexdigest()


def is_minor(user) -> bool:
    resolved = _as_user(user)
    return resolved is not None and not resolved.is_adult


def active_link_for_teen(user):
    """The ACTIVE GuardianLink where the user is the teen, or None."""
    resolved = _as_user(user)
    if resolved is None:
        return None
    return (
        GuardianLink.objects
        .filter(teen=resolved, status='active')
        .select_related('guardian', 'teen')
        .first()
    )


def requires_guardian_gate(user) -> bool:
    """True when a 16-17 account must be stopped at login until confirmed.

    ``is_adult=False`` alone is not proof of being a minor: it is the field's
    default for accounts whose age was never established. Locking those out
    would take down legacy users, so the gate only applies when the account
    actually carries guardian evidence (or recorded a parental-coowner
    requirement at registration). New 16-17 registrations always do.
    """
    resolved = _as_user(user)
    if resolved is None or resolved.is_adult:
        return False
    if activation_state_for(resolved) != 'awaiting_guardian':
        return False
    consent = getattr(resolved, 'consent_log', None) or {}
    return bool(
        getattr(resolved, 'guardian_email', '')
        or consent.get('requires_parental_coowner')
        or GuardianLink.objects.filter(teen=resolved).exists()
    )


def guardian_blocks_spends(user) -> bool:
    if not is_minor(user):
        return False
    link = active_link_for_teen(user)
    return link is not None and link.permissions.get('allow_spends') is False


def guardian_blocks_new_dms(user) -> bool:
    if not is_minor(user):
        return False
    link = active_link_for_teen(user)
    return link is not None and link.permissions.get('allow_direct_messages') is False


def guardian_display_name(user) -> str:
    resolved = _as_user(user)
    if resolved is None:
        return 'Your guardian'
    try:
        display_name = resolved.profile.display_name
    except Exception:  # noqa: BLE001 — profile may not exist yet
        display_name = ''
    return display_name or (resolved.email or 'Your guardian').split('@')[0]
