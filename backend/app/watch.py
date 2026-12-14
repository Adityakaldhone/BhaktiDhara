"""Watch tab: a feed of devotional videos.

Two kinds of video, mixed in one feed:
  * ``youtube`` - an embeddable YouTube video, played in YouTube's own player
    inside the app. The creator keeps the views and the ads. Only videos whose
    owner allows embedding can be added (checked through YouTube oEmbed).
  * ``own`` - an MP4 you own, uploaded here and streamed from this server or R2.

Every video records ``source_note`` (who owns it / why we may show it) so the
admin panel always shows the rights basis next to the video.
"""
from __future__ import annotations

import asyncio
import logging
import re
import secrets
from pathlib import Path
from typing import Any, Dict, List, Optional

import aiosqlite
import httpx
from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, UploadFile, status
from fastapi.responses import FileResponse, RedirectResponse
from pydantic import BaseModel

from app.database import DB_PATH, log_admin_action, utc_now_iso
from app.greetings import (
    MEDIA_DIR as GREETING_MEDIA_DIR,
    R2_PUBLIC_URL,
    _delete_files as _delete_image_files,
    _delete_from_r2,
    _is_r2_active,
    _media_url as _image_url,
    _process_upload,
    _upload_to_r2,
)

logger = logging.getLogger("bhaktidhara.watch")

VIDEO_DIR = GREETING_MEDIA_DIR.parent / "watch"
VIDEO_URL_PREFIX = "/api/v1/watch/media"
VIDEO_FILE_RE = re.compile(r"^[a-f0-9]{32}\.mp4$")
YOUTUBE_ID_RE = re.compile(r"^[A-Za-z0-9_-]{11}$")
MAX_VIDEO_BYTES = 200 * 1024 * 1024  # nginx client_max_body_size must allow this too
MAX_POSTER_BYTES = 3 * 1024 * 1024
LANGS = {"all", "mr", "hi", "en"}
KINDS = {"youtube", "own"}


async def init_watch_db() -> None:
    VIDEO_DIR.mkdir(parents=True, exist_ok=True)
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute("""
            CREATE TABLE IF NOT EXISTS watch_videos (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                kind TEXT NOT NULL,
                youtube_id TEXT,
                video_file TEXT,
                poster_file TEXT,
                title_mr TEXT DEFAULT '',
                title_hi TEXT DEFAULT '',
                title_en TEXT DEFAULT '',
                channel TEXT DEFAULT '',
                deity TEXT DEFAULT '',
                lang TEXT DEFAULT 'all',
                vertical INTEGER DEFAULT 0,
                source_note TEXT DEFAULT '',
                active INTEGER DEFAULT 1,
                sort_order INTEGER DEFAULT 0,
                views INTEGER DEFAULT 0,
                created_at TIMESTAMP NOT NULL
            )
        """)
        for column in ("series_key TEXT DEFAULT ''", "episode INTEGER DEFAULT 0", "episodes_total INTEGER DEFAULT 0"):
            try:
                await db.execute(f"ALTER TABLE watch_videos ADD COLUMN {column}")
            except Exception:
                pass  # already there
        await db.execute(
            "CREATE INDEX IF NOT EXISTS idx_watch_videos_live ON watch_videos(active, sort_order, id)"
        )
        await db.execute(
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_watch_videos_yt ON watch_videos(youtube_id) WHERE youtube_id IS NOT NULL"
        )
        await db.commit()


# ── Helpers ──────────────────────────────────────────────────────────────────

def parse_youtube_id(value: str) -> Optional[str]:
    """Video id from a bare id or any common YouTube URL (watch, youtu.be,
    shorts, embed, live). None when it isn't one."""
    value = (value or "").strip()
    if YOUTUBE_ID_RE.match(value):
        return value
    patterns = (
        r"(?:youtube\.com/(?:watch\?(?:.*&)?v=|shorts/|embed/|live/|v/)|youtu\.be/)([A-Za-z0-9_-]{11})",
    )
    for pattern in patterns:
        m = re.search(pattern, value)
        if m:
            return m.group(1)
    return None


def is_shorts_url(value: str) -> bool:
    return "/shorts/" in (value or "")


async def youtube_oembed(video_id: str) -> Dict[str, Any]:
    """Title and channel of an embeddable video. Raises ValueError when the
    video is private, removed, or its owner has switched off embedding."""
    url = "https://www.youtube.com/oembed"
    params = {"url": f"https://www.youtube.com/watch?v={video_id}", "format": "json"}
    try:
        async with httpx.AsyncClient(timeout=10) as client:
            res = await client.get(url, params=params)
    except httpx.HTTPError as e:
        raise ValueError(f"Could not reach YouTube: {e}") from e
    if res.status_code in (401, 403):
        raise ValueError("The owner of this video does not allow embedding")
    if res.status_code == 404:
        raise ValueError("Video not found or private")
    if res.status_code != 200:
        raise ValueError(f"YouTube answered {res.status_code}")
    data = res.json()
    return {"title": str(data.get("title", ""))[:200], "channel": str(data.get("author_name", ""))[:120]}


def _video_url(file_name: str) -> str:
    if _is_r2_active() and R2_PUBLIC_URL:
        return f"{R2_PUBLIC_URL}/watch/{file_name}"
    return f"{VIDEO_URL_PREFIX}/{file_name}"


def _title(row, lang: str) -> str:
    by_lang = {"mr": row["title_mr"], "hi": row["title_hi"], "en": row["title_en"]}
    return (by_lang.get(lang) or row["title_en"] or row["title_hi"] or row["title_mr"] or "").strip()


def video_json(row, lang: str) -> Dict[str, Any]:
    kind = row["kind"]
    poster = row["poster_file"]
    if poster:
        poster_url = _image_url(poster)
    elif kind == "youtube":
        poster_url = f"https://i.ytimg.com/vi/{row['youtube_id']}/hqdefault.jpg"
    else:
        poster_url = None
    return {
        "id": row["id"],
        "kind": kind,
        "youtubeId": row["youtube_id"] if kind == "youtube" else None,
        "videoUrl": _video_url(row["video_file"]) if kind == "own" and row["video_file"] else None,
        "posterUrl": poster_url,
        "title": _title(row, lang),
        "channel": row["channel"] or "",
        "deity": row["deity"] or "",
        "vertical": bool(row["vertical"]),
        "series": _series_json(row, lang),
    }


def _series_json(row, lang: str) -> Optional[Dict[str, Any]]:
    """Series name and episode number for katha episodes; None otherwise."""
    keys = row.keys()
    key = row["series_key"] if "series_key" in keys else ""
    if not key:
        return None
    from app.katha_videos import STORIES

    story = STORIES.get(key)
    return {
        "key": key,
        "title": story.title(lang) if story else key,
        "episode": row["episode"],
        "episodes": row["episodes_total"],
    }


def _admin_json(row) -> Dict[str, Any]:
    data = video_json(row, "en")
    data.update({
        "titleMr": row["title_mr"], "titleHi": row["title_hi"], "titleEn": row["title_en"],
        "lang": row["lang"], "sourceNote": row["source_note"], "active": bool(row["active"]),
        "sortOrder": row["sort_order"], "views": row["views"], "createdAt": row["created_at"],
    })
    return data


def _clean_lang(lang: str) -> str:
    lang = (lang or "all").lower().strip()
    return lang if lang in LANGS else "all"


def _clean_text(value: Optional[str], limit: int) -> str:
    return (value or "").strip()[:limit]


async def _save_video_stream(upload: UploadFile) -> str:
    """Streams the upload to disk in 1 MB chunks, checking size and that it
    looks like an MP4 (an 'ftyp' box near the start). Returns the file name."""
    VIDEO_DIR.mkdir(parents=True, exist_ok=True)
    name = f"{secrets.token_hex(16)}.mp4"
    path = VIDEO_DIR / name
    size = 0
    head = b""
    try:
        with open(path, "wb") as out:
            while True:
                chunk = await upload.read(1024 * 1024)
                if not chunk:
                    break
                if len(head) < 16:
                    head += chunk[: 16 - len(head)]
                size += len(chunk)
                if size > MAX_VIDEO_BYTES:
                    raise HTTPException(status_code=413, detail="Video is larger than 200 MB")
                out.write(chunk)
        if size == 0 or b"ftyp" not in head:
            raise HTTPException(status_code=400, detail="Only MP4 videos are supported")
    except BaseException:
        path.unlink(missing_ok=True)
        raise
    if _is_r2_active():
        await asyncio.to_thread(_upload_to_r2, path, f"watch/{name}", "video/mp4")
    return name


def _delete_video_file(name: Optional[str]) -> None:
    if not name or not VIDEO_FILE_RE.match(name):
        return
    try:
        (VIDEO_DIR / name).unlink(missing_ok=True)
    except OSError as e:
        logger.warning("Could not delete %s: %s", name, e)
    if _is_r2_active():
        _delete_from_r2(f"watch/{name}")


# ── Public API ───────────────────────────────────────────────────────────────

public_router = APIRouter()


@public_router.get("/api/v1/watch/videos")
async def public_videos(
    lang: str = Query("mr"),
    deity: str = Query(""),
    offset: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=50),
):
    lang = _clean_lang(lang)
    where = "active = 1 AND lang IN (?, 'all')"
    args: List[Any] = [lang]
    if deity.strip():
        where += " AND deity = ?"
        args.append(deity.strip())
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute(
            f"SELECT * FROM watch_videos WHERE {where} ORDER BY sort_order, id DESC LIMIT ? OFFSET ?",
            (*args, limit + 1, offset),
        ) as cur:
            rows = await cur.fetchall()
        deities: List[Dict[str, Any]] = []
        if offset == 0:
            async with db.execute(
                """SELECT deity, COUNT(*) AS n FROM watch_videos
                   WHERE active = 1 AND lang IN (?, 'all') AND deity != ''
                   GROUP BY deity ORDER BY n DESC""",
                (lang,),
            ) as cur:
                deities = [{"deity": r["deity"], "count": r["n"]} for r in await cur.fetchall()]
    has_more = len(rows) > limit
    rows = rows[:limit]
    return {
        "videos": [video_json(r, lang) for r in rows],
        "hasMore": has_more,
        "nextOffset": offset + len(rows),
        "deities": deities,
    }


@public_router.post("/api/v1/watch/videos/{video_id}/view")
async def public_record_view(video_id: int):
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute("UPDATE watch_videos SET views = views + 1 WHERE id = ? AND active = 1", (video_id,))
        await db.commit()
    return {"status": "ok"}


@public_router.get(VIDEO_URL_PREFIX + "/{file_name}", include_in_schema=False)
async def serve_video(file_name: str):
    if not VIDEO_FILE_RE.match(file_name):
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND)
    path = VIDEO_DIR / file_name
    if path.is_file():
        # FileResponse answers Range requests, so the player can seek.
        return FileResponse(path, media_type="video/mp4", headers={"Cache-Control": "public, max-age=86400"})
    if _is_r2_active() and R2_PUBLIC_URL:
        return RedirectResponse(url=f"{R2_PUBLIC_URL}/watch/{file_name}", status_code=307)
    raise HTTPException(status_code=status.HTTP_404_NOT_FOUND)


# ── Admin API ────────────────────────────────────────────────────────────────

class YoutubeVideoCreate(BaseModel):
    url: str
    deity: str = ""
    lang: str = "all"
    vertical: Optional[bool] = None
    titleMr: str = ""
    titleHi: str = ""
    titleEn: str = ""
    sourceNote: str = ""


class VideoUpdate(BaseModel):
    titleMr: Optional[str] = None
    titleHi: Optional[str] = None
    titleEn: Optional[str] = None
    deity: Optional[str] = None
    lang: Optional[str] = None
    vertical: Optional[bool] = None
    sourceNote: Optional[str] = None
    active: Optional[bool] = None
    sortOrder: Optional[int] = None


def build_admin_router(require_admin) -> APIRouter:
    router = APIRouter(prefix="/api/v1/admin/watch", dependencies=[Depends(require_admin)])

    @router.get("/videos")
    async def admin_videos():
        async with aiosqlite.connect(DB_PATH) as db:
            db.row_factory = aiosqlite.Row
            async with db.execute("SELECT * FROM watch_videos ORDER BY sort_order, id DESC") as cur:
                rows = await cur.fetchall()
        return {"videos": [_admin_json(r) for r in rows]}

    @router.post("/videos/youtube")
    async def admin_add_youtube(payload: YoutubeVideoCreate):
        video_id = parse_youtube_id(payload.url)
        if not video_id:
            raise HTTPException(status_code=400, detail="Not a YouTube video link or id")
        try:
            meta = await youtube_oembed(video_id)
        except ValueError as e:
            raise HTTPException(status_code=400, detail=str(e))
        vertical = payload.vertical if payload.vertical is not None else is_shorts_url(payload.url)
        title_en = _clean_text(payload.titleEn, 200) or meta["title"]
        note = _clean_text(payload.sourceNote, 300) or f"YouTube embed · {meta['channel']}"
        try:
            async with aiosqlite.connect(DB_PATH) as db:
                cur = await db.execute(
                    """INSERT INTO watch_videos
                       (kind, youtube_id, title_mr, title_hi, title_en, channel, deity, lang, vertical, source_note, created_at)
                       VALUES ('youtube', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
                    (
                        video_id,
                        _clean_text(payload.titleMr, 200) or title_en,
                        _clean_text(payload.titleHi, 200) or title_en,
                        title_en,
                        meta["channel"],
                        _clean_text(payload.deity, 60),
                        _clean_lang(payload.lang),
                        int(bool(vertical)),
                        note,
                        utc_now_iso(),
                    ),
                )
                await db.commit()
        except aiosqlite.IntegrityError:
            raise HTTPException(status_code=409, detail="This video is already in the Watch feed")
        await log_admin_action("watch_add_youtube", video_id)
        return {"status": "ok", "id": cur.lastrowid, "title": title_en, "channel": meta["channel"]}

    @router.post("/videos/upload")
    async def admin_upload_video(
        file: UploadFile = File(...),
        poster: Optional[UploadFile] = File(None),
        titleEn: str = Form(...),
        titleMr: str = Form(""),
        titleHi: str = Form(""),
        deity: str = Form(""),
        lang: str = Form("all"),
        vertical: bool = Form(True),
        sourceNote: str = Form(...),
    ):
        if not sourceNote.strip():
            raise HTTPException(status_code=400, detail="Say who owns this video (source note)")
        poster_files: Dict[str, Any] = {}
        if poster is not None and poster.filename:
            raw = await poster.read(MAX_POSTER_BYTES + 1)
            if len(raw) > MAX_POSTER_BYTES:
                raise HTTPException(status_code=413, detail="Poster image is larger than 3 MB")
            try:
                poster_files = await asyncio.to_thread(_process_upload, raw)
            except ValueError as e:
                raise HTTPException(status_code=400, detail=str(e))
        try:
            video_name = await _save_video_stream(file)
        except BaseException:
            if poster_files:
                _delete_image_files(poster_files["hd_file"], poster_files["thumb_file"])
            raise
        title_en = _clean_text(titleEn, 200)
        async with aiosqlite.connect(DB_PATH) as db:
            cur = await db.execute(
                """INSERT INTO watch_videos
                   (kind, video_file, poster_file, title_mr, title_hi, title_en, deity, lang, vertical, source_note, created_at)
                   VALUES ('own', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
                (
                    video_name,
                    poster_files.get("hd_file"),
                    _clean_text(titleMr, 200) or title_en,
                    _clean_text(titleHi, 200) or title_en,
                    title_en,
                    _clean_text(deity, 60),
                    _clean_lang(lang),
                    int(vertical),
                    _clean_text(sourceNote, 300),
                    utc_now_iso(),
                ),
            )
            await db.commit()
        if poster_files:
            # Only the HD poster is used; drop the thumbnail copy.
            _delete_image_files(poster_files["thumb_file"])
        await log_admin_action("watch_upload_video", video_name)
        return {"status": "ok", "id": cur.lastrowid}

    @router.patch("/videos/{video_id}")
    async def admin_update_video(video_id: int, payload: VideoUpdate):
        updates: Dict[str, Any] = {}
        for field, column, limit in (
            ("titleMr", "title_mr", 200), ("titleHi", "title_hi", 200), ("titleEn", "title_en", 200),
            ("deity", "deity", 60), ("sourceNote", "source_note", 300),
        ):
            value = getattr(payload, field)
            if value is not None:
                updates[column] = _clean_text(value, limit)
        if payload.lang is not None:
            updates["lang"] = _clean_lang(payload.lang)
        if payload.vertical is not None:
            updates["vertical"] = int(payload.vertical)
        if payload.active is not None:
            updates["active"] = int(payload.active)
        if payload.sortOrder is not None:
            updates["sort_order"] = payload.sortOrder
        if not updates:
            return {"status": "ok"}
        sets = ", ".join(f"{k} = ?" for k in updates)
        async with aiosqlite.connect(DB_PATH) as db:
            cur = await db.execute(f"UPDATE watch_videos SET {sets} WHERE id = ?", (*updates.values(), video_id))
            await db.commit()
        if cur.rowcount == 0:
            raise HTTPException(status_code=404, detail="Video not found")
        await log_admin_action("watch_update_video", str(video_id))
        return {"status": "ok"}

    @router.delete("/videos/{video_id}")
    async def admin_delete_video(video_id: int):
        async with aiosqlite.connect(DB_PATH) as db:
            db.row_factory = aiosqlite.Row
            async with db.execute("SELECT * FROM watch_videos WHERE id = ?", (video_id,)) as cur:
                row = await cur.fetchone()
            if not row:
                raise HTTPException(status_code=404, detail="Video not found")
            await db.execute("DELETE FROM watch_videos WHERE id = ?", (video_id,))
            await db.commit()
        _delete_video_file(row["video_file"])
        if row["poster_file"]:
            _delete_image_files(row["poster_file"])
        await log_admin_action("watch_delete_video", str(video_id))
        return {"status": "ok"}

    return router
