"""SQLite access for rights data (sync; the API runs it via asyncio.to_thread)."""
from __future__ import annotations

import json
import sqlite3
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, Iterable, List, Optional, Sequence, Set

from app.rights import policy, schema, textnorm, unverified_guard
from app.rights.inventory import Page

DEFAULT_SETTINGS = {
    # Enforcement for existing lyrics. Off until a rights admin switches it on
    # after reviewing an impact preview.
    "enforcement": {"app": False, "web": False},
    # Preview mode: admins can see what enforcement would withhold.
    "preview": True,
}


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


def iso(dt: Optional[datetime]) -> Optional[str]:
    return dt.astimezone(timezone.utc).isoformat() if dt else None


def connect(db_path) -> sqlite3.Connection:
    conn = sqlite3.connect(str(db_path), timeout=15)
    conn.row_factory = sqlite3.Row
    return conn


def tables_exist(conn: sqlite3.Connection) -> bool:
    row = conn.execute(
        "SELECT 1 FROM sqlite_master WHERE type='table' AND name='rights_schema_migrations'"
    ).fetchone()
    return row is not None


def ensure_schema(conn: sqlite3.Connection) -> bool:
    return schema.apply_up(conn)


# ── Settings ────────────────────────────────────────────────────────────────

def get_setting(conn: sqlite3.Connection, key: str):
    row = conn.execute("SELECT value_json FROM rights_settings WHERE key = ?", (key,)).fetchone()
    if row is None:
        return json.loads(json.dumps(DEFAULT_SETTINGS.get(key)))
    return json.loads(row["value_json"])


def set_setting(conn: sqlite3.Connection, key: str, value, actor_id: Optional[int]) -> None:
    conn.execute(
        """INSERT INTO rights_settings (key, value_json, updated_by, updated_at) VALUES (?, ?, ?, ?)
           ON CONFLICT(key) DO UPDATE SET value_json = excluded.value_json,
               updated_by = excluded.updated_by, updated_at = excluded.updated_at""",
        (key, json.dumps(value), actor_id, iso(utc_now())),
    )


def audit(
    conn: sqlite3.Connection,
    actor_id: Optional[int],
    actor_label: str,
    action: str,
    target: str = "",
    detail: Optional[dict] = None,
) -> None:
    conn.execute(
        "INSERT INTO rights_audit (at, actor_id, actor_label, action, target, detail_json) VALUES (?, ?, ?, ?, ?, ?)",
        (iso(utc_now()), actor_id, actor_label[:120], action, target[:300], json.dumps(detail or {}, ensure_ascii=False)),
    )


# ── Inventory index ─────────────────────────────────────────────────────────

def _baseline_key(origin: str) -> str:
    return f"baseline_established:{origin}"


def index_pages(
    conn: sqlite3.Connection,
    pages: Sequence[Page],
    origin: str,
    *,
    full_snapshot: bool = True,
) -> dict:
    """Records pages and their exact text versions.

    The first import for an origin is the baseline: everything already present
    counts as existing text (unreviewed, still published). Versions first seen
    after that are new or edited text and stay unpublished until a documented
    approval exists.
    """
    now = iso(utc_now())
    baseline_open = get_setting(conn, _baseline_key(origin)) is None
    approved = _approved_version_ids(conn)
    stats = {"pages": 0, "newVersions": 0, "pendingVersions": 0, "baseline": baseline_open}
    seen_ids: Set[str] = set()

    for page in pages:
        seen_ids.add(page.page_id)
        stats["pages"] += 1
        conn.execute(
            """INSERT INTO rights_pages (page_id, song_id, surface, page_type, origin, title, title_hi, deity,
                   language, source_catalog, source_file, url, video_ids_json, present, first_seen_at, last_seen_at)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?)
               ON CONFLICT(page_id) DO UPDATE SET song_id=excluded.song_id, surface=excluded.surface,
                   page_type=excluded.page_type, origin=excluded.origin, title=excluded.title,
                   title_hi=excluded.title_hi, deity=excluded.deity, language=excluded.language,
                   source_catalog=excluded.source_catalog, source_file=excluded.source_file, url=excluded.url,
                   video_ids_json=excluded.video_ids_json, present=1, last_seen_at=excluded.last_seen_at""",
            (
                page.page_id, page.song_id, page.surface, page.page_type, origin, page.title, page.title_hi,
                page.deity, page.language, page.source_catalog, page.source_file, page.url,
                json.dumps(page.video_ids), now, now,
            ),
        )
        conn.execute("DELETE FROM rights_page_texts WHERE page_id = ?", (page.page_id,))
        role_versions: Dict[str, str] = {}
        for t in page.texts:
            vid = t.version_id
            role_versions[t.role] = vid
            row = conn.execute(
                "SELECT roles_json, languages_json FROM rights_text_versions WHERE version_id = ?", (vid,)
            ).fetchone()
            if row is None:
                state = "published" if baseline_open or vid in approved else "pending_review"
                conn.execute(
                    """INSERT INTO rights_text_versions (version_id, content_hash, roles_json, languages_json,
                           canonical_text, char_count, baseline, publication_state, first_seen_at)
                       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)""",
                    (
                        vid, t.content_hash, json.dumps([t.role]), json.dumps([t.language] if t.language else []),
                        t.canonical, len(t.canonical), 1 if baseline_open else 0, state, now,
                    ),
                )
                stats["newVersions"] += 1
                if state == "pending_review":
                    stats["pendingVersions"] += 1
            else:
                roles = set(json.loads(row["roles_json"])) | {t.role}
                langs = set(json.loads(row["languages_json"])) | ({t.language} if t.language else set())
                conn.execute(
                    "UPDATE rights_text_versions SET roles_json = ?, languages_json = ? WHERE version_id = ?",
                    (json.dumps(sorted(roles)), json.dumps(sorted(langs)), vid),
                )
            conn.execute(
                """INSERT OR REPLACE INTO rights_page_texts (page_id, role, version_id, linked_role, raw_digest, nfc_digest)
                   VALUES (?, ?, ?, ?, ?, ?)""",
                (page.page_id, t.role, vid, t.linked_to, t.raw_digest, t.nfc_digest),
            )
        for t in page.texts:
            if t.role in ("roman", "translation") and (t.linked_to or "original") in role_versions:
                parent = role_versions[t.linked_to or "original"]
                relation = "roman_of" if t.role == "roman" else "translation_of"
                conn.execute(
                    """INSERT OR IGNORE INTO rights_text_links (child_version_id, parent_version_id, relation,
                           source, created_by, created_at) VALUES (?, ?, ?, 'page_structure', NULL, ?)""",
                    (t.version_id, parent, relation, now),
                )

    if full_snapshot:
        placeholders = ",".join("?" for _ in seen_ids) or "''"
        conn.execute(
            f"UPDATE rights_pages SET present = 0 WHERE origin = ? AND page_id NOT IN ({placeholders})",
            (origin, *seen_ids),
        )
    if baseline_open and full_snapshot:
        set_setting(conn, _baseline_key(origin), now, None)
    return stats


def _approved_version_ids(conn: sqlite3.Connection) -> Set[str]:
    rows = conn.execute(
        "SELECT version_id FROM rights_decisions WHERE active = 1 AND status IN ('public_domain','licensed','owned')"
    ).fetchall()
    return {r["version_id"] for r in rows}


def baseline_established(conn: sqlite3.Connection, origin: str) -> bool:
    return get_setting(conn, _baseline_key(origin)) is not None


# ── Policy state ────────────────────────────────────────────────────────────

def _json_set(raw: str) -> Set[str]:
    try:
        return {str(x) for x in json.loads(raw or "[]")}
    except json.JSONDecodeError:
        return set()


def load_policy_state(conn: sqlite3.Connection) -> policy.PolicyState:
    if not tables_exist(conn):
        return policy.PolicyState()
    decisions: Dict[str, policy.Decision] = {}
    for r in conn.execute(
        "SELECT * FROM rights_decisions WHERE active = 1 ORDER BY decided_at ASC, id ASC"
    ).fetchall():
        decisions[r["version_id"]] = policy.Decision(
            id=r["id"],
            version_id=r["version_id"],
            status=r["status"],
            permitted_uses=_json_set(r["permitted_uses_json"]),
            territories={t.upper() for t in _json_set(r["territories_json"])},
            page_scope=_json_set(r["page_scope_json"]) or {policy.WORLDWIDE},
            expires_at=policy.parse_ts(r["expires_at"]),
            licence_id=r["licence_id"],
            decided_at=policy.parse_ts(r["decided_at"]),
        )
    licences: Dict[int, policy.Licence] = {}
    for r in conn.execute("SELECT * FROM rights_licences").fetchall():
        versions = {
            v["version_id"]
            for v in conn.execute(
                "SELECT version_id FROM rights_licence_versions WHERE licence_id = ?", (r["id"],)
            ).fetchall()
        }
        licences[r["id"]] = policy.Licence(
            id=r["id"],
            version_ids=versions,
            permitted_uses=_json_set(r["permitted_uses_json"]),
            territories={t.upper() for t in _json_set(r["territories_json"])},
            starts_at=policy.parse_ts(r["starts_at"]),
            expires_at=policy.parse_ts(r["expires_at"]),
            revoked=r["revoked_at"] is not None,
        )
    pauses = [
        policy.Pause(id=r["id"], target_type=r["target_type"], target=r["target"], scope=r["scope"])
        for r in conn.execute("SELECT * FROM rights_pauses WHERE active = 1").fetchall()
    ]
    pending = {
        r["version_id"]
        for r in conn.execute(
            "SELECT version_id FROM rights_text_versions WHERE publication_state = 'pending_review'"
        ).fetchall()
    }
    enforcement = get_setting(conn, "enforcement") or {}
    return policy.PolicyState(
        decisions=decisions,
        licences=licences,
        pauses=pauses,
        pending_versions=pending,
        enforcement={"app": bool(enforcement.get("app")), "web": bool(enforcement.get("web"))},
        held_lyrics_pages=load_held_pages(conn),
        held_roman_pages=load_held_roman_pages(conn),
    )


def load_held_pages(conn: sqlite3.Connection) -> Set[str]:
    """Returns currently held `song:...` full-lyrics page IDs (default OFF / all visible)."""
    raw = get_setting(conn, unverified_guard.SETTING_KEY)
    if raw is None:
        return set() if unverified_guard.DEFAULT_DISPLAY_ALL_ON else set(unverified_guard.FULL_LYRICS_GUARD_PAGE_IDS)
    held = raw.get("heldPages") if isinstance(raw, dict) else []
    return {str(p).strip() for p in (held or []) if str(p).strip() in unverified_guard.FULL_LYRICS_GUARD_PAGE_IDS}


def load_held_roman_pages(conn: sqlite3.Connection) -> Set[str]:
    """Returns currently held `song:...` roman-transliteration-only page IDs (default OFF / all visible)."""
    raw = get_setting(conn, unverified_guard.SETTING_KEY)
    if raw is None:
        return set() if unverified_guard.DEFAULT_DISPLAY_ALL_ON else set(unverified_guard.ROMAN_ONLY_GUARD_PAGE_IDS)
    held = raw.get("heldRomanPages") if isinstance(raw, dict) else []
    return {str(p).strip() for p in (held or []) if str(p).strip() in unverified_guard.ROMAN_ONLY_GUARD_PAGE_IDS}


def indexed_page_refs(conn: sqlite3.Connection, *, present_only: bool = True) -> List[policy.PageRef]:
    sql = "SELECT page_id, surface, video_ids_json FROM rights_pages"
    if present_only:
        sql += " WHERE present = 1"
    texts: Dict[str, list] = {}
    for r in conn.execute("SELECT page_id, role, version_id, linked_role FROM rights_page_texts").fetchall():
        texts.setdefault(r["page_id"], []).append((r["role"], r["version_id"], r["linked_role"]))
    refs = []
    for r in conn.execute(sql).fetchall():
        refs.append(
            policy.PageRef(
                page_id=r["page_id"],
                surface=r["surface"],
                video_ids=json.loads(r["video_ids_json"] or "[]"),
                texts=texts.get(r["page_id"], []),
            )
        )
    return refs


def digests_for_versions(conn: sqlite3.Connection, version_ids: Iterable[str]) -> Dict[str, Set[str]]:
    ids = list(set(version_ids))
    out: Dict[str, Set[str]] = {v: set() for v in ids}
    for chunk_start in range(0, len(ids), 500):
        chunk = ids[chunk_start : chunk_start + 500]
        q = ",".join("?" for _ in chunk)
        for r in conn.execute(
            f"SELECT version_id, raw_digest, nfc_digest FROM rights_page_texts WHERE version_id IN ({q})", chunk
        ).fetchall():
            out[r["version_id"]].update({r["raw_digest"], r["nfc_digest"]})
        for r in conn.execute(
            f"SELECT version_id, canonical_text FROM rights_text_versions WHERE version_id IN ({q})", chunk
        ).fetchall():
            out[r["version_id"]].add(textnorm.nfc_page_digest([r["canonical_text"]]))
    return out


def pages_for_version(conn: sqlite3.Connection, version_id: str) -> List[str]:
    return [
        r["page_id"]
        for r in conn.execute(
            """SELECT pt.page_id FROM rights_page_texts pt JOIN rights_pages p ON p.page_id = pt.page_id
               WHERE pt.version_id = ? AND p.present = 1 ORDER BY pt.page_id""",
            (version_id,),
        ).fetchall()
    ]


def default_db_path() -> Path:
    import os

    return Path(os.getenv("DB_PATH", "bhaktidhara.db"))
