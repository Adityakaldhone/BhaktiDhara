"""Pre-release check for bundled lyrics. Read-only.

Lists text versions in a new app build's bundled export that the rights
database has never seen (new or edited wording) or that are still awaiting
approval, and that have no active approval. Exits 1 when any exist, so the
release can stop until a reviewer records a decision or the text is taken
out of the build. Text bundled in a shipped build cannot be withdrawn from
devices that never update, which is why this runs before release.

  python -m app.rights.release_check \
      --bundled exports/private/rights/bundled_lyric_pages.json --db bhaktidhara.db
"""
from __future__ import annotations

import argparse
import csv
import os
import sqlite3
import sys
from pathlib import Path
from typing import Dict, List, Optional

from . import inventory as inv
from . import store


def check(conn: sqlite3.Connection, pages: List[inv.Page]) -> Optional[Dict[str, dict]]:
    """None when no bundled baseline exists yet; otherwise blocking versions."""
    conn.row_factory = sqlite3.Row
    if not store.tables_exist(conn) or not store.baseline_established(conn, "bundled"):
        return None
    known = {r["version_id"] for r in conn.execute("SELECT version_id FROM rights_text_versions")}
    approved = store._approved_version_ids(conn)
    pending = store.load_policy_state(conn).pending_versions
    blocking: Dict[str, dict] = {}
    for page in pages:
        for t in page.texts:
            vid = t.version_id
            if vid in approved:
                continue
            if vid not in known:
                reason = "new_or_edited_text"
            elif vid in pending:
                reason = "pending_review"
            else:
                continue
            entry = blocking.setdefault(vid, {
                "reason": reason, "role": t.role, "language": t.language,
                "first_line": (t.stanzas[0] if t.stanzas else "")[:80], "pages": [],
            })
            entry["pages"].append(page.page_id)
    return blocking


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--bundled", required=True, type=Path)
    parser.add_argument("--db", type=Path, default=store.default_db_path())
    parser.add_argument("--out", type=Path, help="optional private CSV of blocking versions")
    args = parser.parse_args(argv)

    pages = inv.load_bundled_pages(args.bundled)
    conn = inv.open_readonly(args.db)
    try:
        blocking = check(conn, pages)
    finally:
        conn.close()

    if blocking is None:
        print("No bundled baseline in this database yet. The first export indexed by the "
              "server becomes the baseline of existing text; nothing to compare.")
        return 0
    if not blocking:
        print(f"OK: {len(pages)} bundled pages, no new or unapproved text versions.")
        return 0

    print(f"BLOCKED: {len(blocking)} bundled text versions need a documented decision before release.")
    for vid, e in sorted(blocking.items(), key=lambda kv: -len(kv[1]["pages"])):
        print(f"  {vid}  {e['reason']:<20} {e['role']:<11} pages={len(e['pages'])}  {', '.join(e['pages'][:3])}")
    if args.out:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        os.chmod(args.out.parent, 0o700)
        with open(args.out, "w", newline="", encoding="utf-8") as fh:
            w = csv.writer(fh)
            w.writerow(["version_id", "reason", "role", "language", "page_count", "page_ids", "first_line"])
            for vid, e in blocking.items():
                w.writerow([vid, e["reason"], e["role"], e["language"], len(e["pages"]),
                            " ".join(e["pages"]), e["first_line"]])
        os.chmod(args.out, 0o600)
        print(f"Wrote {args.out}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
