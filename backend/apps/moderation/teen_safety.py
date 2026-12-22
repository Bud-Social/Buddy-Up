"""Teen content policy, shared by every surface.

A teen is a signed-in non-adult account. Restricted content is excluded at the
ORM layer, so it never reaches the client and a UI bug cannot reveal it.
Adults are unaffected.

No label means "no reviewed restriction": the existing content-rating gate
still runs alongside this one and keeps its own defaults.
"""

from .models import ContentSafetyLabel


def is_teen(user) -> bool:
    """True for a signed-in account that is not an adult."""
    return bool(
        user is not None
        and getattr(user, 'is_authenticated', False)
        and not getattr(user, 'is_adult', False)
    )


def restricted_ids(content_type: str):
    """UUIDs reviewed as restricted for teens for one content type."""
    return ContentSafetyLabel.objects.filter(
        content_type=content_type, verdict='restricted',
    ).values_list('object_id', flat=True)


def gate_for_teen(request, queryset, content_type: str):
    """Drop teen-restricted rows for a teen viewer; adults see everything."""
    if not is_teen(getattr(request, 'user', None)):
        return queryset
    return queryset.exclude(pk__in=restricted_ids(content_type))
