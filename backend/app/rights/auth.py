"""Named staff accounts for the rights tools.

The shared ADMIN_SECRET can only create or revoke staff accounts. Every rights
action needs a personal token (header X-Rights-Token) so the audit log records
who acted.

    rights_viewer    read inventory, pauses and the case list (claimant details hidden)
    rights_reviewer  + record decisions, links and restoration reviews; see claimant
                       details of cases assigned to them
    rights_admin     + pause/restore, licences, case management, enforcement settings
"""
from __future__ import annotations

import hashlib
import secrets
import sqlite3
from dataclasses import dataclass
from typing import Optional

from app.rights import store

ROLE_RANK = {"rights_viewer": 1, "rights_reviewer": 2, "rights_admin": 3}


@dataclass
class Staff:
    id: int
    name: str
    email: str
    role: str

    @property
    def label(self) -> str:
        return f"{self.name} <{self.email}> ({self.role})"

    def has(self, role: str) -> bool:
        return ROLE_RANK.get(self.role, 0) >= ROLE_RANK[role]


def hash_token(token: str) -> str:
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def create_staff(
    conn: sqlite3.Connection,
    *,
    name: str,
    email: str,
    role: str,
    created_by: str,
    designated_contact: bool = False,
) -> tuple:
    if role not in ROLE_RANK:
        raise ValueError(f"role must be one of {sorted(ROLE_RANK)}")
    if not name.strip() or "@" not in email:
        raise ValueError("name and a valid email are required")
    token = "rt_" + secrets.token_urlsafe(32)
    cur = conn.execute(
        """INSERT INTO rights_staff (name, email, role, token_hash, active, is_designated_contact, created_at, created_by)
           VALUES (?, ?, ?, ?, 1, ?, ?, ?)""",
        (name.strip()[:120], email.strip()[:200], role, hash_token(token), 1 if designated_contact else 0,
         store.iso(store.utc_now()), created_by[:120]),
    )
    store.audit(conn, None, created_by, "staff_created", f"staff:{cur.lastrowid}", {"role": role})
    return cur.lastrowid, token


def revoke_staff(conn: sqlite3.Connection, staff_id: int, revoked_by: str) -> bool:
    cur = conn.execute(
        "UPDATE rights_staff SET active = 0, revoked_at = ? WHERE id = ? AND active = 1",
        (store.iso(store.utc_now()), staff_id),
    )
    if cur.rowcount:
        store.audit(conn, None, revoked_by, "staff_revoked", f"staff:{staff_id}")
    return bool(cur.rowcount)


def staff_for_token(conn: sqlite3.Connection, token: Optional[str]) -> Optional[Staff]:
    if not token or len(token) > 200:
        return None
    row = conn.execute(
        "SELECT id, name, email, role FROM rights_staff WHERE token_hash = ? AND active = 1",
        (hash_token(token),),
    ).fetchone()
    if row is None:
        return None
    return Staff(id=row["id"], name=row["name"], email=row["email"], role=row["role"])


def get_staff(conn: sqlite3.Connection, staff_id: Optional[int]) -> Optional[Staff]:
    if staff_id is None:
        return None
    row = conn.execute(
        "SELECT id, name, email, role FROM rights_staff WHERE id = ? AND active = 1", (staff_id,)
    ).fetchone()
    return Staff(id=row["id"], name=row["name"], email=row["email"], role=row["role"]) if row else None
