#!/usr/bin/env python3
"""Pair one connected debug Android phone with the local Atelýam SMS API.

The key is generated for this phone, stored as a hash in PostgreSQL, copied
to Android app-private storage over ADB, and never embedded in the APK.
"""

import base64
import hashlib
import os
from pathlib import Path
import secrets
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[3]
PACKAGE = "com.gurbanov.tous"
REMOTE = "/data/local/tmp/atelyam_sms_device_token"


def run(args, *, cwd=None, input_text=None):
    return subprocess.run(
        args,
        cwd=cwd,
        input=input_text,
        text=True,
        capture_output=True,
        check=True,
    )


def database(sql):
    return run(
        ["docker", "compose", "exec", "-T", "db", "sh", "-lc",
         'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 -At'],
        cwd=ROOT,
        input_text=sql,
    ).stdout.strip()


def main():
    token = base64.urlsafe_b64encode(secrets.token_bytes(32)).rstrip(b"=").decode()
    token_hash = hashlib.sha256(token.encode()).hexdigest()
    temporary = None
    token_id = None
    try:
        with tempfile.NamedTemporaryFile(mode="w", prefix="atelyam_sms_", delete=False) as file:
            os.chmod(file.name, 0o600)
            file.write(token)
            temporary = file.name

        token_id = database(
            "INSERT INTO atelyam_sms_device_tokens(label,actor_user_id,token_hash) "
            "SELECT 'ATELYAM OTP Android',id,decode('" + token_hash + "','hex') "
            "FROM auth_user WHERE is_superuser AND is_staff AND is_active "
            "ORDER BY id LIMIT 1 RETURNING id;"
        )
        if not token_id:
            raise RuntimeError("Aktif süper yönetici hesabı bulunamadı.")

        run(["adb", "push", temporary, REMOTE])
        run(["adb", "shell", "run-as", PACKAGE, "cp", REMOTE,
             "files/atelyam_sms_device_token"])
        run(["adb", "shell", "run-as", PACKAGE, "chmod", "600",
             "files/atelyam_sms_device_token"])
        print("ATELYAM OTP cihaz anahtarı bu telefona kuruldu.")
    except Exception:
        if token_id:
            database("UPDATE atelyam_sms_device_tokens SET revoked_at=now() "
                     "WHERE id=" + token_id + ";")
        raise
    finally:
        if temporary:
            Path(temporary).unlink(missing_ok=True)
        run(["adb", "shell", "rm", "-f", REMOTE])


if __name__ == "__main__":
    main()
