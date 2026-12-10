# Seed/update the default countdown templates (idempotent).
#
# Mirrors CountdownSeedTemplatesView.DEFAULT_TEMPLATES in apps.countdowns.views;
# keep the two in sync. update_or_create by code means re-running this
# migration (or the seed endpoint) converges instead of duplicating rows.

from django.db import migrations


DEFAULT_TEMPLATES = [
    {
        'code': 'sobriety', 'title': 'Sobriety', 'unit': 'days',
        'description': 'Days since last drink.', 'icon': '🍻', 'color': '#ef4444',
        'default_target': 90, 'category': 'health', 'sort_order': 1,
    },
    {
        'code': 'no_artificial_sugars', 'title': 'No Artificial Sugars', 'unit': 'days',
        'description': 'Days without artificial sweeteners.', 'icon': '🍬', 'color': '#f59e0b',
        'default_target': 0, 'category': 'health', 'sort_order': 2,
    },
    {
        'code': 'no_animal_proteins', 'title': 'No Animal Proteins', 'unit': 'days',
        'description': 'Days without meat, fish, eggs, or dairy.', 'icon': '🌱', 'color': '#22c55e',
        'default_target': 0, 'category': 'health', 'sort_order': 3,
    },
    {
        'code': 'gym_attendance', 'title': 'Gym Attendance', 'unit': 'days',
        'description': 'Consecutive days with a gym visit.', 'icon': '🏋️', 'color': '#3b82f6',
        'default_target': 0, 'category': 'habits', 'sort_order': 4,
    },
    {
        'code': 'walking_days', 'title': 'Walking Days', 'unit': 'days',
        'description': 'Days with a logged walk.', 'icon': '🚶', 'color': '#10b981',
        'default_target': 0, 'category': 'habits', 'sort_order': 5,
    },
    {
        'code': 'no_drugs', 'title': 'No Drugs', 'unit': 'days',
        'description': 'Days drug-free.', 'icon': '💊', 'color': '#dc2626',
        'default_target': 0, 'category': 'health', 'sort_order': 6,
    },
    {
        'code': 'no_nut_month', 'title': 'No Nut Month', 'unit': 'days',
        'description': 'Days without nuts.', 'icon': '🥜', 'color': '#a855f7',
        'default_target': 30, 'category': 'habits', 'sort_order': 7,
    },
    {
        'code': 'dry_january', 'title': 'Dry January', 'unit': 'days',
        'description': '31 days alcohol-free in January.', 'icon': '🍸', 'color': '#0ea5e9',
        'default_target': 31, 'category': 'health', 'sort_order': 8,
    },
    {
        'code': 'sober_october', 'title': 'Sober October', 'unit': 'days',
        'description': '31 days alcohol-free in October.', 'icon': '🎃', 'color': '#f97316',
        'default_target': 31, 'category': 'health', 'sort_order': 9,
    },
    {
        'code': '75_hard', 'title': '75 Hard', 'unit': 'days',
        'description': '75 days of workouts, diet, reading and discipline.', 'icon': '🔥', 'color': '#dc2626',
        'default_target': 75, 'category': 'challenge', 'sort_order': 10,
    },
    {
        'code': 'no_sugar', 'title': 'No Sugar', 'unit': 'days',
        'description': 'Days without added sugar.', 'icon': '🍭', 'color': '#f59e0b',
        'default_target': 30, 'category': 'health', 'sort_order': 11,
    },
    {
        'code': 'caffeine_free', 'title': 'Caffeine Free', 'unit': 'days',
        'description': 'Days without caffeine.', 'icon': '☕', 'color': '#92400e',
        'default_target': 30, 'category': 'health', 'sort_order': 12,
    },
    {
        'code': 'alcohol_free', 'title': 'Alcohol Free', 'unit': 'days',
        'description': 'Days without alcohol.', 'icon': '🍺', 'color': '#ef4444',
        'default_target': 30, 'category': 'health', 'sort_order': 13,
    },
    {
        'code': 'smoke_free', 'title': 'Smoke Free', 'unit': 'days',
        'description': 'Days without smoking.', 'icon': '🚭', 'color': '#64748b',
        'default_target': 30, 'category': 'health', 'sort_order': 14,
    },
    {
        'code': 'nofap', 'title': 'NoFap', 'unit': 'days',
        'description': 'Days of sexual abstinence / self-control.', 'icon': '⚡', 'color': '#8b5cf6',
        'default_target': 30, 'category': 'habits', 'sort_order': 15,
    },
    {
        'code': 'weight_journey', 'title': 'Weight Journey', 'unit': 'days',
        'description': 'Days on your weight journey.', 'icon': '⚖️', 'color': '#06b6d4',
        'default_target': 0, 'category': 'health', 'sort_order': 16,
    },
    {
        'code': 'marathon_build', 'title': 'Marathon Build', 'unit': 'days',
        'description': '12-week marathon training build.', 'icon': '🏃', 'color': '#22c55e',
        'default_target': 84, 'category': 'challenge', 'sort_order': 17,
    },
    {
        'code': 'custom', 'title': 'Custom Reason', 'unit': 'days',
        'description': 'Your own countdown reason.', 'icon': '📅', 'color': '#6b7280',
        'default_target': 0, 'category': 'habits', 'sort_order': 99,
    },
]


def seed_templates(apps, schema_editor):
    CountdownTemplate = apps.get_model('countdowns', 'CountdownTemplate')
    for data in DEFAULT_TEMPLATES:
        defaults = {k: v for k, v in data.items() if k != 'code'}
        CountdownTemplate.objects.update_or_create(code=data['code'], defaults=defaults)


def unseed_templates(apps, schema_editor):
    # Forward-only seed: reversing must not delete templates users may
    # already reference from their countdowns.
    pass


class Migration(migrations.Migration):

    dependencies = [
        ('countdowns', '0017_countdowntemplate_category_usercountdown_target_date'),
    ]

    operations = [
        migrations.RunPython(seed_templates, unseed_templates),
    ]
