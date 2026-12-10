"""Calendar (wall-clock) countdown signals, target_date, template categories."""
from datetime import timedelta

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.countdowns.models import CountdownEvent, CountdownTemplate, UserCountdown
from apps.countdowns.services import KNOWN_SIGNALS, advance_calendar_countdowns
from apps.countdowns.tasks import advance_all_calendar_countdowns
from apps.countdowns.views import CountdownSeedTemplatesView
from apps.profiles.models import Profile


def _run_seed_migration():
    """Invoke the template data migration's seed function in this transaction.

    Order-independent on reused test DBs (TransactionTestCase suites
    truncate seeded reference rows between runs).
    """
    import importlib

    from django.apps import apps as django_apps

    module = importlib.import_module(
        'apps.countdowns.migrations.0018_seed_template_categories'
    )
    module.seed_templates(django_apps, None)
    return module


def _make_user(email, username, **profile_kwargs):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username, **profile_kwargs)
    return user, profile


class CalendarAdvanceTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_user('cal@example.com', 'caluser')
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def _countdown(self, signal='calendar_day', unit='days', days_ago=0, **kwargs):
        countdown = UserCountdown.objects.create(
            user=self.profile, custom_reason=f'Cal {signal} {kwargs.pop("custom_reason", "")}',
            countdown_type='automatic', auto_advance_signal=signal, unit=unit, **kwargs,
        )
        if days_ago:
            UserCountdown.objects.filter(pk=countdown.pk).update(
                created_at=timezone.now() - timedelta(days=days_ago),
            )
            countdown.refresh_from_db()
        return countdown

    def test_known_signals_include_calendar(self):
        self.assertIn('calendar_day', KNOWN_SIGNALS)
        self.assertIn('calendar_hour', KNOWN_SIGNALS)

    def test_signals_endpoint_lists_calendar_signals(self):
        resp = self.client.get('/api/v1/countdowns/signals/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        by_key = {entry['key']: entry for entry in resp.data['data']}
        self.assertEqual(by_key['calendar_day'],
                         {'key': 'calendar_day', 'label': 'Time passing — each day', 'unit': 'days'})
        self.assertEqual(by_key['calendar_hour'],
                         {'key': 'calendar_hour', 'label': 'Time passing — each hour', 'unit': 'hours'})

    def test_calendar_day_catch_up_multiple_days_and_idempotent(self):
        countdown = self._countdown(days_ago=5)
        advanced = advance_calendar_countdowns(self.profile)
        self.assertEqual(advanced, [str(countdown.id)])
        countdown.refresh_from_db()
        self.assertEqual(countdown.current_count, 5)

        # Second call at (about) the same instant: no double-counting.
        self.assertEqual(advance_calendar_countdowns(self.profile), [])
        countdown.refresh_from_db()
        self.assertEqual(countdown.current_count, 5)
        advances = CountdownEvent.objects.filter(countdown=countdown, event_type='auto_advance')
        self.assertEqual(advances.count(), 1)
        self.assertEqual(advances.first().count_after, 5)

    def test_calendar_hour_floor_hours(self):
        countdown = self._countdown(signal='calendar_hour', unit='hours')
        UserCountdown.objects.filter(pk=countdown.pk).update(
            created_at=timezone.now() - timedelta(hours=7, minutes=45),
        )
        advance_calendar_countdowns(self.profile)
        countdown.refresh_from_db()
        self.assertEqual(countdown.current_count, 7)

    def test_list_get_advances_calendar_countdowns(self):
        countdown = self._countdown(custom_reason='List catchup', days_ago=3)
        resp = self.client.get('/api/v1/countdowns/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        countdown.refresh_from_db()
        self.assertEqual(countdown.current_count, 3)

    def test_bulk_task_advances_all_profiles(self):
        countdown = self._countdown(custom_reason='Bulk', days_ago=2)
        moved = advance_all_calendar_countdowns()
        self.assertEqual(moved, 1)
        countdown.refresh_from_db()
        self.assertEqual(countdown.current_count, 2)

    def test_past_target_date_completes_once(self):
        countdown = self._countdown(
            custom_reason='Date target', days_ago=10,
            target_date=timezone.now() - timedelta(days=1), target_count=10,
        )
        advance_calendar_countdowns(self.profile)
        countdown.refresh_from_db()
        self.assertIsNotNone(countdown.completed_at)
        self.assertEqual(CountdownEvent.objects.filter(countdown=countdown, event_type='complete').count(), 1)

        first_completed_at = countdown.completed_at
        advance_calendar_countdowns(self.profile)
        countdown.refresh_from_db()
        self.assertEqual(countdown.completed_at, first_completed_at)
        self.assertEqual(CountdownEvent.objects.filter(countdown=countdown, event_type='complete').count(), 1)

    def test_profile_timezone_day_boundary(self):
        # In Pacific/Kiritimati (UTC+14) a run started "yesterday UTC" may
        # already be two local dates back; the service must use local dates.
        user, profile = _make_user('tz@example.com', 'tzuser', timezone='Pacific/Kiritimati')
        countdown = UserCountdown.objects.create(
            user=profile, custom_reason='TZ days', countdown_type='automatic',
            auto_advance_signal='calendar_day', unit='days',
        )
        now = timezone.now()
        from zoneinfo import ZoneInfo

        local_today = now.astimezone(ZoneInfo('Pacific/Kiritimati')).date()
        # Backdate the run start to 3 local days ago (same time of day UTC).
        UserCountdown.objects.filter(pk=countdown.pk).update(created_at=now - timedelta(days=3))
        expected = (local_today - (now - timedelta(days=3)).astimezone(
            ZoneInfo('Pacific/Kiritimati')).date()).days
        advance_calendar_countdowns(profile, now=now)
        countdown.refresh_from_db()
        self.assertEqual(countdown.current_count, expected)


class TargetDateSerializerTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_user('target@example.com', 'targetuser')
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def test_create_with_target_date_derives_count_and_mode_date(self):
        target = timezone.now() + timedelta(days=30)
        resp = self.client.post('/api/v1/countdowns/', {
            'custom_reason': 'Thirty days', 'unit': 'days',
            'countdown_type': 'manual', 'target_date': target.isoformat(),
            'target_count': 999,
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        self.assertEqual(resp.data['data']['target_mode'], 'date')
        # Date wins over the explicit (wrong) target_count.
        self.assertEqual(resp.data['data']['target_count'], 30)

    def test_create_with_explicit_start_date_derives_from_midnight(self):
        today = timezone.now().date()
        target_date = today + timedelta(days=10)
        resp = self.client.post('/api/v1/countdowns/', {
            'custom_reason': 'Ten days', 'unit': 'days', 'countdown_type': 'manual',
            'start_date': today.isoformat(),
            'target_date': f'{target_date.isoformat()}T00:00:00Z',
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        self.assertEqual(resp.data['data']['target_count'], 10)
        self.assertEqual(resp.data['data']['target_mode'], 'date')

    def test_past_target_date_rejected(self):
        resp = self.client.post('/api/v1/countdowns/', {
            'custom_reason': 'Past target', 'unit': 'days', 'countdown_type': 'manual',
            'target_date': (timezone.now() - timedelta(days=1)).isoformat(),
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST, resp.data)
        self.assertIn('target_date', resp.data['errors'])

    def test_target_mode_count_and_none(self):
        counted = self.client.post('/api/v1/countdowns/', {
            'custom_reason': 'Counted', 'unit': 'days', 'countdown_type': 'manual',
            'target_count': 14,
        }, format='json')
        self.assertEqual(counted.data['data']['target_mode'], 'count')

        open_ended = self.client.post('/api/v1/countdowns/', {
            'custom_reason': 'Open ended', 'unit': 'days', 'countdown_type': 'manual',
        }, format='json')
        self.assertEqual(open_ended.data['data']['target_mode'], 'none')

    def test_patch_target_date_derives_from_run_start(self):
        created = self.client.post('/api/v1/countdowns/', {
            'custom_reason': 'Patch me', 'unit': 'days', 'countdown_type': 'manual',
        }, format='json')
        countdown_id = created.data['data']['id']
        target = timezone.now() + timedelta(days=7)
        resp = self.client.patch(f'/api/v1/countdowns/{countdown_id}/', {
            'target_date': target.isoformat(),
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(resp.data['data']['target_count'], 7)
        self.assertEqual(resp.data['data']['target_mode'], 'date')


class TemplateSeedCategoryTests(TestCase):
    def test_default_templates_have_required_categories_and_targets(self):
        by_code = {t['code']: t for t in CountdownSeedTemplatesView.DEFAULT_TEMPLATES}
        expected = {
            'sobriety': ('health', 90),
            'dry_january': ('health', 31),
            'sober_october': ('health', 31),
            '75_hard': ('challenge', 75),
            'no_sugar': ('health', 30),
            'caffeine_free': ('health', 30),
            'alcohol_free': ('health', 30),
            'smoke_free': ('health', 30),
            'nofap': ('habits', 30),
            'weight_journey': ('health', 0),
            'marathon_build': ('challenge', 84),
            'custom': ('habits', 0),
            # pre-existing templates are kept
            'no_artificial_sugars': ('health', 0),
            'gym_attendance': ('habits', 0),
        }
        for code, (category, target) in expected.items():
            self.assertIn(code, by_code)
            self.assertEqual(by_code[code]['category'], category, code)
            self.assertEqual(by_code[code]['default_target'], target, code)

    def test_migration_seeded_templates(self):
        # Run the data migration's seed function (it also ran on test DB
        # creation; re-running must be idempotent and order-independent,
        # since TransactionTestCase suites truncate reused test DBs).
        _run_seed_migration()
        _run_seed_migration()  # idempotent
        for code, category, target in [
            ('sobriety', 'health', 90), ('75_hard', 'challenge', 75),
            ('marathon_build', 'challenge', 84), ('dry_january', 'health', 31),
        ]:
            template = CountdownTemplate.objects.get(code=code)
            self.assertEqual(template.category, category)
            self.assertEqual(template.default_target, target)

    def test_template_serializer_includes_category(self):
        _run_seed_migration()
        template = CountdownTemplate.objects.get(code='sobriety')
        resp = APIClient().get('/api/v1/countdowns/templates/')
        self.assertIn('data', resp.data)
        # Anonymous may be rejected by permission; authenticated check below.
        user, _profile = _make_user('tmpl@example.com', 'tmpluser')
        client = APIClient()
        client.force_authenticate(user)
        resp = client.get('/api/v1/countdowns/templates/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        codes = {entry['code']: entry for entry in resp.data['data']}
        self.assertEqual(codes['sobriety']['category'], 'health')
        self.assertEqual(template.category, 'health')
