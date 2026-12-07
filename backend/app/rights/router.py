"""HTTP API for the copyright review system."""
from __future__ import annotations

import asyncio
import hashlib
import json
import logging
import os
from pathlib import Path
from typing import Any, Callable, Dict, List, Optional

from fastapi import APIRouter, Depends, File, Form, Header, HTTPException, Query, Request, UploadFile
from fastapi.responses import FileResponse, HTMLResponse, JSONResponse, Response

from app import database
from app.rights import alerts, auth, cases, inventory, service, store
from app.rights.auth import Staff

logger = logging.getLogger("bhaktidhara.rights")
STATIC_DIR = Path(__file__).resolve().parents[1] / "static"

_failed_auth = cases.RateLimiter([(3600, 30)])


def client_key(request: Request) -> str:
    for h in ("cf-connecting-ip", "x-real-ip"):
        v = request.headers.get(h)
        if v:
            return v.strip()
    fwd = request.headers.get("x-forwarded-for")
    if fwd:
        return fwd.split(",")[0].strip()
    return request.client.host if request.client else "unknown"


def request_territory(request: Request, override: Optional[str] = None) -> str:
    t = (request.headers.get("cf-ipcountry") or override or "").strip().upper()
    return t if len(t) == 2 and t.isalpha() else "ZZ"


def _with_conn(fn: Callable, *args, **kwargs):
    conn = store.connect(database.DB_PATH)
    try:
        result = fn(conn, *args, **kwargs)
        conn.commit()
        return result
    except BaseException:
        conn.rollback()
        raise
    finally:
        conn.close()


async def db_call(fn: Callable, *args, **kwargs):
    try:
        return await asyncio.to_thread(_with_conn, fn, *args, **kwargs)
    except service.RightsError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    except PermissionError as exc:
        if str(exc) == "rate_limited":
            raise HTTPException(status_code=429, detail="Too many reports. Please try again later.") from exc
        raise HTTPException(status_code=403, detail=str(exc)) from exc


def init_rights_sync(conn) -> dict:
    """Startup: apply the migration and index text the server itself publishes."""
    store.ensure_schema(conn)
    remote = inventory.load_remote_pages_from_db(Path(database.DB_PATH)) if Path(database.DB_PATH).exists() else []
    result = {
        "remote": store.index_pages(conn, [p for p in remote], "remote"),
        "web": store.index_pages(conn, inventory.load_web_pages(STATIC_DIR), "web"),
    }
    bundled_path = os.getenv("RIGHTS_BUNDLED_EXPORT", "").strip()
    if bundled_path and Path(bundled_path).is_file():
        result["bundled"] = store.index_pages(conn, inventory.load_bundled_pages(Path(bundled_path)), "bundled")
    return result


async def init_rights() -> dict:
    return await asyncio.to_thread(_with_conn, init_rights_sync)


async def current_staff(request: Request, x_rights_token: Optional[str] = Header(None)) -> Staff:
    key = client_key(request)
    if not _failed_auth.would_allow(key):
        raise HTTPException(status_code=429, detail="Too many failed attempts")
    staff = await asyncio.to_thread(_with_conn, auth.staff_for_token, x_rights_token)
    if staff is None:
        _failed_auth.allow(key)
        raise HTTPException(status_code=401, detail="Rights staff token required")
    return staff


def _body(payload: Dict[str, Any], key: str, default=None):
    return payload.get(key, default)


def build_router(require_admin: Callable) -> APIRouter:
    router = APIRouter(tags=["Copyright review"])

    # ── Public ──────────────────────────────────────────────────────────────

    @router.get("/api/v1/content-policy")
    async def content_policy(request: Request, surface: str = Query("app"), territory: str = Query("")):
        if surface not in ("app", "web"):
            raise HTTPException(status_code=400, detail="surface must be app or web")
        body = await db_call(service.content_policy, surface=surface, territory=request_territory(request, territory))
        etag = f'"{body["version"]}"'
        if (request.headers.get("if-none-match") or "").strip() == etag:
            return Response(status_code=304, headers={"ETag": etag})
        return JSONResponse(body, headers={"ETag": etag, "Cache-Control": "private, max-age=60", "Vary": "CF-IPCountry"})

    @router.post("/api/v1/rights/reports", status_code=201)
    async def public_report(request: Request, payload: Dict[str, Any]):
        surface = "web" if payload.get("surface") == "web" else "app"
        result = await db_call(cases.submit_public_report, payload, client_key=client_key(request), surface=surface)
        return {
            "caseNumber": result["caseNumber"],
            "message": "Received. A person will review your report. This receipt is not a decision.",
        }

    @router.get("/copyright-report", response_class=HTMLResponse, include_in_schema=False)
    async def report_form():
        return FileResponse(STATIC_DIR / "copyright-report.html", media_type="text/html",
                            headers={"X-Robots-Tag": "noindex"})

    # ── Staff accounts (shared admin secret only creates/revokes people) ─────

    @router.post("/api/v1/admin/rights/staff", dependencies=[Depends(require_admin)])
    async def create_staff(payload: Dict[str, Any]):
        def work(conn):
            sid, token = auth.create_staff(
                conn, name=str(payload.get("name") or ""), email=str(payload.get("email") or ""),
                role=str(payload.get("role") or ""), created_by="admin-secret",
                designated_contact=bool(payload.get("designatedContact")),
            )
            return {"staffId": sid, "token": token, "note": "Shown once. Store it in a password manager."}
        try:
            return await db_call(work)
        except ValueError as exc:
            raise HTTPException(status_code=400, detail=str(exc)) from exc

    @router.get("/api/v1/admin/rights/staff", dependencies=[Depends(require_admin)])
    async def list_staff():
        def work(conn):
            return [dict(r) for r in conn.execute(
                "SELECT id, name, email, role, active, is_designated_contact, created_at, revoked_at FROM rights_staff ORDER BY id"
            ).fetchall()]
        return {"staff": await db_call(work)}

    @router.delete("/api/v1/admin/rights/staff/{staff_id}", dependencies=[Depends(require_admin)])
    async def revoke_staff(staff_id: int):
        ok = await db_call(auth.revoke_staff, staff_id, "admin-secret")
        if not ok:
            raise HTTPException(status_code=404, detail="No active staff member with that id")
        return {"revoked": staff_id}

    # ── Staff tools ─────────────────────────────────────────────────────────

    @router.get("/admin/rights", response_class=HTMLResponse, include_in_schema=False)
    async def rights_admin_page():
        return FileResponse(STATIC_DIR / "rights-admin.html", media_type="text/html",
                            headers={"X-Robots-Tag": "noindex", "Cache-Control": "no-store"})

    @router.get("/api/v1/admin/rights/me")
    async def me(staff: Staff = Depends(current_staff)):
        return {"id": staff.id, "name": staff.name, "email": staff.email, "role": staff.role,
                "alertChannels": alerts.configured_channels()}

    @router.get("/api/v1/admin/rights/search")
    async def search(q: str = Query(...), staff: Staff = Depends(current_staff)):
        return await db_call(service.search_pages, q)

    @router.get("/api/v1/admin/rights/pages/{page_id:path}")
    async def page_detail(page_id: str, staff: Staff = Depends(current_staff)):
        def work(conn):
            d = service.describe_page(conn, page_id, store.load_policy_state(conn))
            if d is None:
                raise service.RightsError("Unknown page")
            return d
        return await db_call(work)

    @router.get("/api/v1/admin/rights/versions/{version_id}")
    async def version_detail(version_id: str, staff: Staff = Depends(current_staff)):
        return await db_call(service.version_detail, version_id)

    @router.post("/api/v1/admin/rights/pauses/preview")
    async def pause_preview(payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(service.preview_pause, staff, str(payload.get("targetType")), str(payload.get("target")),
                             str(payload.get("scope")))

    @router.post("/api/v1/admin/rights/pauses")
    async def pause_create(payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(
            service.create_pause, staff, target_type=str(payload.get("targetType")), target=str(payload.get("target")),
            scope=str(payload.get("scope")), reason=str(payload.get("reason") or ""),
            confirm_token=str(payload.get("confirmToken") or ""), case_id=payload.get("caseId"),
        )

    @router.get("/api/v1/admin/rights/pauses")
    async def pause_list(active: bool = Query(True), staff: Staff = Depends(current_staff)):
        return {"pauses": await db_call(service.list_pauses, active)}

    @router.post("/api/v1/admin/rights/pauses/{pause_id}/reviews")
    async def pause_review(pause_id: int, payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(service.record_restoration_review, staff, pause_id=pause_id,
                             findings=str(payload.get("findings") or ""), evidence_ref=str(payload.get("evidenceRef") or ""),
                             outcome=str(payload.get("outcome") or ""))

    @router.post("/api/v1/admin/rights/pauses/{pause_id}/restore")
    async def pause_restore(pause_id: int, payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(service.restore_pause, staff, pause_id=pause_id, review_id=int(payload.get("reviewId") or 0))

    @router.post("/api/v1/admin/rights/decisions")
    async def decision(payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(
            service.record_decision, staff,
            version_id=str(payload.get("versionId") or ""), status=str(payload.get("status") or ""),
            evidence_kind=str(payload.get("evidenceKind") or ""), evidence_summary=str(payload.get("evidenceSummary") or ""),
            source_reference=str(payload.get("sourceReference") or ""), evidence_ref=str(payload.get("evidenceRef") or ""),
            licence_id=payload.get("licenceId"), permitted_uses=payload.get("permittedUses") or [],
            territories=payload.get("territories") or [], expires_at=payload.get("expiresAt"),
            page_scope=payload.get("pageScope") or ["*"], notes=str(payload.get("notes") or ""),
            attestation=bool(payload.get("attestation")),
        )

    @router.get("/api/v1/admin/rights/licences")
    async def licences(staff: Staff = Depends(current_staff)):
        def work(conn):
            out = []
            for r in conn.execute("SELECT * FROM rights_licences ORDER BY id DESC").fetchall():
                d = dict(r)
                d["versions"] = [dict(v) for v in conn.execute(
                    "SELECT version_id, agreement_clause FROM rights_licence_versions WHERE licence_id = ?", (r["id"],)
                ).fetchall()]
                out.append(d)
            return out
        return {"licences": await db_call(work)}

    @router.post("/api/v1/admin/rights/licences")
    async def licence_create(payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(
            service.create_licence, staff, reference=str(payload.get("reference") or ""),
            licensor=str(payload.get("licensor") or ""), agreement_summary=str(payload.get("agreementSummary") or ""),
            evidence_ref=str(payload.get("evidenceRef") or ""), territories=payload.get("territories") or [],
            permitted_uses=payload.get("permittedUses") or [], signed_at=payload.get("signedAt"),
            starts_at=payload.get("startsAt"), expires_at=payload.get("expiresAt"),
        )

    @router.post("/api/v1/admin/rights/licences/{licence_id}/versions")
    async def licence_add_version(licence_id: int, payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(service.add_licence_version, staff, licence_id=licence_id,
                             version_id=str(payload.get("versionId") or ""),
                             agreement_clause=str(payload.get("agreementClause") or ""))

    @router.post("/api/v1/admin/rights/licences/{licence_id}/revoke")
    async def licence_revoke(licence_id: int, payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(service.revoke_licence, staff, licence_id=licence_id, reason=str(payload.get("reason") or ""))

    @router.post("/api/v1/admin/rights/links")
    async def link(payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(service.link_texts, staff, child_version_id=str(payload.get("childVersionId") or ""),
                             parent_version_id=str(payload.get("parentVersionId") or ""),
                             relation=str(payload.get("relation") or ""))

    @router.get("/api/v1/admin/rights/settings")
    async def settings(staff: Staff = Depends(current_staff)):
        return await db_call(service.settings_view)

    @router.post("/api/v1/admin/rights/settings/impact-preview")
    async def impact(payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(service.impact_preview, staff, str(payload.get("surface") or "app"),
                             str(payload.get("territory") or "IN").upper())

    @router.post("/api/v1/admin/rights/settings/enforcement")
    async def enforcement(payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(service.set_enforcement, staff, surface=str(payload.get("surface") or ""),
                             enabled=bool(payload.get("enabled")), impact_token=str(payload.get("impactToken") or ""),
                             confirm_phrase=str(payload.get("confirmPhrase") or ""))

    @router.post("/api/v1/admin/rights/settings/preview")
    async def preview(payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(service.set_preview, staff, bool(payload.get("enabled")))

    @router.get("/api/v1/admin/rights/cases")
    async def case_list(status: Optional[str] = Query(None), staff: Staff = Depends(current_staff)):
        return {"cases": await db_call(cases.list_cases, staff, status=status)}

    @router.post("/api/v1/admin/rights/cases")
    async def case_log(payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(cases.log_notice, staff, payload)

    @router.get("/api/v1/admin/rights/cases/{case_id}")
    async def case_get(case_id: int, staff: Staff = Depends(current_staff)):
        return await db_call(cases.get_case, staff, case_id)

    @router.patch("/api/v1/admin/rights/cases/{case_id}")
    async def case_update(case_id: int, payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(cases.update_case, staff, case_id, payload)

    @router.post("/api/v1/admin/rights/cases/{case_id}/notes")
    async def case_note(case_id: int, payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(cases.add_note, staff, case_id, str(payload.get("note") or ""))

    @router.post("/api/v1/admin/rights/cases/{case_id}/reminders")
    async def case_reminder(case_id: int, payload: Dict[str, Any], staff: Staff = Depends(current_staff)):
        return await db_call(cases.add_reminder, staff, case_id, str(payload.get("remindAt") or ""),
                             str(payload.get("note") or ""))

    @router.post("/api/v1/admin/rights/cases/{case_id}/evidence")
    async def case_evidence(case_id: int, file: UploadFile = File(...), note: str = Form(""),
                            staff: Staff = Depends(current_staff)):
        data = await file.read(cases.MAX_EVIDENCE_BYTES + 1)
        return await db_call(cases.add_evidence, staff, case_id, filename=file.filename or "evidence",
                             content_type=file.content_type or "", data=data, note=note)

    @router.get("/api/v1/admin/rights/evidence/{evidence_id}")
    async def evidence_get(evidence_id: int, staff: Staff = Depends(current_staff)):
        name, ctype, data = await db_call(cases.read_evidence, staff, evidence_id)
        safe = "".join(c for c in name if c.isalnum() or c in "._- ")[:100] or "evidence"
        return Response(content=data, media_type=ctype,
                        headers={"Content-Disposition": f'attachment; filename="{safe}"', "Cache-Control": "no-store"})

    @router.get("/api/v1/admin/rights/alerts")
    async def alert_list(all: bool = Query(False), staff: Staff = Depends(current_staff)):
        return {"alerts": await db_call(alerts.list_alerts, all), "channels": alerts.configured_channels()}

    @router.post("/api/v1/admin/rights/alerts/{alert_id}/ack")
    async def alert_ack(alert_id: int, staff: Staff = Depends(current_staff)):
        return {"acknowledged": await db_call(alerts.acknowledge, alert_id, staff.id)}

    @router.get("/api/v1/admin/rights/audit")
    async def audit_log(limit: int = Query(200, le=1000), staff: Staff = Depends(current_staff)):
        if not staff.has("rights_admin"):
            raise HTTPException(status_code=403, detail="rights_admin role required")
        def work(conn):
            return [dict(r) for r in conn.execute("SELECT * FROM rights_audit ORDER BY id DESC LIMIT ?", (limit,)).fetchall()]
        return {"audit": await db_call(work)}

    @router.get("/api/v1/admin/rights/inventory/summary")
    async def inventory_summary(staff: Staff = Depends(current_staff)):
        def work(conn):
            q = lambda sql: conn.execute(sql).fetchone()[0]  # noqa: E731
            return {
                "pagesByOrigin": {r[0]: r[1] for r in conn.execute(
                    "SELECT origin, COUNT(*) FROM rights_pages WHERE present = 1 GROUP BY origin").fetchall()},
                "versions": q("SELECT COUNT(*) FROM rights_text_versions"),
                "pendingVersions": q("SELECT COUNT(*) FROM rights_text_versions WHERE publication_state = 'pending_review'"),
                "activeDecisions": q("SELECT COUNT(*) FROM rights_decisions WHERE active = 1"),
                "activePauses": q("SELECT COUNT(*) FROM rights_pauses WHERE active = 1"),
                "openCases": q("SELECT COUNT(*) FROM rights_cases WHERE status != 'closed'"),
                "settings": service.settings_view(conn),
            }
        return await db_call(work)

    @router.get("/api/v1/admin/rights/pending")
    async def pending(staff: Staff = Depends(current_staff)):
        def work(conn):
            return [
                {**dict(r), "pages": store.pages_for_version(conn, r["version_id"])}
                for r in conn.execute(
                    """SELECT version_id, roles_json, char_count, first_seen_at, substr(canonical_text, 1, 120) AS preview
                       FROM rights_text_versions WHERE publication_state = 'pending_review' ORDER BY first_seen_at DESC"""
                ).fetchall()
            ]
        return {"pending": await db_call(work)}

    @router.post("/api/v1/admin/rights/inventory/bundled")
    async def upload_bundled(file: UploadFile = File(...), staff: Staff = Depends(current_staff)):
        if not staff.has("rights_admin"):
            raise HTTPException(status_code=403, detail="rights_admin role required")
        raw = await file.read(50 * 1024 * 1024)
        tmp = Path(database.DB_PATH).resolve().parent / "private" / "bundled_lyric_pages.upload.json"
        tmp.parent.mkdir(parents=True, exist_ok=True)
        tmp.write_bytes(raw)
        try:
            pages = inventory.load_bundled_pages(tmp)
        except (ValueError, KeyError) as exc:
            raise HTTPException(status_code=400, detail=f"Not an export from tool/export_lyric_pages.dart: {exc}") from exc
        def work(conn):
            stats = store.index_pages(conn, pages, "bundled")
            store.audit(conn, staff.id, staff.label, "bundled_inventory_indexed", "", stats)
            return stats
        return await db_call(work)

    # ── Admin Panel 1-click toggle for all 103 protected & folk lyrics ───────

    @router.get("/api/v1/admin/catalog/lyrics-guard", dependencies=[Depends(require_admin)])
    async def catalog_lyrics_guard_status():
        return await db_call(service.lyrics_guard_status)

    @router.post("/api/v1/admin/catalog/lyrics-guard/bulk", dependencies=[Depends(require_admin)])
    async def catalog_lyrics_guard_bulk(payload: Dict[str, Any]):
        if "visible" in payload and isinstance(payload.get("visible"), bool):
            held = not payload["visible"]
        elif "held" in payload and isinstance(payload.get("held"), bool):
            held = payload["held"]
        else:
            raise HTTPException(status_code=400, detail="boolean 'held' or 'visible' field required")
        return await db_call(service.set_lyrics_guard_bulk, held=held)

    @router.put("/api/v1/admin/catalog/lyrics-guard/items/{song_id}", dependencies=[Depends(require_admin)])
    async def catalog_lyrics_guard_item(song_id: str, payload: Dict[str, Any]):
        if "held" not in payload or not isinstance(payload.get("held"), bool):
            raise HTTPException(status_code=400, detail="boolean 'held' field required")
        try:
            return await db_call(service.set_lyrics_guard_item, item_id=song_id, held=payload["held"])
        except KeyError as exc:
            raise HTTPException(status_code=404, detail="Unknown lyrics-guard item") from exc

    return router


# ── Hooks used by main.py ───────────────────────────────────────────────────

async def filter_public_catalog(body: dict, etag: str, request: Request):
    territory = request_territory(request)
    new_body, stamp = await asyncio.to_thread(_with_conn, service.filter_catalog_body, body, territory=territory)
    if stamp == "none":
        return new_body, etag
    combined = hashlib.sha1(f"{etag}|{stamp}".encode()).hexdigest()[:16]
    return new_body, f'"{combined}"'


async def on_remote_aarti_saved(row: dict) -> dict:
    return await asyncio.to_thread(_with_conn, service.index_remote_payload, row.get("aarti") or {}, bool(row.get("enabled", True)))


async def render_web_lyrics(path: str) -> Response:
    filename = inventory.WEB_LYRIC_PAGES[path]
    html_text = (STATIC_DIR / filename).read_text(encoding="utf-8")
    code, out = await asyncio.to_thread(_with_conn, service.render_web_page, path, html_text)
    return HTMLResponse(out, status_code=code, headers={"Cache-Control": "public, max-age=300"})


async def run_rights_reminders() -> None:
    try:
        result = await asyncio.to_thread(_with_conn, cases.run_reminders)
        if result["remindersSent"] or result["deadlineAlerts"]:
            logger.info("rights reminders: %s", result)
    except Exception:  # noqa: BLE001
        logger.exception("rights reminder job failed")
