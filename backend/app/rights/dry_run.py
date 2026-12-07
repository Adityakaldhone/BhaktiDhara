"""Repeatable, read-only lyric rights inventory.

    # 1. Export bundled pages from the Flutter checkout that is (or will be) released
    dart run tool/export_lyric_pages.dart --out exports/private/rights/bundled_lyric_pages.json
    # 2. Report (opens the database read-only; writes only into --out)
    cd backend && python -m app.rights.dry_run \
        --bundled ../exports/private/rights/bundled_lyric_pages.json \
        --db "$DB_PATH" --out ../exports/private/rights

Use `--remote-catalog FILE` instead of `--db` to read a saved /api/v1/catalog
response. `--label` is printed on every output so sample runs are never
mistaken for production numbers.
"""
from __future__ import annotations

import argparse
import csv
import json
import os
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, List

from app.rights import inventory as inv
from app.rights import policy, store, textnorm

YOUTUBE_WATCH = "https://www.youtube.com/watch?v="


def _load_state(db_path) -> policy.PolicyState:
    if not db_path:
        return policy.PolicyState()
    conn = inv.open_readonly(Path(db_path))
    conn.row_factory = __import__("sqlite3").Row
    try:
        return store.load_policy_state(conn)
    finally:
        conn.close()


def run(
    *,
    bundled_path: Path,
    db_path: Path = None,
    remote_catalog_path: Path = None,
    static_dir: Path,
    out_dir: Path,
    label: str,
    territory: str = "IN",
) -> dict:
    now = datetime.now(timezone.utc)
    bundled = inv.load_bundled_pages(bundled_path)
    if db_path:
        remote = inv.load_remote_pages_from_db(db_path)
        remote_source = f"database {db_path} (read-only)"
    elif remote_catalog_path:
        remote = inv.load_remote_pages_from_catalog_json(remote_catalog_path)
        remote_source = f"saved catalog file {remote_catalog_path}"
    else:
        remote, remote_source = [], "none"
    web = inv.load_web_pages(static_dir)
    inventory = inv.build_inventory(bundled, remote, web)
    state = _load_state(db_path)
    versions = inventory.versions()

    refs = policy.page_refs_from_inventory(inventory.pages)
    impact = policy.summarize(refs, state, now, territory=territory)

    page_types = Counter(p.page_type for p in inventory.pages)
    surfaces = Counter(p.surface for p in inventory.pages)
    origins = Counter(p.origin for p in inventory.pages)
    role_counts = Counter()
    for v in versions.values():
        for r in v["roles"]:
            role_counts[r] += 1

    dup_groups = [v for v in versions.values() if len({p.page_id for p, _ in v["pages"]}) > 1]
    dup_groups.sort(key=lambda v: (-len(v["pages"]), v["versionId"]))

    originals = [(vid, v["canonical"]) for vid, v in versions.items() if "original" in v["roles"]]
    similar = textnorm.similarity_flags(originals)

    evaluations = {r.page_id: policy.evaluate_page(r, state, policy.Context(now=now, territory=territory, force_enforcement=True)) for r in refs}

    out_dir.mkdir(parents=True, exist_ok=True)
    try:
        os.chmod(out_dir, 0o700)
    except OSError:
        pass

    similar_by_version: Dict[str, List[str]] = {}
    for f in similar:
        similar_by_version.setdefault(f["versionA"], []).append(f"{f['versionB']}:{f['reason']}")
        similar_by_version.setdefault(f["versionB"], []).append(f"{f['versionA']}:{f['reason']}")

    parent_of: Dict[str, str] = {}
    for page in inventory.pages:
        orig = page.text("original")
        for t in page.texts:
            if t.role != "original" and orig is not None:
                parent_of.setdefault(t.version_id, orig.version_id)

    ranked = sorted(
        versions.values(),
        key=lambda v: (-len({p.page_id for p, _ in v["pages"]}), 0 if "original" in v["roles"] else 1, v["versionId"]),
    )
    review_csv = out_dir / "rights_review_queue.csv"
    with review_csv.open("w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh)
        w.writerow([
            "priority", "version_id", "content_hash", "text_role", "languages", "page_count",
            "page_ids", "song_ids", "titles", "surfaces", "page_types", "source_catalogs",
            "source_links", "linked_source_version", "similar_versions_for_manual_review",
            "current_status", "withheld_if_review_required", "first_line", "char_count",
            "reviewer_notes",
        ])
        for i, v in enumerate(ranked, start=1):
            page_list = sorted({p.page_id: p for p, _ in v["pages"]}.values(), key=lambda p: p.page_id)
            d = state.decisions.get(v["versionId"])
            links = []
            for p in page_list:
                if p.surface == "web":
                    links.append(p.url)
                links.extend(YOUTUBE_WATCH + vid for vid in p.video_ids[:1])
                if p.source_file:
                    links.append(p.source_file)
            withheld = sum(
                1 for p, role in v["pages"]
                if not evaluations[p.page_id]["texts"].get(role, {"shown": True})["shown"]
            )
            w.writerow([
                i, v["versionId"], v["contentHash"], "|".join(sorted(v["roles"])),
                "|".join(sorted(v["languages"])) or "unspecified",
                len(page_list),
                "|".join(p.page_id for p in page_list),
                "|".join(sorted({p.song_id for p in page_list})),
                "|".join(sorted({p.title for p in page_list if p.title}))[:500],
                "|".join(sorted({p.surface for p in page_list})),
                "|".join(sorted({p.page_type for p in page_list})),
                "|".join(sorted({p.source_catalog for p in page_list})),
                "|".join(dict.fromkeys(links))[:1500],
                parent_of.get(v["versionId"], ""),
                "|".join(similar_by_version.get(v["versionId"], [])[:10]),
                d.status if d else "unreviewed",
                withheld,
                v["canonical"][:80],
                len(v["canonical"]),
                "",
            ])

    dup_csv = out_dir / "rights_exact_duplicates.csv"
    with dup_csv.open("w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh)
        w.writerow(["version_id", "text_role", "page_count", "page_id", "song_id", "title", "surface", "source_catalog"])
        for v in dup_groups:
            for p, role in sorted(v["pages"], key=lambda x: x[0].page_id):
                w.writerow([v["versionId"], role, len(v["pages"]), p.page_id, p.song_id, p.title, p.surface, p.source_catalog])

    sim_csv = out_dir / "rights_similar_versions.csv"
    with sim_csv.open("w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh)
        w.writerow(["version_a", "version_b", "reason", "jaccard", "pages_a", "pages_b"])
        for f in similar:
            pa = sorted({p.page_id for p, _ in versions[f["versionA"]]["pages"]})
            pb = sorted({p.page_id for p, _ in versions[f["versionB"]]["pages"]})
            w.writerow([f["versionA"], f["versionB"], f["reason"], f["jaccard"], "|".join(pa[:20]), "|".join(pb[:20])])

    report = {
        "label": label,
        "generatedAt": now.isoformat(),
        "territoryAssumed": territory,
        "sources": {
            "bundled": str(bundled_path),
            "remote": remote_source,
            "web": str(static_dir),
            "rightsRecords": "database (read-only)" if db_path else "none (zero records)",
        },
        "totals": {
            "songPages": len(inventory.pages),
            "byPageType": dict(sorted(page_types.items())),
            "bySurface": dict(sorted(surfaces.items())),
            "byOrigin": dict(sorted(origins.items())),
            "pagesWithLyrics": impact["pagesWithLyrics"],
            "distinctTextVersions": len(versions),
            "distinctVersionsByRole": dict(sorted(role_counts.items())),
            "remoteRowsShadowedByBundledIds": len(inventory.shadowed_remote),
            "remoteRowsDisabled": len(inventory.disabled_remote),
        },
        "exactDuplicates": {
            "versionsUsedOnMultiplePages": len(dup_groups),
            "pagesInvolved": sum(len({p.page_id for p, _ in v["pages"]}) for v in dup_groups),
            "top": [
                {
                    "versionId": v["versionId"],
                    "roles": sorted(v["roles"]),
                    "pageCount": len({p.page_id for p, _ in v["pages"]}),
                    "pages": sorted({p.page_id for p, _ in v["pages"]}),
                }
                for v in dup_groups[:15]
            ],
        },
        "similarVersionsFlaggedForManualReview": {
            "pairs": len(similar),
            "byReason": dict(Counter(f["reason"] for f in similar)),
        },
        "ifReviewWereRequiredToday": impact,
        "notes": [
            "Grouping uses only Unicode NFC and whitespace normalisation; titles, deities and video ids are never used.",
            "A missing rights record is counted as 'unreviewed', not as infringement.",
            "'Still have a YouTube embed' means a video id is configured and not paused. "
            "Whether YouTube currently permits embedding each video was not checked.",
        ],
        "files": {
            "reviewQueueCsv": str(review_csv),
            "duplicatesCsv": str(dup_csv),
            "similarCsv": str(sim_csv),
        },
    }
    (out_dir / "rights_dry_run_report.json").write_text(
        json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8"
    )
    for f in (review_csv, dup_csv, sim_csv, out_dir / "rights_dry_run_report.json"):
        try:
            os.chmod(f, 0o600)
        except OSError:
            pass
    return report


def _print(report: dict) -> None:
    t = report["totals"]
    i = report["ifReviewWereRequiredToday"]
    d = report["exactDuplicates"]
    print(f"=== {report['label']} ===")
    print(f"generated {report['generatedAt']}  territory={report['territoryAssumed']}")
    for k, v in report["sources"].items():
        print(f"  source.{k}: {v}")
    print(f"song pages: {t['songPages']}  {t['byPageType']}")
    print(f"pages with lyrics: {t['pagesWithLyrics']}")
    print(f"distinct text versions: {t['distinctTextVersions']}  {t['distinctVersionsByRole']}")
    print(f"exact duplicates: {d['versionsUsedOnMultiplePages']} versions on {d['pagesInvolved']} pages")
    print(f"similar pairs for manual review: {report['similarVersionsFlaggedForManualReview']}")
    print(f"would lose lyrics if review required today: {i['wouldLoseLyricsIfReviewRequired']}")
    print(f"  of those still with a YouTube embed: {i['ofThoseStillHaveVideoEmbed']}")
    print(f"  roman texts withheld: {i['romanTextsWithheld']}, translations withheld: {i['translationsWithheld']}")
    print(f"  reasons: {i['reasons']}")
    print(f"remote rows shadowed by bundled ids: {t['remoteRowsShadowedByBundledIds']}, disabled: {t['remoteRowsDisabled']}")
    for k, v in report["files"].items():
        print(f"  {k}: {v}")


def main(argv=None) -> int:
    here = Path(__file__).resolve().parents[1]
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--bundled", required=True, type=Path)
    src = parser.add_mutually_exclusive_group()
    src.add_argument("--db", type=Path)
    src.add_argument("--remote-catalog", type=Path)
    parser.add_argument("--static-dir", type=Path, default=here / "static")
    parser.add_argument("--out", type=Path, default=Path("exports/private/rights"))
    parser.add_argument("--territory", default="IN")
    parser.add_argument("--label", default="PRODUCTION DRY RUN")
    args = parser.parse_args(argv)
    report = run(
        bundled_path=args.bundled,
        db_path=args.db,
        remote_catalog_path=args.remote_catalog,
        static_dir=args.static_dir,
        out_dir=args.out,
        label=args.label,
        territory=args.territory,
    )
    _print(report)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
