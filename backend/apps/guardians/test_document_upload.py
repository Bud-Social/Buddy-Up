"""Guardian document uploads are guardian-only and really type-checked."""

from io import BytesIO

from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import TestCase, override_settings
from PIL import Image
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.guardians.models import GuardianLink
from apps.profiles.models import Profile


def make_user(email, username, *, is_adult=True):
    user = User.objects.create_user(
        email=email, password='TestPass123!', is_adult=is_adult)
    Profile.objects.create(user=user, username=username, display_name=username.title())
    return user


def png_upload(name='id.png'):
    buffer = BytesIO()
    Image.new('RGB', (8, 8), 'white').save(buffer, 'PNG')
    return SimpleUploadedFile(name, buffer.getvalue(), content_type='image/png')


@override_settings(MEDIA_ROOT='/tmp/guardian-test-media')
class GuardianDocumentUploadTests(TestCase):
    def setUp(self):
        self.guardian = make_user('upload-guardian@example.com', 'uploadguardian')
        self.teen = make_user('upload-teen@example.com', 'uploadteen', is_adult=False)
        self.link = GuardianLink.objects.create(
            guardian=self.guardian, teen=self.teen, status='active',
            invite_email=self.guardian.email,
        )
        self.url = f'/api/v1/guardians/links/{self.link.id}/verification/documents/'
        self.client = APIClient()

    def test_the_guardian_uploads_a_document(self):
        self.client.force_authenticate(user=self.guardian)
        res = self.client.post(self.url, {'file': png_upload()}, format='multipart')
        self.assertEqual(res.status_code, 201, res.content)
        self.assertIn('/media/guardians/verification/', res.json()['data']['url'])

    def test_the_teen_cannot_upload(self):
        self.client.force_authenticate(user=self.teen)
        res = self.client.post(self.url, {'file': png_upload()}, format='multipart')
        self.assertEqual(res.status_code, 404)

    def test_a_disguised_file_is_refused(self):
        self.client.force_authenticate(user=self.guardian)
        fake = SimpleUploadedFile('id.png', b'not really an image', content_type='image/png')
        res = self.client.post(self.url, {'file': fake}, format='multipart')
        self.assertEqual(res.status_code, 400)

    def test_an_anonymous_caller_is_refused(self):
        res = APIClient().post(self.url, {'file': png_upload()}, format='multipart')
        self.assertEqual(res.status_code, 401)
