"""Meal-plan check-ins: per-slot done/skipped against a purchase, plus the
nutrition summary and wrapped adherence they feed."""

from datetime import date

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.analytics.engine import build_wrapped, summarize_nutrition
from apps.marketplace.models import MealCheckIn, MealPlan, MealPlanPurchase
from apps.profiles.models import Profile


def _make(email, username):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username)
    return user, profile


class MealCheckInTests(TestCase):
    def setUp(self):
        self.user, self.profile = _make('meals@example.com', 'mealsuser')
        self.other_user, self.other = _make('meals2@example.com', 'mealsother')
        self.plan = MealPlan.objects.create(
            creator=self.other, title='High protein', diet_type='high_protein',
            duration_weeks=4, price_artifacts={'dumbbell': 10},
            preview_day={'breakfast': {'title': 'Oats'}},
            full_plan={'breakfast': {'title': 'Oats + eggs'}, 'lunch': {'title': 'Salad'}},
        )
        self.purchase = MealPlanPurchase.objects.create(
            meal_plan=self.plan, buyer=self.profile,
        )
        self.client = APIClient()
        self.client.force_authenticate(self.user)
        self.today = timezone.localdate().isoformat()

    def _url(self, suffix=''):
        return f'/api/v1/marketplace/meal-plans/{self.plan.id}/checkins/{suffix}'

    def test_upsert_done_then_skipped_same_slot(self):
        resp = self.client.post(self._url(), {
            'date': self.today, 'slot': 'breakfast', 'status': 'done',
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.content)
        row_id = resp.data['data']['id']

        resp = self.client.post(self._url(), {
            'date': self.today, 'slot': 'breakfast', 'status': 'skipped',
            'note': 'Fasted', 'client_id': 'c-1',
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.content)
        self.assertEqual(resp.data['data']['id'], row_id)
        self.assertEqual(resp.data['data']['status'], 'skipped')
        self.assertEqual(MealCheckIn.objects.count(), 1)

    def test_list_by_date_and_delete(self):
        self.client.post(self._url(), {
            'date': self.today, 'slot': 'lunch', 'status': 'done',
        }, format='json')
        resp = self.client.get(self._url(), {'date': self.today})
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(len(resp.data['data']), 1)
        checkin_id = resp.data['data'][0]['id']

        resp = self.client.delete(self._url(f'{checkin_id}/'))
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(MealCheckIn.objects.count(), 0)

    def test_non_purchaser_gets_404(self):
        other_client = APIClient()
        other_client.force_authenticate(self.other_user)
        resp = other_client.get(self._url(), {'date': self.today})
        self.assertEqual(resp.status_code, status.HTTP_404_NOT_FOUND)

    def test_invalid_status_rejected(self):
        resp = self.client.post(self._url(), {
            'date': self.today, 'slot': 'lunch', 'status': 'maybe',
        }, format='json')
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)

    def test_nutrition_summary_and_wrapped_adherence(self):
        MealCheckIn.objects.create(
            purchase=self.purchase, date=date.today(), slot='breakfast', status='done',
        )
        MealCheckIn.objects.create(
            purchase=self.purchase, date=date.today(), slot='lunch', status='skipped',
        )
        summary = summarize_nutrition(self.profile, None)
        self.assertEqual(summary['count'], 1)
        self.assertEqual(summary['done'], 1)
        self.assertEqual(summary['skipped'], 1)
        self.assertEqual(summary['adherence_pct'], 50.0)
        self.assertEqual(summary['recent'][0]['plan_title'], 'High protein')

        wrapped = build_wrapped(self.profile, 'month')
        self.assertEqual(wrapped['current']['meals_done'], 1)
        self.assertEqual(wrapped['current']['meals_skipped'], 1)
        self.assertEqual(wrapped['highlights']['meal_adherence_pct'], 50.0)
        self.assertIn('meals_done', wrapped['delta_pct'])
