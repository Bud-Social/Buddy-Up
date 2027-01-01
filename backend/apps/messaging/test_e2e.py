"""Tests for E2E public-key registration/retrieval and envelope flagging.

The server must NEVER decrypt: it stores the opaque ciphertext envelope and
only flips is_encrypted based on the envelope prefix.
"""

from django.test import TestCase
from rest_framework.test import APIClient
from rest_framework import status
from rest_framework_simplejwt.tokens import RefreshToken

from apps.messaging.models import Conversation, E2EKey, Message
from apps.accounts.models import User
from apps.profiles.models import Profile


class E2EKeyTests(TestCase):
    def setUp(self):
        def user_with(username):
            u = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
            p = Profile.objects.create(user=u, username=username, display_name=username.title())
            return u, p

        self.alice_u, self.alice = user_with('e2e-alice')
        self.bob_u, self.bob = user_with('e2e-bob')

        def client_for(profile):
            c = APIClient()
            refresh = RefreshToken.for_user(profile.user)
            c.credentials(HTTP_AUTHORIZATION=f'Bearer {refresh.access_token}')
            return c

        self.alice_c = client_for(self.alice)
        self.bob_c = client_for(self.bob)

        self.conv = Conversation.objects.create(is_group=False, origin='direct')
        self.conv.participants.add(self.alice, self.bob)

    def _url(self, name, **kwargs):
        from django.urls import reverse
        return reverse('messaging:' + name, kwargs=kwargs)

    def test_register_and_fetch_public_key(self):
        r = self.alice_c.post(self._url('e2e_key_register'),
                             {'key_id': 'alice-key-1', 'public_key': 'QUJDREVGR0g='}, format='json')
        self.assertEqual(r.status_code, status.HTTP_200_OK)
        # Bob fetches Alice's key.
        r2 = self.bob_c.get(self._url('e2e_key_by_username', username='e2e-alice'))
        self.assertEqual(r2.status_code, status.HTTP_200_OK)
        self.assertEqual(r2.data['data']['key_id'], 'alice-key-1')
        self.assertEqual(r2.data['data']['public_key'], 'QUJDREVGR0g=')

    def test_register_is_idempotent_per_profile(self):
        self.alice_c.post(self._url('e2e_key_register'),
                          {'key_id': 'k1', 'public_key': 'AAA='}, format='json')
        self.alice_c.post(self._url('e2e_key_register'),
                          {'key_id': 'k2', 'public_key': 'BBB='}, format='json')
        # One key per profile (update_or_create), latest wins.
        self.assertEqual(E2EKey.objects.filter(profile=self.alice).count(), 1)
        key = E2EKey.objects.get(profile=self.alice)
        self.assertEqual(key.key_id, 'k2')

    def test_missing_key_returns_404(self):
        r = self.bob_c.get(self._url('e2e_key_by_username', username='e2e-bob'))
        self.assertEqual(r.status_code, status.HTTP_404_NOT_FOUND)

    def test_conversation_keys_returns_members(self):
        self.alice_c.post(self._url('e2e_key_register'),
                          {'key_id': 'ka', 'public_key': 'AAAA='}, format='json')
        self.bob_c.post(self._url('e2e_key_register'),
                        {'key_id': 'kb', 'public_key': 'BBBB='}, format='json')
        r = self.alice_c.get(self._url('conversation_keys', conversation_id=str(self.conv.id)))
        self.assertEqual(r.status_code, status.HTTP_200_OK)
        keys = {k['username']: k['key_id'] for k in r.data['data']['keys']}
        self.assertEqual(keys, {'e2e-alice': 'ka', 'e2e-bob': 'kb'})

    def test_envelope_body_is_flagged_and_not_decrypted(self):
        envelope = 'e2e:v2:alice-key-1:AAAAAAAAAAAAAAAAAAAAAAAAAAA'
        r = self.bob_c.post(
            self._url('messages', conversation_id=str(self.conv.id)),
            {'body': envelope, 'message_type': 'text'}, format='json',
        )
        self.assertEqual(r.status_code, status.HTTP_201_CREATED)
        msg = Message.objects.get(id=r.data['data']['id'])
        # Server stores the ciphertext verbatim and flags it; it does NOT decrypt.
        self.assertTrue(msg.is_encrypted)
        self.assertEqual(msg.body, envelope)
        # Serialized output carries the flag and the opaque body.
        self.assertTrue(r.data['data']['is_encrypted'])
        self.assertEqual(r.data['data']['body'], envelope)

    def test_plaintext_body_not_flagged(self):
        r = self.bob_c.post(
            self._url('messages', conversation_id=str(self.conv.id)),
            {'body': 'hello there', 'message_type': 'text'}, format='json',
        )
        self.assertEqual(r.status_code, status.HTTP_201_CREATED)
        self.assertFalse(r.data['data']['is_encrypted'])
