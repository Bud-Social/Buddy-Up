"""Activation email delivery must be honest about broker outages.

The registration flow used to call ``.delay()`` and always answer "check your
email". With Redis down the job never ran. These tests pin the fallback and the
no-enumeration rule on the resend endpoint.
"""

from unittest.mock import patch

from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.accounts.tasks import dispatch_activation_email

REGISTER_URL = '/api/v1/auth/register/'
RESEND_URL = '/api/v1/auth/resend-activation/'


def register_payload(email='activation@example.com'):
    return {
        'email': email,
        'password': 'TestPass123!',
        'dob': '2000-06-15',
        'username': 'activationuser',
        'display_name': 'Activation User',
        'role': 'user',
        'accepted_terms': True,
        'accepted_privacy': True,
        'accepted_guidelines': True,
        'is_16_plus': True,
    }


class ActivationDispatchTests(TestCase):
    def test_a_broker_outage_falls_back_to_an_inline_send(self):
        user = User.objects.create_user(
            email='fallback@example.com', password='TestPass123!')
        with patch(
            'apps.accounts.tasks.send_activation_email.delay',
            side_effect=ConnectionError('broker down'),
        ), patch('apps.accounts.tasks.send_activation_email.apply') as apply:
            apply.return_value.successful.return_value = True
            outcome = dispatch_activation_email(str(user.id), 'token')
        self.assertEqual(outcome, 'sent')
        apply.assert_called_once()

    def test_a_failed_inline_send_is_reported_not_raised(self):
        user = User.objects.create_user(
            email='fallback2@example.com', password='TestPass123!')
        with patch(
            'apps.accounts.tasks.send_activation_email.delay',
            side_effect=ConnectionError('down'),
        ), patch(
            'apps.accounts.tasks.send_activation_email.apply',
            side_effect=RuntimeError('smtp'),
        ):
            self.assertEqual(dispatch_activation_email(str(user.id), 't'), 'failed')

    def test_a_working_queue_is_preferred(self):
        user = User.objects.create_user(
            email='queued@example.com', password='TestPass123!')
        with patch('apps.accounts.tasks.send_activation_email.delay') as delay:
            self.assertEqual(dispatch_activation_email(str(user.id), 't'), 'queued')
            delay.assert_called_once()


class RegistrationActivationTests(TestCase):
    def setUp(self):
        self.client = APIClient()

    @patch('apps.accounts.views.dispatch_activation_email', return_value='failed')
    def test_registration_admits_when_the_email_failed(self, _dispatch):
        res = self.client.post(REGISTER_URL, register_payload(), format='json')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.assertEqual(res.json()['data']['activation_email'], 'failed')
        self.assertIn('could not', res.json()['message'].lower())


class ResendActivationTests(TestCase):
    def setUp(self):
        self.client = APIClient()

    @patch('apps.accounts.views.dispatch_activation_email', return_value='queued')
    def test_an_unverified_account_gets_a_new_link(self, dispatch):
        user = User.objects.create_user(
            email='resend@example.com', password='TestPass123!', email_verified=False)
        res = self.client.post(
            RESEND_URL, {'email': 'resend@example.com'}, format='json')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        dispatch.assert_called_once()
        self.assertEqual(dispatch.call_args[0][0], str(user.id))

    @patch('apps.accounts.views.dispatch_activation_email')
    def test_an_unknown_email_gets_the_same_answer_and_no_send(self, dispatch):
        res = self.client.post(
            RESEND_URL, {'email': 'nobody@example.com'}, format='json')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertTrue(res.json()['success'])
        dispatch.assert_not_called()

    @patch('apps.accounts.views.dispatch_activation_email')
    def test_a_verified_account_is_not_resent(self, dispatch):
        User.objects.create_user(
            email='verified@example.com', password='TestPass123!', email_verified=True)
        self.client.post(
            RESEND_URL, {'email': 'verified@example.com'}, format='json')
        dispatch.assert_not_called()
