"""Who may publish what in the marketplace, decided in one place.

Every create endpoint used to carry its own rule, so the same question got a
different answer depending on which view you asked. This module is the single
answer, and the views only translate it into a response.

The rules (product decisions, not accidents):

* **Meal plan** -- a verified health practitioner, or a *verified* gym that has
  at least one verified practitioner on its roster. Nutrition is the one
  marketplace category where a wrong listing can hurt somebody, so a gym with
  no practitioner is told to invite one instead of being allowed to publish.
* **Programme** -- a verified trainer, coach, practitioner or therapist, or the
  owner/co-owner of a verified gym.
* **Event** -- an approved event-organiser application. Being a shop or gym
  owner is not the same thing as being an organiser, so it is a separate
  application (see ``EventOrganiserApplication``).
* **Product** -- an owner/manager of a verified shop. Shop resolution stays in
  the views (``_resolve_creator_shop``) because it also checks payout setup;
  this module only judges the shop that was resolved.

``Profile.is_verified_role()`` is the definition of "verified person": a role
alone was client-declared at registration and proves nothing.
"""

from dataclasses import dataclass

from apps.gyms.models import GymMembership

from .models import EventOrganiserApplication


# Roles whose verification certifies professional training authority.
PROGRAMME_ROLES = ('trainer', 'coach', 'practitioner', 'therapist')

# Gym membership roles that mean "runs this gym".
GYM_OPERATOR_ROLES = ('owner', 'co_owner')


@dataclass(frozen=True)
class CreatorGate:
    """The verdict for one create action.

    ``code`` is stable machine vocabulary -- the app branches on it to show
    the right call to action, so it must never be reworded casually.
    """

    allowed: bool
    code: str = ''
    message: str = ''
    cta: dict | None = None

    @classmethod
    def allow(cls):
        return cls(True)

    @classmethod
    def deny(cls, code, message, cta=None):
        return cls(False, code, message, cta)


def is_verified_practitioner(profile):
    """A practitioner whose standing has actually been verified."""
    return profile.role == 'practitioner' and profile.is_verified_role()


def is_verified_professional(profile, roles=PROGRAMME_ROLES):
    return profile.role in roles and profile.is_verified_role()


def owned_gyms(profile):
    """Gyms the profile runs (owner or co-owner)."""
    from apps.gyms.models import Gym

    gym_ids = GymMembership.objects.filter(
        member=profile, role__in=GYM_OPERATOR_ROLES,
    ).values_list('gym_id', flat=True)
    return Gym.objects.filter(id__in=gym_ids)


def gym_has_verified_practitioner(gym):
    """True when a verified practitioner is actually serving this gym.

    Active membership matters: an expired practitioner is not on the roster,
    and counting them would let a gym keep publishing nutrition with nobody
    qualified behind it.
    """
    return GymMembership.objects.filter(
        gym=gym,
        subscription_active=True,
        member__role='practitioner',
        member__verification_status='practitioner',
    ).exists()


def _gym_verdict(profile, *, purpose):
    """Shared gym-owner branch for meal plans and programmes.

    Returns ``(CreatorGate | None)``: a gate when the caller runs a gym, or
    None when they do not (the caller then falls back to its person rule).
    """
    gyms = list(owned_gyms(profile).order_by('created_at'))
    if not gyms:
        return None

    verified = [gym for gym in gyms if gym.is_verified]
    if not verified:
        return CreatorGate.deny(
            'gym_not_verified',
            f'Verify your gym before publishing {purpose}.',
            {'label': 'Verify your gym', 'route': '/my-gyms'},
        )

    if purpose == 'meal plans':
        if any(gym_has_verified_practitioner(gym) for gym in verified):
            return CreatorGate.allow()
        return CreatorGate.deny(
            'gym_needs_practitioner',
            'Your gym needs a verified practitioner on its team before it can '
            'publish meal plans.',
            {'label': 'Invite a practitioner', 'route': '/my-gyms'},
        )

    return CreatorGate.allow()


def meal_plan_gate(profile):
    """Verified practitioner, or a verified gym with a practitioner on staff."""
    if is_verified_practitioner(profile):
        return CreatorGate.allow()

    gym_gate = _gym_verdict(profile, purpose='meal plans')
    if gym_gate is not None:
        return gym_gate

    return CreatorGate.deny(
        'practitioner_verification_required',
        'Meal plans can only be published by a verified health practitioner, '
        'or by a verified gym with one on its team.',
        {'label': 'Get verified', 'route': '/profile'},
    )


def programme_gate(profile):
    """Verified trainer/coach/practitioner/therapist, or a verified gym owner."""
    if is_verified_professional(profile):
        return CreatorGate.allow()

    gym_gate = _gym_verdict(profile, purpose='programmes')
    if gym_gate is not None:
        return gym_gate

    return CreatorGate.deny(
        'professional_verification_required',
        'Programmes can only be published by a verified trainer, coach, '
        'practitioner or therapist, or by a verified gym.',
        {'label': 'Get verified', 'route': '/profile'},
    )


def event_gate(profile):
    """Events require an approved organiser application."""
    if EventOrganiserApplication.objects.filter(profile=profile, status='approved').exists():
        return CreatorGate.allow()
    return CreatorGate.deny(
        'organiser_application_required',
        'Apply to become an event organiser before creating events.',
        {'label': 'Apply to organise events', 'route': '/marketplace/events'},
    )


def product_gate(shop):
    """Products require a shop that has been verified.

    ``shop`` is whatever ``_resolve_creator_shop`` returned -- None means the
    caller has no shop at all, and the view's own resolution error already
    says why.
    """
    if shop is None:
        return CreatorGate.deny(
            'shop_required',
            'Register a shop before publishing products.',
            {'label': 'Register a shop', 'route': '/marketplace/creator-studio'},
        )
    return CreatorGate.allow()
