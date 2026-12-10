"""Comms regression tests: web->Flutter ringing, voice/video switch,
add-buddy aliases, and messages endpoints after a call with egress data.

Payloads are shaped exactly as the web/Flutter clients send them.
"""
import asyncio
from unittest import mock

from django.test import TestCase, TransactionTestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.messaging.models import (
    CallLog, CallParticipant, CallSession, Conversation, Message,
)
from apps.profiles.models import BuddyRelationship, Profile


class _FakeChannelLayer:
    def __init__(self):
        self.sent = []  # list of (group, message)

    async def group_send(self, group, message):
        self.sent.append((group, message))

    def payloads(self, group=None, type_=None):
        out = []
        for g, msg in self.sent:
            if group is not None and g != group:
                continue
            data = msg.get('data') if isinstance(msg, dict) else None
            if type_ is not None:
                if not isinstance(data, dict) or data.get('type') != type_:
                    continue
            out.append((g, msg))
        return out


def _make(username):
    user = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
    profile = Profile.objects.create(
        user=user, username=username, display_name=username.title(),
        avatar_url='https://example.com/avatar.png',
    )
    client = APIClient()
    client.force_authenticate(user)
    return user, profile, client


class IncomingCallRingTests(TestCase):
    def setUp(self):
        self.alice_user, self.alice, self.client_alice = _make('ring-alice')
        self.bob_user, self.bob, self.client_bob = _make('ring-bob')
        self.conv = Conversation.objects.create(is_group=False)
        self.conv.participants.add(self.alice, self.bob)
        self.session_url = f'/api/v1/messaging/conversations/{self.conv.id}/calls/session/'

    def test_session_create_rings_other_participant_on_canonical_user_group(self):
        fake = _FakeChannelLayer()
        with mock.patch('channels.layers.get_channel_layer', return_value=fake):
            resp = self.client_alice.post(self.session_url, {'call_type': 'video'}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        # Session id is present for both clients (web + Flutter read data.session_id).
        self.assertTrue(resp.data['data']['session_id'])

        bob_group = f'user_{self.bob.user_id}'
        # Profile pk form must resolve to the same group (pk == user_id here).
        self.assertEqual(bob_group, f'user_{self.bob.pk}')
        rings = fake.payloads(group=bob_group, type_='incoming_call')
        self.assertEqual(len(rings), 1, fake.sent)
        payload = rings[0][1]['data']
        self.assertEqual(payload['conversation_id'], str(self.conv.id))
        self.assertEqual(payload['session_id'], resp.data['data']['session_id'])
        self.assertEqual(payload['call_type'], 'video')
        self.assertEqual(payload['from_user_id'], str(self.alice.user_id))
        self.assertEqual(payload['from_display_name'], self.alice.display_name)
        self.assertEqual(payload['from_avatar_url'], self.alice.avatar_url)
        # Caller is not rung.
        self.assertEqual(fake.payloads(group=f'user_{self.alice.user_id}', type_='incoming_call'), [])

    def test_session_create_also_pushes_to_callee_devices(self):
        # Backgrounded/killed callees have no live socket — the ring must
        # also go out as a device push (FCM via create_notification).
        fake = _FakeChannelLayer()
        with mock.patch('channels.layers.get_channel_layer', return_value=fake), \
                mock.patch('apps.notifications.tasks.create_notification') as notify:
            resp = self.client_alice.post(self.session_url, {'call_type': 'audio'}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        notify.delay.assert_called_once()
        args, kwargs = notify.delay.call_args
        self.assertEqual(args[0], str(self.bob.user_id))
        self.assertEqual(args[1], 'incoming_call')
        metadata = args[4]
        self.assertEqual(metadata['conversation_id'], str(self.conv.id))
        self.assertEqual(metadata['session_id'], resp.data['data']['session_id'])
        self.assertEqual(metadata['from_display_name'], self.alice.display_name)
        self.assertEqual(
            kwargs.get('dedupe_key'),
            f"incoming_call:{resp.data['data']['session_id']}:{self.bob.user_id}",
        )

    def test_session_create_and_join_and_get_all_carry_session_id(self):
        r1 = self.client_alice.post(self.session_url, {'call_type': 'audio'}, format='json')
        self.assertEqual(r1.status_code, status.HTTP_200_OK)
        sid = r1.data['data']['session_id']
        self.assertTrue(sid)
        r2 = self.client_bob.post(self.session_url, {'call_type': 'audio'}, format='json')
        self.assertEqual(r2.data['data']['session_id'], sid)
        r3 = self.client_bob.get(self.session_url)
        self.assertEqual(r3.data['data']['session_id'], sid)


class UserConsumerCanonicalGroupTests(TransactionTestCase):
    """Flutter joins ws/user/<id>/ with its auth user id; the id form it
    sends (profile pk, upper-case UUID, ...) must land in the same group
    the REST notify path sends to: user_<auth user uuid>."""

    def setUp(self):
        self.user, self.profile, _ = _make('ring-carol')
        from rest_framework_simplejwt.tokens import RefreshToken
        self.token = str(RefreshToken.for_user(self.user).access_token)

    def _connect(self, path_id):
        from channels.testing import WebsocketCommunicator
        from channels.auth import AuthMiddlewareStack
        from channels.routing import URLRouter
        from apps.messaging.routing import websocket_urlpatterns
        from config.origin import native_friendly_origin_validator

        app = native_friendly_origin_validator(AuthMiddlewareStack(URLRouter(websocket_urlpatterns)))

        async def drive():
            communicator = WebsocketCommunicator(
                app, f'/ws/user/{path_id}/', subprotocols=['bearer', self.token],
            )
            accepted, _sub = await communicator.connect()
            close_codes = []
            try:
                while True:
                    msg = await communicator.receive_output(timeout=1)
                    if msg['type'] == 'websocket.close':
                        close_codes.append(msg.get('code'))
            except asyncio.TimeoutError:
                pass
            # No explicit disconnect: leaving the communicator to the event
            # loop teardown is the pattern the handshake tests use (an
            # explicit disconnect after the timeout loop cancels).
            return accepted, close_codes

        return asyncio.run(drive())

    def test_user_socket_accepts_uppercase_uuid_form(self):
        accepted, close_codes = self._connect(str(self.user.id).upper())
        self.assertTrue(accepted)
        self.assertNotIn(4001, close_codes)

    def test_user_socket_accepts_profile_pk_form(self):
        accepted, close_codes = self._connect(str(self.profile.pk))
        self.assertTrue(accepted)
        self.assertNotIn(4001, close_codes)


class CallSwitchBroadcastTests(TestCase):
    def setUp(self):
        self.alice_user, self.alice, self.client_alice = _make('switch-alice')
        self.bob_user, self.bob, self.client_bob = _make('switch-bob')
        self.conv = Conversation.objects.create(is_group=False)
        self.conv.participants.add(self.alice, self.bob)
        self.session_url = f'/api/v1/messaging/conversations/{self.conv.id}/calls/session/'
        self.switch_url = f'{self.session_url}switch/'
        self.client_alice.post(self.session_url, {'call_type': 'audio'}, format='json')
        self.client_bob.post(self.session_url, {'call_type': 'audio'}, format='json')

    def _switch_payloads(self, fake):
        """(group, data) for every broadcast payload on switch channels."""
        out = []
        for group, msg in fake.sent:
            data = msg.get('data') if isinstance(msg, dict) else None
            if isinstance(data, dict) and data.get('type') in (
                'call_switch_response', 'call_switched_to_video',
            ):
                out.append((group, data))
        return out

    def test_accept_broadcasts_to_conversation_group_and_every_user_group(self):
        fake = _FakeChannelLayer()
        with mock.patch('channels.layers.get_channel_layer', return_value=fake):
            resp = self.client_bob.post(self.switch_url, {'accept': True}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(resp.data['data']['call_type'], 'video')
        self.assertTrue(resp.data['data']['session_id'])
        session = CallSession.objects.get(conversation=self.conv)
        self.assertEqual(session.call_type, 'video')

        sent = self._switch_payloads(fake)
        convo_group = f'conversation_{self.conv.id}'
        alice_group = f'user_{self.alice.user_id}'
        bob_group = f'user_{self.bob.user_id}'
        for group in (convo_group, alice_group, bob_group):
            payloads = [d for g, d in sent if g == group]
            self.assertTrue(payloads, f'no switch broadcast to {group}: {sent}')
            accepted_payloads = [
                d for d in payloads
                if d.get('accepted') is True or (d.get('data') or {}).get('accepted') is True
            ]
            self.assertTrue(accepted_payloads, f'no accepted switch payload to {group}')
            self.assertTrue(
                any(d.get('type') == 'call_switched_to_video' for d in payloads),
                f'no call_switched_to_video to {group}',
            )

    def test_accepted_alias_shape_also_switches(self):
        fake = _FakeChannelLayer()
        with mock.patch('channels.layers.get_channel_layer', return_value=fake):
            resp = self.client_bob.post(self.switch_url, {'accepted': True}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(resp.data['data']['call_type'], 'video')
        self.assertEqual(CallSession.objects.get(conversation=self.conv).call_type, 'video')
        self.assertTrue(self._switch_payloads(fake))

    def test_decline_broadcasts_response_and_keeps_voice(self):
        fake = _FakeChannelLayer()
        with mock.patch('channels.layers.get_channel_layer', return_value=fake):
            resp = self.client_bob.post(self.switch_url, {'accept': False}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(resp.data['data']['call_type'], 'audio')
        self.assertEqual(CallSession.objects.get(conversation=self.conv).call_type, 'audio')
        sent = self._switch_payloads(fake)
        convo_group = f'conversation_{self.conv.id}'
        declined = [
            d for g, d in sent if g == convo_group and d.get('data', {}).get('accepted') is False
        ]
        self.assertTrue(declined, sent)
        self.assertTrue(
            any(g == f'user_{self.alice.user_id}' for g, _ in sent),
            f'decline not pushed to requester user group: {sent}',
        )


class AddBuddyAliasTests(TestCase):
    def setUp(self):
        self.alice_user, self.alice, self.client_alice = _make('add-alice')
        self.bob_user, self.bob, self.client_bob = _make('add-bob')
        self.eve_user, self.eve, self.client_eve = _make('add-eve')
        BuddyRelationship.objects.create(
            from_user=self.alice, to_user=self.eve, status='confirmed',
        )

    def _live_call(self):
        conv = Conversation.objects.create(is_group=False)
        conv.participants.add(self.alice, self.bob)
        url = f'/api/v1/messaging/conversations/{conv.id}/calls/session/'
        self.client_alice.post(url, {'call_type': 'audio'}, format='json')
        self.client_bob.post(url, {'call_type': 'audio'}, format='json')
        return conv, url

    def test_add_buddy_accepts_all_client_alias_fields(self):
        for field in ('buddy_user_id', 'user_id', 'buddy_id'):
            with self.subTest(field=field):
                conv, url = self._live_call()
                fake = _FakeChannelLayer()
                with mock.patch('channels.layers.get_channel_layer', return_value=fake):
                    resp = self.client_alice.post(
                        url + 'add/', {field: str(self.eve.user_id)}, format='json',
                    )
                self.assertEqual(resp.status_code, status.HTTP_201_CREATED, resp.data)
                self.assertTrue(resp.data['data']['session_id'])
                rings = [
                    (g, m) for g, m in fake.sent
                    if g == f'user_{self.eve.user_id}'
                    and isinstance(m.get('data'), dict)
                    and m['data'].get('type') == 'incoming_call'
                ]
                self.assertEqual(len(rings), 1, fake.sent)
                self.assertEqual(rings[0][1]['data']['session_id'], resp.data['data']['session_id'])
                self.assertEqual(rings[0][1]['data']['conversation_id'], str(conv.id))

    def test_add_buddy_alias_still_requires_confirmed_buddy(self):
        conv, url = self._live_call()
        mallory_user, mallory, _ = _make('add-mallory')
        resp = self.client_alice.post(
            url + 'add/', {'user_id': str(mallory.user_id)}, format='json',
        )
        self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN)


class MessagesAfterCallTests(TestCase):
    """Conversations list + call history must not 500 once a call session
    (with participants + egress/recording fields) and its log rows exist."""

    def setUp(self):
        self.alice_user, self.alice, self.client_alice = _make('after-alice')
        self.bob_user, self.bob, self.client_bob = _make('after-bob')
        self.conv = Conversation.objects.create(is_group=False)
        self.conv.participants.add(self.alice, self.bob)
        self.conv.call_in_progress = True
        self.conv.save(update_fields=['call_in_progress'])

        ended_at = timezone.now()
        self.session = CallSession.objects.create(
            conversation=self.conv, initiated_by=self.alice, call_type='video',
            status='ended', room_name=f'convo_{self.conv.id}',
            started_at=ended_at, ended_at=ended_at,
            egress_id='egress-99', recording_status='ready',
            recording_key=f'calls/{self.conv.id}.mp4',
        )
        CallParticipant.objects.create(
            session=self.session, profile=self.alice,
            joined_at=ended_at, left_at=ended_at,
        )
        CallParticipant.objects.create(
            session=self.session, profile=self.bob,
            joined_at=ended_at, left_at=ended_at,
        )
        CallLog.objects.create(
            conversation=self.conv, caller=self.alice, callee=self.bob,
            call_type='video', status='answered', duration_seconds=65,
            ended_at=ended_at,
        )
        Message.objects.create(
            conversation=self.conv, sender=self.alice, message_type='event',
            body='Video call · 1:05',
            metadata={'call': {
                'call_type': 'video', 'duration_seconds': 65,
                'status': 'answered', 'session_id': str(self.session.id),
            }},
        )
        Message.objects.create(conversation=self.conv, sender=self.bob, body='hi')

    def test_conversations_list_no_500_after_call(self):
        resp = self.client_alice.get('/api/v1/messaging/conversations/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        ids = [c['id'] for c in resp.data['data']]
        self.assertIn(str(self.conv.id), ids)

    def test_call_history_no_500_after_call(self):
        resp = self.client_alice.get('/api/v1/messaging/calls/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertEqual(len(resp.data['data']), 1)
        entry = resp.data['data'][0]
        self.assertEqual(entry['call_type'], 'video')
        self.assertEqual(entry['duration_seconds'], 65)

    def test_conversation_calls_and_messages_no_500_after_call(self):
        calls = self.client_alice.get(f'/api/v1/messaging/conversations/{self.conv.id}/calls/')
        self.assertEqual(calls.status_code, status.HTTP_200_OK, calls.data)
        messages = self.client_alice.get(
            f'/api/v1/messaging/conversations/{self.conv.id}/messages/',
        )
        self.assertEqual(messages.status_code, status.HTTP_200_OK, messages.data)
        detail = self.client_alice.get(f'/api/v1/messaging/conversations/{self.conv.id}/')
        self.assertEqual(detail.status_code, status.HTTP_200_OK, detail.data)

    def test_call_history_with_active_session_no_500(self):
        # History annotates active_call from a .only() session query.
        CallSession.objects.create(
            conversation=self.conv, initiated_by=self.bob, call_type='video',
            status='active', room_name=f'convo_{self.conv.id}',
            started_at=timezone.now(),
            egress_id='egress-active', recording_status='recording',
            recording_key='calls/active.mp4',
        )
        resp = self.client_alice.get('/api/v1/messaging/calls/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertIsNotNone(resp.data['data'][0]['active_call'])
        self.assertEqual(resp.data['data'][0]['active_call']['call_type'], 'video')

    def test_hangup_with_recording_session_then_lists_no_500(self):
        session_url = f'/api/v1/messaging/conversations/{self.conv.id}/calls/session/'
        active = CallSession.objects.create(
            conversation=self.conv, initiated_by=self.alice, call_type='video',
            status='active', room_name=f'convo_{self.conv.id}',
            started_at=timezone.now(),
            egress_id='egress-hangup', recording_status='recording',
            recording_key='calls/hangup.mp4',
        )
        CallParticipant.objects.create(session=active, profile=self.alice, joined_at=timezone.now())
        CallParticipant.objects.create(session=active, profile=self.bob, joined_at=timezone.now())
        with mock.patch('apps.messaging.recording.stop_call_egress', return_value='http://x/y.mp4'):
            resp = self.client_alice.delete(session_url)
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        for url in (
            '/api/v1/messaging/conversations/',
            '/api/v1/messaging/calls/',
            f'/api/v1/messaging/conversations/{self.conv.id}/messages/',
            f'/api/v1/messaging/conversations/{self.conv.id}/calls/',
        ):
            listed = self.client_alice.get(url)
            self.assertEqual(listed.status_code, status.HTTP_200_OK, (url, listed.data))

    def test_conversations_list_variants_and_other_side_no_500(self):
        for url in (
            '/api/v1/messaging/conversations/?kind=main',
            '/api/v1/messaging/conversations/?kind=buddy',
            '/api/v1/messaging/conversations/?kind=communities',
            '/api/v1/messaging/conversations/?archived=true',
        ):
            resp = self.client_alice.get(url)
            self.assertEqual(resp.status_code, status.HTTP_200_OK, (url, resp.data))
        # The far side of the same ended call sees the same surfaces cleanly.
        resp = self.client_bob.get('/api/v1/messaging/conversations/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        resp = self.client_bob.get('/api/v1/messaging/calls/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        self.assertFalse(resp.data['data'][0]['is_outgoing'])

    def test_group_call_history_label_no_500(self):
        eve_user, eve, _ = _make('after-eve')
        group = Conversation.objects.create(is_group=True, group_name='Crew')
        group.participants.add(self.alice, self.bob, eve)
        CallLog.objects.create(
            conversation=group, caller=self.alice, callee=self.bob,
            call_type='audio', status='missed', duration_seconds=0,
            ended_at=timezone.now(),
        )
        resp = self.client_alice.get('/api/v1/messaging/calls/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
        labels = {e['conversation_label'] for e in resp.data['data']}
        self.assertIn('Crew', labels)

    def test_active_session_with_egress_fields_no_500(self):
        active = CallSession.objects.create(
            conversation=self.conv, initiated_by=self.alice, call_type='audio',
            status='active', room_name=f'convo_{self.conv.id}',
            started_at=timezone.now(),
            egress_id='egress-live', recording_status='recording',
            recording_key='calls/live.mp4',
        )
        CallParticipant.objects.create(session=active, profile=self.alice, joined_at=timezone.now())
        with mock.patch('apps.messaging.recording.generate_presigned_url', return_value=''):
            resp = self.client_alice.get(
                f'/api/v1/messaging/conversations/{self.conv.id}/calls/session/',
            )
            self.assertEqual(resp.status_code, status.HTTP_200_OK, resp.data)
            self.assertEqual(resp.data['data']['session_id'], str(active.id))
            rec = self.client_alice.get(f'/api/v1/messaging/calls/session/{active.id}/recording/')
            self.assertEqual(rec.status_code, status.HTTP_200_OK, rec.data)
            self.assertEqual(rec.data['data']['egress_id'], 'egress-live')
