"""Summary ``series`` buckets and the wrapped current-vs-previous endpoint.

Contracts pinned here (Flutter reads these keys):

* ``summary['series'] == {'bucket_unit', 'buckets'}``; each bucket is
  ``{label, start, end, activity_minutes, distance_km, calories, workouts,
  routine_checkins, countdown_advances, body_weight_avg}`` with ISO-date
  ``start``/``end``, contiguous buckets ending today, zero-filled.
  ``activity_minutes`` is activity minutes plus workout minutes.
* ``GET /analytics/wrapped/`` data is
  ``{period, label, current, previous, delta_pct, highlights}``; see
  ``engine._window_metrics`` for the metric keys.
"""
from datetime import datetime, time, timedelta

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.analytics import engine
from apps.analytics.models import (
    ActivityHighlight,
    ActivityRecord,
    BodyMetric,
    WorkoutLog,
)
from apps.profiles.models import Profile

BUCKET_KEYS = {
    'label', 'start', 'end', 'activity_minutes', 'distance_km', 'calories',
    'workouts', 'routine_checkins', 'countdown_advances', 'body_weight_avg',
}

METRIC_KEYS = {
    'activity_count', 'activity_minutes', 'activity_distance_km',
    'activity_calories', 'workout_count', 'workout_minutes',
    'workout_calories', 'routine_checkins_done', 'routine_checkins_skipped',
    'routine_completion_pct', 'countdown_advances', 'body_weight_latest_kg',
    'body_weight_change_kg', 'active_days', 'best_streak_days',
    'top_exercise', 'top_activity_type', 'highlights_captured_count',
    'day_logs_count', 'meals_done', 'meals_skipped', 'meal_adherence_pct',
}


def _days_ago(days):
    """Midday ``days`` before today (local), clamped to not be in the future."""
    day = timezone.localdate() - timedelta(days=days)
    dt = timezone.make_aware(
        datetime.combine(day, time(12, 0)), timezone.get_current_timezone(),
    )
    now = timezone.now()
    return dt if dt <= now else now


class SeriesAndWrappedTests(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            email='wrapped@example.com', password='TestPass123!',
        )
        self.profile = Profile.objects.create(
            user=self.user, username='wrappeduser', display_name='Wrapped User',
        )
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def _routine_checkin(self, when, status='done'):
        from apps.countdowns.models import Routine, RoutineCheckIn

        # Reuse one routine: active routines are unique per type per user.
        routine = getattr(self, '_routine_obj', None)
        if routine is None:
            routine = Routine.objects.create(
                user=self.profile, type='run', name='Morning run',
                target=30, unit='min',
            )
            self._routine_obj = routine
        return RoutineCheckIn.objects.create(
            routine=routine, occurred_at=when, status=status,
        )

    def _countdown_event(self, when, event_type='checkin'):
        from apps.countdowns.models import CountdownEvent, UserCountdown

        countdown = UserCountdown.objects.create(
            user=self.profile, custom_reason='No sugar', countdown_type='manual',
            unit='days', current_count=3, target_count=30,
        )
        return CountdownEvent.objects.create(
            countdown=countdown, user=self.profile,
            event_type=event_type, occurred_at=when,
        )

    # ── series ────────────────────────────────────────────────────────────────

    def test_week_series_is_zero_filled_day_buckets_ending_today(self):
        today = timezone.localdate()
        ActivityRecord.objects.create(
            user=self.profile, activity_type='run', started_at=_days_ago(1),
            duration_seconds=1800, distance_meters=5000, calories_burned=300,
        )
        WorkoutLog.objects.create(
            user=self.profile, workout_type='strength', exercise='Squat',
            performed_at=_days_ago(0), duration_minutes=45, calories_burned=200,
        )
        BodyMetric.objects.create(user=self.profile, weight_kg=80, measured_at=_days_ago(1))
        BodyMetric.objects.create(user=self.profile, weight_kg=78, measured_at=_days_ago(0))
        self._routine_checkin(_days_ago(1))
        # Skipped check-ins never count as done in the series.
        self._routine_checkin(_days_ago(1), status='skipped')
        self._countdown_event(_days_ago(1))

        summary = engine.build_summary(self.profile, 'week')

        series = summary['series']
        self.assertEqual(series['bucket_unit'], 'day')
        buckets = series['buckets']
        self.assertEqual(len(buckets), 7)
        for bucket in buckets:
            self.assertEqual(set(bucket), BUCKET_KEYS)
        # Contiguous, chronological, ending today.
        self.assertEqual(buckets[-1]['end'], today.isoformat())
        self.assertEqual(buckets[-1]['start'], today.isoformat())
        self.assertEqual(buckets[-1]['label'], today.isoformat())
        self.assertEqual(
            buckets[0]['start'],
            (today - timedelta(days=6)).isoformat(),
        )
        for previous, current in zip(buckets, buckets[1:]):
            self.assertEqual(
                (datetime.fromisoformat(current['start'])
                 - datetime.fromisoformat(previous['end'])).days,
                1,
            )
        # Zero-filled oldest bucket.
        self.assertEqual(buckets[0]['activity_minutes'], 0)
        self.assertEqual(buckets[0]['distance_km'], 0)
        self.assertEqual(buckets[0]['calories'], 0)
        self.assertEqual(buckets[0]['workouts'], 0)
        self.assertEqual(buckets[0]['routine_checkins'], 0)
        self.assertEqual(buckets[0]['countdown_advances'], 0)
        self.assertIsNone(buckets[0]['body_weight_avg'])
        # Yesterday: activity + routine + countdown + body weight.
        yesterday = buckets[-2]
        self.assertEqual(yesterday['activity_minutes'], 30.0)
        self.assertEqual(yesterday['distance_km'], 5.0)
        self.assertEqual(yesterday['calories'], 300.0)
        self.assertEqual(yesterday['workouts'], 0)
        self.assertEqual(yesterday['routine_checkins'], 1)
        self.assertEqual(yesterday['countdown_advances'], 1)
        self.assertEqual(yesterday['body_weight_avg'], 80.0)
        # Today: workout minutes fold into activity_minutes.
        today_bucket = buckets[-1]
        self.assertEqual(today_bucket['activity_minutes'], 45.0)
        self.assertEqual(today_bucket['distance_km'], 0)
        self.assertEqual(today_bucket['calories'], 200.0)
        self.assertEqual(today_bucket['workouts'], 1)
        self.assertEqual(today_bucket['body_weight_avg'], 78.0)
        self.assertEqual(sum(b['calories'] for b in buckets), 500.0)

    def test_half_period_accepted_in_summary_with_week_buckets(self):
        self.assertEqual(engine.PERIOD_DAYS['half'], 182)

        resp = self.client.get('/api/v1/analytics/summary/', {'period': 'half'})

        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.content)
        data = resp.data['data']
        self.assertEqual(data['period'], 'half')
        self.assertEqual(data['series']['bucket_unit'], 'week')
        self.assertEqual(len(data['series']['buckets']), 26)
        self.assertEqual(
            data['series']['buckets'][-1]['end'], timezone.localdate().isoformat(),
        )

    def test_bucket_units_for_quarter_year_and_all(self):
        quarter = engine.build_series(self.profile, 'quarter')
        self.assertEqual(quarter['bucket_unit'], 'week')
        self.assertEqual(len(quarter['buckets']), 13)

        year = engine.build_series(self.profile, 'year')
        self.assertEqual(year['bucket_unit'], 'month')
        self.assertEqual(
            year['buckets'][-1]['end'], timezone.localdate().isoformat(),
        )
        self.assertTrue(all(set(b) == BUCKET_KEYS for b in year['buckets']))

        all_series = engine.build_series(self.profile, 'all')
        self.assertEqual(all_series['bucket_unit'], 'day')
        self.assertEqual(len(all_series['buckets']), 30)

    # ── wrapped ───────────────────────────────────────────────────────────────

    def _seed_wrapped_week(self):
        current_activity = ActivityRecord.objects.create(
            user=self.profile, activity_type='run', started_at=_days_ago(1),
            duration_seconds=3600, distance_meters=10000, calories_burned=500,
        )
        previous_activity = ActivityRecord.objects.create(
            user=self.profile, activity_type='walk', started_at=_days_ago(8),
            duration_seconds=1800, distance_meters=5000, calories_burned=250,
        )
        WorkoutLog.objects.create(
            user=self.profile, workout_type='strength', exercise='Squat',
            performed_at=_days_ago(0), duration_minutes=60, calories_burned=400,
        )
        WorkoutLog.objects.create(
            user=self.profile, workout_type='strength', exercise='',
            performed_at=_days_ago(0), duration_minutes=30, calories_burned=100,
        )
        WorkoutLog.objects.create(
            user=self.profile, workout_type='strength', exercise='Bench press',
            performed_at=_days_ago(8), duration_minutes=45, calories_burned=300,
        )
        self._routine_checkin(_days_ago(1))
        self._routine_checkin(_days_ago(1), status='skipped')
        self._routine_checkin(_days_ago(8))
        self._countdown_event(_days_ago(0), 'checkin')
        self._countdown_event(_days_ago(8), 'auto_advance')
        BodyMetric.objects.create(user=self.profile, weight_kg=80, measured_at=_days_ago(1))
        BodyMetric.objects.create(user=self.profile, weight_kg=78, measured_at=_days_ago(0))
        BodyMetric.objects.create(user=self.profile, weight_kg=82, measured_at=_days_ago(8))
        ActivityHighlight.objects.create(
            user=self.profile, activity=current_activity, kind='photo',
            file_url='https://example.com/finish.jpg', captured_at=_days_ago(1),
        )
        ActivityHighlight.objects.create(
            user=self.profile, activity=previous_activity, kind='photo',
            file_url='https://example.com/old.jpg', captured_at=_days_ago(8),
        )
        from apps.countdowns.models import DayLog

        DayLog.objects.create(
            user=self.profile, date=timezone.localdate(), text='Today',
        )
        DayLog.objects.create(
            user=self.profile,
            date=timezone.localdate() - timedelta(days=8), text='Then',
        )

    def test_wrapped_week_current_vs_previous_across_boundary(self):
        self._seed_wrapped_week()

        resp = self.client.get('/api/v1/analytics/wrapped/', {'period': 'week'})

        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.content)
        self.assertTrue(resp.data['success'])
        data = resp.data['data']
        self.assertEqual(
            set(data), {'period', 'label', 'current', 'previous', 'delta_pct', 'highlights'},
        )
        self.assertEqual(data['period'], 'week')
        self.assertEqual(data['label'], 'Last 7 days')
        self.assertEqual(set(data['current']), METRIC_KEYS)
        self.assertEqual(set(data['previous']), METRIC_KEYS)

        current = data['current']
        self.assertEqual(current['activity_count'], 1)
        self.assertEqual(current['activity_minutes'], 60.0)
        self.assertEqual(current['activity_distance_km'], 10.0)
        self.assertEqual(current['activity_calories'], 500.0)
        self.assertEqual(current['workout_count'], 2)
        self.assertEqual(current['workout_minutes'], 90.0)
        self.assertEqual(current['workout_calories'], 500.0)
        self.assertEqual(current['routine_checkins_done'], 1)
        self.assertEqual(current['routine_checkins_skipped'], 1)
        self.assertEqual(current['routine_completion_pct'], 50.0)
        self.assertEqual(current['countdown_advances'], 1)
        self.assertEqual(current['body_weight_latest_kg'], 78.0)
        self.assertEqual(current['body_weight_change_kg'], -2.0)
        self.assertEqual(current['active_days'], 2)
        self.assertEqual(current['best_streak_days'], 2)
        self.assertEqual(current['top_exercise'], 'Squat')
        self.assertEqual(current['top_activity_type'], 'run')
        self.assertEqual(current['highlights_captured_count'], 1)
        self.assertEqual(current['day_logs_count'], 1)

        previous = data['previous']
        self.assertEqual(previous['activity_count'], 1)
        self.assertEqual(previous['activity_minutes'], 30.0)
        self.assertEqual(previous['activity_distance_km'], 5.0)
        self.assertEqual(previous['activity_calories'], 250.0)
        self.assertEqual(previous['workout_count'], 1)
        self.assertEqual(previous['top_exercise'], 'Bench press')
        self.assertEqual(previous['top_activity_type'], 'walk')
        self.assertEqual(previous['body_weight_latest_kg'], 82.0)
        self.assertEqual(previous['body_weight_change_kg'], 0.0)
        self.assertEqual(previous['active_days'], 1)
        self.assertEqual(previous['best_streak_days'], 1)
        self.assertEqual(previous['highlights_captured_count'], 1)
        self.assertEqual(previous['routine_completion_pct'], 100.0)
        self.assertEqual(previous['day_logs_count'], 1)

        delta = data['delta_pct']
        self.assertEqual(delta['activity_distance_km'], 100.0)
        self.assertEqual(delta['activity_minutes'], 100.0)
        self.assertEqual(delta['workout_count'], 100.0)
        self.assertEqual(delta['routine_completion_pct'], -50.0)
        self.assertEqual(delta['day_logs_count'], 0.0)
        self.assertEqual(delta['body_weight_latest_kg'], -4.9)
        # Previous value was 0 → null, never a divide-by-zero.
        self.assertIsNone(delta['body_weight_change_kg'])
        self.assertIsNone(delta['routine_checkins_skipped'])

        self.assertEqual(data['highlights'], {
            'active_days': 2,
            'best_streak_days': 2,
            'total_distance_km': 10.0,
            'workouts': 2,
            'routine_completion_pct': 50.0,
            'top_exercise': 'Squat',
            'top_activity_type': 'run',
            'highlights_captured_count': 1,
            'day_logs_count': 1,
            'meals_done': 0,
            'meal_adherence_pct': None,
        })

    def test_wrapped_invalid_period_is_400_envelope(self):
        for period in ('bogus', 'all'):
            resp = self.client.get('/api/v1/analytics/wrapped/', {'period': period})
            self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST, resp.content)
            self.assertFalse(resp.data['success'])
            self.assertIsNone(resp.data['data'])
            self.assertIn('period', resp.data['errors'])
            self.assertIsNone(resp.data['pagination'])

    def test_wrapped_defaults_to_month_and_requires_auth(self):
        resp = self.client.get('/api/v1/analytics/wrapped/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.content)
        self.assertEqual(resp.data['data']['period'], 'month')
        self.assertEqual(resp.data['data']['label'], 'Last 30 days')
        # Empty user: completion is null and deltas are null, not errors.
        self.assertIsNone(resp.data['data']['current']['routine_completion_pct'])
        self.assertIsNone(resp.data['data']['current']['top_exercise'])
        self.assertIsNone(resp.data['data']['delta_pct']['activity_count'])

        anon = APIClient().get('/api/v1/analytics/wrapped/', {'period': 'week'})
        self.assertIn(
            anon.status_code,
            (status.HTTP_401_UNAUTHORIZED, status.HTTP_403_FORBIDDEN),
        )
