"""Rights actions: search, pauses, decisions, licences, enforcement, publishing.

Every function takes an open sqlite3 connection and leaves committing to the
caller, so one API request is one transaction.
"""
from __future__ import annotations

import hashlib
import json
import os
import re
import secrets
import sqlite3
from datetime import datetime, timedelta
from typing import Dict, List, Optional, Sequence, Tuple

from app.rights import inventory as inv
from app.rights import policy, store, textnorm, unverified_guard
from app.rights.auth import Staff


class RightsError(ValueError):
    """Validation failure with a message safe to show the admin."""


YOUTUBE_ID_RE = re.compile(r"^[A-Za-z0-9_-]{11}$")
_YT_URL_RE = re.compile(r"(?:youtu\.be/|[?&]v=|/embed/|/shorts/|/live/)([A-Za-z0-9_-]{11})")

# Evidence that may never support a permission decision.
FORBIDDEN_EVIDENCE_KINDS = {
    "devotional_title",
    "traditional_label",
    "ai_answer",
    "youtube_embed",
    "title_or_deity",
}
EVIDENCE_KINDS_BY_STATUS = {
    "public_domain": {"public_domain_research"},
    "licensed": {"licence_agreement"},
    "owned": {"ownership_record"},
    "permission_required": {"reviewer_assessment", "claimant_notice"},
    "unreviewed": {"reset_to_unreviewed"},
}
ENFORCEMENT_PREVIEW_MAX_AGE = timedelta(minutes=30)


def _require(actor: Staff, role: str) -> None:
    if not actor.has(role):
        raise PermissionError(f"{role} role required")


def _json(v) -> str:
    return json.dumps(v, ensure_ascii=False)


# ── Search ──────────────────────────────────────────────────────────────────

def extract_video_id(query: str) -> Optional[str]:
    q = query.strip()
    m = _YT_URL_RE.search(q)
    if m:
        return m.group(1)
    return q if YOUTUBE_ID_RE.match(q) else None


def page_id_from_query(query: str) -> Optional[str]:
    q = query.strip()
    if q.startswith("app://"):
        return q[len("app://"):]
    if re.match(r"^(song|video-song|puja-book|jaap|web):", q):
        return q
    m = re.match(r"^(?:https?://[^/]+)?(/[A-Za-z0-9._-]+?)(?:\.html)?/?(?:[?#].*)?$", q)
    if m and m.group(1) in inv.WEB_LYRIC_PAGES:
        return f"web:{m.group(1)}"
    return None


def _page_row(conn, page_id: str):
    return conn.execute("SELECT * FROM rights_pages WHERE page_id = ?", (page_id,)).fetchone()


def describe_page(conn: sqlite3.Connection, page_id: str, state: policy.PolicyState) -> Optional[dict]:
    row = _page_row(conn, page_id)
    if row is None:
        return None
    texts = []
    for t in conn.execute(
        """SELECT pt.role, pt.version_id, pt.linked_role, v.publication_state, v.char_count,
                  substr(v.canonical_text, 1, 120) AS preview
           FROM rights_page_texts pt JOIN rights_text_versions v ON v.version_id = pt.version_id
           WHERE pt.page_id = ? ORDER BY CASE pt.role WHEN 'original' THEN 0 WHEN 'roman' THEN 1 ELSE 2 END""",
        (page_id,),
    ).fetchall():
        d = state.decisions.get(t["version_id"])
        texts.append(
            {
                "role": t["role"],
                "versionId": t["version_id"],
                "linkedRole": t["linked_role"],
                "publicationState": t["publication_state"],
                "status": d.status if d else "unreviewed",
                "preview": t["preview"],
                "pagesUsingVersion": store.pages_for_version(conn, t["version_id"]),
            }
        )
    ref = policy.PageRef(
        page_id=row["page_id"],
        surface=row["surface"],
        video_ids=json.loads(row["video_ids_json"]),
        texts=[(t["role"], t["versionId"], t["linkedRole"]) for t in texts],
    )
    now = store.utc_now()
    return {
        "pageId": row["page_id"],
        "songId": row["song_id"],
        "title": row["title"],
        "titleHi": row["title_hi"],
        "surface": row["surface"],
        "pageType": row["page_type"],
        "origin": row["origin"],
        "url": row["url"],
        "sourceFile": row["source_file"],
        "present": bool(row["present"]),
        "videoIds": ref.video_ids,
        "texts": texts,
        "current": policy.evaluate_page(ref, state, policy.Context(now=now, territory="IN")),
        "ifEnforced": policy.evaluate_page(ref, state, policy.Context(now=now, territory="IN", force_enforcement=True)),
        "activePauses": [
            dict(r) for r in conn.execute(
                """SELECT id, target_type, target, scope, reason, created_at FROM rights_pauses
                   WHERE active = 1 AND ((target_type = 'page' AND target = ?)
                       OR (target_type = 'version' AND target IN (SELECT version_id FROM rights_page_texts WHERE page_id = ?)))""",
                (page_id, page_id),
            ).fetchall()
        ],
    }


def search_pages(conn: sqlite3.Connection, query: str, limit: int = 25) -> dict:
    q = (query or "").strip()
    if not q:
        raise RightsError("Enter a title, page URL, song id or YouTube id")
    state = store.load_policy_state(conn)
    ids: List[str] = []
    match_type = "title"
    vid = extract_video_id(q)
    pid = page_id_from_query(q)
    if pid and _page_row(conn, pid):
        ids, match_type = [pid], "page"
    elif vid:
        match_type = "youtube"
        ids = [
            r["page_id"]
            for r in conn.execute(
                "SELECT page_id FROM rights_pages WHERE video_ids_json LIKE ? ORDER BY page_id LIMIT ?",
                (f'%"{vid}"%', limit),
            ).fetchall()
        ]
    if not ids:
        rows = conn.execute(
            "SELECT page_id FROM rights_pages WHERE song_id = ? ORDER BY page_id", (q,)
        ).fetchall()
        if rows:
            ids, match_type = [r["page_id"] for r in rows], "song_id"
    if not ids:
        like = f"%{q}%"
        ids = [
            r["page_id"]
            for r in conn.execute(
                """SELECT page_id FROM rights_pages WHERE title LIKE ? OR title_hi LIKE ? OR song_id LIKE ?
                   ORDER BY present DESC, page_id LIMIT ?""",
                (like, like, like, limit),
            ).fetchall()
        ]
        match_type = "title"
    return {
        "query": q,
        "matchType": match_type,
        "videoId": vid,
        "results": [p for p in (describe_page(conn, i, state) for i in ids[:limit]) if p],
    }


# ── Pauses ──────────────────────────────────────────────────────────────────

def _affected(conn: sqlite3.Connection, target_type: str, target: str, scope: str) -> dict:
    if scope not in policy.PAUSE_SCOPES:
        raise RightsError("scope must be lyrics, video or page")
    if target_type == "page":
        row = _page_row(conn, target)
        if row is None:
            raise RightsError(f"Unknown page {target}")
        texts = [
            {"pageId": target, "role": r["role"], "versionId": r["version_id"]}
            for r in conn.execute("SELECT role, version_id FROM rights_page_texts WHERE page_id = ?", (target,)).fetchall()
        ]
        hidden = texts if scope in ("lyrics", "page") else []
        return {
            "pages": [target],
            "textsHidden": hidden,
            "videosPaused": json.loads(row["video_ids_json"]) if scope in ("video", "page") else [],
        }
    if target_type == "version":
        if scope != "lyrics":
            raise RightsError("A text version can only have its lyrics paused")
        if not conn.execute("SELECT 1 FROM rights_text_versions WHERE version_id = ?", (target,)).fetchone():
            raise RightsError(f"Unknown text version {target}")
        rows = conn.execute(
            "SELECT page_id, role FROM rights_page_texts WHERE version_id = ? ORDER BY page_id", (target,)
        ).fetchall()
        pages = sorted({r["page_id"] for r in rows})
        hidden = [{"pageId": r["page_id"], "role": r["role"], "versionId": target} for r in rows]
        for r in rows:
            if r["role"] != "original":
                continue
            for linked in conn.execute(
                "SELECT role, version_id FROM rights_page_texts WHERE page_id = ? AND role != 'original'",
                (r["page_id"],),
            ).fetchall():
                hidden.append({"pageId": r["page_id"], "role": linked["role"], "versionId": linked["version_id"], "linked": True})
        return {"pages": pages, "textsHidden": hidden, "videosPaused": []}
    if target_type == "video":
        if scope != "video":
            raise RightsError("A YouTube id can only have its video paused")
        if not YOUTUBE_ID_RE.match(target):
            raise RightsError("Not a YouTube video id")
        pages = [
            r["page_id"]
            for r in conn.execute(
                "SELECT page_id FROM rights_pages WHERE video_ids_json LIKE ? ORDER BY page_id", (f'%"{target}"%',)
            ).fetchall()
        ]
        return {"pages": pages, "textsHidden": [], "videosPaused": [target]}
    raise RightsError("target_type must be page, version or video")


def _confirm_token(target_type: str, target: str, scope: str, affected: dict) -> str:
    src = _json({"t": target_type, "x": target, "s": scope, "p": affected["pages"], "h": affected["textsHidden"]})
    return hashlib.sha256(src.encode("utf-8")).hexdigest()[:20]


def preview_pause(conn: sqlite3.Connection, actor: Staff, target_type: str, target: str, scope: str) -> dict:
    _require(actor, "rights_admin")
    affected = _affected(conn, target_type, target, scope)
    return {
        "targetType": target_type,
        "target": target,
        "scope": scope,
        **affected,
        "confirmToken": _confirm_token(target_type, target, scope, affected),
        "note": "Nothing is paused until you confirm with this token.",
    }


def create_pause(
    conn: sqlite3.Connection,
    actor: Staff,
    *,
    target_type: str,
    target: str,
    scope: str,
    reason: str,
    confirm_token: str,
    case_id: Optional[int] = None,
) -> dict:
    _require(actor, "rights_admin")
    if len((reason or "").strip()) < 10:
        raise RightsError("Give a reason of at least 10 characters")
    affected = _affected(conn, target_type, target, scope)
    if confirm_token != _confirm_token(target_type, target, scope, affected):
        raise RightsError("The affected pages changed since the preview. Preview again before confirming.")
    if case_id is not None and not conn.execute("SELECT 1 FROM rights_cases WHERE id = ?", (case_id,)).fetchone():
        raise RightsError("Unknown case")
    now = store.iso(store.utc_now())
    cur = conn.execute(
        """INSERT INTO rights_pauses (target_type, target, scope, affected_pages_json, reason, case_id, created_by, created_at, active)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1)""",
        (target_type, target, scope, _json(affected), reason.strip()[:2000], case_id, actor.id, now),
    )
    pause_id = cur.lastrowid
    store.audit(conn, actor.id, actor.label, "pause_created", f"{target_type}:{target}",
                {"pauseId": pause_id, "scope": scope, "pages": affected["pages"], "reason": reason.strip()[:500], "caseId": case_id})
    if case_id is not None:
        add_case_event(conn, case_id, actor.id, "pause_created", {"pauseId": pause_id, "scope": scope, "pages": affected["pages"]})
    return {"pauseId": pause_id, **affected}


def record_restoration_review(
    conn: sqlite3.Connection, actor: Staff, *, pause_id: int, findings: str, evidence_ref: str, outcome: str
) -> dict:
    _require(actor, "rights_reviewer")
    pause = conn.execute("SELECT * FROM rights_pauses WHERE id = ?", (pause_id,)).fetchone()
    if pause is None or not pause["active"]:
        raise RightsError("No active pause with that id")
    if outcome not in ("restore", "keep_paused"):
        raise RightsError("outcome must be restore or keep_paused")
    if len((findings or "").strip()) < 30 or not (evidence_ref or "").strip():
        raise RightsError("A restoration review needs written findings (30+ characters) and an evidence reference")
    cur = conn.execute(
        "INSERT INTO rights_reviews (pause_id, reviewer_id, findings, evidence_ref, outcome, created_at) VALUES (?, ?, ?, ?, ?, ?)",
        (pause_id, actor.id, findings.strip()[:5000], evidence_ref.strip()[:1000], outcome, store.iso(store.utc_now())),
    )
    store.audit(conn, actor.id, actor.label, "restoration_review", f"pause:{pause_id}", {"reviewId": cur.lastrowid, "outcome": outcome})
    if pause["case_id"]:
        add_case_event(conn, pause["case_id"], actor.id, "restoration_review", {"pauseId": pause_id, "outcome": outcome})
    return {"reviewId": cur.lastrowid, "outcome": outcome}


def restore_pause(conn: sqlite3.Connection, actor: Staff, *, pause_id: int, review_id: int) -> dict:
    """Lifts a pause. Only a rights admin can do it, and only on the strength of
    a documented restoration review recorded after the pause."""
    _require(actor, "rights_admin")
    pause = conn.execute("SELECT * FROM rights_pauses WHERE id = ?", (pause_id,)).fetchone()
    if pause is None or not pause["active"]:
        raise RightsError("No active pause with that id")
    review = conn.execute("SELECT * FROM rights_reviews WHERE id = ? AND pause_id = ?", (review_id, pause_id)).fetchone()
    if review is None:
        raise RightsError("Restoration needs a documented review of this pause")
    if review["outcome"] != "restore":
        raise RightsError("The review concluded the content should stay paused")
    if review["created_at"] < pause["created_at"]:
        raise RightsError("The review predates the pause")
    conn.execute(
        "UPDATE rights_pauses SET active = 0, restored_by = ?, restored_at = ?, restoration_review_id = ? WHERE id = ?",
        (actor.id, store.iso(store.utc_now()), review_id, pause_id),
    )
    store.audit(conn, actor.id, actor.label, "pause_restored", f"{pause['target_type']}:{pause['target']}",
                {"pauseId": pause_id, "reviewId": review_id})
    if pause["case_id"]:
        add_case_event(conn, pause["case_id"], actor.id, "pause_restored", {"pauseId": pause_id, "reviewId": review_id})
    return {"pauseId": pause_id, "restored": True}


def list_pauses(conn: sqlite3.Connection, active_only: bool = True) -> List[dict]:
    sql = "SELECT p.*, s.name AS created_by_name FROM rights_pauses p LEFT JOIN rights_staff s ON s.id = p.created_by"
    if active_only:
        sql += " WHERE p.active = 1"
    sql += " ORDER BY p.created_at DESC"
    out = []
    for r in conn.execute(sql).fetchall():
        d = dict(r)
        d["affected"] = json.loads(d.pop("affected_pages_json"))
        out.append(d)
    return out


# ── Decisions, licences, links ──────────────────────────────────────────────

def _clean_set(values, allowed: Optional[Sequence[str]] = None, upper: bool = False) -> List[str]:
    out = []
    for v in values or []:
        s = str(v).strip()
        if upper:
            s = s.upper()
        if not s:
            continue
        if allowed is not None and s not in allowed:
            raise RightsError(f"Unknown value {s!r}; allowed: {', '.join(allowed)}")
        out.append(s)
    return sorted(set(out))


def _territories(values) -> List[str]:
    vals = _clean_set(values, upper=True)
    for v in vals:
        if v != policy.WORLDWIDE and not re.match(r"^[A-Z]{2}$", v):
            raise RightsError("Territories are ISO 3166 two-letter codes, or * for worldwide")
    return vals


def record_decision(
    conn: sqlite3.Connection,
    actor: Staff,
    *,
    version_id: str,
    status: str,
    evidence_kind: str,
    evidence_summary: str,
    source_reference: str = "",
    evidence_ref: str = "",
    licence_id: Optional[int] = None,
    permitted_uses: Sequence[str] = (),
    territories: Sequence[str] = (),
    expires_at: Optional[str] = None,
    page_scope: Sequence[str] = ("*",),
    notes: str = "",
    attestation: bool = False,
) -> dict:
    _require(actor, "rights_reviewer")
    if status not in policy.STATUSES:
        raise RightsError(f"status must be one of {', '.join(policy.STATUSES)}")
    if not conn.execute("SELECT 1 FROM rights_text_versions WHERE version_id = ?", (version_id,)).fetchone():
        raise RightsError("Unknown text version")
    if evidence_kind in FORBIDDEN_EVIDENCE_KINDS:
        raise RightsError(
            "Permission cannot be inferred from a devotional title, a 'traditional' label, "
            "an AI answer or YouTube embedding availability"
        )
    if evidence_kind not in EVIDENCE_KINDS_BY_STATUS[status]:
        raise RightsError(f"{status} needs evidence of kind: {', '.join(sorted(EVIDENCE_KINDS_BY_STATUS[status]))}")
    summary = (evidence_summary or "").strip()
    if len(summary) < 20:
        raise RightsError("Describe the evidence (at least 20 characters)")
    uses = _clean_set(permitted_uses, policy.USES)
    terr = _territories(territories)
    scope = _clean_set(page_scope) or [policy.WORLDWIDE]
    exp = policy.parse_ts(expires_at) if expires_at else None

    granting = status in policy.GRANTING_STATUSES
    if granting:
        if not attestation:
            raise RightsError(
                "Confirm the decision does not rely on a devotional title, a 'traditional' label, "
                "an AI answer or YouTube embedding availability"
            )
        if not uses or not terr:
            raise RightsError("List the permitted uses and territories")
        if status == "public_domain" and not (source_reference or "").strip():
            raise RightsError("Public-domain decisions need a source reference for the text version reviewed")
        if status == "owned" and not (evidence_ref or "").strip():
            raise RightsError("Ownership decisions need a reference to the ownership record")
    if status == "licensed":
        if licence_id is None:
            raise RightsError("Licensed decisions must reference a licence")
        lic = conn.execute("SELECT * FROM rights_licences WHERE id = ?", (licence_id,)).fetchone()
        if lic is None or lic["revoked_at"]:
            raise RightsError("Licence not found or revoked")
        if not conn.execute(
            "SELECT 1 FROM rights_licence_versions WHERE licence_id = ? AND version_id = ?", (licence_id, version_id)
        ).fetchone():
            raise RightsError("The licence does not explicitly cover this exact text version")
        lic_uses = set(json.loads(lic["permitted_uses_json"]))
        if not set(uses) <= lic_uses:
            raise RightsError("Permitted uses go beyond the licence")
        lic_terr = set(json.loads(lic["territories_json"]))
        if policy.WORLDWIDE not in lic_terr and not set(terr) <= lic_terr:
            raise RightsError("Territories go beyond the licence")
        lic_exp = policy.parse_ts(lic["expires_at"])
        if lic_exp and (exp is None or exp > lic_exp):
            exp = lic_exp
    elif licence_id is not None:
        raise RightsError("Only licensed decisions reference a licence")
    if scope != [policy.WORLDWIDE]:
        carrying = set(store.pages_for_version(conn, version_id))
        outside = [p for p in scope if p not in carrying]
        if outside:
            raise RightsError(f"These pages do not carry this text version: {', '.join(outside[:5])}")

    now = store.iso(store.utc_now())
    cur = conn.execute(
        """INSERT INTO rights_decisions (version_id, status, evidence_kind, evidence_summary, source_reference,
               evidence_ref, licence_id, reviewer_id, decided_at, permitted_uses_json, territories_json,
               page_scope_json, expires_at, notes, attestation, active)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1)""",
        (version_id, status, evidence_kind, summary[:5000], (source_reference or "").strip()[:2000],
         (evidence_ref or "").strip()[:1000], licence_id, actor.id, now, _json(uses), _json(terr),
         _json(scope), store.iso(exp), (notes or "")[:5000], 1 if attestation else 0),
    )
    decision_id = cur.lastrowid
    conn.execute(
        "UPDATE rights_decisions SET active = 0, superseded_by = ? WHERE version_id = ? AND active = 1 AND id != ?",
        (decision_id, version_id, decision_id),
    )
    if granting:
        conn.execute(
            "UPDATE rights_text_versions SET publication_state = 'published' WHERE version_id = ?", (version_id,)
        )
    store.audit(conn, actor.id, actor.label, "decision_recorded", f"version:{version_id}",
                {"decisionId": decision_id, "status": status, "uses": uses, "territories": terr,
                 "expiresAt": store.iso(exp), "pageScope": scope, "licenceId": licence_id})
    return {"decisionId": decision_id, "versionId": version_id, "status": status,
            "appliesToPages": store.pages_for_version(conn, version_id) if scope == [policy.WORLDWIDE] else scope,
            "expiresAt": store.iso(exp)}


def create_licence(
    conn: sqlite3.Connection,
    actor: Staff,
    *,
    reference: str,
    licensor: str,
    agreement_summary: str,
    evidence_ref: str,
    territories: Sequence[str],
    permitted_uses: Sequence[str],
    signed_at: Optional[str] = None,
    starts_at: Optional[str] = None,
    expires_at: Optional[str] = None,
) -> dict:
    _require(actor, "rights_admin")
    if not all(s and s.strip() for s in (reference, licensor, agreement_summary, evidence_ref)):
        raise RightsError("reference, licensor, agreement summary and evidence reference are required")
    uses = _clean_set(permitted_uses, policy.USES)
    terr = _territories(territories)
    if not uses or not terr:
        raise RightsError("List the permitted uses and territories from the agreement")
    for ts in (signed_at, starts_at, expires_at):
        if ts:
            policy.parse_ts(ts)
    cur = conn.execute(
        """INSERT INTO rights_licences (reference, licensor, agreement_summary, evidence_ref, signed_at, starts_at,
               expires_at, territories_json, permitted_uses_json, created_by, created_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (reference.strip()[:200], licensor.strip()[:200], agreement_summary.strip()[:5000], evidence_ref.strip()[:1000],
         signed_at, starts_at, expires_at, _json(terr), _json(uses), actor.id, store.iso(store.utc_now())),
    )
    store.audit(conn, actor.id, actor.label, "licence_created", f"licence:{cur.lastrowid}",
                {"reference": reference[:200], "uses": uses, "territories": terr, "expiresAt": expires_at})
    return {"licenceId": cur.lastrowid}


def add_licence_version(
    conn: sqlite3.Connection, actor: Staff, *, licence_id: int, version_id: str, agreement_clause: str
) -> dict:
    """Adds one exact text version to a licence. The clause must quote or cite
    where the agreement names this text; a licence never spreads to other
    versions on its own."""
    _require(actor, "rights_admin")
    if len((agreement_clause or "").strip()) < 10:
        raise RightsError("Quote or cite the clause of the agreement that names this text")
    if not conn.execute("SELECT 1 FROM rights_licences WHERE id = ? AND revoked_at IS NULL", (licence_id,)).fetchone():
        raise RightsError("Licence not found or revoked")
    if not conn.execute("SELECT 1 FROM rights_text_versions WHERE version_id = ?", (version_id,)).fetchone():
        raise RightsError("Unknown text version")
    conn.execute(
        """INSERT OR REPLACE INTO rights_licence_versions (licence_id, version_id, agreement_clause, added_by, added_at)
           VALUES (?, ?, ?, ?, ?)""",
        (licence_id, version_id, agreement_clause.strip()[:2000], actor.id, store.iso(store.utc_now())),
    )
    store.audit(conn, actor.id, actor.label, "licence_version_added", f"licence:{licence_id}", {"versionId": version_id})
    return {"licenceId": licence_id, "versionId": version_id}


def revoke_licence(conn: sqlite3.Connection, actor: Staff, *, licence_id: int, reason: str) -> dict:
    _require(actor, "rights_admin")
    cur = conn.execute(
        "UPDATE rights_licences SET revoked_at = ?, revoked_reason = ? WHERE id = ? AND revoked_at IS NULL",
        (store.iso(store.utc_now()), (reason or "")[:1000], licence_id),
    )
    if not cur.rowcount:
        raise RightsError("Licence not found or already revoked")
    store.audit(conn, actor.id, actor.label, "licence_revoked", f"licence:{licence_id}", {"reason": (reason or "")[:300]})
    return {"licenceId": licence_id, "revoked": True}


def link_texts(conn: sqlite3.Connection, actor: Staff, *, child_version_id: str, parent_version_id: str, relation: str) -> dict:
    _require(actor, "rights_reviewer")
    if relation not in ("roman_of", "translation_of", "adds_verses_to", "derived_from"):
        raise RightsError("Unknown relation")
    for v in (child_version_id, parent_version_id):
        if not conn.execute("SELECT 1 FROM rights_text_versions WHERE version_id = ?", (v,)).fetchone():
            raise RightsError(f"Unknown text version {v}")
    conn.execute(
        """INSERT OR IGNORE INTO rights_text_links (child_version_id, parent_version_id, relation, source, created_by, created_at)
           VALUES (?, ?, ?, 'reviewer', ?, ?)""",
        (child_version_id, parent_version_id, relation, actor.id, store.iso(store.utc_now())),
    )
    store.audit(conn, actor.id, actor.label, "text_linked", f"version:{child_version_id}",
                {"parent": parent_version_id, "relation": relation})
    return {"child": child_version_id, "parent": parent_version_id, "relation": relation}


def version_detail(conn: sqlite3.Connection, version_id: str) -> dict:
    v = conn.execute("SELECT * FROM rights_text_versions WHERE version_id = ?", (version_id,)).fetchone()
    if v is None:
        raise RightsError("Unknown text version")
    links = [dict(r) for r in conn.execute(
        "SELECT * FROM rights_text_links WHERE child_version_id = ? OR parent_version_id = ?", (version_id, version_id)
    ).fetchall()]
    decisions = [dict(r) for r in conn.execute(
        """SELECT d.*, s.name AS reviewer_name FROM rights_decisions d LEFT JOIN rights_staff s ON s.id = d.reviewer_id
           WHERE d.version_id = ? ORDER BY d.decided_at DESC""", (version_id,)
    ).fetchall()]
    return {
        "versionId": v["version_id"],
        "contentHash": v["content_hash"],
        "roles": json.loads(v["roles_json"]),
        "languages": json.loads(v["languages_json"]),
        "publicationState": v["publication_state"],
        "baseline": bool(v["baseline"]),
        "text": v["canonical_text"],
        "pages": store.pages_for_version(conn, version_id),
        "links": links,
        "decisions": decisions,
    }


# ── Enforcement settings ────────────────────────────────────────────────────

def settings_view(conn: sqlite3.Connection) -> dict:
    return {
        "enforcement": store.get_setting(conn, "enforcement"),
        "preview": store.get_setting(conn, "preview"),
        "enforcementAllowedOnThisServer": os.getenv("RIGHTS_ALLOW_ENFORCEMENT", "") == "1",
        "baselines": {
            o: store.get_setting(conn, f"baseline_established:{o}") for o in ("bundled", "remote", "web")
        },
    }


def impact_preview(conn: sqlite3.Connection, actor: Staff, surface: str, territory: str = "IN") -> dict:
    _require(actor, "rights_admin")
    if surface not in ("app", "web"):
        raise RightsError("surface must be app or web")
    state = store.load_policy_state(conn)
    refs = [r for r in store.indexed_page_refs(conn) if r.surface == surface]
    summary = policy.summarize(refs, state, store.utc_now(), territory=territory)
    token = secrets.token_hex(8)
    conn.execute(
        "INSERT INTO rights_impact_snapshots (token, surface, summary_json, created_by, created_at) VALUES (?, ?, ?, ?, ?)",
        (token, surface, _json(summary), actor.id, store.iso(store.utc_now())),
    )
    store.audit(conn, actor.id, actor.label, "impact_previewed", f"surface:{surface}", summary)
    return {"surface": surface, "territory": territory, "impact": summary, "impactToken": token,
            "indexedPages": len(refs)}


def set_enforcement(
    conn: sqlite3.Connection,
    actor: Staff,
    *,
    surface: str,
    enabled: bool,
    impact_token: str = "",
    confirm_phrase: str = "",
) -> dict:
    _require(actor, "rights_admin")
    if surface not in ("app", "web"):
        raise RightsError("surface must be app or web")
    current = store.get_setting(conn, "enforcement") or {"app": False, "web": False}
    if enabled:
        if os.getenv("RIGHTS_ALLOW_ENFORCEMENT", "") != "1":
            raise RightsError("Enforcement is locked on this server (set RIGHTS_ALLOW_ENFORCEMENT=1 to unlock)")
        snap = conn.execute(
            "SELECT * FROM rights_impact_snapshots WHERE token = ? AND surface = ?", (impact_token, surface)
        ).fetchone()
        if snap is None:
            raise RightsError("Run an impact preview first and confirm with its token")
        if store.utc_now() - policy.parse_ts(snap["created_at"]) > ENFORCEMENT_PREVIEW_MAX_AGE:
            raise RightsError("The impact preview is older than 30 minutes. Preview again.")
        if confirm_phrase.strip() != f"ENFORCE {surface.upper()}":
            raise RightsError(f"Type ENFORCE {surface.upper()} to confirm")
    current[surface] = bool(enabled)
    store.set_setting(conn, "enforcement", current, actor.id)
    store.audit(conn, actor.id, actor.label, "enforcement_changed", f"surface:{surface}",
                {"enabled": bool(enabled), "impactToken": impact_token or None})
    return {"enforcement": current}


def set_preview(conn: sqlite3.Connection, actor: Staff, enabled: bool) -> dict:
    _require(actor, "rights_admin")
    store.set_setting(conn, "preview", bool(enabled), actor.id)
    store.audit(conn, actor.id, actor.label, "preview_changed", "", {"enabled": bool(enabled)})
    return {"preview": bool(enabled)}


# ── Publishing: app policy, remote catalog, web pages ───────────────────────

def content_policy(conn: sqlite3.Connection, *, surface: str = "app", territory: str = "ZZ") -> dict:
    """What the app must withhold. Paused or pending digests hide that text
    (and, when it is the original on a page, the linked Roman text and
    translations). With enforcement on, text whose digest is not approved is
    withheld too."""
    now = store.utc_now()
    state = store.load_policy_state(conn) if store.tables_exist(conn) else policy.PolicyState()
    enforcing = bool(state.enforcement.get(surface))
    paused_pages = {pid: sorted(scopes) for pid, scopes in state.paused_pages.items()}
    paused_digests = store.digests_for_versions(conn, state.paused_versions) if state.paused_versions else {}
    pending_digests = store.digests_for_versions(conn, state.pending_versions) if state.pending_versions else {}

    approved: Dict[str, dict] = {}
    if enforcing:
        ctx_base = dict(now=now, territory=territory.upper() or "ZZ")
        granted = [d for d in state.decisions.values() if d.status in policy.GRANTING_STATUSES]
        digests = store.digests_for_versions(conn, [d.version_id for d in granted])
        for d in granted:
            if d.version_id in state.paused_versions or d.version_id in state.pending_versions:
                continue
            uses = [u for u in ("display", "search", "share", "offline")
                    if policy.check_approval(d.version_id, next(iter(d.page_scope)) if policy.WORLDWIDE not in d.page_scope else "*",
                                             state, policy.Context(use=u, **ctx_base))[0]]
            if "display" not in uses:
                continue
            until = d.expires_at
            lic = state.licences.get(d.licence_id or -1)
            if lic and lic.expires_at and (until is None or lic.expires_at < until):
                until = lic.expires_at
            entry = {"uses": uses, "until": store.iso(until), "pages": sorted(d.page_scope)}
            for dg in digests.get(d.version_id, ()):
                approved[dg] = entry

    body = {
        "schema": 1,
        "surface": surface,
        "territory": territory.upper() or "ZZ",
        "enforcement": enforcing,
        "pausedPages": paused_pages,
        "heldLyricsPages": sorted(state.held_lyrics_pages),
        "heldRomanPages": sorted(state.held_roman_pages),
        "pausedDigests": sorted({d for s in paused_digests.values() for d in s}),
        "pendingDigests": sorted({d for s in pending_digests.values() for d in s}),
        "pausedVideoIds": sorted(state.paused_videos),
        "approved": approved,
        "refreshAfterSeconds": 900,
    }
    version = hashlib.sha256(_json(body).encode("utf-8")).hexdigest()[:16]
    body["version"] = version
    body["generatedAt"] = store.iso(now)
    return body


def _known_versions(conn: sqlite3.Connection) -> set:
    return {r["version_id"] for r in conn.execute("SELECT version_id FROM rights_text_versions").fetchall()}


def filter_catalog_body(conn: sqlite3.Connection, body: dict, *, territory: str = "ZZ") -> Tuple[dict, str]:
    """Strips withheld text and paused videos from the public remote catalog.
    Returns (body, policy_version) so the caller can fold it into the ETag."""
    if not store.tables_exist(conn):
        return body, "none"
    state = store.load_policy_state(conn)
    if store.baseline_established(conn, "remote"):
        known = _known_versions(conn)
    else:
        known = None
    now = store.utc_now()
    ctx = policy.Context(now=now, territory=territory.upper() or "ZZ")
    out_aartis = []
    withheld_ids = []
    for a in body.get("aartis", []):
        page = inv.remote_page_from_payload(a)
        if known is not None:
            for t in page.texts:
                if t.version_id not in known:
                    state.pending_versions.add(t.version_id)
        res = policy.evaluate_page(policy.page_refs_from_inventory([page])[0], state, ctx)
        if res["page"] == "paused":
            withheld_ids.append(page.page_id)
            continue
        item = dict(a)
        texts = res["texts"]
        orig_ok = texts.get("original", {"shown": True})["shown"]
        roman_ok = texts.get("roman", {"shown": True})["shown"]
        if not orig_ok:
            item["lyrics"] = []
            item["lyricsWithheld"] = True
            item["lyricsStatus"] = texts["original"]["reason"]
            withheld_ids.append(page.page_id)
        elif not roman_ok:
            item["lyrics"] = [{**s, "transliteration": ""} for s in item.get("lyrics", [])]
        if res["video"] == "paused":
            item["youtubeVideoId"] = ""
            item["backupVideoIds"] = []
            item["videoWithheld"] = True
        out_aartis.append(item)
    new_body = dict(body)
    new_body["aartis"] = out_aartis
    stamp = hashlib.sha256(_json({"w": withheld_ids, "p": sorted(state.paused_pages),
                                  "hl": sorted(state.held_lyrics_pages),
                                  "hr": sorted(state.held_roman_pages),
                                  "v": sorted(state.paused_videos),
                                  "e": state.enforcement, "t": ctx.territory, "pv": sorted(state.paused_versions),
                                  "pd": sorted(state.pending_versions),
                                  "d": sorted((d.version_id, d.id) for d in state.decisions.values())}).encode()).hexdigest()[:12]
    return new_body, stamp


# ── Admin 1-click toggle for all 103 protected & folk lyrics ───────────────

def lyrics_guard_status(conn: sqlite3.Connection) -> dict:
    store.ensure_schema(conn)
    raw = store.get_setting(conn, unverified_guard.SETTING_KEY)
    updated_at = raw.get("updatedAt") if isinstance(raw, dict) else None
    held_lyrics = store.load_held_pages(conn)
    held_roman = store.load_held_roman_pages(conn)
    held = held_lyrics | held_roman
    total = len(unverified_guard.UNVERIFIED_GUARD_ITEMS)
    held_count = len(held)
    return {
        "total": total,
        "heldCount": held_count,
        "visibleCount": total - held_count,
        "allVisible": held_count == 0,
        "allHeld": held_count == total,
        "noneHeld": held_count == 0,
        "isDefault": raw is None,
        "updatedAt": updated_at,
        "items": [{**item, "held": item["pageId"] in held} for item in unverified_guard.UNVERIFIED_GUARD_ITEMS],
    }


def _save_lyrics_guard(
    conn: sqlite3.Connection,
    held_pages,
    held_roman_pages,
    *,
    action: str,
    target: str,
) -> dict:
    cleaned_lyrics = sorted({str(p).strip() for p in held_pages if str(p).strip() in unverified_guard.FULL_LYRICS_GUARD_PAGE_IDS})
    cleaned_roman = sorted({str(p).strip() for p in held_roman_pages if str(p).strip() in unverified_guard.ROMAN_ONLY_GUARD_PAGE_IDS})
    store.set_setting(
        conn,
        unverified_guard.SETTING_KEY,
        {
            "heldPages": cleaned_lyrics,
            "heldRomanPages": cleaned_roman,
            "updatedAt": store.iso(store.utc_now()),
        },
        None,
    )
    store.audit(conn, None, "admin", action, target, {"heldCount": len(cleaned_lyrics) + len(cleaned_roman)})
    return lyrics_guard_status(conn)


def set_lyrics_guard_bulk(conn: sqlite3.Connection, *, held: bool) -> dict:
    store.ensure_schema(conn)
    pages = unverified_guard.FULL_LYRICS_GUARD_PAGE_IDS if held else ()
    roman_pages = unverified_guard.ROMAN_ONLY_GUARD_PAGE_IDS if held else ()
    return _save_lyrics_guard(
        conn,
        pages,
        roman_pages,
        action="lyrics_guard_bulk_hold" if held else "lyrics_guard_bulk_restore",
        target=f"count={len(pages) + len(roman_pages)}",
    )


def set_lyrics_guard_item(conn: sqlite3.Connection, *, item_id: str, held: bool) -> dict:
    store.ensure_schema(conn)
    item = unverified_guard.resolve_item(item_id)
    page_id = item["pageId"]
    current_lyrics = store.load_held_pages(conn)
    current_roman = store.load_held_roman_pages(conn)
    if item.get("scope") == "roman":
        if held:
            current_roman.add(page_id)
        else:
            current_roman.discard(page_id)
    else:
        if held:
            current_lyrics.add(page_id)
        else:
            current_lyrics.discard(page_id)
    return _save_lyrics_guard(
        conn,
        current_lyrics,
        current_roman,
        action="lyrics_guard_item_hold" if held else "lyrics_guard_item_restore",
        target=page_id,
    )


def index_remote_payload(conn: sqlite3.Connection, payload: dict, enabled: bool = True) -> dict:
    """Called after an admin saves a remote aarti: new or changed text is held
    back until a reviewer records documented approval."""
    page = inv.remote_page_from_payload(payload, enabled=enabled)
    stats = store.index_pages(conn, [page], "remote", full_snapshot=False)
    pending = [t.version_id for t in page.texts
               if conn.execute("SELECT publication_state FROM rights_text_versions WHERE version_id = ?",
                               (t.version_id,)).fetchone()["publication_state"] == "pending_review"]
    return {**stats, "pendingVersions": pending}


UNAVAILABLE_HTML = (
    '<div class="stanza-card rights-unavailable" role="note">'
    '<p class="verse-hi hindi-text">बोल उपलब्ध नहीं हैं</p>'
    '<p class="verse-en">Lyrics unavailable</p></div>'
)


def render_web_page(conn: sqlite3.Connection, path: str, html_text: str) -> Tuple[int, str]:
    page_id = f"web:{path}"
    if store.tables_exist(conn):
        state = store.load_policy_state(conn)
    else:
        state = policy.PolicyState()
    texts = inv.parse_web_lyrics(html_text)
    ref = policy.PageRef(page_id=page_id, surface="web", video_ids=[],
                         texts=[(t.role, t.version_id, t.linked_to) for t in texts])
    res = policy.evaluate_page(ref, state, policy.Context(now=store.utc_now(), territory="ZZ", use="web"))
    report_link = (
        '<p class="rights-report" style="text-align:center;margin:24px 0;font-size:0.9rem;">'
        f'<a href="/copyright-report?pageId={page_id}" rel="nofollow">Report a copyright concern</a></p>'
    )
    if res["page"] == "paused":
        return 451, (
            "<!doctype html><html lang=\"hi\"><head><meta charset=\"utf-8\"><meta name=\"robots\" content=\"noindex\">"
            "<title>BhaktiDhara</title></head><body style=\"font-family:sans-serif;text-align:center;padding:48px\">"
            "<h1>यह पृष्ठ अस्थायी रूप से उपलब्ध नहीं है</h1><p>This page is temporarily unavailable.</p>"
            f"{report_link}</body></html>"
        )
    out = html_text
    t = res["texts"]
    if not t.get("original", {"shown": True})["shown"]:
        out = re.sub(
            r'(<div id="verses-content">)(.*?)(\n    </div>)',
            lambda m: m.group(1) + "\n      " + UNAVAILABLE_HTML + m.group(3),
            out, count=1, flags=re.S,
        )
    else:
        if not t.get("roman", {"shown": True})["shown"]:
            out = re.sub(r'<p class="verse-en">.*?</p>', "", out, flags=re.S)
        if not t.get("translation", {"shown": True})["shown"]:
            out = re.sub(r'<div class="verse-meaning[^"]*">.*?</div>', "", out, flags=re.S)
    out = out.replace("</main>", report_link + "\n  </main>", 1)
    return 200, out


# ── Case events (shared with cases.py) ─────────────────────────────────────

def add_case_event(conn: sqlite3.Connection, case_id: int, actor_id: Optional[int], event_type: str, detail: dict) -> None:
    conn.execute(
        "INSERT INTO rights_case_events (case_id, at, actor_id, event_type, detail_json) VALUES (?, ?, ?, ?, ?)",
        (case_id, store.iso(store.utc_now()), actor_id, event_type, _json(detail)),
    )
