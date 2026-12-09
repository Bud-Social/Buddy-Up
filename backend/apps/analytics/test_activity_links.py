"""Activity highlights, provenance links, and the today dashboard.

These mirror the contracts the mobile clients are built against:

* ``ActivityHighlight`` CRUD under ``/analytics/activities/<id>/highlights/``
  plus the recent-highlights feed at ``/analytics/highlights/``.
* Top-level provenance link keys (``routine_id``, ``set_results``, ...)
  on activity/workout writes, folded into the ``provenance`` JSONField.
* ``GET /analytics/today/`` — routines due, countdowns ready, programme
  activities for today, next booking, today's meal plan, pending pings.
"""
from datetime import timedelta

from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.analytics.models import ActivityHighlight, ActivityRecord, WorkoutLog
from apps.profiles.models import Profile

JPEG_BYTES = b'\xff\xd8\xff\xe0' + b'\0' * 32
FULL_DAYS = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']


def _make_user(email, username):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(
        user=user, username=username, display_name=username.title(),
    )
    return user, profile


class _AnalyticsClientCase(TestCase):
    def setUp(self):
        self.user, self.profile = _make_user('links@example.com', 'linksuser')
        self.other_user, self.other_profile = _make_user('outsider@example.com', 'outsider')
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def _routine(self, owner=None, **kwargs):
        from apps.countdowns.models import Routine

        defaults = {
            'user': owner or self.profile,
            'type': 'run', 'name': 'Morning run', 'target': 30, 'unit': 'min',
            'days': [timezone.localdate().weekday()],
        }
        defaults.update(kwargs)
        return Routine.objects.create(**defaults)

    def _activity(self, owner=None, **kwargs):
        defaults = {
            'activity_type': 'run', 'duration_seconds': 1800, 'distance_meters': 5000,
            'started_at': timezone.now(),
        }
        defaults.update(kwargs)
        return ActivityRecord.objects.create(user=owner or self.profile, **defaults)

    def _post_highlight(self, activity, client_id='hl-1', **overrides):
        payload = {
            'file': SimpleUploadedFile(
                'finish.jpg', JPEG_BYTES, content_type='image/jpeg',
            ),
            'kind': 'photo',
            'caption': 'Finish line',
            'elapsed_seconds': '1500',
            'exercise': 'Tempo run',
            'set_number': '3',
            'client_id': client_id,
        }
        payload.update(overrides)
        return self.client.post(
            f'/api/v1/analytics/activities/{activity.id}/highlights/',
            payload, format='multipart',
        )


class ActivityHighlightTests(_AnalyticsClientCase):
    def test_post_photo_highlight_saves_file_and_metadata(self):
        activity = self._activity()
        resp = self._post_highlight(activity)

        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.content)
        data = resp.data['data']
        self.assertEqual(data['kind'], 'photo')
        self.assertEqual(data['caption'], 'Finish line')
        self.assertEqual(data['elapsed_seconds'], 1500)
        self.assertEqual(data['exercise'], 'Tempo run')
        self.assertEqual(data['set_number'], 3)
        self.assertEqual(data['client_id'], 'hl-1')
        self.assertEqual(data['activity_id'], str(activity.id))
        self.assertEqual(data['activity']['id'], str(activity.id))
        self.assertEqual(data['activity']['activity_type'], 'run')
        self.assertIn(f'analytics/highlights/{activity.id}/', data['file_url'])

        highlight = ActivityHighlight.objects.get(id=data['id'])
        self.assertEqual(highlight.user, self.profile)
        self.assertEqual(highlight.activity, activity)

    def test_activity_serializer_counts_highlights(self):
        activity = self._activity()
        self.assertEqual(self._post_highlight(activity).status_code, status.HTTP_201_CREATED)

        resp = self.client.get(f'/api/v1/analytics/activities/{activity.id}/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(resp.data['data']['highlights_count'], 1)

    def test_client_id_replay_returns_existing_row(self):
        activity = self._activity()
        first = self._post_highlight(activity)
        second = self._post_highlight(
            activity,
            file=SimpleUploadedFile('again.jpg', JPEG_BYTES, content_type='image/jpeg'),
        )

        self.assertEqual(first.status_code, status.HTTP_201_CREATED)
        self.assertEqual(second.status_code, status.HTTP_200_OK)
        self.assertEqual(second.data['data']['id'], first.data['data']['id'])
        self.assertEqual(ActivityHighlight.objects.filter(user=self.profile).count(), 1)

    def test_list_highlights_for_activity(self):
        activity = self._activity()
        self._post_highlight(activity, client_id='hl-a')
        self._post_highlight(activity, client_id='hl-b')

        resp = self.client.get(f'/api/v1/analytics/activities/{activity.id}/highlights/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(len(resp.data['data']), 2)
        self.assertEqual(resp.data['pagination'], {'count': 2})

    def test_recent_highlights_include_nested_activity_summary(self):
        activity = self._activity()
        self._post_highlight(activity)

        resp = self.client.get('/api/v1/analytics/highlights/', {'limit': 20})
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(len(resp.data['data']), 1)
        summary = resp.data['data'][0]['activity']
        self.assertEqual(
            set(summary),
            {'id', 'activity_type', 'started_at', 'duration_seconds', 'distance_meters'},
        )
        self.assertEqual(summary['id'], str(activity.id))
        self.assertEqual(summary['duration_seconds'], 1800)
        self.assertEqual(summary['distance_meters'], 5000)

    def test_highlights_are_owner_scoped(self):
        activity = self._activity()
        self._post_highlight(activity)
        other_client = APIClient()
        other_client.force_authenticate(self.other_user)

        listed = other_client.get(f'/api/v1/analytics/activities/{activity.id}/highlights/')
        self.assertEqual(listed.status_code, status.HTTP_404_NOT_FOUND)
        self.assertFalse(listed.data['success'])

        created = other_client.post(
            f'/api/v1/analytics/activities/{activity.id}/highlights/',
            {
                'file': SimpleUploadedFile('x.jpg', JPEG_BYTES, content_type='image/jpeg'),
                'kind': 'photo',
            },
            format='multipart',
        )
        self.assertEqual(created.status_code, status.HTTP_404_NOT_FOUND)
        self.assertEqual(ActivityHighlight.objects.count(), 1)

    def test_delete_highlight(self):
        activity = self._activity()
        created = self._post_highlight(activity)
        highlight_id = created.data['data']['id']

        other_client = APIClient()
        other_client.force_authenticate(self.other_user)
        denied = other_client.delete(
            f'/api/v1/analytics/activities/{activity.id}/highlights/{highlight_id}/',
        )
        self.assertEqual(denied.status_code, status.HTTP_404_NOT_FOUND)
        self.assertTrue(ActivityHighlight.objects.filter(id=highlight_id).exists())

        resp = self.client.delete(
            f'/api/v1/analytics/activities/{activity.id}/highlights/{highlight_id}/',
        )
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertFalse(ActivityHighlight.objects.filter(id=highlight_id).exists())

    def test_wrong_extension_for_kind_rejected(self):
        activity = self._activity()
        resp = self._post_highlight(
            activity,
            kind='voice',
            file=SimpleUploadedFile('note.jpg', JPEG_BYTES, content_type='image/jpeg'),
        )
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertFalse(resp.data['success'])
        self.assertEqual(ActivityHighlight.objects.count(), 0)

    def test_invalid_kind_rejected(self):
        activity = self._activity()
        resp = self._post_highlight(activity, kind='document')
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('kind', resp.data['errors'])

    def test_anonymous_cannot_read_highlights(self):
        resp = APIClient().get('/api/v1/analytics/highlights/')
        self.assertIn(resp.status_code, (status.HTTP_401_UNAUTHORIZED, status.HTTP_403_FORBIDDEN))


class ProvenanceLinkTests(_AnalyticsClientCase):
    def test_workout_routine_link_and_set_results_persist(self):
        routine = self._routine()
        resp = self.client.post('/api/v1/analytics/workouts/', {
            'workout_type': 'strength', 'exercise': 'Squat', 'duration_minutes': 30,
            'routine_id': str(routine.id),
            'links': {'custom_source': 'guided'},
            'set_results': [{'set': 1, 'reps': 10, 'weight_kg': 60}],
        }, format='json')

        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.content)
        provenance = resp.data['data']['provenance']
        self.assertEqual(provenance['routine_id'], str(routine.id))
        self.assertEqual(provenance['links']['routine_id'], str(routine.id))
        self.assertEqual(provenance['links']['custom_source'], 'guided')
        self.assertEqual(
            provenance['set_results'], [{'set': 1, 'reps': 10, 'weight_kg': 60}],
        )
        # Link keys are write-only: they read back through provenance only.
        self.assertNotIn('routine_id', resp.data['data'])
        log = WorkoutLog.objects.get(id=resp.data['data']['id'])
        self.assertEqual(log.provenance['set_results'][0]['reps'], 10)

    def test_activity_link_keys_accepted_at_top_level(self):
        routine = self._routine()
        resp = self.client.post('/api/v1/analytics/activities/', {
            'activity_type': 'run', 'duration_seconds': 1800, 'distance_meters': 5000,
            'routine_id': str(routine.id),
            'programme_activity_key': 'w1_d3_morning_0',
            'async_programme_week': 3,
            'set_results': [{'set': 1, 'reps': 8}],
        }, format='json')

        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.content)
        provenance = resp.data['data']['provenance']
        self.assertEqual(provenance['routine_id'], str(routine.id))
        self.assertEqual(provenance['programme_activity_key'], 'w1_d3_morning_0')
        self.assertEqual(provenance['async_programme_week'], 3)
        self.assertEqual(provenance['links']['async_programme_week'], 3)
        self.assertEqual(provenance['set_results'], [{'set': 1, 'reps': 8}])

    def test_foreign_routine_id_rejected(self):
        foreign = self._routine(owner=self.other_profile)
        resp = self.client.post('/api/v1/analytics/workouts/', {
            'workout_type': 'strength', 'duration_minutes': 30,
            'routine_id': str(foreign.id),
        }, format='json')

        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('routine_id', resp.data['errors'])
        self.assertEqual(WorkoutLog.objects.count(), 0)

    def test_missing_routine_id_rejected(self):
        import uuid

        resp = self.client.post('/api/v1/analytics/workouts/', {
            'workout_type': 'strength', 'duration_minutes': 30,
            'routine_id': str(uuid.uuid4()),
        }, format='json')

        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('routine_id', resp.data['errors'])

    def test_purchase_and_booking_links_checked_against_owner(self):
        from apps.marketplace.models import TrainingProgramme, TrainingProgrammePurchase
        from apps.sessions.models import BookingSession

        programme = TrainingProgramme.objects.create(
            creator=self.other_profile, title='Strength Block', category='strength',
        )
        purchase = TrainingProgrammePurchase.objects.create(
            programme=programme, buyer=self.profile,
        )
        booking = BookingSession.objects.create(
            client=self.profile, trainer=self.other_profile,
            session_type='1on1_live', scheduled_at=timezone.now() + timedelta(days=1),
        )

        ok = self.client.post('/api/v1/analytics/activities/', {
            'activity_type': 'run', 'duration_seconds': 600, 'distance_meters': 2000,
            'training_programme_purchase_id': str(purchase.id),
            'booking_session_id': str(booking.id),
        }, format='json')
        self.assertEqual(ok.status_code, status.HTTP_201_CREATED, ok.content)
        links = ok.data['data']['provenance']['links']
        self.assertEqual(links['training_programme_purchase_id'], str(purchase.id))
        self.assertEqual(links['booking_session_id'], str(booking.id))

        foreign_purchase = TrainingProgrammePurchase.objects.create(
            programme=programme, buyer=self.other_profile,
        )
        rejected = self.client.post('/api/v1/analytics/activities/', {
            'activity_type': 'run', 'duration_seconds': 600, 'distance_meters': 2000,
            'training_programme_purchase_id': str(foreign_purchase.id),
        }, format='json')
        self.assertEqual(rejected.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('training_programme_purchase_id', rejected.data['errors'])

    def test_async_programme_id_is_existence_only(self):
        from apps.sessions.models import AsyncProgramme

        programme = AsyncProgramme.objects.create(
            trainer=self.other_profile, title='Async Base', duration_weeks=4,
        )
        resp = self.client.post('/api/v1/analytics/workouts/', {
            'workout_type': 'strength', 'duration_minutes': 20,
            'async_programme_id': str(programme.id), 'async_programme_week': 2,
        }, format='json')

        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.content)
        links = resp.data['data']['provenance']['links']
        self.assertEqual(links['async_programme_id'], str(programme.id))
        self.assertEqual(links['async_programme_week'], 2)


class TodayDashboardTests(_AnalyticsClientCase):
    def _today(self):
        resp = self.client.get('/api/v1/analytics/today/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.content)
        self.assertTrue(resp.data['success'])
        return resp.data['data']

    def test_today_envelope_shape(self):
        data = self._today()
        self.assertEqual(data['date'], timezone.localdate().isoformat())
        for key in (
            'routines_due', 'countdowns_ready', 'programme_today',
            'next_booking', 'meal_plan_today', 'pending_pings',
        ):
            self.assertIn(key, data)
        self.assertIsNone(data['next_booking'])
        self.assertIsNone(data['meal_plan_today'])
        self.assertEqual(data['pending_pings'], [])

    def test_routines_due_includes_own_and_partner_not_completed(self):
        from apps.countdowns.models import RoutinePartner

        today = timezone.localdate().weekday()
        due_own = self._routine(name='Due own')
        # Distinct types: one active routine per type per user is enforced.
        self._routine(type='walk', name='Not today', days=[(today + 1) % 7])
        self._routine(type='gym', name='Already done', completed_today=True)
        partner_routine = self._routine(owner=self.other_profile, name='Partner due')
        RoutinePartner.objects.create(
            routine=partner_routine, partner=self.profile, status='accepted',
        )

        ids = {row['id'] for row in self._today()['routines_due']}
        self.assertIn(str(due_own.id), ids)
        self.assertIn(str(partner_routine.id), ids)
        self.assertEqual(len(ids), 2)

    def test_countdowns_ready_only_manual_open_ones(self):
        from apps.countdowns.models import UserCountdown

        ready = UserCountdown.objects.create(
            user=self.profile, custom_reason='No sugar', countdown_type='manual',
            unit='days', current_count=3, target_count=30,
        )
        UserCountdown.objects.create(
            user=self.profile, custom_reason='Checked in', countdown_type='manual',
            unit='days', current_count=2, last_checkin_at=timezone.now(),
        )
        UserCountdown.objects.create(
            user=self.profile, custom_reason='Automatic', countdown_type='automatic',
            unit='days', auto_advance_signal='workout_logged',
        )
        UserCountdown.objects.create(
            user=self.profile, custom_reason='Finished', countdown_type='manual',
            unit='days', completed_at=timezone.now(),
        )

        ids = {row['id'] for row in self._today()['countdowns_ready']}
        self.assertEqual(ids, {str(ready.id)})

    def test_next_booking_is_the_next_future_session(self):
        from apps.sessions.models import BookingSession

        BookingSession.objects.create(
            client=self.profile, trainer=self.other_profile, session_type='1on1_live',
            scheduled_at=timezone.now() - timedelta(days=1),
        )
        upcoming = BookingSession.objects.create(
            client=self.profile, trainer=self.other_profile, session_type='async',
            scheduled_at=timezone.now() + timedelta(days=1), duration_minutes=45,
            status='confirmed',
        )
        BookingSession.objects.create(
            client=self.profile, trainer=self.other_profile, session_type='1on1_live',
            scheduled_at=timezone.now() + timedelta(days=3),
        )

        booking = self._today()['next_booking']
        self.assertEqual(booking['id'], str(upcoming.id))
        self.assertEqual(booking['session_type'], 'async')
        self.assertEqual(booking['duration_minutes'], 45)
        self.assertEqual(booking['trainer']['username'], self.other_profile.username)
        self.assertEqual(
            booking['trainer']['display_name'], self.other_profile.display_name,
        )

    def test_programme_today_marketplace_dict_shapes(self):
        from apps.marketplace.models import TrainingProgramme, TrainingProgrammePurchase

        weekday = timezone.localdate().weekday()
        day_name = FULL_DAYS[weekday]
        first = TrainingProgramme.objects.create(
            creator=self.other_profile, title='Runner Plan', category='running',
            duration_weeks=4,
            schedule={'1': {day_name: [{
                'title': 'Tempo Run', 'duration_mins': 30, 'activity_key': 'w1_tempo_0',
            }]}},
        )
        second = TrainingProgramme.objects.create(
            creator=self.other_profile, title='Strength Plan', category='strength',
            duration_weeks=4,
            schedule={'week_1': {f'day_{weekday + 1}': [{
                'title': 'Intervals', 'duration_minutes': 20,
            }]}},
        )
        TrainingProgrammePurchase.objects.create(programme=first, buyer=self.profile)
        TrainingProgrammePurchase.objects.create(programme=second, buyer=self.profile)

        rows = self._today()['programme_today']
        by_title = {row['activity_title']: row for row in rows}
        self.assertEqual(set(by_title), {'Tempo Run', 'Intervals'})
        tempo = by_title['Tempo Run']
        self.assertEqual(tempo['source_kind'], 'marketplace')
        self.assertEqual(tempo['programme_id'], str(first.id))
        self.assertEqual(tempo['title'], 'Runner Plan')
        self.assertEqual(tempo['week'], 1)
        self.assertEqual(tempo['day'], day_name)
        self.assertEqual(tempo['activity_key'], 'w1_tempo_0')
        self.assertEqual(tempo['duration_minutes'], 30)

    def test_programme_today_sessions_first_incomplete_week(self):
        from apps.sessions.models import AsyncProgramme, ProgrammeEnrollment, ProgrammeWeek

        programme = AsyncProgramme.objects.create(
            trainer=self.other_profile, title='Async Coaching', duration_weeks=4,
        )
        ProgrammeWeek.objects.create(
            programme=programme, week_number=1, title='Base',
            exercises=[{'title': 'Old squats'}],
        )
        ProgrammeWeek.objects.create(
            programme=programme, week_number=2, title='Build',
            exercises=[{'title': 'Squats', 'duration_minutes': 15}],
        )
        ProgrammeEnrollment.objects.create(
            client=self.profile, programme=programme, completed_weeks=[1],
        )

        rows = self._today()['programme_today']
        self.assertEqual(len(rows), 1)
        row = rows[0]
        self.assertEqual(row['source_kind'], 'sessions')
        self.assertEqual(row['programme_id'], str(programme.id))
        self.assertEqual(row['week'], 2)
        self.assertEqual(row['activity_title'], 'Squats')
        self.assertEqual(row['duration_minutes'], 15)

    def test_meal_plan_today_uses_full_plan_then_preview(self):
        from apps.marketplace.models import MealPlan, MealPlanPurchase

        weekday = timezone.localdate().weekday()
        meal_plan = MealPlan.objects.create(
            creator=self.other_profile, title='High protein', diet_type='balanced',
            duration_weeks=4,
            full_plan={'week_1': {f'day_{weekday + 1}': [{
                'slot': 'breakfast', 'title': 'Oats + eggs',
            }]}},
            preview_day={'breakfast': 'Preview oats'},
        )
        purchase = MealPlanPurchase.objects.create(meal_plan=meal_plan, buyer=self.profile)

        today = self._today()['meal_plan_today']
        self.assertEqual(today['purchase_id'], str(purchase.id))
        self.assertEqual(today['meal_plan_id'], str(meal_plan.id))
        self.assertEqual(today['title'], 'High protein')
        self.assertEqual(today['week'], 1)
        self.assertEqual(today['day'], FULL_DAYS[weekday])
        self.assertEqual(today['slots'][0]['title'], 'Oats + eggs')

    def test_pending_pings_latest_unresponded(self):
        from apps.profiles.models import AccountabilityPing

        ping = AccountabilityPing.objects.create(
            from_user=self.other_profile, to_user=self.profile,
            message='How did the run go?',
        )
        AccountabilityPing.objects.create(
            from_user=self.other_profile, to_user=self.profile,
            message='Already answered', responded=True,
        )

        data = self._today()
        self.assertEqual(len(data['pending_pings']), 1)
        row = data['pending_pings'][0]
        self.assertEqual(row['id'], str(ping.id))
        self.assertEqual(row['from_username'], self.other_profile.username)
        self.assertEqual(row['message'], 'How did the run go?')
        self.assertIn('target_type', row)
        self.assertIn('target_id', row)
        self.assertIn('created_at', row)
        self.assertEqual(data['pending_pings_count'], 1)


class WorkoutHighlightAndRoutineLinkTests(_AnalyticsClientCase):
    def _workout(self, **kwargs):
        defaults = {
            'workout_type': 'strength', 'exercise': 'Squat',
            'duration_minutes': 45, 'performed_at': timezone.now(),
        }
        defaults.update(kwargs)
        return WorkoutLog.objects.create(user=self.profile, **defaults)

    def test_workout_highlight_crud(self):
        workout = self._workout()
        resp = self.client.post(
            f'/api/v1/analytics/workouts/{workout.id}/highlights/',
            {
                'file': SimpleUploadedFile('set.jpg', JPEG_BYTES, content_type='image/jpeg'),
                'kind': 'photo', 'exercise': 'Squat', 'set_number': '2',
                'client_id': 'whl-1',
            },
            format='multipart',
        )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.content)
        data = resp.data['data']
        self.assertEqual(data['workout_id'], str(workout.id))
        self.assertEqual(data['workout']['id'], str(workout.id))
        self.assertIsNone(data['activity'])

        listed = self.client.get(f'/api/v1/analytics/workouts/{workout.id}/highlights/')
        self.assertEqual(listed.status_code, status.HTTP_200_OK)
        self.assertEqual(len(listed.data['data']), 1)

        deleted = self.client.delete(
            f'/api/v1/analytics/workouts/{workout.id}/highlights/{data["id"]}/',
        )
        self.assertEqual(deleted.status_code, status.HTTP_200_OK)
        self.assertEqual(ActivityHighlight.objects.count(), 0)

    def test_workout_with_routine_link_completes_routine_once(self):
        routine = self._routine(type='workout', name='Gym routine', unit='min', target=45)
        payload = {
            'workout_type': 'strength', 'exercise': 'Squat',
            'duration_minutes': 45, 'source_event_id': 'timer-session-1',
            'routine_id': str(routine.id),
        }
        first = self.client.post('/api/v1/analytics/workouts/', payload, format='json')
        self.assertEqual(first.status_code, status.HTTP_201_CREATED, first.content)
        # Replay with the same source_event_id must not double-count.
        second = self.client.post('/api/v1/analytics/workouts/', payload, format='json')
        self.assertEqual(second.status_code, status.HTTP_200_OK)

        routine.refresh_from_db()
        self.assertEqual(routine.streak, 1)
        self.assertTrue(routine.completed_today)
        self.assertEqual(routine.check_ins.count(), 1)
        self.assertEqual(routine.check_ins.first().value, 45)

    def test_activity_with_routine_link_completes_routine(self):
        routine = self._routine(type='walk', name='Steps habit', unit='steps', target=5000)
        resp = self.client.post('/api/v1/analytics/activities/', {
            'activity_type': 'walk', 'duration_seconds': 1800,
            'distance_meters': 2000, 'steps': 6000,
            'source_event_id': 'gps-session-1',
            'routine_id': str(routine.id),
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.content)

        routine.refresh_from_db()
        self.assertTrue(routine.completed_today)
        self.assertEqual(routine.check_ins.first().value, 6000)
