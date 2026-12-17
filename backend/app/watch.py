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
        for column in (
            "series_key TEXT DEFAULT ''", "episode INTEGER DEFAULT 0", "episodes_total INTEGER DEFAULT 0",
            # Channel sync (watch_channels.py): which channel a video came from,
            # whether it is live / waiting for review, and when YouTube last
            # confirmed it is still public and embeddable.
            "channel_id TEXT DEFAULT ''", "status TEXT DEFAULT 'live'",
            "published_at TEXT DEFAULT ''", "checked_at TEXT DEFAULT ''",
            # 1 when the admin pressed Skip, so automatic re-checks leave it alone.
            "skipped_by_admin INTEGER DEFAULT 0",
            # aarti, bhajan, mantra, katha or '' (guessed from the title);
            # NULL until fill_topics() has looked at it.
            "topic TEXT",
            # Hearts given in the app (not YouTube's likes).
            "likes INTEGER DEFAULT 0",
        ):
            try:
                await db.execute(f"ALTER TABLE watch_videos ADD COLUMN {column}")
            except Exception:
                pass  # already there
        await db.execute(
            "CREATE INDEX IF NOT EXISTS idx_watch_videos_live ON watch_videos(active, sort_order, id)"
        )
        # Kinds are only ever guessed from titles, so guess them all again on
        # start: a word added to watch_channels.TOPIC_WORDS reaches old videos.
        await db.execute("UPDATE watch_videos SET topic = NULL")
        await db.execute("CREATE INDEX IF NOT EXISTS idx_watch_videos_channel ON watch_videos(channel_id, status)")
        await db.execute("""
            CREATE TABLE IF NOT EXISTS watch_channels (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                channel_id TEXT NOT NULL UNIQUE,
                handle TEXT DEFAULT '',
                title TEXT DEFAULT '',
                avatar_url TEXT DEFAULT '',
                trusted INTEGER DEFAULT 0,
                active INTEGER DEFAULT 1,
                deity TEXT DEFAULT '',
                lang TEXT DEFAULT 'all',
                last_synced_at TEXT DEFAULT '',
                last_error TEXT DEFAULT '',
                created_at TEXT NOT NULL
            )
        """)
        await db.execute(
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_watch_videos_yt ON watch_videos(youtube_id) WHERE youtube_id IS NOT NULL"
        )
        await db.commit()
        while await fill_topics(db):
            pass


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
        "channelId": _col(row, "channel_id"),
        "channelAvatar": _col(row, "channel_avatar"),
        "channelUrl": f"https://www.youtube.com/channel/{_col(row, 'channel_id')}" if _col(row, "channel_id") else None,
        "deity": row["deity"] or "",
        "vertical": bool(row["vertical"]),
        "topic": _col(row, "topic"),
        "likes": int(row["likes"] or 0) if "likes" in row.keys() else 0,
        "publishedAt": _col(row, "published_at") or None,
        "series": _series_json(row, lang),
    }


def _col(row, name: str) -> str:
    """A column that older rows or plain SELECTs may not carry."""
    return (row[name] or "") if name in row.keys() else ""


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
        "status": _col(row, "status") or "live",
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

async def fill_topics(db) -> int:
    """Guess the kind of every video not looked at yet. Every way a video is
    added leaves topic NULL, and a title edit resets it, so this one place
    keeps them all labelled."""
    from app.watch_channels import guess_topic

    async with db.execute(
        "SELECT id, title_en, title_hi, title_mr FROM watch_videos WHERE topic IS NULL LIMIT 500"
    ) as cur:
        rows = await cur.fetchall()
    for r in rows:
        title = " ".join(x or "" for x in (r[1], r[2], r[3]))
        await db.execute("UPDATE watch_videos SET topic = ? WHERE id = ?", (guess_topic(title), r[0]))
    if rows:
        await db.commit()
    return len(rows)


public_router = APIRouter()


# Shown to the public: live, not hidden, and from a channel that is switched
# on (videos added one by one have no channel).
_LIVE = """v.active = 1 AND v.status = 'live' AND v.lang IN (?, 'all')
    AND (v.channel_id = '' OR EXISTS (
        SELECT 1 FROM watch_channels c WHERE c.channel_id = v.channel_id AND c.active = 1))"""
FORMATS = {"short": " AND v.vertical = 1", "long": " AND v.vertical = 0"}


@public_router.get("/api/v1/watch/videos")
async def public_videos(
    lang: str = Query("mr"),
    deity: str = Query(""),
    format: str = Query("", description="short, long, or empty for both"),
    topic: str = Query("", description="aarti, bhajan, mantra, katha, or empty for all"),
    q: str = Query("", max_length=80, description="words in the title or channel name"),
    channel: str = Query("", max_length=40, description="one YouTube channel id (UC...)"),
    order: str = Query("", description="new: strictly newest first; empty: newest, taking turns between channels"),
    offset: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=50),
):
    lang = _clean_lang(lang)
    fmt = FORMATS.get(format.strip().lower(), "")
    where = _LIVE + fmt
    args: List[Any] = [lang]
    if deity.strip():
        where += " AND v.deity = ?"
        args.append(deity.strip())
    if channel.strip():
        where += " AND v.channel_id = ?"
        args.append(channel.strip())
    if topic.strip():
        where += " AND v.topic = ?"
        args.append(topic.strip().lower())
    words = [w for w in re.split(r"\s+", q.strip())[:5] if w]
    if words:
        def like(w: str) -> str:
            return "%" + w.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%"
        each = []
        for w in words:
            each.append("(v.title_mr LIKE ? ESCAPE '\\' OR v.title_hi LIKE ? ESCAPE '\\'"
                        " OR v.title_en LIKE ? ESCAPE '\\' OR v.channel LIKE ? ESCAPE '\\')")
            args.extend([like(w)] * 4)
        # A channel name typed without its spaces ("jivanrang") or its
        # YouTube handle finds the channel's videos too.
        squashed = like("".join(words))
        where += (" AND ((" + " AND ".join(each) + ") OR REPLACE(v.channel, ' ', '') LIKE ? ESCAPE '\\'"
                  " OR v.channel_id IN (SELECT channel_id FROM watch_channels WHERE handle LIKE ? ESCAPE '\\'))")
        args.extend([squashed, squashed])
    newest = "COALESCE(NULLIF(published_at, ''), created_at) DESC, id DESC"
    # "new" (the home shelves and the endless feed): the newest upload always
    # comes first, whichever channel it is from. Otherwise newest first, but
    # taking turns between channels, so one busy channel cannot fill the
    # feed: every channel's newest video, then every channel's second newest.
    ordering = f"sort_order, {newest}" if order.strip().lower() == "new" else f"sort_order, turn, {newest}"
    query = f"""
        SELECT * FROM (
            SELECT v.*, c.avatar_url AS channel_avatar,
                   ROW_NUMBER() OVER (
                       PARTITION BY CASE WHEN v.channel_id = '' THEN 'v' || v.id ELSE v.channel_id END
                       ORDER BY COALESCE(NULLIF(v.published_at, ''), v.created_at) DESC, v.id DESC
                   ) AS turn
            FROM watch_videos v LEFT JOIN watch_channels c ON c.channel_id = v.channel_id
            WHERE {where}
        )
        ORDER BY {ordering}
        LIMIT ? OFFSET ?"""
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        if offset == 0:
            await fill_topics(db)
        async with db.execute(query, (*args, limit + 1, offset)) as cur:
            rows = await cur.fetchall()
        deities: List[Dict[str, Any]] = []
        topics: List[Dict[str, Any]] = []
        if offset == 0:
            async with db.execute(
                f"""SELECT v.deity AS deity, COUNT(*) AS n FROM watch_videos v
                   WHERE {_LIVE + fmt} AND v.deity != ''
                   GROUP BY v.deity ORDER BY n DESC""",
                (lang,),
            ) as cur:
                deities = [{"deity": r["deity"], "count": r["n"]} for r in await cur.fetchall()]
            async with db.execute(
                f"""SELECT v.topic AS topic, COUNT(*) AS n FROM watch_videos v
                   WHERE {_LIVE + fmt} AND v.topic != ''
                   GROUP BY v.topic ORDER BY n DESC""",
                (lang,),
            ) as cur:
                topics = [{"topic": r["topic"], "count": r["n"]} for r in await cur.fetchall()]
    has_more = len(rows) > limit
    rows = rows[:limit]
    return {
        "videos": [video_json(r, lang) for r in rows],
        "hasMore": has_more,
        "nextOffset": offset + len(rows),
        "deities": deities,
        "topics": topics,
    }


@public_router.post("/api/v1/watch/videos/{video_id}/view")
async def public_record_view(video_id: int):
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute("UPDATE watch_videos SET views = views + 1 WHERE id = ? AND active = 1", (video_id,))
        await db.commit()
    return {"status": "ok"}


class LikeBody(BaseModel):
    liked: bool


@public_router.post("/api/v1/watch/videos/{video_id}/like")
async def public_like(video_id: int, body: LikeBody):
    """A heart given or taken back in the app. Anonymous: only the count is kept."""
    change = "likes + 1" if body.liked else "MAX(likes - 1, 0)"
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute(f"UPDATE watch_videos SET likes = {change} WHERE id = ? AND active = 1", (video_id,))
        await db.commit()
        if cur.rowcount == 0:
            raise HTTPException(status_code=404, detail="Video not found")
        async with db.execute("SELECT likes FROM watch_videos WHERE id = ?", (video_id,)) as c:
            row = await c.fetchone()
    return {"likes": row[0]}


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
    status: Optional[str] = None  # live, pending, skipped (see watch_channels.STATUSES)


def build_admin_router(require_admin) -> APIRouter:
    router = APIRouter(prefix="/api/v1/admin/watch", dependencies=[Depends(require_admin)])

    @router.get("/videos")
    async def admin_videos(status_filter: str = Query("", alias="status")):
        where, args = "", []
        if status_filter.strip():
            where, args = "WHERE status = ?", [status_filter.strip()]
        async with aiosqlite.connect(DB_PATH) as db:
            db.row_factory = aiosqlite.Row
            async with db.execute(
                f"SELECT * FROM watch_videos {where} ORDER BY sort_order, COALESCE(NULLIF(published_at, ''), created_at) DESC, id DESC",
                args,
            ) as cur:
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
        if any(c.startswith("title_") for c in updates):
            updates["topic"] = None  # guessed again from the new title
        if payload.lang is not None:
            updates["lang"] = _clean_lang(payload.lang)
        if payload.vertical is not None:
            updates["vertical"] = int(payload.vertical)
        if payload.active is not None:
            updates["active"] = int(payload.active)
        if payload.sortOrder is not None:
            updates["sort_order"] = payload.sortOrder
        if payload.status is not None:
            if payload.status not in ("live", "pending", "skipped"):
                raise HTTPException(status_code=400, detail="status must be live, pending or skipped")
            updates["status"] = payload.status
            # Remembered so a later word-list change never undoes the admin's Skip.
            updates["skipped_by_admin"] = int(payload.status == "skipped")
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
