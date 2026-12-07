import asyncio
import json
import os
import sqlite3
import tempfile
from datetime import timedelta
from pathlib import Path

import pytest

_TMP = tempfile.mkdtemp()
os.environ.setdefault("DB_PATH", os.path.join(_TMP, "rights_test.db"))
os.environ["RIGHTS_PRIVATE_DIR"] = os.path.join(_TMP, "private")
os.environ.pop("RIGHTS_ALERT_WEBHOOK_URL", None)
os.environ.pop("RIGHTS_ALERT_EMAIL_TO", None)

from fastapi.testclient import TestClient  # noqa: E402

from app import database, main, remote_catalog  # noqa: E402
from app.rights import auth, cases, dry_run, inventory, pii, policy, router, schema, service, store, textnorm  # noqa: E402

REPO = Path(__file__).resolve().parents[2]
ADMIN = {"X-Admin-Secret": main.ADMIN_SECRET}

SHIV = ["जय शिव ओंकारा, ओम जय शिव ओंकारा।\nब्रह्मा विष्णु सदाशिव, अर्द्धांगी धारा॥",
        "एकानन चतुरानन पंचानन राजे।\nहंसासन गरूड़ासन वृषवाहन साजे॥"]
SHIV_ROMAN = ["Jai Shiv Omkara, Om Jai Shiv Omkara.", "Ekanan Chaturanan Panchanan Raje."]
OTHER = ["ॐ जय जगदीश हरे, स्वामी जय जगदीश हरे।\nभक्त जनों के संकट, क्षण में दूर करे॥"]


def lyrics(stanzas, roman=None):
    roman = roman or [""] * len(stanzas)
    return [{"startTimeMs": i * 1000, "devanagari": s, "transliteration": r} for i, (s, r) in enumerate(zip(stanzas, roman))]


def aarti(aid, stanzas, roman=None, video="dQw4w9WgXcQ", title="Shiv Aarti"):
    return {"id": aid, "title": title, "deity": "Lord Shiva", "youtubeVideoId": video, "lyrics": lyrics(stanzas, roman)}


def page(pid, stanzas, roman=None, video="dQw4w9WgXcQ", surface="app", title="Shiv Aarti"):
    texts = [inventory.TextBlock("original", "hi", list(stanzas))]
    if roman:
        texts.append(inventory.TextBlock("roman", "latn", list(roman), linked_to="original"))
    return inventory.Page(page_id=pid, song_id=pid.split(":", 1)[1], surface=surface, page_type="song",
                          origin="bundled", title=title, youtube_video_id=video or "", texts=texts)


@pytest.fixture
def conn(tmp_path):
    c = store.connect(tmp_path / "unit.db")
    schema.apply_up(c)
    yield c
    c.close()


def staff(c, role, name=None):
    sid, token = auth.create_staff(c, name=name or role, email=f"{role}@example.org", role=role, created_by="test")
    return auth.get_staff(c, sid), token


def run(coro):
    return asyncio.get_event_loop().run_until_complete(coro)


# ── Text identity ───────────────────────────────────────────────────────────

def test_grouping_uses_only_unicode_and_whitespace_normalisation():
    base = textnorm.content_hash(SHIV)
    spaced = ["  जय शिव ओंकारा,\u00a0ओम जय शिव ओंकारा।\r\n\n", "ब्रह्मा विष्णु सदाशिव, अर्द्धांगी धारा॥\tएकानन चतुरानन पंचानन राजे।\nहंसासन गरूड़ासन वृषवाहन साजे॥"]
    assert textnorm.content_hash(spaced) == base
    # NFC: decomposed nukta (ड + ़) equals the precomposed form after normalisation.
    assert textnorm.content_hash(["गरूड़ासन"]) == textnorm.content_hash(["गरूड\u093cासन"])
    # Any change in wording, punctuation or verse order is a different version.
    assert textnorm.content_hash([SHIV[0].replace("ओंकारा", "ओमकारा"), SHIV[1]]) != base
    assert textnorm.content_hash([SHIV[0].replace("।", ""), SHIV[1]]) != base
    assert textnorm.content_hash([SHIV[1], SHIV[0]]) != base


def test_fingerprint_vectors_shared_with_dart():
    vectors = json.loads((REPO / "test/fixtures/lyric_fingerprint_vectors.json").read_text(encoding="utf-8"))
    for v in vectors:
        assert textnorm.page_digest(v["stanzas"]) == v["pageDigest"]
        assert textnorm.canonical_text(v["stanzas"]) == v["canonical"]
    assert vectors[0]["pageDigest"] == vectors[1]["pageDigest"]


def test_duplicates_never_merged_by_title_deity_or_video():
    pages = [
        page("song:a", SHIV, title="Shiv Aarti"),
        page("song:b", ["  " + SHIV[0], SHIV[1] + " "], title="Completely different title"),
        page("song:c", OTHER, title="Shiv Aarti"),  # same title + same video, different text
        page("song:d", [SHIV[0].replace("।", ","), SHIV[1]], title="Shiv Aarti"),
        page("song:e", SHIV + ["कर्पूर गौरं करुणावतारं, संसार सारं भुजगेन्द्रहारम्।"]),
    ]
    inv = inventory.build_inventory(pages, [], [])
    versions = inv.versions()
    by_page = {p.page_id: p.text("original").version_id for p in pages}
    assert by_page["song:a"] == by_page["song:b"]
    assert len({by_page[k] for k in ("song:a", "song:c", "song:d", "song:e")}) == 4
    assert len(versions[by_page["song:a"]]["pages"]) == 2
    flags = textnorm.similarity_flags([(vid, v["canonical"]) for vid, v in versions.items()])
    reasons = {(f["versionA"], f["versionB"]): f["reason"] for f in flags}
    assert reasons.get((by_page["song:a"], by_page["song:e"])) == "second_may_add_verses_to_first"
    assert any(r == "same_words_different_punctuation_or_numbering" for r in reasons.values())
    assert not any(by_page["song:c"] in pair for pair in reasons)


# ── Migration and zero records ──────────────────────────────────────────────

def test_zero_record_migration_is_reversible_and_marks_everything_unreviewed(tmp_path):
    db = tmp_path / "mig.db"
    c = sqlite3.connect(db)
    c.execute("CREATE TABLE remote_aartis (id TEXT PRIMARY KEY, payload_json TEXT, enabled INTEGER, sort_order INTEGER, updated_at TEXT)")
    c.execute("INSERT INTO remote_aartis VALUES ('r1', ?, 1, 0, 'x')", (json.dumps(aarti("r1", SHIV, SHIV_ROMAN)),))
    c.commit()
    assert schema.apply_up(c) is True
    assert schema.apply_up(c) is False
    c.row_factory = sqlite3.Row
    store.index_pages(c, inventory.load_remote_pages_from_db(db), "remote")
    c.commit()
    assert c.execute("SELECT COUNT(*) FROM rights_decisions").fetchone()[0] == 0
    assert c.execute("SELECT COUNT(*) FROM rights_text_versions WHERE publication_state='published' AND baseline=1").fetchone()[0] == 2
    state = store.load_policy_state(c)
    ref = store.indexed_page_refs(c)[0]
    res = policy.evaluate_page(ref, state, policy.Context(now=store.utc_now()))
    assert res["texts"]["original"] == {"versionId": ref.texts[0][1], "shown": True, "reason": None, "wouldWithhold": "unreviewed"}
    assert res["video"] == "available"

    backup = schema.apply_down(c, tmp_path / "bk")
    names = {r[0] for r in c.execute("SELECT name FROM sqlite_master WHERE type='table'")}
    assert not any(n.startswith("rights_") for n in names)
    assert c.execute("SELECT COUNT(*) FROM remote_aartis").fetchone()[0] == 1
    assert "rights_text_versions" in json.loads(backup.read_text())
    assert schema.main(["down", "--db", str(db)]) == 2  # refuses without confirmation
    c.close()


def test_dry_run_is_read_only_and_writes_private_csv(tmp_path):
    bundled = tmp_path / "bundled.json"
    bundled.write_text(json.dumps({"pages": [
        {"pageId": "song:a", "songId": "a", "pageType": "song", "title": "A", "youtubeVideoId": "dQw4w9WgXcQ",
         "texts": [{"role": "original", "stanzas": SHIV}, {"role": "roman", "stanzas": SHIV_ROMAN, "linkedTo": "original"}]},
        {"pageId": "song:b", "songId": "b", "pageType": "song", "title": "B", "youtubeVideoId": "",
         "texts": [{"role": "original", "stanzas": SHIV}]},
        {"pageId": "video-song:v", "songId": "v", "pageType": "video_song", "youtubeVideoId": "aaaaaaaaaaa", "texts": []},
    ]}, ensure_ascii=False))
    db = tmp_path / "ro.db"
    sqlite3.connect(db).close()
    before = db.read_bytes()
    report = dry_run.run(bundled_path=bundled, db_path=db, static_dir=REPO / "backend/app/static",
                         out_dir=tmp_path / "out", label="TEST SAMPLE")
    assert db.read_bytes() == before
    t, i = report["totals"], report["ifReviewWereRequiredToday"]
    assert report["label"] == "TEST SAMPLE"
    assert t["songPages"] == 3 + 3  # 3 bundled + 3 web lyric pages
    assert i["wouldLoseLyricsIfReviewRequired"] == 5 and i["ofThoseStillHaveVideoEmbed"] == 1
    assert report["exactDuplicates"]["versionsUsedOnMultiplePages"] == 1
    rows = (tmp_path / "out/rights_review_queue.csv").read_text(encoding="utf-8").splitlines()
    assert rows[0].startswith("priority,version_id") and ",2,song:a|song:b," in rows[1]
    assert oct((tmp_path / "out/rights_review_queue.csv").stat().st_mode)[-3:] == "600"


# ── Decisions, licences, expiry ─────────────────────────────────────────────

def _indexed(c, pages, origin="bundled"):
    store.index_pages(c, pages, origin)
    return {p.page_id: p.text("original").version_id for p in pages}


def test_permission_is_never_inferred(conn):
    vids = _indexed(conn, [page("song:a", SHIV)])
    reviewer, _ = staff(conn, "rights_reviewer")
    for kind in ("traditional_label", "devotional_title", "ai_answer", "youtube_embed"):
        with pytest.raises(service.RightsError, match="cannot be inferred"):
            service.record_decision(conn, reviewer, version_id=vids["song:a"], status="public_domain", evidence_kind=kind,
                                    evidence_summary="It is a traditional aarti everyone sings", attestation=True,
                                    permitted_uses=["display"], territories=["*"], source_reference="x")
    with pytest.raises(service.RightsError, match="does not rely"):
        service.record_decision(conn, reviewer, version_id=vids["song:a"], status="public_domain",
                                evidence_kind="public_domain_research", evidence_summary="Author died 1680, edition of 1905 reviewed",
                                source_reference="Edition X p.12", permitted_uses=["display"], territories=["*"])


def test_changed_verse_needs_fresh_review_and_new_text_is_not_published(conn):
    vids = _indexed(conn, [page("song:r1", SHIV)], origin="remote")
    reviewer, _ = staff(conn, "rights_reviewer")
    service.record_decision(conn, reviewer, version_id=vids["song:r1"], status="owned", evidence_kind="ownership_record",
                            evidence_summary="Written in-house by our editor, assignment on file", evidence_ref="HR-2026-14",
                            permitted_uses=["display", "search"], territories=["*"], attestation=True)
    edited = [SHIV[0], SHIV[1].replace("राजे", "विराजे")]
    stats = service.index_remote_payload(conn, aarti("r1", edited))
    assert len(stats["pendingVersions"]) == 1 and stats["pendingVersions"][0] != vids["song:r1"]
    body, _ = service.filter_catalog_body(conn, {"aartis": [aarti("r1", edited)]})
    item = body["aartis"][0]
    assert item["lyrics"] == [] and item["lyricsWithheld"] and item["lyricsStatus"] == "pending_review"
    assert item["youtubeVideoId"] == "dQw4w9WgXcQ"
    # Text the server has never seen (bypassing the API) is also held back.
    body2, _ = service.filter_catalog_body(conn, {"aartis": [aarti("r9", OTHER)]})
    assert body2["aartis"][0]["lyricsStatus"] == "pending_review"
    new_vid = stats["pendingVersions"][0]
    service.record_decision(conn, reviewer, version_id=new_vid, status="owned", evidence_kind="ownership_record",
                            evidence_summary="Edit by our editor, assignment on file", evidence_ref="HR-2026-15",
                            permitted_uses=["display"], territories=["*"], attestation=True)
    body3, _ = service.filter_catalog_body(conn, {"aartis": [aarti("r1", edited)]})
    assert body3["aartis"][0]["lyrics"]


def test_release_check_blocks_new_bundled_text_until_approved(tmp_path):
    from app.rights import release_check

    db = tmp_path / "rel.db"
    c = store.connect(db)
    schema.apply_up(c)
    edited = [SHIV[0], SHIV[1].replace("राजे", "विराजे")]
    assert release_check.check(c, [page("song:a", SHIV)]) is None  # no baseline yet
    _indexed(c, [page("song:a", SHIV), page("song:b", OTHER)])
    c.commit()
    assert release_check.check(c, [page("song:a", SHIV), page("song:b", OTHER)]) == {}

    next_build = [page("song:a", edited), page("song:b", OTHER), page("song:n", edited)]
    blocking = release_check.check(c, next_build)
    assert list(blocking.values())[0]["reason"] == "new_or_edited_text"
    assert sorted(list(blocking.values())[0]["pages"]) == ["song:a", "song:n"]

    reviewer, _ = staff(c, "rights_reviewer")
    store.index_pages(c, next_build, "bundled")
    vid = next(iter(blocking))
    assert release_check.check(c, next_build)[vid]["reason"] == "pending_review"
    service.record_decision(c, reviewer, version_id=vid, status="owned", evidence_kind="ownership_record",
                            evidence_summary="Revised by our editor, assignment on file", evidence_ref="HR-2026-20",
                            permitted_uses=["display"], territories=["*"], attestation=True)
    c.commit()
    assert release_check.check(c, next_build) == {}
    c.close()

    bundled = tmp_path / "next.json"
    bundled.write_text(json.dumps({"pages": [
        {"pageId": "song:x", "songId": "x", "pageType": "song", "texts": [{"role": "original", "stanzas": ["नया पद"]}]},
    ]}, ensure_ascii=False))
    before = db.read_bytes()
    assert release_check.main(["--bundled", str(bundled), "--db", str(db)]) == 1
    assert db.read_bytes() == before


def test_licence_must_name_each_version_and_expiry_withholds(conn):
    vids = _indexed(conn, [page("song:a", SHIV), page("song:b", OTHER)])
    admin, _ = staff(conn, "rights_admin")
    now = store.utc_now()
    lic = service.create_licence(conn, admin, reference="LIC-1", licensor="Publisher Pvt Ltd",
                                 agreement_summary="Display of listed lyrics in the app", evidence_ref="drive://contracts/lic-1.pdf",
                                 territories=["IN"], permitted_uses=["display", "search"],
                                 expires_at=store.iso(now + timedelta(days=1)))["licenceId"]
    with pytest.raises(service.RightsError, match="clause"):
        service.add_licence_version(conn, admin, licence_id=lic, version_id=vids["song:a"], agreement_clause="")
    service.add_licence_version(conn, admin, licence_id=lic, version_id=vids["song:a"], agreement_clause="Schedule 1, item 3: Jai Shiv Omkara")
    with pytest.raises(service.RightsError, match="does not explicitly cover"):
        service.record_decision(conn, admin, version_id=vids["song:b"], status="licensed", evidence_kind="licence_agreement",
                                evidence_summary="Covered by LIC-1 schedule", licence_id=lic, permitted_uses=["display"],
                                territories=["IN"], attestation=True)
    with pytest.raises(service.RightsError, match="beyond the licence"):
        service.record_decision(conn, admin, version_id=vids["song:a"], status="licensed", evidence_kind="licence_agreement",
                                evidence_summary="Covered by LIC-1 schedule 1", licence_id=lic, permitted_uses=["display", "share"],
                                territories=["IN"], attestation=True)
    d = service.record_decision(conn, admin, version_id=vids["song:a"], status="licensed", evidence_kind="licence_agreement",
                                evidence_summary="Covered by LIC-1 schedule 1", licence_id=lic, permitted_uses=["display"],
                                territories=["IN"], attestation=True)
    assert d["expiresAt"] is not None  # capped at licence expiry
    state = store.load_policy_state(conn)
    ref = [r for r in store.indexed_page_refs(conn) if r.page_id == "song:a"][0]
    ok = policy.evaluate_page(ref, state, policy.Context(now=now, territory="IN", force_enforcement=True))
    assert ok["texts"]["original"]["shown"]
    abroad = policy.evaluate_page(ref, state, policy.Context(now=now, territory="US", force_enforcement=True))
    assert abroad["texts"]["original"]["reason"] == "out_of_scope_territory"
    later = policy.evaluate_page(ref, state, policy.Context(now=now + timedelta(days=2), territory="IN", force_enforcement=True))
    assert later["texts"]["original"] == {"versionId": vids["song:a"], "shown": False, "reason": "expired", "wouldWithhold": "expired"}
    other = [r for r in store.indexed_page_refs(conn) if r.page_id == "song:b"][0]
    assert policy.evaluate_page(other, state, policy.Context(now=now, territory="IN", force_enforcement=True))["texts"]["original"]["reason"] == "unreviewed"


# ── Pauses ──────────────────────────────────────────────────────────────────

def test_pausing_lyrics_hides_roman_and_keeps_video(conn):
    _indexed(conn, [page("song:a", SHIV, SHIV_ROMAN)])
    admin, _ = staff(conn, "rights_admin")
    prev = service.preview_pause(conn, admin, "page", "song:a", "lyrics")
    assert prev["pages"] == ["song:a"] and {t["role"] for t in prev["textsHidden"]} == {"original", "roman"}
    with pytest.raises(service.RightsError, match="reason"):
        service.create_pause(conn, admin, target_type="page", target="song:a", scope="lyrics", reason="x", confirm_token=prev["confirmToken"])
    service.create_pause(conn, admin, target_type="page", target="song:a", scope="lyrics",
                         reason="Claim from publisher, case pending", confirm_token=prev["confirmToken"])
    ref = store.indexed_page_refs(conn)[0]
    res = policy.evaluate_page(ref, store.load_policy_state(conn), policy.Context(now=store.utc_now()))
    assert not res["texts"]["original"]["shown"] and res["texts"]["original"]["reason"] == "paused"
    assert not res["texts"]["roman"]["shown"]
    assert res["video"] == "available" and res["page"] == "available"
    pol = service.content_policy(conn)
    assert pol["pausedPages"] == {"song:a": ["lyrics"]} and pol["pausedVideoIds"] == []
    row = conn.execute("SELECT * FROM rights_audit WHERE action = 'pause_created'").fetchone()
    assert "song:a" in row["detail_json"] and row["actor_label"].startswith("rights_admin")


def test_version_pause_covers_all_copies_and_spares_other_versions(conn):
    vids = _indexed(conn, [page("song:a", SHIV), page("song:b", SHIV, SHIV_ROMAN), page("song:c", OTHER)])
    admin, _ = staff(conn, "rights_admin")
    prev = service.preview_pause(conn, admin, "version", vids["song:a"], "lyrics")
    assert prev["pages"] == ["song:a", "song:b"]
    assert any(t["role"] == "roman" and t.get("linked") for t in prev["textsHidden"])
    service.create_pause(conn, admin, target_type="version", target=vids["song:a"], scope="lyrics",
                         reason="Disputed version, all copies", confirm_token=prev["confirmToken"])
    state = store.load_policy_state(conn)
    res = {r.page_id: policy.evaluate_page(r, state, policy.Context(now=store.utc_now())) for r in store.indexed_page_refs(conn)}
    assert not res["song:a"]["texts"]["original"]["shown"]
    assert not res["song:b"]["texts"]["roman"]["shown"]
    assert res["song:c"]["texts"]["original"]["shown"]
    pol = service.content_policy(conn)
    assert textnorm.page_digest(SHIV) in pol["pausedDigests"]
    assert textnorm.page_digest(OTHER) not in pol["pausedDigests"]


def test_pause_overrides_approval_and_enforcement(conn, monkeypatch):
    vids = _indexed(conn, [page("song:a", SHIV)])
    admin, _ = staff(conn, "rights_admin")
    service.record_decision(conn, admin, version_id=vids["song:a"], status="public_domain", evidence_kind="public_domain_research",
                            evidence_summary="Composition and this edition both pre-1900; editor identified",
                            source_reference="Edition 1891, p. 4", permitted_uses=list(policy.USES), territories=["*"], attestation=True)
    monkeypatch.setenv("RIGHTS_ALLOW_ENFORCEMENT", "1")
    tok = service.impact_preview(conn, admin, "app")["impactToken"]
    service.set_enforcement(conn, admin, surface="app", enabled=True, impact_token=tok, confirm_phrase="ENFORCE APP")
    assert textnorm.page_digest(SHIV) in service.content_policy(conn, territory="IN")["approved"]
    prev = service.preview_pause(conn, admin, "page", "song:a", "page")
    service.create_pause(conn, admin, target_type="page", target="song:a", scope="page", reason="Court order received",
                         confirm_token=prev["confirmToken"])
    res = policy.evaluate_page(store.indexed_page_refs(conn)[0], store.load_policy_state(conn), policy.Context(now=store.utc_now(), territory="IN"))
    assert res["page"] == "paused" and res["video"] == "paused" and not res["texts"]["original"]["shown"]


def test_restoration_needs_documented_review_and_closing_a_case_never_restores(conn):
    _indexed(conn, [page("song:a", SHIV)])
    admin, _ = staff(conn, "rights_admin")
    reviewer, _ = staff(conn, "rights_reviewer", name="Rev")
    case = cases.log_notice(conn, admin, {"channel": "email", "noticeType": "copyright_notice", "claimantName": "X",
                                          "claimantEmail": "x@example.org", "pageIds": ["song:a"]})
    prev = service.preview_pause(conn, admin, "page", "song:a", "lyrics")
    pause = service.create_pause(conn, admin, target_type="page", target="song:a", scope="lyrics",
                                 reason="Notice by email, see case", confirm_token=prev["confirmToken"], case_id=case["caseId"])
    cases.update_case(conn, admin, case["caseId"], {"status": "closed", "closureNote": "Withdrawn by claimant"})
    assert conn.execute("SELECT active FROM rights_pauses WHERE id = ?", (pause["pauseId"],)).fetchone()[0] == 1
    events = [e["event_type"] for e in conn.execute("SELECT event_type FROM rights_case_events WHERE case_id = ?", (case["caseId"],))]
    assert "pauses_remain_active" in events
    with pytest.raises(service.RightsError, match="documented review"):
        service.restore_pause(conn, admin, pause_id=pause["pauseId"], review_id=999)
    keep = service.record_restoration_review(conn, reviewer, pause_id=pause["pauseId"], findings="Claimant could not show ownership of this edition yet.",
                                             evidence_ref="case file", outcome="keep_paused")
    with pytest.raises(service.RightsError, match="stay paused"):
        service.restore_pause(conn, admin, pause_id=pause["pauseId"], review_id=keep["reviewId"])
    with pytest.raises(PermissionError):
        service.restore_pause(conn, reviewer, pause_id=pause["pauseId"], review_id=keep["reviewId"])
    ok = service.record_restoration_review(conn, reviewer, pause_id=pause["pauseId"],
                                           findings="Claimant withdrew in writing; our edition is from a 1902 printing.",
                                           evidence_ref="email 2026-12-05 + scan", outcome="restore")
    service.restore_pause(conn, admin, pause_id=pause["pauseId"], review_id=ok["reviewId"])
    assert not store.load_policy_state(conn).paused_pages


def test_enforcement_is_locked_until_unlocked_previewed_and_confirmed(conn, monkeypatch):
    admin, _ = staff(conn, "rights_admin")
    monkeypatch.delenv("RIGHTS_ALLOW_ENFORCEMENT", raising=False)
    with pytest.raises(service.RightsError, match="locked"):
        service.set_enforcement(conn, admin, surface="app", enabled=True)
    monkeypatch.setenv("RIGHTS_ALLOW_ENFORCEMENT", "1")
    with pytest.raises(service.RightsError, match="impact preview"):
        service.set_enforcement(conn, admin, surface="app", enabled=True, impact_token="nope", confirm_phrase="ENFORCE APP")
    tok = service.impact_preview(conn, admin, "app")["impactToken"]
    with pytest.raises(service.RightsError, match="Type ENFORCE APP"):
        service.set_enforcement(conn, admin, surface="app", enabled=True, impact_token=tok)
    assert store.get_setting(conn, "enforcement") == {"app": False, "web": False}
    service.set_enforcement(conn, admin, surface="app", enabled=True, impact_token=tok, confirm_phrase="ENFORCE APP")
    assert store.get_setting(conn, "enforcement")["app"] is True


def test_audit_log_is_append_only(conn):
    store.audit(conn, None, "t", "x")
    with pytest.raises(sqlite3.DatabaseError):
        conn.execute("DELETE FROM rights_audit")


# ── API: access control, complaints, publishing ─────────────────────────────

@pytest.fixture(scope="module")
def api(tmp_path_factory):
    db = tmp_path_factory.mktemp("api") / "api.db"
    old = (database.DB_PATH, remote_catalog.DB_PATH)
    database.DB_PATH = remote_catalog.DB_PATH = str(db)
    asyncio.set_event_loop(asyncio.new_event_loop())
    run(database.init_db())
    run(remote_catalog.upsert_remote_aarti(aarti("remote_shiv", SHIV, SHIV_ROMAN)))
    run(remote_catalog.upsert_remote_aarti(aarti("remote_other", OTHER, video="aaaaaaaaaaa", title="Jagdish")))
    run(router.init_rights())
    client = TestClient(main.app)
    tokens = {}
    for role in ("rights_admin", "rights_reviewer", "rights_viewer"):
        r = client.post("/api/v1/admin/rights/staff", headers=ADMIN, json={"name": role, "email": f"{role}@example.org", "role": role})
        assert r.status_code == 200, r.text
        tokens[role] = {"X-Rights-Token": r.json()["token"]}
    yield client, tokens, db
    database.DB_PATH, remote_catalog.DB_PATH = old


def test_unauthorised_access_is_refused(api):
    client, t, _ = api
    assert client.post("/api/v1/admin/rights/staff", json={"name": "x", "email": "x@y.z", "role": "rights_admin"}).status_code == 401
    assert client.get("/api/v1/admin/rights/cases").status_code == 401
    assert client.get("/api/v1/admin/rights/cases", headers={"X-Rights-Token": "rt_wrong"}).status_code == 401
    assert client.get("/api/v1/admin/rights/cases", headers=ADMIN).status_code == 401  # shared secret is not a person
    assert client.post("/api/v1/admin/rights/pauses/preview", headers=t["rights_viewer"],
                       json={"targetType": "page", "target": "song:remote_shiv", "scope": "lyrics"}).status_code == 403
    assert client.post("/api/v1/admin/rights/settings/enforcement", headers=t["rights_reviewer"],
                       json={"surface": "app", "enabled": False}).status_code == 403
    assert client.get("/api/v1/admin/rights/audit", headers=t["rights_viewer"]).status_code == 403
    assert client.get("/api/v1/admin/rights/search?q=Shiv", headers=t["rights_viewer"]).status_code == 200


def test_public_complaint_creates_private_case_but_removes_nothing(api):
    client, t, db = api
    cases.public_limiter.reset()
    before_catalog = client.get("/api/v1/catalog").json()
    before_policy = client.get("/api/v1/content-policy").json()
    report = {"pageId": "song:remote_shiv", "songId": "remote_shiv", "disputedMaterial": ["lyrics"],
              "materialDescription": "These are my lyrics from my 2019 album", "claimantName": "Asha Claimant",
              "claimantEmail": "asha@example.org", "relationship": "copyright_owner", "goodFaith": True, "accurate": True}
    r = client.post("/api/v1/rights/reports", json=report, headers={"X-Real-IP": "203.0.113.9"})
    assert r.status_code == 201, r.text
    assert r.json()["caseNumber"].startswith("BD-CR-")
    raw = sqlite3.connect(db).execute("SELECT claimant_enc, page_ids_json, urgent FROM rights_cases").fetchone()
    assert "asha@example.org" not in raw[0] and json.loads(raw[1]) == ["song:remote_shiv"] and raw[2] == 0
    alerts = sqlite3.connect(db).execute("SELECT message FROM rights_alerts").fetchall()
    assert alerts and all("asha" not in m[0].lower() for m in alerts)
    assert client.get("/api/v1/catalog").json() == before_catalog
    after_policy = client.get("/api/v1/content-policy").json()
    assert after_policy["pausedPages"] == before_policy["pausedPages"] == {}
    listing = client.get("/api/v1/admin/rights/cases", headers=t["rights_viewer"]).json()["cases"]
    case_id = listing[0]["id"]
    assert "claimant" not in listing[0]
    assert client.get(f"/api/v1/admin/rights/cases/{case_id}", headers=t["rights_viewer"]).json()["claimant"].startswith("hidden")
    assert client.get(f"/api/v1/admin/rights/cases/{case_id}", headers=t["rights_admin"]).json()["claimant"]["email"] == "asha@example.org"
    # Honeypot, validation and rate limit.
    assert client.post("/api/v1/rights/reports", json={**report, "website": "spam"}).status_code == 400
    assert client.post("/api/v1/rights/reports", json={**report, "claimantEmail": "nope"}).status_code == 400
    for _ in range(4):
        assert client.post("/api/v1/rights/reports", json=report, headers={"X-Real-IP": "203.0.113.9"}).status_code == 201
    assert client.post("/api/v1/rights/reports", json=report, headers={"X-Real-IP": "203.0.113.9"}).status_code == 429
    assert client.post("/api/v1/rights/reports", json=report, headers={"X-Real-IP": "198.51.100.7"}).status_code == 201
    urgent = client.post("/api/v1/rights/reports", json={**report, "isLegalNotice": True}, headers={"X-Real-IP": "198.51.100.8"})
    assert urgent.status_code == 201
    cases.public_limiter.reset()


def test_admin_logged_notice_flags_urgency_without_inventing_deadlines(api):
    client, t, db = api
    h = t["rights_admin"]
    r = client.post("/api/v1/admin/rights/cases", headers=h, json={"channel": "court", "noticeType": "court_order",
                                                                    "claimantName": "Court", "pageIds": ["song:remote_other"]})
    assert r.status_code == 200 and r.json()["urgent"] is True
    case = client.get(f"/api/v1/admin/rights/cases/{r.json()['caseId']}", headers=h).json()
    assert case["deadlineAt"] is None and case["versionIds"]
    bad = client.post("/api/v1/admin/rights/cases", headers=h, json={"channel": "google_play", "noticeType": "platform_notice",
                                                                      "deadlineAt": "2026-12-10T00:00:00+00:00"})
    assert bad.status_code == 400
    ok = client.post("/api/v1/admin/rights/cases", headers=h, json={"channel": "google_play", "noticeType": "platform_notice",
                                                                     "deadlineAt": store.iso(store.utc_now() + timedelta(hours=10)),
                                                                     "deadlineSource": "Play Console email: respond within 7 days"})
    assert ok.status_code == 200
    conn = store.connect(db)
    result = cases.run_reminders(conn)
    conn.commit()
    assert result["deadlineAlerts"] >= 1
    assert cases.run_reminders(conn)["deadlineAlerts"] == 0  # no repeat for the same stage
    conn.close()
    assert client.post(f"/api/v1/admin/rights/cases/{ok.json()['caseId']}/evidence", headers=t["rights_reviewer"],
                       files={"file": ("notice.txt", b"notice body", "text/plain")}).status_code == 200


def test_lyrics_pause_end_to_end_keeps_video_playable(api):
    client, t, _ = api
    h = t["rights_admin"]
    found = client.get("/api/v1/admin/rights/search?q=dQw4w9WgXcQ", headers=h).json()
    assert found["matchType"] == "youtube" and found["results"][0]["pageId"] == "song:remote_shiv"
    prev = client.post("/api/v1/admin/rights/pauses/preview", headers=h,
                       json={"targetType": "page", "target": "song:remote_shiv", "scope": "lyrics"}).json()
    assert prev["pages"] == ["song:remote_shiv"]
    downloaded = client.get("/api/v1/catalog")
    etag_before = downloaded.headers["etag"]
    saved = next(a for a in downloaded.json()["aartis"] if a["id"] == "remote_shiv")
    assert saved["lyrics"] and saved["lyrics"][0]["transliteration"] and saved["youtubeVideoId"] == "dQw4w9WgXcQ"
    assert client.get("/api/v1/content-policy").json()["enforcement"] is False
    r = client.post("/api/v1/admin/rights/pauses", headers=h, json={"targetType": "page", "target": "song:remote_shiv", "scope": "lyrics",
                                                                    "reason": "Claim BD-CR test", "confirmToken": prev["confirmToken"]})
    assert r.status_code == 200, r.text
    # The device still holds the ETag from before the pause. The hold must
    # change the validator, so this is a 200 with the stripped catalog, not a 304.
    cat = client.get("/api/v1/catalog", headers={"If-None-Match": etag_before})
    assert cat.status_code == 200
    assert cat.headers["etag"] != etag_before
    item = next(a for a in cat.json()["aartis"] if a["id"] == "remote_shiv")
    assert item["lyrics"] == [] and item["lyricsWithheld"] is True
    assert item["youtubeVideoId"] == "dQw4w9WgXcQ"
    assert "ओंकारा" not in cat.text and "Jai Shiv Omkara" not in cat.text and "Ekanan" not in cat.text
    assert client.get("/api/v1/catalog", headers={"If-None-Match": cat.headers["etag"]}).status_code == 304
    other = next(a for a in cat.json()["aartis"] if a["id"] == "remote_other")
    assert other["lyrics"]
    pol = client.get("/api/v1/content-policy").json()
    assert pol["pausedPages"]["song:remote_shiv"] == ["lyrics"]


def test_web_lyric_page_withheld_server_side(api):
    client, t, _ = api
    h = t["rights_admin"]
    page_html = client.get("/ganesh-aarti")
    assert page_html.status_code == 200 and "सुखकर्ता दुखहर्ता वार्ता विघ्नाची" in page_html.text
    assert "Report a copyright concern" in page_html.text
    prev = client.post("/api/v1/admin/rights/pauses/preview", headers=h,
                       json={"targetType": "page", "target": "web:/ganesh-aarti", "scope": "lyrics"}).json()
    client.post("/api/v1/admin/rights/pauses", headers=h, json={"targetType": "page", "target": "web:/ganesh-aarti", "scope": "lyrics",
                                                                "reason": "Test of web withholding", "confirmToken": prev["confirmToken"]})
    for path in ("/ganesh-aarti", "/ganesh-aarti.html", "/static/ganesh-aarti.html"):
        r = client.get(path)
        assert r.status_code == 200
        assert "बोल उपलब्ध नहीं हैं" in r.text and "Lyrics unavailable" in r.text
        assert "वार्ता विघ्नाची" not in r.text and "Varta Vighnachi" not in r.text
    unrelated = client.get("/shiv-aarti")
    assert unrelated.status_code == 200 and "ॐ जय शिव ओंकारा, स्वामी जय शिव ओंकारा" in unrelated.text


def test_new_remote_lyrics_wait_for_approval(api):
    client, t, _ = api
    new = aarti("remote_new", ["नया भजन पहली पंक्ति, दूसरी पंक्ति।"], video="bbbbbbbbbbb", title="New")
    r = client.put("/api/v1/admin/catalog/aartis/remote_new", headers=ADMIN, json={"aarti": new, "enabled": True})
    assert r.status_code == 200 and r.json()["rights"]["pendingVersions"]
    item = next(a for a in client.get("/api/v1/catalog").json()["aartis"] if a["id"] == "remote_new")
    assert item["lyrics"] == [] and item["lyricsStatus"] == "pending_review" and item["youtubeVideoId"] == "bbbbbbbbbbb"
    vid = r.json()["rights"]["pendingVersions"][0]
    pending = client.get("/api/v1/admin/rights/pending", headers=t["rights_viewer"]).json()["pending"]
    assert any(p["version_id"] == vid for p in pending)
    d = client.post("/api/v1/admin/rights/decisions", headers=t["rights_reviewer"], json={
        "versionId": vid, "status": "owned", "evidenceKind": "ownership_record",
        "evidenceSummary": "Written by our staff writer under contract", "evidenceRef": "contract-7",
        "permittedUses": ["display", "search", "offline"], "territories": ["*"], "attestation": True})
    assert d.status_code == 200, d.text
    item = next(a for a in client.get("/api/v1/catalog").json()["aartis"] if a["id"] == "remote_new")
    assert item["lyrics"]
    # An edit of an existing song is a new text version. Enforcement is still
    # off, so the previous wording would stay public, but the edited wording
    # is held until a reviewer records a decision. The video stays.
    before = next(a for a in client.get("/api/v1/catalog").json()["aartis"] if a["id"] == "remote_other")
    assert before["lyrics"]
    edited = aarti("remote_other", [OTHER[0].replace("हरे", "हरे स्वामी")], video="aaaaaaaaaaa", title="Jagdish")
    edit = client.put("/api/v1/admin/catalog/aartis/remote_other", headers=ADMIN, json={"aarti": edited, "enabled": True})
    assert edit.status_code == 200 and edit.json()["rights"]["pendingVersions"]
    held = next(a for a in client.get("/api/v1/catalog").json()["aartis"] if a["id"] == "remote_other")
    assert held["lyrics"] == [] and held["lyricsStatus"] == "pending_review"
    assert held["youtubeVideoId"] == "aaaaaaaaaaa"
    assert "हरे स्वामी" not in client.get("/api/v1/catalog").text


def test_admin_lyrics_guard_defaults_visible_and_toggles_live(api, conn):
    client, _, _ = api
    # Requires admin secret; public tokens cannot toggle.
    assert client.get("/api/v1/admin/catalog/lyrics-guard").status_code == 401
    initial = client.get("/api/v1/admin/catalog/lyrics-guard", headers=ADMIN)
    assert initial.status_code == 200
    body = initial.json()
    assert (
        body["total"] == 103
        and body["heldCount"] == 0
        and body["visibleCount"] == 103
        and body["allVisible"] is True
        and body["allHeld"] is False
        and body["isDefault"] is True
    )

    pol_before = client.get("/api/v1/content-policy")
    assert pol_before.status_code == 200
    assert pol_before.json()["heldLyricsPages"] == []
    assert pol_before.json()["heldRomanPages"] == []
    etag_before = pol_before.headers["etag"]

    # Index sample protected full-lyrics item + hanuman_sundarkand (roman-only scope).
    _indexed(
        conn,
        [
            page("song:karma_mata_aarti_1", SHIV, SHIV_ROMAN),
            page("song:krishna_radhe_krishna_ki_jyoti_alokik", SHIV, SHIV_ROMAN),
            page("song:hanuman_sundarkand", OTHER, ["Om Hanumate Namah"]),
        ],
        origin="remote",
    )

    # Default state: all display normally in /api/v1/catalog.
    open_cat, open_stamp = service.filter_catalog_body(
        conn,
        {
            "aartis": [
                aarti("karma_mata_aarti_1", SHIV, SHIV_ROMAN),
                aarti("krishna_radhe_krishna_ki_jyoti_alokik", SHIV, SHIV_ROMAN),
                aarti("hanuman_sundarkand", OTHER, ["Om Hanumate Namah"]),
            ]
        },
    )
    assert len(open_cat["aartis"][0]["lyrics"]) == 2
    assert len(open_cat["aartis"][1]["lyrics"]) == 2
    assert open_cat["aartis"][2]["lyrics"][0]["transliteration"] == "Om Hanumate Namah"

    # Toggle OFF ("Hide all 103"): full-lyrics items become unavailable, Sundarkand transliteration vanishes (Devanagari stays).
    hidden = client.post("/api/v1/admin/catalog/lyrics-guard/bulk", headers=ADMIN, json={"held": True})
    assert hidden.status_code == 200
    assert hidden.json()["heldCount"] == 103 and hidden.json()["allHeld"] is True and hidden.json()["allVisible"] is False

    pol_after = client.get("/api/v1/content-policy", headers={"If-None-Match": etag_before})
    assert pol_after.status_code == 200 and pol_after.headers["etag"] != etag_before
    assert len(pol_after.json()["heldLyricsPages"]) == 102
    assert pol_after.json()["heldRomanPages"] == ["song:hanuman_sundarkand"]

    service.set_lyrics_guard_bulk(conn, held=True)
    held_cat, held_stamp = service.filter_catalog_body(
        conn,
        {
            "aartis": [
                aarti("karma_mata_aarti_1", SHIV, SHIV_ROMAN),
                aarti("krishna_radhe_krishna_ki_jyoti_alokik", SHIV, SHIV_ROMAN),
                aarti("hanuman_sundarkand", OTHER, ["Om Hanumate Namah"]),
            ]
        },
    )
    assert held_stamp != open_stamp
    assert held_cat["aartis"][0]["lyrics"] == [] and held_cat["aartis"][0]["lyricsWithheld"] is True
    assert held_cat["aartis"][1]["lyrics"] == [] and held_cat["aartis"][1]["lyricsWithheld"] is True
    assert len(held_cat["aartis"][2]["lyrics"]) == 1
    assert held_cat["aartis"][2]["lyrics"][0]["devanagari"] == OTHER[0]
    assert held_cat["aartis"][2]["lyrics"][0]["transliteration"] == ""
    assert not held_cat["aartis"][2].get("lyricsWithheld")

    # Toggle one item back ON, and check 404 for unknown ids.
    one = client.put(
        "/api/v1/admin/catalog/lyrics-guard/items/rj_salasar_balaji_0FrdS21iQa8",
        headers=ADMIN,
        json={"held": False},
    )
    assert one.status_code == 200 and one.json()["heldCount"] == 102 and one.json()["visibleCount"] == 1
    assert client.put(
        "/api/v1/admin/catalog/lyrics-guard/items/nonexistent_song",
        headers=ADMIN,
        json={"held": True},
    ).status_code == 404

    # Toggle bulk back ON ("visible: true"): all 103 display cleanly again.
    back = client.post("/api/v1/admin/catalog/lyrics-guard/bulk", headers=ADMIN, json={"visible": True})
    assert back.status_code == 200 and back.json()["heldCount"] == 0 and back.json()["allVisible"] is True
    assert client.get("/api/v1/content-policy").json()["heldLyricsPages"] == []
    assert client.get("/api/v1/content-policy").json()["heldRomanPages"] == []

    # Per-item roman-only toggle checks Sundarkand separately.
    one_roman = client.put(
        "/api/v1/admin/catalog/lyrics-guard/items/hanuman_sundarkand",
        headers=ADMIN,
        json={"held": True},
    )
    assert one_roman.status_code == 200 and one_roman.json()["heldCount"] == 1
    assert client.get("/api/v1/content-policy").json()["heldRomanPages"] == ["song:hanuman_sundarkand"]
    assert client.get("/api/v1/content-policy").json()["heldLyricsPages"] == []
    client.post("/api/v1/admin/catalog/lyrics-guard/bulk", headers=ADMIN, json={"held": False})
