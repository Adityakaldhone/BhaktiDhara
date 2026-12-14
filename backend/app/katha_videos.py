"""Katha videos: narrated, illustrated story episodes made entirely in-house.

Pipeline for one episode (all output is ours):
  1. Script  - Gemini writes an original retelling of a public-domain story
               (Puranas, Upanishads, epics), split into 7-12 scenes.
  2. Voice   - Gemini text-to-speech reads each scene's narration.
  3. Art     - the greeting image generator draws one illustration per scene,
               always with the same character descriptions so people look the
               same from scene to scene and episode to episode.
  4. Edit    - ffmpeg adds slow camera moves, timed Devanagari subtitles, a title
               card with a temple bell, an end card and a soft drone, and makes a
               720x1280 MP4.
  5. Publish - the episode is added to the Watch feed as our own video, tagged
               with its series and episode number.

Run locally without the database:
    python -m app.katha_videos --story dhruv --episode 1 --lang hi --out sample.mp4
"""
from __future__ import annotations

import argparse
import asyncio
import base64
import io
import json
import logging
import os
import re
import shutil
import subprocess
import wave
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Awaitable, Callable, Dict, List, Optional, Tuple

import httpx
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
from pydantic import BaseModel

logger = logging.getLogger("bhaktidhara.katha")

FONT_DIR = Path(__file__).resolve().parent / "fonts"
FONT_TEXT = str(FONT_DIR / "Mukta-SemiBold.ttf")
FONT_TITLE = str(FONT_DIR / "YatraOne-Regular.ttf")

WIDTH, HEIGHT, FPS = 720, 1280, 25
FRAME_W, FRAME_H = WIDTH * 2, HEIGHT * 2  # extra pixels keep the slow zoom smooth
LEAD_IN, TAIL = 0.4, 0.5  # silence around each scene's narration, seconds
FADE = 0.35
TITLE_SECONDS, END_SECONDS = 4.0, 3.5

TEXT_MODELS = [m for m in (os.getenv("KATHA_TEXT_MODEL", "").strip(), "gemini-2.5-flash", os.getenv("GEMINI_MODEL", "").strip(), "gemini-flash-latest") if m]
TTS_MODELS = [m for m in (os.getenv("GEMINI_TTS_MODEL", "").strip(), "gemini-2.5-flash-preview-tts", "gemini-2.5-pro-preview-tts") if m]
TTS_VOICE = os.getenv("KATHA_VOICE", "Charon").strip() or "Charon"

STYLE = (
    "Indian devotional storybook illustration, soft painterly gouache style, warm golden light, "
    "rich traditional colours, gentle expressions, respectful and accurate Hindu iconography, "
    "cinematic composition, vertical portrait framing. "
    "Absolutely no text, letters, words, captions, logos or watermarks."
)


# ── Story bank ───────────────────────────────────────────────────────────────
# Public-domain sources only. Each episode has a short outline so the retelling
# stays faithful and the episodes join up. Character looks are fixed here and
# repeated in every image prompt.

@dataclass(frozen=True)
class Story:
    key: str
    source: str
    deity: str
    titles: Dict[str, str]
    characters: Dict[str, str]
    episodes: List[str] = field(default_factory=list)

    def title(self, lang: str) -> str:
        return self.titles.get(lang) or self.titles["hi"]


STORIES: Dict[str, Story] = {s.key: s for s in [
    Story(
        key="dhruv",
        source="Shrimad Bhagavata Purana, Skandha 4 (chapters 8-12)",
        deity="Lord Vishnu",
        titles={"hi": "भक्त ध्रुव की कथा", "mr": "भक्त ध्रुवाची कथा", "en": "The Story of Dhruv"},
        characters={
            "Dhruv": "a five-year-old prince with large dark eyes, a small golden crown, saffron dhoti and a pearl necklace",
            "Suniti": "Dhruv's gentle mother, simple white-and-gold saree, kind sad eyes, no jewellery but a tulsi mala",
            "Suruchi": "the proud younger queen in a rich red silk saree with heavy gold jewellery",
            "Uttanapada": "King Uttanapada, middle-aged, neat black beard, tall jewelled crown, royal blue robes",
            "Narada": "Sage Narada, white beard, saffron robes, holding a veena, with a glowing calm face",
            "Vishnu": "Lord Vishnu with blue skin, four arms holding conch, discus, mace and lotus, yellow silk dhoti, jewelled crown, radiant halo",
        },
        episodes=[
            "In King Uttanapada's palace little Dhruv tries to sit on his father's lap; queen Suruchi pulls him away and says only her son may sit there and that Dhruv must pray to Lord Vishnu to be reborn as her son. Dhruv runs crying to his mother Suniti, who gently tells him that only Lord Vishnu can give him what no one else can. Dhruv decides to find the Lord.",
            "On the way to the forest Dhruv meets Sage Narada, who tests his resolve and then teaches him the mantra 'Om Namo Bhagavate Vasudevaya' and how to meditate at Madhuvan by the Yamuna. Dhruv's austerity grows month by month: fruits, then water, then air, standing on one foot; the worlds tremble and the devas go to Lord Vishnu.",
            "Lord Vishnu appears before Dhruv, touches his cheek with the conch and Dhruv's heart fills with understanding and praise. The Lord blesses him to rule wisely and then to dwell forever as the Pole Star, Dhruv Tara, around which the stars turn. Dhruv returns home, is welcomed lovingly, and rules with devotion. End with the lesson of steady devotion.",
        ],
    ),
    Story(
        key="prahlad",
        source="Shrimad Bhagavata Purana, Skandha 7 (chapters 4-10)",
        deity="Lord Vishnu",
        titles={"hi": "भक्त प्रह्लाद की कथा", "mr": "भक्त प्रल्हादाची कथा", "en": "The Story of Prahlad"},
        characters={
            "Prahlad": "a calm eight-year-old boy with a gentle smile, saffron dhoti, tulsi mala, hands often folded in prayer",
            "Hiranyakashipu": "a towering demon king with a fierce moustache, dark armour, heavy golden crown and a sword",
            "Holika": "Prahlad's aunt in a dark purple saree with a shimmering shawl",
            "Narasimha": "Lord Narasimha with a lion's face and mane, human body, four arms, golden ornaments, blazing aura",
        },
        episodes=[
            "Hiranyakashipu wins a boon that no man or beast can kill him, by day or night, inside or outside. His son Prahlad, taught by Sage Narada in his mother's care, loves Lord Vishnu. In the gurukul Prahlad teaches the other boys to remember Hari; the angry king questions him.",
            "The king tries to destroy Prahlad: soldiers, poisonous snakes, wild elephants, a cliff, and finally Holika who sits with him in fire; every time Prahlad chants Vishnu's name and is unharmed, while Holika burns. Explain why Holi is celebrated.",
            "At twilight in the palace doorway the king strikes a pillar asking 'Is your Vishnu here?'. Lord Narasimha bursts out and ends Hiranyakashipu on his lap, keeping every condition of the boon. Prahlad praises the Lord and calms him. End with the lesson that the Lord protects devotees.",
        ],
    ),
    Story(
        key="sudama",
        source="Shrimad Bhagavata Purana, Skandha 10 (chapters 80-81)",
        deity="Lord Krishna",
        titles={"hi": "कृष्ण और सुदामा", "mr": "कृष्ण आणि सुदामा", "en": "Krishna and Sudama"},
        characters={
            "Sudama": "a thin, poor brahmin with a kind face, torn white dhoti, shaven head with a small tuft, carrying a tiny cloth bundle",
            "Sudama's wife": "a patient woman in a faded cotton saree in a small hut",
            "Krishna": "Lord Krishna with blue skin, peacock feather in his crown, yellow silk, flute at his waist, warm smile",
            "Rukmini": "Queen Rukmini in a royal red-and-gold saree",
        },
        episodes=[
            "Poor Sudama, Krishna's childhood friend from Sandipani's ashram, lives in poverty. His wife asks him to visit Krishna in Dwarka. With nothing to give but a handful of beaten rice (poha) tied in cloth, Sudama walks to the golden city, shy and hesitant.",
            "Krishna runs barefoot to embrace Sudama, washes his feet, seats him on his own bed and lovingly eats the poha. Sudama asks for nothing and returns home, only to find his hut turned into a palace and his family cared for. End with the lesson of true friendship and humble devotion.",
        ],
    ),
    Story(
        key="gajendra",
        source="Shrimad Bhagavata Purana, Skandha 8 (chapters 2-4)",
        deity="Lord Vishnu",
        titles={"hi": "गजेंद्र मोक्ष", "mr": "गजेंद्र मोक्ष", "en": "Gajendra Moksha"},
        characters={
            "Gajendra": "a mighty grey elephant king with golden ornaments on his forehead",
            "the crocodile": "a huge dark-green crocodile in a lotus lake",
            "Vishnu": "Lord Vishnu with blue skin, four arms holding conch, discus, mace and lotus, riding Garuda, yellow silk, radiant halo",
        },
        episodes=[
            "Gajendra the elephant king plays in a lotus lake on Mount Trikuta when a crocodile seizes his leg. The struggle lasts a thousand years; his herd leaves him. Exhausted, Gajendra lifts a lotus in his trunk and prays to the Supreme Lord. Lord Vishnu arrives on Garuda, frees him with the Sudarshan chakra and grants him liberation. End with the lesson of surrender.",
        ],
    ),
    Story(
        key="markandeya",
        source="Markandeya story as told in the Puranas (Shiva tradition)",
        deity="Lord Shiva",
        titles={"hi": "मार्कंडेय और महादेव", "mr": "मार्कंडेय आणि महादेव", "en": "Markandeya and Mahadev"},
        characters={
            "Markandeya": "a devoted sixteen-year-old rishi boy with matted hair tied up, rudraksha mala, saffron cloth",
            "Mrikandu": "his father, an elderly sage with white beard",
            "Yama": "Yama, god of death, dark-skinned, riding a black buffalo, holding a noose",
            "Shiva": "Lord Shiva with blue throat, crescent moon and Ganga in his matted hair, trident, tiger skin, serpent around his neck, radiant",
        },
        episodes=[
            "Sage Mrikandu and his wife pray to Lord Shiva for a son and are offered a choice: a long-lived ordinary son or a wise, devoted son who will live only sixteen years. They choose the wise son, Markandeya, who grows up devoted to Shiva.",
            "On his sixteenth birthday Markandeya worships the Shiva linga. Yama throws his noose, which falls around the linga too. Lord Shiva appears, stops Yama and blesses Markandeya to remain sixteen forever. Mention the Mahamrityunjaya mantra. End with the lesson of faith over fear.",
        ],
    ),
    Story(
        key="nachiketa",
        source="Katha Upanishad",
        deity="",
        titles={"hi": "नचिकेता और यमराज", "mr": "नचिकेता आणि यमराज", "en": "Nachiketa and Yama"},
        characters={
            "Nachiketa": "a fearless twelve-year-old boy with bright eyes, simple white dhoti and sacred thread",
            "Vajashravas": "his father, a proud sage performing a fire sacrifice",
            "Yama": "Yama, god of death, dignified, dark-skinned, crowned, holding a staff, kind and wise in this story",
        },
        episodes=[
            "Vajashravas gives away old, useless cows in a sacrifice. His son Nachiketa questions him and asks 'To whom will you give me?'; in anger the father says 'To death'. Nachiketa goes to Yama's home and waits three days without food. Yama, returning, offers three boons.",
            "Nachiketa asks for his father's peace, the knowledge of the sacred fire, and finally what happens after death. Yama tests him with riches and long life; Nachiketa refuses. Pleased, Yama teaches him about the eternal Atman. End with the lesson of choosing the good over the pleasant.",
        ],
    ),
    Story(
        key="ganesha_parikrama",
        source="Ganesha tradition in the Puranas",
        deity="Lord Ganesha",
        titles={"hi": "गणेश जी की परिक्रमा", "mr": "गणपतीची प्रदक्षिणा", "en": "Ganesha's Journey Around the World"},
        characters={
            "Ganesha": "young Lord Ganesha with an elephant head, one broken tusk, four arms, red dhoti, modak in hand, mouse companion",
            "Kartikeya": "young Lord Kartikeya with six faces in a gentle style, spear in hand, riding a peacock",
            "Shiva": "Lord Shiva with blue throat, crescent moon in matted hair, trident, tiger skin",
            "Parvati": "Goddess Parvati in a green-and-red saree, gentle smile, crown",
        },
        episodes=[
            "Shiva and Parvati hold a contest for their sons: whoever goes around the world three times first wins a special fruit. Kartikeya flies off on his peacock; Ganesha, with his little mouse, walks around his parents three times and explains that they are his whole world. He wins the fruit. End with the lesson of wisdom and respect for parents.",
        ],
    ),
]}


def story_episode(story_key: str, episode: int) -> Tuple[Story, str]:
    story = STORIES.get(story_key)
    if story is None:
        raise ValueError(f"Unknown story '{story_key}'")
    if not 1 <= episode <= len(story.episodes):
        raise ValueError(f"'{story_key}' has episodes 1-{len(story.episodes)}")
    return story, story.episodes[episode - 1]


# ── 1. Script ────────────────────────────────────────────────────────────────

LANG_NAMES = {"hi": "Hindi", "mr": "Marathi", "en": "English"}


def build_script_prompt(story: Story, episode: int, lang: str) -> str:
    outline = story.episodes[episode - 1]
    previous = story.episodes[episode - 2] if episode > 1 else ""
    language = LANG_NAMES.get(lang, "Hindi")
    characters = "\n".join(f"- {name}" for name in story.characters)
    return f"""You are a devotional storyteller writing narration for a short illustrated video.

Story: {story.title('en')} - episode {episode} of {len(story.episodes)}.
Source (public domain): {story.source}.
This episode covers: {outline}
{f'The previous episode covered: {previous}' if previous else 'This is the first episode.'}

Write an ORIGINAL retelling in simple, warm {language} that a family can enjoy together.
Rules:
- Stay faithful to the traditional source. Do not invent new miracles, names or events.
- Respectful, gentle tone. No violence in detail, nothing frightening for children.
- Do not copy or imitate any TV serial, film, book or app script; use your own words.
- 7 to 11 scenes. Each scene's narration is 2 to 4 short sentences (25 to 45 words).
- Total narration about 260 to 380 words (about 2 to 3 minutes when read aloud).
- Write numbers as words. Use {language} script only in the narration.
- The last scene ends with a one-line lesson ({'शिक्षा' if lang != 'en' else 'lesson'}).
- For each scene also write "visual": one English sentence describing what to paint, naming
  characters only from this list:
{characters}
  Describe place, time of day, mood and action. Never ask for text in the picture.

Reply with JSON only:
{{"title": "episode title in {language}", "scenes": [{{"narration": "...", "visual": "..."}}]}}"""


def parse_script(raw: str) -> Dict[str, Any]:
    """Validates the model's JSON. Raises ValueError when it is unusable."""
    text = raw.strip()
    text = re.sub(r"^```(?:json)?\s*|\s*```$", "", text)
    try:
        data = json.loads(text)
    except json.JSONDecodeError as e:
        raise ValueError(f"Script is not JSON: {e}") from e
    if not isinstance(data, dict):
        raise ValueError("Script must be a JSON object")
    title = str(data.get("title", "")).strip()
    scenes_raw = data.get("scenes")
    if not title or not isinstance(scenes_raw, list):
        raise ValueError("Script needs a title and a list of scenes")
    scenes = []
    for s in scenes_raw:
        if not isinstance(s, dict):
            continue
        narration = re.sub(r"\s+", " ", str(s.get("narration", ""))).strip()
        visual = re.sub(r"\s+", " ", str(s.get("visual", ""))).strip()
        if narration and visual:
            scenes.append({"narration": narration[:600], "visual": visual[:500]})
    if not 5 <= len(scenes) <= 14:
        raise ValueError(f"Script has {len(scenes)} usable scenes; expected 7-11")
    return {"title": title[:120], "scenes": scenes}


def _gemini_key() -> str:
    key = os.getenv("GEMINI_API_KEY", "").strip()
    if not key:
        raise ValueError("GEMINI_API_KEY is not set in backend/.env")
    return key


async def _post_gemini(client: httpx.AsyncClient, model: str, payload: Dict[str, Any]) -> httpx.Response:
    """POST with patient retries on rate limits (free-tier TTS is slow to refill)."""
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
    delay = 15.0
    for attempt in range(6):
        res = await client.post(url, json=payload, headers={"x-goog-api-key": _gemini_key()})
        if res.status_code not in (429, 500, 503) or attempt == 5:
            return res
        match = re.search(r'"retryDelay":\s*"(\d+)', res.text)
        wait = float(match.group(1)) + 1 if match else delay
        logger.info("Gemini %s busy (%s); retrying in %.0fs", model, res.status_code, wait)
        await asyncio.sleep(min(wait, 90))
        delay = min(delay * 2, 90)
    return res


async def generate_script(story: Story, episode: int, lang: str) -> Dict[str, Any]:
    prompt = build_script_prompt(story, episode, lang)
    payload = {
        "contents": [{"parts": [{"text": prompt}]}],
        "generationConfig": {"responseMimeType": "application/json", "temperature": 0.8},
    }
    errors = []
    async with httpx.AsyncClient(timeout=120) as client:
        for model in dict.fromkeys(TEXT_MODELS):
            res = await _post_gemini(client, model, payload)
            if res.status_code != 200:
                errors.append(f"{model}: HTTP {res.status_code} {res.text[:160]}")
                continue
            try:
                parts = res.json()["candidates"][0]["content"]["parts"]
                return parse_script("".join(p.get("text", "") for p in parts))
            except (KeyError, IndexError, ValueError) as e:
                errors.append(f"{model}: {e}")
    raise RuntimeError("Script generation failed: " + " | ".join(errors))


# ── 2. Voice ─────────────────────────────────────────────────────────────────

def pcm_to_wav(pcm: bytes, rate: int) -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(pcm)
    return buf.getvalue()


def wav_seconds(path: Path) -> float:
    with wave.open(str(path), "rb") as w:
        return w.getnframes() / float(w.getframerate())


async def synthesize_speech(text: str, lang: str) -> bytes:
    """WAV bytes of [text] read by a calm storyteller voice."""
    direction = {
        "hi": "Read this Hindi story narration aloud like a calm, warm, devotional storyteller, at a gentle pace:",
        "mr": "Read this Marathi story narration aloud like a calm, warm, devotional storyteller, at a gentle pace:",
    }.get(lang, "Read this story narration aloud like a calm, warm, devotional storyteller, at a gentle pace:")
    payload = {
        "contents": [{"parts": [{"text": f"{direction}\n\n{text}"}]}],
        "generationConfig": {
            "responseModalities": ["AUDIO"],
            "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": TTS_VOICE}}},
        },
    }
    errors = []
    async with httpx.AsyncClient(timeout=180) as client:
        for model in dict.fromkeys(TTS_MODELS):
            res = await _post_gemini(client, model, payload)
            if res.status_code != 200:
                errors.append(f"{model}: HTTP {res.status_code} {res.text[:160]}")
                continue
            try:
                part = next(
                    p["inlineData"] for p in res.json()["candidates"][0]["content"]["parts"] if "inlineData" in p
                )
            except (KeyError, IndexError, StopIteration) as e:
                errors.append(f"{model}: no audio ({e})")
                continue
            mime = part.get("mimeType", "")
            rate_match = re.search(r"rate=(\d+)", mime)
            audio = base64.b64decode(part["data"])
            if audio[:4] == b"RIFF":
                return audio
            return pcm_to_wav(audio, int(rate_match.group(1)) if rate_match else 24000)
    raise RuntimeError("Speech generation failed: " + " | ".join(errors))


# ── 3. Art ───────────────────────────────────────────────────────────────────

def build_image_prompt(story: Story, visual: str) -> str:
    """The scene plus fixed looks for every character it mentions."""
    lowered = visual.lower()
    looks = [f"{name}: {desc}" for name, desc in story.characters.items() if name.lower() in lowered]
    cast = (" Characters: " + "; ".join(looks) + ".") if looks else ""
    return f"{STYLE} Scene: {visual}.{cast}"


def compose_frame(image_bytes: bytes) -> Image.Image:
    """A FRAME_W x FRAME_H portrait frame. Art that isn't portrait sits sharp in
    the middle over a blurred, darkened copy of itself instead of being cropped."""
    with Image.open(io.BytesIO(image_bytes)) as src:
        art = src.convert("RGB")
    target_ratio = FRAME_W / FRAME_H
    ratio = art.width / art.height
    if abs(ratio - target_ratio) < 0.08:
        return art.resize((FRAME_W, FRAME_H), Image.LANCZOS)
    scale = max(FRAME_W / art.width, FRAME_H / art.height)
    bg = art.resize((round(art.width * scale), round(art.height * scale)), Image.LANCZOS)
    left, top = (bg.width - FRAME_W) // 2, (bg.height - FRAME_H) // 2
    bg = bg.crop((left, top, left + FRAME_W, top + FRAME_H)).filter(ImageFilter.GaussianBlur(40))
    bg = ImageEnhance.Brightness(bg).enhance(0.55)
    fit = min(FRAME_W / art.width, FRAME_H * 0.72 / art.height)
    fg = art.resize((round(art.width * fit), round(art.height * fit)), Image.LANCZOS)
    # Slightly above centre, leaving room below for subtitles.
    bg.paste(fg, ((FRAME_W - fg.width) // 2, int(FRAME_H * 0.42 - fg.height / 2)))
    return bg


# ── 4. Edit ──────────────────────────────────────────────────────────────────

def _draw_text(canvas: Image.Image, text: str, font: str, size: int, color, x: int, baseline: int, max_width: int) -> None:
    from app.greeting_generator import _draw_devanagari_text

    _draw_devanagari_text(canvas, text, font, size, color, x, baseline, align="center", max_width=max_width)


def wrap_words(text: str, max_chars: int) -> List[str]:
    lines, line = [], ""
    for word in text.split():
        candidate = f"{line} {word}".strip()
        if line and len(candidate) > max_chars:
            lines.append(line)
            line = word
        else:
            line = candidate
    if line:
        lines.append(line)
    return lines


def balanced_lines(text: str, max_chars: int) -> List[str]:
    """Like [wrap_words] but with lines of similar length, so a caption never
    ends with one lonely word."""
    words = text.split()
    count = len(wrap_words(text, max_chars))
    if count <= 1:
        return [" ".join(words)] if words else []
    target = len(text) / count
    lines, line = [], ""
    for i, word in enumerate(words):
        candidate = f"{line} {word}".strip()
        remaining_lines = count - len(lines)
        if line and remaining_lines > 1 and (len(candidate) > max_chars or len(candidate) > target + 3):
            lines.append(line)
            line = word
        else:
            line = candidate
    if line:
        lines.append(line)
    return lines


def subtitle_chunks(narration: str, max_chars: int = 26, max_lines: int = 2) -> List[str]:
    """Splits narration into on-screen captions of at most [max_lines] lines,
    breaking at sentence ends (। . ? !) where possible."""
    sentences = [s.strip() for s in re.split(r"(?<=[।\.\?\!])\s+", narration) if s.strip()]
    chunks: List[str] = []
    for sentence in sentences:
        lines = wrap_words(sentence, max_chars)
        for i in range(0, len(lines), max_lines):
            chunks.append(" ".join(lines[i:i + max_lines]))
    return chunks or [narration]


def chunk_timings(chunks: List[str], start: float, speech: float) -> List[Tuple[float, float]]:
    """Shows each caption for a share of the speech time matching its length."""
    total = sum(len(c) for c in chunks) or 1
    times, t = [], start
    for c in chunks:
        d = speech * len(c) / total
        times.append((t, t + d))
        t += d
    return times


def render_caption(text: str, path: Path, max_chars: int = 26) -> None:
    img = Image.new("RGBA", (WIDTH, HEIGHT), (0, 0, 0, 0))
    lines = balanced_lines(text, max_chars)
    line_h, size = 58, 42
    box_h = line_h * len(lines) + 44
    top = HEIGHT - 170 - box_h
    band = Image.new("RGBA", (WIDTH - 60, box_h), (0, 0, 0, 0))
    ImageDraw.Draw(band).rounded_rectangle((0, 0, band.width - 1, box_h - 1), radius=26, fill=(20, 8, 4, 175))
    img.alpha_composite(band, (30, top))
    for i, line in enumerate(lines):
        _draw_text(img, line, FONT_TEXT, size, (255, 246, 224, 255), WIDTH // 2, top + 22 + line_h * i + 42, WIDTH - 110)
    img.save(path)


def render_card(lines: List[Tuple[str, str, int, Tuple[int, int, int, int]]], path: Path) -> None:
    """Centered text block on a transparent frame: (text, font, size, colour)."""
    img = Image.new("RGBA", (WIDTH, HEIGHT), (0, 0, 0, 0))
    total = sum(int(size * 1.5) for _, _, size, _ in lines)
    y = (HEIGHT - total) // 2
    # Dark panel so the text reads over any painting.
    panel = Image.new("RGBA", (WIDTH - 80, total + 70), (0, 0, 0, 0))
    ImageDraw.Draw(panel).rounded_rectangle(
        (0, 0, panel.width - 1, panel.height - 1), radius=32, fill=(20, 8, 4, 165),
        outline=(255, 205, 90, 140), width=3,
    )
    img.alpha_composite(panel, (40, y - 25))
    for text, font, size, color in lines:
        y += int(size * 1.5)
        _draw_text(img, text, font, size, color, WIDTH // 2, y - int(size * 0.35), WIDTH - 80)
    img.save(path)


def _run(cmd: List[str]) -> None:
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"ffmpeg failed: {res.stderr[-800:]}")


def _encode_args() -> List[str]:
    return ["-c:v", "libx264", "-preset", "veryfast", "-crf", "21", "-pix_fmt", "yuv420p", "-r", str(FPS),
            "-c:a", "aac", "-b:a", "128k", "-ar", "44100", "-ac", "2"]


MOVES = ["in", "out", "left", "in", "right", "out"]


def _zoompan(frames: int, move: str) -> str:
    n = max(frames - 1, 1)
    if move == "out":
        z, x, y = f"1.12-0.12*on/{n}", "iw/2-(iw/zoom/2)", "ih/2-(ih/zoom/2)"
    elif move == "left":
        z, x, y = "1.10", f"(iw-iw/zoom)*(1-on/{n})", "ih/2-(ih/zoom/2)"
    elif move == "right":
        z, x, y = "1.10", f"(iw-iw/zoom)*on/{n}", "ih/2-(ih/zoom/2)"
    else:
        z, x, y = f"1+0.12*on/{n}", "iw/2-(iw/zoom/2)", "ih/2-(ih/zoom/2)"
    return f"zoompan=z='{z}':x='{x}':y='{y}':d={frames}:s={WIDTH}x{HEIGHT}:fps={FPS}"


def render_scene_clip(frame: Path, voice: Path, captions: List[Tuple[Path, float, float]], move: str, out: Path) -> float:
    speech = wav_seconds(voice)
    duration = round(LEAD_IN + speech + TAIL, 2)
    frames = int(duration * FPS)
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-i", str(frame), "-i", str(voice)]
    for cap, _, _ in captions:
        cmd += ["-i", str(cap)]
    chain = f"[0:v]{_zoompan(frames, move)},format=yuva420p[v0]"
    last = "v0"
    for i, (_, a, b) in enumerate(captions):
        chain += f";[{last}][{i + 2}:v]overlay=0:0:enable='between(t,{a:.2f},{b:.2f})'[v{i + 1}]"
        last = f"v{i + 1}"
    chain += (
        f";[{last}]fade=t=in:st=0:d={FADE},fade=t=out:st={duration - FADE:.2f}:d={FADE},format=yuv420p[v]"
        f";[1:a]aresample=44100,adelay={int(LEAD_IN * 1000)}:all=1,apad=whole_dur={duration}[a]"
    )
    cmd += ["-filter_complex", chain, "-map", "[v]", "-map", "[a]", "-t", f"{duration}"] + _encode_args() + [str(out)]
    _run(cmd)
    return duration


BELL = "0.45*exp(-2.2*t)*(sin(2*PI*660*t)+0.6*sin(2*PI*1321*t)+0.35*sin(2*PI*1983*t)+0.2*sin(2*PI*2641*t))"


def render_card_clip(frame: Path, card: Path, seconds: float, out: Path, bell: bool) -> None:
    frames = int(seconds * FPS)
    audio = f"aevalsrc={BELL if bell else '0'}:s=44100:d={seconds}"
    chain = (
        f"[0:v]{_zoompan(frames, 'in')},eq=brightness=-0.18:saturation=0.85[bg];"
        f"[bg][1:v]overlay=0:0,fade=t=in:st=0:d={FADE},fade=t=out:st={seconds - FADE:.2f}:d={FADE},format=yuv420p[v]"
    )
    _run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(frame), "-i", str(card), "-f", "lavfi", "-i", audio,
          "-filter_complex", chain, "-map", "[v]", "-map", "2:a", "-t", f"{seconds}"] + _encode_args() + [str(out)])


# Soft tanpura-like drone (Sa, Pa, upper Sa) with slow swells.
DRONE = (
    "0.22*sin(2*PI*130.81*t)*(0.65+0.35*sin(2*PI*0.21*t))"
    "+0.16*sin(2*PI*196.0*t)*(0.65+0.35*sin(2*PI*0.13*t+1))"
    "+0.12*sin(2*PI*261.63*t)*(0.6+0.4*sin(2*PI*0.17*t+2))"
    "+0.04*sin(2*PI*392.0*t)*(0.5+0.5*sin(2*PI*0.11*t+3))"
)


def concat_with_music(clips: List[Path], out: Path, work: Path) -> float:
    listing = work / "clips.txt"
    listing.write_text("".join(f"file '{c.resolve()}'\n" for c in clips))
    joined = work / "joined.mp4"
    _run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", str(listing), "-c", "copy", str(joined)])
    total = float(subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(joined)],
        capture_output=True, text=True, check=True,
    ).stdout.strip())
    chain = (
        f"[1:a]lowpass=f=1100,volume=0.09,afade=t=in:d=2.5,afade=t=out:st={max(total - 3, 0):.2f}:d=3[m];"
        # loudnorm: every episode at the same comfortable loudness.
        "[0:a][m]amix=inputs=2:duration=first:normalize=0,loudnorm=I=-16:TP=-1.5:LRA=11,aresample=44100[a]"
    )
    _run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(joined), "-f", "lavfi",
          "-i", f"aevalsrc={DRONE}:s=44100:d={total + 1:.2f}", "-filter_complex", chain,
          "-map", "0:v", "-map", "[a]", "-c:v", "copy", "-c:a", "aac", "-b:a", "128k",
          "-movflags", "+faststart", str(out)])
    return total


def ffmpeg_available() -> bool:
    return bool(shutil.which("ffmpeg") and shutil.which("ffprobe"))


# ── Whole episode ────────────────────────────────────────────────────────────

END_TEXT = {
    "hi": ("कथा जारी रहेगी…", "अगला एपिसोड भक्तिधारा ऐप में"),
    "mr": ("कथा पुढे सुरू राहील…", "पुढचा भाग भक्तिधारा ॲपमध्ये"),
    "en": ("To be continued…", "Next episode on BhaktiDhara"),
}
# No emoji: the Devanagari fonts have no emoji glyphs.
LAST_END_TEXT = {"hi": ("जय श्री हरि", "भक्तिधारा"), "mr": ("जय श्री हरी", "भक्तिधारा"), "en": ("Jai Shri Hari", "BhaktiDhara")}
EPISODE_WORD = {"hi": "एपिसोड", "mr": "भाग", "en": "Episode"}

ImageMaker = Callable[[str], Awaitable[bytes]]
Progress = Callable[[str], Awaitable[None]]


async def _default_image(prompt: str) -> bytes:
    from app.greeting_generator import generate_single_greeting_image

    return await generate_single_greeting_image(prompt)


async def _quiet(_: str) -> None:
    return None


async def produce_episode(
    story_key: str,
    episode: int,
    lang: str,
    work: Path,
    *,
    make_image: ImageMaker = _default_image,
    script: Optional[Dict[str, Any]] = None,
    progress: Progress = _quiet,
) -> Dict[str, Any]:
    """Makes one episode in [work]. Returns the MP4 path, poster, title and length."""
    if not ffmpeg_available():
        raise RuntimeError("ffmpeg is not installed on this server")
    story, _ = story_episode(story_key, episode)
    work.mkdir(parents=True, exist_ok=True)

    if script is None:
        await progress("Writing the script")
        script = await generate_script(story, episode, lang)
    (work / "script.json").write_text(json.dumps(script, ensure_ascii=False, indent=2))
    scenes = script["scenes"]

    clips: List[Path] = []
    first_frame: Optional[Path] = None
    poster_bytes = b""
    for i, scene in enumerate(scenes):
        await progress(f"Scene {i + 1}/{len(scenes)}: voice")
        voice = work / f"voice_{i:02d}.wav"
        voice.write_bytes(await synthesize_speech(scene["narration"], lang))

        await progress(f"Scene {i + 1}/{len(scenes)}: illustration")
        art = await make_image(build_image_prompt(story, scene["visual"]))
        frame = work / f"frame_{i:02d}.jpg"
        composed = await asyncio.to_thread(compose_frame, art)
        composed.save(frame, quality=92)
        if first_frame is None:
            first_frame = frame
            buf = io.BytesIO()
            composed.resize((FRAME_W // 2, FRAME_H // 2), Image.LANCZOS).save(buf, "JPEG", quality=90)
            poster_bytes = buf.getvalue()

        await progress(f"Scene {i + 1}/{len(scenes)}: editing")
        speech = wav_seconds(voice)
        chunks = subtitle_chunks(scene["narration"])
        captions = []
        for j, (chunk, (a, b)) in enumerate(zip(chunks, chunk_timings(chunks, LEAD_IN, speech))):
            cap = work / f"cap_{i:02d}_{j:02d}.png"
            await asyncio.to_thread(render_caption, chunk, cap)
            captions.append((cap, a, b))
        clip = work / f"scene_{i:02d}.mp4"
        await asyncio.to_thread(render_scene_clip, frame, voice, captions, MOVES[i % len(MOVES)], clip)
        clips.append(clip)

    await progress("Title and end cards")
    gold, cream = (255, 205, 90, 255), (255, 246, 224, 255)
    title_card = work / "card_title.png"
    await asyncio.to_thread(render_card, [
        (story.title(lang), FONT_TITLE, 60, gold),
        (f"{EPISODE_WORD.get(lang, 'Episode')} {episode}", FONT_TEXT, 40, cream),
        (script["title"], FONT_TEXT, 44, cream),
    ], title_card)
    last = episode == len(story.episodes)
    end_a, end_b = (LAST_END_TEXT if last else END_TEXT).get(lang, END_TEXT["en"])
    end_card = work / "card_end.png"
    await asyncio.to_thread(render_card, [(end_a, FONT_TITLE, 54, gold), (end_b, FONT_TEXT, 40, cream)], end_card)
    intro, outro = work / "intro.mp4", work / "outro.mp4"
    assert first_frame is not None
    await asyncio.to_thread(render_card_clip, first_frame, title_card, TITLE_SECONDS, intro, True)
    await asyncio.to_thread(render_card_clip, Path(str(work / f"frame_{len(scenes) - 1:02d}.jpg")), end_card, END_SECONDS, outro, False)

    await progress("Final mix")
    out = work / "episode.mp4"
    seconds = await asyncio.to_thread(concat_with_music, [intro, *clips, outro], out, work)
    return {"path": out, "poster": poster_bytes, "title": script["title"], "seconds": seconds, "story": story}


# ── Jobs, publishing and admin API ───────────────────────────────────────────

_job_lock = asyncio.Lock()
# asyncio keeps only weak references to tasks: hold them until they finish.
_running_tasks: set = set()


async def init_katha_db() -> None:
    import aiosqlite

    from app.database import DB_PATH

    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute("""
            CREATE TABLE IF NOT EXISTS katha_jobs (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                story_key TEXT NOT NULL,
                episode INTEGER NOT NULL,
                lang TEXT NOT NULL,
                status TEXT NOT NULL,
                step TEXT DEFAULT '',
                error TEXT DEFAULT '',
                video_id INTEGER,
                created_at TIMESTAMP NOT NULL,
                updated_at TIMESTAMP NOT NULL
            )
        """)
        # A restart kills running jobs; say so instead of showing them forever.
        await db.execute(
            "UPDATE katha_jobs SET status = 'failed', error = 'Server restarted during the job' "
            "WHERE status IN ('queued', 'running')"
        )
        await db.commit()


async def _update_job(job_id: int, **fields: Any) -> None:
    import aiosqlite

    from app.database import DB_PATH, utc_now_iso

    fields["updated_at"] = utc_now_iso()
    sets = ", ".join(f"{k} = ?" for k in fields)
    async with aiosqlite.connect(DB_PATH) as db:
        await db.execute(f"UPDATE katha_jobs SET {sets} WHERE id = ?", (*fields.values(), job_id))
        await db.commit()


async def publish_episode(result: Dict[str, Any], episode: int, lang: str) -> int:
    """Moves the MP4 into the Watch library and adds it to the feed (hidden
    until the admin has watched it and pressed Show)."""
    import aiosqlite

    from app import watch
    from app.database import DB_PATH, utc_now_iso
    from app.greetings import _process_upload

    story: Story = result["story"]
    name = f"{os.urandom(16).hex()}.mp4"
    watch.VIDEO_DIR.mkdir(parents=True, exist_ok=True)
    shutil.move(str(result["path"]), watch.VIDEO_DIR / name)
    if watch._is_r2_active():
        await asyncio.to_thread(watch._upload_to_r2, watch.VIDEO_DIR / name, f"watch/{name}", "video/mp4")
    poster = await asyncio.to_thread(_process_upload, result["poster"])
    watch._delete_image_files(poster["thumb_file"])
    title = f"{story.title(lang)} · {EPISODE_WORD.get(lang, 'Episode')} {episode}: {result['title']}"
    async with aiosqlite.connect(DB_PATH) as db:
        cur = await db.execute(
            """INSERT INTO watch_videos
               (kind, video_file, poster_file, title_mr, title_hi, title_en, deity, lang, vertical, source_note,
                active, series_key, episode, episodes_total, created_at)
               VALUES ('own', ?, ?, ?, ?, ?, ?, ?, 1, ?, 0, ?, ?, ?, ?)""",
            (name, poster["hd_file"], title, title, title, story.deity, lang,
             "Made in-house: script and voice by Gemini, art by our image generator, edited by BhaktiDhara",
             story.key, episode, len(story.episodes), utc_now_iso()),
        )
        await db.commit()
        return cur.lastrowid


async def run_job(job_id: int, story_key: str, episode: int, lang: str) -> None:
    from app import watch

    work = watch.VIDEO_DIR.parent / "katha_work" / f"job_{job_id}"
    async with _job_lock:  # one episode at a time: they are heavy
        await _update_job(job_id, status="running", step="Starting")
        try:
            async def progress(step: str) -> None:
                await _update_job(job_id, step=step)

            result = await produce_episode(story_key, episode, lang, work, progress=progress)
            video_id = await publish_episode(result, episode, lang)
            await _update_job(job_id, status="done", step=f"Ready ({result['seconds']:.0f}s)", video_id=video_id)
        except Exception as e:
            logger.error("Katha job %s failed: %s", job_id, e, exc_info=True)
            await _update_job(job_id, status="failed", error=str(e)[:800])
        finally:
            shutil.rmtree(work, ignore_errors=True)


class KathaJobCreate(BaseModel):
    story: str
    episode: int = 1
    lang: str = "hi"


def build_admin_router(require_admin):
    import aiosqlite
    from fastapi import APIRouter, Depends, HTTPException

    from app.database import DB_PATH, log_admin_action, utc_now_iso

    router = APIRouter(prefix="/api/v1/admin/katha", dependencies=[Depends(require_admin)])

    @router.get("/stories")
    async def stories():
        return {
            "ffmpeg": ffmpeg_available(),
            "stories": [
                {"key": s.key, "title": s.title("en"), "titleHi": s.title("hi"), "source": s.source,
                 "deity": s.deity, "episodes": len(s.episodes)}
                for s in STORIES.values()
            ],
        }

    @router.get("/jobs")
    async def jobs():
        async with aiosqlite.connect(DB_PATH) as db:
            db.row_factory = aiosqlite.Row
            async with db.execute("SELECT * FROM katha_jobs ORDER BY id DESC LIMIT 30") as cur:
                rows = await cur.fetchall()
        return {"jobs": [dict(r) for r in rows]}

    @router.post("/jobs")
    async def create_job(payload: KathaJobCreate):
        if payload.lang not in LANG_NAMES:
            raise HTTPException(status_code=400, detail="Language must be hi, mr or en")
        try:
            story_episode(payload.story, payload.episode)
        except ValueError as e:
            raise HTTPException(status_code=400, detail=str(e))
        if not ffmpeg_available():
            raise HTTPException(status_code=503, detail="ffmpeg is not installed on the server")
        now = utc_now_iso()
        async with aiosqlite.connect(DB_PATH) as db:
            cur = await db.execute(
                "INSERT INTO katha_jobs (story_key, episode, lang, status, created_at, updated_at) VALUES (?, ?, ?, 'queued', ?, ?)",
                (payload.story, payload.episode, payload.lang, now, now),
            )
            await db.commit()
            job_id = cur.lastrowid
        task = asyncio.create_task(run_job(job_id, payload.story, payload.episode, payload.lang))
        _running_tasks.add(task)
        task.add_done_callback(_running_tasks.discard)
        await log_admin_action("katha_job", f"{payload.story} ep{payload.episode} {payload.lang}")
        return {"status": "queued", "id": job_id}

    return router


# ── Command line ─────────────────────────────────────────────────────────────

async def _cli() -> None:
    from dotenv import load_dotenv

    load_dotenv()
    parser = argparse.ArgumentParser(description="Render one katha episode to an MP4 (no database).")
    parser.add_argument("--story", default="dhruv", choices=sorted(STORIES))
    parser.add_argument("--episode", type=int, default=1)
    parser.add_argument("--lang", default="hi", choices=sorted(LANG_NAMES))
    parser.add_argument("--out", default="katha_sample.mp4")
    parser.add_argument("--work", default="katha_work")
    parser.add_argument("--script", help="Reuse a script.json instead of writing a new one")
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")

    async def progress(step: str) -> None:
        print(f"• {step}", flush=True)

    script = parse_script(Path(args.script).read_text()) if args.script else None
    result = await produce_episode(args.story, args.episode, args.lang, Path(args.work), script=script, progress=progress)
    shutil.copy(result["path"], args.out)
    print(f"✓ {args.out}  ({result['seconds']:.0f}s)  {result['title']}")


if __name__ == "__main__":
    asyncio.run(_cli())
