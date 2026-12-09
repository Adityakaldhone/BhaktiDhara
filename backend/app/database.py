# pyrefly: ignore [missing-import]
import aiosqlite
import json
import os
from datetime import date, datetime, timezone, timedelta
from typing import Optional, Dict, Any, List

DB_PATH = os.getenv("DB_PATH", "bhaktidhara.db")

# All day-level buckets use Indian Standard Time.
IST_OFFSET = timedelta(hours=5, minutes=30)
IST_SQL_MODIFIER = "+330 minutes"

DEFAULT_APP_CONFIG: Dict[str, Any] = {
    "min_supported_version": "1.0.0",
    "latest_version": "1.0.4",
    "update_url": "",
    "force_update": False,
    "maintenance_mode": False,
    "maintenance_message": "",
    "feature_flags": {
        "horoscope": True,
        "panchang": True,
        "jaap": True,
        "bhajan": True,
        "ads": True,
        "premium_paywall": True,
        "status_cards": True,
        "status_card_photo": True,
        "festive_offer_popup": False,
    },
    # Renewed every time festive_offer_popup is switched on, so apps restart
    # their per-campaign popup count.
    "festive_popup_campaign": "",
}


def ist_today_str() -> str:
    return (datetime.now(timezone.utc) + IST_OFFSET).strftime("%Y-%m-%d")


def utc_now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


async def _fetch_scalar(db, sql: str, params: tuple = ()) -> int:
    async with db.execute(sql, params) as cur:
        row = await cur.fetchone()
        return (row[0] or 0) if row else 0


async def _fetch_map(db, sql: str, params: tuple = ()) -> Dict[str, int]:
    async with db.execute(sql, params) as cur:
        return {str(r[0]): r[1] for r in await cur.fetchall()}


async def init_db():
    """Initializes the SQLite database tables."""
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute("PRAGMA journal_mode=WAL")

        await db.execute("""
            CREATE TABLE IF NOT EXISTS horoscope_cache (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                date_str TEXT NOT NULL,
                rashi_id TEXT NOT NULL,
                period TEXT NOT NULL,
                lang_code TEXT NOT NULL,
                data_json TEXT NOT NULL,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                UNIQUE(date_str, rashi_id, period, lang_code)
            )
        """)

        await db.execute("""
            CREATE TABLE IF NOT EXISTS horoscope_payload_cache (
                cache_key TEXT PRIMARY KEY,
                payload_json TEXT NOT NULL,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)

        await db.execute("""
            CREATE TABLE IF NOT EXISTS panchang_cache (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                date_str TEXT NOT NULL,
                city_id TEXT NOT NULL,
                lang_code TEXT NOT NULL,
                data_json TEXT NOT NULL,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                UNIQUE(date_str, city_id, lang_code)
            )
        """)

        await db.execute("""
            CREATE TABLE IF NOT EXISTS devices (
                device_id TEXT PRIMARY KEY,
                platform TEXT NOT NULL,
                app_version TEXT NOT NULL,
                locale TEXT DEFAULT 'en',
                is_vip INTEGER DEFAULT 0,
                user_name TEXT DEFAULT '',
                city TEXT DEFAULT '',
                state TEXT DEFAULT '',
                country TEXT DEFAULT '',
                first_seen TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                last_seen TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                ping_count INTEGER DEFAULT 1
            )
        """)

        # Gracefully add new columns if table was created in older version
        for col in [
            ("user_name", "TEXT DEFAULT ''"),
            ("city", "TEXT DEFAULT ''"),
            ("state", "TEXT DEFAULT ''"),
            ("country", "TEXT DEFAULT ''"),
            ("notes", "TEXT DEFAULT ''"),
            ("vip_granted", "INTEGER DEFAULT 0"),
            ("blocked", "INTEGER DEFAULT 0"),
            ("app_instance_id", "TEXT DEFAULT ''"),
            ("device_model", "TEXT DEFAULT ''"),
            ("os_version", "TEXT DEFAULT ''"),
            # Current uninstall. Set when FCM reports the push token as
            # UNREGISTERED, cleared on the next open so the device is active again.
            ("uninstalled_at", "TEXT DEFAULT ''"),
            # Last uninstall we keep forever, including after they reinstall,
            # so a later open can be recognized as a return.
            ("last_uninstalled_at", "TEXT DEFAULT ''"),
            # When this device opened the app again after an uninstall.
            ("reinstalled_at", "TEXT DEFAULT ''"),
            ("reinstall_count", "INTEGER DEFAULT 0"),
        ]:
            try:
                await db.execute(f"ALTER TABLE devices ADD COLUMN {col[0]} {col[1]}")
            except Exception:
                pass

        await db.execute("""
            CREATE TABLE IF NOT EXISTS daily_active (
                date_str TEXT NOT NULL,
                device_id TEXT NOT NULL,
                sessions INTEGER DEFAULT 1,
                PRIMARY KEY (date_str, device_id)
            )
        """)

        await db.execute("""
            CREATE TABLE IF NOT EXISTS events (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                device_id TEXT NOT NULL,
                name TEXT NOT NULL,
                item TEXT DEFAULT '',
                props_json TEXT DEFAULT '{}',
                created_at TIMESTAMP NOT NULL
            )
        """)
        await db.execute("CREATE INDEX IF NOT EXISTS idx_events_created ON events(created_at)")
        await db.execute("CREATE INDEX IF NOT EXISTS idx_events_name ON events(name, created_at)")
        await db.execute("CREATE INDEX IF NOT EXISTS idx_events_device ON events(device_id, created_at)")
        # daily_active's primary key is (date_str, device_id), which can't serve
        # per-device lookups; the user drawer and retention need device first.
        await db.execute("CREATE INDEX IF NOT EXISTS idx_daily_active_device ON daily_active(device_id, date_str)")
        await db.execute("CREATE INDEX IF NOT EXISTS idx_devices_last_seen ON devices(last_seen)")
        await db.execute("CREATE INDEX IF NOT EXISTS idx_devices_first_seen ON devices(first_seen)")
        await db.execute("CREATE INDEX IF NOT EXISTS idx_devices_uninstalled ON devices(uninstalled_at)")
        await db.execute("CREATE INDEX IF NOT EXISTS idx_devices_last_uninstalled ON devices(last_uninstalled_at)")
        # Remember uninstalls that were recorded before the return timestamp existed.
        await db.execute(
            """
            UPDATE devices SET last_uninstalled_at = uninstalled_at
            WHERE COALESCE(uninstalled_at, '') != ''
              AND COALESCE(last_uninstalled_at, '') = ''
            """
        )

        await db.execute("""
            CREATE TABLE IF NOT EXISTS api_stats (
                date_str TEXT NOT NULL,
                metric TEXT NOT NULL,
                count INTEGER DEFAULT 0,
                PRIMARY KEY (date_str, metric)
            )
        """)

        await db.execute("""
            CREATE TABLE IF NOT EXISTS announcements (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                title TEXT NOT NULL,
                body TEXT NOT NULL,
                locale TEXT DEFAULT 'all',
                link TEXT DEFAULT '',
                active INTEGER DEFAULT 1,
                created_at TIMESTAMP NOT NULL,
                expires_at TIMESTAMP
            )
        """)

        # Per-device in-app inbox (works even when push permission is denied).
        await db.execute("""
            CREATE TABLE IF NOT EXISTS in_app_notifications (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                device_id TEXT NOT NULL,
                title TEXT NOT NULL,
                body TEXT NOT NULL,
                campaign_id INTEGER,
                request_event_id INTEGER,
                created_at TIMESTAMP NOT NULL,
                opened_at TIMESTAMP,
                dismissed_at TIMESTAMP
            )
        """)
        await db.execute(
            "CREATE INDEX IF NOT EXISTS idx_in_app_notif_device "
            "ON in_app_notifications(device_id, created_at DESC)"
        )

        await db.execute("""
            CREATE TABLE IF NOT EXISTS app_config (
                key TEXT PRIMARY KEY,
                value_json TEXT NOT NULL
            )
        """)

        await db.execute("""
            CREATE TABLE IF NOT EXISTS job_runs (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                job TEXT NOT NULL,
                started_at TIMESTAMP NOT NULL,
                finished_at TIMESTAMP,
                status TEXT DEFAULT 'running',
                detail TEXT DEFAULT ''
            )
        """)

        await db.execute("""
            CREATE TABLE IF NOT EXISTS push_tokens (
                device_id TEXT PRIMARY KEY,
                token TEXT NOT NULL,
                enabled INTEGER DEFAULT 1,
                platform TEXT DEFAULT '',
                updated_at TIMESTAMP NOT NULL
            )
        """)
        await db.execute("CREATE INDEX IF NOT EXISTS idx_push_tokens_token ON push_tokens(token)")

        await db.execute("""
            CREATE TABLE IF NOT EXISTS push_campaigns (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                title TEXT NOT NULL,
                body TEXT NOT NULL,
                image_url TEXT DEFAULT '',
                route TEXT DEFAULT '',
                aarti_id TEXT DEFAULT '',
                deity_key TEXT DEFAULT '',
                sound TEXT DEFAULT '',
                audience TEXT DEFAULT 'all',
                locale TEXT DEFAULT '',
                platform TEXT DEFAULT '',
                target_device_id TEXT DEFAULT '',
                dormant_days INTEGER DEFAULT 7,
                status TEXT DEFAULT 'scheduled',
                scheduled_at TIMESTAMP,
                repeat TEXT DEFAULT 'none',
                created_at TIMESTAMP NOT NULL,
                last_sent_at TIMESTAMP,
                send_count INTEGER DEFAULT 0,
                success_count INTEGER DEFAULT 0,
                failure_count INTEGER DEFAULT 0,
                total_reach INTEGER DEFAULT 0,
                last_error TEXT DEFAULT ''
            )
        """)
        async with db.execute("PRAGMA table_info(push_campaigns)") as cur:
            push_cols = {row[1] for row in await cur.fetchall()}
        if "deity_key" not in push_cols:
            await db.execute(
                "ALTER TABLE push_campaigns ADD COLUMN deity_key TEXT DEFAULT ''"
            )
        if "sound" not in push_cols:
            await db.execute(
                "ALTER TABLE push_campaigns ADD COLUMN sound TEXT DEFAULT ''"
            )

        await db.execute("""
            CREATE TABLE IF NOT EXISTS subscriptions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                device_id TEXT NOT NULL,
                product_id TEXT NOT NULL,
                purchase_token TEXT NOT NULL,
                order_id TEXT DEFAULT '',
                platform TEXT NOT NULL DEFAULT 'android',
                status TEXT NOT NULL DEFAULT 'active',
                is_trial INTEGER DEFAULT 0,
                auto_renewing INTEGER DEFAULT 1,
                started_at TIMESTAMP NOT NULL,
                expires_at TIMESTAMP NOT NULL,
                raw_receipt TEXT DEFAULT '',
                updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                UNIQUE(device_id, purchase_token)
            )
        """)
        await db.execute("CREATE INDEX IF NOT EXISTS idx_subs_device ON subscriptions(device_id, expires_at)")
        await db.execute("CREATE INDEX IF NOT EXISTS idx_subs_token ON subscriptions(purchase_token)")

        # Pub/Sub delivers RTDN at-least-once; this makes renewal handling idempotent.
        await db.execute("""
            CREATE TABLE IF NOT EXISTS rtdn_processed (
                message_key TEXT PRIMARY KEY,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)

        await db.execute("""
            CREATE TABLE IF NOT EXISTS admin_audit (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                action TEXT NOT NULL,
                detail TEXT DEFAULT '',
                created_at TIMESTAMP NOT NULL
            )
        """)

        # ── Sacred Granthas & Scriptures ─────────────────────────────────────
        await db.execute("""
            CREATE TABLE IF NOT EXISTS granth_books (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                slug TEXT UNIQUE NOT NULL,
                title_mr TEXT NOT NULL,
                title_hi TEXT NOT NULL,
                title_en TEXT NOT NULL,
                subtitle_mr TEXT,
                subtitle_hi TEXT,
                subtitle_en TEXT,
                description_mr TEXT,
                description_hi TEXT,
                description_en TEXT,
                total_chapters INTEGER DEFAULT 0,
                total_verses INTEGER DEFAULT 0,
                free_chapters INTEGER DEFAULT 1,
                cover_image TEXT,
                sort_order INTEGER DEFAULT 1,
                is_active INTEGER DEFAULT 1,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)

        for col in [
            ("pdf_url", "TEXT"),
            ("page_count", "INTEGER DEFAULT 0"),
            ("pages_base_url", "TEXT"),
        ]:
            try:
                await db.execute(f"ALTER TABLE granth_books ADD COLUMN {col[0]} {col[1]}")
            except Exception:
                pass

        await db.execute("""
            CREATE TABLE IF NOT EXISTS granth_chapters (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                book_slug TEXT NOT NULL,
                chapter_number INTEGER NOT NULL,
                name_mr TEXT,
                name_hi TEXT,
                name_en TEXT,
                name_sanskrit TEXT,
                summary_mr TEXT,
                summary_hi TEXT,
                summary_en TEXT,
                verses_count INTEGER DEFAULT 0,
                UNIQUE(book_slug, chapter_number)
            )
        """)

        await db.execute("""
            CREATE TABLE IF NOT EXISTS granth_verses (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                book_slug TEXT NOT NULL,
                chapter_number INTEGER NOT NULL,
                verse_number INTEGER NOT NULL,
                slok TEXT NOT NULL,
                transliteration TEXT,
                word_meanings TEXT,
                meaning_mr TEXT,
                meaning_hi TEXT,
                meaning_en TEXT,
                UNIQUE(book_slug, chapter_number, verse_number)
            )
        """)

        # ── Remote aarti / deity catalog (hot-published without app update) ──
        await db.execute("""
            CREATE TABLE IF NOT EXISTS remote_aartis (
                id TEXT PRIMARY KEY,
                payload_json TEXT NOT NULL,
                enabled INTEGER NOT NULL DEFAULT 1,
                sort_order INTEGER NOT NULL DEFAULT 0,
                updated_at TEXT NOT NULL
            )
        """)
        await db.execute("""
            CREATE TABLE IF NOT EXISTS remote_deities (
                key TEXT PRIMARY KEY,
                payload_json TEXT NOT NULL,
                enabled INTEGER NOT NULL DEFAULT 1,
                sort_order INTEGER NOT NULL DEFAULT 0,
                updated_at TEXT NOT NULL
            )
        """)
        async with db.execute("PRAGMA table_info(remote_deities)") as cur:
            deity_cols = {row[1] for row in await cur.fetchall()}
        if "sort_order" not in deity_cols:
            await db.execute(
                "ALTER TABLE remote_deities ADD COLUMN sort_order INTEGER NOT NULL DEFAULT 0"
            )

        await db.execute("""
            CREATE TABLE IF NOT EXISTS catalog_sort_overrides (
                target_type TEXT NOT NULL,
                target_id TEXT NOT NULL,
                sort_order INTEGER NOT NULL DEFAULT 0,
                updated_at TEXT NOT NULL,
                PRIMARY KEY (target_type, target_id)
            )
        """)

        # Deep-link fields for in-app inbox (push tap parity).
        async with db.execute("PRAGMA table_info(in_app_notifications)") as cur:
            inbox_cols = {row[1] for row in await cur.fetchall()}
        for col, decl in (
            ("route", "TEXT DEFAULT ''"),
            ("aarti_id", "TEXT DEFAULT ''"),
            ("deity_key", "TEXT DEFAULT ''"),
        ):
            if col not in inbox_cols:
                await db.execute(f"ALTER TABLE in_app_notifications ADD COLUMN {col} {decl}")

        await db.commit()


# ── Horoscope Cache Methods ──────────────────────────────────────────────────

async def read_horoscope_payload(key: str) -> Optional[Dict[str, Any]]:
    """Reads a versioned horoscope payload by its compound cache key."""
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            "SELECT payload_json FROM horoscope_payload_cache WHERE cache_key = ?",
            (key,),
        ) as cur:
            row = await cur.fetchone()
            if row:
                return json.loads(row[0])
            return None


async def upsert_horoscope_payload(key: str, payload: Dict[str, Any]) -> None:
    """Atomically inserts or updates a versioned horoscope payload by key and mirrors to legacy cache."""
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute(
            """
            INSERT INTO horoscope_payload_cache (cache_key, payload_json)
            VALUES (?, ?)
            ON CONFLICT(cache_key)
            DO UPDATE SET payload_json = excluded.payload_json, created_at = CURRENT_TIMESTAMP
            """,
            (key, json.dumps(payload, ensure_ascii=False)),
        )
        forecast_date = payload.get("forecastDate")
        rashi_id = payload.get("rashiId")
        period = payload.get("period", "today")
        lang_code = payload.get("langCode", "mr")
        if forecast_date and rashi_id:
            await db.execute(
                """
                INSERT INTO horoscope_cache (date_str, rashi_id, period, lang_code, data_json)
                VALUES (?, ?, ?, ?, ?)
                ON CONFLICT(date_str, rashi_id, period, lang_code)
                DO UPDATE SET data_json = excluded.data_json, created_at = CURRENT_TIMESTAMP
                """,
                (forecast_date, rashi_id, period, lang_code, json.dumps(payload, ensure_ascii=False)),
            )
        await db.commit()


async def get_cached_horoscope(date_str: str, rashi_id: str, period: str, lang_code: str) -> Optional[Dict[str, Any]]:
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            """
            SELECT data_json FROM horoscope_cache
            WHERE date_str = ? AND rashi_id = ? AND period = ? AND lang_code = ?
            """,
            (date_str, rashi_id, period, lang_code)
        ) as cursor:
            row = await cursor.fetchone()
            if row:
                return json.loads(row[0])
            return None


async def save_cached_horoscope(date_str: str, rashi_id: str, period: str, lang_code: str, data: Dict[str, Any]):
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute(
            """
            INSERT INTO horoscope_cache (date_str, rashi_id, period, lang_code, data_json)
            VALUES (?, ?, ?, ?, ?)
            ON CONFLICT(date_str, rashi_id, period, lang_code)
            DO UPDATE SET data_json = excluded.data_json, created_at = CURRENT_TIMESTAMP
            """,
            (date_str, rashi_id, period, lang_code, json.dumps(data, ensure_ascii=False))
        )
        await db.commit()


# ── Panchang Cache Methods ───────────────────────────────────────────────────

async def get_cached_panchang(date_str: str, city_id: str, lang_code: str) -> Optional[Dict[str, Any]]:
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            """
            SELECT data_json FROM panchang_cache
            WHERE date_str = ? AND city_id = ? AND lang_code = ?
            """,
            (date_str, city_id, lang_code)
        ) as cursor:
            row = await cursor.fetchone()
            if row:
                return json.loads(row[0])
            return None


async def save_cached_panchang(date_str: str, city_id: str, lang_code: str, data: Dict[str, Any]):
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute(
            """
            INSERT INTO panchang_cache (date_str, city_id, lang_code, data_json)
            VALUES (?, ?, ?, ?)
            ON CONFLICT(date_str, city_id, lang_code)
            DO UPDATE SET data_json = excluded.data_json, created_at = CURRENT_TIMESTAMP
            """,
            (date_str, city_id, lang_code, json.dumps(data, ensure_ascii=False))
        )
        await db.commit()


async def clear_cache(older_than_days: Optional[int] = None) -> Dict[str, int]:
    """Deletes cached horoscope/panchang rows. `None` clears everything."""
    async with aiosqlite.connect(DB_PATH) as db:
        if older_than_days is None:
            await db.execute("DELETE FROM horoscope_payload_cache")
            h = await db.execute("DELETE FROM horoscope_cache")
            p = await db.execute("DELETE FROM panchang_cache")
        else:
            cutoff = (datetime.now(timezone.utc) + IST_OFFSET - timedelta(days=older_than_days)).strftime("%Y-%m-%d")
            await db.execute("DELETE FROM horoscope_payload_cache WHERE created_at < ?", (cutoff,))
            h = await db.execute("DELETE FROM horoscope_cache WHERE date_str < ?", (cutoff,))
            p = await db.execute("DELETE FROM panchang_cache WHERE date_str < ?", (cutoff,))
        await db.commit()
        return {"horoscope_deleted": h.rowcount, "panchang_deleted": p.rowcount}


# ── API usage counters ───────────────────────────────────────────────────────

async def increment_api_stat(metric: str, amount: int = 1):
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute(
            """
            INSERT INTO api_stats (date_str, metric, count) VALUES (?, ?, ?)
            ON CONFLICT(date_str, metric) DO UPDATE SET count = api_stats.count + excluded.count
            """,
            (ist_today_str(), metric, amount),
        )
        await db.commit()


# ── Anonymous Telemetry / Device Methods ─────────────────────────────────────

async def record_device_ping(
    device_id: str,
    platform: str,
    app_version: str,
    locale: str,
    is_vip: bool,
    user_name: Optional[str] = None,
    city: Optional[str] = None,
    state: Optional[str] = None,
    country: Optional[str] = None,
    device_model: Optional[str] = None,
    os_version: Optional[str] = None,
) -> Dict[str, Any]:
    """Upserts a device ping with optional user-provided name & location.

    Returns the admin-controlled flags for this device.
    """
    now = utc_now_iso()
    u_name = (user_name or "").strip()[:80]
    c_name = (city or "").strip()[:80]
    s_name = (state or "").strip()[:80]
    ctry_name = (country or "").strip()[:80]
    d_model = (device_model or "").strip()[:80]
    os_ver = (os_version or "").strip()[:40]

    async with aiosqlite.connect(DB_PATH) as db:
        was_uninstalled = ""
        async with db.execute(
            "SELECT COALESCE(uninstalled_at, '') FROM devices WHERE device_id = ?",
            (device_id,),
        ) as cur:
            prev = await cur.fetchone()
            if prev and prev[0]:
                was_uninstalled = prev[0]

        await db.execute(
            """
            INSERT INTO devices (
                device_id, platform, app_version, locale, is_vip,
                user_name, city, state, country, device_model, os_version,
                first_seen, last_seen, ping_count
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1)
            ON CONFLICT(device_id) DO UPDATE SET
                platform = excluded.platform,
                app_version = excluded.app_version,
                locale = excluded.locale,
                is_vip = excluded.is_vip,
                device_model = CASE WHEN excluded.device_model != '' THEN excluded.device_model ELSE devices.device_model END,
                os_version = CASE WHEN excluded.os_version != '' THEN excluded.os_version ELSE devices.os_version END,
                user_name = CASE WHEN excluded.user_name != '' THEN excluded.user_name ELSE devices.user_name END,
                city = CASE WHEN excluded.city != '' THEN excluded.city ELSE devices.city END,
                state = CASE WHEN excluded.state != '' THEN excluded.state ELSE devices.state END,
                country = CASE WHEN excluded.country != '' THEN excluded.country ELSE devices.country END,
                last_seen = ?,
                -- Keep the uninstall time. Clearing only the current flag is what
                -- lets the next open count as a reinstall instead of a new user.
                last_uninstalled_at = CASE
                    WHEN COALESCE(devices.uninstalled_at, '') != '' THEN devices.uninstalled_at
                    ELSE COALESCE(devices.last_uninstalled_at, '')
                END,
                reinstalled_at = CASE
                    WHEN COALESCE(devices.uninstalled_at, '') != '' THEN ?
                    ELSE COALESCE(devices.reinstalled_at, '')
                END,
                reinstall_count = COALESCE(devices.reinstall_count, 0) + CASE
                    WHEN COALESCE(devices.uninstalled_at, '') != '' THEN 1
                    ELSE 0
                END,
                uninstalled_at = '',
                ping_count = devices.ping_count + 1
            """,
            (
                device_id, platform, app_version, locale, 1 if is_vip else 0,
                u_name, c_name, s_name, ctry_name, d_model, os_ver,
                now, now, now, now,
            )
        )
        await db.execute(
            """
            INSERT INTO daily_active (date_str, device_id, sessions) VALUES (?, ?, 1)
            ON CONFLICT(date_str, device_id) DO UPDATE SET sessions = daily_active.sessions + 1
            """,
            (ist_today_str(), device_id),
        )
        await db.execute(
            "INSERT INTO events (device_id, name, item, props_json, created_at) VALUES (?, 'app_open', '', '{}', ?)",
            (device_id, now),
        )
        if was_uninstalled:
            await db.execute(
                "INSERT INTO events (device_id, name, item, props_json, created_at) VALUES (?, 'app_reinstall', '', ?, ?)",
                (device_id, json.dumps({"uninstalledAt": was_uninstalled}), now),
            )
        await db.commit()

        async with db.execute(
            "SELECT vip_granted, blocked FROM devices WHERE device_id = ?", (device_id,)
        ) as cur:
            row = await cur.fetchone()

        # Check if device has an active paid or trial subscription
        is_sub_active = False
        async with db.execute(
            "SELECT 1 FROM subscriptions WHERE device_id = ? AND status = 'active' AND datetime(expires_at) > datetime('now') LIMIT 1",
            (device_id,),
        ) as cur:
            sub_row = await cur.fetchone()
            if sub_row:
                is_sub_active = True

        vip_active = (bool(row[0]) if row else False) or is_sub_active

        return {
            "vipGranted": vip_active,
            "blocked": bool(row[1]) if row else False,
        }


async def save_app_instance_id(device_id: str, app_instance_id: str, platform: str) -> None:
    """Stores the device's GA4 app_instance_id, used to send Measurement Protocol
    events (renewals, trial conversions) from the RTDN webhook."""
    now = utc_now_iso()
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute(
            """
            INSERT INTO devices (device_id, platform, app_version, app_instance_id, first_seen, last_seen, ping_count)
            VALUES (?, ?, '', ?, ?, ?, 0)
            ON CONFLICT(device_id) DO UPDATE SET app_instance_id = excluded.app_instance_id
            """,
            (device_id, platform, app_instance_id, now, now),
        )
        await db.commit()


async def migrate_device_id(old_id: str, new_id: str) -> bool:
    """Re-keys every record of `old_id` to `new_id`, merging if `new_id` already exists.

    Returns True when `old_id` had a device row to move.
    """
    if not old_id or not new_id or old_id == new_id:
        return False

    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute("SELECT * FROM devices WHERE device_id = ?", (old_id,)) as cur:
            old = await cur.fetchone()
        async with db.execute("SELECT * FROM devices WHERE device_id = ?", (new_id,)) as cur:
            new = await cur.fetchone()

        moved = old is not None
        if old is not None and new is None:
            await db.execute("UPDATE devices SET device_id = ? WHERE device_id = ?", (new_id, old_id))
        elif old is not None:
            def pick(col: str) -> str:
                return new[col] if (new[col] or "") != "" else (old[col] or "")

            def text(row, col: str) -> str:
                try:
                    return row[col] or ""
                except (KeyError, IndexError):
                    return ""

            def num(row, col: str) -> int:
                try:
                    return int(row[col] or 0)
                except (KeyError, IndexError, TypeError, ValueError):
                    return 0

            old_uninstalled = text(old, "uninstalled_at")
            new_uninstalled = text(new, "uninstalled_at")
            last_uninstalled = max(
                text(old, "last_uninstalled_at"),
                text(new, "last_uninstalled_at"),
                old_uninstalled,
                new_uninstalled,
            )
            reinstall_count = num(old, "reinstall_count") + num(new, "reinstall_count")
            reinstalled_at = max(text(old, "reinstalled_at"), text(new, "reinstalled_at"))
            # The kept id is the one the app is opening now. An uninstalled old
            # id folded into a live id is itself a return.
            if old_uninstalled and not new_uninstalled:
                reinstall_count += 1
                reinstalled_at = max(reinstalled_at, utc_now_iso())

            await db.execute(
                """
                UPDATE devices SET
                    is_vip = ?, vip_granted = ?, blocked = ?,
                    user_name = ?, city = ?, state = ?, country = ?, notes = ?,
                    first_seen = ?, ping_count = ?,
                    uninstalled_at = ?, last_uninstalled_at = ?,
                    reinstalled_at = ?, reinstall_count = ?
                WHERE device_id = ?
                """,
                (
                    max(old["is_vip"] or 0, new["is_vip"] or 0),
                    max(old["vip_granted"] or 0, new["vip_granted"] or 0),
                    max(old["blocked"] or 0, new["blocked"] or 0),
                    pick("user_name"), pick("city"), pick("state"), pick("country"),
                    f"{old['notes'] or ''} {new['notes'] or ''}".strip(),
                    min(str(old["first_seen"]), str(new["first_seen"])),
                    (old["ping_count"] or 0) + (new["ping_count"] or 0),
                    new_uninstalled,
                    last_uninstalled,
                    reinstalled_at,
                    reinstall_count,
                    new_id,
                ),
            )
            await db.execute("DELETE FROM devices WHERE device_id = ?", (old_id,))

        await db.execute(
            """
            INSERT INTO daily_active (date_str, device_id, sessions)
            SELECT date_str, ?, sessions FROM daily_active WHERE device_id = ? AND true
            ON CONFLICT(date_str, device_id) DO UPDATE SET
                sessions = daily_active.sessions + excluded.sessions
            """,
            (new_id, old_id),
        )
        await db.execute("DELETE FROM daily_active WHERE device_id = ?", (old_id,))

        await db.execute("UPDATE events SET device_id = ? WHERE device_id = ?", (new_id, old_id))

        # The new ID's own push token is fresher, so keep it on conflict.
        await db.execute("UPDATE OR IGNORE push_tokens SET device_id = ? WHERE device_id = ?", (new_id, old_id))
        await db.execute("DELETE FROM push_tokens WHERE device_id = ?", (old_id,))

        await db.execute("UPDATE OR IGNORE subscriptions SET device_id = ? WHERE device_id = ?", (new_id, old_id))
        await db.execute("DELETE FROM subscriptions WHERE device_id = ?", (old_id,))

        await db.execute(
            "UPDATE push_campaigns SET target_device_id = ? WHERE target_device_id = ?", (new_id, old_id)
        )
        await db.commit()
        return moved


def _clamp_event_timestamp(raw_ts: Any, now_dt: datetime, now_iso: str) -> str:
    """Clamps client event timestamps to server time when phone clocks are skewed."""
    if not raw_ts:
        return now_iso
    try:
        dt = datetime.fromisoformat(str(raw_ts).strip().replace("Z", "+00:00"))
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        dt = dt.astimezone(timezone.utc)
    except Exception:
        return now_iso
    if dt > now_dt + timedelta(minutes=2) or dt < now_dt - timedelta(days=7):
        return now_iso
    return dt.isoformat()


async def record_events(device_id: str, events: List[Dict[str, Any]]):
    """Stores a batch of feature-usage events from a device."""
    if not events:
        return
    now_dt = datetime.now(timezone.utc)
    now = now_dt.isoformat()
    rows = []
    for e in events[:100]:
        name = str(e.get("name", "")).strip()[:60]
        if not name:
            continue
        props = e.get("props") or {}
        item = str(props.get("item", "")).strip()[:120]
        created = _clamp_event_timestamp(e.get("ts"), now_dt, now)[:40]
        rows.append((device_id, name, item, json.dumps(props, ensure_ascii=False)[:2000], created))
    if not rows:
        return
    async with aiosqlite.connect(DB_PATH) as db:
        await db.executemany(
            "INSERT INTO events (device_id, name, item, props_json, created_at) VALUES (?, ?, ?, ?, ?)",
            rows,
        )
        await db.execute(
            "UPDATE devices SET last_seen = ? WHERE device_id = ? AND datetime(last_seen) < datetime(?)",
            (now, device_id, now),
        )
        await db.commit()


async def prune_old_events(keep_days: int = 180) -> int:
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute(
            "DELETE FROM events WHERE datetime(created_at) < datetime('now', ?)",
            (f"-{keep_days} day",),
        )
        await db.commit()
        return cur.rowcount


# ── Admin: legacy summary (used by /api/v1/admin/stats) ──────────────────────

async def get_admin_metrics() -> Dict[str, Any]:
    """Computes total installs, DAU, MAU, VIP subscribers, cities, and recent devices."""
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        total_devices = await _fetch_scalar(db, "SELECT COUNT(*) FROM devices")
        dau = await _fetch_scalar(db, "SELECT COUNT(*) FROM devices WHERE datetime(last_seen) >= datetime('now', '-1 day')")
        mau = await _fetch_scalar(db, "SELECT COUNT(*) FROM devices WHERE datetime(last_seen) >= datetime('now', '-30 day')")
        vip_subscribers = await _fetch_scalar(db, "SELECT COUNT(*) FROM devices WHERE is_vip = 1 OR vip_granted = 1")
        platforms = await _fetch_map(db, "SELECT platform, COUNT(*) FROM devices GROUP BY platform")
        locales = await _fetch_map(db, "SELECT locale, COUNT(*) FROM devices GROUP BY locale")
        cities = await _fetch_map(
            db, "SELECT city, COUNT(*) AS cnt FROM devices WHERE city != '' GROUP BY city ORDER BY cnt DESC LIMIT 15"
        )
        horoscope_cache_count = await _fetch_scalar(db, "SELECT COUNT(*) FROM horoscope_cache")
        panchang_cache_count = await _fetch_scalar(db, "SELECT COUNT(*) FROM panchang_cache")
        active_subs_count = await _fetch_scalar(
            db, "SELECT COUNT(*) FROM subscriptions WHERE status = 'active' AND datetime(expires_at) > datetime('now')"
        )

        return {
            "total_installs": total_devices,
            "daily_active_users_dau": dau,
            "monthly_active_users_mau": mau,
            "vip_subscribers": vip_subscribers,
            "active_subscriptions": active_subs_count,
            "platforms": platforms,
            "locales": locales,
            "cities": cities,
            "cache_entries": {
                "horoscope_count": horoscope_cache_count,
                "panchang_count": panchang_cache_count,
            },
        }


# ── Admin: overview ──────────────────────────────────────────────────────────

def _day_series(days: int) -> List[str]:
    today = datetime.now(timezone.utc) + IST_OFFSET
    return [(today - timedelta(days=i)).strftime("%Y-%m-%d") for i in range(days - 1, -1, -1)]


def _ist_activity_cutoffs() -> Dict[str, str]:
    """IST day boundaries matching the 60-day orange-square activity heatmap."""
    today = (datetime.now(timezone.utc) + IST_OFFSET).date()
    return {
        "today": today.isoformat(),
        # Last 7 squares (today .. today-6d) and last 30 squares (today .. today-29d).
        "active_7d": (today - timedelta(days=6)).isoformat(),
        "active_30d": (today - timedelta(days=29)).isoformat(),
        # Installed at least 30 full calendar days ago.
        "installed_30d": (today - timedelta(days=30)).isoformat(),
    }


_LAST_ACTIVE_DAY_SQL = (
    f"COALESCE((SELECT MAX(da.date_str) FROM daily_active da WHERE da.device_id = devices.device_id), "
    f"date(devices.last_seen, '{IST_SQL_MODIFIER}'))"
)
_INSTALL_DAY_SQL = f"date(devices.first_seen, '{IST_SQL_MODIFIER}')"
_NOT_UNINSTALLED_SQL = "COALESCE(devices.uninstalled_at, '') = ''"
# Latest uninstall we still remember. uninstalled_at is cleared when they come
# back; last_uninstalled_at is what stays so a return is visible.
_REMEMBERED_UNINSTALL_SQL = "COALESCE(NULLIF(last_uninstalled_at, ''), NULLIF(uninstalled_at, ''))"
_RETAINED_30D_SQL = (
    f"({_INSTALL_DAY_SQL} <= ? AND {_NOT_UNINSTALLED_SQL} AND EXISTS ("
    f"SELECT 1 FROM daily_active da WHERE da.device_id = devices.device_id AND da.date_str >= ?))"
)
_NEVER_MISSED_SQL = (
    f"(COALESCE(devices.first_seen, '') != '' AND {_INSTALL_DAY_SQL} <= ? "
    f"AND (SELECT COUNT(*) FROM daily_active da WHERE da.device_id = devices.device_id "
    f"AND da.date_str >= {_INSTALL_DAY_SQL} AND da.date_str <= ?) "
    f"= (CAST(julianday(?) - julianday({_INSTALL_DAY_SQL}) AS INTEGER) + 1))"
)


def _ist_date_from_iso(iso_str: str, fallback: date) -> date:
    if not iso_str:
        return fallback
    try:
        dt = datetime.fromisoformat(iso_str.strip().replace("Z", "+00:00"))
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        return (dt + IST_OFFSET).date()
    except Exception:
        try:
            return date.fromisoformat(iso_str.strip()[:10])
        except Exception:
            return fallback


def _summarize_user_activity(active_dates_desc: List[str], first_seen: str, last_seen: str) -> Dict[str, Any]:
    """Computes streak, 30+d retention, never-missed, and heatmap status strictly from daily_active."""
    today = (datetime.now(timezone.utc) + IST_OFFSET).date()
    today_iso = today.isoformat()
    install_date = _ist_date_from_iso(first_seen, today)
    active_dates: set[date] = set()
    for d in active_dates_desc:
        if not d or d > today_iso:
            continue
        try:
            active_dates.add(date.fromisoformat(d))
        except ValueError:
            continue

    last_active = max(active_dates) if active_dates else _ist_date_from_iso(last_seen, today)
    days_since_last = max(0, (today - last_active).days)
    if days_since_last <= 6:
        status = "active"
    elif days_since_last <= 29:
        status = "at_risk"
    else:
        status = "dormant"

    yesterday = today - timedelta(days=1)
    if today in active_dates:
        cursor: Optional[date] = today
    elif yesterday in active_dates:
        cursor = yesterday
    else:
        cursor = None
    current_streak = 0
    while cursor is not None and cursor in active_dates:
        current_streak += 1
        cursor -= timedelta(days=1)

    longest_streak = 0
    run_len = 0
    prev_day: Optional[date] = None
    for d in sorted(active_dates):
        run_len = run_len + 1 if prev_day is not None and (d - prev_day).days == 1 else 1
        if run_len > longest_streak:
            longest_streak = run_len
        prev_day = d

    days_since_install = max(1, (today - install_date).days + 1)
    active_since_install = sum(1 for d in active_dates if install_date <= d <= today)
    never_missed = bool(first_seen) and install_date <= today and active_since_install == days_since_install
    completed_30d = (today - install_date).days >= 30
    cutoff_30d = today - timedelta(days=29)
    retained_30d_plus = completed_30d and any(d >= cutoff_30d for d in active_dates)

    return {
        "status": status,
        "daysSinceLast": days_since_last,
        "lastActiveDate": last_active.isoformat(),
        "currentStreak": current_streak,
        "longestStreak": longest_streak,
        "streakActiveToday": today in active_dates,
        "daysSinceInstall": days_since_install,
        "activeDaysSinceInstall": active_since_install,
        "totalActiveDays": len(active_dates),
        "neverMissedSinceInstall": never_missed,
        "completed30d": completed_30d,
        "retained30dPlus": retained_30d_plus,
    }


async def get_overview(days: int = 30) -> Dict[str, Any]:
    days = max(7, min(days, 180))
    cut = _ist_activity_cutoffs()
    today = cut["today"]
    cutoff_7d = cut["active_7d"]
    cutoff_30d = cut["active_30d"]
    installed_30d = cut["installed_30d"]
    async with aiosqlite.connect(DB_PATH) as db:
        total = await _fetch_scalar(db, "SELECT COUNT(*) FROM devices")
        new_today = await _fetch_scalar(
            db, f"SELECT COUNT(*) FROM devices WHERE date(first_seen, '{IST_SQL_MODIFIER}') = ?", (today,)
        )
        new_7d = await _fetch_scalar(
            db, f"SELECT COUNT(*) FROM devices WHERE {_INSTALL_DAY_SQL} >= ?", (cutoff_7d,)
        )
        prev_7d_start = (datetime.fromisoformat(cutoff_7d).date() - timedelta(days=7)).isoformat()
        new_prev_7d = await _fetch_scalar(
            db,
            f"SELECT COUNT(*) FROM devices WHERE {_INSTALL_DAY_SQL} >= ? AND {_INSTALL_DAY_SQL} < ?",
            (prev_7d_start, cutoff_7d),
        )
        dau = await _fetch_scalar(db, "SELECT COUNT(*) FROM daily_active WHERE date_str = ?", (today,))
        wau = await _fetch_scalar(
            db, f"SELECT COUNT(*) FROM devices WHERE {_LAST_ACTIVE_DAY_SQL} >= ?", (cutoff_7d,)
        )
        mau = await _fetch_scalar(
            db, f"SELECT COUNT(*) FROM devices WHERE {_LAST_ACTIVE_DAY_SQL} >= ?", (cutoff_30d,)
        )
        # Activity-based lifecycle from daily_active; excludes uninstalled devices so
        # the Uninstalled segment stays separate on Userbase Lifecycle.
        dormant = await _fetch_scalar(
            db, f"SELECT COUNT(*) FROM devices WHERE {_LAST_ACTIVE_DAY_SQL} < ? AND {_NOT_UNINSTALLED_SQL}", (cutoff_30d,)
        )
        at_risk = await _fetch_scalar(
            db,
            f"SELECT COUNT(*) FROM devices WHERE {_LAST_ACTIVE_DAY_SQL} < ? AND {_LAST_ACTIVE_DAY_SQL} >= ? AND {_NOT_UNINSTALLED_SQL}",
            (cutoff_7d, cutoff_30d),
        )
        returning_active = await _fetch_scalar(
            db,
            f"SELECT COUNT(*) FROM devices WHERE {_LAST_ACTIVE_DAY_SQL} >= ? AND {_INSTALL_DAY_SQL} < ? AND {_NOT_UNINSTALLED_SQL}",
            (cutoff_7d, cutoff_7d),
        )
        new_active_7d = await _fetch_scalar(
            db,
            f"SELECT COUNT(*) FROM devices WHERE {_LAST_ACTIVE_DAY_SQL} >= ? AND {_INSTALL_DAY_SQL} >= ? AND {_NOT_UNINSTALLED_SQL}",
            (cutoff_7d, cutoff_7d),
        )
        eligible_30d_plus = await _fetch_scalar(
            db, f"SELECT COUNT(*) FROM devices WHERE {_INSTALL_DAY_SQL} <= ?", (installed_30d,)
        )
        retained_30d_plus = await _fetch_scalar(
            db, f"SELECT COUNT(*) FROM devices WHERE {_RETAINED_30D_SQL}", (installed_30d, cutoff_30d)
        )
        never_missed = await _fetch_scalar(
            db, f"SELECT COUNT(*) FROM devices WHERE {_NEVER_MISSED_SQL}", (today, today, today)
        )
        never_missed_multi_day = await _fetch_scalar(
            db,
            f"SELECT COUNT(*) FROM devices WHERE {_NEVER_MISSED_SQL} AND {_INSTALL_DAY_SQL} < ?",
            (today, today, today, today),
        )
        uninstalled = await _fetch_scalar(db, "SELECT COUNT(*) FROM devices WHERE COALESCE(uninstalled_at, '') != ''")
        uninstalled_7d = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM devices WHERE COALESCE(uninstalled_at, '') != '' "
            "AND datetime(uninstalled_at) >= datetime('now', '-7 day')",
        )
        reinstalled = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM devices WHERE COALESCE(uninstalled_at, '') = '' "
            "AND COALESCE(last_uninstalled_at, '') != ''",
        )
        reinstalled_7d = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM devices WHERE COALESCE(uninstalled_at, '') = '' "
            "AND COALESCE(reinstalled_at, '') != '' "
            "AND datetime(reinstalled_at) >= datetime('now', '-7 day')",
        )
        async with db.execute(
            "SELECT AVG(julianday(last_seen) - julianday(first_seen)) FROM devices "
            "WHERE COALESCE(uninstalled_at, '') != ''"
        ) as cur:
            row = await cur.fetchone()
            avg_days_before_uninstall = round(row[0], 1) if row and row[0] is not None else None
        vip_paid = await _fetch_scalar(db, "SELECT COUNT(*) FROM devices WHERE is_vip = 1")
        vip_granted = await _fetch_scalar(db, "SELECT COUNT(*) FROM devices WHERE vip_granted = 1 AND is_vip = 0")
        blocked = await _fetch_scalar(db, "SELECT COUNT(*) FROM devices WHERE blocked = 1")
        sessions_today = await _fetch_scalar(
            db, "SELECT COALESCE(SUM(sessions), 0) FROM daily_active WHERE date_str = ?", (today,)
        )

        # Active subscription & MRR snapshot for executive overview
        active_sub_by_plan = await _fetch_map(
            db,
            "SELECT product_id, COUNT(*) FROM subscriptions "
            "WHERE status = 'active' AND is_trial = 0 AND datetime(expires_at) > datetime('now') GROUP BY 1",
        )
        active_paid_subs = sum(active_sub_by_plan.values())
        active_trial_subs = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM subscriptions "
            "WHERE status = 'active' AND is_trial = 1 AND datetime(expires_at) > datetime('now')",
        )
        active_revenue_inr = sum(PLAN_PRICES_INR.get(pid, 0) * cnt for pid, cnt in active_sub_by_plan.items())
        mrr_inr = round(
            sum(
                (PLAN_PRICES_INR.get(pid, 0) * 30.0 / max(1, PLAN_DURATION_DAYS.get(pid, 30))) * cnt
                for pid, cnt in active_sub_by_plan.items()
            ),
            1,
        )

        series_days = _day_series(days)
        start = series_days[0]
        installs_by_day = await _fetch_map(
            db,
            f"SELECT date(first_seen, '{IST_SQL_MODIFIER}') AS d, COUNT(*) FROM devices "
            f"WHERE date(first_seen, '{IST_SQL_MODIFIER}') >= ? GROUP BY d",
            (start,),
        )
        active_by_day = await _fetch_map(
            db, "SELECT date_str, COUNT(*) FROM daily_active WHERE date_str >= ? GROUP BY date_str", (start,)
        )
        sessions_by_day = await _fetch_map(
            db, "SELECT date_str, SUM(sessions) FROM daily_active WHERE date_str >= ? GROUP BY date_str", (start,)
        )
        uninstalls_by_day = await _fetch_map(
            db,
            f"SELECT date({_REMEMBERED_UNINSTALL_SQL}, '{IST_SQL_MODIFIER}') AS d, COUNT(*) FROM devices "
            f"WHERE {_REMEMBERED_UNINSTALL_SQL} IS NOT NULL "
            f"AND date({_REMEMBERED_UNINSTALL_SQL}, '{IST_SQL_MODIFIER}') >= ? GROUP BY d",
            (start,),
        )
        installs_before = await _fetch_scalar(
            db, f"SELECT COUNT(*) FROM devices WHERE date(first_seen, '{IST_SQL_MODIFIER}') < ?", (start,)
        )
        cumulative, running = [], installs_before
        for d in series_days:
            running += installs_by_day.get(d, 0)
            cumulative.append(running)

        hourly = await _fetch_map(
            db,
            f"SELECT CAST(strftime('%H', created_at, '{IST_SQL_MODIFIER}') AS INTEGER) AS h, COUNT(*) FROM events "
            "WHERE name = 'app_open' AND datetime(created_at) >= datetime('now', '-14 day') GROUP BY h",
        )

        # Weekday (0=Mon .. 6=Sun) x Hour (0..23) IST heatmap over last 30 days
        weekday_hourly = [[0] * 24 for _ in range(7)]
        async with db.execute(
            f"SELECT CAST(strftime('%w', created_at, '{IST_SQL_MODIFIER}') AS INTEGER) AS wd, "
            f"CAST(strftime('%H', created_at, '{IST_SQL_MODIFIER}') AS INTEGER) AS hr, COUNT(*) "
            "FROM events WHERE name = 'app_open' AND datetime(created_at) >= datetime('now', '-30 day') "
            "GROUP BY wd, hr",
        ) as cur:
            for wd_sun0, hr, cnt in await cur.fetchall():
                if wd_sun0 is not None and hr is not None and 0 <= hr < 24:
                    # SQLite %w: 0=Sunday..6=Saturday -> convert to 0=Mon..6=Sun
                    wd_mon0 = (wd_sun0 - 1) % 7
                    weekday_hourly[wd_mon0][hr] = cnt

        platforms = await _fetch_map(db, "SELECT platform, COUNT(*) FROM devices GROUP BY platform")
        locales = await _fetch_map(db, "SELECT locale, COUNT(*) FROM devices GROUP BY locale")
        versions = await _fetch_map(
            db, "SELECT app_version, COUNT(*) AS c FROM devices GROUP BY app_version ORDER BY c DESC LIMIT 10"
        )
        cities = await _fetch_map(
            db, "SELECT city, COUNT(*) AS c FROM devices WHERE city != '' GROUP BY city ORDER BY c DESC LIMIT 15"
        )
        states = await _fetch_map(
            db, "SELECT state, COUNT(*) AS c FROM devices WHERE state != '' GROUP BY state ORDER BY c DESC LIMIT 10"
        )
        device_models = await _fetch_map(
            db, "SELECT device_model, COUNT(*) AS c FROM devices WHERE COALESCE(device_model, '') != '' GROUP BY device_model ORDER BY c DESC LIMIT 10"
        )
        os_versions = await _fetch_map(
            db, "SELECT os_version, COUNT(*) AS c FROM devices WHERE COALESCE(os_version, '') != '' GROUP BY os_version ORDER BY c DESC LIMIT 10"
        )

    def pct(a, b):
        return round(a * 100.0 / b, 1) if b else 0.0

    hourly_list = [hourly.get(h, 0) for h in range(24)]
    peak_hour = max(range(24), key=lambda h: hourly_list[h]) if any(hourly_list) else None
    top_city = next(iter(cities.items()), (None, 0))
    top_locale = next(iter(locales.items()), (None, 0))
    growth_pct = pct(new_7d - new_prev_7d, new_prev_7d) if new_prev_7d else None
    stickiness_pct = pct(dau, mau)

    insights = []
    if peak_hour is not None:
        ampm = "AM" if peak_hour < 12 else "PM"
        hr12 = peak_hour % 12 or 12
        insights.append({
            "type": "rhythm",
            "title": "Peak Devotional Hour",
            "metric": f"{hr12}:00 {ampm} IST",
            "detail": f"{fmt_num(hourly_list[peak_hour])} app opens in the last 14d during this hour",
        })
    if top_locale[0]:
        insights.append({
            "type": "audience",
            "title": "Top Language",
            "metric": {"mr": "Marathi", "hi": "Hindi", "en": "English"}.get(top_locale[0], top_locale[0]),
            "detail": f"{pct(top_locale[1], total)}% of total userbase ({top_locale[1]} devices)",
        })
    if top_city[0]:
        insights.append({
            "type": "geo",
            "title": "Leading City",
            "metric": top_city[0],
            "detail": f"{top_city[1]} devotees registered from {top_city[0]}",
        })
    if growth_pct is not None:
        insights.append({
            "type": "growth" if growth_pct >= 0 else "warn",
            "title": "Weekly Install Velocity",
            "metric": f"{'+' if growth_pct >= 0 else ''}{growth_pct}%",
            "detail": f"{new_7d} new installs in last 7d vs {new_prev_7d} prior week",
        })
    insights.append({
        "type": "revenue",
        "title": "Active MRR Run-Rate",
        "metric": f"₹{round(mrr_inr):,}",
        "detail": f"{active_paid_subs} paid · {active_trial_subs} trials · {stickiness_pct}% DAU/MAU",
    })

    return {
        "kpis": {
            "total_installs": total,
            "new_today": new_today,
            "new_7d": new_7d,
            "new_7d_growth_pct": growth_pct,
            "dau": dau,
            "wau": wau,
            "mau": mau,
            "stickiness_pct": stickiness_pct,
            "stickiness_7d_pct": pct(dau, wau),
            "dormant_30d": dormant,
            "at_risk_8_30d": at_risk,
            "eligible_30d_plus": eligible_30d_plus,
            "retained_30d_plus": retained_30d_plus,
            "retained_30d_plus_pct": pct(retained_30d_plus, eligible_30d_plus),
            "never_missed_since_install": never_missed,
            "never_missed_multi_day": never_missed_multi_day,
            "never_missed_pct": pct(never_missed, total),
            "uninstalled": uninstalled,
            "uninstalled_7d": uninstalled_7d,
            "uninstall_rate_pct": pct(uninstalled, total),
            "avg_days_before_uninstall": avg_days_before_uninstall,
            "reinstalled": reinstalled,
            "reinstalled_7d": reinstalled_7d,
            "vip_paid": vip_paid,
            "vip_granted": vip_granted,
            "vip_conversion_pct": pct(vip_paid, total),
            "active_paid_subs": active_paid_subs,
            "active_trial_subs": active_trial_subs,
            "active_revenue_inr": active_revenue_inr,
            "mrr_inr": mrr_inr,
            "blocked": blocked,
            "sessions_today": sessions_today,
            "avg_sessions_per_dau": round(sessions_today / dau, 2) if dau else 0,
        },
        "lifecycle": {
            "new_7d": new_active_7d,
            "returning_active": returning_active,
            "at_risk": at_risk,
            "dormant_30d": dormant,
            "uninstalled": uninstalled,
        },
        "series": {
            "days": series_days,
            "installs": [installs_by_day.get(d, 0) for d in series_days],
            "cumulative_installs": cumulative,
            "active": [active_by_day.get(d, 0) for d in series_days],
            "sessions": [sessions_by_day.get(d, 0) for d in series_days],
            "uninstalls": [uninstalls_by_day.get(d, 0) for d in series_days],
        },
        "hourly_activity": hourly_list,
        "weekday_hourly": weekday_hourly,
        "insights": insights,
        "breakdowns": {
            "platforms": platforms,
            "locales": locales,
            "versions": versions,
            "cities": cities,
            "states": states,
            "device_models": device_models,
            "os_versions": os_versions,
        },
    }


def fmt_num(n: int) -> str:
    return f"{int(n):,}"


# ── Admin: retention ─────────────────────────────────────────────────────────

async def get_retention(weeks: int = 8) -> Dict[str, Any]:
    """Classic D1/D7/D30 retention, full decay curve, active-days distribution, and weekly install cohorts."""
    weeks = max(2, min(weeks, 26))
    lookback_days = weeks * 7 + 35
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            f"SELECT device_id, date(first_seen, '{IST_SQL_MODIFIER}') FROM devices "
            "WHERE datetime(first_seen) >= datetime('now', ?)",
            (f"-{lookback_days} day",),
        ) as cur:
            installs = {r[0]: r[1] for r in await cur.fetchall()}
        cutoff = (datetime.now(timezone.utc) + IST_OFFSET - timedelta(days=lookback_days)).strftime("%Y-%m-%d")
        async with db.execute(
            "SELECT device_id, date_str FROM daily_active WHERE date_str >= ?", (cutoff,)
        ) as cur:
            active: Dict[str, set] = {}
            for dev, d in await cur.fetchall():
                active.setdefault(dev, set()).add(d)

        cutoff_30 = (datetime.now(timezone.utc) + IST_OFFSET - timedelta(days=30)).strftime("%Y-%m-%d")
        async with db.execute(
            "SELECT device_id, COUNT(*) AS active_days FROM daily_active WHERE date_str >= ? GROUP BY device_id",
            (cutoff_30,),
        ) as cur:
            active_30_counts = [r[1] for r in await cur.fetchall()]

    today = datetime.strptime(ist_today_str(), "%Y-%m-%d").date()

    def offset(day_str: str, n: int) -> str:
        return (datetime.strptime(day_str, "%Y-%m-%d").date() + timedelta(days=n)).isoformat()

    def day_n_retention(n: int) -> Dict[str, Any]:
        eligible = retained = 0
        for dev, first in installs.items():
            if not first:
                continue
            if datetime.strptime(first, "%Y-%m-%d").date() + timedelta(days=n) > today:
                continue
            eligible += 1
            days_active = active.get(dev, set())
            # Treat "retained on day N" as active on any day in [N, N+window) for sparse ping data.
            window = 1 if n <= 1 else (2 if n <= 7 else 5)
            if any(offset(first, n + k) in days_active for k in range(window)):
                retained += 1
        return {"eligible": eligible, "retained": retained, "pct": round(retained * 100.0 / eligible, 1) if eligible else 0.0}

    # Weekly cohorts (Monday-start weeks)
    current_week_start = today - timedelta(days=today.weekday())
    cohorts = []
    for w in range(weeks - 1, -1, -1):
        wk_start = current_week_start - timedelta(weeks=w)
        wk_end = wk_start + timedelta(days=7)
        members = [
            dev for dev, first in installs.items()
            if first and wk_start <= datetime.strptime(first, "%Y-%m-%d").date() < wk_end
        ]
        row = {"week": wk_start.isoformat(), "size": len(members), "weeks": []}
        for k in range(1, 5):
            k_start = wk_start + timedelta(weeks=k)
            if k_start > today:
                row["weeks"].append(None)
                continue
            k_days = {(k_start + timedelta(days=i)).isoformat() for i in range(7)}
            kept = sum(1 for dev in members if active.get(dev, set()) & k_days)
            row["weeks"].append(round(kept * 100.0 / len(members), 1) if members else None)
        cohorts.append(row)

    buckets = {"1 day": 0, "2-4 days": 0, "5-10 days": 0, "11-20 days": 0, "21-30 days": 0}
    for cnt in active_30_counts:
        if cnt <= 1:
            buckets["1 day"] += 1
        elif cnt <= 4:
            buckets["2-4 days"] += 1
        elif cnt <= 10:
            buckets["5-10 days"] += 1
        elif cnt <= 20:
            buckets["11-20 days"] += 1
        else:
            buckets["21-30 days"] += 1

    curve = [{"day": n, **day_n_retention(n)} for n in (1, 3, 7, 14, 30)]

    return {
        "d1": curve[0],
        "d7": curve[2],
        "d30": curve[4],
        "curve": curve,
        "active_days_buckets": buckets,
        "cohorts": cohorts,
    }


# ── Admin: users ─────────────────────────────────────────────────────────────

_USER_SORTS = {
    "last_seen": "last_seen DESC",
    "first_seen": "first_seen DESC",
    "pings": "ping_count DESC",
    "name": "user_name COLLATE NOCASE ASC",
    "uninstalled": f"{_REMEMBERED_UNINSTALL_SQL} DESC",
    "reinstalled": "reinstalled_at DESC",
}


def _device_row_to_dict(r) -> Dict[str, Any]:
    return {
        "deviceId": r["device_id"],
        "userName": r["user_name"] or "",
        "city": r["city"] or "",
        "state": r["state"] or "",
        "country": r["country"] or "",
        "platform": r["platform"],
        "appVersion": r["app_version"],
        "deviceModel": r["device_model"] or "",
        "osVersion": r["os_version"] or "",
        "locale": r["locale"],
        "isVip": bool(r["is_vip"]),
        "vipGranted": bool(r["vip_granted"]),
        "blocked": bool(r["blocked"]),
        "notes": r["notes"] or "",
        "firstSeen": r["first_seen"],
        "lastSeen": r["last_seen"],
        "uninstalledAt": r["uninstalled_at"] or "",
        "lastUninstalledAt": r["last_uninstalled_at"] or "",
        "reinstalledAt": r["reinstalled_at"] or "",
        "reinstallCount": r["reinstall_count"] or 0,
        "pingCount": r["ping_count"],
    }


def _build_user_filters(
    search: str = "",
    platform: str = "",
    locale: str = "",
    tier: str = "",
    status: str = "",
    uninstalled_on: str = "",
):
    where, params = [], []
    if search:
        where.append(
            "(user_name LIKE ? OR city LIKE ? OR state LIKE ? OR device_id LIKE ? OR notes LIKE ?"
            " OR device_model LIKE ? OR os_version LIKE ?)"
        )
        like = f"%{search}%"
        params += [like] * 7
    if platform:
        where.append("platform = ?")
        params.append(platform)
    if locale:
        where.append("locale = ?")
        params.append(locale)
    if tier == "vip":
        where.append("(is_vip = 1 OR vip_granted = 1)")
    elif tier == "paid":
        where.append("is_vip = 1")
    elif tier == "granted":
        where.append("vip_granted = 1")
    elif tier == "free":
        where.append("is_vip = 0 AND vip_granted = 0")
    if status:
        cut = _ist_activity_cutoffs()
        today = cut["today"]
        cutoff_7d = cut["active_7d"]
        cutoff_30d = cut["active_30d"]
        installed_30d = cut["installed_30d"]
        if status == "active7d":
            where.append(f"{_LAST_ACTIVE_DAY_SQL} >= ? AND {_NOT_UNINSTALLED_SQL}")
            params.append(cutoff_7d)
        elif status == "at_risk":
            where.append(f"{_LAST_ACTIVE_DAY_SQL} < ? AND {_LAST_ACTIVE_DAY_SQL} >= ? AND {_NOT_UNINSTALLED_SQL}")
            params += [cutoff_7d, cutoff_30d]
        elif status == "dormant":
            where.append(f"{_LAST_ACTIVE_DAY_SQL} < ? AND {_NOT_UNINSTALLED_SQL}")
            params.append(cutoff_30d)
        elif status == "retained_30d":
            where.append(_RETAINED_30D_SQL)
            params += [installed_30d, cutoff_30d]
        elif status == "never_missed":
            where.append(_NEVER_MISSED_SQL)
            params += [today, today, today]
        elif status == "new7d":
            where.append(f"{_INSTALL_DAY_SQL} >= ?")
            params.append(cutoff_7d)
        elif status == "blocked":
            where.append("blocked = 1")
        elif status == "uninstalled":
            where.append("COALESCE(uninstalled_at, '') != ''")
        elif status == "reinstalled":
            where.append(
                "COALESCE(uninstalled_at, '') = '' AND COALESCE(last_uninstalled_at, '') != ''"
            )
    if uninstalled_on:
        where.append(
            f"{_REMEMBERED_UNINSTALL_SQL} IS NOT NULL "
            f"AND date({_REMEMBERED_UNINSTALL_SQL}, '{IST_SQL_MODIFIER}') = ?"
        )
        params.append(uninstalled_on)
    clause = ("WHERE " + " AND ".join(where)) if where else ""
    return clause, params


async def list_users(
    search: str = "",
    platform: str = "",
    locale: str = "",
    tier: str = "",
    status: str = "",
    sort: str = "last_seen",
    page: int = 1,
    page_size: int = 25,
    uninstalled_on: str = "",
) -> Dict[str, Any]:
    page = max(1, page)
    page_size = max(1, min(page_size, 200))
    clause, params = _build_user_filters(search, platform, locale, tier, status, uninstalled_on)
    order = _USER_SORTS.get(sort, _USER_SORTS["last_seen"])
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        total = await _fetch_scalar(db, f"SELECT COUNT(*) FROM devices {clause}", tuple(params))
        async with db.execute(
            f"SELECT * FROM devices {clause} ORDER BY {order} LIMIT ? OFFSET ?",
            (*params, page_size, (page - 1) * page_size),
        ) as cur:
            rows = await cur.fetchall()
    return {
        "total": total,
        "page": page,
        "pageSize": page_size,
        "users": [_device_row_to_dict(r) for r in rows],
    }


async def export_users(**filters) -> List[Dict[str, Any]]:
    clause, params = _build_user_filters(**filters)
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute(f"SELECT * FROM devices {clause} ORDER BY last_seen DESC", tuple(params)) as cur:
            return [_device_row_to_dict(r) for r in await cur.fetchall()]


async def get_uninstalls_by_day(days: int = 30) -> Dict[str, Any]:
    """Uninstalls per IST day, dated by when the daily check detected them."""
    days = max(7, min(days, 180))
    series_days = _day_series(days)
    # Stored in UTC; an IST day starts at 18:30 UTC the day before.
    utc_start = (datetime.fromisoformat(series_days[0]) - timedelta(days=1)).strftime("%Y-%m-%d")
    async with aiosqlite.connect(DB_PATH) as db:
        counts = await _fetch_map(
            db,
            f"SELECT date({_REMEMBERED_UNINSTALL_SQL}, '{IST_SQL_MODIFIER}') AS d, COUNT(*) FROM devices "
            f"WHERE {_REMEMBERED_UNINSTALL_SQL} IS NOT NULL "
            f"AND {_REMEMBERED_UNINSTALL_SQL} >= ? GROUP BY d",
            (utc_start,),
        )
        total = await _fetch_scalar(
            db, f"SELECT COUNT(*) FROM devices WHERE {_REMEMBERED_UNINSTALL_SQL} IS NOT NULL"
        )
        still_uninstalled = await _fetch_scalar(
            db, "SELECT COUNT(*) FROM devices WHERE COALESCE(uninstalled_at, '') != ''"
        )
        reinstalled = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM devices WHERE COALESCE(uninstalled_at, '') = '' "
            "AND COALESCE(last_uninstalled_at, '') != ''",
        )
    return {
        "days": [{"date": d, "count": counts.get(d, 0)} for d in series_days],
        "total": total,
        "stillUninstalled": still_uninstalled,
        "reinstalled": reinstalled,
    }


async def get_user_detail(device_id: str) -> Optional[Dict[str, Any]]:
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute("SELECT * FROM devices WHERE device_id = ?", (device_id,)) as cur:
            row = await cur.fetchone()
        if not row:
            return None
        async with db.execute(
            "SELECT name, item, props_json, created_at FROM events WHERE device_id = ? AND name != 'app_open' "
            "ORDER BY created_at DESC LIMIT 50",
            (device_id,),
        ) as cur:
            events = [
                {"name": r["name"], "item": r["item"], "props": json.loads(r["props_json"] or "{}"), "at": r["created_at"]}
                for r in await cur.fetchall()
            ]
        async with db.execute(
            "SELECT date_str, sessions FROM daily_active WHERE device_id = ? ORDER BY date_str DESC",
            (device_id,),
        ) as cur:
            all_active_rows = await cur.fetchall()
        active_days = [{"date": r["date_str"], "sessions": r["sessions"]} for r in all_active_rows[:60]]
        activity_summary = _summarize_user_activity(
            [r["date_str"] for r in all_active_rows],
            row["first_seen"] or "",
            row["last_seen"] or "",
        )
        top_features = await _fetch_map(
            db,
            "SELECT name, COUNT(*) AS c FROM events WHERE device_id = ? AND name != 'app_open' "
            "GROUP BY name ORDER BY c DESC LIMIT 8",
            (device_id,),
        )
        ritual_counts: Dict[str, int] = {}
        async with db.execute(
            "SELECT props_json FROM events WHERE device_id = ? AND name = 'mandir_ritual'",
            (device_id,),
        ) as cur:
            for (raw_props,) in await cur.fetchall():
                try:
                    ritual = str(json.loads(raw_props or "{}").get("ritual") or "").strip()
                except Exception:
                    ritual = ""
                if ritual:
                    ritual_counts[ritual] = ritual_counts.get(ritual, 0) + 1
        rituals = dict(sorted(ritual_counts.items(), key=lambda kv: (-kv[1], kv[0])))
        async with db.execute(
            "SELECT id, product_id, order_id, platform, status, is_trial, auto_renewing, started_at, expires_at "
            "FROM subscriptions WHERE device_id = ? ORDER BY started_at DESC LIMIT 20",
            (device_id,),
        ) as cur:
            subscriptions = [
                {
                    "id": r["id"],
                    "productId": r["product_id"],
                    "orderId": r["order_id"] or "",
                    "platform": r["platform"],
                    "status": r["status"],
                    "isTrial": bool(r["is_trial"]),
                    "autoRenewing": bool(r["auto_renewing"]),
                    "startedAt": r["started_at"],
                    "expiresAt": r["expires_at"],
                    "priceInr": PLAN_PRICES_INR.get(r["product_id"], 0),
                }
                for r in await cur.fetchall()
            ]
    return {
        "user": _device_row_to_dict(row),
        "events": events,
        "activeDays": active_days,
        "activity": activity_summary,
        "topFeatures": top_features,
        "rituals": rituals,
        "subscriptions": subscriptions,
    }


async def update_user(device_id: str, fields: Dict[str, Any]) -> bool:
    allowed = {"notes": "notes", "vipGranted": "vip_granted", "blocked": "blocked", "userName": "user_name"}
    sets, params = [], []
    for key, col in allowed.items():
        if key in fields and fields[key] is not None:
            val = fields[key]
            if isinstance(val, bool):
                val = 1 if val else 0
            elif isinstance(val, str):
                val = val.strip()[:500]
            sets.append(f"{col} = ?")
            params.append(val)
    if not sets:
        return False
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute(f"UPDATE devices SET {', '.join(sets)} WHERE device_id = ?", (*params, device_id))
        await db.commit()
        return cur.rowcount > 0


async def delete_user(device_id: str) -> bool:
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute("DELETE FROM devices WHERE device_id = ?", (device_id,))
        await db.execute("DELETE FROM events WHERE device_id = ?", (device_id,))
        await db.execute("DELETE FROM daily_active WHERE device_id = ?", (device_id,))
        await db.execute("DELETE FROM push_tokens WHERE device_id = ?", (device_id,))
        await db.commit()
        return cur.rowcount > 0


# ── Admin: engagement ────────────────────────────────────────────────────────

async def get_engagement(days: int = 7, event: str = "") -> Dict[str, Any]:
    days = max(1, min(days, 180))
    span = (f"-{days} day",)
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            "SELECT name, COUNT(*) AS c, COUNT(DISTINCT device_id) AS u FROM events "
            "WHERE name != 'app_open' AND datetime(created_at) >= datetime('now', ?) "
            "GROUP BY name ORDER BY c DESC LIMIT 30",
            span,
        ) as cur:
            features = [{"name": r[0], "count": r[1], "users": r[2]} for r in await cur.fetchall()]

        item_filter = "AND name = ?" if event else "AND name != 'app_open'"
        item_params = (*span, event) if event else span
        async with db.execute(
            "SELECT name, item, COUNT(*) AS c, COUNT(DISTINCT device_id) AS u FROM events "
            f"WHERE item != '' AND datetime(created_at) >= datetime('now', ?) {item_filter} "
            "GROUP BY name, item ORDER BY c DESC LIMIT 25",
            item_params,
        ) as cur:
            items = [{"event": r[0], "item": r[1], "count": r[2], "users": r[3]} for r in await cur.fetchall()]

        series_days = _day_series(min(days, 60) if days > 1 else 7)
        async with db.execute(
            f"SELECT date(created_at, '{IST_SQL_MODIFIER}') AS d, name, COUNT(*) FROM events "
            "WHERE name != 'app_open' AND date(created_at, ?) >= ? GROUP BY d, name",
            (IST_SQL_MODIFIER, series_days[0]),
        ) as cur:
            per_day: Dict[str, Dict[str, int]] = {}
            for d, name, c in await cur.fetchall():
                per_day.setdefault(name, {})[d] = c

        vip_unlocks = await _fetch_scalar(
            db,
            "SELECT COUNT(DISTINCT device_id) FROM events WHERE name = 'vip_unlock' "
            "AND datetime(created_at) >= datetime('now', ?)",
            span,
        )
        paywall_views = await _fetch_scalar(
            db,
            "SELECT COUNT(DISTINCT device_id) FROM events WHERE name = 'paywall_view' "
            "AND datetime(created_at) >= datetime('now', ?)",
            span,
        )

        ritual_agg: Dict[str, Dict[str, Any]] = {}
        recent_rituals: List[Dict[str, Any]] = []
        async with db.execute(
            "SELECT e.device_id, e.item, e.props_json, e.created_at, COALESCE(d.user_name, '') AS user_name "
            "FROM events e LEFT JOIN devices d ON d.device_id = e.device_id "
            "WHERE e.name = 'mandir_ritual' AND datetime(e.created_at) >= datetime('now', ?) "
            "ORDER BY e.created_at DESC",
            span,
        ) as cur:
            for dev_id, item, raw_props, created_at, user_name in await cur.fetchall():
                try:
                    props = json.loads(raw_props or "{}")
                except Exception:
                    props = {}
                ritual = str(props.get("ritual") or "").strip()
                if not ritual:
                    continue
                deity = (item or str(props.get("item") or "")).strip()
                entry = ritual_agg.setdefault(ritual, {"count": 0, "users": set(), "deities": {}})
                entry["count"] += 1
                entry["users"].add(dev_id)
                if deity:
                    entry["deities"][deity] = entry["deities"].get(deity, 0) + 1
                if len(recent_rituals) < 25:
                    recent_rituals.append({
                        "ritual": ritual,
                        "deity": deity,
                        "deviceId": dev_id,
                        "userName": user_name or "",
                        "at": created_at,
                    })

        rituals = []
        for r_key, info in sorted(ritual_agg.items(), key=lambda kv: (-kv[1]["count"], kv[0])):
            top_deity = max(info["deities"].items(), key=lambda kv: kv[1])[0] if info["deities"] else ""
            rituals.append({
                "ritual": r_key,
                "count": info["count"],
                "users": len(info["users"]),
                "topDeity": top_deity,
            })

    top_names = [f["name"] for f in features[:6]]
    return {
        "days": days,
        "features": features,
        "items": items,
        "rituals": rituals,
        "recentRituals": recent_rituals,
        "trend": {
            "days": series_days,
            "series": {n: [per_day.get(n, {}).get(d, 0) for d in series_days] for n in top_names},
        },
        "funnel": {"paywall_views": paywall_views, "vip_unlocks": vip_unlocks},
    }


async def get_search_analytics(days: int = 30, limit: int = 50) -> Dict[str, Any]:
    """Aggregates Home-tab user searches (top queries, zero-result gaps, and recent searches)."""
    days = max(1, min(days, 180))
    limit = max(1, min(limit, 200))
    span = (f"-{days} day",)
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            "SELECT e.device_id, e.item, e.props_json, e.created_at, COALESCE(d.user_name, '') AS user_name "
            "FROM events e LEFT JOIN devices d ON d.device_id = e.device_id "
            "WHERE e.name = 'home_search' AND datetime(e.created_at) >= datetime('now', ?) "
            "ORDER BY e.created_at DESC, e.id DESC",
            span,
        ) as cur:
            rows = await cur.fetchall()

    total_searches = 0
    zero_searches = 0
    all_users: set[str] = set()
    agg: Dict[str, Dict[str, Any]] = {}
    recent: List[Dict[str, Any]] = []

    for dev_id, item, raw_props, created_at, user_name in rows:
        try:
            props = json.loads(raw_props or "{}")
            if not isinstance(props, dict):
                props = {}
        except Exception:
            props = {}
        query_raw = str(props.get("query") or item or "").strip()
        if not query_raw:
            continue
        norm = " ".join(query_raw.lower().split())
        try:
            results_count = max(0, int(props.get("results_count") or 0))
        except (TypeError, ValueError):
            results_count = 0
        try:
            granth_count = max(0, int(props.get("granth_count") or 0))
        except (TypeError, ValueError):
            granth_count = 0
        try:
            total_results = max(
                0,
                int(props["total_results"]) if "total_results" in props else (results_count + granth_count),
            )
        except (TypeError, ValueError):
            total_results = results_count + granth_count

        locale = str(props.get("locale") or "").strip()[:16]
        source = str(props.get("source") or "typed").strip()[:32]
        region = str(props.get("region") or "").strip()[:32]

        total_searches += 1
        all_users.add(dev_id)
        is_zero = total_results == 0
        if is_zero:
            zero_searches += 1

        entry = agg.setdefault(
            norm,
            {
                "variants": {},
                "count": 0,
                "zero_count": 0,
                "results_sum": 0,
                "users": set(),
                "zero_users": set(),
                "locales": set(),
                "last_at": created_at,
                "last_results": total_results,
            },
        )
        entry["variants"][query_raw] = entry["variants"].get(query_raw, 0) + 1
        entry["count"] += 1
        entry["results_sum"] += total_results
        entry["users"].add(dev_id)
        if locale:
            entry["locales"].add(locale)
        if is_zero:
            entry["zero_count"] += 1
            entry["zero_users"].add(dev_id)

        if len(recent) < limit:
            recent.append(
                {
                    "query": query_raw,
                    "resultsCount": results_count,
                    "granthCount": granth_count,
                    "totalResults": total_results,
                    "locale": locale,
                    "source": source,
                    "region": region,
                    "deviceId": dev_id,
                    "userName": user_name or "",
                    "at": created_at,
                }
            )

    top: List[Dict[str, Any]] = []
    missing: List[Dict[str, Any]] = []
    for info in agg.values():
        display_query = max(info["variants"].items(), key=lambda kv: kv[1])[0]
        cnt = info["count"]
        avg_results = round(info["results_sum"] / cnt, 1) if cnt else 0.0
        row_obj = {
            "query": display_query,
            "count": cnt,
            "users": len(info["users"]),
            "zeroCount": info["zero_count"],
            "avgResults": avg_results,
            "lastResults": info["last_results"],
            "locales": sorted(info["locales"]),
            "lastAt": info["last_at"],
        }
        top.append(row_obj)
        if info["zero_count"] > 0:
            missing.append(
                {
                    "query": display_query,
                    "count": info["zero_count"],
                    "users": len(info["zero_users"]),
                    "locales": sorted(info["locales"]),
                    "lastAt": info["last_at"],
                }
            )

    top.sort(key=lambda r: (-r["count"], -r["users"], r["query"].lower()))
    missing.sort(key=lambda r: (-r["count"], -r["users"], r["query"].lower()))

    return {
        "days": days,
        "kpis": {
            "total_searches": total_searches,
            "unique_users": len(all_users),
            "zero_result_searches": zero_searches,
            "zero_result_rate_pct": round((zero_searches / total_searches * 100), 1)
            if total_searches
            else 0.0,
            "unique_queries": len(agg),
        },
        "missing": missing[:limit],
        "top": top[:limit],
        "recent": recent,
    }


async def create_in_app_notification(
    device_id: str,
    title: str,
    body: str,
    campaign_id: Optional[int] = None,
    request_event_id: Optional[int] = None,
    route: str = "",
    aarti_id: str = "",
    deity_key: str = "",
) -> int:
    """Creates a per-device in-app inbox message (visible without push permission)."""
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute(
            "INSERT INTO in_app_notifications "
            "(device_id, title, body, campaign_id, request_event_id, created_at, "
            "route, aarti_id, deity_key) "
            "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
            (
                device_id[:64],
                title.strip()[:200],
                body.strip()[:1000],
                campaign_id,
                request_event_id,
                utc_now_iso(),
                (route or "").strip()[:32],
                (aarti_id or "").strip()[:128],
                (deity_key or "").strip()[:128],
            ),
        )
        await db.commit()
        return cur.lastrowid


async def list_in_app_notifications(device_id: str, limit: int = 20) -> List[Dict[str, Any]]:
    """Active (not dismissed) in-app messages for a device, newest first."""
    limit = max(1, min(limit, 50))
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute(
            "SELECT id, title, body, campaign_id, created_at, opened_at, "
            "route, aarti_id, deity_key "
            "FROM in_app_notifications "
            "WHERE device_id = ? AND dismissed_at IS NULL "
            "ORDER BY id DESC LIMIT ?",
            (device_id[:64], limit),
        ) as cur:
            rows = await cur.fetchall()
    return [
        {
            "id": r["id"],
            "title": r["title"],
            "body": r["body"],
            "campaignId": r["campaign_id"],
            "route": r["route"] or "",
            "aartiId": r["aarti_id"] or "",
            "deityKey": r["deity_key"] or "",
            "createdAt": r["created_at"],
            "opened": bool(r["opened_at"]),
            "openedAt": r["opened_at"] or "",
        }
        for r in rows
    ]


async def mark_in_app_notification_opened(notification_id: int, device_id: str) -> bool:
    """Marks an in-app notification as opened by the devotee (for admin open tracking)."""
    now = utc_now_iso()
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute(
            "SELECT campaign_id FROM in_app_notifications "
            "WHERE id = ? AND device_id = ?",
            (notification_id, device_id[:64]),
        ) as cur:
            row = await cur.fetchone()
        if not row:
            return False
        await db.execute(
            "UPDATE in_app_notifications SET opened_at = COALESCE(opened_at, ?) WHERE id = ?",
            (now, notification_id),
        )
        # Mirror as push_open so existing campaign open-rate logic stays consistent.
        campaign_id = row["campaign_id"]
        if campaign_id:
            await db.execute(
                "INSERT INTO events (device_id, name, item, props_json, created_at) "
                "VALUES (?, 'push_open', ?, ?, ?)",
                (
                    device_id[:64],
                    str(campaign_id),
                    json.dumps({"source": "in_app", "notification_id": notification_id}),
                    now,
                ),
            )
        await db.commit()
        return True


async def dismiss_in_app_notification(notification_id: int, device_id: str) -> bool:
    """Dismisses an in-app card; also marks opened if not already."""
    now = utc_now_iso()
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute(
            "UPDATE in_app_notifications "
            "SET dismissed_at = ?, opened_at = COALESCE(opened_at, ?) "
            "WHERE id = ? AND device_id = ?",
            (now, now, notification_id, device_id[:64]),
        )
        await db.commit()
        return cur.rowcount > 0


async def mark_event_notified(
    event_id: int,
    campaign_id: int,
    *,
    event_name: str,
    title: str = "",
    body: str = "",
    create_inbox: bool = True,
    route: str = "",
    aarti_id: str = "",
    deity_key: str = "",
    stage: str = "live",
    eta: str = "",
) -> bool:
    """Stamps an event with the notify campaign and creates an in-app inbox item."""
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute(
            "SELECT device_id, props_json FROM events WHERE id = ? AND name = ?",
            (event_id, event_name),
        ) as cur:
            row = await cur.fetchone()
        if not row:
            return False
        try:
            props = json.loads(row["props_json"] or "{}")
        except Exception:
            props = {}
        if not isinstance(props, dict):
            props = {}
        now_iso = utc_now_iso()
        if stage == "ack":
            props["ack_campaign_id"] = int(campaign_id)
            props["acked_at"] = now_iso
            if eta.strip():
                props["ack_eta"] = eta.strip()[:120]
        else:
            props["notify_campaign_id"] = int(campaign_id)
            props["notified_at"] = now_iso
        if route:
            props["notify_route"] = route[:32]
        if aarti_id:
            props["notify_aarti_id"] = aarti_id[:128]
        if deity_key:
            props["notify_deity_key"] = deity_key[:128]
        await db.execute(
            "UPDATE events SET props_json = ? WHERE id = ?",
            (json.dumps(props, ensure_ascii=False)[:2000], event_id),
        )
        device_id = row["device_id"]
        await db.commit()

    if create_inbox and device_id and (title.strip() or body.strip()):
        await create_in_app_notification(
            device_id=device_id,
            title=title.strip() or "🙏 BhaktiDhara",
            body=body.strip(),
            campaign_id=campaign_id,
            request_event_id=event_id,
            route=route,
            aarti_id=aarti_id,
            deity_key=deity_key,
        )
    return True


async def mark_deity_request_notified(
    event_id: int,
    campaign_id: int,
    *,
    title: str = "",
    body: str = "",
    create_inbox: bool = True,
    route: str = "",
    aarti_id: str = "",
    deity_key: str = "",
    stage: str = "live",
    eta: str = "",
) -> bool:
    """Stamps a deity_requested event with the notify campaign and creates an in-app inbox item."""
    return await mark_event_notified(
        event_id,
        campaign_id,
        event_name="deity_requested",
        title=title,
        body=body,
        create_inbox=create_inbox,
        route=route,
        aarti_id=aarti_id,
        deity_key=deity_key,
        stage=stage,
        eta=eta,
    )


async def mark_app_feedback_notified(
    event_id: int,
    campaign_id: int,
    *,
    title: str = "",
    body: str = "",
    create_inbox: bool = True,
) -> bool:
    """Stamps an app_feedback event with the notify campaign and creates an in-app inbox item."""
    return await mark_event_notified(
        event_id,
        campaign_id,
        event_name="app_feedback",
        title=title,
        body=body,
        create_inbox=create_inbox,
    )


async def list_app_feedback(days: int = 30, limit: int = 100) -> Dict[str, Any]:
    """Individual app_feedback events with device, language, notify + open status."""
    days = max(1, min(days, 180))
    limit = max(1, min(limit, 500))
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute(
            "SELECT e.id, e.device_id, e.item, e.props_json, e.created_at, "
            "COALESCE(d.locale, '') AS locale "
            "FROM events e LEFT JOIN devices d ON d.device_id = e.device_id "
            "WHERE e.name = 'app_feedback' "
            "AND datetime(e.created_at) >= datetime('now', ?) "
            "ORDER BY e.created_at DESC LIMIT ?",
            (f"-{days} day", limit),
        ) as cur:
            rows = await cur.fetchall()
        total = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM events WHERE name = 'app_feedback' "
            "AND datetime(created_at) >= datetime('now', ?)",
            (f"-{days} day",),
        )

        device_ids = sorted({r["device_id"] for r in rows if r["device_id"]})
        open_by_campaign: Dict[str, str] = {}
        open_by_request: Dict[int, str] = {}
        inbox_by_request: Dict[int, Any] = {}
        if device_ids:
            placeholders = ",".join("?" for _ in device_ids)
            async with db.execute(
                f"SELECT item, device_id, MIN(created_at) AS opened_at FROM events "
                f"WHERE name = 'push_open' AND device_id IN ({placeholders}) "
                f"GROUP BY item, device_id",
                tuple(device_ids),
            ) as cur:
                for o in await cur.fetchall():
                    open_by_campaign[f"{o['device_id']}:{o['item']}"] = o["opened_at"]
            async with db.execute(
                f"SELECT request_event_id, campaign_id, device_id, MIN(opened_at) AS opened_at "
                f"FROM in_app_notifications "
                f"WHERE device_id IN ({placeholders}) AND opened_at IS NOT NULL "
                f"GROUP BY request_event_id, campaign_id, device_id",
                tuple(device_ids),
            ) as cur:
                for o in await cur.fetchall():
                    if o["request_event_id"] is not None:
                        open_by_request[int(o["request_event_id"])] = o["opened_at"]
                    if o["campaign_id"] is not None:
                        open_by_campaign.setdefault(
                            f"{o['device_id']}:{o['campaign_id']}", o["opened_at"]
                        )
            async with db.execute(
                f"SELECT request_event_id, campaign_id, device_id, MIN(created_at) AS created_at "
                f"FROM in_app_notifications "
                f"WHERE device_id IN ({placeholders}) "
                f"GROUP BY request_event_id, campaign_id, device_id",
                tuple(device_ids),
            ) as cur:
                inbox_by_request = {
                    int(o["request_event_id"]): o
                    for o in await cur.fetchall()
                    if o["request_event_id"] is not None
                }

    items = []
    for r in rows:
        props: Dict[str, Any] = {}
        try:
            props = json.loads(r["props_json"] or "{}")
        except Exception:
            props = {}
        if not isinstance(props, dict):
            props = {}

        campaign_id = props.get("notify_campaign_id")
        notified_at = str(props.get("notified_at") or "")
        if campaign_id is not None:
            try:
                campaign_id = int(campaign_id)
            except (TypeError, ValueError):
                campaign_id = None

        inbox = inbox_by_request.get(r["id"])
        if campaign_id is None and inbox and inbox.get("campaign_id") is not None:
            campaign_id = inbox["campaign_id"]
            notified_at = notified_at or (inbox.get("created_at") or "")
        if not notified_at and inbox:
            notified_at = inbox.get("created_at") or ""

        opened_at = open_by_request.get(r["id"], "") or ""
        if not opened_at and campaign_id is not None:
            opened_at = open_by_campaign.get(f"{r['device_id']}:{campaign_id}", "") or ""

        notified = campaign_id is not None or inbox is not None
        items.append({
            "id": r["id"],
            "deviceId": r["device_id"],
            "at": r["created_at"],
            "createdAt": r["created_at"],
            "locale": r["locale"] or props.get("lang", ""),
            "lang": str(props.get("lang") or props.get("locale") or r["locale"] or "").strip(),
            "appVersion": str(props.get("app_version") or ""),
            "message": str(props.get("message") or r["item"] or ""),
            "notified": notified,
            "notifyCampaignId": campaign_id,
            "notifiedAt": notified_at,
            "notificationOpened": bool(opened_at),
            "openedAt": opened_at,
        })
    return {"days": days, "total": total, "items": items}


async def list_deity_requests(days: int = 30, limit: int = 100) -> Dict[str, Any]:
    """Individual deity_requested events with device, language, notify + open status."""
    days = max(1, min(days, 180))
    limit = max(1, min(limit, 500))
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute(
            "SELECT e.id, e.device_id, e.item, e.props_json, e.created_at, "
            "COALESCE(d.locale, '') AS locale "
            "FROM events e LEFT JOIN devices d ON d.device_id = e.device_id "
            "WHERE e.name = 'deity_requested' "
            "AND datetime(e.created_at) >= datetime('now', ?) "
            "ORDER BY e.created_at DESC LIMIT ?",
            (f"-{days} day", limit),
        ) as cur:
            rows = await cur.fetchall()
        total = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM events WHERE name = 'deity_requested' "
            "AND datetime(created_at) >= datetime('now', ?)",
            (f"-{days} day",),
        )

        # Latest per-device notify campaign after each request (fallback when not stamped).
        device_ids = sorted({r["device_id"] for r in rows if r["device_id"]})
        campaigns_by_device: Dict[str, List[Dict[str, Any]]] = {d: [] for d in device_ids}
        if device_ids:
            placeholders = ",".join("?" for _ in device_ids)
            async with db.execute(
                f"SELECT id, target_device_id, created_at, last_sent_at FROM push_campaigns "
                f"WHERE audience = 'user' AND target_device_id IN ({placeholders}) "
                f"ORDER BY id DESC",
                tuple(device_ids),
            ) as cur:
                for c in await cur.fetchall():
                    campaigns_by_device.setdefault(c["target_device_id"], []).append(dict(c))

        # Opens keyed by campaign id for these devices (push tap or in-app open).
        open_by_campaign: Dict[str, str] = {}
        open_by_request: Dict[int, str] = {}
        if device_ids:
            placeholders = ",".join("?" for _ in device_ids)
            async with db.execute(
                f"SELECT item, device_id, MIN(created_at) AS opened_at FROM events "
                f"WHERE name = 'push_open' AND device_id IN ({placeholders}) "
                f"GROUP BY item, device_id",
                tuple(device_ids),
            ) as cur:
                for o in await cur.fetchall():
                    open_by_campaign[f"{o['device_id']}:{o['item']}"] = o["opened_at"]
            async with db.execute(
                f"SELECT request_event_id, campaign_id, device_id, MIN(opened_at) AS opened_at "
                f"FROM in_app_notifications "
                f"WHERE device_id IN ({placeholders}) AND opened_at IS NOT NULL "
                f"GROUP BY request_event_id, campaign_id, device_id",
                tuple(device_ids),
            ) as cur:
                for o in await cur.fetchall():
                    if o["request_event_id"] is not None:
                        open_by_request[int(o["request_event_id"])] = o["opened_at"]
                    if o["campaign_id"] is not None:
                        key = f"{o['device_id']}:{o['campaign_id']}"
                        open_by_campaign.setdefault(key, o["opened_at"])

            # Also treat presence of an in-app row as "notified" even if push failed.
            async with db.execute(
                f"SELECT request_event_id, campaign_id, device_id, MIN(created_at) AS created_at "
                f"FROM in_app_notifications "
                f"WHERE device_id IN ({placeholders}) "
                f"GROUP BY request_event_id, campaign_id, device_id",
                tuple(device_ids),
            ) as cur:
                inbox_by_request = {
                    int(o["request_event_id"]): o
                    for o in await cur.fetchall()
                    if o["request_event_id"] is not None
                }
        else:
            inbox_by_request = {}

    requests = []
    for r in rows:
        props = {}
        try:
            props = json.loads(r["props_json"] or "{}")
        except Exception:
            props = {}
        lang = str(props.get("lang") or props.get("locale") or r["locale"] or "").strip()
        campaign_id = props.get("notify_campaign_id")
        notified_at = str(props.get("notified_at") or "")
        if campaign_id is not None:
            try:
                campaign_id = int(campaign_id)
            except (TypeError, ValueError):
                campaign_id = None

        ack_campaign_id = props.get("ack_campaign_id")
        acked_at = str(props.get("acked_at") or "")
        ack_eta = str(props.get("ack_eta") or "")
        if ack_campaign_id is not None:
            try:
                ack_campaign_id = int(ack_campaign_id)
            except (TypeError, ValueError):
                ack_campaign_id = None

        inbox = inbox_by_request.get(r["id"])
        if campaign_id is None and ack_campaign_id is None and inbox and inbox.get("campaign_id") is not None:
            campaign_id = inbox["campaign_id"]
            notified_at = notified_at or (inbox.get("created_at") or "")

        if campaign_id is None and ack_campaign_id is None:
            req_at = r["created_at"] or ""
            for c in campaigns_by_device.get(r["device_id"], []):
                sent_at = c.get("last_sent_at") or c.get("created_at") or ""
                if sent_at >= req_at:
                    campaign_id = c["id"]
                    notified_at = notified_at or sent_at
                    break

        if not notified_at and not acked_at and inbox:
            notified_at = inbox.get("created_at") or ""

        opened_at = ""
        if campaign_id is not None:
            opened_at = open_by_campaign.get(f"{r['device_id']}:{campaign_id}", "") or ""
        if not opened_at and campaign_id is not None:
            opened_at = open_by_request.get(r["id"], "") or ""

        ack_opened_at = ""
        if ack_campaign_id is not None:
            ack_opened_at = open_by_campaign.get(f"{r['device_id']}:{ack_campaign_id}", "") or ""
        if not ack_opened_at and acked_at:
            ack_opened_at = open_by_request.get(r["id"], "") or ""

        notified = campaign_id is not None or (inbox is not None and not acked_at)
        acked = ack_campaign_id is not None or bool(acked_at)
        requests.append({
            "id": r["id"],
            "deviceId": r["device_id"],
            "deityName": r["item"] or props.get("deity_name") or "",
            "lang": lang,
            "source": str(props.get("source") or ""),
            "youtubeUrl": str(props.get("youtube_url") or props.get("youtubeUrl") or ""),
            "imageUrl": str(props.get("image_url") or props.get("imageUrl") or ""),
            "at": r["created_at"],
            "notified": notified,
            "notifyCampaignId": campaign_id,
            "notifiedAt": notified_at,
            "notificationOpened": bool(opened_at),
            "openedAt": opened_at,
            "acked": acked,
            "ackCampaignId": ack_campaign_id,
            "ackedAt": acked_at,
            "ackEta": ack_eta,
            "ackOpened": bool(ack_opened_at),
            "ackOpenedAt": ack_opened_at,
            "props": props,
        })
    return {"days": days, "total": total, "requests": requests}


# ── Announcements ────────────────────────────────────────────────────────────

def _announcement_row(r) -> Dict[str, Any]:
    return {
        "id": r["id"],
        "title": r["title"],
        "body": r["body"],
        "locale": r["locale"],
        "link": r["link"],
        "active": bool(r["active"]),
        "createdAt": r["created_at"],
        "expiresAt": r["expires_at"],
    }


async def list_announcements(only_live: bool = False, locale: str = "") -> List[Dict[str, Any]]:
    where, params = [], []
    if only_live:
        where.append("active = 1 AND (expires_at IS NULL OR expires_at = '' OR datetime(expires_at) > datetime('now'))")
        if locale:
            where.append("(locale = 'all' OR locale = ?)")
            params.append(locale)
    clause = ("WHERE " + " AND ".join(where)) if where else ""
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute(f"SELECT * FROM announcements {clause} ORDER BY created_at DESC LIMIT 100", tuple(params)) as cur:
            return [_announcement_row(r) for r in await cur.fetchall()]


async def create_announcement(title: str, body: str, locale: str, link: str, expires_at: Optional[str]) -> int:
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute(
            "INSERT INTO announcements (title, body, locale, link, active, created_at, expires_at) VALUES (?, ?, ?, ?, 1, ?, ?)",
            (title.strip()[:200], body.strip()[:2000], locale or "all", (link or "").strip()[:500], utc_now_iso(), expires_at or None),
        )
        await db.commit()
        return cur.lastrowid


async def update_announcement(ann_id: int, active: Optional[bool]) -> bool:
    if active is None:
        return False
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute("UPDATE announcements SET active = ? WHERE id = ?", (1 if active else 0, ann_id))
        await db.commit()
        return cur.rowcount > 0


async def delete_announcement(ann_id: int) -> bool:
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute("DELETE FROM announcements WHERE id = ?", (ann_id,))
        await db.commit()
        return cur.rowcount > 0


# ── Remote app config ────────────────────────────────────────────────────────

async def get_app_config() -> Dict[str, Any]:
    config = json.loads(json.dumps(DEFAULT_APP_CONFIG))
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute("SELECT key, value_json FROM app_config") as cur:
            for key, value_json in await cur.fetchall():
                try:
                    value = json.loads(value_json)
                except Exception:
                    continue
                if key == "feature_flags" and isinstance(value, dict):
                    config["feature_flags"].update(value)
                else:
                    config[key] = value
    return config


async def save_app_config(updates: Dict[str, Any]) -> Dict[str, Any]:
    async with aiosqlite.connect(DB_PATH) as db:
        for key, value in updates.items():
            if key not in DEFAULT_APP_CONFIG:
                continue
            await db.execute(
                "INSERT INTO app_config (key, value_json) VALUES (?, ?) "
                "ON CONFLICT(key) DO UPDATE SET value_json = excluded.value_json",
                (key, json.dumps(value, ensure_ascii=False)),
            )
        await db.commit()
    return await get_app_config()


# ── Jobs, audit & system ─────────────────────────────────────────────────────

async def start_job_run(job: str) -> int:
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute("INSERT INTO job_runs (job, started_at) VALUES (?, ?)", (job, utc_now_iso()))
        await db.commit()
        return cur.lastrowid


async def update_job_run_detail(run_id: int, detail: str):
    """Live progress for a running job, shown in the admin panel."""
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute("UPDATE job_runs SET detail = ? WHERE id = ?", (detail[:1000], run_id))
        await db.commit()


async def finish_job_run(run_id: int, status: str, detail: str = ""):
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute(
            "UPDATE job_runs SET finished_at = ?, status = ?, detail = ? WHERE id = ?",
            (utc_now_iso(), status, detail[:1000], run_id),
        )
        await db.commit()


async def log_admin_action(action: str, detail: str = ""):
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute(
            "INSERT INTO admin_audit (action, detail, created_at) VALUES (?, ?, ?)",
            (action, detail[:500], utc_now_iso()),
        )
        await db.commit()


async def get_system_status() -> Dict[str, Any]:
    today = ist_today_str()
    series_days = _day_series(14)
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        horoscope_total = await _fetch_scalar(db, "SELECT COUNT(*) FROM horoscope_cache")
        panchang_total = await _fetch_scalar(db, "SELECT COUNT(*) FROM panchang_cache")
        horoscope_today = await _fetch_scalar(db, "SELECT COUNT(*) FROM horoscope_cache WHERE date_str = ?", (today,))
        panchang_today = await _fetch_scalar(db, "SELECT COUNT(*) FROM panchang_cache WHERE date_str = ?", (today,))
        events_total = await _fetch_scalar(db, "SELECT COUNT(*) FROM events")

        async with db.execute(
            "SELECT date_str, metric, count FROM api_stats WHERE date_str >= ?", (series_days[0],)
        ) as cur:
            stats: Dict[str, Dict[str, int]] = {}
            for r in await cur.fetchall():
                stats.setdefault(r["metric"], {})[r["date_str"]] = r["count"]

        async with db.execute("SELECT * FROM job_runs ORDER BY id DESC LIMIT 10") as cur:
            jobs = [
                {"id": r["id"], "job": r["job"], "startedAt": r["started_at"], "finishedAt": r["finished_at"],
                 "status": r["status"], "detail": r["detail"]}
                for r in await cur.fetchall()
            ]
        async with db.execute("SELECT * FROM admin_audit ORDER BY id DESC LIMIT 25") as cur:
            audit = [{"action": r["action"], "detail": r["detail"], "at": r["created_at"]} for r in await cur.fetchall()]

    metrics = sorted(stats.keys())
    today_stats = {m: stats[m].get(today, 0) for m in metrics}
    hits = today_stats.get("horoscope_cache_hit", 0) + today_stats.get("panchang_cache_hit", 0)
    misses = today_stats.get("horoscope_gemini", 0) + today_stats.get("panchang_gemini", 0)
    try:
        db_size = os.path.getsize(DB_PATH)
    except OSError:
        db_size = 0

    return {
        "db": {"path": DB_PATH, "size_bytes": db_size, "events_total": events_total},
        "cache": {
            "horoscope_total": horoscope_total,
            "panchang_total": panchang_total,
            "horoscope_today": horoscope_today,
            "panchang_today": panchang_today,
            "hit_rate_today_pct": round(hits * 100.0 / (hits + misses), 1) if (hits + misses) else None,
        },
        "api": {
            "days": series_days,
            "today": today_stats,
            "series": {m: [stats[m].get(d, 0) for d in series_days] for m in metrics},
        },
        "jobs": jobs,
        "audit": audit,
    }


# ── Push notifications ───────────────────────────────────────────────────────

async def save_push_token(device_id: str, token: str, enabled: bool, platform: str):
    async with aiosqlite.connect(DB_PATH) as db:
        # A token belongs to exactly one install.
        await db.execute("DELETE FROM push_tokens WHERE token = ? AND device_id != ?", (token, device_id))
        await db.execute(
            """
            INSERT INTO push_tokens (device_id, token, enabled, platform, updated_at) VALUES (?, ?, ?, ?, ?)
            ON CONFLICT(device_id) DO UPDATE SET
                token = excluded.token, enabled = excluded.enabled,
                platform = excluded.platform, updated_at = excluded.updated_at
            """,
            (device_id, token, 1 if enabled else 0, platform, utc_now_iso()),
        )
        await db.commit()


async def delete_push_tokens(tokens: List[str]):
    """Drops tokens FCM reported as UNREGISTERED and marks their devices as
    uninstalled, which is the only uninstall signal a server can get.

    `last_uninstalled_at` keeps that time after the devotee installs again.
    """
    if not tokens:
        return
    now = utc_now_iso()
    async with aiosqlite.connect(DB_PATH) as db:
        await db.executemany(
            "UPDATE devices SET uninstalled_at = ?, last_uninstalled_at = ? "
            "WHERE COALESCE(uninstalled_at, '') = '' "
            "AND device_id IN (SELECT device_id FROM push_tokens WHERE token = ?)",
            [(now, now, t) for t in tokens],
        )
        await db.executemany("DELETE FROM push_tokens WHERE token = ?", [(t,) for t in tokens])
        await db.commit()


async def get_all_push_tokens() -> List[str]:
    """Every stored token, including ones whose owner muted notifications."""
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute("SELECT token FROM push_tokens") as cur:
            return [r[0] for r in await cur.fetchall()]


def _push_audience_filter(
    audience: str, locale: str, platform: str, device_id: str = "", dormant_days: int = 7
):
    where, params = ["p.enabled = 1"], []
    if audience == "vip":
        where.append("(d.is_vip = 1 OR d.vip_granted = 1)")
    elif audience == "free":
        where.append("COALESCE(d.is_vip, 0) = 0 AND COALESCE(d.vip_granted, 0) = 0")
    elif audience == "dormant":
        where.append("datetime(d.last_seen) < datetime('now', ?)")
        params.append(f"-{max(1, int(dormant_days))} day")
    elif audience == "user":
        where.append("p.device_id = ?")
        params.append(device_id)
    # A named devotee is the whole audience; language and platform must not
    # drop them if the compose form still has those filters filled in.
    if audience != "user" and locale:
        where.append("d.locale = ?")
        params.append(locale)
    if audience != "user" and platform:
        where.append("p.platform = ?")
        params.append(platform)
    return "WHERE " + " AND ".join(where), params


async def get_push_tokens_for(
    audience: str, locale: str = "", platform: str = "", device_id: str = "", dormant_days: int = 7
) -> List[str]:
    clause, params = _push_audience_filter(audience, locale, platform, device_id, dormant_days)
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            f"SELECT p.token FROM push_tokens p LEFT JOIN devices d ON d.device_id = p.device_id {clause}",
            tuple(params),
        ) as cur:
            return [r[0] for r in await cur.fetchall()]


async def estimate_push_reach(
    audience: str, locale: str = "", platform: str = "", device_id: str = "", dormant_days: int = 7
) -> int:
    clause, params = _push_audience_filter(audience, locale, platform, device_id, dormant_days)
    async with aiosqlite.connect(DB_PATH) as db:
        return await _fetch_scalar(
            db,
            f"SELECT COUNT(*) FROM push_tokens p LEFT JOIN devices d ON d.device_id = p.device_id {clause}",
            tuple(params),
        )


_CAMPAIGN_FIELDS = (
    "title", "body", "image_url", "route", "aarti_id", "deity_key", "sound", "audience", "locale",
    "platform", "target_device_id", "dormant_days", "status", "scheduled_at", "repeat",
)


async def create_push_campaign(fields: Dict[str, Any]) -> int:
    cols = [c for c in _CAMPAIGN_FIELDS if c in fields]
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute(
            f"INSERT INTO push_campaigns ({', '.join(cols)}, created_at) VALUES ({', '.join('?' for _ in cols)}, ?)",
            (*[fields[c] for c in cols], utc_now_iso()),
        )
        await db.commit()
        return cur.lastrowid


def _campaign_row(r) -> Dict[str, Any]:
    d = dict(r)
    reach = d.get("total_reach") or 0
    d["opens"] = d.get("opens") or 0
    d["open_rate_pct"] = round(min(100.0, d["opens"] * 100.0 / reach), 1) if reach else None
    return d


async def list_push_campaigns(limit: int = 100) -> List[Dict[str, Any]]:
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute(
            """
            SELECT c.*, COALESCE(d.user_name, '') AS target_user_name, (
                SELECT COUNT(DISTINCT e.device_id) FROM events e
                WHERE e.name = 'push_open' AND e.item = CAST(c.id AS TEXT)
            ) AS opens
            FROM push_campaigns c
            LEFT JOIN devices d ON d.device_id = c.target_device_id
            ORDER BY c.id DESC LIMIT ?
            """,
            (limit,),
        ) as cur:
            return [_campaign_row(r) for r in await cur.fetchall()]


async def get_push_campaign(campaign_id: int) -> Optional[Dict[str, Any]]:
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute("SELECT * FROM push_campaigns WHERE id = ?", (campaign_id,)) as cur:
            row = await cur.fetchone()
            return dict(row) if row else None


async def get_due_push_campaign_ids() -> List[int]:
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            "SELECT id FROM push_campaigns WHERE status = 'scheduled' "
            "AND scheduled_at IS NOT NULL AND datetime(scheduled_at) <= datetime('now') ORDER BY scheduled_at"
        ) as cur:
            return [r[0] for r in await cur.fetchall()]


async def claim_push_campaign(campaign_id: int, allow_statuses: tuple = ("scheduled",)) -> bool:
    """Atomically marks a campaign as sending so the scheduler never double-sends."""
    placeholders = ", ".join("?" for _ in allow_statuses)
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute(
            f"UPDATE push_campaigns SET status = 'sending' WHERE id = ? AND status IN ({placeholders})",
            (campaign_id, *allow_statuses),
        )
        await db.commit()
        return cur.rowcount > 0


async def record_push_result(
    campaign_id: int, success: int, failure: int, error: str, next_scheduled_at: Optional[str], reach: int = 0
):
    if next_scheduled_at:
        status = "scheduled"
    else:
        status = "sent" if success > 0 else "failed"
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute(
            """
            UPDATE push_campaigns SET
                status = ?, last_sent_at = ?, send_count = send_count + 1,
                success_count = success_count + ?, failure_count = failure_count + ?,
                total_reach = total_reach + ?,
                last_error = ?, scheduled_at = COALESCE(?, scheduled_at)
            WHERE id = ?
            """,
            (status, utc_now_iso(), success, failure, reach, (error or "")[:500], next_scheduled_at, campaign_id),
        )
        await db.commit()


async def set_push_campaign_status(campaign_id: int, status: str, scheduled_at: Optional[str] = None) -> bool:
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute(
            "UPDATE push_campaigns SET status = ?, scheduled_at = COALESCE(?, scheduled_at) WHERE id = ?",
            (status, scheduled_at, campaign_id),
        )
        await db.commit()
        return cur.rowcount > 0


async def delete_push_campaign(campaign_id: int) -> bool:
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute("DELETE FROM push_campaigns WHERE id = ?", (campaign_id,))
        await db.commit()
        return cur.rowcount > 0


async def get_push_stats() -> Dict[str, Any]:
    async with aiosqlite.connect(DB_PATH) as db:
        tokens_total = await _fetch_scalar(db, "SELECT COUNT(*) FROM push_tokens")
        tokens_enabled = await _fetch_scalar(db, "SELECT COUNT(*) FROM push_tokens WHERE enabled = 1")
        installs = await _fetch_scalar(db, "SELECT COUNT(*) FROM devices")
        by_platform = await _fetch_map(
            db, "SELECT platform, COUNT(*) FROM push_tokens WHERE enabled = 1 GROUP BY platform"
        )
        by_locale = await _fetch_map(
            db,
            "SELECT COALESCE(d.locale, 'unknown'), COUNT(*) FROM push_tokens p "
            "LEFT JOIN devices d ON d.device_id = p.device_id WHERE p.enabled = 1 GROUP BY 1",
        )
        sent_30d = await _fetch_scalar(
            db,
            "SELECT COALESCE(SUM(send_count), 0) FROM push_campaigns "
            "WHERE last_sent_at IS NOT NULL AND datetime(last_sent_at) >= datetime('now', '-30 day')",
        )
        opens_30d = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM events WHERE name = 'push_open' AND datetime(created_at) >= datetime('now', '-30 day')",
        )
        scheduled = await _fetch_scalar(db, "SELECT COUNT(*) FROM push_campaigns WHERE status = 'scheduled'")
    return {
        "tokens_total": tokens_total,
        "tokens_enabled": tokens_enabled,
        "opt_in_pct": round(tokens_enabled * 100.0 / installs, 1) if installs else 0.0,
        "by_platform": by_platform,
        "by_locale": by_locale,
        "campaigns_sent_30d": sent_30d,
        "opens_30d": opens_30d,
        "scheduled": scheduled,
    }


# ── Subscription & Monetization Methods ──────────────────────────────────────

PLAN_DURATION_DAYS: Dict[str, int] = {
    "bhaktidhara_annual_399": 365,
    "bhaktidhara_halfyearly_229": 180,
    "bhaktidhara_quarterly_129": 90,
    "bhaktidhara_monthly_51": 30,
}

PLAN_PRICES_INR: Dict[str, int] = {
    "bhaktidhara_annual_399": 399,
    "bhaktidhara_halfyearly_229": 229,
    "bhaktidhara_quarterly_129": 129,
    "bhaktidhara_monthly_51": 51,
}


async def record_subscription(
    device_id: str,
    product_id: str,
    purchase_token: str,
    platform: str = "android",
    order_id: str = "",
    is_trial: bool = False,
    auto_renewing: bool = True,
    raw_receipt: str = "",
) -> Dict[str, Any]:
    """Records or updates a verified subscription purchase in the database."""
    days = 7 if is_trial else PLAN_DURATION_DAYS.get(product_id, 30)
    now = datetime.now(timezone.utc)
    expires_at = now + timedelta(days=days)
    now_iso = now.isoformat()
    expires_iso = expires_at.isoformat()

    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute(
            """
            INSERT INTO subscriptions (
                device_id, product_id, purchase_token, order_id, platform,
                status, is_trial, auto_renewing, started_at, expires_at, raw_receipt, updated_at
            ) VALUES (?, ?, ?, ?, ?, 'active', ?, ?, ?, ?, ?, CURRENT_TIMESTAMP)
            ON CONFLICT(device_id, purchase_token) DO UPDATE SET
                product_id = excluded.product_id,
                order_id = excluded.order_id,
                status = 'active',
                is_trial = excluded.is_trial,
                auto_renewing = excluded.auto_renewing,
                expires_at = excluded.expires_at,
                raw_receipt = excluded.raw_receipt,
                updated_at = CURRENT_TIMESTAMP
            """,
            (
                device_id,
                product_id,
                purchase_token,
                order_id,
                platform,
                1 if is_trial else 0,
                1 if auto_renewing else 0,
                now_iso,
                expires_iso,
                raw_receipt,
            ),
        )
        # Mark device as VIP in devices table
        await db.execute(
            "UPDATE devices SET is_vip = 1 WHERE device_id = ?",
            (device_id,),
        )
        # Record analytics event
        await db.execute(
            "INSERT INTO events (device_id, name, item, props_json, created_at) VALUES (?, 'subscription_activated', ?, ?, ?)",
            (device_id, product_id, json.dumps({"is_trial": is_trial, "price": PLAN_PRICES_INR.get(product_id, 0)}), now_iso),
        )
        await db.commit()

    return {
        "verified": True,
        "isActive": True,
        "tier": product_id,
        "expiresAt": expires_iso,
        "isTrial": is_trial,
        "trialStartedAt": now_iso if is_trial else None,
        "autoRenewing": auto_renewing,
    }


async def claim_rtdn_message(message_key: str) -> bool:
    """Returns True the first time a notification key is seen, False on redelivery."""
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute(
            "INSERT OR IGNORE INTO rtdn_processed (message_key) VALUES (?)", (message_key,)
        )
        await db.commit()
        return cur.rowcount == 1


async def get_subscription_by_token(purchase_token: str) -> Optional[Dict[str, Any]]:
    """Latest subscription row for a Play purchase token, with the device's GA4 app_instance_id."""
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            """
            SELECT s.device_id, s.product_id, s.order_id, COALESCE(d.app_instance_id, '')
            FROM subscriptions s LEFT JOIN devices d ON d.device_id = s.device_id
            WHERE s.purchase_token = ?
            ORDER BY s.updated_at DESC LIMIT 1
            """,
            (purchase_token,),
        ) as cur:
            row = await cur.fetchone()
    if not row:
        return None
    return {"device_id": row[0], "product_id": row[1], "order_id": row[2] or "", "app_instance_id": row[3]}


async def renew_subscription_by_token(purchase_token: str, renewed_at: datetime) -> None:
    """Extends a renewed subscription by one plan period from the renewal time.
    Idempotent: the same renewal always yields the same expiry."""
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            "SELECT product_id FROM subscriptions WHERE purchase_token = ? LIMIT 1", (purchase_token,)
        ) as cur:
            row = await cur.fetchone()
        if not row:
            return
        expires = renewed_at + timedelta(days=PLAN_DURATION_DAYS.get(row[0], 30))
        await db.execute(
            """
            UPDATE subscriptions
            SET status = 'active', is_trial = 0, auto_renewing = 1,
                expires_at = CASE WHEN datetime(expires_at) > datetime(?) THEN expires_at ELSE ? END,
                updated_at = CURRENT_TIMESTAMP
            WHERE purchase_token = ?
            """,
            (expires.isoformat(), expires.isoformat(), purchase_token),
        )
        await db.commit()


async def get_device_subscription_status(device_id: str) -> Dict[str, Any]:
    """Retrieves current subscription status for a device."""
    async with aiosqlite.connect(DB_PATH) as db:
        # Check active subscription
        async with db.execute(
            """
            SELECT product_id, status, is_trial, auto_renewing, started_at, expires_at
            FROM subscriptions
            WHERE device_id = ? AND status = 'active' AND datetime(expires_at) > datetime('now')
            ORDER BY datetime(expires_at) DESC LIMIT 1
            """,
            (device_id,),
        ) as cur:
            row = await cur.fetchone()
            if row:
                return {
                    "isActive": True,
                    "tier": row[0],
                    "status": row[1],
                    "isTrial": bool(row[2]),
                    "autoRenewing": bool(row[3]),
                    "startedAt": row[4],
                    "expiresAt": row[5],
                }

        # Check if manually granted VIP by admin (never treat stale devices.is_vip=1
        # as an active subscription when no unexpired active subscription row exists).
        async with db.execute(
            "SELECT vip_granted FROM devices WHERE device_id = ?",
            (device_id,),
        ) as cur:
            dev_row = await cur.fetchone()
            if dev_row and dev_row[0] == 1:
                return {
                    "isActive": True,
                    "tier": "bhaktidhara_annual_399",
                    "status": "vip_granted",
                    "isTrial": False,
                    "autoRenewing": True,
                    "startedAt": None,
                    "expiresAt": (datetime.now(timezone.utc) + timedelta(days=365)).isoformat(),
                }

    return {
        "isActive": False,
        "tier": None,
        "status": "free",
        "isTrial": False,
        "autoRenewing": False,
        "expiresAt": None,
    }


async def cancel_subscription_by_token(purchase_token: str) -> bool:
    """Marks a subscription cancelled (e.g. from Google Play RTDN webhook)."""
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute(
            "UPDATE subscriptions SET status = 'cancelled', auto_renewing = 0, updated_at = CURRENT_TIMESTAMP WHERE purchase_token = ?",
            (purchase_token,),
        )
        await db.execute(
            """
            UPDATE devices SET is_vip = 0
            WHERE device_id IN (SELECT device_id FROM subscriptions WHERE purchase_token = ?)
              AND NOT EXISTS (
                SELECT 1 FROM subscriptions s
                WHERE s.device_id = devices.device_id
                  AND s.status = 'active'
                  AND datetime(s.expires_at) > datetime('now')
              )
            """,
            (purchase_token,),
        )
        await db.commit()
    return True


async def get_subscription_stats() -> Dict[str, Any]:
    """Returns analytics for subscriptions and revenue."""
    async with aiosqlite.connect(DB_PATH) as db:
        active_subs = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM subscriptions WHERE status = 'active' AND datetime(expires_at) > datetime('now')",
        )
        trial_subs = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM subscriptions WHERE status = 'active' AND is_trial = 1 AND datetime(expires_at) > datetime('now')",
        )
        paid_subs = max(0, active_subs - trial_subs)
        by_plan = await _fetch_map(
            db,
            "SELECT product_id, COUNT(*) FROM subscriptions WHERE status = 'active' AND datetime(expires_at) > datetime('now') GROUP BY 1",
        )
        total_revenue_inr = sum(
            PLAN_PRICES_INR.get(pid, 0) * cnt
            for pid, cnt in by_plan.items()
        )
        return {
            "active_subscriptions": active_subs,
            "trial_subscriptions": trial_subs,
            "paid_subscriptions": paid_subs,
            "by_plan": by_plan,
            "estimated_revenue_inr": total_revenue_inr,
        }


PLAN_LABELS: Dict[str, str] = {
    "bhaktidhara_annual_399": "Annual (₹399/yr)",
    "bhaktidhara_halfyearly_229": "Half-Yearly (₹229/6m)",
    "bhaktidhara_quarterly_129": "Quarterly (₹129/3m)",
    "bhaktidhara_monthly_51": "Monthly (₹51/mo)",
}


async def get_revenue_analytics(
    days: int = 30,
    status_filter: str = "",
    search: str = "",
    limit: int = 100,
) -> Dict[str, Any]:
    """Comprehensive subscription, MRR/ARR, paywall funnel, and revenue breakdown."""
    days = max(7, min(days, 180))
    limit = max(1, min(limit, 300))
    series_days = _day_series(days)
    start = series_days[0]
    span = (f"-{days} day",)

    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        total_devices = await _fetch_scalar(db, "SELECT COUNT(*) FROM devices")
        vip_granted = await _fetch_scalar(
            db, "SELECT COUNT(*) FROM devices WHERE vip_granted = 1 AND is_vip = 0"
        )
        active_subs = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM subscriptions WHERE status = 'active' AND datetime(expires_at) > datetime('now')",
        )
        trial_subs = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM subscriptions WHERE status = 'active' AND is_trial = 1 AND datetime(expires_at) > datetime('now')",
        )
        paid_subs = max(0, active_subs - trial_subs)
        cancelled_subs = await _fetch_scalar(
            db, "SELECT COUNT(*) FROM subscriptions WHERE status = 'cancelled'"
        )
        expired_subs = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM subscriptions WHERE status = 'active' AND datetime(expires_at) <= datetime('now')",
        )

        # Plan breakdown (active paid vs trial vs cancelled)
        async with db.execute(
            """
            SELECT product_id,
                   SUM(CASE WHEN status = 'active' AND is_trial = 0 AND datetime(expires_at) > datetime('now') THEN 1 ELSE 0 END) AS paid_cnt,
                   SUM(CASE WHEN status = 'active' AND is_trial = 1 AND datetime(expires_at) > datetime('now') THEN 1 ELSE 0 END) AS trial_cnt,
                   SUM(CASE WHEN status = 'cancelled' THEN 1 ELSE 0 END) AS cancelled_cnt,
                   COUNT(*) AS total_cnt
            FROM subscriptions
            GROUP BY product_id
            """
        ) as cur:
            plan_rows = await cur.fetchall()

        by_plan: List[Dict[str, Any]] = []
        seen_plans = set()
        active_revenue_inr = 0
        mrr_inr = 0.0
        for r in plan_rows:
            pid = r["product_id"]
            seen_plans.add(pid)
            price = PLAN_PRICES_INR.get(pid, 0)
            dur = max(1, PLAN_DURATION_DAYS.get(pid, 30))
            p_cnt = r["paid_cnt"] or 0
            t_cnt = r["trial_cnt"] or 0
            c_cnt = r["cancelled_cnt"] or 0
            rev = price * p_cnt
            plan_mrr = (price * 30.0 / dur) * p_cnt
            active_revenue_inr += rev
            mrr_inr += plan_mrr
            by_plan.append({
                "productId": pid,
                "label": PLAN_LABELS.get(pid, pid),
                "priceInr": price,
                "paidCount": p_cnt,
                "trialCount": t_cnt,
                "cancelledCount": c_cnt,
                "totalCount": r["total_cnt"] or 0,
                "activeRevenueInr": rev,
                "mrrInr": round(plan_mrr, 1),
            })
        for pid, price in PLAN_PRICES_INR.items():
            if pid not in seen_plans:
                by_plan.append({
                    "productId": pid,
                    "label": PLAN_LABELS.get(pid, pid),
                    "priceInr": price,
                    "paidCount": 0,
                    "trialCount": 0,
                    "cancelledCount": 0,
                    "totalCount": 0,
                    "activeRevenueInr": 0,
                    "mrrInr": 0.0,
                })
        by_plan.sort(key=lambda x: (-x["activeRevenueInr"], -x["priceInr"]))

        # Daily subscription activations & revenue series
        paid_by_day: Dict[str, int] = {}
        trials_by_day: Dict[str, int] = {}
        rev_by_day: Dict[str, int] = {}
        async with db.execute(
            f"SELECT date(started_at, '{IST_SQL_MODIFIER}') AS d, product_id, is_trial, COUNT(*) AS cnt "
            f"FROM subscriptions WHERE date(started_at, '{IST_SQL_MODIFIER}') >= ? "
            "GROUP BY d, product_id, is_trial",
            (start,),
        ) as cur:
            for r in await cur.fetchall():
                d = r["d"]
                if not d:
                    continue
                cnt = r["cnt"] or 0
                if r["is_trial"]:
                    trials_by_day[d] = trials_by_day.get(d, 0) + cnt
                else:
                    paid_by_day[d] = paid_by_day.get(d, 0) + cnt
                    rev_by_day[d] = rev_by_day.get(d, 0) + PLAN_PRICES_INR.get(r["product_id"], 0) * cnt

        cancels_by_day = await _fetch_map(
            db,
            f"SELECT date(updated_at, '{IST_SQL_MODIFIER}') AS d, COUNT(*) FROM subscriptions "
            f"WHERE status = 'cancelled' AND date(updated_at, '{IST_SQL_MODIFIER}') >= ? GROUP BY d",
            (start,),
        )

        # Monetization & paywall funnel events in period
        async def _ev_users(name: str) -> int:
            return await _fetch_scalar(
                db,
                "SELECT COUNT(DISTINCT device_id) FROM events WHERE name = ? AND datetime(created_at) >= datetime('now', ?)",
                (name, *span),
            )

        async def _ev_count(name: str) -> int:
            return await _fetch_scalar(
                db,
                "SELECT COUNT(*) FROM events WHERE name = ? AND datetime(created_at) >= datetime('now', ?)",
                (name, *span),
            )

        funnel = {
            "paywall_views": await _ev_users("paywall_view"),
            "plan_selects": await _ev_users("plan_select"),
            "subscribe_taps": await _ev_users("subscribe_tap"),
            "purchase_starts": await _ev_users("subscription_purchase_start"),
            "activations": await _ev_users("subscription_activated"),
            "vip_unlocks": await _ev_users("vip_unlock"),
            "purchase_pending": await _ev_count("subscription_purchase_pending"),
            "purchase_errors": await _ev_count("subscription_purchase_error"),
            "purchase_cancels": await _ev_count("subscription_purchase_cancel"),
            "rewarded_ads": await _ev_count("rewarded_ad_earned"),
            "festive_popup_views": await _ev_count("festive_popup_view"),
            "festive_popup_clicks": await _ev_count("festive_popup_click"),
        }

        # Active paying audience breakdowns
        by_platform = await _fetch_map(
            db,
            "SELECT COALESCE(NULLIF(s.platform, ''), 'android'), COUNT(*) FROM subscriptions s "
            "WHERE s.status = 'active' AND datetime(s.expires_at) > datetime('now') GROUP BY 1",
        )
        by_locale = await _fetch_map(
            db,
            "SELECT COALESCE(NULLIF(d.locale, ''), 'unknown'), COUNT(*) FROM subscriptions s "
            "LEFT JOIN devices d ON d.device_id = s.device_id "
            "WHERE s.status = 'active' AND datetime(s.expires_at) > datetime('now') GROUP BY 1",
        )
        by_city = await _fetch_map(
            db,
            "SELECT d.city, COUNT(*) AS c FROM subscriptions s "
            "JOIN devices d ON d.device_id = s.device_id "
            "WHERE s.status = 'active' AND datetime(s.expires_at) > datetime('now') AND COALESCE(d.city, '') != '' "
            "GROUP BY d.city ORDER BY c DESC LIMIT 10",
        )

        # Ledger rows
        where, params = [], []
        if status_filter == "paid":
            where.append("s.status = 'active' AND s.is_trial = 0 AND datetime(s.expires_at) > datetime('now')")
        elif status_filter == "trial":
            where.append("s.status = 'active' AND s.is_trial = 1 AND datetime(s.expires_at) > datetime('now')")
        elif status_filter == "active":
            where.append("s.status = 'active' AND datetime(s.expires_at) > datetime('now')")
        elif status_filter == "cancelled":
            where.append("s.status = 'cancelled'")
        elif status_filter == "expired":
            where.append("s.status = 'active' AND datetime(s.expires_at) <= datetime('now')")
        if search:
            where.append("(s.device_id LIKE ? OR s.order_id LIKE ? OR s.product_id LIKE ? OR d.user_name LIKE ? OR d.city LIKE ?)")
            like = f"%{search}%"
            params += [like] * 5
        clause = ("WHERE " + " AND ".join(where)) if where else ""
        async with db.execute(
            f"""
            SELECT s.id, s.device_id, s.product_id, s.order_id, s.platform, s.status,
                   s.is_trial, s.auto_renewing, s.started_at, s.expires_at,
                   COALESCE(d.user_name, '') AS user_name, COALESCE(d.city, '') AS city,
                   COALESCE(d.state, '') AS state, COALESCE(d.locale, '') AS locale
            FROM subscriptions s
            LEFT JOIN devices d ON d.device_id = s.device_id
            {clause}
            ORDER BY s.started_at DESC LIMIT ?
            """,
            (*params, limit),
        ) as cur:
            ledger = []
            now_utc = datetime.now(timezone.utc)
            for r in await cur.fetchall():
                st = r["status"]
                exp = r["expires_at"]
                is_expired = False
                if st == "active" and exp:
                    try:
                        exp_dt = datetime.fromisoformat(str(exp).replace("Z", "+00:00"))
                        if exp_dt.tzinfo is None:
                            exp_dt = exp_dt.replace(tzinfo=timezone.utc)
                        is_expired = exp_dt <= now_utc
                    except Exception:
                        pass
                eff_status = "expired" if is_expired else ("trial" if (st == "active" and r["is_trial"]) else st)
                ledger.append({
                    "id": r["id"],
                    "deviceId": r["device_id"],
                    "userName": r["user_name"],
                    "city": r["city"],
                    "state": r["state"],
                    "locale": r["locale"],
                    "productId": r["product_id"],
                    "planLabel": PLAN_LABELS.get(r["product_id"], r["product_id"]),
                    "priceInr": 0 if r["is_trial"] else PLAN_PRICES_INR.get(r["product_id"], 0),
                    "orderId": r["order_id"] or "",
                    "platform": r["platform"],
                    "status": eff_status,
                    "isTrial": bool(r["is_trial"]),
                    "autoRenewing": bool(r["auto_renewing"]),
                    "startedAt": r["started_at"],
                    "expiresAt": r["expires_at"],
                })

    revenue_in_period = sum(rev_by_day.values())
    new_paid_in_period = sum(paid_by_day.values())
    new_trials_in_period = sum(trials_by_day.values())
    mrr_rounded = round(mrr_inr, 1)

    return {
        "days": days,
        "kpis": {
            "mrr_inr": mrr_rounded,
            "arr_inr": round(mrr_inr * 12),
            "active_revenue_inr": active_revenue_inr,
            "revenue_in_period_inr": revenue_in_period,
            "active_subscriptions": active_subs,
            "paid_subscriptions": paid_subs,
            "trial_subscriptions": trial_subs,
            "cancelled_subscriptions": cancelled_subs,
            "expired_subscriptions": expired_subs,
            "vip_granted": vip_granted,
            "new_paid_in_period": new_paid_in_period,
            "new_trials_in_period": new_trials_in_period,
            "arpu_inr": round(active_revenue_inr / total_devices, 2) if total_devices else 0.0,
            "arppu_inr": round(active_revenue_inr / paid_subs, 1) if paid_subs else 0.0,
            "paid_conversion_pct": round(paid_subs * 100.0 / total_devices, 2) if total_devices else 0.0,
        },
        "by_plan": by_plan,
        "series": {
            "days": series_days,
            "new_paid": [paid_by_day.get(d, 0) for d in series_days],
            "new_trials": [trials_by_day.get(d, 0) for d in series_days],
            "cancellations": [cancels_by_day.get(d, 0) for d in series_days],
            "revenue_inr": [rev_by_day.get(d, 0) for d in series_days],
        },
        "funnel": funnel,
        "breakdowns": {
            "platforms": by_platform,
            "locales": by_locale,
            "cities": by_city,
        },
        "subscriptions": ledger,
    }


async def get_trends_analytics(days: int = 30) -> Dict[str, Any]:
    """Growth velocity, stickiness trajectory, feature momentum (period-over-period), and content trends."""
    days = max(7, min(days, 90))
    series_days = _day_series(days)
    start = series_days[0]
    curr_span = f"-{days} day"
    prev_start = f"-{days * 2} day"

    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row

        # Daily active, sessions, installs, and language breakdown of active devices per day
        active_by_day = await _fetch_map(
            db, "SELECT date_str, COUNT(*) FROM daily_active WHERE date_str >= ? GROUP BY date_str", (start,)
        )
        sessions_by_day = await _fetch_map(
            db, "SELECT date_str, SUM(sessions) FROM daily_active WHERE date_str >= ? GROUP BY date_str", (start,)
        )
        installs_by_day = await _fetch_map(
            db,
            f"SELECT date(first_seen, '{IST_SQL_MODIFIER}') AS d, COUNT(*) FROM devices "
            f"WHERE date(first_seen, '{IST_SQL_MODIFIER}') >= ? GROUP BY d",
            (start,),
        )

        # Daily active by language
        lang_by_day: Dict[str, Dict[str, int]] = {"mr": {}, "hi": {}, "en": {}}
        async with db.execute(
            "SELECT da.date_str, COALESCE(d.locale, 'mr') AS loc, COUNT(*) AS cnt "
            "FROM daily_active da LEFT JOIN devices d ON d.device_id = da.device_id "
            "WHERE da.date_str >= ? GROUP BY da.date_str, loc",
            (start,),
        ) as cur:
            for r in await cur.fetchall():
                loc = r["loc"] if r["loc"] in lang_by_day else "mr"
                lang_by_day[loc][r["date_str"]] = lang_by_day[loc].get(r["date_str"], 0) + (r["cnt"] or 0)

        # Feature momentum: current period vs previous equal period
        curr_feats: Dict[str, Dict[str, int]] = {}
        async with db.execute(
            "SELECT name, COUNT(*) AS cnt, COUNT(DISTINCT device_id) AS users "
            "FROM events WHERE name != 'app_open' AND datetime(created_at) >= datetime('now', ?) "
            "GROUP BY name ORDER BY cnt DESC LIMIT 30",
            (curr_span,),
        ) as cur:
            for r in await cur.fetchall():
                curr_feats[r["name"]] = {"count": r["cnt"], "users": r["users"]}

        prev_feats = await _fetch_map(
            db,
            "SELECT name, COUNT(*) AS cnt FROM events "
            "WHERE name != 'app_open' AND datetime(created_at) >= datetime('now', ?) "
            "AND datetime(created_at) < datetime('now', ?) GROUP BY name",
            (prev_start, curr_span),
        )

        # Content momentum by event category
        async def _top_items(event_names: tuple, limit: int = 8) -> List[Dict[str, Any]]:
            ph = ",".join("?" for _ in event_names)
            async with db.execute(
                f"SELECT item, COUNT(*) AS cnt, COUNT(DISTINCT device_id) AS users "
                f"FROM events WHERE name IN ({ph}) AND item != '' "
                f"AND datetime(created_at) >= datetime('now', ?) "
                "GROUP BY item ORDER BY cnt DESC LIMIT ?",
                (*event_names, curr_span, limit),
            ) as c2:
                return [{"item": r["item"], "count": r["cnt"], "users": r["users"]} for r in await c2.fetchall()]

        top_aartis = await _top_items(("aarti_open", "aarti_play", "nitya_pinned"))
        top_deities = await _top_items(("mandir_open", "mandir_tap", "mandir_ritual", "deity_open"))
        top_jaap = await _top_items(("jaap_mala_complete", "jaap_goal_complete"))
        top_greetings = await _top_items(("greeting_category", "greeting_share", "greeting_save"))

        # Summary stats for current vs previous period
        events_curr = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM events WHERE name != 'app_open' AND datetime(created_at) >= datetime('now', ?)",
            (curr_span,),
        )
        events_prev = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM events WHERE name != 'app_open' AND datetime(created_at) >= datetime('now', ?) "
            "AND datetime(created_at) < datetime('now', ?)",
            (prev_start, curr_span),
        )
        installs_curr = await _fetch_scalar(
            db, "SELECT COUNT(*) FROM devices WHERE datetime(first_seen) >= datetime('now', ?)", (curr_span,)
        )
        installs_prev = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM devices WHERE datetime(first_seen) >= datetime('now', ?) "
            "AND datetime(first_seen) < datetime('now', ?)",
            (prev_start, curr_span),
        )
        shares_curr = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM events WHERE name IN ('share', 'greeting_share') AND datetime(created_at) >= datetime('now', ?)",
            (curr_span,),
        )
        malas_curr = await _fetch_scalar(
            db,
            "SELECT COUNT(*) FROM events WHERE name = 'jaap_mala_complete' AND datetime(created_at) >= datetime('now', ?)",
            (curr_span,),
        )

    def pct_delta(c: int, p: int) -> Optional[float]:
        if p <= 0:
            return None
        return round((c - p) * 100.0 / p, 1)

    momentum = []
    for name, info in curr_feats.items():
        prev = prev_feats.get(name, 0)
        momentum.append({
            "name": name,
            "count": info["count"],
            "users": info["users"],
            "prevCount": prev,
            "deltaPct": pct_delta(info["count"], prev),
        })

    # Compute avg sessions per active user per day
    avg_sessions_series = []
    for d in series_days:
        a = active_by_day.get(d, 0)
        s = sessions_by_day.get(d, 0)
        avg_sessions_series.append(round(s / a, 2) if a else 0.0)

    return {
        "days": days,
        "summary": {
            "events_curr": events_curr,
            "events_delta_pct": pct_delta(events_curr, events_prev),
            "installs_curr": installs_curr,
            "installs_delta_pct": pct_delta(installs_curr, installs_prev),
            "shares_curr": shares_curr,
            "malas_curr": malas_curr,
        },
        "series": {
            "days": series_days,
            "active": [active_by_day.get(d, 0) for d in series_days],
            "sessions": [sessions_by_day.get(d, 0) for d in series_days],
            "installs": [installs_by_day.get(d, 0) for d in series_days],
            "avg_sessions_per_dau": avg_sessions_series,
            "languages": {
                loc: [lang_by_day[loc].get(d, 0) for d in series_days]
                for loc in ("mr", "hi", "en")
            },
        },
        "feature_momentum": momentum,
        "content": {
            "aartis": top_aartis,
            "deities": top_deities,
            "jaap": top_jaap,
            "greetings": top_greetings,
        },
    }
