"""Encryption at rest for claimant details and complaint evidence.

The key comes from RIGHTS_PII_KEY (a Fernet key). When it is not set, a key
file is created once next to the database under private/ with 0600
permissions. Keep that key out of database backups: the admin database
download then contains only ciphertext for claimant data.
"""
from __future__ import annotations

import hashlib
import hmac
import json
import os
from pathlib import Path
from typing import Optional

from cryptography.fernet import Fernet, InvalidToken

_fernet: Optional[Fernet] = None


def private_dir() -> Path:
    base = Path(os.getenv("RIGHTS_PRIVATE_DIR") or (Path(os.getenv("DB_PATH", "bhaktidhara.db")).resolve().parent / "private"))
    base.mkdir(parents=True, exist_ok=True)
    try:
        os.chmod(base, 0o700)
    except OSError:
        pass
    return base


def _load_key() -> bytes:
    env = os.getenv("RIGHTS_PII_KEY", "").strip()
    if env:
        return env.encode()
    path = private_dir() / "rights_pii.key"
    if not path.exists():
        path.write_bytes(Fernet.generate_key())
        os.chmod(path, 0o600)
    return path.read_bytes().strip()


def fernet() -> Fernet:
    global _fernet
    if _fernet is None:
        _fernet = Fernet(_load_key())
    return _fernet


def reset_for_tests() -> None:
    global _fernet
    _fernet = None


def encrypt_json(value) -> str:
    return fernet().encrypt(json.dumps(value, ensure_ascii=False).encode("utf-8")).decode("ascii")


def decrypt_json(token: str):
    try:
        return json.loads(fernet().decrypt(token.encode("ascii")).decode("utf-8"))
    except (InvalidToken, ValueError):
        return None


def encrypt_bytes(data: bytes) -> bytes:
    return fernet().encrypt(data)


def decrypt_bytes(data: bytes) -> bytes:
    return fernet().decrypt(data)


def keyed_hash(value: str) -> str:
    """Stable pseudonym for rate limiting and duplicate detection (no raw IPs stored)."""
    return hmac.new(_load_key(), value.encode("utf-8"), hashlib.sha256).hexdigest()[:32]
