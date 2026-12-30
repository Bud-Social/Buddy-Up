"""Minimum age and the guardian requirement at registration.

16 and 17 year olds need a guardian the platform can email (dual activation),
not merely a guardian name or phone. Under-16 is refused outright. The
guardian's address also receives a one-time notice telling them how to start
the link, because registration itself cannot create one.
"""

from datetime import date
from unittest.mock import patch

from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

REGISTER_URL = '/api/v1/auth/register/'


def dob_for_age(age: int) -> str:
    """A DOB that is exactly ``age`` years old today (birthday today)."""
    today = date.today()
    try:
        dob = today.replace(year=today.year - age)
    except ValueError:  # 29 February
        dob = today.replace(year=today.year - age, day=28)
    return dob.isoformat()


def payload(email='age@example.com', username='ageuser', age=18, **extra):
    data = {
        'email': email,
        'password': 'TestPass123!',
        'dob': dob_for_age(age),
        'username': username,
        'display_name': username.title(),
        'role': 'user',
        'accepted_terms': True,
        'accepted_privacy': True,
        'accepted_guidelines': True,
        'is_16_plus': True,
    }
    data.update(extra)
    return data


class RegistrationAgeTests(TestCase):
    def setUp(self):
        self.client = APIClient()

    def post(self, data):
        return self.client.post(REGISTER_URL, data, format='json')

    def test_under_16_is_refused(self):
        res = self.post(payload(age=15))
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('dob', res.json()['errors'])

    def test_exactly_16_is_allowed_with_a_guardian_email(self):
        res = self.post(payload(
            age=16, guardian_name='Parent', guardian_email='parent@example.com'))
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)

    def test_16_without_a_guardian_email_is_refused(self):
        res = self.post(payload(age=16, guardian_name='Parent', guardian_phone='+254700000000'))
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('guardian_email', res.json()['errors'])

    def test_17_with_only_a_guardian_name_is_refused(self):
        res = self.post(payload(age=17, guardian_name='Parent'))
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('guardian_email', res.json()['errors'])

    def test_the_guardian_cannot_share_the_teens_email(self):
        res = self.post(payload(
            email='same@example.com', age=16, guardian_email='same@example.com'))
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('guardian_email', res.json()['errors'])

    def test_18_needs_no_guardian(self):
        res = self.post(payload(age=18))
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)

    def test_explicit_json_nulls_are_accepted_for_adults(self):
        """The Flutter client serialises blank optional fields as JSON ``null``
        rather than omitting them. An adult registration sends
        ``guardian_name: null`` (guardian is not required for 18+) and must not
        be rejected for it.
        """
        res = self.post(payload(
            age=30, phone=None, guardian_name=None,
            guardian_email=None, guardian_phone=None))
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)

    def test_null_guardian_fields_do_not_satisfy_the_minor_requirement(self):
        """``null`` is not a guardian email: 16–17 still fails on guardian_email."""
        res = self.post(payload(
            age=17, guardian_name=None, guardian_email=None, guardian_phone=None))
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('guardian_email', res.json()['errors'])


class GuardianRegistrationNoticeTests(TestCase):
    """Registration must tell the guardian to act: no GuardianLink can be
    created for them (only adults may invite), so the email is the only
    signal they ever receive."""

    def setUp(self):
        self.client = APIClient()

    def post(self, data):
        return self.client.post(REGISTER_URL, data, format='json')

    @patch('apps.guardians.tasks.send_guardian_registration_notice.delay')
    def test_a_minor_registration_notifies_the_guardian(self, delay):
        res = self.post(payload(
            email='teen-notice@example.com', age=16,
            guardian_email='parent-notice@example.com'))
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        delay.assert_called_once()

    @patch('apps.guardians.tasks.send_guardian_registration_notice.delay')
    def test_an_adult_registration_notifies_no_guardian(self, delay):
        res = self.post(payload(email='adult-notice@example.com', age=30))
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        delay.assert_not_called()
