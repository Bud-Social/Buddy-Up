"""Small, dependency-light upload safety gate.

Every upload is checked before it reaches storage.  Signature checks catch
renamed executables and malformed files; the EICAR test string is rejected in
all environments. Production can enable a free ClamAV daemon through
``CLAMD_HOST`` (for example ``clamav:3310``), or use ``UPLOAD_AV_COMMAND``
(for example ``clamdscan --no-summary``). Set ``UPLOAD_REQUIRE_AV_SCAN=true``
to fail closed when the configured scanner cannot be reached.
"""

import os
import shutil
import socket
import struct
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

    def _cfg(name):
        """Django setting wins (override_settings in tests, deployment
        config), falling back to the raw environment."""
        from django.conf import settings

        return getattr(settings, name, '') or os.environ.get(name, '')

    def _scan_required():
        return str(_cfg('UPLOAD_REQUIRE_AV_SCAN')).lower() in {'1', 'true', 'yes'}

    clamd_host = str(_cfg('CLAMD_HOST')).strip()
    if clamd_host:
        try:
            host, _, port_text = clamd_host.partition(':')
            port = int(port_text or _cfg('CLAMD_PORT') or '3310')
            with socket.create_connection((host, port), timeout=10) as client:
                client.sendall(b'zINSTREAM\0')
                for offset in range(0, len(payload), 1024 * 1024):
                    chunk = payload[offset:offset + 1024 * 1024]
                    client.sendall(struct.pack('!I', len(chunk)) + chunk)
                client.sendall(struct.pack('!I', 0))
                result = client.recv(4096).decode('utf-8', errors='replace').strip('\0\n ')
            if 'FOUND' in result:
                return False, f'File was flagged by ClamAV: {result}.', b''
            if not result.endswith('OK'):
                raise RuntimeError(result or 'ClamAV returned no result')
        except Exception as exc:  # noqa: BLE001
            if _scan_required():
                return False, f'File could not be scanned by ClamAV: {exc}.', b''

    scanner = str(_cfg('UPLOAD_AV_COMMAND')).strip()
    if scanner:
        executable = shutil.which(scanner.split()[0])
        if not executable:
            if _scan_required():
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
