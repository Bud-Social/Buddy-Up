"""Backend slice: missed check-ins, routine scheduling, day journal."""
from datetime import date, timedelta

from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.countdowns.models import (
    DayHighlightMedia, DayLog, Routine, RoutineCheckIn, UserCountdown,
)
from apps.countdowns.services import routine_due_on, routine_matches_date
from apps.profiles.models import Profile

JPEG_BYTES = b'\xff\xd8\xff\xe0fake-bytes'


def _make_user(email, username):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username)
    return user, profile


class MissedCheckinTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_user('missed@example.com', 'misseduser')
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def _backdated(self, *, countdown_type='manual', signal='', events=(), days_ago=10):
        now = timezone.now()
        countdown = UserCountdown.objects.create(
            user=self.profile, custom_reason='Focus', unit='days',
            countdown_type=countdown_type, auto_advance_signal=signal,
        )
        UserCountdown.objects.filter(pk=countdown.pk).update(
            created_at=now - timedelta(days=days_ago, hours=12),
        )
        countdown.refresh_from_db()
        for days_before, event_type in events:
            countdown._write_event(event_type, now=now - timedelta(days=days_before))
        return countdown

    def test_manual_missed_is_elapsed_minus_current_run_checkins(self):
        countdown = self._backdated(events=[(9, 'checkin'), (5, 'checkin'), (1, 'checkin')])
        resp = self.client.get(f'/api/v1/countdowns/{countdown.id}/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(resp.data['data']['elapsed_units'], 10)
        self.assertEqual(resp.data['data']['current_run_checkins'], 3)
        self.assertEqual(resp.data['data']['missed_checkins'], 7)

    def test_automatic_never_missed(self):
        countdown = self._backdated(
            countdown_type='automatic', signal='activity_walk',
            events=[(9, 'auto_advance'), (1, 'auto_advance')],
        )
        resp = self.client.get(f'/api/v1/countdowns/{countdown.id}/')
        self.assertEqual(resp.data['data']['current_run_checkins'], 2)
        self.assertEqual(resp.data['data']['missed_checkins'], 0)

    def test_reset_restarts_current_run_count(self):
        countdown = self._backdated(events=[(9, 'checkin'), (5, 'checkin')])
        countdown.reset()
        countdown.refresh_from_db()
        resp = self.client.get(f'/api/v1/countdowns/{countdown.id}/')
        self.assertEqual(resp.data['data']['current_run_checkins'], 0)
        self.assertEqual(resp.data['data']['missed_checkins'], 0)

        # Pre-reset check-ins no longer count; only post-reset ones do.
        now = timezone.now()
        UserCountdown.objects.filter(pk=countdown.pk).update(
            last_reset_at=now - timedelta(days=3, hours=12),
        )
        countdown.refresh_from_db()
        countdown._write_event('checkin', now=now - timedelta(days=1))
        resp = self.client.get(f'/api/v1/countdowns/{countdown.id}/')
        self.assertEqual(resp.data['data']['elapsed_units'], 3)
        self.assertEqual(resp.data['data']['current_run_checkins'], 1)
        self.assertEqual(resp.data['data']['missed_checkins'], 2)


class RoutineSchedulingValidationTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_user('sched@example.com', 'scheduser')
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def _post(self, payload):
        return self.client.post('/api/v1/countdowns/routines/', payload, format='json')

    def test_month_requires_month_of_year_in_range(self):
        resp = self._post({'type': 'walk', 'name': 'Monthly walk', 'activation': 'month'})
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST, resp.data)
        self.assertIn('month_of_year', resp.data['errors'])

        resp = self._post({
            'type': 'walk', 'name': 'Monthly walk', 'activation': 'month',
            'month_of_year': 13,
        })
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)

        resp = self._post({
            'type': 'walk', 'name': 'Monthly walk', 'activation': 'month',
            'month_of_year': 6, 'day_of_month': 32,
        })
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)

        resp = self._post({
            'type': 'walk', 'name': 'Monthly walk', 'activation': 'month',
            'month_of_year': 6, 'day_of_month': 15,
        })
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        self.assertEqual(resp.data['data']['month_of_year'], 6)
        self.assertEqual(resp.data['data']['day_of_month'], 15)

    def test_holiday_requires_valid_mm_dd_dates(self):
        resp = self._post({'type': 'run', 'name': 'Holiday run', 'activation': 'holiday'})
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST, resp.data)
        self.assertIn('holiday_dates', resp.data['errors'])

        for bad in (['13-01'], ['02-30'], ['2026-12-25'], ['2-9']):
            resp = self._post({
                'type': 'run', 'name': 'Holiday run', 'activation': 'holiday',
                'holiday_dates': bad,
            })
            self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST, (bad, resp.data))

        resp = self._post({
            'type': 'run', 'name': 'Holiday run', 'activation': 'holiday',
            'holiday_dates': ['12-25', '02-29'],
        })
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        self.assertEqual(resp.data['data']['holiday_dates'], ['12-25', '02-29'])

    def test_special_requires_valid_iso_dates(self):
        resp = self._post({'type': 'cycle', 'name': 'Special ride', 'activation': 'special'})
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST, resp.data)
        self.assertIn('special_dates', resp.data['errors'])

        for bad in (['2026-02-30'], ['12-25-2026']):
            resp = self._post({
                'type': 'cycle', 'name': 'Special ride', 'activation': 'special',
                'special_dates': bad,
            })
            self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST, (bad, resp.data))

        resp = self._post({
            'type': 'cycle', 'name': 'Special ride', 'activation': 'special',
            'special_dates': ['2026-12-25'],
        })
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        self.assertEqual(resp.data['data']['special_dates'], ['2026-12-25'])

    def test_year_activation_is_not_accepted(self):
        resp = self._post({'type': 'hike', 'name': 'Yearly hike', 'activation': 'year'})
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST, resp.data)


class RoutineSingletonTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_user('single@example.com', 'singleuser')
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def _post(self, payload):
        return self.client.post('/api/v1/countdowns/routines/', payload, format='json')

    def test_second_active_same_type_rejected_other_unlimited(self):
        first = self._post({'type': 'walk', 'name': 'Walk one'})
        self.assertEqual(first.status_code, status.HTTP_201_CREATED, first.data)

        second = self._post({'type': 'walk', 'name': 'Walk two'})
        self.assertEqual(second.status_code, status.HTTP_400_BAD_REQUEST, second.data)
        self.assertIn('type', second.data['errors'])

        for name in ('Cold shower', 'Meditate'):
            resp = self._post({'type': 'other', 'custom_name': name})
            self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)

    def test_activating_duplicate_rejected_and_deactivation_frees_type(self):
        first = self._post({'type': 'walk', 'name': 'Walk one'}).data['data']
        inactive = Routine.objects.create(
            user=self.profile, type='walk', name='Walk dormant', is_active=False,
        )
        resp = self.client.patch(
            f'/api/v1/countdowns/routines/{inactive.id}/',
            {'is_active': True}, format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST, resp.data)

        resp = self.client.patch(
            f"/api/v1/countdowns/routines/{first['id']}/",
            {'is_active': False}, format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)

        resp = self._post({'type': 'walk', 'name': 'Walk replacement'})
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)


class RoutineMatchesDateTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_user('match@example.com', 'matchuser')

    def _routine(self, **kwargs):
        defaults = {'user': self.profile, 'type': 'walk', 'name': 'R'}
        defaults.update(kwargs)
        return Routine.objects.create(**defaults)

    def test_week_and_empty_days(self):
        monday_only = self._routine(days=[0])
        self.assertTrue(routine_matches_date(monday_only, date(2026, 12, 7)))
        self.assertFalse(routine_matches_date(monday_only, date(2026, 12, 8)))
        every_day = self._routine(type='run', days=[])
        self.assertTrue(routine_matches_date(every_day, date(2026, 12, 8)))

    def test_month_day_and_weekday_rules(self):
        specific = self._routine(type='cycle', activation='month', month_of_year=6, day_of_month=15)
        self.assertTrue(routine_matches_date(specific, date(2026, 6, 15)))
        self.assertFalse(routine_matches_date(specific, date(2026, 6, 16)))
        self.assertFalse(routine_matches_date(specific, date(2026, 7, 15)))

        tuesdays_in_june = self._routine(
            type='hike', activation='month', month_of_year=6, days=[1],
        )
        self.assertTrue(routine_matches_date(tuesdays_in_june, date(2026, 6, 16)))
        self.assertFalse(routine_matches_date(tuesdays_in_june, date(2026, 6, 15)))

        # Legacy month routine without a month: any month, weekday rule.
        legacy_month = self._routine(
            type='other', custom_name='Legacy monthly', activation='month', days=[1],
        )
        self.assertTrue(routine_matches_date(legacy_month, date(2026, 7, 14)))
        self.assertFalse(routine_matches_date(legacy_month, date(2026, 7, 13)))

    def test_holiday_and_legacy_target_day_fallback(self):
        holiday = self._routine(
            type='gym', activation='holiday', holiday_dates=['12-25', '02-29'],
        )
        self.assertTrue(routine_matches_date(holiday, date(2026, 12, 25)))
        self.assertTrue(routine_matches_date(holiday, date(2028, 2, 29)))
        self.assertFalse(routine_matches_date(holiday, date(2026, 12, 26)))

        legacy = self._routine(type='workout', activation='holiday', target_day=25)
        self.assertTrue(routine_matches_date(legacy, date(2026, 6, 25)))
        self.assertFalse(routine_matches_date(legacy, date(2026, 6, 26)))

    def test_special_dates(self):
        special = self._routine(
            type='other', custom_name='Once', activation='special',
            special_dates=['2026-12-25'],
        )
        self.assertTrue(routine_matches_date(special, date(2026, 12, 25)))
        self.assertFalse(routine_matches_date(special, date(2027, 12, 25)))

    def test_routine_due_on_filters_own_active_routines(self):
        due_friday = self._routine(name='Friday walk', days=[4])
        not_due = self._routine(type='run', name='Monday run', days=[0])
        every_day = self._routine(type='gym', name='Gym daily', days=[])
        inactive = self._routine(type='cycle', name='Off', days=[], is_active=False)

        due_ids = {str(r.id) for r in routine_due_on(self.profile, date(2026, 12, 25))}
        self.assertIn(str(due_friday.id), due_ids)
        self.assertIn(str(every_day.id), due_ids)
        self.assertNotIn(str(not_due.id), due_ids)
        self.assertNotIn(str(inactive.id), due_ids)


class RoutineCheckInSkipDeleteTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_user('skip@example.com', 'skipuser')
        self.partner_user, self.partner = _make_user('skippartner@example.com', 'skippartner')
        self.client = APIClient()
        self.client.force_authenticate(self.user)
        self.partner_client = APIClient()
        self.partner_client.force_authenticate(self.partner_user)
        self.routine = Routine.objects.create(
            user=self.profile, type='walk', name='Walk', tracking='manual',
        )

    def test_skip_records_without_moving_streak(self):
        done = self.client.post(
            f'/api/v1/countdowns/routines/{self.routine.id}/checkin/',
            {'value': 10}, format='json',
        )
        self.assertEqual(done.status_code, status.HTTP_201_CREATED, done.data)
        self.assertEqual(done.data['data']['check_in']['status'], 'done')
        self.assertEqual(done.data['data']['routine']['streak'], 1)

        skipped = self.client.post(
            f'/api/v1/countdowns/routines/{self.routine.id}/checkin/',
            {'skipped': True, 'note': 'Rest day'}, format='json',
        )
        self.assertEqual(skipped.status_code, status.HTTP_201_CREATED, skipped.data)
        self.assertEqual(skipped.data['data']['check_in']['status'], 'skipped')
        self.assertEqual(skipped.data['data']['routine']['streak'], 1)
        self.routine.refresh_from_db()
        self.assertEqual(self.routine.streak, 1)
        self.assertTrue(self.routine.completed_today)

    def test_delete_checkin_recomputes_from_remaining_done(self):
        now = timezone.now()
        RoutineCheckIn.objects.create(
            routine=self.routine, occurred_at=now - timedelta(days=2),
        )
        RoutineCheckIn.objects.create(
            routine=self.routine, occurred_at=now - timedelta(days=1),
        )
        today_row = RoutineCheckIn.objects.create(routine=self.routine, occurred_at=now)
        self.routine.streak = 99
        self.routine.completed_today = True
        self.routine.save(update_fields=['streak', 'completed_today'])

        resp = self.client.delete(
            f'/api/v1/countdowns/routines/{self.routine.id}/checkins/{today_row.id}/',
        )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(resp.data['data']['routine']['streak'], 2)
        self.assertFalse(resp.data['data']['routine']['completed_today'])
        self.routine.refresh_from_db()
        self.assertEqual(self.routine.streak, 2)
        self.assertFalse(
            RoutineCheckIn.objects.filter(id=today_row.id).exists(),
        )

    def test_only_owner_or_logger_can_delete(self):
        partner_row = RoutineCheckIn.objects.create(
            routine=self.routine, logged_by=self.partner, occurred_at=timezone.now(),
        )
        stranger_user, _stranger = _make_user('skipstranger@example.com', 'skipstranger')
        stranger_client = APIClient()
        stranger_client.force_authenticate(stranger_user)
        resp = stranger_client.delete(
            f'/api/v1/countdowns/routines/{self.routine.id}/checkins/{partner_row.id}/',
        )
        self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN, resp.data)

        resp = self.partner_client.delete(
            f'/api/v1/countdowns/routines/{self.routine.id}/checkins/{partner_row.id}/',
        )
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertFalse(RoutineCheckIn.objects.filter(id=partner_row.id).exists())


class DayLogTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make_user('daylog@example.com', 'dayloguser')
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def test_upsert_get_one_and_range(self):
        resp = self.client.post('/api/v1/countdowns/day-logs/', {
            'date': '2026-12-09', 'mood': 'good', 'text': 'A solid day.',
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
        self.assertEqual(resp.data['data']['media'], [])

        resp = self.client.post('/api/v1/countdowns/day-logs/', {
            'date': '2026-12-09', 'mood': 'great',
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(resp.data['data']['mood'], 'great')
        self.assertEqual(resp.data['data']['text'], 'A solid day.')
        self.assertEqual(DayLog.objects.filter(user=self.profile).count(), 1)

        resp = self.client.get('/api/v1/countdowns/day-logs/?date=2026-12-09')
        self.assertEqual(resp.data['data']['mood'], 'great')

        resp = self.client.get('/api/v1/countdowns/day-logs/?date=2026-12-10')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertIsNone(resp.data['data'])

        resp = self.client.get('/api/v1/countdowns/day-logs/?from=2026-12-01&to=2026-12-31')
        self.assertEqual(len(resp.data['data']), 1)

        resp = self.client.post('/api/v1/countdowns/day-logs/', {
            'date': 'not-a-date',
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)

        resp = self.client.get('/api/v1/countdowns/day-logs/?date=2026-13-01')
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)

    def test_media_upload_idempotent_by_client_id_and_delete(self):
        log = self.client.post('/api/v1/countdowns/day-logs/', {
            'date': '2026-12-09', 'mood': 'good', 'text': 'Day.',
        }, format='json').data['data']

        first = self.client.post(
            f"/api/v1/countdowns/day-logs/{log['id']}/media/",
            {
                'kind': 'photo', 'duration_ms': '1500', 'client_id': 'media-1',
                'file': SimpleUploadedFile('shot.jpg', JPEG_BYTES, 'image/jpeg'),
            }, format='multipart',
        )
        self.assertEqual(first.status_code, status.HTTP_201_CREATED, first.data)
        self.assertEqual(first.data['data']['kind'], 'photo')
        self.assertEqual(first.data['data']['duration_ms'], 1500)
        media_id = first.data['data']['id']

        again = self.client.post(
            f"/api/v1/countdowns/day-logs/{log['id']}/media/",
            {
                'kind': 'photo', 'client_id': 'media-1',
                'file': SimpleUploadedFile('shot2.jpg', JPEG_BYTES, 'image/jpeg'),
            }, format='multipart',
        )
        self.assertEqual(again.status_code, status.HTTP_200_OK, again.data)
        self.assertEqual(again.data['data']['id'], media_id)
        self.assertEqual(DayHighlightMedia.objects.filter(user=self.profile).count(), 1)

        listed = self.client.get(f"/api/v1/countdowns/day-logs/{log['id']}/media/")
        self.assertEqual(len(listed.data['data']), 1)

        one = self.client.get('/api/v1/countdowns/day-logs/?date=2026-12-09')
        self.assertEqual(len(one.data['data']['media']), 1)

        deleted = self.client.delete(
            f"/api/v1/countdowns/day-logs/{log['id']}/media/{media_id}/",
        )
        self.assertEqual(deleted.status_code, status.HTTP_200_OK, deleted.data)
        self.assertEqual(DayHighlightMedia.objects.count(), 0)

    def test_media_rejects_unsafe_upload_and_other_user(self):
        log = self.client.post('/api/v1/countdowns/day-logs/', {
            'date': '2026-12-09', 'mood': '', 'text': '',
        }, format='json').data['data']

        resp = self.client.post(
            f"/api/v1/countdowns/day-logs/{log['id']}/media/",
            {
                'kind': 'photo',
                'file': SimpleUploadedFile('fake.jpg', b'not a jpeg', 'image/jpeg'),
            }, format='multipart',
        )
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST, resp.data)

        other_user, _other = _make_user('dayother@example.com', 'dayother')
        other_client = APIClient()
        other_client.force_authenticate(other_user)
        resp = other_client.get(f"/api/v1/countdowns/day-logs/{log['id']}/media/")
        self.assertEqual(resp.status_code, status.HTTP_404_NOT_FOUND)
