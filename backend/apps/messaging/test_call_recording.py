"""Call-session LiveKit egress recording endpoints."""
from unittest import mock

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.messaging.models import CallParticipant, CallSession, Conversation
from apps.profiles.models import Profile


def _make(email, username):
    user = User.objects.create_user(email=email, password='TestPass123!')
    profile = Profile.objects.create(user=user, username=username, display_name=username)
    return user, profile


class CallRecordingTests(TestCase):
    def setUp(self):
        self.alice_user, self.alice = _make('rec-alice@example.com', 'recalice')
        self.bob_user, self.bob = _make('rec-bob@example.com', 'recbob')
        self.eve_user, self.eve = _make('rec-eve@example.com', 'receve')

        self.conv = Conversation.objects.create(is_group=True, group_name='Call Rec')
        self.conv.participants.add(self.alice, self.bob, self.eve)
        self.session = CallSession.objects.create(
            conversation=self.conv, initiated_by=self.alice, call_type='video',
            status='active', room_name=f'convo_{self.conv.id}',
            started_at=timezone.now(),
        )
        CallParticipant.objects.create(session=self.session, profile=self.alice, joined_at=timezone.now())
        CallParticipant.objects.create(session=self.session, profile=self.bob, joined_at=timezone.now())

        self.client_alice = APIClient()
        self.client_alice.force_authenticate(self.alice_user)
        self.client_bob = APIClient()
        self.client_bob.force_authenticate(self.bob_user)
        self.client_eve = APIClient()
        self.client_eve.force_authenticate(self.eve_user)
        self.url = f'/api/v1/messaging/calls/session/{self.session.id}/recording/'

    def _fake_start(self):
        def _start(session, room_name=None):
            CallSession.objects.filter(pk=session.pk).update(
                egress_id='egress-42', recording_status='recording',
                recording_key=f'calls/{session.pk}.mp4',
            )
            return 'egress-42'
        return _start

    def _fake_stop(self):
        def _stop(session, egress_id=None):
            CallSession.objects.filter(pk=session.pk).update(recording_status='ready')
            return 'https://signed.example/calls/rec.mp4'
        return _stop

    def test_get_before_recording(self):
        resp = self.client_alice.get(self.url)
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(resp.data['data']['status'], 'not_recorded')
        self.assertEqual(resp.data['data']['recording_url'], '')

    def test_start_by_initiator_then_stop_by_participant_and_get_url(self):
        with mock.patch('apps.messaging.recording.start_call_egress', side_effect=self._fake_start()), \
                mock.patch('apps.messaging.recording.generate_presigned_url', return_value='https://signed.example/rec.mp4'):
            # The view looks the helper up on the recording module.
            resp = self.client_alice.post(self.url, {'action': 'start'}, format='json')
            self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
            self.assertEqual(resp.data['data']['status'], 'recording')
            self.assertEqual(resp.data['data']['egress_id'], 'egress-42')

            with mock.patch('apps.messaging.recording.stop_call_egress', side_effect=self._fake_stop()):
                resp = self.client_bob.post(self.url, {'action': 'stop'}, format='json')
                self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
                self.assertEqual(resp.data['data']['status'], 'ready')
                self.assertEqual(resp.data['data']['recording_url'], 'https://signed.example/rec.mp4')

            resp = self.client_alice.get(self.url)
            self.assertEqual(resp.data['data']['recording_status'], 'ready')
            self.assertEqual(resp.data['data']['recording_url'], 'https://signed.example/rec.mp4')

    def test_start_restricted_to_initiator_or_first_participant(self):
        with mock.patch('apps.messaging.recording.start_call_egress', side_effect=self._fake_start()):
            resp = self.client_bob.post(self.url, {'action': 'start'}, format='json')
            self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN)

    def test_non_participant_forbidden(self):
        resp = self.client_eve.get(self.url)
        self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN)
        resp = self.client_eve.post(self.url, {'action': 'stop'}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN)

    def test_invalid_action_rejected(self):
        resp = self.client_alice.post(self.url, {'action': 'pause'}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)

    def test_first_participant_can_start_when_no_initiator(self):
        self.session.initiated_by = None
        self.session.save(update_fields=['initiated_by'])
        with mock.patch('apps.messaging.recording.start_call_egress', side_effect=self._fake_start()):
            resp = self.client_alice.post(self.url, {'action': 'start'}, format='json')
            self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)

    def test_delete_leave_flow_stops_recording_best_effort(self):
        CallSession.objects.filter(pk=self.session.pk).update(
            egress_id='egress-42', recording_status='recording',
            recording_key=f'calls/{self.session.pk}.mp4',
        )
        session_url = f'/api/v1/messaging/conversations/{self.conv.id}/calls/session/'
        with mock.patch('apps.messaging.recording.stop_call_egress', side_effect=self._fake_stop()) as stop:
            resp = self.client_alice.delete(session_url)
            self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
            self.assertTrue(resp.data['data']['ended'])
            stop.assert_called_once()
        self.session.refresh_from_db()
        self.assertEqual(self.session.recording_status, 'ready')
        self.assertEqual(self.session.status, 'ended')
