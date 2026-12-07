"""Text-version identity for copyright review.

Two texts are the *same version* only when they are identical after Unicode
NFC normalisation and whitespace normalisation. Wording, punctuation, verse
order and numbering are preserved, so any change to the words produces a new
version that needs its own review. Titles, deities and video ids never take
part in grouping.

`page_digest` is the identity the mobile app can compute itself (Dart has no
NFC), so it skips NFC and only normalises whitespace. The whitespace set is the
Unicode White_Space property and must stay identical to
`lib/domain/rights/lyric_fingerprint.dart`.
"""
from __future__ import annotations

import hashlib
import re
import unicodedata
from typing import Iterable, List, Sequence, Set, Tuple

WHITESPACE_CHARS = (
    "\u0009\u000a\u000b\u000c\u000d\u0020\u0085\u00a0\u1680"
    "\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a"
    "\u2028\u2029\u202f\u205f\u3000"
)
_WS_RE = re.compile("[" + re.escape(WHITESPACE_CHARS) + "]+")

# Used only for *similarity hints*, never for identity.
_PUNCT_RE = re.compile(r"[।॥|,.;:!?'\"“”‘’()\[\]{}\-–—~*_/\\0-9०-९]+")


def normalize_whitespace(text: str) -> str:
    return _WS_RE.sub(" ", text or "").strip(" ")


def canonical_text(stanzas: Iterable[str]) -> str:
    """Whitespace-normalised text of a version, verse order preserved."""
    parts = [normalize_whitespace(s) for s in stanzas]
    return " ".join(p for p in parts if p)


def content_hash(stanzas: Iterable[str]) -> str:
    """Grouping key: NFC + whitespace normalisation, full sha256 hex."""
    nfc = unicodedata.normalize("NFC", canonical_text(stanzas))
    return hashlib.sha256(normalize_whitespace(nfc).encode("utf-8")).hexdigest()


def version_id_for(hash_hex: str) -> str:
    return "v_" + hash_hex[:20]


def page_digest(stanzas: Iterable[str]) -> str:
    """Client-verifiable digest: whitespace normalisation only, 32 hex chars."""
    return hashlib.sha256(canonical_text(stanzas).encode("utf-8")).hexdigest()[:32]


def nfc_page_digest(stanzas: Iterable[str]) -> str:
    """Digest of the NFC form, so a client holding NFC text also matches."""
    nfc = unicodedata.normalize("NFC", canonical_text(stanzas))
    return hashlib.sha256(normalize_whitespace(nfc).encode("utf-8")).hexdigest()[:32]


def _tokens(text: str) -> List[str]:
    cleaned = _PUNCT_RE.sub(" ", unicodedata.normalize("NFC", text).lower())
    return [t for t in normalize_whitespace(cleaned).split(" ") if t]


def shingles(text: str, size: int = 3) -> Set[Tuple[str, ...]]:
    toks = _tokens(text)
    if len(toks) < size:
        return {tuple(toks)} if toks else set()
    return {tuple(toks[i : i + size]) for i in range(len(toks) - size + 1)}


def punctuation_insensitive_key(text: str) -> str:
    return " ".join(_tokens(text))


def similarity_flags(
    versions: Sequence[Tuple[str, str]],
    *,
    jaccard_threshold: float = 0.6,
    containment_threshold: float = 0.9,
    max_posting: int = 60,
) -> List[dict]:
    """Pairs of *different* versions that look related, for manual review.

    `versions` is a list of (version_id, canonical_text). Flags are hints only:
    the versions stay separate whatever the score.
    """
    shingle_sets = {vid: shingles(text) for vid, text in versions}
    punct_keys = {vid: punctuation_insensitive_key(text) for vid, text in versions}
    postings: dict = {}
    for vid, sh in shingle_sets.items():
        for s in sh:
            postings.setdefault(s, []).append(vid)

    candidate_counts: dict = {}
    for vids in postings.values():
        if len(vids) < 2 or len(vids) > max_posting:
            continue
        for i, a in enumerate(vids):
            for b in vids[i + 1 :]:
                key = (a, b) if a < b else (b, a)
                candidate_counts[key] = candidate_counts.get(key, 0) + 1

    # Versions that differ only in punctuation/numbering share no rare shingle
    # when they are very short, so pair them through the punctuation-free key.
    by_punct: dict = {}
    for vid, key in punct_keys.items():
        if key:
            by_punct.setdefault(key, []).append(vid)
    for vids in by_punct.values():
        for i, a in enumerate(vids):
            for b in vids[i + 1 :]:
                key = (a, b) if a < b else (b, a)
                candidate_counts.setdefault(key, 0)

    flags: List[dict] = []
    for (a, b) in candidate_counts:
        sa, sb = shingle_sets[a], shingle_sets[b]
        if not sa or not sb:
            continue
        inter = len(sa & sb)
        jaccard = inter / len(sa | sb)
        a_in_b = inter / len(sa)
        b_in_a = inter / len(sb)
        reason = None
        if punct_keys[a] == punct_keys[b]:
            reason = "same_words_different_punctuation_or_numbering"
        elif a_in_b >= containment_threshold and len(sb) > len(sa):
            reason = "second_may_add_verses_to_first"
        elif b_in_a >= containment_threshold and len(sa) > len(sb):
            reason = "first_may_add_verses_to_second"
        elif jaccard >= jaccard_threshold:
            reason = "overlapping_wording"
        if reason:
            if reason == "first_may_add_verses_to_second":
                a, b = b, a
                reason = "second_may_add_verses_to_first"
            flags.append(
                {
                    "versionA": a,
                    "versionB": b,
                    "reason": reason,
                    "jaccard": round(jaccard, 3),
                }
            )
    flags.sort(key=lambda f: (-f["jaccard"], f["versionA"], f["versionB"]))
    return flags
