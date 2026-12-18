"""Grandfather everyone who already organises events.

Event creation now requires an approved ``EventOrganiserApplication``. People
who created events before that requirement existed must not lose access to
their own dashboard, so each existing event creator gets an approved row. New
organisers go through the real review flow.
"""

from django.db import migrations
from django.utils import timezone


def grandfather(apps, schema_editor):
    MarketplaceEvent = apps.get_model('marketplace', 'MarketplaceEvent')
    EventOrganiserApplication = apps.get_model('marketplace', 'EventOrganiserApplication')

    creator_ids = (
        MarketplaceEvent.objects.values_list('creator_id', flat=True).distinct()
    )
    now = timezone.now()
    for profile_id in creator_ids:
        if EventOrganiserApplication.objects.filter(
            profile_id=profile_id, status='approved',
        ).exists():
            continue
        EventOrganiserApplication.objects.create(
            profile_id=profile_id,
            org_type='individual',
            status='approved',
            agreed_to_policy=True,
            agreed_at=now,
            reviewed_at=now,
            reviewer_notes='Grandfathered: organised events before the application existed.',
        )


def ungrandfather(apps, schema_editor):
    EventOrganiserApplication = apps.get_model('marketplace', 'EventOrganiserApplication')
    EventOrganiserApplication.objects.filter(
        reviewer_notes__startswith='Grandfathered:',
    ).delete()


class Migration(migrations.Migration):

    dependencies = [
        ('marketplace', '0030_eventorganiserapplication'),
    ]

    operations = [
        migrations.RunPython(grandfather, ungrandfather),
    ]
