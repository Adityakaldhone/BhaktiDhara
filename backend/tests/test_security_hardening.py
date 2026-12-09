import asyncio
import importlib
import os
import sqlite3
import tempfile
import unittest
from pathlib import Path

from fastapi.testclient import TestClient

_MODS = None


def _mods():
    global _MODS
    if _MODS is None:
        from app import database, granth, greetings, main
        _MODS = (database, granth, greetings, main)
    return _MODS


class SecurityHardeningTests(unittest.TestCase):
    def setUp(self):
        database, granth, greetings, main = _mods()
        self.tmp = tempfile.TemporaryDirectory()
        self.db_path = os.path.join(self.tmp.name, "test_sec.db")
        self.media_dir = Path(self.tmp.name) / "greetings"
        self.media_dir.mkdir(parents=True, exist_ok=True)
        self.pothi_dir = Path(self.tmp.name) / "pothi" / "dasbodh"
        self.pothi_dir.mkdir(parents=True, exist_ok=True)
        self.free_hd = "a" * 32 + ".jpg"
        self.prem_hd = "b" * 32 + ".jpg"
        self.prem_th = "c" * 32 + ".webp"
        (self.pothi_dir / "page_0001.webp").write_bytes(b"RIFF\x00\x00\x00\x00WEBP")
        (self.pothi_dir / "page_0056.webp").write_bytes(b"RIFF\x00\x00\x00\x00WEBP")
        (self.media_dir / self.free_hd).write_bytes(b"\xff\xd8\xff\xe0free")
        (self.media_dir / self.prem_hd).write_bytes(b"\xff\xd8\xff\xe0prem")
        (self.media_dir / self.prem_th).write_bytes(b"RIFF\x00\x00\x00\x00WEBP")

        self.orig_db = database.DB_PATH
        self.orig_pothi_dir = granth.POTHI_DIR
        self.orig_media_dir = greetings.MEDIA_DIR
        self.orig_use_r2 = greetings.USE_R2_STORAGE
        database.DB_PATH = self.db_path
        granth.DB_PATH = self.db_path
        granth.POTHI_DIR = Path(self.tmp.name) / "pothi"
        greetings.DB_PATH = self.db_path
        greetings.MEDIA_DIR = self.media_dir
        greetings.USE_R2_STORAGE = False

        asyncio.run(database.init_db())
        asyncio.run(greetings.init_greetings_db())
        conn = sqlite3.connect(self.db_path)
        conn.execute(
            """INSERT INTO granth_books
               (slug, title_mr, title_hi, title_en, subtitle_mr, subtitle_hi, subtitle_en,
                description_mr, description_hi, description_en, total_chapters, total_verses,
                free_chapters, cover_image, sort_order, is_active, pdf_url, page_count, pages_base_url)
               VALUES (?, 'db', 'db', 'Dasbodh', '', '', '', '', '', '', 20, 100, 1, '', 1, 1,
                       'https://cdn.example.com/locked.pdf', 100, 'https://cdn.example.com/pages')""",
            ("dasbodh",),
        )
        cat_id = conn.execute("SELECT id FROM greeting_categories WHERE slug='morning'").fetchone()[0]
        conn.execute(
            """INSERT INTO greeting_images (category_id, thumb_file, hd_file, width, height, lang, premium, active, created_at)
               VALUES (?, ?, ?, 1080, 1350, 'all', 1, 1, '2026-01-01')""",
            (cat_id, self.prem_th, self.prem_hd),
        )
        conn.execute(
            """INSERT INTO subscriptions
               (device_id, product_id, purchase_token, order_id, platform, status, is_trial,
                auto_renewing, started_at, expires_at, raw_receipt)
               VALUES ('vip-dev-1', 'vip_monthly', 'tok_1234567890abcdef', 'ord1', 'android',
                       'active', 0, 1, '2026-01-01', '2099-01-01', '')"""
        )
        conn.commit()
        conn.close()
        self.client = TestClient(main.app, raise_server_exceptions=False)

    def tearDown(self):
        database, granth, greetings, _ = _mods()
        database.DB_PATH = self.orig_db
        granth.DB_PATH = self.orig_db
        granth.POTHI_DIR = self.orig_pothi_dir
        greetings.DB_PATH = self.orig_db
        greetings.MEDIA_DIR = self.orig_media_dir
        greetings.USE_R2_STORAGE = self.orig_use_r2
        self.tmp.cleanup()

    def test_pothi_pages_enforce_entitlement_and_signed_tokens(self):
        r_free = self.client.get("/api/v1/granth/books/dasbodh/pothi/page/1")
        self.assertEqual(r_free.status_code, 200)

        r_locked = self.client.get("/api/v1/granth/books/dasbodh/pothi/page/56")
        self.assertEqual(r_locked.status_code, 403)

        r_info = self.client.get("/api/v1/granth/books/dasbodh/pothi", headers={"X-Device-Id": "vip-dev-1"})
        self.assertEqual(r_info.status_code, 200)
        token = r_info.json()["pageToken"]
        self.assertTrue(token)

        r_paid = self.client.get(f"/api/v1/granth/books/dasbodh/pothi/page/56?token={token}")
        self.assertEqual(r_paid.status_code, 200)
        self.assertIn("private", r_paid.headers.get("cache-control", ""))

    def test_granth_books_hides_locked_urls(self):
        anon = self.client.get("/api/v1/granth/books").json()
        self.assertIsNone(anon["books"][0]["pdfUrl"])
        self.assertIsNone(anon["books"][0]["pagesBaseUrl"])

        vip = self.client.get("/api/v1/granth/books", headers={"X-Device-Id": "vip-dev-1"}).json()
        self.assertTrue(vip["books"][0]["pdfUrl"])
        self.assertTrue(vip["books"][0]["pagesBaseUrl"])

    def test_premium_greeting_hd_requires_signed_url(self):
        unauth = self.client.get(f"/api/v1/greetings/media/{self.prem_hd}")
        self.assertEqual(unauth.status_code, 403)

        thumb = self.client.get(f"/api/v1/greetings/media/{self.prem_th}")
        self.assertEqual(thumb.status_code, 200)

        vip_list = self.client.get("/api/v1/greetings/images?category=morning&deviceId=vip-dev-1").json()
        hd_url = vip_list["images"][0]["hdUrl"]
        self.assertIn("sig=", hd_url)
        authed = self.client.get(hd_url)
        self.assertEqual(authed.status_code, 200)
        self.assertIn("private", authed.headers.get("cache-control", ""))

    def test_admin_rejects_query_secret_and_hardcoded_default(self):
        _, _, _, main = _mods()
        res_query = self.client.get(f"/api/v1/admin/system?secret={main.ADMIN_SECRET}")
        self.assertEqual(res_query.status_code, 401)
        res_default = self.client.get("/api/v1/admin/system", headers={"X-Admin-Secret": "mandir_secret_2026"})
        self.assertEqual(res_default.status_code, 401)


if __name__ == "__main__":
    unittest.main()
