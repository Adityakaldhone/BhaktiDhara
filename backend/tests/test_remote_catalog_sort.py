import asyncio

import aiosqlite

from app import database, remote_catalog


def test_default_language_sort_order_bands():
    hi_aarti = remote_catalog.default_language_sort_order("hi", True, 0)
    hi_other = remote_catalog.default_language_sort_order("hi", False, 0)
    mr_aarti = remote_catalog.default_language_sort_order("mr", True, 0)
    mr_other = remote_catalog.default_language_sort_order("mr", False, 0)
    unk_aarti = remote_catalog.default_language_sort_order("", True, 0)
    unk_other = remote_catalog.default_language_sort_order("", False, 0)
    gu_aarti = remote_catalog.default_language_sort_order("gu", True, 0)
    sa_other = remote_catalog.default_language_sort_order("sa", False, 0)

    assert hi_aarti < hi_other < mr_aarti < mr_other < unk_aarti < unk_other < gu_aarti < sa_other


def test_public_catalog_payload_orders_hi_then_mr_then_unknown(tmp_path, monkeypatch):
    async def run():
        db_file = tmp_path / "test_sort.db"
        monkeypatch.setattr(database, "DB_PATH", db_file)
        monkeypatch.setattr(remote_catalog, "DB_PATH", db_file)

        async with aiosqlite.connect(db_file) as db:
            await remote_catalog.ensure_remote_catalog_tables(db)
            await db.commit()

        for idx, (aid, lang) in enumerate(
            [
                ("test_gu", "gu"),
                ("test_unk", ""),
                ("test_mr", "mr"),
                ("test_hi", "hi"),
            ]
        ):
            await remote_catalog.upsert_remote_aarti(
                {
                    "id": aid,
                    "title": aid,
                    "deity": "Lord Shiva",
                    "youtubeVideoId": f"vid0000000{idx}",
                    "language": lang,
                    "tags": ["Aarti"],
                    "lyrics": [{"startTimeMs": 0, "devanagari": "जय"}],
                },
                sort_order=0,
            )

        body, _ = await remote_catalog.public_catalog_payload()
        sort_map = body["sort"]["aartis"]
        assert sort_map["test_hi"] < sort_map["test_mr"] < sort_map["test_unk"] < sort_map["test_gu"]
        assert sort_map["vishnu_om_jai_jagdish_hare"] == -10
        assert sort_map["shiv_aarti"] < sort_map["shiv_lavthavti"]

    asyncio.run(run())
