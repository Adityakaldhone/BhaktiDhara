"""Watch tab: YouTube channels whose new uploads join the feed by themselves.

No YouTube API key is needed. Every channel has a public feed of its newest 15
uploads (https://www.youtube.com/feeds/videos.xml?channel_id=...), and that
feed already says which uploads are Shorts (their link is /shorts/<id>).
Each new video is checked with YouTube oEmbed before it is added, so private
or non-embeddable videos never reach the app. The videos are only ever played
in YouTube's own embedded player: nothing is downloaded or re-uploaded.

Two kinds of channel:
  * trusted (yours, friends'): new uploads go live straight away.
  * review (any other relevant channel): new uploads wait as "pending" until
    approved in the admin panel. Uploads whose titles have no devotional word
    at all are marked "skipped" instead, so the review list stays short.
"""
from __future__ import annotations

import asyncio
import logging
import os
import re
import xml.etree.ElementTree as ET
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, List, Optional

import aiosqlite
import httpx
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel

from app.database import DB_PATH, log_admin_action, utc_now_iso
import app.watch as watch

logger = logging.getLogger("bhaktidhara.watch.channels")

STATUSES = ("live", "pending", "skipped", "blocked")
CHANNEL_ID_RE = re.compile(r"\b(UC[A-Za-z0-9_-]{22})\b")
HANDLE_RE = re.compile(r"(?:youtube\.com/|^|\s)@([A-Za-z0-9._-]{3,100})")
LEGACY_PATH_RE = re.compile(r"youtube\.com/((?:c|user)/[A-Za-z0-9._-]{1,100})")
FEED_URL = "https://www.youtube.com/feeds/videos.xml"

# A channel's public feed lists only its newest 15 uploads. YouTube keeps two
# more playlists per channel, its short videos (UUSH…) and its long ones
# (UULF…), each with a feed of its own newest 15: read together, up to 30.
SHORTS_PLAYLIST, LONG_PLAYLIST = "UUSH", "UULF"

# With a YouTube Data API key (backend/.env) the whole upload history is read
# too, up to this many of each kind. Without one, the feeds above are all.
API_URL = "https://www.googleapis.com/youtube/v3/playlistItems"
HISTORY_PER_KIND = 100


def youtube_api_key() -> str:
    return os.getenv("YOUTUBE_API_KEY", "").strip()
MAX_FEED_BYTES = 2 * 1024 * 1024
MAX_PAGE_BYTES = 3 * 1024 * 1024
RECHECK_AFTER = timedelta(days=25)  # YouTube's rule: refresh stored data within 30 days
RECHECK_BATCH = 150
HEADERS = {"User-Agent": "Mozilla/5.0 (compatible; BhaktiDhara/1.0; +https://bhaktidharaapp.in)",
           "Accept-Language": "en"}
NS = {"a": "http://www.w3.org/2005/Atom", "yt": "http://www.youtube.com/xml/schemas/2015",
      "media": "http://search.yahoo.com/mrss/"}

# Deity keys are the app's own (lib/data/datasources/bhakti_deity_catalog.dart).
# Checked in this order: the first match wins, so specific names come first.
DEITY_WORDS: List[tuple] = [
    ("Gajanan Maharaj", ["gajanan maharaj", "गजानन महाराज", "शेगाव", "shegaon"]),
    ("Swami Samarth", ["swami samarth", "स्वामी समर्थ", "akkalkot", "अक्कलकोट"]),
    ("Sai Baba", ["sai baba", "saibaba", "shirdi", "साई", "साईं", "शिर्डी"]),
    ("Khatu Shyam", ["khatu shyam", "khatushyam", "खाटू श्याम", "खाटू"]),
    ("Lord Ganesha", ["ganesh", "ganpati", "ganapati", "vinayak", "ganesha", "गणेश", "गणपती", "गणपति",
                      "विनायक", "बाप्पा", "सुखकर्ता", "अथर्वशीर्ष", "atharvashirsha"]),
    ("Lord Hanuman", ["hanuman", "bajrang", "maruti", "हनुमान", "बजरंग", "मारुती", "अंजनी"]),
    ("Lord Vitthal", ["vitthal", "vithoba", "pandurang", "pandharpur", "विठ्ठल", "विठोबा", "पांडुरंग", "पंढरी"]),
    ("Lord Datta", ["dattatreya", "datta guru", "दत्तात्रेय", "दत्त गुरु", "गुरुदेव दत्त", "दिगंबरा"]),
    ("Lord Khandoba", ["khandoba", "malhari", "jejuri", "खंडोबा", "मल्हारी", "जेजुरी"]),
    ("Lord Shani", ["shani dev", "shani", "शनि", "शनी"]),
    ("Lord Shiva", ["shiv", "shiva", "shivaya", "shivay", "shiv ji", "mahadev", "bholenath", "shankar", "mahakal", "shambhu", "शिव",
                    "महादेव", "भोले", "शंकर", "शंभू", "शम्भू", "महाकाल", "नमः शिवाय"]),
    ("Lord Krishna", ["krishna", "kanha", "kanhaji", "govind", "gopal", "murli", "shyam", "govardhan",
                      "goverdhan", "vrindavan", "barsana", "कृष्ण", "कान्हा", "गोविंद", "गोपाल",
                      "मुरली", "श्याम"]),
    ("Radha", ["radha", "radhe", "radhakrishna", "radhekrishna", "radhey", "राधा", "राधे"]),
    ("Lord Rama", ["shri ram", "sri ram", "jai shree ram", "jai shri ram", "ram ji", "ramji", "ram", "ramayan",
                   "sitaram", "siyaram", "raghupati", "ayodhya", "ram lalla", "ramlala", "राम", "रघुपति", "सीताराम",
                   "सियाराम", "रामायण", "अयोध्या"]),
    ("Goddess Lakshmi", ["lakshmi", "laxmi", "mahalaxmi", "mahalakshmi", "ambabai", "kolhapur", "लक्ष्मी",
                         "महालक्ष्मी", "अंबाबाई", "करवीर"]),
    ("Goddess Tuljabhavani", ["tulja bhavani", "tuljabhavani", "तुळजा भवानी", "तुळजाभवानी", "भवानी"]),
    ("Goddess Durga", ["durga", "ambe", "devi", "maiya", "mata rani", "मैया", "माता रानी", "देवी", "navratri", "sherawali", "दुर्गा", "अंबे", "नवरात्र", "शेरावाली"]),
    ("Lord Vishnu", ["vishnu", "narayan", "विष्णु", "विष्णू", "नारायण"]),
    ("Lord Venkatesh", ["venkatesh", "tirupati", "balaji", "व्यंकटेश", "वेंकटेश", "तिरुपती", "बालाजी"]),
]
DEVOTIONAL_WORDS = [
    "aarti", "arti", "bhajan", "katha", "mantra", "stotra", "chalisa", "kirtan", "abhang", "bhakti",
    "puja", "pooja", "jaap", "jap", "satsang", "pravachan", "stuti", "naam", "dhun", "shloka",
    "आरती", "भजन", "कथा", "मंत्र", "स्तोत्र", "चालीसा", "कीर्तन", "अभंग", "भक्ति", "भक्ती", "पूजा",
    "जप", "सत्संग", "प्रवचन", "स्तुति", "स्तुती", "नाम", "धून", "श्लोक", "जय",
    # Short English words that need a whole-word match ("god", not "Godzilla").
    "god", "gods", "goddess", "heaven", "temple", "holi", "devi", "muni", "yama", "diwali",
    "deepavali", "navratri", "dussehra", "dasara", "devotional", "chhath", "chhat", "kedarnath", "badrinath",
    "vaishno", "amarnath", "somnath", "jyotirling", "sawan", "savan", "kanwar", "kawad", "sita", "veda", "vedas", "bhaktigeet", "bhaktigeete", "bhaktigeete",
    "bhakti geet", "kuldevi", "kuldevta", "kulswami", "kuldaivat", "mauli", "jogwa", "gondhal", "palkhi", "wari",
    # Marathi and folk deities that have no picture of their own in the app.
    "kalubai", "ekvira", "ekavira", "jogeshwari", "yamai", "renuka", "saptashrungi", "mhasoba", "biroba",
    "jyotiba", "jotiba", "sidhnath", "siddhnath", "bhojling", "bhairav", "bhairavnath", "dnyaneshwar",
    "tukaram", "namdev", "eknath", "sant",
    "भक्तीगीत", "भक्तिगीत", "भक्ती गीत", "कुलदेवी", "कुलदैवत", "कुलस्वामी", "कुलस्वामिनी", "माऊली", "माउली", "जोगवा",
    "गोंधळ", "पालखी", "वारी", "काळूबाई", "काळुबाई", "एकवीरा", "एकविरा", "जोगेश्वरी", "यमाई", "रेणुका", "सप्तशृंगी",
    "म्हसोबा", "बिरोबा", "ज्योतिबा", "जोतिबा", "सिद्धनाथ", "सिध्दनाथ", "भोजलिंग", "भोजलींग", "भैरव", "भैरवनाथ",
    "ज्ञानेश्वर", "तुकाराम", "नामदेव", "एकनाथ", "संत",
]

# Epics, puranas and their people: story channels rarely name a deity in the
# title. Matched at the start of a word, so "mahabharat" also finds
# "mahabharata" and "#mahabharatha".
STORY_STEMS = [
    "mahabharat", "ramayan", "ramcharit", "puran", "bhagwat", "bhagavat", "gita", "geeta", "upanishad",
    "vedic", "sanatan", "hindu", "mytholog", "dharma", "devta", "devata", "rishi",
    "avatar", "asura", "rakshas", "yaksh", "apsara", "swarg", "naraka", "kailash", "vaikunth",
    "pandav", "kaurav", "bhishma", "karna", "arjun", "draupadi", "kunti", "yudhishthir", "bheem",
    "duryodhan", "drona", "shakuni", "abhimanyu", "eklavya", "shantanu", "ganga", "kurukshetra",
    "ravan", "lakshman", "hanumant", "vibhishan", "kumbhkaran", "meghnad",
    "narasimha", "narsimha", "narsingh", "prahlad", "holika", "hiranyakashyap", "dhruv", "vaman",
    "parshuram", "parashuram", "samudra manthan", "yamraj", "chitragupt",
    "indra", "brahma", "narad", "markandey", "savitri", "nachiket", "kaliyug", "satyug", "dwapar",
    "treta", "karma", "moksha", "vanvas", "vanvaas", "swayamvar", "yagya", "yajna", "tapasya",
    "mandir", "janmashtami", "shivratri",
    # Marathi adds endings to names ("Ambabaichi", "Jyotibachya").
    "ambabai", "kalubai", "ekvira", "jyotiba", "jotiba", "sidhnath", "khandob", "vitthal", "pandurang",
    "bhai dooj", "bhaubeej", "raksha bandhan", "ekadashi", "purnima", "chaturthi", "makar sankranti",
    "वनवास", "स्वयंवर", "यज्ञ", "तपस्या", "मंदिर", "दिवाली", "होली", "नवरात्रि", "दशहरा",
    "जन्माष्टमी", "शिवरात्रि", "भाई दूज", "एकादशी", "पूर्णिमा", "चतुर्थी",
    "महाभारत", "रामायण", "पुराण", "भागवत", "गीता", "वेद", "उपनिषद", "सनातन", "धर्म", "देवता", "देवी",
    "ऋषि", "मुनि", "अवतार", "असुर", "राक्षस", "स्वर्ग", "नरक", "पांडव", "कौरव", "भीष्म", "कर्ण",
    "अर्जुन", "द्रौपदी", "कुंती", "रावण", "सीता", "लक्ष्मण", "नरसिंह", "प्रह्लाद", "होलिका",
    "समुद्र मंथन", "यमराज", "इंद्र", "ब्रह्मा", "नारद", "कलियुग", "श्राप", "कवच",
]


def _has_stem(text: str, stem: str) -> bool:
    if stem.isascii():
        return re.search(rf"(?<![a-z]){re.escape(stem)}", text) is not None
    return stem in text


def _has_word(text: str, word: str) -> bool:
    if word.isascii():
        return re.search(rf"(?<![a-z]){re.escape(word)}(?![a-z])", text) is not None
    return word in text  # Devanagari: plain substring


def guess_deity(title: str) -> str:
    text = (title or "").lower()
    for key, words in DEITY_WORDS:
        if any(_has_word(text, w) for w in words):
            return key
    return ""


# What kind of video a title is, for the Watch home's "काय पाहायचे?" lanes.
# First match wins, so "Ganesh Aarti Mantra" is an aarti.
TOPIC_WORDS = [
    ("aarti", ["aarti", "arti", "aarati", "आरती"]),
    ("mantra", ["mantra", "mantras", "stotra", "stotram", "jaap", "jap", "shloka", "shlok", "stuti", "naamjap",
                "मंत्र", "मन्त्र", "स्तोत्र", "जप", "श्लोक", "स्तुति", "स्तुती", "नामजप"]),
    ("bhajan", ["bhajan", "bhajans", "kirtan", "abhang", "chalisa", "dhun", "song", "songs", "geet", "bhakti geet",
                "भजन", "कीर्तन", "अभंग", "चालीसा", "धून", "गीत", "गाणे", "गाणी"]),
    # Numbered series ("Episode 16", "भाग 3") are stories told in parts.
    ("katha", ["katha", "kathayen", "kahani", "kahaniyan", "kahaniya", "story", "stories", "pravachan", "episode",
               "episodes", "leela", "lila", "adhyay", "कथा", "कथाएं", "कहानी", "कहानियां", "गोष्ट", "गोष्टी",
               "प्रवचन", "एपिसोड", "भाग ", "लीला", "अध्याय"]),
]
TOPICS = [t for t, _ in TOPIC_WORDS]


def guess_topic(title: str) -> str:
    text = (title or "").lower()
    for topic, words in TOPIC_WORDS:
        if any(_has_word(text, w) for w in words):
            return topic
    # Epics and their people are told as stories.
    if any(_has_stem(text, w) for w in STORY_STEMS):
        return "katha"
    return ""


# Hashtags run words together ("#meremahadev", "#chhathpuja"): inside one, a
# name is looked for anywhere. Only names this long, so "ram" doesn't turn up
# in "#instagram".
_HASHTAG_MIN = 5


def _in_hashtags(text: str) -> bool:
    tags = re.findall(r"#(\w+)", text)
    if not tags:
        return False
    names = [w for _, ws in DEITY_WORDS for w in ws] + DEVOTIONAL_WORDS + STORY_STEMS
    names = [w.replace(" ", "") for w in names if w.isascii() and len(w.replace(" ", "")) >= _HASHTAG_MIN]
    return any(n in tag for tag in tags for n in names)


def is_devotional(title: str) -> bool:
    text = (title or "").lower()
    if guess_deity(text):
        return True
    if any(_has_word(text, w) for w in DEVOTIONAL_WORDS):
        return True
    if any(_has_stem(text, w) for w in STORY_STEMS):
        return True
    return _in_hashtags(text)


# ── Talking to YouTube (public pages only) ───────────────────────────────────

# YouTube sends EU visitors (our server is in Germany) to a cookie-consent
# page first. SOCS=CAI is the cookie its "Reject all" button sets.
CONSENT_COOKIES = {"SOCS": "CAI"}


async def _get(client: httpx.AsyncClient, url: str, limit: int, **kw) -> httpx.Response:
    res = await client.get(url, headers=HEADERS, cookies=CONSENT_COOKIES, follow_redirects=True, **kw)
    if len(res.content) > limit:
        raise ValueError("YouTube's answer was unexpectedly large")
    return res


def _meta(html: str, prop: str) -> str:
    m = re.search(rf'<meta (?:property|name)="{re.escape(prop)}" content="([^"]*)"', html)
    return _unescape(m.group(1)) if m else ""


def _unescape(text: str) -> str:
    import html as _html
    return _html.unescape(text or "").strip()


async def resolve_channel(text: str) -> Dict[str, str]:
    """Channel id, name, picture and @handle from what the admin pasted: a
    channel link, an @handle, a UC… id, or a link to one of its videos.
    Only youtube.com addresses that this code builds itself are fetched."""
    text = (text or "").strip()
    if not text:
        raise ValueError("Paste a channel link or @handle")
    page_url: Optional[str] = None
    channel_id = None
    m = CHANNEL_ID_RE.search(text)
    if m:
        channel_id = m.group(1)
        page_url = f"https://www.youtube.com/channel/{channel_id}"
    elif HANDLE_RE.search(text):
        page_url = f"https://www.youtube.com/@{HANDLE_RE.search(text).group(1)}"
    elif LEGACY_PATH_RE.search(text):
        page_url = f"https://www.youtube.com/{LEGACY_PATH_RE.search(text).group(1)}"
    else:
        video_id = watch.parse_youtube_id(text)
        if not video_id:
            raise ValueError("Not a YouTube channel link, @handle or video link")
        async with httpx.AsyncClient(timeout=12) as client:
            res = await client.get("https://www.youtube.com/oembed", headers=HEADERS,
                                   params={"url": f"https://www.youtube.com/watch?v={video_id}", "format": "json"})
        if res.status_code != 200:
            raise ValueError("Could not find that video's channel")
        author = str(res.json().get("author_url", ""))
        hm = HANDLE_RE.search(author)
        cm = CHANNEL_ID_RE.search(author)
        if cm:
            channel_id = cm.group(1)
            page_url = f"https://www.youtube.com/channel/{channel_id}"
        elif hm:
            page_url = f"https://www.youtube.com/@{hm.group(1)}"
        else:
            raise ValueError("Could not find that video's channel")

    title = avatar = handle = ""
    try:
        async with httpx.AsyncClient(timeout=15) as client:
            res = await _get(client, page_url, MAX_PAGE_BYTES)
        if res.status_code == 200 and "consent." not in str(res.url):
            html = res.text
            canon = re.search(r'<link rel="canonical" href="https://www\.youtube\.com/channel/(UC[A-Za-z0-9_-]{22})"', html)
            if canon:
                channel_id = canon.group(1)
            title = _meta(html, "og:title")
            avatar = _meta(html, "og:image")
            hm = re.search(r'"canonicalBaseUrl":"/@([A-Za-z0-9._-]+)"', html) or HANDLE_RE.search(page_url)
            handle = hm.group(1) if hm else ""
    except (httpx.HTTPError, ValueError) as e:
        logger.info("Channel page %s not read: %s", page_url, e)
    if not channel_id:
        raise ValueError("Could not read that channel from YouTube. Paste its youtube.com/channel/UC… link instead.")
    if not avatar.startswith("https://"):
        avatar = ""
    if not title:
        entries, feed_title = await fetch_feed(channel_id)
        title = feed_title
    return {"channel_id": channel_id, "title": title[:120], "avatar_url": avatar[:500], "handle": handle[:100]}


async def _read_feed(client: httpx.AsyncClient, params: Dict[str, str]) -> tuple:
    res = await _get(client, FEED_URL, MAX_FEED_BYTES, params=params)
    if res.status_code == 404:
        raise ValueError("YouTube has no channel with that id")
    if res.status_code != 200:
        raise ValueError(f"YouTube answered {res.status_code}")
    root = ET.fromstring(res.content)
    name = root.findtext("a:author/a:name", default="", namespaces=NS) or root.findtext("a:title", default="", namespaces=NS)
    entries = []
    for e in root.findall("a:entry", NS):
        vid = e.findtext("yt:videoId", default="", namespaces=NS)
        if not watch.YOUTUBE_ID_RE.match(vid or ""):
            continue
        link = e.find("a:link[@rel='alternate']", NS)
        href = link.get("href", "") if link is not None else ""
        entries.append({
            "video_id": vid,
            "title": (e.findtext("a:title", default="", namespaces=NS) or "").strip()[:200],
            "published": (e.findtext("a:published", default="", namespaces=NS) or "").strip()[:40],
            "short": "/shorts/" in href,
        })
    return entries, (name or "").strip()


async def _api_history(client: httpx.AsyncClient, tail: str, key: str) -> List[Dict[str, Any]]:
    """The channel's older uploads from the YouTube Data API: one quota unit
    per 50 videos. The key goes in a header, so it never shows in logs."""
    out: List[Dict[str, Any]] = []
    for prefix, short in ((SHORTS_PLAYLIST, True), (LONG_PLAYLIST, False)):
        token, got = "", 0
        while got < HISTORY_PER_KIND:
            params = {"part": "snippet,contentDetails", "maxResults": "50", "playlistId": prefix + tail}
            if token:
                params["pageToken"] = token
            res = await client.get(API_URL, params=params, headers={"X-Goog-Api-Key": key})
            if res.status_code == 404:
                break  # the channel has none of this kind
            if res.status_code != 200:
                logger.warning("YouTube API answered %s for %s", res.status_code, prefix + tail)
                break
            data = res.json()
            for item in data.get("items", []):
                details, snippet = item.get("contentDetails") or {}, item.get("snippet") or {}
                vid, title = details.get("videoId", ""), (snippet.get("title") or "").strip()
                if not watch.YOUTUBE_ID_RE.match(vid or "") or title in ("Private video", "Deleted video"):
                    continue
                out.append({"video_id": vid, "title": title[:200], "short": short,
                            "published": (details.get("videoPublishedAt") or snippet.get("publishedAt") or "")[:40]})
                got += 1
            token = data.get("nextPageToken") or ""
            if not token:
                break
    return out


async def fetch_feed(channel_id: str, deep: bool = False) -> tuple:
    """(entries, channel name), newest first: the channel's feed plus its
    short-video and long-video feeds, and with [deep] and an API key its
    older uploads too. The two playlists also say which videos are short."""
    async with httpx.AsyncClient(timeout=15) as client:
        entries, name = await _read_feed(client, {"channel_id": channel_id})
        found = {e["video_id"]: e for e in entries}
        tail = channel_id[2:]
        extra: List[Dict[str, Any]] = []
        for prefix, short in ((SHORTS_PLAYLIST, True), (LONG_PLAYLIST, False)):
            try:
                more, _ = await _read_feed(client, {"playlist_id": prefix + tail})
            except (httpx.HTTPError, ValueError, ET.ParseError):
                continue  # a channel with no shorts has no shorts playlist
            for e in more:
                e["short"] = short
            extra += more
        key = youtube_api_key()
        if deep and key:
            try:
                extra += await _api_history(client, tail, key)
            except (httpx.HTTPError, ValueError) as e:
                logger.warning("YouTube API history for %s not read: %s", channel_id, e)
        for e in extra:
            if e["video_id"] in found:
                found[e["video_id"]]["short"] = e["short"]
            else:
                found[e["video_id"]] = e
    ordered = sorted(found.values(), key=lambda e: e["published"], reverse=True)
    return ordered, name


# ── Sync ─────────────────────────────────────────────────────────────────────

def _channel_json(row, counts: Dict[str, Dict[str, int]]) -> Dict[str, Any]:
    c = counts.get(row["channel_id"], {})
    return {
        "id": row["id"], "channelId": row["channel_id"], "handle": row["handle"], "title": row["title"],
        "avatarUrl": row["avatar_url"], "trusted": bool(row["trusted"]), "active": bool(row["active"]),
        "deity": row["deity"], "lang": row["lang"], "lastSyncedAt": row["last_synced_at"],
        "lastError": row["last_error"], "createdAt": row["created_at"],
        "live": c.get("live", 0), "pending": c.get("pending", 0), "skipped": c.get("skipped", 0),
        # The owner switched off embedding (or it is private): no app can play these.
        "blocked": c.get("blocked", 0),
        "url": f"https://www.youtube.com/channel/{row['channel_id']}",
    }


async def sync_channel(channel: Dict[str, Any], deep: bool = False) -> Dict[str, int]:
    """Adds the channel's new uploads. Returns how many went where. [deep]
    also reads older uploads when a YouTube API key is set."""
    result = {"live": 0, "pending": 0, "skipped": 0, "blocked": 0}
    try:
        entries, feed_name = await fetch_feed(channel["channel_id"], deep=deep)
    except (httpx.HTTPError, ValueError, ET.ParseError) as e:
        async with aiosqlite.connect(DB_PATH) as db:
            await db.execute("UPDATE watch_channels SET last_error = ?, last_synced_at = ? WHERE id = ?",
                             (str(e)[:300], utc_now_iso(), channel["id"]))
            await db.commit()
        raise ValueError(str(e)) from e

    async with aiosqlite.connect(DB_PATH) as db:
        ids = [e["video_id"] for e in entries]
        known = set()
        if ids:
            marks = ",".join("?" * len(ids))
            async with db.execute(f"SELECT youtube_id FROM watch_videos WHERE youtube_id IN ({marks})", ids) as cur:
                known = {r[0] for r in await cur.fetchall()}

    name = channel["title"] or feed_name
    now = utc_now_iso()
    for e in entries:
        if e["video_id"] in known:
            continue
        try:
            await watch.youtube_oembed(e["video_id"])
            if channel["trusted"]:
                state = "live"
            else:
                state = "pending" if is_devotional(e["title"]) else "skipped"
        except ValueError as err:
            if "reach YouTube" in str(err):
                continue  # try again next time
            state = "blocked"  # private, removed or embedding switched off
        deity = channel["deity"] or guess_deity(e["title"])
        async with aiosqlite.connect(DB_PATH) as db:
            try:
                await db.execute(
                    """INSERT INTO watch_videos
                       (kind, youtube_id, title_mr, title_hi, title_en, channel, channel_id, deity, lang, vertical,
                        source_note, status, published_at, checked_at, created_at)
                       VALUES ('youtube', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
                    (e["video_id"], e["title"], e["title"], e["title"], name[:120], channel["channel_id"], deity,
                     channel["lang"] or "all", int(e["short"]), f"YouTube embed · {name[:100]} (channel sync)",
                     state, e["published"], now, now),
                )
                await db.commit()
                result[state] += 1
            except aiosqlite.IntegrityError:
                pass  # added meanwhile
    result["pending"] += await reconsider_skipped(channel)
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute("UPDATE watch_channels SET last_error = '', last_synced_at = ?, title = COALESCE(NULLIF(title, ''), ?) WHERE id = ?",
                         (now, feed_name[:120], channel["id"]))
        await db.commit()
    return result


async def reconsider_skipped(channel: Dict[str, Any]) -> int:
    """Videos the title filter skipped go back to review once the word list
    accepts them. Videos the admin skipped by hand stay skipped."""
    moved = 0
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            "SELECT id, title_en, deity FROM watch_videos WHERE channel_id = ? AND status = 'skipped' "
            "AND COALESCE(skipped_by_admin, 0) = 0",
            (channel["channel_id"],),
        ) as cur:
            rows = await cur.fetchall()
        for vid, title, deity in rows:
            if is_devotional(title or ""):
                await db.execute(
                    "UPDATE watch_videos SET status = 'pending', deity = ? WHERE id = ?",
                    (deity or channel.get("deity") or guess_deity(title or ""), vid),
                )
                moved += 1
        await db.commit()
    return moved


async def recheck_stale_videos(limit: int = RECHECK_BATCH) -> int:
    """Asks YouTube again about videos last checked over 25 days ago: titles
    are refreshed, and ones gone private or no longer embeddable are hidden."""
    cutoff = (datetime.now(timezone.utc) - RECHECK_AFTER).isoformat()
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute(
            """SELECT id, youtube_id FROM watch_videos
               WHERE kind = 'youtube' AND status IN ('live', 'pending') AND (checked_at = '' OR checked_at < ?)
               ORDER BY checked_at LIMIT ?""", (cutoff, limit)) as cur:
            rows = await cur.fetchall()
    done = 0
    for row in rows:
        try:
            meta = await watch.youtube_oembed(row["youtube_id"])
            # Titles someone translated by hand stay; copies of the YouTube title follow it.
            sets = ("title_mr = CASE WHEN title_mr = title_en THEN ? ELSE title_mr END, "
                    "title_hi = CASE WHEN title_hi = title_en THEN ? ELSE title_hi END, "
                    "title_en = ?, checked_at = ?")
            args = [meta["title"], meta["title"], meta["title"], utc_now_iso()]
        except ValueError as err:
            if "reach YouTube" in str(err):
                continue
            sets, args = "status = 'blocked', checked_at = ?", [utc_now_iso()]
        async with aiosqlite.connect(DB_PATH) as db:
            await db.execute(f"UPDATE watch_videos SET {sets} WHERE id = ?", (*args, row["id"]))
            await db.commit()
        done += 1
    return done


BLOCKED_RECHECK_AFTER = timedelta(days=7)


async def recheck_blocked(limit: int = RECHECK_BATCH) -> int:
    """Owners sometimes switch embedding back on: a week after a video was
    found unplayable, ask YouTube again. Ones that play now go live (from a
    trusted channel) or to review."""
    cutoff = (datetime.now(timezone.utc) - BLOCKED_RECHECK_AFTER).isoformat()
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute(
            """SELECT v.id, v.youtube_id, COALESCE(c.trusted, 1) AS trusted FROM watch_videos v
               LEFT JOIN watch_channels c ON c.channel_id = v.channel_id
               WHERE v.kind = 'youtube' AND v.status = 'blocked' AND (v.checked_at = '' OR v.checked_at < ?)
               ORDER BY v.checked_at LIMIT ?""", (cutoff, limit)) as cur:
            rows = await cur.fetchall()
    back = 0
    for row in rows:
        try:
            await watch.youtube_oembed(row["youtube_id"])
            sets, args = "status = ?, checked_at = ?", ["live" if row["trusted"] else "pending", utc_now_iso()]
            back += 1
        except ValueError as err:
            if "reach YouTube" in str(err):
                continue
            sets, args = "checked_at = ?", [utc_now_iso()]
        async with aiosqlite.connect(DB_PATH) as db:
            await db.execute(f"UPDATE watch_videos SET {sets} WHERE id = ?", (*args, row["id"]))
            await db.commit()
    return back


_sync_lock = asyncio.Lock()
_history_tasks: set = set()


def read_history_later(channel: Dict[str, Any]) -> bool:
    """Older uploads take a while (each is checked with YouTube), so they are
    read after the admin's request has answered. Needs the API key."""
    if not youtube_api_key():
        return False

    async def run():
        try:
            await sync_channel(channel, deep=True)
        except Exception as e:  # noqa: BLE001 - background work must not crash the server
            logger.warning("Older uploads of %s not read: %s", channel.get("channel_id"), e)

    task = asyncio.create_task(run())
    _history_tasks.add(task)
    task.add_done_callback(_history_tasks.discard)
    return True


async def run_watch_sync() -> Dict[str, Any]:
    """Scheduled every 3 hours: every switched-on channel, then the recheck."""
    if _sync_lock.locked():
        return {"skipped": "already running"}
    async with _sync_lock:
        async with aiosqlite.connect(DB_PATH) as db:
            db.row_factory = aiosqlite.Row
            async with db.execute("SELECT * FROM watch_channels WHERE active = 1") as cur:
                channels = [dict(r) for r in await cur.fetchall()]
        totals = {"channels": len(channels), "live": 0, "pending": 0, "errors": 0}
        for ch in channels:
            try:
                r = await sync_channel(ch, deep=True)
                totals["live"] += r["live"]
                totals["pending"] += r["pending"]
            except ValueError as e:
                totals["errors"] += 1
                logger.warning("Watch sync of %s failed: %s", ch["channel_id"], e)
            await asyncio.sleep(1)  # be gentle with YouTube
        totals["rechecked"] = await recheck_stale_videos()
        totals["unblocked"] = await recheck_blocked()
        logger.info("Watch sync: %s", totals)
        return totals


# ── Admin API ────────────────────────────────────────────────────────────────

class ChannelCreate(BaseModel):
    input: str
    trusted: bool = False
    deity: str = ""
    lang: str = "all"


class ChannelUpdate(BaseModel):
    trusted: Optional[bool] = None
    active: Optional[bool] = None
    deity: Optional[str] = None
    lang: Optional[str] = None


async def _counts() -> Dict[str, Dict[str, int]]:
    out: Dict[str, Dict[str, int]] = {}
    async with aiosqlite.connect(DB_PATH) as db:
        async with db.execute(
            "SELECT channel_id, status, COUNT(*) FROM watch_videos WHERE channel_id != '' GROUP BY channel_id, status"
        ) as cur:
            for cid, st, n in await cur.fetchall():
                out.setdefault(cid, {})[st] = n
    return out


async def _channel_row(channel_db_id: int):
    async with aiosqlite.connect(DB_PATH) as db:
        db.row_factory = aiosqlite.Row
        async with db.execute("SELECT * FROM watch_channels WHERE id = ?", (channel_db_id,)) as cur:
            row = await cur.fetchone()
    if not row:
        raise HTTPException(status_code=404, detail="Channel not found")
    return row


def build_admin_router(require_admin) -> APIRouter:
    router = APIRouter(prefix="/api/v1/admin/watch", dependencies=[Depends(require_admin)])

    @router.get("/channels")
    async def admin_channels():
        counts = await _counts()
        async with aiosqlite.connect(DB_PATH) as db:
            db.row_factory = aiosqlite.Row
            async with db.execute("SELECT * FROM watch_channels ORDER BY trusted DESC, title COLLATE NOCASE") as cur:
                rows = await cur.fetchall()
        return {"channels": [_channel_json(r, counts) for r in rows]}

    @router.post("/channels")
    async def admin_add_channel(payload: ChannelCreate):
        try:
            info = await resolve_channel(payload.input)
        except (ValueError, httpx.HTTPError, ET.ParseError) as e:
            raise HTTPException(status_code=400, detail=str(e))
        try:
            async with aiosqlite.connect(DB_PATH) as db:
                cur = await db.execute(
                    """INSERT INTO watch_channels (channel_id, handle, title, avatar_url, trusted, deity, lang, created_at)
                       VALUES (?, ?, ?, ?, ?, ?, ?, ?)""",
                    (info["channel_id"], info["handle"], info["title"], info["avatar_url"], int(payload.trusted),
                     watch._clean_text(payload.deity, 60), watch._clean_lang(payload.lang), utc_now_iso()),
                )
                await db.commit()
                new_id = cur.lastrowid
        except aiosqlite.IntegrityError:
            raise HTTPException(status_code=409, detail=f"{info['title'] or info['channel_id']} is already added")
        await log_admin_action("watch_add_channel", info["channel_id"])
        row = await _channel_row(new_id)
        try:
            added = await sync_channel(dict(row))
        except ValueError as e:
            added = {"error": str(e)}
        history = "error" not in added and read_history_later(dict(row))
        return {"status": "ok", "channel": _channel_json(await _channel_row(new_id), await _counts()), "added": added,
                "readingHistory": history}

    @router.patch("/channels/{channel_db_id}")
    async def admin_update_channel(channel_db_id: int, payload: ChannelUpdate):
        row = await _channel_row(channel_db_id)
        updates: Dict[str, Any] = {}
        if payload.trusted is not None:
            updates["trusted"] = int(payload.trusted)
        if payload.active is not None:
            updates["active"] = int(payload.active)
        if payload.deity is not None:
            updates["deity"] = watch._clean_text(payload.deity, 60)
        if payload.lang is not None:
            updates["lang"] = watch._clean_lang(payload.lang)
        if updates:
            sets = ", ".join(f"{k} = ?" for k in updates)
            async with aiosqlite.connect(DB_PATH) as db:
                await db.execute(f"UPDATE watch_channels SET {sets} WHERE id = ?", (*updates.values(), channel_db_id))
                if payload.lang is not None:
                    await db.execute("UPDATE watch_videos SET lang = ? WHERE channel_id = ?", (updates["lang"], row["channel_id"]))
                await db.commit()
            await log_admin_action("watch_update_channel", row["channel_id"])
        return {"status": "ok"}

    @router.post("/channels/sync-all")
    async def admin_sync_all():
        return await run_watch_sync()

    @router.post("/channels/{channel_db_id}/sync")
    async def admin_sync_channel(channel_db_id: int):
        row = await _channel_row(channel_db_id)
        try:
            added = await sync_channel(dict(row))
        except ValueError as e:
            raise HTTPException(status_code=502, detail=str(e))
        return {"status": "ok", "added": added, "readingHistory": read_history_later(dict(row))}

    @router.post("/channels/{channel_db_id}/approve-all")
    async def admin_approve_all(channel_db_id: int):
        row = await _channel_row(channel_db_id)
        async with aiosqlite.connect(DB_PATH) as db:
            cur = await db.execute("UPDATE watch_videos SET status = 'live' WHERE channel_id = ? AND status = 'pending'",
                                   (row["channel_id"],))
            await db.commit()
        await log_admin_action("watch_approve_all", row["channel_id"])
        return {"status": "ok", "approved": cur.rowcount}

    @router.delete("/channels/{channel_db_id}")
    async def admin_delete_channel(channel_db_id: int):
        """Removes the channel and every video it brought in (they are only
        embeds, so nothing is lost on YouTube)."""
        row = await _channel_row(channel_db_id)
        async with aiosqlite.connect(DB_PATH) as db:
            cur = await db.execute("DELETE FROM watch_videos WHERE channel_id = ?", (row["channel_id"],))
            await db.execute("DELETE FROM watch_channels WHERE id = ?", (channel_db_id,))
            await db.commit()
        await log_admin_action("watch_delete_channel", row["channel_id"])
        return {"status": "ok", "videosRemoved": cur.rowcount}

    return router
