import asyncio
import os
import tempfile
from datetime import datetime, timedelta, timezone

os.environ.setdefault("DB_PATH", os.path.join(tempfile.mkdtemp(), "wednesday_push_test.db"))

from fastapi.testclient import TestClient  # noqa: E402

from app import database, main  # noqa: E402
from app.cron import (  # noqa: E402
    GANESHA_DEITY_KEY,
    GANESHA_WEDNESDAY_MESSAGES,
    GANESHA_WEDNESDAY_PUSH_AT_UTC,
    GANESHA_WEDNESDAY_ROUTE,
    GANESHA_WEDNESDAY_SOUND,
    ganesha_wednesday_due,
)
from app.push_service import (  # noqa: E402
    ANDROID_CHANNEL_ID,
    MANDIR_CHANNEL_ID,
    MANDIR_SOUND,
    _build_message,
    campaign_uses_mandir_bell,
)


def _run(coro):
    return asyncio.run(coro)


def test_ganesha_wednesday_push_is_only_due_on_9_dec_2026():
    ist = timezone(timedelta(hours=5, minutes=30))
    assert ganesha_wednesday_due(datetime(2026, 12, 9, 7, 0, tzinfo=ist))
    assert not ganesha_wednesday_due(datetime(2026, 12, 8, 23, 0, tzinfo=ist))
    assert not ganesha_wednesday_due(datetime(2026, 12, 10, 7, 0, tzinfo=ist))


def test_ganesha_wednesday_messages_and_defaults():
    locales = [message["locale"] for message in GANESHA_WEDNESDAY_MESSAGES]
    assert locales == ["mr", "hi", "en"]
    titles = {m["locale"]: m["title"] for m in GANESHA_WEDNESDAY_MESSAGES}
    assert "बुधवार" in titles["mr"] and "गणेश" in titles["mr"]
    assert "बुधवार" in titles["hi"] and "गणेश" in titles["hi"]
    assert "Wednesday" in titles["en"] and "Ganesh" in titles["en"]
    assert len({m["body"] for m in GANESHA_WEDNESDAY_MESSAGES}) == 3
    assert GANESHA_DEITY_KEY == "Lord Ganesha"
    assert GANESHA_WEDNESDAY_ROUTE == "mandir"
    assert GANESHA_WEDNESDAY_SOUND == "default"
    assert GANESHA_WEDNESDAY_PUSH_AT_UTC == "2026-12-09T01:30:00+00:00"


def test_mandir_push_can_disable_bell_sound():
    no_bell = _build_message(
        {
            "id": 999,
            "title": "Test",
            "body": "Body",
            "route": "mandir",
            "sound": "default",
        },
        {"topic": "all"},
    )
    assert not campaign_uses_mandir_bell({"route": "mandir", "sound": "default"})
    assert no_bell["data"]["route"] == "mandir"
    assert no_bell["android"]["notification"]["channel_id"] == ANDROID_CHANNEL_ID
    assert no_bell["android"]["notification"]["sound"] == "default"
    assert no_bell["apns"]["payload"]["aps"]["sound"] == "default"

    with_bell_default = _build_message(
        {
            "id": 1000,
            "title": "Test",
            "body": "Body",
            "route": "mandir",
            "sound": "",
        },
        {"topic": "all"},
    )
    assert campaign_uses_mandir_bell({"route": "mandir", "sound": ""})
    assert with_bell_default["android"]["notification"]["channel_id"] == MANDIR_CHANNEL_ID
    assert with_bell_default["android"]["notification"]["sound"] == MANDIR_SOUND


def test_admin_push_api_schedules_mandir_without_bell():
    tmp_db = os.path.join(tempfile.mkdtemp(), "push_api.db")
    orig_db = database.DB_PATH
    database.DB_PATH = tmp_db
    try:
        _run(database.init_db())
        client = TestClient(main.app)
        headers = {"X-Admin-Secret": main.ADMIN_SECRET}

        bad = client.post(
            "/api/v1/admin/push/campaigns",
            headers=headers,
            json={
                "title": "Bad sound",
                "body": "Body",
                "route": "mandir",
                "sound": "chime",
                "sendAt": GANESHA_WEDNESDAY_PUSH_AT_UTC,
            },
        )
        assert bad.status_code == 400

        msg = GANESHA_WEDNESDAY_MESSAGES[0]
        resp = client.post(
            "/api/v1/admin/push/campaigns",
            headers=headers,
            json={
                "title": msg["title"],
                "body": msg["body"],
                "route": GANESHA_WEDNESDAY_ROUTE,
                "deityKey": GANESHA_DEITY_KEY,
                "sound": GANESHA_WEDNESDAY_SOUND,
                "audience": "all",
                "locale": msg["locale"],
                "sendAt": GANESHA_WEDNESDAY_PUSH_AT_UTC,
                "repeat": "none",
            },
        )
        assert resp.status_code == 200
        body = resp.json()
        assert body["sent"] is False
        assert body["scheduledAt"] == GANESHA_WEDNESDAY_PUSH_AT_UTC

        campaign = _run(database.get_push_campaign(body["id"]))
        assert campaign is not None
        assert campaign["route"] == "mandir"
        assert campaign["sound"] == "default"
        assert campaign["status"] == "scheduled"
        assert campaign["scheduled_at"] == GANESHA_WEDNESDAY_PUSH_AT_UTC

        fcm = _build_message(campaign, {"topic": "lang_mr"})
        assert fcm["data"]["route"] == "mandir"
        assert fcm["android"]["notification"]["channel_id"] == ANDROID_CHANNEL_ID
        assert fcm["android"]["notification"]["sound"] == "default"
    finally:
        database.DB_PATH = orig_db
