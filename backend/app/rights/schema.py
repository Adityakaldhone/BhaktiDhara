"""Reversible migration for the copyright review system.

`up` only creates new `rights_*` tables; it never alters or deletes catalog
content. `down` drops exactly those tables, after writing a JSON backup of
their rows, and leaves every other table untouched.

    python -m app.rights.schema up   [--db PATH]
    python -m app.rights.schema down [--db PATH] --confirm-drop-rights-records
    python -m app.rights.schema status [--db PATH]
"""
from __future__ import annotations

import argparse
import json
import os
import sqlite3
from datetime import datetime, timezone
from pathlib import Path
from typing import List

MIGRATION_ID = "rights_0001_initial"

UP_SQL: List[str] = [
    """CREATE TABLE IF NOT EXISTS rights_schema_migrations (
        id TEXT PRIMARY KEY,
        applied_at TEXT NOT NULL
    )""",
    # People allowed into the rights tools. Tokens are stored as sha256 only.
    """CREATE TABLE IF NOT EXISTS rights_staff (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        email TEXT NOT NULL,
        role TEXT NOT NULL CHECK (role IN ('rights_admin','rights_reviewer','rights_viewer')),
        token_hash TEXT NOT NULL UNIQUE,
        active INTEGER NOT NULL DEFAULT 1,
        is_designated_contact INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        created_by TEXT NOT NULL,
        revoked_at TEXT
    )""",
    # Index of pages that can show text. No lyric text lives here.
    """CREATE TABLE IF NOT EXISTS rights_pages (
        page_id TEXT PRIMARY KEY,
        song_id TEXT NOT NULL DEFAULT '',
        surface TEXT NOT NULL,
        page_type TEXT NOT NULL,
        origin TEXT NOT NULL,
        title TEXT NOT NULL DEFAULT '',
        title_hi TEXT NOT NULL DEFAULT '',
        deity TEXT NOT NULL DEFAULT '',
        language TEXT NOT NULL DEFAULT '',
        source_catalog TEXT NOT NULL DEFAULT '',
        source_file TEXT NOT NULL DEFAULT '',
        url TEXT NOT NULL DEFAULT '',
        video_ids_json TEXT NOT NULL DEFAULT '[]',
        present INTEGER NOT NULL DEFAULT 1,
        first_seen_at TEXT NOT NULL,
        last_seen_at TEXT NOT NULL
    )""",
    "CREATE INDEX IF NOT EXISTS idx_rights_pages_song ON rights_pages(song_id)",
    # One row per exact text version (NFC + whitespace normalised).
    """CREATE TABLE IF NOT EXISTS rights_text_versions (
        version_id TEXT PRIMARY KEY,
        content_hash TEXT NOT NULL UNIQUE,
        roles_json TEXT NOT NULL DEFAULT '[]',
        languages_json TEXT NOT NULL DEFAULT '[]',
        canonical_text TEXT NOT NULL,
        char_count INTEGER NOT NULL DEFAULT 0,
        baseline INTEGER NOT NULL DEFAULT 0,
        publication_state TEXT NOT NULL DEFAULT 'published'
            CHECK (publication_state IN ('published','pending_review')),
        first_seen_at TEXT NOT NULL
    )""",
    """CREATE TABLE IF NOT EXISTS rights_page_texts (
        page_id TEXT NOT NULL,
        role TEXT NOT NULL CHECK (role IN ('original','roman','translation')),
        version_id TEXT NOT NULL,
        linked_role TEXT,
        raw_digest TEXT NOT NULL,
        nfc_digest TEXT NOT NULL,
        PRIMARY KEY (page_id, role)
    )""",
    "CREATE INDEX IF NOT EXISTS idx_rights_page_texts_version ON rights_page_texts(version_id)",
    # Roman text, translations and added verses point to their source version.
    """CREATE TABLE IF NOT EXISTS rights_text_links (
        child_version_id TEXT NOT NULL,
        parent_version_id TEXT NOT NULL,
        relation TEXT NOT NULL CHECK (relation IN ('roman_of','translation_of','adds_verses_to','derived_from')),
        source TEXT NOT NULL CHECK (source IN ('page_structure','reviewer')),
        created_by INTEGER,
        created_at TEXT NOT NULL,
        PRIMARY KEY (child_version_id, parent_version_id, relation)
    )""",
    """CREATE TABLE IF NOT EXISTS rights_licences (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        reference TEXT NOT NULL,
        licensor TEXT NOT NULL,
        agreement_summary TEXT NOT NULL,
        evidence_ref TEXT NOT NULL,
        signed_at TEXT,
        starts_at TEXT,
        expires_at TEXT,
        territories_json TEXT NOT NULL,
        permitted_uses_json TEXT NOT NULL,
        created_by INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        revoked_at TEXT,
        revoked_reason TEXT
    )""",
    # A licence covers a version only when the agreement names it explicitly.
    """CREATE TABLE IF NOT EXISTS rights_licence_versions (
        licence_id INTEGER NOT NULL,
        version_id TEXT NOT NULL,
        agreement_clause TEXT NOT NULL,
        added_by INTEGER NOT NULL,
        added_at TEXT NOT NULL,
        PRIMARY KEY (licence_id, version_id)
    )""",
    """CREATE TABLE IF NOT EXISTS rights_decisions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        version_id TEXT NOT NULL,
        status TEXT NOT NULL CHECK (status IN ('public_domain','licensed','owned','unreviewed','permission_required')),
        evidence_kind TEXT NOT NULL,
        evidence_summary TEXT NOT NULL,
        source_reference TEXT NOT NULL DEFAULT '',
        evidence_ref TEXT NOT NULL DEFAULT '',
        licence_id INTEGER,
        reviewer_id INTEGER NOT NULL,
        decided_at TEXT NOT NULL,
        permitted_uses_json TEXT NOT NULL DEFAULT '[]',
        territories_json TEXT NOT NULL DEFAULT '[]',
        page_scope_json TEXT NOT NULL DEFAULT '["*"]',
        expires_at TEXT,
        notes TEXT NOT NULL DEFAULT '',
        attestation INTEGER NOT NULL DEFAULT 0,
        active INTEGER NOT NULL DEFAULT 1,
        superseded_by INTEGER
    )""",
    "CREATE INDEX IF NOT EXISTS idx_rights_decisions_version ON rights_decisions(version_id, active)",
    """CREATE TABLE IF NOT EXISTS rights_pauses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        target_type TEXT NOT NULL CHECK (target_type IN ('page','version','video')),
        target TEXT NOT NULL,
        scope TEXT NOT NULL CHECK (scope IN ('lyrics','video','page')),
        affected_pages_json TEXT NOT NULL,
        reason TEXT NOT NULL,
        case_id INTEGER,
        created_by INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        active INTEGER NOT NULL DEFAULT 1,
        restored_by INTEGER,
        restored_at TEXT,
        restoration_review_id INTEGER
    )""",
    """CREATE TABLE IF NOT EXISTS rights_reviews (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pause_id INTEGER NOT NULL,
        reviewer_id INTEGER NOT NULL,
        findings TEXT NOT NULL,
        evidence_ref TEXT NOT NULL,
        outcome TEXT NOT NULL CHECK (outcome IN ('restore','keep_paused')),
        created_at TEXT NOT NULL
    )""",
    """CREATE TABLE IF NOT EXISTS rights_settings (
        key TEXT PRIMARY KEY,
        value_json TEXT NOT NULL,
        updated_by INTEGER,
        updated_at TEXT NOT NULL
    )""",
    """CREATE TABLE IF NOT EXISTS rights_impact_snapshots (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        token TEXT NOT NULL UNIQUE,
        surface TEXT NOT NULL,
        summary_json TEXT NOT NULL,
        created_by INTEGER NOT NULL,
        created_at TEXT NOT NULL
    )""",
    # Append-only action log. Never contains claimant details.
    """CREATE TABLE IF NOT EXISTS rights_audit (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        at TEXT NOT NULL,
        actor_id INTEGER,
        actor_label TEXT NOT NULL,
        action TEXT NOT NULL,
        target TEXT NOT NULL DEFAULT '',
        detail_json TEXT NOT NULL DEFAULT '{}'
    )""",
    """CREATE TRIGGER IF NOT EXISTS rights_audit_no_update BEFORE UPDATE ON rights_audit
       BEGIN SELECT RAISE(ABORT, 'rights_audit is append-only'); END""",
    """CREATE TRIGGER IF NOT EXISTS rights_audit_no_delete BEFORE DELETE ON rights_audit
       BEGIN SELECT RAISE(ABORT, 'rights_audit is append-only'); END""",
    """CREATE TABLE IF NOT EXISTS rights_case_counter (
        year INTEGER PRIMARY KEY,
        last INTEGER NOT NULL
    )""",
    """CREATE TABLE IF NOT EXISTS rights_cases (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        case_number TEXT NOT NULL UNIQUE,
        channel TEXT NOT NULL,
        notice_type TEXT NOT NULL,
        status TEXT NOT NULL,
        urgent INTEGER NOT NULL DEFAULT 0,
        urgent_reason TEXT NOT NULL DEFAULT '',
        disputed_material_json TEXT NOT NULL DEFAULT '[]',
        page_ids_json TEXT NOT NULL DEFAULT '[]',
        song_ids_json TEXT NOT NULL DEFAULT '[]',
        video_ids_json TEXT NOT NULL DEFAULT '[]',
        version_ids_json TEXT NOT NULL DEFAULT '[]',
        received_at TEXT NOT NULL,
        created_at TEXT NOT NULL,
        created_by INTEGER,
        assigned_to INTEGER,
        deadline_at TEXT,
        deadline_source TEXT NOT NULL DEFAULT '',
        claimant_enc TEXT NOT NULL,
        submitter_hash TEXT NOT NULL DEFAULT '',
        closed_at TEXT,
        closed_by INTEGER,
        closure_note TEXT NOT NULL DEFAULT ''
    )""",
    """CREATE TABLE IF NOT EXISTS rights_case_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        case_id INTEGER NOT NULL,
        at TEXT NOT NULL,
        actor_id INTEGER,
        event_type TEXT NOT NULL,
        detail_json TEXT NOT NULL DEFAULT '{}'
    )""",
    """CREATE TRIGGER IF NOT EXISTS rights_case_events_no_update BEFORE UPDATE ON rights_case_events
       BEGIN SELECT RAISE(ABORT, 'rights_case_events is append-only'); END""",
    """CREATE TABLE IF NOT EXISTS rights_case_evidence (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        case_id INTEGER NOT NULL,
        uploaded_by INTEGER,
        uploaded_at TEXT NOT NULL,
        meta_enc TEXT NOT NULL,
        size INTEGER NOT NULL,
        sha256 TEXT NOT NULL,
        storage_name TEXT NOT NULL
    )""",
    """CREATE TABLE IF NOT EXISTS rights_case_reminders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        case_id INTEGER NOT NULL,
        remind_at TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        created_by INTEGER,
        created_at TEXT NOT NULL,
        sent_at TEXT,
        cancelled_at TEXT
    )""",
    """CREATE TABLE IF NOT EXISTS rights_alerts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        created_at TEXT NOT NULL,
        case_id INTEGER,
        level TEXT NOT NULL CHECK (level IN ('urgent','normal')),
        kind TEXT NOT NULL,
        message TEXT NOT NULL,
        delivery_json TEXT NOT NULL DEFAULT '{}',
        acknowledged_by INTEGER,
        acknowledged_at TEXT
    )""",
]

RIGHTS_TABLES = [
    "rights_alerts",
    "rights_case_reminders",
    "rights_case_evidence",
    "rights_case_events",
    "rights_cases",
    "rights_case_counter",
    "rights_audit",
    "rights_impact_snapshots",
    "rights_settings",
    "rights_reviews",
    "rights_pauses",
    "rights_decisions",
    "rights_licence_versions",
    "rights_licences",
    "rights_text_links",
    "rights_page_texts",
    "rights_text_versions",
    "rights_pages",
    "rights_staff",
    "rights_schema_migrations",
]


def _now() -> str:
    return datetime.now(timezone.utc).isoformat()


def apply_up(conn: sqlite3.Connection) -> bool:
    """Creates the rights tables. Returns True when the migration was new."""
    for stmt in UP_SQL:
        conn.execute(stmt)
    row = conn.execute(
        "SELECT 1 FROM rights_schema_migrations WHERE id = ?", (MIGRATION_ID,)
    ).fetchone()
    if row:
        conn.commit()
        return False
    conn.execute(
        "INSERT INTO rights_schema_migrations (id, applied_at) VALUES (?, ?)",
        (MIGRATION_ID, _now()),
    )
    conn.commit()
    return True


def backup_rights_tables(conn: sqlite3.Connection, backup_dir: Path) -> Path:
    backup_dir.mkdir(parents=True, exist_ok=True)
    dump = {}
    existing = {
        r[0]
        for r in conn.execute("SELECT name FROM sqlite_master WHERE type='table'").fetchall()
    }
    for table in RIGHTS_TABLES:
        if table not in existing:
            continue
        cur = conn.execute(f"SELECT * FROM {table}")
        cols = [c[0] for c in cur.description]
        dump[table] = [dict(zip(cols, row)) for row in cur.fetchall()]
    path = backup_dir / f"rights_backup_{datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')}.json"
    path.write_text(json.dumps(dump, ensure_ascii=False, indent=1), encoding="utf-8")
    os.chmod(path, 0o600)
    return path


def apply_down(conn: sqlite3.Connection, backup_dir: Path) -> Path:
    backup = backup_rights_tables(conn, backup_dir)
    for trig in ("rights_audit_no_update", "rights_audit_no_delete", "rights_case_events_no_update"):
        conn.execute(f"DROP TRIGGER IF EXISTS {trig}")
    for table in RIGHTS_TABLES:
        conn.execute(f"DROP TABLE IF EXISTS {table}")
    conn.commit()
    return backup


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("action", choices=["up", "down", "status"])
    parser.add_argument("--db", default=os.getenv("DB_PATH", "bhaktidhara.db"))
    parser.add_argument("--backup-dir", default=None)
    parser.add_argument("--confirm-drop-rights-records", action="store_true")
    args = parser.parse_args(argv)

    conn = sqlite3.connect(args.db)
    try:
        if args.action == "status":
            try:
                rows = conn.execute("SELECT id, applied_at FROM rights_schema_migrations").fetchall()
            except sqlite3.OperationalError:
                rows = []
            print(json.dumps({"db": args.db, "applied": rows}))
            return 0
        if args.action == "up":
            fresh = apply_up(conn)
            print(f"{MIGRATION_ID}: {'applied' if fresh else 'already applied'} on {args.db}")
            return 0
        if not args.confirm_drop_rights_records:
            print("Refusing: `down` drops every rights record (decisions, pauses, cases). "
                  "Re-run with --confirm-drop-rights-records. A JSON backup is written first.")
            return 2
        backup_dir = Path(args.backup_dir or (Path(args.db).resolve().parent / "private" / "rights_backups"))
        backup = apply_down(conn, backup_dir)
        print(f"{MIGRATION_ID}: rolled back on {args.db}; backup at {backup}")
        return 0
    finally:
        conn.close()


if __name__ == "__main__":
    raise SystemExit(main())
