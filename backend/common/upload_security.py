"""Small, dependency-light upload safety gate.

Every upload is checked before it reaches storage.  Signature checks catch
renamed executables and malformed files; the EICAR test string is rejected in
all environments.  Production can enable a free ClamAV/clamdscan scanner by
setting ``UPLOAD_AV_COMMAND`` (for example ``clamdscan --no-summary``).
"""

import os
import shutil
import subprocess
import tempfile

from .utils import validate_file_signature


def inspect_upload(upload, allowed_extensions, max_bytes=50 * 1024 * 1024):
    """Return ``(safe, reason, bytes)`` without consuming the upload cursor."""
    name = str(getattr(upload, 'name', '') or '')
    extension = os.path.splitext(name)[1].lower()
    if extension not in allowed_extensions:
        return False, f'Unsupported file type: {extension or "missing extension"}.', b''

    size = getattr(upload, 'size', None)
    if size is not None and size > max_bytes:
        return False, f'File is larger than {max_bytes // (1024 * 1024)} MB.', b''

    upload.seek(0)
    payload = upload.read(max_bytes + 1)
    upload.seek(0)
    if len(payload) > max_bytes:
        return False, f'File is larger than {max_bytes // (1024 * 1024)} MB.', b''
    if b'EICAR-STANDARD-ANTIVIRUS-TEST-FILE' in payload:
        return False, 'File was flagged by the antivirus safety check (EICAR test signature).', b''
    if not validate_file_signature(payload, extension):
        return False, 'File contents do not match its declared type.', b''

    scanner = os.environ.get('UPLOAD_AV_COMMAND', '').strip()
    if scanner:
        executable = shutil.which(scanner.split()[0])
        if not executable:
            if os.environ.get('UPLOAD_REQUIRE_AV_SCAN', '').lower() in {'1', 'true', 'yes'}:
                return False, 'File could not be scanned because the antivirus scanner is unavailable.', b''
        else:
            with tempfile.NamedTemporaryFile(suffix=extension) as temp:
                temp.write(payload)
                temp.flush()
                command = scanner.split() + [temp.name]
                result = subprocess.run(command, capture_output=True, text=True, timeout=30, check=False)
                if result.returncode != 0:
                    return False, 'File was flagged by the antivirus safety check.', b''
    return True, '', payload
