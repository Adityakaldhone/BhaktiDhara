"""Private copyright complaint inbox.

A complaint never changes what is published by itself: only a rights admin's
pause does. There is no default response deadline; a deadline exists only
when an admin records one stated in a notice. Nothing here writes to the
claimant: acknowledgements and legal replies are sent by people.
"""
from __future__ import annotations

import hashlib
import json
import re
import sqlite3
import threading
import time
from datetime import datetime, timedelta
from typing import Dict, List, Optional, Sequence

from app.rights import alerts, pii, store
from app.rights.auth import Staff
from app.rights.service import RightsError, add_case_event, _require

CHANNELS = ("in_app_form", "web_form", "email", "post", "google_play", "apple_app_store", "youtube", "court", "other")
NOTICE_TYPES = ("complaint", "copyright_notice", "legal_notice", "court_order", "platform_notice", "other")
URGENT_NOTICE_TYPES = {"legal_notice", "court_order", "platform_notice"}
STATUSES = ("new", "triage", "under_review", "awaiting_information", "action_taken", "no_action", "closed")
MATERIAL = ("lyrics", "roman_transliteration", "translation", "video", "whole_page", "other")
RELATIONSHIPS = ("copyright_owner", "authorised_agent", "publisher", "licensee", "other")
MAX_EVIDENCE_BYTES = 10 * 1024 * 1024
EVIDENCE_TYPES = {"application/pdf", "image/png", "image/jpeg", "image/webp", "text/plain", "message/rfc822"}

_EMAIL_RE = re.compile(r"^[^@\s]{1,64}@[^@\s]{1,255}\.[^@\s]{2,}$")


# ── Rate limiting (per pseudonymous submitter, in memory) ───────────────────

class RateLimiter:
    def __init__(self, limits: Sequence[tuple]):
        self.limits = limits  # (window_seconds, max_events)
        self._events: Dict[str, List[float]] = {}
        self._lock = threading.Lock()

    def allow(self, key: str, now: Optional[float] = None) -> bool:
        now = now or time.time()
        horizon = max(w for w, _ in self.limits)
        with self._lock:
            events = [t for t in self._events.get(key, []) if now - t < horizon]
            for window, limit in self.limits:
                if sum(1 for t in events if now - t < window) >= limit:
                    self._events[key] = events
                    return False
            events.append(now)
            self._events[key] = events
            return True

    def would_allow(self, key: str, now: Optional[float] = None) -> bool:
        now = now or time.time()
        with self._lock:
            events = self._events.get(key, [])
            return all(sum(1 for t in events if now - t < w) < limit for w, limit in self.limits)

    def reset(self) -> None:
        with self._lock:
            self._events.clear()


public_limiter = RateLimiter([(3600, 5), (86400, 20)])
global_limiter = RateLimiter([(3600, 300)])


# ── Case numbers ────────────────────────────────────────────────────────────

def next_case_number(conn: sqlite3.Connection, now: datetime) -> str:
    year = now.year
    conn.execute("INSERT OR IGNORE INTO rights_case_counter (year, last) VALUES (?, 0)", (year,))
    conn.execute("UPDATE rights_case_counter SET last = last + 1 WHERE year = ?", (year,))
    n = conn.execute("SELECT last FROM rights_case_counter WHERE year = ?", (year,)).fetchone()["last"]
    return f"BD-CR-{year}-{n:05d}"


def _list(values, allowed=None, limit=50, maxlen=200) -> List[str]:
    out = []
    for v in (values or [])[:limit]:
        s = str(v).strip()[:maxlen]
        if not s:
            continue
        if allowed and s not in allowed:
            raise RightsError(f"Unknown value {s!r}")
        out.append(s)
    return out


def _versions_for_pages(conn: sqlite3.Connection, page_ids: Sequence[str]) -> List[str]:
    out = set()
    for pid in page_ids:
        for r in conn.execute("SELECT version_id FROM rights_page_texts WHERE page_id = ?", (pid,)).fetchall():
            out.add(r["version_id"])
    return sorted(out)


def _create_case(
    conn: sqlite3.Connection,
    *,
    channel: str,
    notice_type: str,
    claimant: dict,
    material: Sequence[str],
    page_ids: Sequence[str],
    song_ids: Sequence[str],
    video_ids: Sequence[str],
    received_at: str,
    created_by: Optional[int],
    submitter_hash: str = "",
    deadline_at: Optional[str] = None,
    deadline_source: str = "",
    urgent_hint: bool = False,
) -> dict:
    now = store.utc_now()
    urgent_reasons = []
    if notice_type in URGENT_NOTICE_TYPES:
        urgent_reasons.append(notice_type.replace("_", " "))
    if deadline_at:
        urgent_reasons.append("deadline stated in notice")
    if urgent_hint:
        urgent_reasons.append("submitter says this is a legal notice or court order")
    case_number = next_case_number(conn, now)
    cur = conn.execute(
        """INSERT INTO rights_cases (case_number, channel, notice_type, status, urgent, urgent_reason,
               disputed_material_json, page_ids_json, song_ids_json, video_ids_json, version_ids_json,
               received_at, created_at, created_by, deadline_at, deadline_source, claimant_enc, submitter_hash)
           VALUES (?, ?, ?, 'new', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (case_number, channel, notice_type, 1 if urgent_reasons else 0, "; ".join(urgent_reasons),
         json.dumps(list(material)), json.dumps(list(page_ids)), json.dumps(list(song_ids)),
         json.dumps(list(video_ids)), json.dumps(_versions_for_pages(conn, page_ids)),
         received_at, store.iso(now), created_by, deadline_at, deadline_source[:500],
         pii.encrypt_json(claimant), submitter_hash),
    )
    case_id = cur.lastrowid
    add_case_event(conn, case_id, created_by, "case_opened",
                   {"channel": channel, "noticeType": notice_type, "pages": list(page_ids), "urgent": bool(urgent_reasons)})
    store.audit(conn, created_by, "public" if created_by is None else f"staff:{created_by}", "case_opened",
                case_number, {"channel": channel, "noticeType": notice_type, "urgent": bool(urgent_reasons)})
    level = "urgent" if urgent_reasons else "normal"
    alerts.raise_alert(
        conn,
        case_id=case_id,
        level=level,
        kind="case_opened",
        message=(f"{'URGENT ' if urgent_reasons else ''}copyright case {case_number} opened via {channel} "
                 f"({notice_type}); pages: {', '.join(list(page_ids)[:5]) or 'not specified'}"
                 + (f"; reason: {'; '.join(urgent_reasons)}" if urgent_reasons else "")),
    )
    return {"caseId": case_id, "caseNumber": case_number, "urgent": bool(urgent_reasons)}


def submit_public_report(conn: sqlite3.Connection, payload: dict, *, client_key: str, surface: str) -> dict:
    """Public 'Report a copyright concern'. Never pauses or removes anything."""
    if payload.get("website"):  # honeypot field, invisible to people
        raise RightsError("Submission rejected")
    submitter = pii.keyed_hash(client_key or "unknown")
    if not global_limiter.allow("all") or not public_limiter.allow(submitter):
        raise PermissionError("rate_limited")
    name = str(payload.get("claimantName") or "").strip()
    email = str(payload.get("claimantEmail") or "").strip()
    if not name or not _EMAIL_RE.match(email):
        raise RightsError("Your name and a valid email address are required")
    relationship = str(payload.get("relationship") or "").strip()
    if relationship not in RELATIONSHIPS:
        raise RightsError("Tell us your relationship to the work")
    material = _list(payload.get("disputedMaterial"), MATERIAL)
    description = str(payload.get("materialDescription") or "").strip()
    if not material or len(description) < 10:
        raise RightsError("Describe the disputed material")
    if not payload.get("goodFaith") or not payload.get("accurate"):
        raise RightsError("Please confirm both statements")
    page_ids = _list([payload.get("pageId")] + list(payload.get("pageIds") or []), limit=10)
    song_ids = _list([payload.get("songId")], limit=5)
    video_ids = _list([payload.get("videoId")], limit=5, maxlen=20)
    claimant = {
        "name": name[:200],
        "email": email[:254],
        "phone": str(payload.get("claimantPhone") or "")[:40],
        "organisation": str(payload.get("claimantOrganisation") or "")[:200],
        "address": str(payload.get("claimantAddress") or "")[:500],
        "relationship": relationship,
        "relationshipDetail": str(payload.get("relationshipDetail") or "")[:1000],
        "workTitle": str(payload.get("workTitle") or "")[:300],
        "materialDescription": description[:4000],
        "supportingInfo": str(payload.get("supportingInfo") or "")[:8000],
        "evidenceLinks": _list(payload.get("evidenceLinks"), limit=10, maxlen=500),
        "pageUrl": str(payload.get("pageUrl") or "")[:500],
        "appVersion": str(payload.get("appVersion") or "")[:40],
        "language": str(payload.get("lang") or "")[:8],
        "goodFaith": True,
        "accurate": True,
    }
    channel = "in_app_form" if surface == "app" else "web_form"
    result = _create_case(
        conn,
        channel=channel,
        notice_type="complaint",
        claimant=claimant,
        material=material,
        page_ids=page_ids,
        song_ids=song_ids,
        video_ids=video_ids,
        received_at=store.iso(store.utc_now()),
        created_by=None,
        submitter_hash=submitter,
        urgent_hint=bool(payload.get("isLegalNotice")),
    )
    return {"caseNumber": result["caseNumber"]}


def log_notice(conn: sqlite3.Connection, actor: Staff, payload: dict) -> dict:
    """An admin records a notice received outside the app (email, post, store)."""
    _require(actor, "rights_admin")
    channel = str(payload.get("channel") or "")
    notice_type = str(payload.get("noticeType") or "")
    if channel not in CHANNELS or channel in ("in_app_form", "web_form"):
        raise RightsError("channel must be how the notice arrived (email, post, google_play, ...)")
    if notice_type not in NOTICE_TYPES:
        raise RightsError(f"noticeType must be one of {', '.join(NOTICE_TYPES)}")
    received_at = payload.get("receivedAt") or store.iso(store.utc_now())
    deadline_at = payload.get("deadlineAt") or None
    deadline_source = str(payload.get("deadlineSource") or "")
    from app.rights.policy import parse_ts

    parse_ts(received_at)
    if deadline_at:
        parse_ts(deadline_at)
        if len(deadline_source.strip()) < 5:
            raise RightsError("Say where the deadline comes from (for example the clause or sentence in the notice)")
    claimant = {
        "name": str(payload.get("claimantName") or "")[:200],
        "email": str(payload.get("claimantEmail") or "")[:254],
        "phone": str(payload.get("claimantPhone") or "")[:40],
        "organisation": str(payload.get("claimantOrganisation") or "")[:200],
        "address": str(payload.get("claimantAddress") or "")[:500],
        "relationship": str(payload.get("relationship") or "")[:60],
        "materialDescription": str(payload.get("materialDescription") or "")[:4000],
        "supportingInfo": str(payload.get("supportingInfo") or "")[:8000],
        "noticeText": str(payload.get("noticeText") or "")[:20000],
        "externalReference": str(payload.get("externalReference") or "")[:300],
    }
    return _create_case(
        conn,
        channel=channel,
        notice_type=notice_type,
        claimant=claimant,
        material=_list(payload.get("disputedMaterial"), MATERIAL),
        page_ids=_list(payload.get("pageIds"), limit=200),
        song_ids=_list(payload.get("songIds"), limit=50),
        video_ids=_list(payload.get("videoIds"), limit=50, maxlen=20),
        received_at=received_at,
        created_by=actor.id,
        deadline_at=deadline_at,
        deadline_source=deadline_source,
    )


def _can_see_claimant(actor: Staff, case_row) -> bool:
    return actor.has("rights_admin") or (actor.has("rights_reviewer") and case_row["assigned_to"] == actor.id)


def _case_summary(row) -> dict:
    return {
        "id": row["id"],
        "caseNumber": row["case_number"],
        "channel": row["channel"],
        "noticeType": row["notice_type"],
        "status": row["status"],
        "urgent": bool(row["urgent"]),
        "urgentReason": row["urgent_reason"],
        "disputedMaterial": json.loads(row["disputed_material_json"]),
        "pageIds": json.loads(row["page_ids_json"]),
        "songIds": json.loads(row["song_ids_json"]),
        "videoIds": json.loads(row["video_ids_json"]),
        "versionIds": json.loads(row["version_ids_json"]),
        "receivedAt": row["received_at"],
        "assignedTo": row["assigned_to"],
        "deadlineAt": row["deadline_at"],
        "deadlineSource": row["deadline_source"],
        "closedAt": row["closed_at"],
    }


def list_cases(conn: sqlite3.Connection, actor: Staff, *, status: Optional[str] = None) -> List[dict]:
    _require(actor, "rights_viewer")
    sql = "SELECT * FROM rights_cases"
    args: list = []
    if status:
        sql += " WHERE status = ?"
        args.append(status)
    sql += " ORDER BY urgent DESC, CASE WHEN deadline_at IS NULL THEN 1 ELSE 0 END, deadline_at, received_at DESC"
    return [_case_summary(r) for r in conn.execute(sql, args).fetchall()]


def get_case(conn: sqlite3.Connection, actor: Staff, case_id: int) -> dict:
    _require(actor, "rights_viewer")
    row = conn.execute("SELECT * FROM rights_cases WHERE id = ?", (case_id,)).fetchone()
    if row is None:
        raise RightsError("Unknown case")
    out = _case_summary(row)
    if _can_see_claimant(actor, row):
        out["claimant"] = pii.decrypt_json(row["claimant_enc"])
        store.audit(conn, actor.id, actor.label, "claimant_details_viewed", row["case_number"])
    else:
        out["claimant"] = "hidden: assigned reviewer or rights admin only"
    out["events"] = [
        {"at": e["at"], "actorId": e["actor_id"], "type": e["event_type"], "detail": json.loads(e["detail_json"])}
        for e in conn.execute("SELECT * FROM rights_case_events WHERE case_id = ? ORDER BY id", (case_id,)).fetchall()
    ]
    out["reminders"] = [dict(r) for r in conn.execute(
        "SELECT id, remind_at, note, sent_at, cancelled_at FROM rights_case_reminders WHERE case_id = ? ORDER BY remind_at",
        (case_id,)).fetchall()]
    out["evidence"] = []
    for e in conn.execute("SELECT * FROM rights_case_evidence WHERE case_id = ? ORDER BY id", (case_id,)).fetchall():
        item = {"id": e["id"], "uploadedAt": e["uploaded_at"], "size": e["size"], "sha256": e["sha256"]}
        if _can_see_claimant(actor, row):
            item.update(pii.decrypt_json(e["meta_enc"]) or {})
        out["evidence"].append(item)
    out["pauses"] = [dict(r) for r in conn.execute(
        "SELECT id, target_type, target, scope, active, created_at, restored_at FROM rights_pauses WHERE case_id = ?",
        (case_id,)).fetchall()]
    return out


def update_case(conn: sqlite3.Connection, actor: Staff, case_id: int, changes: dict) -> dict:
    _require(actor, "rights_admin")
    row = conn.execute("SELECT * FROM rights_cases WHERE id = ?", (case_id,)).fetchone()
    if row is None:
        raise RightsError("Unknown case")
    sets, args, detail = [], [], {}
    if "status" in changes:
        st = changes["status"]
        if st not in STATUSES:
            raise RightsError(f"status must be one of {', '.join(STATUSES)}")
        sets.append("status = ?")
        args.append(st)
        detail["status"] = st
        if st == "closed":
            sets += ["closed_at = ?", "closed_by = ?", "closure_note = ?"]
            args += [store.iso(store.utc_now()), actor.id, str(changes.get("closureNote") or "")[:2000]]
    if "assignedTo" in changes:
        sid = changes["assignedTo"]
        if sid is not None:
            reviewer = conn.execute(
                "SELECT role FROM rights_staff WHERE id = ? AND active = 1", (sid,)
            ).fetchone()
            if reviewer is None or reviewer["role"] == "rights_viewer":
                raise RightsError("Assign an active reviewer or rights admin")
        sets.append("assigned_to = ?")
        args.append(sid)
        detail["assignedTo"] = sid
    if "deadlineAt" in changes:
        dl = changes["deadlineAt"] or None
        src = str(changes.get("deadlineSource") or "")
        if dl:
            from app.rights.policy import parse_ts

            parse_ts(dl)
            if len(src.strip()) < 5:
                raise RightsError("Say where the deadline comes from")
        sets += ["deadline_at = ?", "deadline_source = ?"]
        args += [dl, src[:500]]
        detail["deadlineAt"] = dl
        detail["deadlineSource"] = src[:200]
    if "urgent" in changes:
        sets += ["urgent = ?", "urgent_reason = ?"]
        args += [1 if changes["urgent"] else 0, str(changes.get("urgentReason") or row["urgent_reason"])[:300]]
        detail["urgent"] = bool(changes["urgent"])
    if "pageIds" in changes:
        pages = _list(changes["pageIds"], limit=200)
        sets += ["page_ids_json = ?", "version_ids_json = ?"]
        args += [json.dumps(pages), json.dumps(_versions_for_pages(conn, pages))]
        detail["pageIds"] = pages
    if not sets:
        raise RightsError("Nothing to change")
    conn.execute(f"UPDATE rights_cases SET {', '.join(sets)} WHERE id = ?", (*args, case_id))
    add_case_event(conn, case_id, actor.id, "case_updated", detail)
    store.audit(conn, actor.id, actor.label, "case_updated", row["case_number"], detail)
    if detail.get("status") == "closed":
        active = conn.execute("SELECT COUNT(*) AS n FROM rights_pauses WHERE case_id = ? AND active = 1", (case_id,)).fetchone()["n"]
        if active:
            add_case_event(conn, case_id, actor.id, "pauses_remain_active",
                           {"count": active, "note": "Closing a case never restores content. Restore each pause after a documented review."})
    if "assignedTo" in detail and detail["assignedTo"] is not None:
        alerts.raise_alert(conn, case_id=case_id, level="urgent" if row["urgent"] else "normal", kind="case_assigned",
                           message=f"Case {row['case_number']} assigned to staff #{detail['assignedTo']}")
    return get_case(conn, actor, case_id)


def add_note(conn: sqlite3.Connection, actor: Staff, case_id: int, note: str) -> dict:
    _require(actor, "rights_reviewer")
    if not conn.execute("SELECT 1 FROM rights_cases WHERE id = ?", (case_id,)).fetchone():
        raise RightsError("Unknown case")
    if not (note or "").strip():
        raise RightsError("Empty note")
    add_case_event(conn, case_id, actor.id, "note", {"noteEnc": pii.encrypt_json(note.strip()[:8000])})
    return {"ok": True}


def add_reminder(conn: sqlite3.Connection, actor: Staff, case_id: int, remind_at: str, note: str) -> dict:
    _require(actor, "rights_reviewer")
    from app.rights.policy import parse_ts

    when = parse_ts(remind_at)
    if when is None:
        raise RightsError("remindAt is required")
    if not conn.execute("SELECT 1 FROM rights_cases WHERE id = ?", (case_id,)).fetchone():
        raise RightsError("Unknown case")
    cur = conn.execute(
        "INSERT INTO rights_case_reminders (case_id, remind_at, note, created_by, created_at) VALUES (?, ?, ?, ?, ?)",
        (case_id, store.iso(when), (note or "")[:500], actor.id, store.iso(store.utc_now())),
    )
    add_case_event(conn, case_id, actor.id, "reminder_added", {"reminderId": cur.lastrowid, "remindAt": store.iso(when)})
    return {"reminderId": cur.lastrowid}


def add_evidence(
    conn: sqlite3.Connection, actor: Staff, case_id: int, *, filename: str, content_type: str, data: bytes, note: str = ""
) -> dict:
    _require(actor, "rights_reviewer")
    if not conn.execute("SELECT 1 FROM rights_cases WHERE id = ?", (case_id,)).fetchone():
        raise RightsError("Unknown case")
    if len(data) > MAX_EVIDENCE_BYTES:
        raise RightsError("Evidence files are limited to 10 MB")
    if content_type not in EVIDENCE_TYPES:
        raise RightsError("Upload PDF, PNG, JPEG, WebP, plain text or .eml files")
    digest = hashlib.sha256(data).hexdigest()
    evidence_dir = pii.private_dir() / "rights_evidence"
    evidence_dir.mkdir(parents=True, exist_ok=True)
    storage_name = f"{case_id}_{digest[:24]}.bin"
    path = evidence_dir / storage_name
    path.write_bytes(pii.encrypt_bytes(data))
    path.chmod(0o600)
    cur = conn.execute(
        "INSERT INTO rights_case_evidence (case_id, uploaded_by, uploaded_at, meta_enc, size, sha256, storage_name) VALUES (?, ?, ?, ?, ?, ?, ?)",
        (case_id, actor.id, store.iso(store.utc_now()),
         pii.encrypt_json({"filename": filename[:200], "contentType": content_type, "note": (note or "")[:1000]}),
         len(data), digest, storage_name),
    )
    add_case_event(conn, case_id, actor.id, "evidence_added", {"evidenceId": cur.lastrowid, "sha256": digest})
    return {"evidenceId": cur.lastrowid, "sha256": digest}


def read_evidence(conn: sqlite3.Connection, actor: Staff, evidence_id: int) -> tuple:
    row = conn.execute(
        "SELECT e.*, c.assigned_to, c.case_number FROM rights_case_evidence e JOIN rights_cases c ON c.id = e.case_id WHERE e.id = ?",
        (evidence_id,),
    ).fetchone()
    if row is None:
        raise RightsError("Unknown evidence")
    if not _can_see_claimant(actor, row):
        raise PermissionError("assigned reviewer or rights admin only")
    meta = pii.decrypt_json(row["meta_enc"]) or {}
    data = pii.decrypt_bytes((pii.private_dir() / "rights_evidence" / row["storage_name"]).read_bytes())
    store.audit(conn, actor.id, actor.label, "evidence_viewed", row["case_number"], {"evidenceId": evidence_id})
    return meta.get("filename", "evidence"), meta.get("contentType", "application/octet-stream"), data


# ── Reminders and deadlines ─────────────────────────────────────────────────

# Most urgent first: each pass alerts once for the closest stage reached.
DEADLINE_ALERT_LEADS = (timedelta(0), timedelta(hours=24), timedelta(hours=72))


def run_reminders(conn: sqlite3.Connection, now: Optional[datetime] = None) -> dict:
    """Sends due reminders and alerts on admin-recorded deadlines. Internal only."""
    now = now or store.utc_now()
    sent = 0
    for r in conn.execute(
        """SELECT r.*, c.case_number, c.urgent FROM rights_case_reminders r JOIN rights_cases c ON c.id = r.case_id
           WHERE r.sent_at IS NULL AND r.cancelled_at IS NULL AND r.remind_at <= ?""",
        (store.iso(now),),
    ).fetchall():
        alerts.raise_alert(conn, case_id=r["case_id"], level="urgent" if r["urgent"] else "normal", kind="reminder",
                           message=f"Reminder for case {r['case_number']}: {r['note'] or 'follow up'}")
        conn.execute("UPDATE rights_case_reminders SET sent_at = ? WHERE id = ?", (store.iso(now), r["id"]))
        sent += 1
    from app.rights.policy import parse_ts

    deadline_alerts = 0
    for c in conn.execute(
        "SELECT * FROM rights_cases WHERE deadline_at IS NOT NULL AND status != 'closed'"
    ).fetchall():
        deadline = parse_ts(c["deadline_at"])
        for lead in DEADLINE_ALERT_LEADS:
            if now >= deadline - lead:
                kind = f"deadline_{int(lead.total_seconds() // 3600)}h"
                already = conn.execute(
                    "SELECT 1 FROM rights_alerts WHERE case_id = ? AND kind = ? AND message LIKE ?",
                    (c["id"], kind, f"%{c['deadline_at']}%"),
                ).fetchone()
                if not already:
                    label = "is overdue" if lead == timedelta(0) else f"is due within {int(lead.total_seconds() // 3600)} hours"
                    alerts.raise_alert(conn, case_id=c["id"], level="urgent", kind=kind,
                                       message=f"Deadline for case {c['case_number']} {label} ({c['deadline_at']}; source: {c['deadline_source']})")
                    deadline_alerts += 1
                break
    return {"remindersSent": sent, "deadlineAlerts": deadline_alerts}
