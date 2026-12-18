import asyncio
import csv
import hmac
import io
import json
import os
import logging
import secrets
import sys
import tempfile
from contextlib import asynccontextmanager
from datetime import datetime, timezone, timedelta
from pathlib import Path
from typing import Optional, List, Dict, Any

from fastapi import FastAPI, Query, Header, HTTPException, Depends, status, File, Form, UploadFile, Request, Response
from fastapi.responses import HTMLResponse, StreamingResponse, FileResponse, JSONResponse
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from starlette.background import BackgroundTask
import uuid
import re
# pyrefly: ignore [missing-import]
from apscheduler.schedulers.asyncio import AsyncIOScheduler
# pyrefly: ignore [missing-import]
from apscheduler.triggers.cron import CronTrigger

from app.ga4_forwarder import REVENUE_NOTIFICATION_TYPES, handle_subscription_notification
from app.database import (
    DB_PATH,
    init_db,
    ist_today_str,
    clear_cache,
    read_horoscope_payload,
    upsert_horoscope_payload,
    increment_api_stat,
    record_device_ping,
    save_app_instance_id,
    migrate_device_id,
    record_events,
    get_admin_metrics,
    get_overview,
    get_retention,
    list_users,
    export_users,
    get_uninstalls_by_day,
    get_user_detail,
    update_user,
    delete_user,
    get_engagement,
    get_search_analytics,
    list_deity_requests,
    list_app_feedback,
    mark_deity_request_notified,
    mark_app_feedback_notified,
    list_in_app_notifications,
    mark_in_app_notification_opened,
    dismiss_in_app_notification,
    list_announcements,
    create_announcement,
    update_announcement,
    delete_announcement,
    get_app_config,
    save_app_config,
    get_system_status,
    log_admin_action,
    save_push_token,
    delete_push_tokens,
    get_push_tokens_for,
    estimate_push_reach,
    create_push_campaign,
    list_push_campaigns,
    get_push_campaign,
    get_due_push_campaign_ids,
    claim_push_campaign,
    record_push_result,
    set_push_campaign_status,
    delete_push_campaign,
    get_push_stats,
    record_subscription,
    get_device_subscription_status,
    cancel_subscription_by_token,
    get_subscription_stats,
    get_revenue_analytics,
    get_trends_analytics,
)
from app.cron import (
    run_daily_precache_job,
    build_precache_items,
    precache_running,
    RASHI_NAMES,
    send_daily_morning_horoscope_push,
    run_uninstall_check_job,
)
from app.vedic_cache import (
    GeminiBusy,
    get_or_create_horoscope,
    get_or_create_panchang,
    limiter_status,
)
from app.push_service import (
    PUSH_SOUNDS,
    PushNotConfigured,
    push_status,
    build_topic_target,
    send_to_topic_target,
    send_to_tokens,
    subscribe_token_to_topics,
)
from app.gemini_service import consult_vedic_ai, get_cached_horoscope
from app.greetings import init_greetings_db, public_router as greetings_public_router, build_admin_router as build_greetings_admin_router
from app.wallpapers import init_wallpapers_db, public_router as wallpapers_public_router, build_admin_router as build_wallpapers_admin_router
from app.watch import init_watch_db, public_router as watch_public_router, build_admin_router as build_watch_admin_router
from app.watch_channels import build_admin_router as build_watch_channels_admin_router, run_watch_sync
from app.granth import router as granth_router
from app.voice_agent.router import router as voice_router
from app.rights.inventory import WEB_LYRIC_PAGES
from app.rights.router import (
    build_router as build_rights_router,
    client_key,
    filter_public_catalog,
    init_rights,
    on_remote_aarti_saved,
    render_web_lyrics,
    run_rights_reminders,
)
from app.rights.cases import RateLimiter
from app.remote_catalog import (
    public_catalog_payload,
    list_remote_aartis,
    list_remote_deities,
    upsert_remote_aarti,
    upsert_remote_deity,
    set_remote_aarti_enabled,
    set_remote_deity_enabled,
    delete_remote_aarti,
    delete_remote_deity,
    list_sort_overrides,
    upsert_sort_override,
    delete_sort_override,
    _as_bool,
)

# Logging setup
logging.basicConfig(level=logging.INFO, format="%(asctime)s - %(levelname)s - %(message)s")
logger = logging.getLogger("bhaktidhara.api")

_INSECURE_DEFAULT_ADMIN_SECRET = "mandir_secret_2026"
_env_admin_secret = os.getenv("ADMIN_SECRET", "").strip()
# Allow ephemeral random secret during automated test runs when ADMIN_SECRET is unset.
_RUNNING_TESTS = "pytest" in sys.modules or bool(os.getenv("PYTEST_CURRENT_TEST"))
ADMIN_SECRET = (
    _env_admin_secret
    if _env_admin_secret
    else (secrets.token_urlsafe(32) if _RUNNING_TESTS else "")
)
RTDN_PUSH_TOKEN = os.getenv("RTDN_PUSH_TOKEN", "")
STATIC_DIR = Path(__file__).parent / "static"
STARTED_AT = datetime.now(timezone.utc)
scheduler = AsyncIOScheduler()
_vedic_consult_limiter = RateLimiter([(60, 10), (3600, 60)])


@asynccontextmanager
async def lifespan(app: FastAPI):
    # 1. Initialize SQLite Database
    await init_db()
    await init_greetings_db()
    await init_wallpapers_db()
    await init_watch_db()
    try:
        logger.info("Copyright review index: %s", await init_rights())
    except Exception:
        logger.exception("Copyright review init failed; pauses and review gates are NOT applied until fixed")
    logger.info("SQLite Database initialized.")
    if not ADMIN_SECRET or ADMIN_SECRET == _INSECURE_DEFAULT_ADMIN_SECRET:
        logger.error("ADMIN_SECRET is unset or insecure! Admin endpoints will stay locked until configured in .env.")

    # 2. Schedule Nightly Precaching Cron Job at 00:05 AM IST (18:35 UTC)
    scheduler.add_job(
        run_daily_precache_job,
        trigger=CronTrigger(hour=18, minute=35, timezone="UTC"),  # 00:05 AM IST
        id="nightly_vedic_precache",
        replace_existing=True,
        max_instances=1,
        misfire_grace_time=3600,
    )
    scheduler.add_job(
        run_rights_reminders,
        trigger="interval",
        minutes=15,
        id="rights_case_reminders",
        replace_existing=True,
        max_instances=1,
        coalesce=True,
    )
    scheduler.add_job(
        run_due_push_campaigns,
        trigger="interval",
        minutes=1,
        id="push_campaign_dispatcher",
        replace_existing=True,
        max_instances=1,
        coalesce=True,
    )
    # 3. Schedule Daily 6:00 AM IST Curiosity Cliffhanger Push (00:30 UTC)
    scheduler.add_job(
        send_daily_morning_horoscope_push,
        trigger=CronTrigger(hour=0, minute=30, timezone="UTC"),  # 06:00 AM IST
        id="morning_horoscope_curiosity_push",
        replace_existing=True,
        max_instances=1,
        misfire_grace_time=1800,
    )
    # Daily 3:00 PM IST silent push to every token, to detect uninstalls.
    scheduler.add_job(
        run_uninstall_check_job,
        trigger=CronTrigger(hour=9, minute=30, timezone="UTC"),
        id="daily_uninstall_check",
        replace_existing=True,
        max_instances=1,
        misfire_grace_time=3600,
    )
    # Watch tab: new uploads from the YouTube channels added in the admin panel.
    scheduler.add_job(
        run_watch_sync,
        trigger="interval",
        hours=3,
        id="watch_channel_sync",
        replace_existing=True,
        max_instances=1,
        coalesce=True,
    )
    # 4. Schedule Daily 12:00 AM IST Greetings Generation (18:30 UTC) using Cloudflare Workers AI FLUX.
    # GREETING_AUTOGEN_MODE:
    #   "festival" / "auto" (default): fills upcoming Panchang festivals first, then uses any remaining
    #     daily budget for Good Night and Good Morning cards so categories stay fresh every night.
    #   "morning": generates 24 Good Morning cards.
    #   "night": generates 24 Good Night cards.
    #   "daily": generates 12 Good Morning + 12 Good Night cards.
    #   "off": disables generation (still syncs festival visibility).
    from app.festival_greetings import run_festival_greetings_pipeline, sync_festival_categories

    await sync_festival_categories()

    async def run_scheduled_morning_greetings() -> None:
        mode = os.getenv("GREETING_AUTOGEN_MODE", "festival").strip().lower()
        logger.info("🌅 [Cron] Scheduled greetings generation, mode=%s", mode)
        try:
            from app.greeting_generator import (
                get_category_image_count,
                run_daily_morning_greetings_pipeline,
                run_daily_night_greetings_pipeline,
            )

            if mode in ("festival", "auto"):
                daily_budget = int(os.getenv("FESTIVAL_DAILY_BUDGET", "24"))
                fest_result = await run_festival_greetings_pipeline(budget=daily_budget)
                attempted = int(fest_result.get("total", 0) or 0)
                remaining = max(0, daily_budget - attempted)
                if remaining >= 3:
                    night_count = await get_category_image_count("night")
                    morning_count = await get_category_image_count("morning")
                    if night_count < morning_count:
                        per_lang = min(8, max(1, remaining // 3))
                        night_result = await run_daily_night_greetings_pipeline(
                            languages=["hi", "mr", "en"], images_per_lang=per_lang
                        )
                        result = {"festival": fest_result, "night": night_result}
                    else:
                        half = remaining // 2
                        night_per_lang = min(4, max(1, half // 3))
                        morning_per_lang = min(4, max(1, (remaining - night_per_lang * 3) // 3))
                        night_result = await run_daily_night_greetings_pipeline(
                            languages=["hi", "mr", "en"], images_per_lang=night_per_lang
                        )
                        morning_result = await run_daily_morning_greetings_pipeline(
                            languages=["hi", "mr", "en"], images_per_lang=morning_per_lang
                        )
                        result = {"festival": fest_result, "night": night_result, "morning": morning_result}
                else:
                    result = fest_result
            elif mode == "morning":
                await sync_festival_categories()
                result = await run_daily_morning_greetings_pipeline(languages=["hi", "mr", "en"], images_per_lang=8)
            elif mode == "night":
                await sync_festival_categories()
                result = await run_daily_night_greetings_pipeline(languages=["hi", "mr", "en"], images_per_lang=8)
            elif mode == "daily":
                await sync_festival_categories()
                morning_result = await run_daily_morning_greetings_pipeline(languages=["hi", "mr", "en"], images_per_lang=4)
                night_result = await run_daily_night_greetings_pipeline(languages=["hi", "mr", "en"], images_per_lang=4)
                result = {"morning": morning_result, "night": night_result}
            else:
                await sync_festival_categories()
                return
            logger.info("🌅 [Cron] Greetings generation completed: %s", result)
        except Exception as e:
            logger.error("❌ [Cron] Error running scheduled greetings generation: %s", e, exc_info=True)

    scheduler.add_job(
        run_scheduled_morning_greetings,
        trigger=CronTrigger(hour=18, minute=30, timezone="UTC"),  # 12:00 AM IST
        id="daily_morning_greetings_auto_gen",
        replace_existing=True,
        max_instances=1,
        misfire_grace_time=3600,
    )
    scheduler.start()
    logger.info("Nightly precaching, morning greetings cron (12:00 AM IST), and morning push schedulers started.")
    logger.info("Push notifications: %s", push_status())

    yield

    scheduler.shutdown()
    logger.info("Scheduler shutdown.")


app = FastAPI(
    title="BhaktiDhara API",
    description="High-performance, privacy-first Vedic Astrology & Mandir telemetry backend for Hetzner VPS",
    version="1.1.0",
    lifespan=lifespan,
)

_raw_cors = os.getenv(
    "CORS_ALLOWED_ORIGINS",
    "https://bhaktidharaapp.in,https://www.bhaktidharaapp.in",
)
_cors_origins = [o.strip() for o in _raw_cors.split(",") if o.strip()]
if os.getenv("ALLOW_LOCALHOST_CORS", "").strip() in ("1", "true", "yes"):
    _cors_origins.extend(["http://localhost:8000", "http://127.0.0.1:8000"])

app.add_middleware(
    CORSMiddleware,
    allow_origins=_cors_origins,
    allow_credentials=False,
    allow_methods=["GET", "POST", "PATCH", "DELETE", "OPTIONS"],
    allow_headers=["Content-Type", "X-Device-Id", "X-Admin-Secret", "X-Rights-Token"],
)


# ── Auth ─────────────────────────────────────────────────────────────────────

def _admin_secret_configured() -> bool:
    if not ADMIN_SECRET:
        return False
    if ADMIN_SECRET == _INSECURE_DEFAULT_ADMIN_SECRET and not _RUNNING_TESTS:
        return False
    return True


def _secret_ok(candidate: Optional[str]) -> bool:
    if not _admin_secret_configured() or not candidate:
        return False
    return hmac.compare_digest(candidate.encode(), ADMIN_SECRET.encode())


async def require_admin(
    x_admin_secret: Optional[str] = Header(None),
):
    if not _admin_secret_configured():
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Admin authentication is not configured",
        )
    if not _secret_ok(x_admin_secret):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid admin secret")


app.include_router(greetings_public_router)
app.include_router(build_greetings_admin_router(require_admin))
app.include_router(wallpapers_public_router)
app.include_router(build_wallpapers_admin_router(require_admin))
app.include_router(watch_public_router)
app.include_router(build_watch_admin_router(require_admin))
app.include_router(build_watch_channels_admin_router(require_admin))
app.include_router(granth_router)
app.include_router(voice_router)
app.include_router(build_rights_router(require_admin))


# ── Models ───────────────────────────────────────────────────────────────────

class DevicePingRequest(BaseModel):
    deviceId: str
    platform: str = "android"  # android, ios, web
    appVersion: str = "1.0.4"
    locale: str = "mr"
    isVip: bool = False
    deviceModel: Optional[str] = None
    osVersion: Optional[str] = None
    userName: Optional[str] = None
    city: Optional[str] = None
    state: Optional[str] = None
    country: Optional[str] = None


class DeviceMigrateRequest(BaseModel):
    oldDeviceId: str
    newDeviceId: str


class AppInstanceRequest(BaseModel):
    deviceId: str
    appInstanceId: str
    platform: str = "android"
    trigger: str = ""


class SubscriptionVerifyRequest(BaseModel):
    deviceId: str
    purchaseToken: str
    productId: str
    platform: str = "android"
    orderId: Optional[str] = ""
    isTrial: bool = False
    rawReceipt: Optional[str] = ""


class TelemetryEvent(BaseModel):
    name: str
    props: Dict[str, Any] = Field(default_factory=dict)
    ts: Optional[str] = None


class TelemetryEventBatch(BaseModel):
    deviceId: str
    events: List[TelemetryEvent]


class SearchTelemetryRequest(BaseModel):
    deviceId: str = Field(..., min_length=1, max_length=64)
    query: str = Field(..., min_length=1, max_length=200)
    resultsCount: int = Field(0, ge=0)
    granthCount: int = Field(0, ge=0)
    locale: str = Field("en", max_length=16)
    source: str = Field("typed", max_length=32)
    region: str = Field("", max_length=32)


class UserUpdateRequest(BaseModel):
    notes: Optional[str] = None
    vipGranted: Optional[bool] = None
    blocked: Optional[bool] = None
    userName: Optional[str] = None


class AnnouncementCreate(BaseModel):
    title: str
    body: str
    locale: str = "all"
    link: str = ""
    expiresAt: Optional[str] = None


class AnnouncementUpdate(BaseModel):
    active: Optional[bool] = None


class RemoteAartiUpsert(BaseModel):
    aarti: Dict[str, Any]
    enabled: bool = True
    sortOrder: int = 0


class RemoteEnabledUpdate(BaseModel):
    enabled: bool


class RemoteDeityUpsert(BaseModel):
    deity: Dict[str, Any]
    enabled: bool = True
    sortOrder: int = 0


class CatalogSortOverrideUpsert(BaseModel):
    targetType: str = Field(..., description="aarti or deity")
    targetId: str
    sortOrder: int = 0


_background_tasks: set = set()


class PushTokenRequest(BaseModel):
    deviceId: str
    token: str
    enabled: bool = True
    platform: str = "android"


class PushTarget(BaseModel):
    audience: str = Field("all", description="all, vip, free, dormant, user")
    locale: str = ""
    platform: str = ""
    deviceId: str = ""
    dormantDays: int = Field(7, ge=1, le=365)


class PushCampaignCreate(PushTarget):
    title: str
    body: str
    imageUrl: str = ""
    route: str = Field("", description="'', aarti, deity, panchang, jaap, horoscope, bhajan, mandir")
    aartiId: str = ""
    deityKey: str = ""
    sound: str = Field("", description="'', default, mandir_bell")
    sendAt: Optional[str] = Field(None, description="ISO datetime; omit to send immediately")
    repeat: str = Field("none", description="none, daily")


class AppConfigUpdate(BaseModel):
    min_supported_version: Optional[str] = None
    latest_version: Optional[str] = None
    update_url: Optional[str] = None
    force_update: Optional[bool] = None
    maintenance_mode: Optional[bool] = None
    maintenance_message: Optional[str] = None
    feature_flags: Optional[Dict[str, bool]] = None


class VedicAiConsultRequest(BaseModel):
    rashi: str = Field(..., min_length=1, max_length=32, description="Rashi ID e.g. aries, taurus, etc.")
    question: str = Field(..., min_length=1, max_length=600, description="User's personal question")
    lang: str = Field("mr", max_length=8, description="mr, hi, en")
    initial: Optional[str] = Field(None, max_length=16, description="Optional user name initial")


# ── Public Endpoints ─────────────────────────────────────────────────────────

@app.get("/", response_class=HTMLResponse, include_in_schema=False)
async def landing_page():
    index_file = STATIC_DIR / "index.html"
    if index_file.exists():
        return FileResponse(index_file, media_type="text/html")
    return HTMLResponse("<h1>BhaktiDhara API is live</h1>")


@app.get("/api/health")
def health_check():
    return {
        "service": "BhaktiDhara Sacred API",
        "status": "healthy",
        "version": app.version,
        "timestamp": datetime.now(timezone.utc).isoformat(),
    }


@app.get("/api/v1/geo")
def geo_fallback():
    """Safe HTTPS endpoint to prevent mixed-content browser errors."""
    return {"status": "fail"}



@app.get("/robots.txt", include_in_schema=False)
async def robots_txt():
    target = STATIC_DIR / "robots.txt"
    if target.exists():
        return FileResponse(target, media_type="text/plain")
    return HTMLResponse("User-agent: *\nAllow: /", media_type="text/plain")


@app.get("/app-ads.txt", include_in_schema=False)
async def app_ads_txt():
    return FileResponse(STATIC_DIR / "app-ads.txt", media_type="text/plain")


@app.get("/privacy.html", response_class=HTMLResponse, include_in_schema=False)
@app.get("/privacy", response_class=HTMLResponse, include_in_schema=False)
async def privacy_policy_html():
    for candidate in (
        STATIC_DIR / "privacy.html",
        Path(__file__).resolve().parents[2] / "docs" / "privacy.html",
    ):
        if candidate.exists():
            return FileResponse(candidate, media_type="text/html")
    raise HTTPException(status_code=404, detail="privacy.html not found")


@app.get("/terms.html", response_class=HTMLResponse, include_in_schema=False)
@app.get("/terms", response_class=HTMLResponse, include_in_schema=False)
async def terms_html():
    for candidate in (
        STATIC_DIR / "terms.html",
        Path(__file__).resolve().parents[2] / "docs" / "terms.html",
    ):
        if candidate.exists():
            return FileResponse(candidate, media_type="text/html")
    raise HTTPException(status_code=404, detail="terms.html not found")


@app.get("/sitemap.xml", include_in_schema=False)
async def sitemap_xml():
    target = STATIC_DIR / "sitemap.xml"
    if target.exists():
        return FileResponse(target, media_type="application/xml")
    raise HTTPException(status_code=404, detail="sitemap.xml not found")


@app.get("/.well-known/assetlinks.json", include_in_schema=False)
async def assetlinks_json():
    target = STATIC_DIR / ".well-known" / "assetlinks.json"
    if target.exists():
        return FileResponse(target, media_type="application/json")
    raise HTTPException(status_code=404, detail="assetlinks.json not configured")



_WEB_LYRIC_FILES = {filename: path for path, filename in WEB_LYRIC_PAGES.items()}


@app.get("/ganesh-aarti", include_in_schema=False)
@app.get("/ganesh-aarti.html", include_in_schema=False)
@app.get("/shiv-aarti", include_in_schema=False)
@app.get("/shiv-aarti.html", include_in_schema=False)
@app.get("/hanuman-chalisa", include_in_schema=False)
@app.get("/hanuman-chalisa.html", include_in_schema=False)
async def web_lyrics_page(request: Request):
    path = request.url.path.removesuffix(".html")
    return await render_web_lyrics(path)


@app.get("/static/{file_path:path}", include_in_schema=False)
async def serve_static_asset(file_path: str):
    target = (STATIC_DIR / file_path).resolve()
    if not str(target).startswith(str(STATIC_DIR.resolve())):
        raise HTTPException(status_code=403, detail="Access denied")
    if target.name in _WEB_LYRIC_FILES:
        return await render_web_lyrics(_WEB_LYRIC_FILES[target.name])
    if target.name in ("rights-admin.html", "copyright-report.html"):
        raise HTTPException(status_code=404, detail="Static asset not found")
    if target.exists() and target.is_file():
        return FileResponse(target)
    raise HTTPException(status_code=404, detail="Static asset not found")


@app.get("/images/{file_path:path}", include_in_schema=False)
async def serve_images_asset(file_path: str):
    target = (STATIC_DIR / "images" / file_path).resolve()
    if target.exists() and target.is_file():
        return FileResponse(target)
    raise HTTPException(status_code=404, detail="Image not found")


@app.get("/sounds/{file_path:path}", include_in_schema=False)
async def serve_sounds_asset(file_path: str):
    target = (STATIC_DIR / "sounds" / file_path).resolve()
    if target.exists() and target.is_file():
        return FileResponse(target)
    raise HTTPException(status_code=404, detail="Sound not found")




@app.get("/api/v1/horoscope")
async def get_horoscope_endpoint(
    rashi: str = Query(..., description="Rashi ID e.g. aries, taurus, etc."),
    period: str = Query("today", description="today, tomorrow, weekly"),
    lang: str = Query("mr", description="mr, hi, en"),
    city: Optional[str] = Query(None, description="City name"),
    lat: Optional[float] = Query(None, description="Latitude"),
    lon: Optional[float] = Query(None, description="Longitude"),
    force_refresh: bool = Query(False, description="Bypass cache"),
):
    """
    Returns authentic versioned Vedic horoscope reading.
    Uses versioned persistent cache and coalesces overlapping misses.
    """
    rashi_id = rashi.lower().strip()
    rashi_name = RASHI_NAMES.get(rashi_id, {}).get(lang.lower().strip(), rashi.capitalize())

    try:
        payload = await get_cached_horoscope(
            rashi_name=rashi_name,
            rashi_id=rashi_id,
            period=period.lower().strip(),
            lang_code=lang.lower().strip(),
            read=read_horoscope_payload,
            upsert=upsert_horoscope_payload,
            city_name=city,
            latitude=lat,
            longitude=lon,
            force_refresh=force_refresh,
        )
        await increment_api_stat("horoscope_cache_hit")
        ist_now = datetime.now(timezone.utc) + timedelta(hours=5, minutes=30)
        today_str = ist_now.strftime("%Y-%m-%d")
        cached_date = payload.get("forecastDate", today_str)

        return {
            "source": "cache",
            "cachedDate": cached_date,
            "reading": payload,
            **payload,
        }
    except Exception as e:
        logger.error(f"Failed to get horoscope for {rashi}: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Unable to generate horoscope: {str(e)}",
        )


@app.get("/api/v1/panchang")
async def get_panchang_endpoint(
    city: str = Query("pune", description="City identifier or name"),
    date: Optional[str] = Query(None, description="YYYY-MM-DD or defaults to today"),
    lang: str = Query("mr", description="mr, hi, en"),
    force_refresh: bool = Query(False, description="Bypass cache"),
):
    """
    Returns authentic Vedic Panchang.
    Checks SQLite cache first. If missing, generates via Gemini, caches, and returns.
    """
    if not date:
        ist_now = datetime.now(timezone.utc) + timedelta(hours=5, minutes=30)
        date_str = ist_now.strftime("%Y-%m-%d")
    else:
        date_str = date

    clean_city_id = city.lower().strip()

    try:
        panchang, source = await get_or_create_panchang(
            date_str, clean_city_id, city, lang.lower(), force_refresh
        )
    except GeminiBusy as e:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(e))
    except Exception as e:
        logger.error(f"Failed to generate panchang for {city}: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Unable to generate panchang: {str(e)}",
        )

    if source == "cache":
        await increment_api_stat("panchang_cache_hit")
    return {"source": source, "date": date_str, "panchang": panchang}


@app.post("/api/v1/telemetry/ping")
async def anonymous_ping_endpoint(payload: DevicePingRequest):
    """
    Records an anonymous heartbeat ping from the app.
    Supports optional devotee user name and location if user granted permissions.
    Returns admin-controlled flags (e.g. complimentary VIP) for this device.
    """
    flags = await record_device_ping(
        device_id=payload.deviceId[:64],
        platform=payload.platform.lower()[:16],
        app_version=payload.appVersion[:20],
        locale=payload.locale.lower()[:8],
        is_vip=payload.isVip,
        user_name=payload.userName,
        city=payload.city,
        state=payload.state,
        country=payload.country,
        device_model=payload.deviceModel,
        os_version=payload.osVersion,
    )
    return {"status": "ok", **flags}


@app.post("/api/v1/device/migrate")
async def device_migrate_endpoint(payload: DeviceMigrateRequest):
    """
    Moves a device's history, VIP flags, push token and subscriptions from its
    old random ID to its new Android-ID-based ID. Idempotent; the app calls it
    once and only switches IDs after this returns 200.
    """
    old_id = payload.oldDeviceId.strip()[:64]
    new_id = payload.newDeviceId.strip()[:64]
    if not old_id or not new_id or old_id == new_id:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid device IDs")

    moved = await migrate_device_id(old_id, new_id)
    logger.info(f"Device ID migrated: {old_id[:12]}... -> {new_id[:12]}... (moved={moved})")
    return {"status": "ok", "moved": moved}


@app.post("/api/v1/analytics/app-instance")
async def app_instance_endpoint(payload: AppInstanceRequest):
    """Links the device to its GA4 app_instance_id (sent on launch and before checkout)
    so Play RTDN renewals can be reported to GA4 via Measurement Protocol."""
    device_id = payload.deviceId.strip()[:64]
    app_instance_id = payload.appInstanceId.strip()[:64]
    if not device_id or not app_instance_id:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Missing deviceId or appInstanceId")
    await save_app_instance_id(device_id, app_instance_id, payload.platform.lower()[:16])
    return {"status": "ok"}


@app.post("/api/v1/vedic-ai/consult")
async def consult_vedic_ai_endpoint(
    request: Request,
    payload: VedicAiConsultRequest,
    x_device_id: Optional[str] = Header(None, alias="X-Device-Id"),
):
    """
    Provides personalized Vedic AI astrological consultation for user question.
    Enforces rate limiting per client IP / device ID.
    """
    ip_key = f"ip:{client_key(request)}"
    dev_key = f"dev:{(x_device_id or '').strip()[:64]}" if x_device_id else ip_key
    if not _vedic_consult_limiter.allow(ip_key) or (dev_key != ip_key and not _vedic_consult_limiter.allow(dev_key)):
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Too many consultation requests. Please try again later.",
        )
    try:
        result = await consult_vedic_ai(
            rashi_id=payload.rashi.strip()[:32],
            question=payload.question.strip()[:600],
            lang_code=payload.lang.strip()[:8],
            initial=payload.initial.strip()[:16] if payload.initial else None,
        )
        await increment_api_stat("vedic_ai_consultation")
        return {"result": result}
    except Exception:
        logger.exception("Failed to consult Vedic AI")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Unable to process Vedic consultation right now.",
        )


@app.post("/api/v1/telemetry/event")
async def telemetry_event_endpoint(payload: TelemetryEventBatch):
    """Records a batch of anonymous feature-usage events (aarti opened, jaap completed...)."""
    await record_events(payload.deviceId[:64], [e.model_dump() for e in payload.events])
    return {"status": "ok"}


@app.post("/api/v1/telemetry/search")
async def telemetry_search_endpoint(payload: SearchTelemetryRequest):
    """Records a Home-tab search query so admin can see what devotees look for."""
    clean_query = " ".join(payload.query.split()).strip()[:120]
    if not clean_query:
        return {"status": "ignored"}
    results_cnt = max(0, int(payload.resultsCount or 0))
    granth_cnt = max(0, int(payload.granthCount or 0))
    await record_events(
        payload.deviceId.strip()[:64],
        [
            {
                "name": "home_search",
                "props": {
                    "item": clean_query,
                    "query": clean_query,
                    "results_count": results_cnt,
                    "granth_count": granth_cnt,
                    "total_results": results_cnt + granth_cnt,
                    "locale": (payload.locale or "en").strip()[:16],
                    "source": (payload.source or "typed").strip()[:32],
                    "region": (payload.region or "").strip()[:32],
                },
                "ts": datetime.now(timezone.utc).isoformat(),
            }
        ],
    )
    return {"status": "ok"}


@app.post("/api/v1/telemetry/push-token")
async def push_token_endpoint(payload: PushTokenRequest):
    """Registers the device's FCM token so it can be targeted from the admin dashboard."""
    platform = payload.platform.lower()[:16]
    await save_push_token(payload.deviceId[:64], payload.token[:4096], payload.enabled, platform)
    topics = ["all"] + ([platform] if platform in ("android", "ios") else [])
    task = asyncio.create_task(subscribe_token_to_topics(payload.token[:4096], topics))
    _background_tasks.add(task)
    task.add_done_callback(_background_tasks.discard)
    return {"status": "ok"}


@app.get("/api/v1/config")
async def public_config_endpoint():
    """Remote config the app reads on launch: force-update, maintenance mode, feature flags."""
    return await get_app_config()


@app.get("/api/v1/catalog")
async def public_catalog_endpoint(request: Request):
    """Remote aartis + deities merged by the app on top of the bundled catalog."""
    body, etag = await public_catalog_payload()
    # Withheld text and paused videos never leave the server; the ETag changes with the rights policy.
    body, etag = await filter_public_catalog(body, etag, request)
    headers = {"ETag": etag, "Cache-Control": "private, max-age=60", "Vary": "CF-IPCountry"}
    if_none_match = (request.headers.get("if-none-match") or "").strip()
    if if_none_match and if_none_match == etag:
        return Response(status_code=304, headers=headers)
    return JSONResponse(content=body, headers=headers)


@app.get("/api/v1/announcements")
async def public_announcements_endpoint(locale: str = Query("", description="mr, hi, en")):
    """Live in-app announcements for the given language."""
    return {"announcements": await list_announcements(only_live=True, locale=locale.lower())}


# ── Subscription & In-App Purchase Endpoints ─────────────────────────────────

_PLAY_PACKAGE_NAME = os.getenv("ANDROID_PACKAGE_NAME", "com.kaldhone.bhaktidhara")
_PLAY_SA_PATH = os.getenv("GOOGLE_PLAY_SERVICE_ACCOUNT_PATH", "").strip()


async def _verify_google_play_token(purchase_token: str) -> Optional[Dict[str, Any]]:
    """Verifies a Play purchaseToken via Android Publisher subscriptionsv2 when configured."""
    if not _PLAY_SA_PATH or not os.path.isfile(_PLAY_SA_PATH):
        return None
    import httpx
    from google.oauth2 import service_account
    from google.auth.transport.requests import Request as GoogleAuthRequest

    def _get_bearer() -> str:
        creds = service_account.Credentials.from_service_account_file(
            _PLAY_SA_PATH,
            scopes=["https://www.googleapis.com/auth/androidpublisher"],
        )
        creds.refresh(GoogleAuthRequest())
        return creds.token

    token_str = await asyncio.to_thread(_get_bearer)
    url = (
        f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/"
        f"{_PLAY_PACKAGE_NAME}/purchases/subscriptionsv2/tokens/{purchase_token}"
    )
    async with httpx.AsyncClient(timeout=10.0) as client:
        resp = await client.get(url, headers={"Authorization": f"Bearer {token_str}"})
    if resp.status_code != 200:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Invalid store receipt")
    return resp.json()


@app.post("/api/v1/subscription/verify")
async def verify_subscription_endpoint(payload: SubscriptionVerifyRequest):
    """
    Verifies and records an in-app subscription purchase from Google Play Billing.
    Uses Play Developer API verification when configured via GOOGLE_PLAY_SERVICE_ACCOUNT_PATH.
    """
    device_id = payload.deviceId.strip()
    token = payload.purchaseToken.strip()
    product_id = payload.productId.strip()
    platform = payload.platform.strip().lower()[:16]
    if not device_id or len(token) < 16 or not product_id or platform not in ("android", "ios"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid subscription verification payload",
        )

    auto_renewing = True
    is_trial = payload.isTrial
    if platform == "android" and _PLAY_SA_PATH:
        verified = await _verify_google_play_token(token)
        if verified is not None:
            state = verified.get("subscriptionState", "")
            if state not in (
                "SUBSCRIPTION_STATE_ACTIVE",
                "SUBSCRIPTION_STATE_IN_GRACE_PERIOD",
            ):
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Subscription is not active in store",
                )
            line_items = verified.get("lineItems") or []
            if line_items:
                auto_renewing = bool(line_items[0].get("autoRenewingPlan", {}).get("autoRenewEnabled", True))
    elif not _PLAY_SA_PATH and not _RUNNING_TESTS:
        if os.getenv("REQUIRE_STORE_RECEIPT_VERIFICATION", "").strip().lower() in ("1", "true", "yes"):
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Store receipt verification credentials not configured",
            )
        logger.warning(
            "GOOGLE_PLAY_SERVICE_ACCOUNT_PATH unset; recording subscription without live store API receipt check."
        )

    result = await record_subscription(
        device_id=device_id[:64],
        product_id=product_id[:64],
        purchase_token=token[:512],
        platform=platform,
        order_id=payload.orderId or "",
        is_trial=is_trial,
        auto_renewing=auto_renewing,
        raw_receipt=payload.rawReceipt or "",
    )
    await increment_api_stat("subscription_verified")
    logger.info(
        f"Subscription verified: device={device_id[:12]}..., product={product_id}, trial={is_trial}"
    )
    return result


@app.get("/api/v1/subscription/status")
async def subscription_status_endpoint(deviceId: str = Query(..., description="Device ID")):
    """Returns active subscription status and entitlement for a device."""
    return await get_device_subscription_status(deviceId[:64])


@app.post("/api/v1/subscription/webhook")
async def subscription_webhook_endpoint(payload: Dict[str, Any], auth: str = Query("")):
    """
    Receives Google Cloud Pub/Sub Real-Time Developer Notifications (RTDN).
    Handles SUBSCRIPTION_RENEWED / RECOVERED (extend entitlement + forward revenue
    to GA4), SUBSCRIPTION_CANCELED, REVOKED and EXPIRED.

    If RTDN_PUSH_TOKEN is set, the Pub/Sub push URL must include ?auth=<token>.
    """
    if RTDN_PUSH_TOKEN and not hmac.compare_digest(auth, RTDN_PUSH_TOKEN):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Forbidden")
    try:
        message = payload.get("message", {})
        data_b64 = message.get("data", "")
        if data_b64:
            import base64
            decoded_json = base64.b64decode(data_b64).decode("utf-8")
            event_data = json.loads(decoded_json)
        else:
            event_data = payload

        sub_notification = event_data.get("subscriptionNotification", {})
        token = sub_notification.get("purchaseToken")
        notification_type = sub_notification.get("notificationType")

        # 3: CANCELED, 12: REVOKED, 13: EXPIRED
        if token and notification_type in (3, 12, 13):
            await cancel_subscription_by_token(token)
            logger.info(f"Subscription cancelled via webhook for token: {token[:12]}...")

        if token and notification_type in REVENUE_NOTIFICATION_TYPES:
            event_time_ms = int(event_data.get("eventTimeMillis") or 0) or None
            message_key = message.get("messageId") or f"{token}:{notification_type}:{event_time_ms}"
            result = await handle_subscription_notification(sub_notification, message_key, event_time_ms)
            logger.info(f"RTDN type {notification_type} for token {token[:12]}...: {result}")

        return {"status": "ok"}
    except Exception as e:
        logger.warning(f"Error processing subscription webhook: {e}")
        return {"status": "error", "message": str(e)}


# ── Admin Dashboard (HTML) ───────────────────────────────────────────────────

@app.get("/admin", response_class=HTMLResponse, include_in_schema=False)
@app.get("/api/v1/admin/dashboard", response_class=HTMLResponse, include_in_schema=False)
async def admin_dashboard_html():
    """Single-page admin dashboard. Auth happens client-side via the X-Admin-Secret header."""
    return FileResponse(STATIC_DIR / "admin.html", media_type="text/html")


# ── Admin API ────────────────────────────────────────────────────────────────

admin = [Depends(require_admin)]


@app.get("/api/v1/admin/subscriptions", dependencies=admin)
async def admin_subscriptions_endpoint():
    """Returns subscription analytics and breakdown for admin control room."""
    return await get_subscription_stats()


@app.get("/api/v1/admin/revenue", dependencies=admin)
async def admin_revenue_endpoint(
    days: int = Query(30, ge=7, le=180),
    status_filter: str = Query("", alias="status"),
    search: str = "",
    limit: int = Query(100, ge=1, le=300),
):
    """Comprehensive revenue, MRR/ARR, paywall funnel, and subscription ledger."""
    return await get_revenue_analytics(days=days, status_filter=status_filter, search=search.strip(), limit=limit)


@app.get("/api/v1/admin/trends", dependencies=admin)
async def admin_trends_endpoint(days: int = Query(30, ge=7, le=90)):
    """Growth velocity, stickiness trajectory, feature momentum, and content trends."""
    return await get_trends_analytics(days=days)


@app.get("/api/v1/admin/stats", dependencies=admin)
async def admin_stats_endpoint():
    """Legacy summary: total downloads, DAU, MAU, VIP subscribers."""
    return {
        "status": "success",
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "metrics": await get_admin_metrics(),
    }


@app.get("/api/v1/admin/overview", dependencies=admin)
async def admin_overview_endpoint(days: int = Query(30, ge=7, le=180)):
    return await get_overview(days)


@app.get("/api/v1/admin/retention", dependencies=admin)
async def admin_retention_endpoint(weeks: int = Query(8, ge=2, le=26)):
    return await get_retention(weeks)


@app.get("/api/v1/admin/users", dependencies=admin)
async def admin_users_endpoint(
    search: str = "",
    platform: str = "",
    locale: str = "",
    tier: str = Query("", description="vip, paid, granted, free"),
    status_filter: str = Query("", alias="status", description="active7d, dormant, new7d, blocked, uninstalled, reinstalled"),
    sort: str = Query("last_seen", description="last_seen, first_seen, pings, name, uninstalled, reinstalled"),
    page: int = Query(1, ge=1),
    page_size: int = Query(25, ge=1, le=200),
    uninstalled_on: str = Query("", pattern=r"^(\d{4}-\d{2}-\d{2})?$", description="IST date YYYY-MM-DD"),
):
    return await list_users(
        search.strip(), platform, locale, tier, status_filter, sort, page, page_size, uninstalled_on
    )


@app.get("/api/v1/admin/uninstalls/daily", dependencies=admin)
async def admin_uninstalls_daily_endpoint(days: int = Query(30, ge=7, le=180)):
    return await get_uninstalls_by_day(days)


@app.get("/api/v1/admin/users/export.csv", dependencies=admin)
async def admin_users_export_endpoint(
    search: str = "",
    platform: str = "",
    locale: str = "",
    tier: str = "",
    status_filter: str = Query("", alias="status"),
    uninstalled_on: str = Query("", pattern=r"^(\d{4}-\d{2}-\d{2})?$"),
):
    users = await export_users(
        search=search.strip(), platform=platform, locale=locale, tier=tier, status=status_filter,
        uninstalled_on=uninstalled_on,
    )
    buf = io.StringIO()
    columns = ["deviceId", "userName", "city", "state", "country", "platform", "appVersion", "deviceModel", "osVersion", "locale",
               "isVip", "vipGranted", "blocked", "firstSeen", "lastSeen", "uninstalledAt",
               "lastUninstalledAt", "reinstalledAt", "reinstallCount", "pingCount", "notes"]
    writer = csv.DictWriter(buf, fieldnames=columns, extrasaction="ignore")
    writer.writeheader()
    for user in users:
        # Neutralise spreadsheet formula injection from client-supplied names/cities.
        writer.writerow({
            k: ("'" + v if isinstance(v, str) and v[:1] in ("=", "+", "-", "@") else v)
            for k, v in user.items()
        })
    await log_admin_action("export_users", f"{len(users)} rows")
    filename = f"bhaktidhara_users_{datetime.now(timezone.utc).strftime('%Y%m%d')}.csv"
    return StreamingResponse(
        iter([buf.getvalue()]),
        media_type="text/csv",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


@app.get("/api/v1/admin/users/{device_id}", dependencies=admin)
async def admin_user_detail_endpoint(device_id: str):
    detail = await get_user_detail(device_id)
    if not detail:
        raise HTTPException(status_code=404, detail="User not found")
    return detail


@app.patch("/api/v1/admin/users/{device_id}", dependencies=admin)
async def admin_user_update_endpoint(device_id: str, payload: UserUpdateRequest):
    fields = payload.model_dump(exclude_none=True)
    if not await update_user(device_id, fields):
        raise HTTPException(status_code=404, detail="User not found or nothing to update")
    await log_admin_action("update_user", f"{device_id[:12]}… {sorted(fields.keys())}")
    return await get_user_detail(device_id)


@app.delete("/api/v1/admin/users/{device_id}", dependencies=admin)
async def admin_user_delete_endpoint(device_id: str):
    if not await delete_user(device_id):
        raise HTTPException(status_code=404, detail="User not found")
    await log_admin_action("delete_user", device_id[:12] + "…")
    return {"status": "deleted"}


@app.get("/api/v1/admin/engagement", dependencies=admin)
async def admin_engagement_endpoint(days: int = Query(7, ge=1, le=180), event: str = ""):
    return await get_engagement(days, event)


@app.get("/api/v1/admin/searches", dependencies=admin)
async def admin_searches_endpoint(
    days: int = Query(30, ge=1, le=180),
    limit: int = Query(50, ge=1, le=200),
):
    return await get_search_analytics(days, limit)


@app.get("/api/v1/admin/deity-requests", dependencies=admin)
async def admin_deity_requests_endpoint(days: int = Query(30, ge=1, le=180), limit: int = Query(100, ge=1, le=500)):
    return await list_deity_requests(days, limit)


class DeityRequestNotifyLink(BaseModel):
    campaignId: int = 0
    title: str = ""
    body: str = ""


class DeityRequestNotify(BaseModel):
    title: str
    body: str
    route: str = Field("", description="'aarti' or 'deity' to deep-link on tap")
    aartiId: str = ""
    deityKey: str = ""
    stage: str = Field("live", description="'ack' (request received + ETA) or 'live' (now live)")
    eta: str = Field("", max_length=120)


@app.post("/api/v1/admin/deity-requests/{event_id}/link-notify", dependencies=admin)
async def admin_deity_request_link_notify(event_id: int, payload: DeityRequestNotifyLink):
    """Links a push campaign to a deity request and creates an in-app inbox message."""
    if not await mark_deity_request_notified(
        event_id,
        payload.campaignId or 0,
        title=payload.title,
        body=payload.body,
        create_inbox=True,
    ):
        raise HTTPException(status_code=404, detail="Deity request not found")
    return {"status": "ok"}


@app.post("/api/v1/admin/deity-requests/{event_id}/notify", dependencies=admin)
async def admin_deity_request_notify(event_id: int, payload: DeityRequestNotify):
    """Notify one devotee: try FCM push, always create an in-app inbox message."""
    import aiosqlite
    from app.database import DB_PATH

    title = payload.title.strip()[:200] or "🙏 BhaktiDhara"
    body = payload.body.strip()[:1000]
    if not body:
        raise HTTPException(status_code=400, detail="Message body is required")

    stage = (payload.stage or "live").strip().lower()
    if stage not in ("ack", "live"):
        raise HTTPException(status_code=400, detail="stage must be ack or live")
    eta = (payload.eta or "").strip()[:120]

    aarti_id = payload.aartiId.strip()[:120]
    deity_key = payload.deityKey.strip()[:128]
    route = payload.route.strip().lower()
    if stage == "ack":
        # Request isn't live yet; keep tap target on Home unless explicitly overridden.
        if not route:
            aarti_id = ""
            deity_key = ""
    elif not route:
        if aarti_id:
            route = "aarti"
        elif deity_key:
            route = "deity"
    if route and route not in ("", "aarti", "deity"):
        raise HTTPException(status_code=400, detail="route must be aarti or deity")
    if route == "aarti" and not aarti_id:
        raise HTTPException(status_code=400, detail="aartiId required for route=aarti")
    if route == "deity" and not deity_key:
        raise HTTPException(status_code=400, detail="deityKey required for route=deity")

    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            "SELECT device_id FROM events WHERE id = ? AND name = 'deity_requested'",
            (event_id,),
        ) as cur:
            row = await cur.fetchone()
    if not row:
        raise HTTPException(status_code=404, detail="Deity request not found")
    device_id = row[0]

    campaign_id = 0
    push_result: Dict[str, Any] = {"success": 0, "failure": 0, "error": ""}
    try:
        campaign_fields: Dict[str, Any] = {
            "title": title,
            "body": body,
            "image_url": "",
            "route": route,
            "aarti_id": aarti_id,
            "audience": "user",
            "locale": "",
            "platform": "",
            "target_device_id": device_id[:64],
            "dormant_days": 7,
            "status": "scheduled",
            "scheduled_at": datetime.now(timezone.utc).replace(microsecond=0).isoformat(),
            "repeat": "none",
        }
        if deity_key:
            campaign_fields["deity_key"] = deity_key
        campaign_id = await create_push_campaign(campaign_fields)
        push_result = await dispatch_push_campaign(campaign_id)
    except Exception as e:
        logger.warning("Deity-request push failed for event %s: %s", event_id, e)
        push_result = {"success": 0, "failure": 1, "error": str(e)[:200]}

    await mark_deity_request_notified(
        event_id,
        campaign_id or 0,
        title=title,
        body=body,
        create_inbox=True,
        route=route,
        aarti_id=aarti_id,
        deity_key=deity_key,
        stage=stage,
        eta=eta,
    )
    await log_admin_action("deity_request_notify", f"event#{event_id} stage={stage} device={device_id[:12]}…")
    return {
        "status": "ok",
        "stage": stage,
        "eta": eta,
        "campaignId": campaign_id or None,
        "pushSuccess": int(push_result.get("success") or 0),
        "pushFailure": int(push_result.get("failure") or 0),
        "pushError": push_result.get("error") or "",
        "inApp": True,
        "route": route,
        "aartiId": aarti_id,
        "deityKey": deity_key,
    }


@app.get("/api/v1/notifications")
async def list_device_notifications(deviceId: str = Query(..., description="Anonymous device id")):
    """Per-device in-app inbox — works even when push permission is denied."""
    device_id = deviceId.strip()[:64]
    if not device_id:
        raise HTTPException(status_code=400, detail="deviceId required")
    return {"notifications": await list_in_app_notifications(device_id)}


class InAppNotificationAction(BaseModel):
    deviceId: str


@app.post("/api/v1/notifications/{notification_id}/open")
async def open_device_notification(notification_id: int, payload: InAppNotificationAction):
    device_id = payload.deviceId.strip()[:64]
    if not device_id:
        raise HTTPException(status_code=400, detail="deviceId required")
    if not await mark_in_app_notification_opened(notification_id, device_id):
        raise HTTPException(status_code=404, detail="Notification not found")
    return {"status": "ok"}


@app.post("/api/v1/notifications/{notification_id}/dismiss")
async def dismiss_device_notification(notification_id: int, payload: InAppNotificationAction):
    device_id = payload.deviceId.strip()[:64]
    if not device_id:
        raise HTTPException(status_code=400, detail="deviceId required")
    # Opening first so admin "Opened" is recorded even if they only dismiss.
    await mark_in_app_notification_opened(notification_id, device_id)
    if not await dismiss_in_app_notification(notification_id, device_id):
        raise HTTPException(status_code=404, detail="Notification not found")
    return {"status": "ok"}


# Keep under ./data so Docker volume `./data:/app/data` persists devotee uploads.
DEITY_REQUEST_UPLOAD_DIR = Path(os.getenv("DEITY_REQUEST_UPLOAD_DIR", "data/uploads/deity_requests"))
REMOTE_DEITY_UPLOAD_DIR = Path(os.getenv("REMOTE_DEITY_UPLOAD_DIR", "data/uploads/remote_deities"))
REMOTE_DEITY_IMAGE_MAX_BYTES = 3 * 1024 * 1024
REMOTE_DEITY_IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".gif"}


class FeedbackPayload(BaseModel):
    deviceId: str = Field(..., min_length=1, max_length=64)
    message: str = Field(..., min_length=1, max_length=1000)
    lang: str = Field("en", max_length=8)
    appVersion: str = Field("", max_length=40)


@app.post("/api/v1/feedback")
async def submit_feedback_endpoint(payload: FeedbackPayload):
    """Devotee-facing: problem, suggestion, or request to add a deity."""
    message = payload.message.strip()
    if not message:
        raise HTTPException(status_code=400, detail="message is required")
    # Enforce character limit after strip (matches app UI).
    if len(message) > 1000:
        raise HTTPException(status_code=400, detail="message too long (max 1000 characters)")
    device_id = payload.deviceId.strip()[:64]
    if not device_id:
        raise HTTPException(status_code=400, detail="deviceId is required")

    props = {
        "item": message[:120],
        "message": message,
        "lang": (payload.lang or "en")[:8],
        "app_version": (payload.appVersion or "")[:40],
    }
    await record_events(device_id, [{
        "name": "app_feedback",
        "props": props,
        "ts": datetime.now(timezone.utc).isoformat(),
    }])
    return {"status": "ok"}


@app.get("/api/v1/admin/feedback", dependencies=admin)
async def admin_feedback_endpoint(days: int = Query(30, ge=1, le=180), limit: int = Query(100, ge=1, le=500)):
    return await list_app_feedback(days, limit)


class FeedbackNotify(BaseModel):
    title: str = "🙏 BhaktiDhara"
    body: str


@app.post("/api/v1/admin/feedback/{event_id}/notify", dependencies=admin)
async def admin_feedback_notify(event_id: int, payload: FeedbackNotify):
    """Notify one devotee about their feedback: try FCM push, always create in-app inbox."""
    import aiosqlite
    from app.database import DB_PATH

    title = payload.title.strip()[:200] or "🙏 BhaktiDhara"
    body = payload.body.strip()[:1000]
    if not body:
        raise HTTPException(status_code=400, detail="Message body is required")

    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            "SELECT device_id FROM events WHERE id = ? AND name = 'app_feedback'",
            (event_id,),
        ) as cur:
            row = await cur.fetchone()
    if not row:
        raise HTTPException(status_code=404, detail="Feedback not found")
    device_id = row[0]

    campaign_id = 0
    push_result: Dict[str, Any] = {"success": 0, "failure": 0, "error": ""}
    try:
        campaign_id = await create_push_campaign({
            "title": title,
            "body": body,
            "image_url": "",
            "route": "",
            "aarti_id": "",
            "audience": "user",
            "locale": "",
            "platform": "",
            "target_device_id": device_id[:64],
            "dormant_days": 7,
            "status": "scheduled",
            "scheduled_at": datetime.now(timezone.utc).replace(microsecond=0).isoformat(),
            "repeat": "none",
        })
        push_result = await dispatch_push_campaign(campaign_id)
    except Exception as e:
        logger.warning("Feedback push failed for event %s: %s", event_id, e)
        push_result = {"success": 0, "failure": 1, "error": str(e)[:200]}

    await mark_app_feedback_notified(
        event_id,
        campaign_id or 0,
        title=title,
        body=body,
        create_inbox=True,
    )
    await log_admin_action("app_feedback_notify", f"event#{event_id} device={device_id[:12]}…")
    return {
        "status": "ok",
        "campaignId": campaign_id or None,
        "pushSuccess": int(push_result.get("success") or 0),
        "pushFailure": int(push_result.get("failure") or 0),
        "pushError": push_result.get("error") or "",
        "inApp": True,
    }


@app.post("/api/v1/deity-request")
async def submit_deity_request_endpoint(
    deviceId: str = Form(...),
    deityName: str = Form(...),
    lang: str = Form("en"),
    source: str = Form(""),
    youtubeUrl: str = Form(""),
    image: Optional[UploadFile] = File(None),
):
    """Devotee-facing: request a missing deity, optionally with image + YouTube link."""
    name = deityName.strip()[:120]
    if not name:
        raise HTTPException(status_code=400, detail="deityName is required")
    device_id = deviceId.strip()[:64]
    if not device_id:
        raise HTTPException(status_code=400, detail="deviceId is required")

    youtube = youtubeUrl.strip()[:500]
    if youtube and not re.search(r"(youtube\.com|youtu\.be)", youtube, re.I):
        # Allow empty or YouTube-looking URLs only; still accept bare video ids.
        if not re.fullmatch(r"[A-Za-z0-9_-]{11}", youtube):
            youtube = youtube[:500]

    image_url = ""
    if image is not None and image.filename:
        raw = await image.read()
        if len(raw) > 6 * 1024 * 1024:
            raise HTTPException(status_code=400, detail="Image too large (max 6MB)")
        if len(raw) > 0:
            DEITY_REQUEST_UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
            ext = Path(image.filename).suffix.lower()
            if ext not in {".jpg", ".jpeg", ".png", ".webp", ".heic", ".gif"}:
                ext = ".jpg"
            fname = f"{uuid.uuid4().hex}{ext}"
            path = DEITY_REQUEST_UPLOAD_DIR / fname
            path.write_bytes(raw)
            image_url = f"/api/v1/admin/deity-request-images/{fname}"

    props = {
        "item": name,
        "deity_name": name,
        "lang": (lang or "en")[:8],
        "source": (source or "")[:60],
        "youtube_url": youtube,
        "image_url": image_url,
    }
    await record_events(device_id, [{
        "name": "deity_requested",
        "props": props,
        "ts": datetime.now(timezone.utc).isoformat(),
    }])
    return {"status": "ok", "imageUrl": image_url}


@app.get("/api/v1/admin/deity-request-images/{filename}", dependencies=admin)
async def admin_deity_request_image(filename: str):
    safe = Path(filename).name
    candidates = [
        DEITY_REQUEST_UPLOAD_DIR / safe,
        Path("uploads/deity_requests") / safe,  # legacy pre-volume path
    ]
    path = next((p for p in candidates if p.is_file()), None)
    if path is None:
        raise HTTPException(status_code=404, detail="Image not found")
    return FileResponse(path)


@app.get("/api/v1/admin/announcements", dependencies=admin)
async def admin_announcements_list():
    return {"announcements": await list_announcements()}


@app.post("/api/v1/admin/announcements", dependencies=admin)
async def admin_announcements_create(payload: AnnouncementCreate):
    if not payload.title.strip() or not payload.body.strip():
        raise HTTPException(status_code=400, detail="Title and body are required")
    ann_id = await create_announcement(payload.title, payload.body, payload.locale, payload.link, payload.expiresAt)
    await log_admin_action("create_announcement", payload.title[:80])
    return {"id": ann_id}


@app.patch("/api/v1/admin/announcements/{ann_id}", dependencies=admin)
async def admin_announcements_update(ann_id: int, payload: AnnouncementUpdate):
    if not await update_announcement(ann_id, payload.active):
        raise HTTPException(status_code=404, detail="Announcement not found")
    await log_admin_action("toggle_announcement", f"#{ann_id} active={payload.active}")
    return {"status": "ok"}


@app.delete("/api/v1/admin/announcements/{ann_id}", dependencies=admin)
async def admin_announcements_delete(ann_id: int):
    if not await delete_announcement(ann_id):
        raise HTTPException(status_code=404, detail="Announcement not found")
    await log_admin_action("delete_announcement", f"#{ann_id}")
    return {"status": "deleted"}


# ── Remote catalog (aartis + deities hot-published to the app) ───────────────

@app.get("/api/v1/admin/catalog/aartis", dependencies=admin)
async def admin_catalog_aartis_list():
    return {"aartis": await list_remote_aartis(include_disabled=True)}


@app.put("/api/v1/admin/catalog/aartis/{aarti_id}", dependencies=admin)
async def admin_catalog_aarti_upsert(aarti_id: str, payload: RemoteAartiUpsert):
    body = dict(payload.aarti or {})
    body["id"] = aarti_id.strip()
    try:
        row = await upsert_remote_aarti(
            body,
            enabled=_as_bool(payload.enabled, True),
            sort_order=int(payload.sortOrder or 0),
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    await log_admin_action("upsert_remote_aarti", aarti_id[:80])
    # New or edited lyrics stay unpublished until a reviewer records documented approval.
    row["rights"] = await on_remote_aarti_saved(row)
    return row


@app.patch("/api/v1/admin/catalog/aartis/{aarti_id}", dependencies=admin)
async def admin_catalog_aarti_toggle(aarti_id: str, payload: RemoteEnabledUpdate):
    if not await set_remote_aarti_enabled(aarti_id, payload.enabled):
        raise HTTPException(status_code=404, detail="Aarti not found")
    await log_admin_action("toggle_remote_aarti", f"{aarti_id} enabled={payload.enabled}")
    return {"status": "ok"}


@app.delete("/api/v1/admin/catalog/aartis/{aarti_id}", dependencies=admin)
async def admin_catalog_aarti_delete(aarti_id: str):
    if not await delete_remote_aarti(aarti_id):
        raise HTTPException(status_code=404, detail="Aarti not found")
    await log_admin_action("delete_remote_aarti", aarti_id[:80])
    return {"status": "deleted"}


@app.get("/api/v1/admin/catalog/deities", dependencies=admin)
async def admin_catalog_deities_list():
    return {"deities": await list_remote_deities(include_disabled=True)}


@app.post("/api/v1/admin/catalog/deity-images", dependencies=admin)
async def admin_catalog_deity_image_upload(file: UploadFile = File(...)):
    """Upload a deity cut-out; returns a public path the app can load as imageUrl."""
    if not file.filename:
        raise HTTPException(status_code=400, detail="file is required")
    raw = await file.read(REMOTE_DEITY_IMAGE_MAX_BYTES + 1)
    if len(raw) > REMOTE_DEITY_IMAGE_MAX_BYTES:
        raise HTTPException(status_code=413, detail="Image is larger than 3 MB")
    if not raw:
        raise HTTPException(status_code=400, detail="Empty image")

    ext = Path(file.filename).suffix.lower()
    if ext not in REMOTE_DEITY_IMAGE_EXTS:
        # Sniff a few magic bytes when extension is missing/wrong.
        if raw[:3] == b"\xff\xd8\xff":
            ext = ".jpg"
        elif raw[:8] == b"\x89PNG\r\n\x1a\n":
            ext = ".png"
        elif raw[:4] == b"RIFF" and raw[8:12] == b"WEBP":
            ext = ".webp"
        else:
            raise HTTPException(
                status_code=400,
                detail="Unsupported image type (use JPG, PNG, WEBP, or GIF)",
            )

    REMOTE_DEITY_UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
    fname = f"{uuid.uuid4().hex}{ext}"
    path = REMOTE_DEITY_UPLOAD_DIR / fname
    path.write_bytes(raw)
    media_path = f"/api/v1/catalog/deity-images/{fname}"
    await log_admin_action("upload_remote_deity_image", fname)
    return {
        "status": "ok",
        "filename": fname,
        "path": media_path,
        "imageUrl": media_path,
    }


@app.get("/api/v1/catalog/deity-images/{filename}")
async def public_catalog_deity_image(filename: str):
    """Public deity cut-out for the Flutter app (CachedNetworkImage)."""
    safe = Path(filename).name
    if safe != filename or ".." in filename:
        raise HTTPException(status_code=400, detail="Invalid filename")
    path = REMOTE_DEITY_UPLOAD_DIR / safe
    if not path.is_file():
        raise HTTPException(status_code=404, detail="Image not found")
    media = {
        ".jpg": "image/jpeg",
        ".jpeg": "image/jpeg",
        ".png": "image/png",
        ".webp": "image/webp",
        ".gif": "image/gif",
    }.get(path.suffix.lower(), "application/octet-stream")
    return FileResponse(
        path,
        media_type=media,
        headers={"Cache-Control": "public, max-age=604800"},
    )


@app.put("/api/v1/admin/catalog/deities/{deity_key}", dependencies=admin)
async def admin_catalog_deity_upsert(deity_key: str, payload: RemoteDeityUpsert):
    body = dict(payload.deity or {})
    body["key"] = deity_key.strip()
    try:
        row = await upsert_remote_deity(
            body,
            enabled=_as_bool(payload.enabled, True),
            sort_order=int(payload.sortOrder or 0),
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    await log_admin_action("upsert_remote_deity", deity_key[:80])
    return row


@app.patch("/api/v1/admin/catalog/deities/{deity_key}", dependencies=admin)
async def admin_catalog_deity_toggle(deity_key: str, payload: RemoteEnabledUpdate):
    if not await set_remote_deity_enabled(deity_key, payload.enabled):
        raise HTTPException(status_code=404, detail="Deity not found")
    await log_admin_action("toggle_remote_deity", f"{deity_key} enabled={payload.enabled}")
    return {"status": "ok"}


@app.delete("/api/v1/admin/catalog/deities/{deity_key}", dependencies=admin)
async def admin_catalog_deity_delete(deity_key: str):
    if not await delete_remote_deity(deity_key):
        raise HTTPException(status_code=404, detail="Deity not found")
    await log_admin_action("delete_remote_deity", deity_key[:80])
    return {"status": "deleted"}


@app.get("/api/v1/admin/catalog/sort", dependencies=admin)
async def admin_catalog_sort_list():
    """Pins that reorder Sacred Collection deities or aarti lists (including local ids)."""
    return {"overrides": await list_sort_overrides()}


@app.put("/api/v1/admin/catalog/sort", dependencies=admin)
async def admin_catalog_sort_upsert(payload: CatalogSortOverrideUpsert):
    try:
        row = await upsert_sort_override(
            payload.targetType,
            payload.targetId,
            int(payload.sortOrder or 0),
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    await log_admin_action(
        "upsert_catalog_sort",
        f"{row['targetType']}:{row['targetId']}={row['sortOrder']}",
    )
    return row


@app.delete("/api/v1/admin/catalog/sort/{target_type}/{target_id}", dependencies=admin)
async def admin_catalog_sort_delete(target_type: str, target_id: str):
    if not await delete_sort_override(target_type, target_id):
        raise HTTPException(status_code=404, detail="Sort override not found")
    await log_admin_action("delete_catalog_sort", f"{target_type}:{target_id}")
    return {"status": "deleted"}


@app.get("/api/v1/admin/config", dependencies=admin)
async def admin_config_get():
    return await get_app_config()


@app.put("/api/v1/admin/config", dependencies=admin)
async def admin_config_put(payload: AppConfigUpdate):
    updates = payload.model_dump(exclude_none=True)
    new_flags = updates.get("feature_flags") or {}
    if "festive_offer_popup" in new_flags:
        old_flags = (await get_app_config()).get("feature_flags", {})
        if new_flags["festive_offer_popup"] and not old_flags.get("festive_offer_popup"):
            updates["festive_popup_campaign"] = datetime.now(timezone.utc).isoformat()
    config = await save_app_config(updates)
    await log_admin_action("update_config", ", ".join(sorted(updates.keys())))
    return config


@app.get("/api/v1/admin/system", dependencies=admin)
async def admin_system_endpoint():
    data = await get_system_status()
    job = scheduler.get_job("nightly_vedic_precache")
    data["server"] = {
        "version": app.version,
        "started_at": STARTED_AT.isoformat(),
        "uptime_seconds": int((datetime.now(timezone.utc) - STARTED_AT).total_seconds()),
        "gemini_model": os.getenv("GEMINI_MODEL", ""),
        "gemini_key_configured": bool(os.getenv("GEMINI_API_KEY")),
        "youtube_key_configured": bool(os.getenv("YOUTUBE_API_KEY", "").strip()),
        "default_admin_secret": (not ADMIN_SECRET) or (ADMIN_SECRET == _INSECURE_DEFAULT_ADMIN_SECRET),
        "next_precache_run": job.next_run_time.isoformat() if job and job.next_run_time else None,
        "precache_items": len(build_precache_items(ist_today_str())),
        "precache_running": precache_running(),
        **limiter_status(),
    }
    return data


@app.post("/api/v1/admin/trigger-precache", dependencies=admin)
async def trigger_precache_endpoint():
    """Manually triggers the precache job immediately."""
    if precache_running():
        return {"status": "already_running"}
    scheduler.add_job(run_daily_precache_job, id="manual_precache_run", replace_existing=True)
    await log_admin_action("trigger_precache")
    return {"status": "precache_job_started"}


@app.post("/api/v1/admin/cache/clear", dependencies=admin)
async def admin_cache_clear_endpoint(
    older_than_days: Optional[int] = Query(None, ge=0, description="Omit to clear everything"),
):
    result = await clear_cache(older_than_days)
    await log_admin_action(
        "clear_cache", "all" if older_than_days is None else f"older than {older_than_days}d"
    )
    return result


@app.get("/api/v1/admin/database/download", dependencies=admin)
async def admin_database_download_endpoint():
    """Consistent SQLite snapshot of the live app DB (WAL-safe via backup API).

    Voice / model-training DBs are not included — this is only [DB_PATH]
    (`bhaktidhara.db` by default). Copyright claimant details and evidence
    metadata are encrypted with the rights PII key, which is not in the DB.
    """
    # Local import keeps the module load light when admin tools are unused.
    import aiosqlite

    src = Path(DB_PATH).resolve()
    if not src.is_file():
        raise HTTPException(status_code=404, detail=f"Database not found at {src}")

    fd, tmp_path = tempfile.mkstemp(prefix="bhaktidhara_backup_", suffix=".db")
    os.close(fd)
    try:
        async with aiosqlite.connect(str(src)) as source:
            async with aiosqlite.connect(tmp_path) as dest:
                await source.backup(dest)
    except Exception as exc:
        Path(tmp_path).unlink(missing_ok=True)
        logging.getLogger("uvicorn.error").exception("admin database backup failed")
        raise HTTPException(status_code=500, detail=f"Database backup failed: {exc}") from exc

    filename = f"bhaktidhara_{datetime.now(timezone.utc).strftime('%Y%m%d_%H%M%S')}.db"
    await log_admin_action("download_database", filename)
    return FileResponse(
        tmp_path,
        media_type="application/x-sqlite3",
        filename=filename,
        background=BackgroundTask(lambda: Path(tmp_path).unlink(missing_ok=True)),
    )


# ── Push notifications ───────────────────────────────────────────────────────

PUSH_ROUTES = {"", "aarti", "deity", "panchang", "jaap", "horoscope", "bhajan", "mandir"}
PUSH_AUDIENCES = {"all", "vip", "free", "dormant", "user"}


def _parse_iso_utc(value: str) -> datetime:
    dt = datetime.fromisoformat(value.strip().replace("Z", "+00:00"))
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def _next_daily_run(scheduled_at: Optional[str]) -> str:
    now = datetime.now(timezone.utc)
    base = _parse_iso_utc(scheduled_at) if scheduled_at else now
    # The dispatcher can fire slightly before the stored time (SQLite compares whole seconds),
    # so anything due within the next minute counts as today's run.
    while base <= now + timedelta(minutes=1):
        base += timedelta(days=1)
    return base.isoformat()


async def dispatch_push_campaign(campaign_id: int, allow_statuses: tuple = ("scheduled",)) -> Dict[str, Any]:
    """Sends one campaign now. Returns the delivery result."""
    if not await claim_push_campaign(campaign_id, allow_statuses):
        return {"skipped": True}
    c = await get_push_campaign(campaign_id)
    next_run = _next_daily_run(c.get("scheduled_at")) if c.get("repeat") == "daily" else None
    try:
        if c["audience"] in ("user", "dormant"):
            tokens = await get_push_tokens_for(
                c["audience"], c["locale"], c["platform"], c["target_device_id"], c["dormant_days"]
            )
            result = await send_to_tokens(c, tokens)
            await delete_push_tokens(result["invalid_tokens"])
            reach = result["success"]
        else:
            target = build_topic_target(c["audience"], c["locale"], c["platform"])
            result = await send_to_topic_target(c, target)
            reach = await estimate_push_reach(c["audience"], c["locale"], c["platform"]) if result["success"] else 0
    except PushNotConfigured as e:
        result, reach = {"success": 0, "failure": 1, "error": str(e), "invalid_tokens": []}, 0
    except Exception as e:
        logger.exception("Push campaign %s failed", campaign_id)
        result, reach = {"success": 0, "failure": 1, "error": str(e), "invalid_tokens": []}, 0

    await record_push_result(campaign_id, result["success"], result["failure"], result["error"], next_run, reach)
    logger.info("Push campaign %s: %s ok, %s failed", campaign_id, result["success"], result["failure"])
    return {
        "success": result["success"],
        "failure": result["failure"],
        "error": result["error"],
        "reach": reach,
        "removedInvalidTokens": len(result["invalid_tokens"]),
        "nextRun": next_run,
    }


async def run_due_push_campaigns():
    for campaign_id in await get_due_push_campaign_ids():
        await dispatch_push_campaign(campaign_id)


@app.get("/api/v1/admin/push/overview", dependencies=admin)
async def admin_push_overview():
    return {
        "status": push_status(),
        "stats": await get_push_stats(),
        "campaigns": await list_push_campaigns(),
    }


@app.post("/api/v1/admin/push/estimate", dependencies=admin)
async def admin_push_estimate(payload: PushTarget):
    reach = await estimate_push_reach(
        payload.audience, payload.locale, payload.platform, payload.deviceId.strip(), payload.dormantDays
    )
    target = (
        {"tokens": True} if payload.audience in ("user", "dormant")
        else build_topic_target(payload.audience, payload.locale, payload.platform)
    )
    return {"reach": reach, "target": target}


@app.post("/api/v1/admin/push/campaigns", dependencies=admin)
async def admin_push_create(payload: PushCampaignCreate):
    if not payload.title.strip() or not payload.body.strip():
        raise HTTPException(status_code=400, detail="Title and message are required")
    if payload.audience not in PUSH_AUDIENCES:
        raise HTTPException(status_code=400, detail="Unknown audience")
    if payload.route not in PUSH_ROUTES:
        raise HTTPException(status_code=400, detail="Unknown screen to open")
    if payload.audience == "user" and not payload.deviceId.strip():
        raise HTTPException(status_code=400, detail="Device ID is required for a single-user push")
    if payload.route == "aarti" and not payload.aartiId.strip():
        raise HTTPException(status_code=400, detail="Aarti ID is required to open an aarti")
    if payload.route == "deity" and not payload.deityKey.strip():
        raise HTTPException(status_code=400, detail="Deity key is required to open a deity list")
    if payload.repeat not in ("none", "daily"):
        raise HTTPException(status_code=400, detail="Repeat must be 'none' or 'daily'")
    sound = payload.sound.strip().lower()
    if sound not in PUSH_SOUNDS:
        raise HTTPException(status_code=400, detail="Unknown notification sound")

    now = datetime.now(timezone.utc)
    try:
        send_at = (_parse_iso_utc(payload.sendAt) if payload.sendAt else now).replace(microsecond=0)
    except ValueError:
        raise HTTPException(status_code=400, detail="Invalid schedule date")
    send_immediately = send_at <= now + timedelta(seconds=30)

    campaign_id = await create_push_campaign({
        "title": payload.title.strip()[:200],
        "body": payload.body.strip()[:1000],
        "image_url": payload.imageUrl.strip()[:500],
        "route": payload.route,
        "aarti_id": payload.aartiId.strip()[:120],
        "deity_key": payload.deityKey.strip()[:128],
        "sound": sound,
        "audience": payload.audience,
        "locale": payload.locale if payload.locale in ("mr", "hi", "en") else "",
        "platform": payload.platform if payload.platform in ("android", "ios") else "",
        "target_device_id": payload.deviceId.strip()[:64],
        "dormant_days": payload.dormantDays,
        "status": "scheduled",
        "scheduled_at": send_at.isoformat(),
        "repeat": payload.repeat,
    })
    await log_admin_action(
        "push_create",
        f"#{campaign_id} '{payload.title[:60]}' → {payload.audience}"
        f"{'/' + payload.locale if payload.locale else ''} {'now' if send_immediately else send_at.isoformat()}"
        f"{' daily' if payload.repeat == 'daily' else ''}",
    )
    if send_immediately:
        result = await dispatch_push_campaign(campaign_id)
        return {"id": campaign_id, "sent": True, **result}
    return {"id": campaign_id, "sent": False, "scheduledAt": send_at.isoformat()}


@app.post("/api/v1/admin/push/campaigns/{campaign_id}/send", dependencies=admin)
async def admin_push_send_now(campaign_id: int):
    campaign = await get_push_campaign(campaign_id)
    if not campaign:
        raise HTTPException(status_code=404, detail="Campaign not found")
    result = await dispatch_push_campaign(campaign_id, ("scheduled", "sent", "failed", "cancelled"))
    if result.get("skipped"):
        raise HTTPException(status_code=409, detail="Campaign is already being sent")
    await log_admin_action("push_send_now", f"#{campaign_id}")
    return result


@app.post("/api/v1/admin/push/campaigns/{campaign_id}/cancel", dependencies=admin)
async def admin_push_cancel(campaign_id: int):
    campaign = await get_push_campaign(campaign_id)
    if not campaign or campaign["status"] != "scheduled":
        raise HTTPException(status_code=400, detail="Only scheduled campaigns can be paused")
    await set_push_campaign_status(campaign_id, "cancelled")
    await log_admin_action("push_cancel", f"#{campaign_id}")
    return {"status": "cancelled"}


@app.post("/api/v1/admin/push/campaigns/{campaign_id}/resume", dependencies=admin)
async def admin_push_resume(campaign_id: int):
    campaign = await get_push_campaign(campaign_id)
    if not campaign or campaign["status"] != "cancelled":
        raise HTTPException(status_code=400, detail="Only paused campaigns can be resumed")
    next_run = _next_daily_run(campaign["scheduled_at"]) if campaign["repeat"] == "daily" else None
    await set_push_campaign_status(campaign_id, "scheduled", next_run)
    await log_admin_action("push_resume", f"#{campaign_id}")
    return {"status": "scheduled"}


@app.delete("/api/v1/admin/push/campaigns/{campaign_id}", dependencies=admin)
async def admin_push_delete(campaign_id: int):
    if not await delete_push_campaign(campaign_id):
        raise HTTPException(status_code=404, detail="Campaign not found")
    await log_admin_action("push_delete", f"#{campaign_id}")
    return {"status": "deleted"}


@app.post("/api/v1/admin/push/send-morning-horoscope", dependencies=admin)
async def admin_send_morning_horoscope():
    """Manually triggers the daily 6:00 AM IST Horoscope curiosity cliffhanger push immediately."""
    result = await send_daily_morning_horoscope_push()
    await log_admin_action("trigger_morning_push", f"Result: {result}")
    return {"status": "ok", "result": result}


@app.post("/api/v1/admin/push/check-uninstalls", dependencies=admin)
async def admin_check_uninstalls():
    """Runs the daily uninstall check immediately."""
    result = await run_uninstall_check_job()
    await log_admin_action("check_uninstalls", f"Result: {result}")
    return {"status": "ok", "result": result}

