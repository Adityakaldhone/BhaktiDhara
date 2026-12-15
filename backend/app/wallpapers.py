"""Phone wallpapers, grouped into categories (usually one per deity).

Everything is managed from the admin panel: categories are created, renamed,
hidden, reordered and deleted there, and wallpapers are uploaded into them.
The app reads only the public routes, so new content shows without an update.

Uploads have no size limit. The file is streamed to disk (never held in
memory), the untouched original is kept for the record, and phones get two
small copies made from it: a WebP thumbnail for grids and a 1600 px JPEG for
the viewer and for setting the wallpaper. Images live next to the greeting
images and use the same storage (local disk, mirrored to R2 when it is on).
"""
from __future__ import annotations

import asyncio
import hashlib
import json
import logging
import random
import re
import secrets
import shutil
import tempfile
import threading
from pathlib import Path
from typing import Any, Dict, List, Optional

import aiosqlite
from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, Request, UploadFile
from fastapi.responses import FileResponse, Response
from PIL import Image, ImageOps, UnidentifiedImageError
from pydantic import BaseModel, Field

import app.greetings as gr
from app.database import DB_PATH, log_admin_action, utc_now_iso

logger = logging.getLogger("bhaktidhara.wallpapers")

PHONE_WIDTH = 1600
THUMB_WIDTH = 480
SMALL_WIDTH = 1080  # under this the admin panel warns, but the upload is kept
MAX_PIXELS = 200_000_000  # the only guard: a 144 MP PNG already needs ~1 GB to decode
_CHUNK = 1024 * 1024
_PIL_LOCK = threading.Lock()  # one big decode at a time keeps memory predictable
ORIGINAL_RE = re.compile(r"^[a-f0-9]{32}\.[a-z0-9]{1,5}$")
_ORIGINAL_EXTS = {"jpg", "jpeg", "png", "webp", "heic", "heif", "tif", "tiff", "bmp", "gif"}

# Names for categories made from the deity keys the generator and older
# uploads used: (slug, marathi, hindi, english).
KNOWN_DEITIES: Dict[str, tuple] = {
    "Lord Ganesha": ("ganesh", "गणपती", "गणेश", "Ganesha"),
    "Lord Shiva": ("shiva", "महादेव", "महादेव", "Mahadev"),
    "Lord Hanuman": ("hanuman", "हनुमान", "हनुमान", "Hanuman"),
    "Lord Krishna": ("krishna", "श्रीकृष्ण", "श्रीकृष्ण", "Krishna"),
    "Radha": ("radha", "राधा राणी", "राधा रानी", "Radha"),
    "Lord Rama": ("ram", "प्रभू श्रीराम", "प्रभु श्रीराम", "Shri Ram"),
    "Lord Vitthal": ("vitthal", "विठ्ठल", "विट्ठल", "Vitthal"),
    "Goddess Lakshmi": ("lakshmi", "महालक्ष्मी", "महालक्ष्मी", "Mahalakshmi"),
    "Goddess Durga": ("durga", "दुर्गा माता", "दुर्गा माता", "Durga Mata"),
    "Lord Datta": ("datta", "दत्तगुरू", "दत्तगुरु", "Dattaguru"),
    "Swami Samarth": ("swami-samarth", "स्वामी समर्थ", "स्वामी समर्थ", "Swami Samarth"),
    "Sai Baba": ("sai-baba", "साई बाबा", "साईं बाबा", "Sai Baba"),
    "Surya Dev": ("surya", "सूर्यदेव", "सूर्यदेव", "Surya Dev"),
    "Goddess Tulsi": ("tulsi", "तुळशी माता", "तुलसी माता", "Tulsi Mata"),
}
GENERAL = ("bhakti", "भक्तिमय", "भक्तिमय", "Devotional")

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


# ── Storage ──────────────────────────────────────────────────────────────────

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
        await db.execute("""
            CREATE TABLE IF NOT EXISTS wallpaper_categories (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                slug TEXT NOT NULL UNIQUE,
                deity_key TEXT DEFAULT '',
                name_mr TEXT DEFAULT '',
                name_hi TEXT DEFAULT '',
                name_en TEXT DEFAULT '',
                cover_wallpaper_id INTEGER,
                sort_order INTEGER DEFAULT 0,
                active INTEGER DEFAULT 1,
                created_at TIMESTAMP NOT NULL,
                updated_at TIMESTAMP NOT NULL
            )
        """)
        async with db.execute("PRAGMA table_info(wallpapers)") as cur:
            cols = {r[1] for r in await cur.fetchall()}
        for name, ddl in (
            ("category_id", "INTEGER"),
            ("title", "TEXT DEFAULT ''"),
            ("original_file", "TEXT DEFAULT ''"),
            ("original_bytes", "INTEGER DEFAULT 0"),
        ):
            if name not in cols:
                await db.execute(f"ALTER TABLE wallpapers ADD COLUMN {name} {ddl}")
        await db.execute("CREATE INDEX IF NOT EXISTS idx_wallpapers_live ON wallpapers(active, sort_order, id)")
        await db.execute(
            "CREATE INDEX IF NOT EXISTS idx_wallpapers_category ON wallpapers(category_id, active, sort_order, id)"
        )
        # Wallpapers from before categories existed move into one per deity.
        async with db.execute(
            "SELECT DISTINCT COALESCE(deity, '') FROM wallpapers WHERE category_id IS NULL"
        ) as cur:
            loose = [r[0] for r in await cur.fetchall()]
        for deity in loose:
            category_id = await _category_for_deity(db, deity)
            await db.execute(
                "UPDATE wallpapers SET category_id = ? WHERE category_id IS NULL AND COALESCE(deity, '') = ?",
                (category_id, deity),
            )
        await db.commit()


def _slugify(text: str) -> str:
    text = re.sub(r"^(lord|goddess|shri|sri)\s+", "", (text or "").strip().lower())
    return re.sub(r"[^a-z0-9]+", "-", text).strip("-")[:48]


async def _unique_slug(db: aiosqlite.Connection, wanted: str, *, exclude_id: Optional[int] = None) -> str:
    base = _slugify(wanted) or f"c{secrets.token_hex(3)}"
    slug, n = base, 2
    while True:
        async with db.execute(
            "SELECT id FROM wallpaper_categories WHERE slug = ? AND id != ?", (slug, exclude_id or -1)
        ) as cur:
            if not await cur.fetchone():
                return slug
        slug, n = f"{base}-{n}", n + 1


async def _category_for_deity(db: aiosqlite.Connection, deity: str) -> int:
    """The category holding [deity]'s wallpapers, made on first use."""
    deity = (deity or "").strip()
    async with db.execute(
        "SELECT id FROM wallpaper_categories WHERE deity_key = ? ORDER BY id LIMIT 1", (deity,)
    ) as cur:
        row = await cur.fetchone()
    if row:
        return row[0]
    slug, mr, hi, en = KNOWN_DEITIES.get(deity) or (GENERAL if not deity else (deity, deity, deity, deity))
    now = utc_now_iso()
    cur = await db.execute(
        """INSERT INTO wallpaper_categories (slug, deity_key, name_mr, name_hi, name_en, sort_order, created_at, updated_at)
           VALUES (?, ?, ?, ?, ?, (SELECT COALESCE(MAX(sort_order), 0) + 1 FROM wallpaper_categories), ?, ?)""",
        (await _unique_slug(db, slug), deity, mr, hi, en, now, now),
    )
    return cur.lastrowid


def _originals_dir() -> Path:
    return gr.MEDIA_DIR.parent / "wallpaper_originals"


def _spool_to_disk(source) -> Path:
    """Copies an upload to a temp file in 1 MB pieces; memory use stays flat."""
    gr.MEDIA_DIR.mkdir(parents=True, exist_ok=True)
    fd, name = tempfile.mkstemp(prefix="wp-upload-", dir=str(gr.MEDIA_DIR.parent))
    with open(fd, "wb") as out:
        shutil.copyfileobj(source, out, _CHUNK)
    return Path(name)


def _process_wallpaper_file(path: Path) -> Dict[str, Any]:
    """Makes the 1600 px phone JPEG and the 480 px WebP thumbnail.
    Re-encoding also strips EXIF metadata such as GPS location."""
    with _PIL_LOCK:
        saved_limit = Image.MAX_IMAGE_PIXELS
        Image.MAX_IMAGE_PIXELS = None  # checked by hand below, against MAX_PIXELS
        try:
            with Image.open(path) as src:
                w, h = src.size
                if w * h > MAX_PIXELS:
                    raise ValueError("Image is too large to process (over 200 megapixels)")
                if src.format == "JPEG":
                    # Decode a big JPEG straight at a reduced size: far less memory.
                    src.draft("RGB", (PHONE_WIDTH, PHONE_WIDTH))
                src.load()
                img = ImageOps.exif_transpose(src)
        except (UnidentifiedImageError, OSError, Image.DecompressionBombError) as e:
            raise ValueError("Not a valid image") from e
        finally:
            Image.MAX_IMAGE_PIXELS = saved_limit

        if img.mode in ("RGBA", "LA", "P"):
            img = img.convert("RGBA")
            bg = Image.new("RGB", img.size, (255, 255, 255))
            bg.paste(img, mask=img.split()[-1])
            img = bg
        else:
            img = img.convert("RGB")
        if img.width < 300 or img.height < 300:
            raise ValueError("Image is too small (min 300×300)")
        if img.height <= img.width:
            raise ValueError("Wallpapers must be portrait (taller than wide)")

        phone = img
        if img.width > PHONE_WIDTH:
            phone = img.resize((PHONE_WIDTH, round(img.height * PHONE_WIDTH / img.width)), Image.LANCZOS)
        thumb = img.resize((THUMB_WIDTH, round(img.height * THUMB_WIDTH / img.width)), Image.LANCZOS)

        gr.MEDIA_DIR.mkdir(parents=True, exist_ok=True)
        hd_name = f"{secrets.token_hex(16)}.jpg"
        thumb_name = f"{secrets.token_hex(16)}.webp"
        phone.save(gr.MEDIA_DIR / hd_name, "JPEG", quality=88, optimize=True, progressive=True)
        thumb.save(gr.MEDIA_DIR / thumb_name, "WEBP", quality=78, method=6)

    if gr._is_r2_active():
        gr._upload_to_r2(gr.MEDIA_DIR / hd_name, f"greetings/{hd_name}", "image/jpeg")
        gr._upload_to_r2(gr.MEDIA_DIR / thumb_name, f"greetings/{thumb_name}", "image/webp")
    return {
        "hd_file": hd_name,
        "thumb_file": thumb_name,
        "width": phone.width,
        "height": phone.height,
        "small": img.width < SMALL_WIDTH,
    }


def _keep_original(tmp: Path, filename: str) -> Dict[str, Any]:
    """Keeps the untouched upload: on R2 when it is on, else on local disk."""
    ext = Path(filename or "").suffix.lower().lstrip(".")
    ext = ext if ext in _ORIGINAL_EXTS else "bin"
    name = f"{secrets.token_hex(16)}.{ext}"
    size = tmp.stat().st_size
    if gr._is_r2_active() and gr._upload_to_r2(tmp, f"wallpaper-originals/{name}", "application/octet-stream"):
        tmp.unlink(missing_ok=True)
    else:
        _originals_dir().mkdir(parents=True, exist_ok=True)
        shutil.move(str(tmp), _originals_dir() / name)
    return {"original_file": name, "original_bytes": size}


def _delete_wallpaper_files(thumb: str, hd: str, original: str) -> None:
    gr._delete_files(thumb, hd)
    if original and ORIGINAL_RE.match(original):
        (_originals_dir() / original).unlink(missing_ok=True)
        if gr._is_r2_active():
            gr._delete_from_r2(f"wallpaper-originals/{original}")


async def _insert(
    stored: Dict[str, Any],
    *,
    category_id: int,
    deity: str,
    source: str,
    title: str = "",
    prompt_key: str = "",
    original: Optional[Dict[str, Any]] = None,
) -> int:
    original = original or {}
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute(
            """INSERT INTO wallpapers (thumb_file, hd_file, width, height, deity, source, prompt_key,
                   category_id, title, original_file, original_bytes, created_at)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
            (stored["thumb_file"], stored["hd_file"], stored["width"], stored["height"], deity, source,
             prompt_key, category_id, title, original.get("original_file", ""),
             original.get("original_bytes", 0), utc_now_iso()),
        )
        await db.execute(
            "UPDATE wallpaper_categories SET updated_at = ? WHERE id = ?", (utc_now_iso(), category_id)
        )
        await db.commit()
        return cur.lastrowid


def wallpaper_json(row) -> Dict[str, Any]:
    keys = row.keys()
    return {
        "id": row["id"],
        "thumbUrl": gr._media_url(row["thumb_file"]),
        "hdUrl": gr._media_url(row["hd_file"]),
        "width": row["width"],
        "height": row["height"],
        "deity": row["deity"] or "",
        "title": (row["title"] if "title" in keys else "") or "",
        "categoryId": row["category_id"] if "category_id" in keys else None,
        "createdAt": row["created_at"],
    }


def _names(row) -> Dict[str, str]:
    en = row["name_en"] or row["deity_key"] or row["slug"]
    return {"mr": row["name_mr"] or en, "hi": row["name_hi"] or en, "en": en}


# ── AI generation (admin button) ─────────────────────────────────────────────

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
        tmp: Optional[Path] = None
        try:
            raw = await generate_single_greeting_image(build_wallpaper_prompt(scene))
            fd, name = tempfile.mkstemp(prefix="wp-ai-")
            tmp = Path(name)
            with open(fd, "wb") as f:
                f.write(raw)
            stored = await asyncio.to_thread(_process_wallpaper_file, tmp)
            async with aiosqlite.connect(DB_PATH) as db:
                category_id = await _category_for_deity(db, deity)
                await db.commit()
            made.append(await _insert(stored, category_id=category_id, deity=deity, source="ai", prompt_key=key))
        except Exception as e:  # one failed image must not stop the rest
            logger.warning("Wallpaper %s failed: %s", key, e)
            errors.append(f"{key}: {e}")
        finally:
            if tmp:
                tmp.unlink(missing_ok=True)
    return {"generated": made, "errors": errors}


# ── Public API (the app) ─────────────────────────────────────────────────────

public_router = APIRouter()

_LIVE_CATEGORY = """
    SELECT c.*, COUNT(w.id) AS n, MAX(w.created_at) AS newest
    FROM wallpaper_categories c
    JOIN wallpapers w ON w.category_id = c.id AND w.active = 1
    WHERE c.active = 1
    GROUP BY c.id
"""


async def _cover(db: aiosqlite.Connection, category) -> Optional[Dict[str, Any]]:
    row = None
    if category["cover_wallpaper_id"]:
        async with db.execute(
            "SELECT * FROM wallpapers WHERE id = ? AND category_id = ? AND active = 1",
            (category["cover_wallpaper_id"], category["id"]),
        ) as cur:
            row = await cur.fetchone()
    if row is None:
        async with db.execute(
            "SELECT * FROM wallpapers WHERE category_id = ? AND active = 1 ORDER BY sort_order, id DESC LIMIT 1",
            (category["id"],),
        ) as cur:
            row = await cur.fetchone()
    return wallpaper_json(row) if row else None


def _etag_response(request: Request, payload: Dict[str, Any], max_age: int = 60) -> Response:
    body = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
    etag = '"' + hashlib.sha1(body.encode("utf-8")).hexdigest() + '"'
    headers = {"ETag": etag, "Cache-Control": f"public, max-age={max_age}"}
    if request.headers.get("if-none-match") == etag:
        return Response(status_code=304, headers=headers)
    return Response(content=body, media_type="application/json", headers=headers)


@public_router.get("/api/v1/wallpapers/categories")
async def public_categories(request: Request):
    """Visible categories that hold at least one visible wallpaper, in the
    admin's order, plus the three newest wallpapers for the Today card."""
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute(_LIVE_CATEGORY + " ORDER BY c.sort_order, c.id") as cur:
            rows = await cur.fetchall()
        categories = []
        for r in rows:
            categories.append({
                "id": r["id"],
                "slug": r["slug"],
                "deityKey": r["deity_key"] or "",
                "names": _names(r),
                "count": r["n"],
                "cover": await _cover(db, r),
                "updatedAt": r["newest"],
            })
        async with db.execute(
            """SELECT w.* FROM wallpapers w JOIN wallpaper_categories c ON c.id = w.category_id
               WHERE w.active = 1 AND c.active = 1 ORDER BY w.id DESC LIMIT 3"""
        ) as cur:
            latest = [wallpaper_json(r) for r in await cur.fetchall()]
    return _etag_response(request, {
        "categories": categories,
        "latest": latest,
        "total": sum(c["count"] for c in categories),
    })


@public_router.get("/api/v1/wallpapers")
async def public_wallpapers(
    category: str = Query("", description="category slug"),
    deity: str = Query(""),
    offset: int = Query(0, ge=0),
    limit: int = Query(30, ge=1, le=60),
):
    where = "w.active = 1 AND c.active = 1"
    args: List[Any] = []
    if category.strip():
        where += " AND c.slug = ?"
        args.append(category.strip())
    elif deity.strip():
        where += " AND w.deity = ?"
        args.append(deity.strip())
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute(
            f"""SELECT w.* FROM wallpapers w JOIN wallpaper_categories c ON c.id = w.category_id
                WHERE {where} ORDER BY w.sort_order, w.id DESC LIMIT ? OFFSET ?""",
            (*args, limit + 1, offset),
        ) as cur:
            rows = await cur.fetchall()
    has_more = len(rows) > limit
    rows = rows[:limit]
    return {
        "wallpapers": [wallpaper_json(r) for r in rows],
        "hasMore": has_more,
        "nextOffset": offset + len(rows),
    }


@public_router.post("/api/v1/wallpapers/{wallpaper_id}/download")
async def public_record_download(wallpaper_id: int):
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute("UPDATE wallpapers SET downloads = downloads + 1 WHERE id = ? AND active = 1", (wallpaper_id,))
        await db.commit()
    return {"status": "ok"}


@public_router.get("/api/v1/wallpapers/originals/{file_name}", include_in_schema=False)
async def serve_original(file_name: str, exp: Optional[int] = Query(None), sig: Optional[str] = Query(None)):
    """Originals are private: only a short-lived link signed for the admin opens one."""
    if not ORIGINAL_RE.match(file_name) or not gr._verify_media_signature(file_name, exp, sig):
        raise HTTPException(status_code=404)
    path = _originals_dir() / file_name
    if not path.is_file():
        raise HTTPException(status_code=404)
    return FileResponse(path, filename=file_name, headers={"Cache-Control": "private, no-store"})


# ── Admin API ────────────────────────────────────────────────────────────────

class CategoryIn(BaseModel):
    slug: Optional[str] = Field(None, max_length=60)
    deityKey: Optional[str] = Field(None, max_length=80)
    nameMr: Optional[str] = Field(None, max_length=80)
    nameHi: Optional[str] = Field(None, max_length=80)
    nameEn: Optional[str] = Field(None, max_length=80)
    active: Optional[bool] = None
    sortOrder: Optional[int] = None
    coverWallpaperId: Optional[int] = None


class ReorderIn(BaseModel):
    ids: List[int]


class WallpaperUpdate(BaseModel):
    title: Optional[str] = Field(None, max_length=120)
    categoryId: Optional[int] = None
    active: Optional[bool] = None
    sortOrder: Optional[int] = None


class BulkIn(BaseModel):
    ids: List[int] = Field(..., min_length=1, max_length=500)
    action: str = Field(..., pattern="^(delete|hide|show|move)$")
    categoryId: Optional[int] = None


async def _category_row(db: aiosqlite.Connection, category_id: int):
    db.row_factory = aiosqlite.Row
    async with db.execute("SELECT * FROM wallpaper_categories WHERE id = ?", (category_id,)) as cur:
        row = await cur.fetchone()
    if not row:
        raise HTTPException(status_code=404, detail="Category not found")
    return row


async def _delete_wallpapers(db: aiosqlite.Connection, where: str, args: tuple) -> int:
    async with db.execute(f"SELECT thumb_file, hd_file, original_file FROM wallpapers WHERE {where}", args) as cur:
        files = await cur.fetchall()
    await db.execute(f"DELETE FROM wallpapers WHERE {where}", args)
    for thumb, hd, original in files:
        _delete_wallpaper_files(thumb, hd, original or "")
    return len(files)


def build_admin_router(require_admin) -> APIRouter:
    router = APIRouter(prefix="/api/v1/admin/wallpapers", dependencies=[Depends(require_admin)])

    # Categories ─────────────────────────────────────────────────────────────

    @router.get("/categories")
    async def admin_categories():
        async with aiosqlite.connect(DB_PATH) as db:
            db.row_factory = aiosqlite.Row
            async with db.execute(
                """SELECT c.*, COUNT(w.id) AS n, COALESCE(SUM(w.active), 0) AS live,
                          COALESCE(SUM(w.original_bytes), 0) AS bytes
                   FROM wallpaper_categories c LEFT JOIN wallpapers w ON w.category_id = c.id
                   GROUP BY c.id ORDER BY c.sort_order, c.id"""
            ) as cur:
                rows = await cur.fetchall()
            out = []
            for r in rows:
                out.append({
                    "id": r["id"], "slug": r["slug"], "deityKey": r["deity_key"] or "",
                    "nameMr": r["name_mr"] or "", "nameHi": r["name_hi"] or "", "nameEn": r["name_en"] or "",
                    "names": _names(r), "active": bool(r["active"]), "sortOrder": r["sort_order"],
                    "coverWallpaperId": r["cover_wallpaper_id"], "count": r["n"], "liveCount": r["live"],
                    "originalBytes": r["bytes"], "cover": await _cover(db, r), "updatedAt": r["updated_at"],
                })
        return {"categories": out, "storage": gr._storage_usage()}

    @router.post("/categories")
    async def admin_create_category(payload: CategoryIn):
        names = [(payload.nameMr or "").strip(), (payload.nameHi or "").strip(), (payload.nameEn or "").strip()]
        deity_key = (payload.deityKey or "").strip()
        if not any(names) and not deity_key:
            raise HTTPException(status_code=400, detail="Give the category a name")
        if deity_key in KNOWN_DEITIES and not any(names):
            names = list(KNOWN_DEITIES[deity_key][1:])
        now = utc_now_iso()
        async with aiosqlite.connect(DB_PATH) as db:
            slug = await _unique_slug(db, payload.slug or names[2] or deity_key or names[0])
            cur = await db.execute(
                """INSERT INTO wallpaper_categories (slug, deity_key, name_mr, name_hi, name_en, active, sort_order, created_at, updated_at)
                   VALUES (?, ?, ?, ?, ?, ?, (SELECT COALESCE(MAX(sort_order), 0) + 1 FROM wallpaper_categories), ?, ?)""",
                (slug, deity_key, *names, int(payload.active if payload.active is not None else True), now, now),
            )
            await db.commit()
        await log_admin_action("wallpaper_category_create", slug)
        return {"status": "ok", "id": cur.lastrowid, "slug": slug}

    @router.patch("/categories/{category_id}")
    async def admin_update_category(category_id: int, payload: CategoryIn):
        updates: Dict[str, Any] = {}
        async with aiosqlite.connect(DB_PATH) as db:
            await _category_row(db, category_id)
            for field, col in (("nameMr", "name_mr"), ("nameHi", "name_hi"), ("nameEn", "name_en"), ("deityKey", "deity_key")):
                value = getattr(payload, field)
                if value is not None:
                    updates[col] = value.strip()
            if payload.slug is not None:
                updates["slug"] = await _unique_slug(db, payload.slug, exclude_id=category_id)
            if payload.active is not None:
                updates["active"] = int(payload.active)
            if payload.sortOrder is not None:
                updates["sort_order"] = payload.sortOrder
            if "coverWallpaperId" in payload.model_fields_set:
                updates["cover_wallpaper_id"] = payload.coverWallpaperId
            if not updates:
                return {"status": "ok"}
            updates["updated_at"] = utc_now_iso()
            sets = ", ".join(f"{k} = ?" for k in updates)
            await db.execute(f"UPDATE wallpaper_categories SET {sets} WHERE id = ?", (*updates.values(), category_id))
            await db.commit()
        await log_admin_action("wallpaper_category_update", str(category_id))
        return {"status": "ok"}

    @router.post("/categories/reorder")
    async def admin_reorder_categories(payload: ReorderIn):
        async with aiosqlite.connect(DB_PATH) as db:
            for position, category_id in enumerate(payload.ids):
                await db.execute("UPDATE wallpaper_categories SET sort_order = ? WHERE id = ?", (position, category_id))
            await db.commit()
        await log_admin_action("wallpaper_category_reorder", ",".join(map(str, payload.ids)))
        return {"status": "ok"}

    @router.delete("/categories/{category_id}")
    async def admin_delete_category(
        category_id: int,
        wallpapers: str = Query("", pattern="^(|delete|move)$"),
        move_to: Optional[int] = Query(None),
    ):
        """A category that still holds wallpapers is deleted only when the
        admin says what happens to them: delete them too, or move them."""
        async with aiosqlite.connect(DB_PATH) as db:
            await _category_row(db, category_id)
            async with db.execute("SELECT COUNT(*) FROM wallpapers WHERE category_id = ?", (category_id,)) as cur:
                count = (await cur.fetchone())[0]
            if count and not wallpapers:
                raise HTTPException(
                    status_code=409,
                    detail={"message": "This category still has wallpapers", "count": count},
                )
            if count and wallpapers == "move":
                if move_to is None or move_to == category_id:
                    raise HTTPException(status_code=400, detail="Choose another category to move them to")
                target = await _category_row(db, move_to)
                await db.execute(
                    "UPDATE wallpapers SET category_id = ?, deity = ? WHERE category_id = ?",
                    (move_to, target["deity_key"] or "", category_id),
                )
            elif count:
                await _delete_wallpapers(db, "category_id = ?", (category_id,))
            await db.execute("DELETE FROM wallpaper_categories WHERE id = ?", (category_id,))
            await db.commit()
        await log_admin_action("wallpaper_category_delete", f"{category_id} ({wallpapers or 'empty'}, {count})")
        return {"status": "ok", "wallpapers": count}

    # Wallpapers ─────────────────────────────────────────────────────────────

    @router.get("")
    async def admin_list(category_id: Optional[int] = Query(None)):
        where, args = ("WHERE category_id = ?", (category_id,)) if category_id is not None else ("", ())
        async with aiosqlite.connect(DB_PATH) as db:
            db.row_factory = aiosqlite.Row
            async with db.execute(f"SELECT * FROM wallpapers {where} ORDER BY sort_order, id DESC", args) as cur:
                rows = await cur.fetchall()
        return {"wallpapers": [
            {**wallpaper_json(r), "source": r["source"], "active": bool(r["active"]),
             "sortOrder": r["sort_order"], "downloads": r["downloads"], "createdAt": r["created_at"],
             "originalBytes": r["original_bytes"] or 0, "hasOriginal": bool(r["original_file"])}
            for r in rows
        ]}

    @router.post("")
    async def admin_upload(
        file: UploadFile = File(...),
        category_id: int = Form(...),
        title: str = Form(""),
    ):
        """No size limit: the file is streamed to disk, not read into memory."""
        async with aiosqlite.connect(DB_PATH) as db:
            category = await _category_row(db, category_id)
        tmp = await asyncio.to_thread(_spool_to_disk, file.file)
        try:
            stored = await asyncio.to_thread(_process_wallpaper_file, tmp)
        except ValueError as e:
            tmp.unlink(missing_ok=True)
            raise HTTPException(status_code=400, detail=str(e))
        except Exception:
            tmp.unlink(missing_ok=True)
            raise
        original = await asyncio.to_thread(_keep_original, tmp, file.filename or "")
        new_id = await _insert(
            stored, category_id=category_id, deity=category["deity_key"] or "", source="upload",
            title=title.strip()[:120], original=original,
        )
        await log_admin_action("wallpaper_upload", f"{new_id} → {category['slug']} ({original['original_bytes']} bytes)")
        return {
            "status": "ok", "id": new_id, "small": stored["small"],
            "width": stored["width"], "height": stored["height"], "originalBytes": original["original_bytes"],
        }

    @router.post("/generate")
    async def admin_generate(count: int = Query(2, ge=1, le=6)):
        result = await generate_wallpapers(count)
        await log_admin_action("wallpaper_generate", f"{len(result['generated'])} made")
        return result

    @router.post("/bulk")
    async def admin_bulk(payload: BulkIn):
        marks = ",".join("?" * len(payload.ids))
        async with aiosqlite.connect(DB_PATH) as db:
            if payload.action == "delete":
                n = await _delete_wallpapers(db, f"id IN ({marks})", tuple(payload.ids))
            elif payload.action in ("hide", "show"):
                cur = await db.execute(
                    f"UPDATE wallpapers SET active = ? WHERE id IN ({marks})",
                    (int(payload.action == "show"), *payload.ids),
                )
                n = cur.rowcount
            else:
                if payload.categoryId is None:
                    raise HTTPException(status_code=400, detail="Choose a category to move them to")
                target = await _category_row(db, payload.categoryId)
                cur = await db.execute(
                    f"UPDATE wallpapers SET category_id = ?, deity = ? WHERE id IN ({marks})",
                    (payload.categoryId, target["deity_key"] or "", *payload.ids),
                )
                n = cur.rowcount
            await db.commit()
        await log_admin_action(f"wallpaper_bulk_{payload.action}", f"{n} wallpapers")
        return {"status": "ok", "count": n}

    @router.patch("/{wallpaper_id}")
    async def admin_update(wallpaper_id: int, payload: WallpaperUpdate):
        updates: Dict[str, Any] = {}
        async with aiosqlite.connect(DB_PATH) as db:
            if payload.title is not None:
                updates["title"] = payload.title.strip()
            if payload.categoryId is not None:
                target = await _category_row(db, payload.categoryId)
                updates["category_id"] = payload.categoryId
                updates["deity"] = target["deity_key"] or ""
            if payload.active is not None:
                updates["active"] = int(payload.active)
            if payload.sortOrder is not None:
                updates["sort_order"] = payload.sortOrder
            if not updates:
                return {"status": "ok"}
            sets = ", ".join(f"{k} = ?" for k in updates)
            cur = await db.execute(f"UPDATE wallpapers SET {sets} WHERE id = ?", (*updates.values(), wallpaper_id))
            await db.commit()
        if cur.rowcount == 0:
            raise HTTPException(status_code=404, detail="Wallpaper not found")
        await log_admin_action("wallpaper_update", str(wallpaper_id))
        return {"status": "ok"}

    @router.delete("/{wallpaper_id}")
    async def admin_delete(wallpaper_id: int):
        async with aiosqlite.connect(DB_PATH) as db:
            n = await _delete_wallpapers(db, "id = ?", (wallpaper_id,))
            await db.commit()
        if not n:
            raise HTTPException(status_code=404, detail="Wallpaper not found")
        await log_admin_action("wallpaper_delete", str(wallpaper_id))
        return {"status": "ok"}

    @router.get("/{wallpaper_id}/original")
    async def admin_original(wallpaper_id: int):
        """A short-lived link to the untouched upload."""
        async with aiosqlite.connect(DB_PATH) as db:
            async with db.execute("SELECT original_file FROM wallpapers WHERE id = ?", (wallpaper_id,)) as cur:
                row = await cur.fetchone()
        name = (row[0] if row else "") or ""
        if not ORIGINAL_RE.match(name):
            raise HTTPException(status_code=404, detail="No original kept for this wallpaper")
        if (_originals_dir() / name).is_file():
            return {"url": f"/api/v1/wallpapers/originals/{name}?{gr._sign_media_query(name)}"}
        client = gr._get_r2_client()
        if client:
            url = client.generate_presigned_url(
                "get_object", Params={"Bucket": gr.R2_BUCKET_NAME, "Key": f"wallpaper-originals/{name}"}, ExpiresIn=300,
            )
            return {"url": url}
        raise HTTPException(status_code=404, detail="Original file is missing")

    return router
