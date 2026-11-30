from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import SimpleTestCase

from common.upload_security import inspect_upload


class UploadSecurityTests(SimpleTestCase):
    def test_rejects_a_renamed_executable(self):
        upload = SimpleUploadedFile('photo.png', b'MZ' + b'unsafe')
        safe, reason, _ = inspect_upload(upload, {'.png'})
        self.assertFalse(safe)
        self.assertIn('declared type', reason)

    def test_rejects_the_eicar_test_signature_with_a_reason(self):
        upload = SimpleUploadedFile('document.pdf', b'EICAR-STANDARD-ANTIVIRUS-TEST-FILE')
        safe, reason, _ = inspect_upload(upload, {'.pdf'})
        self.assertFalse(safe)
        self.assertIn('antivirus', reason.lower())

    def test_accepts_a_matching_png_signature(self):
        upload = SimpleUploadedFile('photo.png', b'\x89PNG\r\n\x1a\n' + b'payload')
        safe, reason, payload = inspect_upload(upload, {'.png'})
        self.assertTrue(safe, reason)
        self.assertTrue(payload.startswith(b'\x89PNG'))
