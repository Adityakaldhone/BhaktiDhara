"""Read-only inventory of every page that can display lyric text.

Sources:
  * bundled app pages  - JSON written by `dart run tool/export_lyric_pages.dart`
  * remote app pages   - `remote_aartis` rows (SQLite opened read-only) or a
                         saved `/api/v1/catalog` response
  * public web pages   - lyric HTML under `app/static/`

Nothing in this module writes to a database.
"""
from __future__ import annotations

import html
import json
import re
import sqlite3
from dataclasses import dataclass, field
from html.parser import HTMLParser
from pathlib import Path
from typing import Dict, Iterable, List, Optional, Sequence

from app.rights import textnorm

SITE_ORIGIN = "https://bhaktidharaapp.in"

# Public web pages that carry full lyric text: path -> file in app/static.
WEB_LYRIC_PAGES: Dict[str, str] = {
    "/ganesh-aarti": "ganesh-aarti.html",
    "/shiv-aarti": "shiv-aarti.html",
    "/hanuman-chalisa": "hanuman-chalisa.html",
}

TEXT_ROLES = ("original", "roman", "translation")


@dataclass
class TextBlock:
    role: str
    language: str
    stanzas: List[str]
    linked_to: Optional[str] = None  # role of the source text on the same page

    @property
    def canonical(self) -> str:
        return textnorm.canonical_text(self.stanzas)

    @property
    def content_hash(self) -> str:
        return textnorm.content_hash(self.stanzas)

    @property
    def version_id(self) -> str:
        return textnorm.version_id_for(self.content_hash)

    @property
    def raw_digest(self) -> str:
        return textnorm.page_digest(self.stanzas)

    @property
    def nfc_digest(self) -> str:
        return textnorm.nfc_page_digest(self.stanzas)


@dataclass
class Page:
    page_id: str
    song_id: str
    surface: str  # app | web
    page_type: str
    origin: str  # bundled | remote | web
    title: str = ""
    title_hi: str = ""
    deity: str = ""
    language: str = ""
    source_catalog: str = ""
    source_file: str = ""
    url: str = ""
    youtube_video_id: str = ""
    backup_video_ids: List[str] = field(default_factory=list)
    texts: List[TextBlock] = field(default_factory=list)
    enabled: bool = True

    @property
    def video_ids(self) -> List[str]:
        ids = [self.youtube_video_id] + list(self.backup_video_ids)
        return [v.strip() for v in ids if v and v.strip()]

    def text(self, role: str) -> Optional[TextBlock]:
        for t in self.texts:
            if t.role == role:
                return t
        return None

    def has_lyrics(self) -> bool:
        return any(t.canonical for t in self.texts if t.role == "original")


def _clean_texts(raw_texts: Iterable[dict]) -> List[TextBlock]:
    out: List[TextBlock] = []
    for t in raw_texts or []:
        stanzas = [str(s) for s in (t.get("stanzas") or [])]
        if not textnorm.canonical_text(stanzas):
            continue
        out.append(
            TextBlock(
                role=str(t.get("role") or "original"),
                language=str(t.get("language") or ""),
                stanzas=stanzas,
                linked_to=t.get("linkedTo"),
            )
        )
    return out


def load_bundled_pages(path: Path) -> List[Page]:
    data = json.loads(Path(path).read_text(encoding="utf-8"))
    pages: List[Page] = []
    for p in data.get("pages", []):
        pages.append(
            Page(
                page_id=p["pageId"],
                song_id=p.get("songId", ""),
                surface=p.get("surface", "app"),
                page_type=p.get("pageType", "song"),
                origin="bundled",
                title=p.get("title", ""),
                title_hi=p.get("titleHi", ""),
                deity=p.get("deity", ""),
                language=p.get("language", ""),
                source_catalog=p.get("sourceCatalog", ""),
                source_file=p.get("sourceFile", ""),
                url=f"app://{p['pageId']}",
                youtube_video_id=p.get("youtubeVideoId", ""),
                backup_video_ids=list(p.get("backupVideoIds") or []),
                texts=_clean_texts(p.get("texts") or []),
            )
        )
    return pages


def remote_page_from_payload(payload: dict, *, enabled: bool = True) -> Page:
    lyrics = payload.get("lyrics") or []
    original = [str(s.get("devanagari") or "") for s in lyrics if isinstance(s, dict)]
    roman = [str(s.get("transliteration") or "") for s in lyrics if isinstance(s, dict)]
    texts = _clean_texts(
        [
            {"role": "original", "language": payload.get("language", ""), "stanzas": original},
            {"role": "roman", "language": "latn", "stanzas": roman, "linkedTo": "original"},
        ]
    )
    aarti_id = str(payload.get("id") or "")
    return Page(
        page_id=f"song:{aarti_id}",
        song_id=aarti_id,
        surface="app",
        page_type="song",
        origin="remote",
        title=str(payload.get("title") or ""),
        title_hi=str(payload.get("titleHi") or ""),
        deity=str(payload.get("deity") or ""),
        language=str(payload.get("language") or ""),
        source_catalog="remote_aartis",
        source_file="db:remote_aartis",
        url=f"app://song:{aarti_id}",
        youtube_video_id=str(payload.get("youtubeVideoId") or ""),
        backup_video_ids=[str(b) for b in (payload.get("backupVideoIds") or [])],
        texts=texts,
        enabled=enabled,
    )


def open_readonly(db_path: Path) -> sqlite3.Connection:
    uri = f"file:{Path(db_path).resolve()}?mode=ro"
    return sqlite3.connect(uri, uri=True)


def load_remote_pages_from_db(db_path: Path) -> List[Page]:
    conn = open_readonly(db_path)
    try:
        exists = conn.execute(
            "SELECT 1 FROM sqlite_master WHERE type='table' AND name='remote_aartis'"
        ).fetchone()
        if not exists:
            return []
        rows = conn.execute("SELECT id, payload_json, enabled FROM remote_aartis").fetchall()
    finally:
        conn.close()
    pages = []
    for aarti_id, payload_json, enabled in rows:
        try:
            payload = json.loads(payload_json)
        except json.JSONDecodeError:
            continue
        payload["id"] = aarti_id
        pages.append(remote_page_from_payload(payload, enabled=bool(enabled)))
    return pages


def load_remote_pages_from_catalog_json(path: Path) -> List[Page]:
    data = json.loads(Path(path).read_text(encoding="utf-8"))
    return [remote_page_from_payload(a) for a in data.get("aartis", []) if isinstance(a, dict)]


class _LyricHtmlParser(HTMLParser):
    """Collects verse-hi / verse-en / verse-meaning text per stanza card."""

    _ROLE_BY_CLASS = {"verse-hi": "original", "verse-en": "roman", "verse-meaning": "translation"}

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.blocks: Dict[str, List[str]] = {r: [] for r in TEXT_ROLES}
        self._role: Optional[str] = None
        self._depth = 0
        self._buf: List[str] = []
        self._skip_label = False

    def handle_starttag(self, tag, attrs):
        classes = (dict(attrs).get("class") or "").split()
        if self._role is not None:
            self._depth += 1
            if tag == "strong":
                self._skip_label = True
            return
        for cls, role in self._ROLE_BY_CLASS.items():
            if cls in classes:
                self._role, self._depth, self._buf = role, 1, []
                return

    def handle_endtag(self, tag):
        if self._role is None:
            return
        if tag == "strong":
            self._skip_label = False
        self._depth -= 1
        if self._depth == 0:
            text = "".join(self._buf).replace("\\n", "\n")
            self.blocks[self._role].append(text)
            self._role = None

    def handle_data(self, data):
        if self._role is not None and not self._skip_label:
            self._buf.append(data)


def parse_web_lyrics(html_text: str) -> List[TextBlock]:
    parser = _LyricHtmlParser()
    parser.feed(html_text)
    blocks = [
        {"role": "original", "language": "", "stanzas": parser.blocks["original"]},
        {"role": "roman", "language": "latn", "stanzas": parser.blocks["roman"], "linkedTo": "original"},
        {"role": "translation", "language": "hi", "stanzas": parser.blocks["translation"], "linkedTo": "original"},
    ]
    return _clean_texts(blocks)


def _html_title(html_text: str) -> str:
    m = re.search(r"<title>(.*?)</title>", html_text, re.S)
    return html.unescape(m.group(1)).strip() if m else ""


def load_web_pages(static_dir: Path) -> List[Page]:
    pages = []
    for path, filename in WEB_LYRIC_PAGES.items():
        f = Path(static_dir) / filename
        if not f.is_file():
            continue
        text = f.read_text(encoding="utf-8")
        pages.append(
            Page(
                page_id=f"web:{path}",
                song_id=path.strip("/"),
                surface="web",
                page_type="web_lyrics",
                origin="web",
                title=_html_title(text),
                source_catalog="static_html",
                source_file=f"backend/app/static/{filename}",
                url=SITE_ORIGIN + path,
                texts=parse_web_lyrics(text),
            )
        )
    return pages


@dataclass
class Inventory:
    pages: List[Page]
    shadowed_remote: List[Page]
    disabled_remote: List[Page]

    def versions(self) -> Dict[str, dict]:
        """version_id -> {hash, roles, languages, canonical, pages:[(page, role)]}."""
        out: Dict[str, dict] = {}
        for page in self.pages:
            for t in page.texts:
                vid = t.version_id
                v = out.setdefault(
                    vid,
                    {
                        "versionId": vid,
                        "contentHash": t.content_hash,
                        "roles": set(),
                        "languages": set(),
                        "canonical": t.canonical,
                        "rawDigests": set(),
                        "pages": [],
                    },
                )
                v["roles"].add(t.role)
                if t.language:
                    v["languages"].add(t.language)
                v["rawDigests"].add(t.raw_digest)
                v["rawDigests"].add(t.nfc_digest)
                v["pages"].append((page, t.role))
        return out


def build_inventory(
    bundled: Sequence[Page], remote: Sequence[Page], web: Sequence[Page]
) -> Inventory:
    """Effective pages as users see them: bundled ids win over remote ids, and
    disabled remote rows are not published."""
    bundled_ids = {p.song_id for p in bundled if p.page_type == "song"}
    shadowed, disabled, live_remote = [], [], []
    for p in remote:
        if p.song_id in bundled_ids:
            shadowed.append(p)
        elif not p.enabled:
            disabled.append(p)
        else:
            live_remote.append(p)
    return Inventory(
        pages=list(bundled) + live_remote + list(web),
        shadowed_remote=shadowed,
        disabled_remote=disabled,
    )
