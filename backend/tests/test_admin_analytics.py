import asyncio
import os
import tempfile
from datetime import datetime, timedelta, timezone

os.environ["DB_PATH"] = os.path.join(tempfile.mkdtemp(), "admin_test.db")

from fastapi.testclient import TestClient  # noqa: E402

from app import database, main  # noqa: E402


def run(coro):
    return asyncio.get_event_loop().run_until_complete(coro)


def setup_module(_):
    asyncio.set_event_loop(asyncio.new_event_loop())
    run(database.init_db())
    run(database.record_device_ping(
        device_id="dev-paid-1",
        platform="android",
        app_version="1.0.4",
        locale="mr",
        is_vip=True,
        user_name="Aarav Joshi",
        city="Pune",
        state="Maharashtra",
        country="India",
        device_model="Pixel 8",
        os_version="Android 15",
    ))
    run(database.record_device_ping(
        device_id="dev-free-1",
        platform="ios",
        app_version="1.0.4",
        locale="hi",
        is_vip=False,
        user_name="Meera Sharma",
        city="Jaipur",
        state="Rajasthan",
        country="India",
        device_model="iPhone 15",
        os_version="iOS 18",
    ))
    run(database.record_subscription(
        device_id="dev-paid-1",
        product_id="bhaktidhara_annual_399",
        purchase_token="tok-annual-1",
        order_id="GPA.1001",
        platform="android",
        is_trial=False,
    ))
    run(database.record_subscription(
        device_id="dev-free-1",
        product_id="bhaktidhara_monthly_51",
        purchase_token="tok-trial-1",
        order_id="GPA.1002",
        platform="ios",
        is_trial=True,
    ))
    now = datetime.now(timezone.utc).isoformat()
    run(database.record_events("dev-paid-1", [
        {"name": "paywall_view", "props": {"item": "subscription_sheet"}, "ts": now},
        {"name": "plan_select", "props": {"item": "bhaktidhara_annual_399"}, "ts": now},
        {"name": "subscribe_tap", "props": {"item": "bhaktidhara_annual_399"}, "ts": now},
        {"name": "subscription_purchase_start", "props": {"item": "bhaktidhara_annual_399"}, "ts": now},
        {"name": "aarti_open", "props": {"item": "ganpati_sukhakarta"}, "ts": now},
        {"name": "jaap_mala_complete", "props": {"item": "om_namah_shivaya"}, "ts": now},
        {"name": "mandir_ritual", "props": {"item": "Lord Shiva", "ritual": "diya"}, "ts": now},
        {"name": "mandir_ritual", "props": {"item": "Lord Shiva", "ritual": "jalabhishek"}, "ts": now},
        {"name": "mandir_ritual", "props": {"item": "Lord Ganesha", "ritual": "dugdhabhishek"}, "ts": now},
    ]))


def test_admin_overview_includes_lifecycle_heatmap_and_mrr():
    client = TestClient(main.app)
    headers = {"X-Admin-Secret": main.ADMIN_SECRET}

    resp = client.get("/api/v1/admin/overview?days=30", headers=headers)
    assert resp.status_code == 200
    data = resp.json()

    assert data["kpis"]["total_installs"] == 2
    assert data["kpis"]["active_paid_subs"] == 1
    assert data["kpis"]["active_trial_subs"] == 1
    assert data["kpis"]["active_revenue_inr"] == 399
    assert data["kpis"]["mrr_inr"] > 0
    assert "lifecycle" in data
    assert len(data["weekday_hourly"]) == 7
    assert len(data["weekday_hourly"][0]) == 24
    assert "device_models" in data["breakdowns"]
    assert "Pixel 8" in data["breakdowns"]["device_models"]
    assert len(data["insights"]) >= 1


def test_admin_revenue_endpoint():
    client = TestClient(main.app)
    headers = {"X-Admin-Secret": main.ADMIN_SECRET}

    resp = client.get("/api/v1/admin/revenue?days=30", headers=headers)
    assert resp.status_code == 200
    data = resp.json()

    assert data["kpis"]["paid_subscriptions"] == 1
    assert data["kpis"]["trial_subscriptions"] == 1
    assert data["kpis"]["active_revenue_inr"] == 399
    assert 390 <= data["kpis"]["arr_inr"] <= 405
    assert data["funnel"]["paywall_views"] == 1
    assert data["funnel"]["activations"] >= 1
    assert len(data["by_plan"]) == 4
    assert len(data["subscriptions"]) == 2


def test_admin_trends_and_retention_endpoints():
    client = TestClient(main.app)
    headers = {"X-Admin-Secret": main.ADMIN_SECRET}

    tr = client.get("/api/v1/admin/trends?days=30", headers=headers)
    assert tr.status_code == 200
    tr_data = tr.json()
    assert tr_data["summary"]["malas_curr"] >= 1
    assert len(tr_data["feature_momentum"]) >= 1
    assert len(tr_data["content"]["aartis"]) >= 1

    rt = client.get("/api/v1/admin/retention?weeks=4", headers=headers)
    assert rt.status_code == 200
    rt_data = rt.json()
    assert len(rt_data["curve"]) == 5
    assert "1 day" in rt_data["active_days_buckets"]


def test_user_detail_includes_subscriptions_and_dashboard_html():
    client = TestClient(main.app)
    headers = {"X-Admin-Secret": main.ADMIN_SECRET}

    u = client.get("/api/v1/admin/users/dev-paid-1", headers=headers)
    assert u.status_code == 200
    u_data = u.json()
    assert len(u_data["subscriptions"]) == 1
    assert u_data["rituals"]["diya"] == 1
    assert u_data["rituals"]["jalabhishek"] == 1
    assert u_data["rituals"]["dugdhabhishek"] == 1

    eng = client.get("/api/v1/admin/engagement?days=30", headers=headers)
    assert eng.status_code == 200
    eng_data = eng.json()
    by_ritual = {r["ritual"]: r for r in eng_data["rituals"]}
    assert by_ritual["jalabhishek"]["count"] == 1
    assert by_ritual["jalabhishek"]["topDeity"] == "Lord Shiva"
    assert by_ritual["dugdhabhishek"]["topDeity"] == "Lord Ganesha"
    assert any(
        r["ritual"] == "jalabhishek" and r["userName"] == "Aarav Joshi"
        for r in eng_data["recentRituals"]
    )

    html = client.get("/admin")
    assert html.status_code == 200
    assert "view-revenue" in html.text
    assert "view-trends" in html.text
    assert "notify-eta-input" in html.text
    assert "en-rituals-table" in html.text
    assert "dr-rituals" in html.text
    assert "jalabhishek" in html.text


def test_deity_request_two_stage_ack_and_live_notify():
    client = TestClient(main.app)
    headers = {"X-Admin-Secret": main.ADMIN_SECRET}

    req_resp = client.post(
        "/api/v1/deity-request",
        data={"deviceId": "dev-paid-1", "deityName": "मोरखडी Siddheshwar", "lang": "mr", "source": "aarti_search"},
    )
    assert req_resp.status_code == 200

    list_resp = client.get("/api/v1/admin/deity-requests?days=30", headers=headers)
    assert list_resp.status_code == 200
    items = list_resp.json()["requests"]
    target = next(r for r in items if r["deityName"] == "मोरखडी Siddheshwar")
    assert target["acked"] is False
    assert target["notified"] is False

    # Stage 1: Acknowledge with ETA
    ack_resp = client.post(
        f"/api/v1/admin/deity-requests/{target['id']}/notify",
        headers=headers,
        json={
            "title": "🙏 मोरखडी Siddheshwar — विनंती मिळाली!",
            "body": "आम्ही २४ तास मध्ये तुमची आरती अपडेट करत आहोत.",
            "stage": "ack",
            "eta": "24 hours",
            "route": "",
        },
    )
    assert ack_resp.status_code == 200
    assert ack_resp.json()["stage"] == "ack"
    assert ack_resp.json()["eta"] == "24 hours"

    after_ack = next(
        r for r in client.get("/api/v1/admin/deity-requests?days=30", headers=headers).json()["requests"]
        if r["id"] == target["id"]
    )
    assert after_ack["acked"] is True
    assert after_ack["ackEta"] == "24 hours"
    assert after_ack["notified"] is False

    # Verify in-app inbox message was created
    inbox = client.get("/api/v1/notifications?deviceId=dev-paid-1").json()["notifications"]
    assert any("मोरखडी Siddheshwar" in n["title"] for n in inbox)

    # Stage 2: Notify when live
    live_resp = client.post(
        f"/api/v1/admin/deity-requests/{target['id']}/notify",
        headers=headers,
        json={
            "title": "मोरखडी Siddheshwar जोडली गेली आहे!",
            "body": "आत्ताच पाहा.",
            "stage": "live",
            "route": "deity",
            "deityKey": "Siddheshwar",
        },
    )
    assert live_resp.status_code == 200
    assert live_resp.json()["stage"] == "live"

    after_live = next(
        r for r in client.get("/api/v1/admin/deity-requests?days=30", headers=headers).json()["requests"]
        if r["id"] == target["id"]
    )
    assert after_live["acked"] is True
    assert after_live["notified"] is True


def test_activity_heatmap_lifecycle_retained_30d_and_never_missed():
    import aiosqlite

    async def seed():
        today_ist = (datetime.now(timezone.utc) + database.IST_OFFSET).date()

        def ist_ts(days_ago: int) -> str:
            # 10:00 AM IST converted to UTC ISO so date(ts, '+330 minutes') == today_ist - days_ago
            dt_ist = datetime.combine(today_ist - timedelta(days=days_ago), datetime.min.time()) + timedelta(hours=10)
            return (dt_ist - database.IST_OFFSET).replace(tzinfo=timezone.utc).isoformat()

        async with aiosqlite.connect(database.DB_PATH) as db:
            # 1. Cooling 8-30d BUT uninstalled -> excluded from at_risk/lifecycle, counted in uninstalled
            await db.execute(
                "INSERT INTO devices (device_id, platform, app_version, locale, first_seen, last_seen, uninstalled_at, ping_count) "
                "VALUES (?, 'android', '1.0.4', 'hi', ?, ?, ?, 2)",
                ("dev-risk-uninst", ist_ts(20), ist_ts(15), ist_ts(2)),
            )
            await db.execute("INSERT INTO daily_active (date_str, device_id, sessions) VALUES (?, ?, 1)", ((today_ist - timedelta(days=20)).isoformat(), "dev-risk-uninst"))
            await db.execute("INSERT INTO daily_active (date_str, device_id, sessions) VALUES (?, ?, 1)", ((today_ist - timedelta(days=15)).isoformat(), "dev-risk-uninst"))

            # 2. 40d inactive AND uninstalled -> excluded from Dormant 30d+ and 30+d retained
            await db.execute(
                "INSERT INTO devices (device_id, platform, app_version, locale, first_seen, last_seen, uninstalled_at, ping_count) "
                "VALUES (?, 'android', '1.0.4', 'mr', ?, ?, ?, 2)",
                ("dev-dormant-uninst", ist_ts(45), ist_ts(40), ist_ts(5)),
            )
            await db.execute("INSERT INTO daily_active (date_str, device_id, sessions) VALUES (?, ?, 1)", ((today_ist - timedelta(days=45)).isoformat(), "dev-dormant-uninst"))
            await db.execute("INSERT INTO daily_active (date_str, device_id, sessions) VALUES (?, ?, 1)", ((today_ist - timedelta(days=40)).isoformat(), "dev-dormant-uninst"))

            # 2b. 40d inactive and NOT uninstalled -> counted in Dormant 30d+
            await db.execute(
                "INSERT INTO devices (device_id, platform, app_version, locale, first_seen, last_seen, ping_count) "
                "VALUES (?, 'android', '1.0.4', 'mr', ?, ?, 2)",
                ("dev-dormant-installed", ist_ts(45), ist_ts(40)),
            )
            await db.execute("INSERT INTO daily_active (date_str, device_id, sessions) VALUES (?, ?, 1)", ((today_ist - timedelta(days=45)).isoformat(), "dev-dormant-installed"))
            await db.execute("INSERT INTO daily_active (date_str, device_id, sessions) VALUES (?, ?, 1)", ((today_ist - timedelta(days=40)).isoformat(), "dev-dormant-installed"))

            # 3. 30+d retained (installed 35d ago, active 10d ago -> eligible + retained + at_risk)
            await db.execute(
                "INSERT INTO devices (device_id, platform, app_version, locale, first_seen, last_seen, ping_count) "
                "VALUES (?, 'android', '1.0.4', 'mr', ?, ?, 3)",
                ("dev-30d-retained", ist_ts(35), ist_ts(10)),
            )
            await db.execute("INSERT INTO daily_active (date_str, device_id, sessions) VALUES (?, ?, 1)", ((today_ist - timedelta(days=35)).isoformat(), "dev-30d-retained"))
            await db.execute("INSERT INTO daily_active (date_str, device_id, sessions) VALUES (?, ?, 1)", ((today_ist - timedelta(days=10)).isoformat(), "dev-30d-retained"))

            # 4. Never missed multi-day (installed 3d ago, active every single day 3,2,1,0)
            await db.execute(
                "INSERT INTO devices (device_id, platform, app_version, locale, first_seen, last_seen, ping_count) "
                "VALUES (?, 'ios', '1.0.4', 'en', ?, ?, 4)",
                ("dev-never-missed", ist_ts(3), ist_ts(0)),
            )
            for d_ago in range(4):
                await db.execute("INSERT INTO daily_active (date_str, device_id, sessions) VALUES (?, ?, 1)", ((today_ist - timedelta(days=d_ago)).isoformat(), "dev-never-missed"))

            # 5. Installed 3d ago but missed yesterday (3,2,0 -> NOT never_missed)
            await db.execute(
                "INSERT INTO devices (device_id, platform, app_version, locale, first_seen, last_seen, ping_count) "
                "VALUES (?, 'android', '1.0.4', 'hi', ?, ?, 3)",
                ("dev-missed-one", ist_ts(3), ist_ts(0)),
            )
            for d_ago in (3, 2, 0):
                await db.execute("INSERT INTO daily_active (date_str, device_id, sessions) VALUES (?, ?, 1)", ((today_ist - timedelta(days=d_ago)).isoformat(), "dev-missed-one"))
            await db.commit()

    run(seed())
    client = TestClient(main.app)
    headers = {"X-Admin-Secret": main.ADMIN_SECRET}

    ov = client.get("/api/v1/admin/overview?days=30", headers=headers).json()
    k = ov["kpis"]
    lc = ov["lifecycle"]
    assert k["at_risk_8_30d"] == 1  # dev-30d-retained only (excludes dev-risk-uninst)
    assert k["dormant_30d"] == 1    # dev-dormant-installed only (excludes dev-dormant-uninst)
    assert lc["dormant_30d"] == 1
    assert lc["uninstalled"] == 2
    assert (
        lc["new_7d"] + lc["returning_active"] + lc["at_risk"] + lc["dormant_30d"] + lc["uninstalled"]
        == k["total_installs"]
    )
    assert k["eligible_30d_plus"] == 3  # dev-dormant-uninst + dev-dormant-installed + dev-30d-retained
    assert k["retained_30d_plus"] == 1  # dev-30d-retained only
    assert k["never_missed_multi_day"] == 1  # dev-never-missed only
    assert k["never_missed_since_install"] == 3  # dev-paid-1, dev-free-1, dev-never-missed

    assert {u["deviceId"] for u in client.get("/api/v1/admin/users?status=at_risk", headers=headers).json()["users"]} == {"dev-30d-retained"}
    assert {u["deviceId"] for u in client.get("/api/v1/admin/users?status=dormant", headers=headers).json()["users"]} == {"dev-dormant-installed"}
    assert {u["deviceId"] for u in client.get("/api/v1/admin/users?status=retained_30d", headers=headers).json()["users"]} == {"dev-30d-retained"}
    assert {u["deviceId"] for u in client.get("/api/v1/admin/users?status=never_missed", headers=headers).json()["users"]} == {"dev-paid-1", "dev-free-1", "dev-never-missed"}

    nm_detail = client.get("/api/v1/admin/users/dev-never-missed", headers=headers).json()
    assert nm_detail["activity"]["status"] == "active"
    assert nm_detail["activity"]["currentStreak"] == 4
    assert nm_detail["activity"]["neverMissedSinceInstall"] is True

    ret_detail = client.get("/api/v1/admin/users/dev-30d-retained", headers=headers).json()
    assert ret_detail["activity"]["status"] == "at_risk"
    assert ret_detail["activity"]["retained30dPlus"] is True
    assert ret_detail["activity"]["completed30d"] is True

    html = client.get("/admin").text
    assert "30+d Remaining Active" in html
    assert "Never Missed App Open" in html
    assert "retained_30d" in html
    assert "never_missed" in html


def test_record_events_clamps_future_client_clock_skew():
    now_before = datetime.now(timezone.utc)
    future_ts = (now_before + timedelta(hours=10)).isoformat()
    run(database.record_events("dev-paid-1", [
        {"name": "aarti_open", "props": {"item": "future_skew_test"}, "ts": future_ts},
    ]))
    now_after = datetime.now(timezone.utc)

    client = TestClient(main.app)
    detail = client.get(
        "/api/v1/admin/users/dev-paid-1",
        headers={"X-Admin-Secret": main.ADMIN_SECRET},
    ).json()
    ev = next(e for e in detail["events"] if e["item"] == "future_skew_test")
    stored_dt = datetime.fromisoformat(ev["at"].replace("Z", "+00:00"))
    assert stored_dt <= now_after + timedelta(seconds=5)
    assert stored_dt >= now_before - timedelta(seconds=5)


def test_home_search_telemetry_and_admin_analytics():
    client = TestClient(main.app)
    headers = {"X-Admin-Secret": main.ADMIN_SECRET}

    for payload in [
        {
            "deviceId": "dev-paid-1",
            "query": "  Shiva   Aarti ",
            "resultsCount": 14,
            "granthCount": 1,
            "locale": "en",
            "source": "typed",
        },
        {
            "deviceId": "dev-free-1",
            "query": "shiva aarti",
            "resultsCount": 14,
            "granthCount": 1,
            "locale": "hi",
            "source": "submit",
        },
        {
            "deviceId": "dev-free-1",
            "query": "Narsingh Chalisa",
            "resultsCount": 0,
            "granthCount": 0,
            "locale": "hi",
            "source": "typed",
        },
        {
            "deviceId": "dev-paid-1",
            "query": "narsingh chalisa",
            "resultsCount": 0,
            "granthCount": 0,
            "locale": "en",
            "source": "voice",
        },
    ]:
        resp = client.post("/api/v1/telemetry/search", json=payload)
        assert resp.status_code == 200
        assert resp.json()["status"] == "ok"

    res = client.get("/api/v1/admin/searches?days=30", headers=headers)
    assert res.status_code == 200
    data = res.json()

    assert data["kpis"]["total_searches"] == 4
    assert data["kpis"]["unique_users"] == 2
    assert data["kpis"]["zero_result_searches"] == 2
    assert data["kpis"]["zero_result_rate_pct"] == 50.0
    assert data["kpis"]["unique_queries"] == 2

    assert len(data["missing"]) == 1
    assert data["missing"][0]["query"].lower() == "narsingh chalisa"
    assert data["missing"][0]["count"] == 2
    assert data["missing"][0]["users"] == 2

    top_by_norm = {r["query"].lower(): r for r in data["top"]}
    assert top_by_norm["shiva aarti"]["count"] == 2
    assert top_by_norm["shiva aarti"]["avgResults"] == 15.0
    assert top_by_norm["narsingh chalisa"]["zeroCount"] == 2

    assert data["recent"][0]["source"] == "voice"
    assert data["recent"][0]["totalResults"] == 0

    eng = client.get("/api/v1/admin/engagement?days=30&event=home_search", headers=headers)
    assert eng.status_code == 200
    eng_data = eng.json()
    assert any(f["name"] == "home_search" and f["count"] == 4 for f in eng_data["features"])
    assert any(it["event"] == "home_search" for it in eng_data["items"])

    html = client.get("/admin").text
    assert "/api/v1/admin/searches" in html
    assert "Unmatched Searches" in html


def test_uninstall_timestamp_survives_reinstall():
    import aiosqlite

    device_id = "dev-reinstall-1"

    def ping():
        run(database.record_device_ping(
            device_id=device_id,
            platform="android",
            app_version="1.0.4",
            locale="mr",
            is_vip=False,
            user_name="Reinstall Devotee",
            city="Nashik",
            state="Maharashtra",
            country="India",
        ))

    async def fetch():
        async with aiosqlite.connect(database.DB_PATH) as db:
            db.row_factory = aiosqlite.Row
            async with db.execute("SELECT * FROM devices WHERE device_id = ?", (device_id,)) as cur:
                return await cur.fetchone()

    ping()
    run(database.save_push_token(device_id, "tok-reinstall-1", True, "android"))
    run(database.delete_push_tokens(["tok-reinstall-1"]))

    gone = run(fetch())
    assert gone["uninstalled_at"]
    assert gone["last_uninstalled_at"] == gone["uninstalled_at"]
    assert (gone["reinstall_count"] or 0) == 0
    first_stamp = gone["uninstalled_at"]

    ping()
    back = run(fetch())
    assert back["uninstalled_at"] == ""
    assert back["last_uninstalled_at"] == first_stamp
    assert back["reinstalled_at"]
    assert back["reinstall_count"] == 1

    ping()
    again = run(fetch())
    assert again["reinstall_count"] == 1
    assert again["last_uninstalled_at"] == first_stamp
    assert again["reinstalled_at"] == back["reinstalled_at"]

    client = TestClient(main.app)
    headers = {"X-Admin-Secret": main.ADMIN_SECRET}
    listed = client.get(
        "/api/v1/admin/users?status=reinstalled&search=dev-reinstall-1", headers=headers
    ).json()
    match = [u for u in listed["users"] if u["deviceId"] == device_id]
    assert len(match) == 1
    assert match[0]["lastUninstalledAt"] == first_stamp
    assert match[0]["uninstalledAt"] == ""
    assert match[0]["reinstallCount"] == 1

    still = client.get(
        "/api/v1/admin/users?status=uninstalled&search=dev-reinstall-1", headers=headers
    ).json()
    assert all(u["deviceId"] != device_id for u in still["users"])

    detail = client.get(f"/api/v1/admin/users/{device_id}", headers=headers).json()
    assert any(e["name"] == "app_reinstall" and e["props"]["uninstalledAt"] == first_stamp for e in detail["events"])

    run(database.save_push_token(device_id, "tok-reinstall-2", True, "android"))
    run(database.delete_push_tokens(["tok-reinstall-2"]))
    left = run(fetch())
    assert left["uninstalled_at"]
    assert left["last_uninstalled_at"] == left["uninstalled_at"]
    assert left["last_uninstalled_at"] != first_stamp
    assert left["reinstall_count"] == 1
    assert left["reinstalled_at"] == back["reinstalled_at"]

    ping()
    returned = run(fetch())
    assert returned["uninstalled_at"] == ""
    assert returned["reinstall_count"] == 2
    assert returned["last_uninstalled_at"] == left["uninstalled_at"]
    run(database.delete_user(device_id))
