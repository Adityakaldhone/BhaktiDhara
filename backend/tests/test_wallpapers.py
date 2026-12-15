import asyncio
import io
import sys
from pathlib import Path

import pytest
from fastapi import FastAPI, Header, HTTPException
from fastapi.testclient import TestClient
from PIL import Image

BACKEND_ROOT = Path(__file__).resolve().parents[1]
if str(BACKEND_ROOT) not in sys.path:
    sys.path.insert(0, str(BACKEND_ROOT))

import app.database as database
import app.greetings as gr
import app.wallpapers as wp

ADMIN = {"X-Admin-Secret": "test-secret"}


def _jpeg(width: int, height: int, color=(200, 90, 30)) -> bytes:
    buf = io.BytesIO()
    Image.new("RGB", (width, height), color=color).save(buf, format="JPEG", quality=90)
    return buf.getvalue()


@pytest.fixture()
def client(tmp_path, monkeypatch):
    db_file = str(tmp_path / "wp.db")
    monkeypatch.setattr(database, "DB_PATH", db_file)
    monkeypatch.setattr(wp, "DB_PATH", db_file)
    monkeypatch.setattr(gr, "DB_PATH", db_file)
    monkeypatch.setattr(gr, "MEDIA_DIR", tmp_path / "media" / "greetings")
    monkeypatch.setattr(gr, "USE_R2_STORAGE", False)

    async def require_admin(x_admin_secret: str = Header(None)):
        if x_admin_secret != "test-secret":
            raise HTTPException(status_code=401)

    asyncio.run(database.init_db())
    asyncio.run(wp.init_wallpapers_db())
    app = FastAPI()
    app.include_router(wp.public_router)
    app.include_router(wp.build_admin_router(require_admin))
    return TestClient(app)


def _create(client, **body):
    res = client.post("/api/v1/admin/wallpapers/categories", json=body, headers=ADMIN)
    assert res.status_code == 200, res.text
    return res.json()["id"]


def _upload(client, category_id, data=None, name="hanuman.jpg"):
    return client.post(
        "/api/v1/admin/wallpapers",
        files={"file": (name, data or _jpeg(1200, 2400), "image/jpeg")},
        data={"category_id": str(category_id)},
        headers=ADMIN,
    )


def test_admin_routes_need_the_secret(client):
    assert client.get("/api/v1/admin/wallpapers/categories").status_code == 401


def test_category_shows_in_the_app_only_once_it_has_a_wallpaper(client):
    cid = _create(client, deityKey="Lord Hanuman")
    assert client.get("/api/v1/wallpapers/categories").json()["categories"] == []

    assert _upload(client, cid).status_code == 200
    body = client.get("/api/v1/wallpapers/categories").json()
    assert [c["slug"] for c in body["categories"]] == ["hanuman"]
    cat = body["categories"][0]
    assert cat["names"] == {"mr": "हनुमान", "hi": "हनुमान", "en": "Hanuman"}
    assert cat["count"] == 1 and cat["cover"]["thumbUrl"]
    assert len(body["latest"]) == 1 and body["total"] == 1

    page = client.get("/api/v1/wallpapers", params={"category": "hanuman"}).json()
    assert len(page["wallpapers"]) == 1 and page["hasMore"] is False


def test_large_upload_keeps_the_original_and_sends_phones_a_small_copy(client, tmp_path):
    cid = _create(client, nameMr="गणपती", nameEn="Ganesha")
    big = _jpeg(4000, 8000)
    res = _upload(client, cid, big, name="huge.JPG")
    assert res.status_code == 200, res.text
    body = res.json()
    assert body["width"] == wp.PHONE_WIDTH and body["height"] == 3200
    assert body["originalBytes"] == len(big)

    originals = list((tmp_path / "media" / "wallpaper_originals").iterdir())
    assert len(originals) == 1 and originals[0].suffix == ".jpg"
    assert originals[0].read_bytes() == big

    link = client.get(f"/api/v1/admin/wallpapers/{body['id']}/original", headers=ADMIN).json()["url"]
    assert client.get(link).content == big
    assert client.get(link.split("?")[0]).status_code == 404  # unsigned links don't open it


def test_rejects_landscape_and_non_images(client):
    cid = _create(client, nameEn="Shiva")
    assert _upload(client, cid, _jpeg(2400, 1200)).status_code == 400
    assert _upload(client, cid, b"not an image").status_code == 400
    assert client.get("/api/v1/admin/wallpapers", params={"category_id": cid}, headers=ADMIN).json()["wallpapers"] == []


def test_hidden_categories_and_wallpapers_leave_the_app(client):
    cid = _create(client, nameEn="Vitthal")
    wid = _upload(client, cid).json()["id"]
    client.patch(f"/api/v1/admin/wallpapers/{wid}", json={"active": False}, headers=ADMIN)
    assert client.get("/api/v1/wallpapers/categories").json()["categories"] == []

    client.patch(f"/api/v1/admin/wallpapers/{wid}", json={"active": True}, headers=ADMIN)
    client.patch(f"/api/v1/admin/wallpapers/categories/{cid}", json={"active": False}, headers=ADMIN)
    assert client.get("/api/v1/wallpapers/categories").json()["categories"] == []
    assert client.get("/api/v1/wallpapers", params={"category": "vitthal"}).json()["wallpapers"] == []


def test_deleting_a_full_category_asks_what_to_do_with_its_wallpapers(client):
    a = _create(client, nameEn="Hanuman")
    b = _create(client, nameEn="Ganesha")
    _upload(client, a)
    _upload(client, a)

    res = client.delete(f"/api/v1/admin/wallpapers/categories/{a}", headers=ADMIN)
    assert res.status_code == 409 and res.json()["detail"]["count"] == 2

    res = client.delete(f"/api/v1/admin/wallpapers/categories/{a}", params={"wallpapers": "move", "move_to": b}, headers=ADMIN)
    assert res.status_code == 200
    cats = client.get("/api/v1/wallpapers/categories").json()["categories"]
    assert [(c["slug"], c["count"]) for c in cats] == [("ganesha", 2)]

    res = client.delete(f"/api/v1/admin/wallpapers/categories/{b}", params={"wallpapers": "delete"}, headers=ADMIN)
    assert res.status_code == 200
    assert client.get("/api/v1/admin/wallpapers", headers=ADMIN).json()["wallpapers"] == []


def test_bulk_move_reorder_and_cover(client):
    a = _create(client, nameEn="Krishna")
    b = _create(client, nameEn="Radha")
    ids = [_upload(client, a).json()["id"] for _ in range(3)]

    client.post("/api/v1/admin/wallpapers/bulk", json={"ids": ids[:2], "action": "move", "categoryId": b}, headers=ADMIN)
    client.post("/api/v1/admin/wallpapers/categories/reorder", json={"ids": [b, a]}, headers=ADMIN)
    client.patch(f"/api/v1/admin/wallpapers/categories/{b}", json={"coverWallpaperId": ids[0]}, headers=ADMIN)

    cats = client.get("/api/v1/wallpapers/categories").json()["categories"]
    assert [(c["slug"], c["count"]) for c in cats] == [("radha", 2), ("krishna", 1)]
    assert cats[0]["cover"]["id"] == ids[0]


def test_unchanged_categories_answer_304(client):
    cid = _create(client, nameEn="Durga")
    _upload(client, cid)
    first = client.get("/api/v1/wallpapers/categories")
    again = client.get("/api/v1/wallpapers/categories", headers={"If-None-Match": first.headers["etag"]})
    assert again.status_code == 304


def test_old_wallpapers_move_into_deity_categories(tmp_path, monkeypatch):
    db_file = str(tmp_path / "old.db")
    monkeypatch.setattr(wp, "DB_PATH", db_file)

    async def run():
        import aiosqlite
        async with aiosqlite.connect(db_file) as db:
            await db.execute("""CREATE TABLE wallpapers (id INTEGER PRIMARY KEY AUTOINCREMENT, thumb_file TEXT NOT NULL,
                hd_file TEXT NOT NULL, width INTEGER NOT NULL, height INTEGER NOT NULL, deity TEXT DEFAULT '',
                source TEXT DEFAULT 'upload', prompt_key TEXT DEFAULT '', active INTEGER DEFAULT 1,
                sort_order INTEGER DEFAULT 0, downloads INTEGER DEFAULT 0, created_at TIMESTAMP NOT NULL)""")
            for deity in ("Lord Ganesha", "Lord Ganesha", ""):
                await db.execute(
                    "INSERT INTO wallpapers (thumb_file, hd_file, width, height, deity, created_at) VALUES ('t', 'h', 1, 2, ?, 'now')",
                    (deity,),
                )
            await db.commit()
        await wp.init_wallpapers_db()
        await wp.init_wallpapers_db()  # running twice changes nothing
        async with aiosqlite.connect(db_file) as db:
            async with db.execute(
                "SELECT c.slug, COUNT(*) FROM wallpapers w JOIN wallpaper_categories c ON c.id = w.category_id GROUP BY c.slug ORDER BY c.slug"
            ) as cur:
                return await cur.fetchall()

    assert asyncio.run(run()) == [("bhakti", 1), ("ganesh", 2)]
