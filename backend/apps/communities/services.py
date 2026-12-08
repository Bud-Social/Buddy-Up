"""Shared helpers for attaching a feed ``Post`` to a community.

Both the share-draft publish path (``apps.analytics``) and the direct
routine share (``apps.countdowns``) need the same two operations the
community add-post endpoint performs: look a community up by slug and
link a post to it. Keeping the membership rule in one place stops the
three callers drifting apart (add-post historically did not check
membership; the share paths must, per their contracts).
"""


def resolve_community_for_post(slug, profile):
    """Look up a non-deleted community by slug for a posting member.

    Returns ``(community, None, None)`` when ``profile`` may post to it,
    otherwise ``(None, status_code, message)`` — 404 for a slug that does
    not resolve to a live community, 403 for a live community the profile
    neither belongs to nor created. The creator counts as a member even
    on rows created straight through the ORM, which never populated the
    ``members`` M2M the API creation path fills.
    """
    from .models import Community

    community = Community.objects.filter(slug=slug, is_deleted=False).first()
    if community is None:
        return None, 404, 'Community not found.'
    if community.creator_id == profile.pk or community.members.filter(pk=profile.pk).exists():
        return community, None, None
    return None, 403, 'Join the community before sharing to it.'


def attach_post_to_community(community, post, profile):
    """Link ``post`` to ``community`` (idempotent) and refresh ``post_count``.

    Mirrors ``CommunityPostCreateView`` in ``views.py``: ``get_or_create``
    on the (community, post) pair, then a recount when a new link row was
    actually created.
    """
    from .models import CommunityPost

    _link, created = CommunityPost.objects.get_or_create(
        community=community, post=post,
        defaults={'added_by': profile},
    )
    if created:
        community.post_count = CommunityPost.objects.filter(
            community=community, is_deleted=False,
        ).count()
        community.save(update_fields=['post_count'])
    return _link
