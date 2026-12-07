"""Audit script for BhaktiDhara's Pooja Book data files.

NOTE: CSV ingestion from external app dumps (`analysis/poojabook/*.csv`) was
permanently removed to eliminate third-party compilation and copyright risk.
All Pooja Book observances, readings, and classical public-domain hymns are now
authored and maintained directly in Dart under
`lib/data/datasources/puja_book/`.
"""

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
PUJA_DIR = ROOT / "lib" / "data" / "datasources" / "puja_book"


def audit_file(path: Path) -> list[str]:
    text = path.read_text(encoding="utf-8")
    errors: list[str] = []
    entries = text.split("PujaBookEntry(")[1:]
    for idx, block in enumerate(entries, start=1):
        id_match = re.search(r"id:\s*'([^']+)'", block)
        entry_id = id_match.group(1) if id_match else f"{path.name}#{idx}"
        for field in ("titleHi", "titleMr", "titleEn", "bodyHi", "bodyMr", "bodyEn"):
            if f"{field}:" not in block:
                errors.append(f"{entry_id}: missing required field {field}")
        if "(1)" in block or "आरती (2)" in block:
            errors.append(f"{entry_id}: contains raw numbered compilation marker")
    return errors


def main() -> int:
    all_errors: list[str] = []
    for name in ("puja_book_observances.dart", "puja_book_readings.dart", "puja_book_hymns.dart"):
        all_errors.extend(audit_file(PUJA_DIR / name))
    if all_errors:
        print("Audit found issues:")
        for err in all_errors:
            print(" -", err)
        return 1
    print("Pooja Book audit passed: zero missing trilingual fields or compilation markers.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
