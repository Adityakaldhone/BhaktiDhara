"""Pure rights evaluation: which text and video a page may show right now.

Order of precedence, highest first:
  1. Pauses (page, video, lyrics or a disputed text version). A pause wins
     over every approval, licence and rollout setting.
  2. New or edited text awaiting documented approval is never published.
  3. When enforcement is on for the surface, text needs an active approval
     that covers the version, page, territory and use, and has not expired.
  4. Otherwise (enforcement off) text stays visible and the would-be outcome
     is reported for the preview.

A missing record means "unreviewed". It is never treated as infringement and
it never grants permission. Video availability says nothing about text rights.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from datetime import datetime, timezone
from typing import Dict, Iterable, List, Optional, Sequence, Set, Tuple

STATUSES = ("public_domain", "licensed", "owned", "unreviewed", "permission_required")
GRANTING_STATUSES = frozenset({"public_domain", "licensed", "owned"})
USES = ("display", "search", "share", "offline", "web")
PAUSE_SCOPES = ("lyrics", "video", "page")
WORLDWIDE = "*"


def parse_ts(value) -> Optional[datetime]:
    if value in (None, ""):
        return None
    if isinstance(value, datetime):
        return value if value.tzinfo else value.replace(tzinfo=timezone.utc)
    text = str(value).strip().replace("Z", "+00:00")
    dt = datetime.fromisoformat(text)
    return dt if dt.tzinfo else dt.replace(tzinfo=timezone.utc)


@dataclass
class Decision:
    id: int
    version_id: str
    status: str
    permitted_uses: Set[str] = field(default_factory=set)
    territories: Set[str] = field(default_factory=set)
    page_scope: Set[str] = field(default_factory=lambda: {WORLDWIDE})
    expires_at: Optional[datetime] = None
    licence_id: Optional[int] = None
    decided_at: Optional[datetime] = None


@dataclass
class Licence:
    id: int
    version_ids: Set[str]
    permitted_uses: Set[str]
    territories: Set[str]
    starts_at: Optional[datetime] = None
    expires_at: Optional[datetime] = None
    revoked: bool = False


@dataclass
class Pause:
    id: int
    target_type: str  # page | version | video
    target: str
    scope: str  # lyrics | video | page


@dataclass
class PageRef:
    page_id: str
    surface: str
    video_ids: List[str]
    # (role, version_id, linked_to_role)
    texts: List[Tuple[str, str, Optional[str]]]


@dataclass
class PolicyState:
    decisions: Dict[str, Decision] = field(default_factory=dict)  # latest active per version
    licences: Dict[int, Licence] = field(default_factory=dict)
    pauses: List[Pause] = field(default_factory=list)
    pending_versions: Set[str] = field(default_factory=set)
    enforcement: Dict[str, bool] = field(default_factory=lambda: {"app": False, "web": False})
    held_lyrics_pages: Set[str] = field(default_factory=set)
    held_roman_pages: Set[str] = field(default_factory=set)

    def __post_init__(self) -> None:
        self._index()

    def _index(self) -> None:
        self.paused_pages: Dict[str, Set[str]] = {}
        self.paused_versions: Set[str] = set()
        self.paused_videos: Set[str] = set()
        for p in self.pauses:
            if p.target_type == "page":
                self.paused_pages.setdefault(p.target, set()).add(p.scope)
            elif p.target_type == "version":
                self.paused_versions.add(p.target)
            elif p.target_type == "video":
                self.paused_videos.add(p.target)

    def reindex(self) -> None:
        self._index()


@dataclass
class Context:
    now: datetime
    territory: str = "ZZ"  # unknown
    use: str = "display"
    force_enforcement: Optional[bool] = None


def check_approval(
    version_id: str, page_id: str, state: PolicyState, ctx: Context
) -> Tuple[bool, str]:
    d = state.decisions.get(version_id)
    if d is None or d.status == "unreviewed":
        return False, "unreviewed"
    if d.status == "permission_required":
        return False, "permission_required"
    if d.status not in GRANTING_STATUSES:
        return False, "unreviewed"
    if d.expires_at and ctx.now >= d.expires_at:
        return False, "expired"
    territories, uses = d.territories, d.permitted_uses
    if d.status == "licensed":
        lic = state.licences.get(d.licence_id or -1)
        if lic is None or lic.revoked:
            return False, "licence_invalid"
        if version_id not in lic.version_ids:
            return False, "licence_does_not_cover_version"
        if lic.starts_at and ctx.now < lic.starts_at:
            return False, "licence_not_started"
        if lic.expires_at and ctx.now >= lic.expires_at:
            return False, "expired"
        territories = _intersect(territories, lic.territories)
        uses = uses & lic.permitted_uses
    if WORLDWIDE not in territories and ctx.territory.upper() not in territories:
        return False, "out_of_scope_territory"
    if ctx.use not in uses:
        return False, "out_of_scope_use"
    if WORLDWIDE not in d.page_scope and page_id not in d.page_scope:
        return False, "out_of_scope_page"
    return True, "approved"


def _intersect(a: Set[str], b: Set[str]) -> Set[str]:
    if WORLDWIDE in a:
        return set(b)
    if WORLDWIDE in b:
        return set(a)
    return a & b


def evaluate_page(page: PageRef, state: PolicyState, ctx: Context) -> dict:
    enforcing = (
        ctx.force_enforcement
        if ctx.force_enforcement is not None
        else bool(state.enforcement.get(page.surface, False))
    )
    page_scopes = state.paused_pages.get(page.page_id, set())
    page_paused = "page" in page_scopes
    video_paused = (
        page_paused
        or "video" in page_scopes
        or any(v in state.paused_videos for v in page.video_ids)
    )
    lyrics_paused = (
        page_paused
        or "lyrics" in page_scopes
        or page.page_id in state.held_lyrics_pages
    )
    roman_paused = (
        page_paused
        or lyrics_paused
        or page.page_id in state.held_roman_pages
    )

    out_texts: Dict[str, dict] = {}
    by_role = {role: (vid, linked) for role, vid, linked in page.texts}

    def judge(role: str, vid: str) -> dict:
        if page_paused:
            return {"shown": False, "reason": "page_paused", "wouldWithhold": "page_paused"}
        if vid in state.paused_versions or (role == "original" and lyrics_paused) or (role == "roman" and roman_paused):
            return {"shown": False, "reason": "paused", "wouldWithhold": "paused"}
        if vid in state.pending_versions:
            return {"shown": False, "reason": "pending_review", "wouldWithhold": "pending_review"}
        ok, reason = check_approval(vid, page.page_id, state, ctx)
        if enforcing:
            return {"shown": ok, "reason": None if ok else reason, "wouldWithhold": None if ok else reason}
        return {"shown": True, "reason": None, "wouldWithhold": None if ok else reason}

    original = by_role.get("original")
    if original:
        out_texts["original"] = {"versionId": original[0], **judge("original", original[0])}
    for role, (vid, linked) in by_role.items():
        if role == "original":
            continue
        own = judge(role, vid)
        src = out_texts.get(linked or "original")
        if lyrics_paused and not page_paused:
            own = {"shown": False, "reason": "source_paused", "wouldWithhold": "source_paused"}
        elif src is not None:
            if not src["shown"] and own["shown"]:
                own = {"shown": False, "reason": "source_withheld", "wouldWithhold": src["wouldWithhold"]}
            elif src["wouldWithhold"] and not own["wouldWithhold"]:
                own = {**own, "wouldWithhold": "source_would_be_withheld"}
        out_texts[role] = {"versionId": vid, **own}

    return {
        "pageId": page.page_id,
        "surface": page.surface,
        "enforcing": enforcing,
        "page": "paused" if page_paused else "available",
        "video": "paused" if video_paused else ("available" if page.video_ids else "none"),
        "texts": out_texts,
    }


def summarize(
    pages: Sequence[PageRef],
    state: PolicyState,
    now: datetime,
    *,
    territory: str = "IN",
    version_page_counts: Optional[Dict[str, int]] = None,
) -> dict:
    """Impact if documented review were required for every surface today."""
    ctx_now = Context(now=now, territory=territory)
    ctx_enforced = Context(now=now, territory=territory, force_enforcement=True)
    with_lyrics = 0
    lose = 0
    lose_keep_video = 0
    roman_lost = 0
    translation_lost = 0
    reasons: Dict[str, int] = {}
    withheld_now = 0
    paused_pages = 0
    for page in pages:
        if not any(r == "original" for r, _, _ in page.texts):
            continue
        with_lyrics += 1
        current = evaluate_page(page, state, ctx_now)
        if not current["texts"]["original"]["shown"]:
            withheld_now += 1
        if current["page"] == "paused":
            paused_pages += 1
        res = evaluate_page(page, state, ctx_enforced)
        orig = res["texts"]["original"]
        if not orig["shown"]:
            lose += 1
            reasons[orig["reason"]] = reasons.get(orig["reason"], 0) + 1
            if res["video"] == "available":
                lose_keep_video += 1
        for role, t in res["texts"].items():
            if role == "roman" and not t["shown"]:
                roman_lost += 1
            if role == "translation" and not t["shown"]:
                translation_lost += 1
    return {
        "pagesWithLyrics": with_lyrics,
        "withheldNow": withheld_now,
        "pausedPages": paused_pages,
        "wouldLoseLyricsIfReviewRequired": lose,
        "ofThoseStillHaveVideoEmbed": lose_keep_video,
        "romanTextsWithheld": roman_lost,
        "translationsWithheld": translation_lost,
        "reasons": dict(sorted(reasons.items())),
    }


def page_refs_from_inventory(pages: Iterable) -> List[PageRef]:
    refs = []
    for p in pages:
        refs.append(
            PageRef(
                page_id=p.page_id,
                surface=p.surface,
                video_ids=p.video_ids,
                texts=[(t.role, t.version_id, t.linked_to) for t in p.texts],
            )
        )
    return refs
