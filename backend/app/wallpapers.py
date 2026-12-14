"""Phone wallpapers: text-free 9:16 devotional images.

Made by the same image generator as the greeting cards (no typography on top),
or uploaded by the admin. Files live next to the greeting images and use the
same storage (local disk, mirrored to R2 when it is on).
"""
from __future__ import annotations

import asyncio
import logging
import random
from typing import Any, Dict, List, Optional

import aiosqlite
from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, UploadFile
from pydantic import BaseModel

from app.database import DB_PATH, log_admin_action, utc_now_iso
from app.greetings import _delete_files, _media_url, _process_upload

logger = logging.getLogger("bhaktidhara.wallpapers")

MAX_UPLOAD_BYTES = 3 * 1024 * 1024

# (prompt key, deity key as used by the app, scene). Keys let the generator
# avoid repeating a scene until the others have had a turn.
SCENES: List[tuple] = [
    ("ganesha_lotus", "Lord Ganesha", "Lord Ganesha seated on a large pink lotus, golden crown, gentle smile, marigold garlands, glowing diyas around, warm sunrise sky"),
    ("ganesha_temple", "Lord Ganesha", "Ornate brass idol of Lord Ganesha in a carved stone temple niche, red hibiscus offerings, incense smoke curling in soft light"),
    ("shiva_kailash", "Lord Shiva", "Lord Shiva in calm meditation on snow-covered Mount Kailash, crescent moon in his hair, Ganga flowing from his locks, deep blue twilight"),
    ("shiva_linga", "Lord Shiva", "A Shiva linga with bel leaves and white flowers, milk abhishek, brass lamps, temple bells, soft morning light"),
    ("hanuman_sky", "Lord Hanuman", "Lord Hanuman flying across a golden sunrise sky carrying the Dronagiri mountain, clouds, heroic and devotional"),
    ("hanuman_ram_naam", "Lord Hanuman", "Lord Hanuman kneeling in devotion with folded hands, saffron glow, temple flags in the breeze"),
    ("krishna_flute", "Lord Krishna", "Young Lord Krishna playing the flute under a kadamba tree by the Yamuna, peacock feather crown, cows grazing, soft evening glow"),
    ("krishna_radha", "Radha", "Radha and Krishna on a swing decorated with flowers in a Vrindavan garden, moonlit night, fireflies"),
    ("rama_darbar", "Lord Rama", "Lord Rama with bow, Sita and Lakshmana beside him, Hanuman at their feet, royal golden palace, serene"),
    ("vitthal_pandharpur", "Lord Vitthal", "Lord Vitthal standing on a brick with hands on waist, Pandharpur temple, Chandrabhaga river, tulsi garlands, early morning mist"),
    ("lakshmi_lotus", "Goddess Lakshmi", "Goddess Lakshmi standing on a lotus with gold coins flowing from her hand, two white elephants, rich red and gold palette"),
    ("durga_lion", "Goddess Durga", "Goddess Durga riding a lion, many arms holding divine weapons, red saree, radiant aura, dramatic sky"),
    ("datta_audumbar", "Lord Datta", "Lord Dattatreya with three faces under an audumbar tree, cow and four dogs at his feet, peaceful river bank"),
    ("swami_samarth", "Swami Samarth", "Shri Swami Samarth seated under a banyan tree, saffron cloth, calm blessing gesture, soft golden light"),
    ("sai_baba", "Sai Baba", "Sai Baba seated on a stone with a gentle smile, white robe and head cloth, dhuni fire glowing, Shirdi evening"),
    ("surya_chariot", "Surya Dev", "Surya Dev on his golden chariot pulled by seven horses rising over the ocean at dawn"),
    ("diya_rangoli", "", "Rows of glowing clay diyas on a colourful rangoli at night, marigold petals, bokeh lights"),
    ("temple_ghat", "", "Ancient temple on a river ghat at sunrise, boats, bells and orange sky reflecting on calm water"),
    ("lotus_pond", "", "Pink lotus flowers in a still pond at dawn, mist, a brass lamp floating on a leaf"),
    ("tulsi_vrindavan", "Goddess Tulsi", "A decorated tulsi vrindavan in a traditional courtyard with a lit diya and rangoli, morning sunbeams"),
]


def build_wallpaper_prompt(scene: str) -> str:
    return (
        "Vertical 9:16 mobile phone wallpaper. "
        f"{scene}. "
        "Devotional and serene, richly detailed, soft cinematic lighting, high resolution, painterly realism. "
        "Keep the top quarter calm and uncluttered for the phone clock. "
        "Absolutely no text, letters, words, captions, numbers, logos, signatures or watermarks."
    )


async def init_wallpapers_db() -> None:
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute("""
            CREATE TABLE IF NOT EXISTS wallpapers (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                thumb_file TEXT NOT NULL,
                hd_file TEXT NOT NULL,
                width INTEGER NOT NULL,
                height INTEGER NOT NULL,
                deity TEXT DEFAULT '',
                source TEXT DEFAULT 'upload',
                prompt_key TEXT DEFAULT '',
                active INTEGER DEFAULT 1,
                sort_order INTEGER DEFAULT 0,
                downloads INTEGER DEFAULT 0,
                created_at TIMESTAMP NOT NULL
            )
        """)
        await db.execute("CREATE INDEX IF NOT EXISTS idx_wallpapers_live ON wallpapers(active, sort_order, id)")
        await db.commit()


def wallpaper_json(row) -> Dict[str, Any]:
    return {
        "id": row["id"],
        "thumbUrl": _media_url(row["thumb_file"]),
        "hdUrl": _media_url(row["hd_file"]),
        "width": row["width"],
        "height": row["height"],
        "deity": row["deity"] or "",
    }


async def _insert(stored: Dict[str, Any], *, deity: str, source: str, prompt_key: str = "") -> int:
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute(
            """INSERT INTO wallpapers (thumb_file, hd_file, width, height, deity, source, prompt_key, created_at)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?)""",
            (stored["thumb_file"], stored["hd_file"], stored["width"], stored["height"],
             deity, source, prompt_key, utc_now_iso()),
        )
        await db.commit()
        return cur.lastrowid


async def _least_used_scenes(count: int) -> List[tuple]:
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            "SELECT prompt_key, COUNT(*) FROM wallpapers WHERE source = 'ai' GROUP BY prompt_key"
        ) as cur:
            used = {k: n for k, n in await cur.fetchall()}
    scenes = SCENES[:]
    random.shuffle(scenes)
    scenes.sort(key=lambda s: used.get(s[0], 0))
    return scenes[:count]


async def generate_wallpapers(count: int = 2) -> Dict[str, Any]:
    """Generates [count] new wallpapers from the least used scenes."""
    from app.greeting_generator import generate_single_greeting_image

    made: List[int] = []
    errors: List[str] = []
    for key, deity, scene in await _least_used_scenes(max(0, count)):
        try:
            raw = await generate_single_greeting_image(build_wallpaper_prompt(scene))
            stored = await asyncio.to_thread(_process_upload, raw)
            if stored["height"] <= stored["width"]:
                _delete_files(stored["hd_file"], stored["thumb_file"])
                raise ValueError("Generator returned a landscape image")
            made.append(await _insert(stored, deity=deity, source="ai", prompt_key=key))
        except Exception as e:  # one failed image must not stop the rest
            logger.warning("Wallpaper %s failed: %s", key, e)
            errors.append(f"{key}: {e}")
    return {"generated": made, "errors": errors}


# ── Public API ───────────────────────────────────────────────────────────────

public_router = APIRouter()


@public_router.get("/api/v1/wallpapers")
async def public_wallpapers(
    deity: str = Query(""),
    offset: int = Query(0, ge=0),
    limit: int = Query(30, ge=1, le=60),
):
    where, args = "active = 1", []
    if deity.strip():
        where += " AND deity = ?"
        args.append(deity.strip())
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute(
            f"SELECT * FROM wallpapers WHERE {where} ORDER BY sort_order, id DESC LIMIT ? OFFSET ?",
            (*args, limit + 1, offset),
        ) as cur:
            rows = await cur.fetchall()
        deities: List[Dict[str, Any]] = []
        if offset == 0:
            async with db.execute(
                """SELECT deity, COUNT(*) AS n FROM wallpapers WHERE active = 1 AND deity != ''
                   GROUP BY deity ORDER BY n DESC"""
            ) as cur:
                deities = [{"deity": r["deity"], "count": r["n"]} for r in await cur.fetchall()]
    has_more = len(rows) > limit
    rows = rows[:limit]
    return {
        "wallpapers": [wallpaper_json(r) for r in rows],
        "hasMore": has_more,
        "nextOffset": offset + len(rows),
        "deities": deities,
    }


@public_router.post("/api/v1/wallpapers/{wallpaper_id}/download")
async def public_record_download(wallpaper_id: int):
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute("UPDATE wallpapers SET downloads = downloads + 1 WHERE id = ? AND active = 1", (wallpaper_id,))
        await db.commit()
    return {"status": "ok"}


# ── Admin API ────────────────────────────────────────────────────────────────

class WallpaperUpdate(BaseModel):
    deity: Optional[str] = None
    active: Optional[bool] = None
    sortOrder: Optional[int] = None


def build_admin_router(require_admin) -> APIRouter:
    router = APIRouter(prefix="/api/v1/admin/wallpapers", dependencies=[Depends(require_admin)])

    @router.get("")
    async def admin_list():
        async with aiosqlite.connect(DB_PATH) as db:
            db.row_factory = aiosqlite.Row
            async with db.execute("SELECT * FROM wallpapers ORDER BY sort_order, id DESC") as cur:
                rows = await cur.fetchall()
        return {"wallpapers": [
            {**wallpaper_json(r), "source": r["source"], "active": bool(r["active"]),
             "sortOrder": r["sort_order"], "downloads": r["downloads"], "createdAt": r["created_at"]}
            for r in rows
        ]}

    @router.post("")
    async def admin_upload(file: UploadFile = File(...), deity: str = Form("")):
        raw = await file.read(MAX_UPLOAD_BYTES + 1)
        if len(raw) > MAX_UPLOAD_BYTES:
            raise HTTPException(status_code=413, detail="Image is larger than 3 MB")
        try:
            stored = await asyncio.to_thread(_process_upload, raw)
        except ValueError as e:
            raise HTTPException(status_code=400, detail=str(e))
        if stored["height"] <= stored["width"]:
            _delete_files(stored["hd_file"], stored["thumb_file"])
            raise HTTPException(status_code=400, detail="Wallpapers must be portrait (taller than wide)")
        new_id = await _insert(stored, deity=deity.strip()[:60], source="upload")
        await log_admin_action("wallpaper_upload", str(new_id))
        return {"status": "ok", "id": new_id}

    @router.post("/generate")
    async def admin_generate(count: int = Query(2, ge=1, le=6)):
        result = await generate_wallpapers(count)
        await log_admin_action("wallpaper_generate", f"{len(result['generated'])} made")
        return result

    @router.patch("/{wallpaper_id}")
    async def admin_update(wallpaper_id: int, payload: WallpaperUpdate):
        updates: Dict[str, Any] = {}
        if payload.deity is not None:
            updates["deity"] = payload.deity.strip()[:60]
        if payload.active is not None:
            updates["active"] = int(payload.active)
        if payload.sortOrder is not None:
            updates["sort_order"] = payload.sortOrder
        if not updates:
            return {"status": "ok"}
        sets = ", ".join(f"{k} = ?" for k in updates)
        async with aiosqlite.connect(DB_PATH) as db:
            cur = await db.execute(f"UPDATE wallpapers SET {sets} WHERE id = ?", (*updates.values(), wallpaper_id))
            await db.commit()
        if cur.rowcount == 0:
            raise HTTPException(status_code=404, detail="Wallpaper not found")
        return {"status": "ok"}

    @router.delete("/{wallpaper_id}")
    async def admin_delete(wallpaper_id: int):
        async with aiosqlite.connect(DB_PATH) as db:
            async with db.execute("SELECT thumb_file, hd_file FROM wallpapers WHERE id = ?", (wallpaper_id,)) as cur:
                row = await cur.fetchone()
            if not row:
                raise HTTPException(status_code=404, detail="Wallpaper not found")
            await db.execute("DELETE FROM wallpapers WHERE id = ?", (wallpaper_id,))
            await db.commit()
        _delete_files(*row)
        await log_admin_action("wallpaper_delete", str(wallpaper_id))
        return {"status": "ok"}

    return router
