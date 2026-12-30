"""The minor's guardian learns how to start the link, by email.

Registration cannot create the GuardianLink itself (the foreign key needs the
guardian's own account, and only an adult may invite), so this one-time notice
is the guardian's entire prompt to act.
"""

from uuid import uuid4

from django.core import mail
from django.test import TestCase

from apps.accounts.models import User
from apps.guardians.tasks import send_guardian_registration_notice


def make_minor(email, guardian_email):
    return User.objects.create_user(
        email=email, password='TestPass123!',
        is_adult=False, guardian_email=guardian_email,
        dob_hash='0' * 64,
    )


class GuardianRegistrationNoticeTests(TestCase):
    def test_the_notice_goes_to_the_guardian_with_linking_steps(self):
        teen = make_minor('notice-teen@example.com', 'notice-parent@example.com')

        send_guardian_registration_notice(str(teen.id))

        self.assertEqual(len(mail.outbox), 1)
        message = mail.outbox[0]
        self.assertEqual(message.to, ['notice-parent@example.com'])
        self.assertIn('notice-teen@example.com', message.body)
        # The exact path the guardian must walk, matching the web/app UI.
        self.assertIn('Settings > Family', message.body)
        self.assertIn("Link a kid's account", message.body)

    def test_no_guardian_email_means_no_email(self):
        teen = make_minor('notice-blank@example.com', '')

        send_guardian_registration_notice(str(teen.id))

        self.assertEqual(len(mail.outbox), 0)

    def test_a_vanished_user_is_logged_not_raised(self):
        # A queued task can outlive a hard-deleted account.
        send_guardian_registration_notice(str(uuid4()))
        self.assertEqual(len(mail.outbox), 0)

    def test_a_malformed_id_is_logged_not_raised(self):
        # The UUIDField raises ValidationError (not DoesNotExist) on garbage.
        send_guardian_registration_notice('not-a-uuid')
        self.assertEqual(len(mail.outbox), 0)
