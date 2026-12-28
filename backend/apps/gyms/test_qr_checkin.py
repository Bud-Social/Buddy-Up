from datetime import timedelta
from unittest.mock import patch

from django.test import TestCase
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.gyms.models import AttendanceRecord, Gym, GymMembership
from apps.gyms.views import _gym_qr_payload, _gym_qr_token, _gym_qr_window
from apps.profiles.models import Profile


class GymQrCheckInTests(TestCase):
    def setUp(self):
        self.owner_user = User.objects.create_user(email='qr-owner@example.com', password='TestPass123!')
        self.owner = Profile.objects.create(user=self.owner_user, username='qr-owner', display_name='Owner')
        self.gym = Gym.objects.create(name='QR Gym', handle='qrgym', category='fitness')
        GymMembership.objects.create(gym=self.gym, member=self.owner, role='owner')

        self.member_user = User.objects.create_user(email='qr-member@example.com', password='TestPass123!')
        self.member = Profile.objects.create(user=self.member_user, username='qr-member', display_name='Member')
        GymMembership.objects.create(gym=self.gym, member=self.member, role='member', subscription_active=True)

        self.member_client = APIClient()
        self.member_client.force_authenticate(self.member_user)
        self.owner_client = APIClient()
        self.owner_client.force_authenticate(self.owner_user)

    def test_token_rotates_by_hour_window(self):
        now = timezone.now().replace(minute=0, second=5, microsecond=0)
        t1 = _gym_qr_token(self.gym.id, _gym_qr_window(now))
        t2 = _gym_qr_token(self.gym.id, _gym_qr_window(now + timedelta(hours=1)))
        self.assertNotEqual(t1, t2)

    def test_owner_can_fetch_qr_payload(self):
        resp = self.owner_client.get('/api/v1/gyms/qrgym/checkin-qr/')
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        data = resp.data['data']
        self.assertEqual(data['gym_handle'], 'qrgym')
        self.assertTrue(data['token'])
        self.assertIn('expires_at', data)

    def test_member_can_check_in_with_valid_token(self):
        payload = _gym_qr_payload(self.gym)
        resp = self.member_client.post('/api/v1/gyms/qrgym/checkin-qr/', {'token': payload['token']}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED)
        self.assertTrue(AttendanceRecord.objects.filter(gym=self.gym, member=self.member, source='qr').exists())

    def test_invalid_token_rejected(self):
        resp = self.member_client.post('/api/v1/gyms/qrgym/checkin-qr/', {'token': 'bad'}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertFalse(AttendanceRecord.objects.filter(gym=self.gym, member=self.member).exists())

    def test_non_member_cannot_check_in(self):
        other = User.objects.create_user(email='qr-outsider@example.com', password='TestPass123!')
        Profile.objects.create(user=other, username='qr-outsider', display_name='Outsider')
        client = APIClient()
        client.force_authenticate(other)
        payload = _gym_qr_payload(self.gym)
        resp = client.post('/api/v1/gyms/qrgym/checkin-qr/', {'token': payload['token']}, format='json')
        self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN)
