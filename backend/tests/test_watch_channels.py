import asyncio
import sys
from pathlib import Path

import pytest
from fastapi import FastAPI, Header, HTTPException
from fastapi.testclient import TestClient

BACKEND_ROOT = Path(__file__).resolve().parents[1]
if str(BACKEND_ROOT) not in sys.path:
    sys.path.insert(0, str(BACKEND_ROOT))

import app.database as database
import app.greetings as gr
import app.watch as watch
import app.watch_channels as wc

ADMIN = {"X-Admin-Secret": "test-secret"}
OURS = "UC" + "a" * 22
OTHER = "UC" + "b" * 22


def _feed(ids, short=True, prefix="Ganpati aarti"):
    return [{"video_id": i, "title": f"{prefix} {n}", "published": f"2026-12-{10 + n:02d}T10:00:00+00:00",
             "short": short} for n, i in enumerate(ids)]


@pytest.fixture()
def env(tmp_path, monkeypatch):
    db_file = str(tmp_path / "watch.db")
    for mod in (database, watch, wc, gr):
        monkeypatch.setattr(mod, "DB_PATH", db_file)
    feeds = {}
    blocked = set()

    async def fake_feed(channel_id, deep=False):
        return feeds.get(channel_id, []), f"name-{channel_id[:4]}"

    async def fake_oembed(video_id):
        if video_id in blocked:
            raise ValueError("The owner of this video does not allow embedding")
        return {"title": f"fresh {video_id}", "channel": "x"}

    async def fake_resolve(text):
        cid = OURS if "ours" in text else OTHER
        return {"channel_id": cid, "title": "Ours" if cid == OURS else "Other", "avatar_url": "https://yt3/a.jpg", "handle": text}

    monkeypatch.setattr(wc, "fetch_feed", fake_feed)
    monkeypatch.setattr(watch, "youtube_oembed", fake_oembed)
    monkeypatch.setattr(wc, "resolve_channel", fake_resolve)

    async def require_admin(x_admin_secret: str = Header(None)):
        if x_admin_secret != "test-secret":
            raise HTTPException(status_code=401)

    asyncio.run(database.init_db())
    asyncio.run(watch.init_watch_db())
    app = FastAPI()
    app.include_router(watch.public_router)
    app.include_router(watch.build_admin_router(require_admin))
    app.include_router(wc.build_admin_router(require_admin))
    return TestClient(app), feeds, blocked


def _vid(n, c="A"):
    return f"{c}{n:010d}"


def test_trusted_channel_goes_live_and_review_waits(env):
    client, feeds, _ = env
    feeds[OURS] = _feed([_vid(1), _vid(2)])
    feeds[OTHER] = _feed([_vid(1, "B")]) + _feed([_vid(2, "B")], prefix="Cricket highlights")

    r = client.post("/api/v1/admin/watch/channels", json={"input": "@ours", "trusted": True}, headers=ADMIN)
    assert r.status_code == 200, r.text
    assert r.json()["added"]["live"] == 2
    r = client.post("/api/v1/admin/watch/channels", json={"input": "@other"}, headers=ADMIN)
    assert r.json()["added"] == {"live": 0, "pending": 1, "skipped": 1, "blocked": 0}

    feed = client.get("/api/v1/watch/videos?lang=mr").json()
    assert [v["youtubeId"] for v in feed["videos"]] == [_vid(2), _vid(1)]
    assert feed["videos"][0]["channelAvatar"] == "https://yt3/a.jpg"
    assert feed["videos"][0]["deity"] == "Lord Ganesha"
    assert feed["videos"][0]["vertical"] is True

    pending = client.get("/api/v1/admin/watch/videos?status=pending", headers=ADMIN).json()["videos"]
    assert len(pending) == 1
    client.patch(f"/api/v1/admin/watch/videos/{pending[0]['id']}", json={"status": "live"}, headers=ADMIN)
    ids = [v["youtubeId"] for v in client.get("/api/v1/watch/videos").json()["videos"]]
    assert _vid(1, "B") in ids and _vid(2, "B") not in ids


def test_feed_takes_turns_between_channels(env):
    client, feeds, _ = env
    feeds[OURS] = _feed([_vid(n) for n in range(1, 5)])
    feeds[OTHER] = _feed([_vid(n, "B") for n in range(1, 3)])
    client.post("/api/v1/admin/watch/channels", json={"input": "@ours", "trusted": True}, headers=ADMIN)
    client.post("/api/v1/admin/watch/channels", json={"input": "@other", "trusted": True}, headers=ADMIN)
    channels = [v["channelId"] for v in client.get("/api/v1/watch/videos").json()["videos"]]
    # Each channel's newest first, then the second newest of each, ...
    assert channels[:4] in ([OURS, OTHER, OURS, OTHER], [OTHER, OURS, OTHER, OURS])
    assert channels[4:] == [OURS, OURS]


def test_resync_adds_only_new_and_skips_non_embeddable(env):
    client, feeds, blocked = env
    feeds[OURS] = _feed([_vid(1)])
    cid = client.post("/api/v1/admin/watch/channels", json={"input": "@ours", "trusted": True}, headers=ADMIN).json()["channel"]["id"]
    feeds[OURS] = _feed([_vid(1), _vid(2), _vid(3)])
    blocked.add(_vid(3))
    r = client.post(f"/api/v1/admin/watch/channels/{cid}/sync", headers=ADMIN).json()
    assert r["added"] == {"live": 1, "pending": 0, "skipped": 0, "blocked": 1}
    ids = {v["youtubeId"] for v in client.get("/api/v1/watch/videos").json()["videos"]}
    assert ids == {_vid(1), _vid(2)}


def test_format_filter_and_switching_a_channel_off(env):
    client, feeds, _ = env
    feeds[OURS] = _feed([_vid(1)], short=True) + _feed([_vid(2)], short=False)
    cid = client.post("/api/v1/admin/watch/channels", json={"input": "@ours", "trusted": True}, headers=ADMIN).json()["channel"]["id"]
    shorts = client.get("/api/v1/watch/videos?format=short").json()["videos"]
    longs = client.get("/api/v1/watch/videos?format=long").json()["videos"]
    assert [v["youtubeId"] for v in shorts] == [_vid(1)]
    assert [v["youtubeId"] for v in longs] == [_vid(2)]
    client.patch(f"/api/v1/admin/watch/channels/{cid}", json={"active": False}, headers=ADMIN)
    assert client.get("/api/v1/watch/videos").json()["videos"] == []
    assert client.get("/api/v1/watch/videos").json()["deities"] == []


def test_delete_channel_removes_its_videos(env):
    client, feeds, _ = env
    feeds[OURS] = _feed([_vid(1), _vid(2)])
    cid = client.post("/api/v1/admin/watch/channels", json={"input": "@ours", "trusted": True}, headers=ADMIN).json()["channel"]["id"]
    r = client.delete(f"/api/v1/admin/watch/channels/{cid}", headers=ADMIN).json()
    assert r["videosRemoved"] == 2
    assert client.get("/api/v1/admin/watch/channels", headers=ADMIN).json()["channels"] == []


def test_recheck_hides_videos_gone_private(env):
    client, feeds, blocked = env
    feeds[OURS] = _feed([_vid(1), _vid(2)])
    client.post("/api/v1/admin/watch/channels", json={"input": "@ours", "trusted": True}, headers=ADMIN)
    import aiosqlite

    async def age():
        async with aiosqlite.connect(watch.DB_PATH) as db:
            await db.execute("UPDATE watch_videos SET checked_at = '2026-01-01T00:00:00+00:00'")
            await db.commit()
    asyncio.run(age())
    blocked.add(_vid(1))
    assert asyncio.run(wc.recheck_stale_videos()) == 2
    vids = client.get("/api/v1/watch/videos").json()["videos"]
    assert [v["youtubeId"] for v in vids] == [_vid(2)]
    assert vids[0]["title"] == f"fresh {_vid(2)}"


def test_admin_routes_need_the_secret(env):
    client, _, _ = env
    assert client.get("/api/v1/admin/watch/channels").status_code == 401


@pytest.mark.parametrize("title,deity", [
    ("सुखकर्ता दुःखहर्ता | Ganpati Aarti", "Lord Ganesha"),
    ("Hanuman Chalisa fast", "Lord Hanuman"),
    ("Om Namah Shivaya dhun", "Lord Shiva"),
    ("श्री गजानन महाराज आरती", "Gajanan Maharaj"),
    ("सीताराम जपता | Ram Bhajan", "Lord Rama"),
    ("Programme schedule", ""),
])
def test_guess_deity(title, deity):
    assert wc.guess_deity(title) == deity


def test_is_devotional():
    assert wc.is_devotional("Morning bhajan")
    assert wc.is_devotional("गणपती बाप्पा मोरया")
    assert not wc.is_devotional("Cricket highlights")
    assert not wc.is_devotional("Japan travel vlog")
    # Epic and story channels rarely name a deity in the title.
    assert wc.is_devotional("5 Pandav vs 100 Kaurav | Mahabharat Part 6 #shorts")
    assert wc.is_devotional("Jab AAG bhi HAAR gayi Prahlad vs Holika #narasimha#part4")
    assert wc.is_devotional("Who Was Bhishma Before He Was Born?")
    assert wc.is_devotional("Even the Gods Shook When Yama Raised His Staff")
    for title in ("Godzilla trailer", "Holiday in Goa", "Devil may cry", "Yamaha R15 review",
                  "गुस्सा पल भर का #lifelessons #relationship"):
        assert not wc.is_devotional(title), title


def test_sync_all_checks_every_switched_on_channel(env):
    client, feeds, _ = env
    feeds[OURS] = _feed([_vid(1)])
    client.post("/api/v1/admin/watch/channels", json={"input": "@ours", "trusted": True}, headers=ADMIN)
    feeds[OURS] = _feed([_vid(1), _vid(2)])
    r = client.post("/api/v1/admin/watch/channels/sync-all", headers=ADMIN).json()
    assert r["channels"] == 1 and r["live"] == 1


def test_filter_skips_come_back_when_the_word_list_accepts_them(env, monkeypatch):
    client, feeds, _ = env
    feeds[OTHER] = _feed([_vid(1, "B"), _vid(2, "B")], prefix="Kritimukh story")
    client.post("/api/v1/admin/watch/channels", json={"input": "@other"}, headers=ADMIN)
    skipped = client.get("/api/v1/admin/watch/videos?status=skipped", headers=ADMIN).json()["videos"]
    assert len(skipped) == 2
    # The admin skips one by hand: that choice must stick.
    by_hand = skipped[0]["id"]
    client.patch(f"/api/v1/admin/watch/videos/{by_hand}", json={"status": "skipped"}, headers=ADMIN)

    monkeypatch.setattr(wc, "STORY_STEMS", wc.STORY_STEMS + ["kritimukh"])
    ch = client.get("/api/v1/admin/watch/channels", headers=ADMIN).json()["channels"][0]
    r = client.post(f"/api/v1/admin/watch/channels/{ch['id']}/sync", headers=ADMIN).json()
    assert r["added"]["pending"] == 1
    pending = client.get("/api/v1/admin/watch/videos?status=pending", headers=ADMIN).json()["videos"]
    assert [v["id"] for v in pending] == [skipped[1]["id"]]
    # "Approve anyway" on a skipped video puts it in the app.
    client.patch(f"/api/v1/admin/watch/videos/{by_hand}", json={"status": "live"}, headers=ADMIN)
    ids = [v["youtubeId"] for v in client.get("/api/v1/watch/videos").json()["videos"]]
    assert skipped[0]["youtubeId"] in ids


def test_guess_topic():
    from app.watch_channels import guess_topic

    assert guess_topic("Ganpati Aarti | Sukhkarta Dukhharta") == "aarti"
    assert guess_topic("ॐ नमः शिवाय जप 108") == "mantra"
    assert guess_topic("Hanuman Chalisa fast") == "bhajan"
    assert guess_topic("विठ्ठल अभंग") == "bhajan"
    assert guess_topic("Vikram Betal Story Part 3") == "katha"
    assert guess_topic("Karna's Kavach - Mahabharat") == "katha"
    assert guess_topic("Shiva-Shakti, Episode 16. A dancing beggar") == "katha"
    assert guess_topic("श्रीकृष्ण लीला भाग 3") == "katha"
    assert guess_topic("Krishna Leela") == "katha"
    assert guess_topic("Ganesh ji #shorts") == ""
    assert guess_topic("Articles of faith") == ""  # "arti" only as a whole word


def test_newest_first_topics_and_search(env):
    client, feeds, _ = env
    feeds[OURS] = (_feed([_vid(1)], prefix="Ganpati aarti") + _feed([_vid(2)], prefix="Vikram Betal story")
                   + _feed([_vid(3)], prefix="Om namah shivaya mantra"))
    for n, e in enumerate(feeds[OURS]):
        e["published"] = f"2026-12-{10 + n:02d}T10:00:00+00:00"
    feeds[OTHER] = _feed([_vid(1, "B")], prefix="Hanuman bhajan")
    feeds[OTHER][0]["published"] = "2026-12-11T12:00:00+00:00"
    client.post("/api/v1/admin/watch/channels", json={"input": "@ours", "trusted": True}, headers=ADMIN)
    client.post("/api/v1/admin/watch/channels", json={"input": "@other", "trusted": True}, headers=ADMIN)

    feed = client.get("/api/v1/watch/videos?order=new").json()
    assert [v["youtubeId"] for v in feed["videos"]] == [_vid(3), _vid(1, "B"), _vid(2), _vid(1)]
    assert {t["topic"]: t["count"] for t in feed["topics"]} == {"aarti": 1, "katha": 1, "mantra": 1, "bhajan": 1}
    assert feed["videos"][0]["topic"] == "mantra"

    katha = client.get("/api/v1/watch/videos?topic=katha").json()["videos"]
    assert [v["youtubeId"] for v in katha] == [_vid(2)]
    found = client.get("/api/v1/watch/videos", params={"q": "vikram"}).json()["videos"]
    assert [v["youtubeId"] for v in found] == [_vid(2)]
    assert client.get("/api/v1/watch/videos", params={"q": "100%"}).json()["videos"] == []

    # A new title is sorted again.
    vid = katha[0]["id"]
    client.patch(f"/api/v1/admin/watch/videos/{vid}", json={"titleMr": "गणपती आरती", "titleHi": "", "titleEn": ""}, headers=ADMIN)
    assert [v["id"] for v in client.get("/api/v1/watch/videos?topic=aarti").json()["videos"]].count(vid) == 1


def test_guess_topic_part_is_not_luck():
    from app.watch_channels import guess_topic

    assert guess_topic("सौभाग्य लक्ष्मी") == ""
    assert guess_topic("रामायण भाग 2") == "katha"


def test_in_app_likes(env):
    client, feeds, _ = env
    feeds[OURS] = _feed([_vid(1)])
    client.post("/api/v1/admin/watch/channels", json={"input": "@ours", "trusted": True}, headers=ADMIN)
    vid = client.get("/api/v1/watch/videos").json()["videos"][0]
    assert vid["likes"] == 0
    assert client.post(f"/api/v1/watch/videos/{vid['id']}/like", json={"liked": True}).json() == {"likes": 1}
    assert client.post(f"/api/v1/watch/videos/{vid['id']}/like", json={"liked": True}).json() == {"likes": 2}
    assert client.post(f"/api/v1/watch/videos/{vid['id']}/like", json={"liked": False}).json() == {"likes": 1}
    assert client.get("/api/v1/watch/videos").json()["videos"][0]["likes"] == 1
    assert client.post("/api/v1/watch/videos/99999/like", json={"liked": True}).status_code == 404


def test_blocked_videos_are_counted_and_come_back_when_embedding_is_allowed(env, monkeypatch):
    client, feeds, blocked = env
    feeds[OURS] = _feed([_vid(1), _vid(2)])
    blocked.add(_vid(2))
    client.post("/api/v1/admin/watch/channels", json={"input": "@ours", "trusted": True}, headers=ADMIN)
    ch = client.get("/api/v1/admin/watch/channels", headers=ADMIN).json()["channels"][0]
    assert (ch["live"], ch["blocked"]) == (1, 1)

    # Not a week yet: left alone.
    blocked.discard(_vid(2))
    assert asyncio.run(wc.recheck_blocked()) == 0
    # A week later the owner has switched embedding back on.
    monkeypatch.setattr(wc, "BLOCKED_RECHECK_AFTER", wc.timedelta(seconds=-1))
    assert asyncio.run(wc.recheck_blocked()) == 1
    ids = {v["youtubeId"] for v in client.get("/api/v1/watch/videos").json()["videos"]}
    assert ids == {_vid(1), _vid(2)}


def test_one_channels_videos(env):
    client, feeds, _ = env
    feeds[OURS] = _feed([_vid(1), _vid(2)])
    feeds[OTHER] = _feed([_vid(1, "B")])
    client.post("/api/v1/admin/watch/channels", json={"input": "@ours", "trusted": True}, headers=ADMIN)
    client.post("/api/v1/admin/watch/channels", json={"input": "@other", "trusted": True}, headers=ADMIN)
    ids = [v["youtubeId"] for v in client.get(f"/api/v1/watch/videos?order=new&channel={OURS}").json()["videos"]]
    assert ids == [_vid(2), _vid(1)]


def test_search_finds_a_channel_by_name_without_spaces_or_by_handle(env, monkeypatch):
    client, feeds, _ = env
    feeds[OURS] = _feed([_vid(1), _vid(2)])
    feeds[OTHER] = _feed([_vid(1, "B")])
    client.post("/api/v1/admin/watch/channels", json={"input": "@ours", "trusted": True}, headers=ADMIN)
    client.post("/api/v1/admin/watch/channels", json={"input": "@other", "trusted": True}, headers=ADMIN)
    # Name the channel "Jivan Rang" with handle JivanRang_1905.
    import sqlite3
    with sqlite3.connect(wc.DB_PATH) as db:
        db.execute("UPDATE watch_videos SET channel = 'Jivan Rang' WHERE channel_id = ?", (OURS,))
        db.execute("UPDATE watch_channels SET handle = 'JivanRang_1905' WHERE channel_id = ?", (OURS,))

    def found(q):
        return {v["youtubeId"] for v in client.get("/api/v1/watch/videos", params={"q": q}).json()["videos"]}

    ours = {_vid(1), _vid(2)}
    assert found("jivan rang") == ours
    assert found("JIVANRANG") == ours
    assert found("jivanrang_19") == ours
    assert found("rang aarti") == ours  # words still match across title and channel
    assert found("rangjivan") == set()


def _xml(entries):
    """A YouTube feed: (id, published, short)."""
    body = "".join(
        f"<entry><yt:videoId>{i}</yt:videoId><title>Ganpati aarti {i}</title><published>{p}</published>"
        f"<link rel='alternate' href='https://www.youtube.com/{'shorts/' if s else 'watch?v='}{i}'/></entry>"
        for i, p, s in entries)
    return ("<feed xmlns='http://www.w3.org/2005/Atom' xmlns:yt='http://www.youtube.com/xml/schemas/2015'>"
            f"<author><name>Ours</name></author>{body}</feed>")


def test_fetch_feed_reads_short_and_long_feeds_and_the_api_history(monkeypatch):
    import httpx
    tail = OURS[2:]
    v = {n: _vid(n) for n in range(1, 8)}
    seen = []

    def answer(request: httpx.Request) -> httpx.Response:
        seen.append(request)
        q = dict(request.url.params)
        if request.url.host == "www.youtube.com":
            feeds = {
                ("channel_id", OURS): [(v[1], "2026-12-10", False), (v[2], "2026-12-11", False)],
                ("playlist_id", "UUSH" + tail): [(v[2], "2026-12-11", False), (v[3], "2026-12-09", False)],
                ("playlist_id", "UULF" + tail): [(v[1], "2026-12-10", False), (v[4], "2026-12-08", False)],
            }
            key = next(((k, val) for k, val in q.items() if k in ("channel_id", "playlist_id")), None)
            return httpx.Response(200, text=_xml(feeds[key])) if key in feeds else httpx.Response(404)
        # The Data API: two pages of short videos, no long playlist.
        if q["playlistId"] == "UULF" + tail:
            return httpx.Response(404)
        item = lambda i, p: {"contentDetails": {"videoId": i, "videoPublishedAt": p}, "snippet": {"title": f"old {i}"}}
        if q.get("pageToken") == "2":
            return httpx.Response(200, json={"items": [item(v[6], "2026-11-01"),
                                                       {"contentDetails": {"videoId": v[7]}, "snippet": {"title": "Private video"}}]})
        return httpx.Response(200, json={"items": [item(v[3], "2026-12-09"), item(v[5], "2026-11-20")], "nextPageToken": "2"})

    real = httpx.AsyncClient
    monkeypatch.setattr(wc.httpx, "AsyncClient", lambda **kw: real(transport=httpx.MockTransport(answer), **kw))

    entries, name = asyncio.run(wc.fetch_feed(OURS))
    assert name == "Ours"
    assert [(e["video_id"], e["short"]) for e in entries] == [
        (v[2], True), (v[1], False), (v[3], True), (v[4], False)]
    assert not any(r.url.host == "www.googleapis.com" for r in seen)  # no key: feeds only

    monkeypatch.setenv("YOUTUBE_API_KEY", "test-key")
    entries, _ = asyncio.run(wc.fetch_feed(OURS, deep=True))
    assert [e["video_id"] for e in entries] == [v[2], v[1], v[3], v[4], v[5], v[6]]
    assert {e["video_id"]: e["short"] for e in entries}[v[6]] is True
    api = [r for r in seen if r.url.host == "www.googleapis.com"]
    assert api and all(r.headers["X-Goog-Api-Key"] == "test-key" and "test-key" not in str(r.url) for r in api)


def test_marathi_and_folk_deities_count_as_devotional():
    for title in [
        "Top 06 झाली नजर काळूबाई घेवा पदर | Zali Nazar Kalubai Gheva Padar",
        "Top 06 Nesali Pitambar Jari | Ambabaichi Gaani",
        "TOP 06 सावर अंबाबाई पैठणीचा घोळ | Superhit Ambabai Bhaktigeete",
        "Ram ram liye ja !! Ram ji status video",
        "तुझपे ही टिकती है हमरी नजरिया !! #radhakrishna",
        "aai ekavira mauli | ekvira aai vedio",
        "shiri kulswami sidhnath Bhojling Prasanna",
        "ram aaye hai song vedio| aayodhya vedio",
    ]:
        assert wc.is_devotional(title), title
    for title in ["Golmaal 3 | Netflix India", "clear data in jobforge app", "Ramesh ki kahani",
                  "haldi kunku tayari | decoration ideas", "santa claus is coming"]:
        assert not wc.is_devotional(title), title


def test_sitar_and_vedang_are_not_devotional():
    assert not wc.is_devotional("How he fell in love with sitar")
    assert not wc.is_devotional("If you like Vedang Raina")
    assert wc.is_devotional("Sita swayamvar")
    assert wc.is_devotional("The four Vedas explained")


def test_names_inside_hashtags_count_but_short_ones_do_not():
    for title in ["Bhola Nache | Official Music Video | #meremahadev #hansrajraghuwanshi",
                  "Chhat mahaparva #andrast #ytshorts #chhathpuja", "Happy Goverdhan #ytshorts",
                  "Shyam pyare #ytshorts #love", "AR Rahman Song | #mahadevstatus #status"]:
        assert wc.is_devotional(title), title
    for title in ["#ytshorts #status #song #nature #love", "#heenaprajapati", "Follow me on #instagram",
                  "MAA TUJHE SALAM #independenceday", "Tu kya jane | #lyrics #status #lovesong"]:
        assert not wc.is_devotional(title), title
