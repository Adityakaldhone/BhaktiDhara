# Watch tab: complete specification

This document describes the BhaktiDhara **Watch** tab end to end: what the
devotee sees, every rule behind it, the server, the database, the admin panel
and how data flows between them. It is written so that an engineer or an AI
agent can rebuild the same feature from it alone.

- App: Flutter, Android only (package `nitya_aarti`, app id `com.kaldhone.bhaktidhara`), Riverpod for state.
- Server: Python FastAPI + SQLite (`aiosqlite`), APScheduler, deployed in Docker.
- Videos: YouTube videos played in YouTube's official embedded player, plus optional MP4s we own.

Source files (for reference when the code is available):

| Area | Files |
|---|---|
| Server, videos and public API | `backend/app/watch.py` |
| Server, channels, sync, filters | `backend/app/watch_channels.py` |
| Server wiring, scheduler, config | `backend/app/main.py`, `backend/docker-compose.yml` |
| Admin panel | `backend/app/static/admin.html` (Watch section, `loaders.watch`) |
| App data | `lib/domain/entities/media_feed.dart`, `lib/data/repositories/media_feed_repository.dart` |
| App state | `lib/presentation/providers/media_feed_providers.dart` |
| App screens | `lib/presentation/screens/watch_screen.dart` (home), `watch_feed_screen.dart` (player, feed, watch page), `watch_channel_screen.dart`, `watch_search_screen.dart`, `watch_history_screen.dart` |
| App shared UI | `lib/presentation/widgets/watch/watch_ui.dart` |
| Android | `android/app/src/main/kotlin/com/kaldhone/bhaktidhara/MainActivity.kt` (refresh rate) |
| Tests | `backend/tests/test_watch_channels.py`, `test/watch_screen_test.dart`, `test/watch_tab_test.dart` |

---

## 1. The idea in one page

1. The admin adds **YouTube channels** in the admin panel (a link, `@handle`, `UC…` id or any video link of the channel).
2. Every 3 hours the server reads each channel's **public YouTube feeds** (no key needed) and, with a YouTube Data API key, its **older uploads**.
3. Every new video is **checked with YouTube oEmbed**: if the owner has switched embedding off (or the video is private or removed), it is stored as `blocked` and never shown.
4. **Trusted** channels' videos go `live` at once. **Review** channels' videos go to `pending` if the title looks devotional, otherwise `skipped`.
5. The app asks the server for videos (newest first, by format, kind, deity, channel or search words) and shows:
   - a **home** with rows of the newest short and long videos, "continue watching", kinds and deities;
   - an **endless feed**: one short per screen, swipe up for the next (like YouTube Shorts);
   - a **watch page** for long videos: player fixed on top, "up next" list scrolling under it;
   - **channel pages**, **search** and a **watch history** kept only on the phone.
6. A video that has come on screen in the endless feed is **never shown there again** (or in the home rows); it stays reachable through its channel, search and history.

### Hard rules (YouTube's terms and our own)

- Play only in **YouTube's official IFrame player**. Never download, re-upload, or extract audio.
- **Draw nothing over a playing video.** (A thumbnail may cover the player only *before* it starts playing.)
- **No ads** on the Watch screens, ever.
- Never show **YouTube's view counts** as ours. Our own counts (views, hearts) are fine.
- Never use the word **"Shorts"** in our UI: we say छोटे (short) / मोठे or लंबे (long).
- **Refresh stored video data within 30 days** (we recheck every 25 days).
- Show where each video comes from: the channel name is under every video.

---

## 2. What the devotee sees

All text exists in Marathi (`mr`), Hindi (`hi`) and English (`en`), picked from the app language. Below, Marathi labels are given with their meaning.

### 2.1 The tab itself

- The bottom bar shows five tabs. The Watch tab (**पहा**, "watch"; Hindi **देखें**) takes **Panchang's place** when the remote feature flag `watch_tab` is `true`. Panchang stays reachable from its card on the Today tab.
- `watch_tab` is **off unless the server sends `true`** (`/api/v1/config` → `feature_flags.watch_tab`), because there must be content first. When it is off, the tab doesn't exist.
- Light theme: background `#FBF5EA`, cards `#FFFDF8`, accent `#9A3409`, saffron `#F39A3A`. The player screens are dark (`#0E0906`).

### 2.2 Home (`WatchScreen`)

Top to bottom, in one pull-to-refresh list:

1. **Header**: title "पहा", a round **search** button, and a round **menu** button (three lines). The menu has one item: **पाहिलेले व्हिडिओ** ("watched videos") → history.
2. **नवीन छोटे व्हिडिओ** ("new short videos", subtitle "just added"): a horizontal row of up to **10** short (vertical) videos, card 128×228. **सर्व पाहा** ("see all") opens the endless feed.
3. **नवीन मोठे व्हिडिओ** ("new long videos"): a horizontal row of up to **10** long (landscape) videos, card 256×144, with "see all".
4. **पुढे पाहा** ("continue watching"): only if the history has half-watched videos; up to 10, each with a progress bar. "See all" opens the history.
5. **काय पाहायचे?** ("what to watch?"): one lane per kind that has videos, in this order: आरती (aarti), भजन (bhajan), कथा (katha, stories), मंत्र (mantra). Each shows its count and opens a feed of that kind.
6. **देवतेनुसार** ("by deity"): round deity pictures (the app's own deity images), only deities that have videos, most videos first. Opens a feed of that deity, titled with the deity's name.

Details:
- Cards show the YouTube thumbnail, title (2 lines), and channel name. A **नवीन** ("new") badge marks videos published in the last **72 hours**.
- While the first load runs, two skeleton rows show. If both rows are empty: an error with "try again", or "new videos coming soon 🙏".
- **Seen videos are left out of both rows**: the next unseen videos move up. If fewer than 10 unseen are loaded, the next page is fetched automatically.

### 2.3 Endless feed of short videos (`WatchFeedScreen`, shorts mode)

Opened by tapping a short card, "see all" on the short row, a kind, or a deity (when the first video is vertical).

- Dark full screen, **tab bar hidden** (pushed on the root navigator).
- **Top bar**: back arrow and a title: छोटे व्हिडिओ ("short videos"), or the kind, deity, search words or the caller's title.
- **One short per screen**, as large as fits (9:16) with the channel row under it. **No peek** of the next video.
- Under the video, only the **channel row**: channel avatar, channel name, video title (1 line), chevron. Tapping it opens the **channel page**. There are **no** subscribe, like, comment or share buttons.
- **Swipe up** for the next short, down for the previous. The feed keeps loading pages as you go; a spinner page at the end while loading, and an end card ("start again") when there is nothing more.
- Snap feels like Shorts: a stiff spring (stiffness 520, critically damped) settles in about 0.18 s.
- **Playback**: the short on screen plays with sound; the short **above and below are loaded ahead**, muted and paused, so a swipe starts the next one instantly. On a slow network its **thumbnail** shows until it really starts playing, never a black box. When you swipe away, the old short **pauses and returns to 0:00**.
- The "current" short changes **only after the swipe settles** (not halfway), and only then are the history and seen list saved.
- **Resume**: a short that was half-watched (see history rules) starts where it was left.
- A video YouTube refuses to play (removed, private) is **skipped automatically** to the next.
- Screen stays awake while the feed is open (wakelock), and players stop when the app goes to the background.

**Which videos appear** (the "show once" rule): if the feed came from the server and is not a channel or search feed, every video already in the seen list is left out, except the video that was tapped and any video already shown during this visit (so swiping back still works). "See all", a kind and a deity start at the **first unseen** video. If every video loaded so far was seen, the feed keeps fetching; when nothing unseen is left it shows सगळे व्हिडिओ पाहिले ("all videos seen") with इथले सगळे व्हिडिओ पाहून झाले. नवीन आले की इथे दिसतील. ("you have seen every video here; new ones will show here").

A mixed feed (kind or deity) opened on a short shows only its shorts in the pager; long ones are reached from the watch page.

### 2.4 Watch page for long videos (`WatchFeedScreen`, watch-page mode)

Opened by tapping a long card or "see all" on the long row.

- The **player stays fixed at the top** (full width, 16:9). Only the area under it scrolls.
- Under the player: the **title** (up to 3 lines), the **channel row** (opens the channel page), a divider, then **पुढचे व्हिडिओ** ("up next"): a vertical list of the videos after this one in the feed, then the ones before it. Each row: 128×72 thumbnail, title (2 lines), channel.
- The list **scrolls on its own** and keeps loading more near its end.
- Tapping a long video plays it at the top and scrolls the list back to the top. Tapping a short in the list opens the shorts pager at that short.
- A video YouTube refuses to play skips to the next long one.

### 2.5 Channel page (`WatchChannelScreen`)

Opened by tapping any channel row, or a channel result in search.

- Dark screen: back arrow, a big avatar and the channel name.
- If the channel has both kinds: two tabs, **छोटे** ("short") / **मोठे** ("long"). It opens on the kind of the video it was opened from, and falls back to the kind the channel actually has.
- **Grid**, newest first, endlessly loading: shorts **3 per row** (9:16 tiles, title on a dark gradient over the picture), long videos **2 per row** (16:9 picture with a 2-line title under it).
- Tapping a tile opens the feed (pager or watch page) of that channel at that video. Channel feeds **show every video**, seen or not.

### 2.6 Search (`WatchSearchScreen`)

- Back button and a text field (autofocus). Typing waits **400 ms**, then searches when there are **at least 2 characters**.
- Before typing: a hint ("type an aarti, a bhajan, a deity or a channel name").
- Results:
  - **चॅनेल** ("channels") first: every channel among the results whose name contains the typed text, **ignoring spaces and case** ("jivan rang", "jivanrang"). Tapping one opens its channel page.
  - **व्हिडिओ** ("videos"): a list of matching videos; loads more on scroll; tapping opens the feed of these results at that video. Search feeds show every video, seen or not.
- Nothing found: "no videos found, try other words". Search results are **never cached**.

### 2.7 Watched videos (`WatchHistoryScreen`)

- Opened from the menu or "see all" on "continue watching".
- Note at the top: "this history stays only on this phone".
- Grouped by day: आज (today), काल (yesterday), या आठवड्यात (this week), आधीचे (earlier). Each row shows the progress bar.
- Remove one (with an **undo** snackbar, परत आणा "bring back"), or **clear all** (confirm dialog).
- Empty: a button to the newest videos.
- Tapping a row opens a fixed-list feed of the history videos at that video (title पाहिलेले व्हिडिओ).

---

## 3. Data the app keeps on the phone

All in `SharedPreferences`; nothing here is sent to the server.

| Key | What | Rules |
|---|---|---|
| `watch_history_v1` | JSON list of `{video, at, pos, dur}` | Newest first, **max 200**. A video moves to the top when it comes on screen (keeps its progress). Progress is updated every **5 s** while playing. |
| `watch_seen_v1` | String list of video ids | Every video that came on screen **in an endless feed** (not channel/search/history). Oldest forgotten past **5000**. Separate from the history: clearing history doesn't bring videos back to the feed. |
| `watch_videos_v3_<lang>_<format>_<deity>_<topic>_<channel>` | Cached first page | Used when the network fails (then `hasMore = false`). Not used for search. |

History entry rules:
- `progress = pos / dur` (0..1).
- **finished** when progress ≥ 0.9 (and stays finished even if a looping short restarts).
- **resumable** (shows in "continue watching", resumes at `pos`) when not finished, `pos ≥ 10 s` and `dur > 0`.

Liked videos: the server has a heart API (`/like`) and the app has `likedVideosProvider` and `toggleWatchLike`, but **no button uses it now** (the like chip was removed on request).

---

## 4. Server: database

SQLite. Created and migrated in `init_watch_db()` (columns are added with `ALTER TABLE … ADD COLUMN`, errors ignored when they exist).

### `watch_videos`

| Column | Type / default | Meaning |
|---|---|---|
| `id` | INTEGER PK | Our id, used by the app |
| `kind` | TEXT | `youtube` or `own` (our MP4) |
| `youtube_id` | TEXT | 11-char YouTube id (**unique** when not null) |
| `video_file`, `poster_file` | TEXT | Our MP4 and poster file names (kind `own`) |
| `title_mr`, `title_hi`, `title_en` | TEXT '' | Titles per language. Channel sync writes the YouTube title into all three. |
| `channel` | TEXT '' | Channel name shown in the app |
| `channel_id` | TEXT '' | YouTube `UC…` id ('' for videos added one by one) |
| `deity` | TEXT '' | App deity key, e.g. `Lord Ganesha` (see appendix) |
| `lang` | TEXT 'all' | `all`, `mr`, `hi`, `en` |
| `vertical` | INTEGER 0 | 1 = short (9:16), 0 = long |
| `source_note` | TEXT '' | Rights basis, e.g. `YouTube embed · <channel> (channel sync)` |
| `active` | INTEGER 1 | 0 = hidden by the admin |
| `sort_order` | INTEGER 0 | Lower comes first (manual pinning) |
| `views` | INTEGER 0 | Our in-app view count |
| `likes` | INTEGER 0 | Our in-app hearts |
| `status` | TEXT 'live' | `live`, `pending` (waiting for review), `skipped` (filtered out), `blocked` (can't be embedded) |
| `skipped_by_admin` | INTEGER 0 | 1 when the admin pressed Skip, so re-filtering never undoes it |
| `topic` | TEXT, NULL | `aarti`, `bhajan`, `mantra`, `katha` or ''. **NULL = not guessed yet** |
| `published_at` | TEXT '' | YouTube publish time (ISO) |
| `checked_at` | TEXT '' | Last time YouTube confirmed it (ISO) |
| `series_key`, `episode`, `episodes_total` | | Katha series (own videos) |
| `created_at` | TIMESTAMP | When we added it |

Indexes: `(active, sort_order, id)`, `(channel_id, status)`, unique `(youtube_id) WHERE youtube_id IS NOT NULL`.

On every server start: `UPDATE watch_videos SET topic = NULL`, then `fill_topics` repeatedly until none are left, so a new kind word reaches old videos.

### `watch_channels`

| Column | Meaning |
|---|---|
| `id` | Our id |
| `channel_id` | `UC…` id, **unique** |
| `handle` | `@handle` without the `@` |
| `title`, `avatar_url` | From the channel page (`og:title`, `og:image`) |
| `trusted` | 1 = new videos go live at once; 0 = review |
| `active` | 0 = switched off (its videos are hidden from the app, not deleted) |
| `deity` | Optional: every video of this channel gets this deity |
| `lang` | Optional: every video of this channel gets this language |
| `last_synced_at`, `last_error` | Last sync time and error text |
| `created_at` | When added |

---

## 5. Server: getting videos from YouTube

### 5.1 Adding a channel (`resolve_channel`)

Accepted input, tried in this order:
1. A `UC…` id anywhere in the text (`\b(UC[A-Za-z0-9_-]{22})\b`).
2. An `@handle` (`youtube.com/@name` or `@name`).
3. A legacy path `youtube.com/c/…` or `youtube.com/user/…`.
4. A video link → YouTube oEmbed → its `author_url` → channel id or handle.

Then the channel page `https://www.youtube.com/channel/<id>` (or `/@handle`) is fetched with the consent cookie `SOCS=CAI` (our server is in the EU and would otherwise get a cookie page) and a browser-like User-Agent, max 3 MB. From it: the canonical `UC…` id, `og:title`, `og:image` (must be https), and the handle. If the title is missing, the feed's author name is used. Only `youtube.com` addresses the code builds itself are ever fetched.

The channel is inserted, then **synced at once** (feeds only, so the request is quick). If an API key is set, older uploads are read **in the background** after the response.

### 5.2 Reading a channel's videos (`fetch_feed`)

| Source | URL | Gives |
|---|---|---|
| Channel feed | `https://www.youtube.com/feeds/videos.xml?channel_id=UC…` | Newest 15 uploads (a link containing `/shorts/` marks a short) |
| Shorts feed | `…/feeds/videos.xml?playlist_id=UUSH<id without UC>` | Newest 15 shorts |
| Long feed | `…/feeds/videos.xml?playlist_id=UULF<id without UC>` | Newest 15 long videos |
| Data API (only with `YOUTUBE_API_KEY`, only when `deep`) | `https://www.googleapis.com/youtube/v3/playlistItems?part=snippet,contentDetails&maxResults=50&playlistId=UUSH…` and `UULF…` | Older uploads, **up to 100 of each kind** (pages of 50, `nextPageToken`) |

Rules:
- The API key goes in the **`X-Goog-Api-Key` header**, never in the URL (so it never appears in logs). Quota: 1 unit per 50 videos.
- Items titled "Private video" / "Deleted video" are dropped. A 404 for a playlist means the channel has none of that kind.
- Results are merged by video id. The UUSH/UULF source **decides short vs long**.
- Sorted newest first by publish time. Feed responses over 2 MB are rejected.

The key lives in the server's `.env` as `YOUTUBE_API_KEY=…` and is passed into the container by `docker-compose.yml` (`- YOUTUBE_API_KEY=${YOUTUBE_API_KEY:-}`). Without it, each channel gives up to 15 short + 15 long.

### 5.3 Sync (`sync_channel`)

For each video from `fetch_feed` that isn't in the database yet:

1. **oEmbed check**: `GET https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v=<id>&format=json`.
   - 401/403 → "owner does not allow embedding" → status **`blocked`**.
   - 404 → private or removed → **`blocked`**.
   - Network error ("could not reach YouTube") → **skip for now**, try next sync.
2. If embeddable:
   - trusted channel → **`live`**;
   - review channel → **`pending`** if `is_devotional(title)`, else **`skipped`**.
3. Deity = the channel's deity, else `guess_deity(title)`.
4. Insert with: titles = YouTube title (all three languages), channel = channel title (or feed name), lang = channel lang, `vertical` from the feed, `source_note`, `published_at`, `checked_at = created_at = now`. A duplicate (unique id) is ignored.

After the new videos, **`reconsider_skipped`**: every `skipped` video of the channel that the admin did **not** skip by hand and that the current word list now accepts moves to `pending`. Then the channel's `last_synced_at` is set and `last_error` cleared. On a feed error, `last_error` is stored and the sync fails for that channel.

### 5.4 Scheduled work (`run_watch_sync`, every 3 hours)

APScheduler interval job `watch_channel_sync`, `hours=3`, `max_instances=1`, `coalesce=True`, plus an in-process lock so runs never overlap.

1. For every **switched-on** channel: `sync_channel(channel, deep=True)`, then wait 1 s (gentle with YouTube).
2. **`recheck_stale_videos`** (YouTube's 30-day rule): up to 150 `live`/`pending` YouTube videos not checked for **25 days**, oldest first, oEmbed again:
   - OK → refresh `title_en`, and `title_mr`/`title_hi` **only if they were still copies of `title_en`** (hand translations stay); set `checked_at`.
   - Refused → **`blocked`**.
   - Network error → leave for next time.
3. **`recheck_blocked`**: up to 150 `blocked` videos not checked for **7 days**: if embedding is allowed again → `live` (trusted channel or no channel) or `pending` (review channel); otherwise only `checked_at` is updated.

The admin's "check now" and "check all" buttons run the same sync on demand.

---

## 6. Server: deciding what a video is about

All matching is on the lowercased title.

- **English words** use word boundaries: `_has_word` = not preceded and not followed by a letter (so "god" doesn't match "Godzilla"); `_has_stem` = only not preceded by a letter (so "mahabharat" matches "mahabharata", "ambabai" matches "ambabaichi").
- **Devanagari** words match anywhere in the text (a trailing space is used where needed, e.g. `"भाग "` so it doesn't match "भाग्य").

### 6.1 Deity (`guess_deity`)

`DEITY_WORDS` is an ordered list of `(deity key, words)`. The **first deity with a matching word wins**. Keys are the app's own deity keys (`lib/data/datasources/bhakti_deity_catalog.dart`). Full list in the appendix.

### 6.2 Devotional or not (`is_devotional`), used only for review channels

True if any of:
1. a deity word matches (`guess_deity`);
2. a `DEVOTIONAL_WORDS` word matches as a whole word;
3. a `STORY_STEMS` stem matches (epics, puranas, their people, festivals, Marathi name endings);
4. **inside a hashtag** (`#(\w+)`), any ASCII name from the three lists that is **at least 5 letters** long (spaces removed) appears anywhere in the tag, e.g. `#meremahadev`, `#chhathpuja`. Short names like "ram" don't count inside hashtags, so `#instagram` stays out.

### 6.3 Kind (`guess_topic`)

`TOPIC_WORDS`, checked **in order** (first match wins, so "Ganesh Aarti Mantra" is an aarti): `aarti`, `mantra`, `bhajan`, `katha`. If none matches but a `STORY_STEMS` stem does, it's `katha`. Otherwise ''.

`fill_topics` fills NULL topics in batches of 500. It runs at start-up and on every first-page request (`offset = 0`). A title edit in the admin panel sets the topic back to NULL.

---

## 7. Server: public API (used by the app)

Base: `https://bhaktidharaapp.in`.

### `GET /api/v1/watch/videos`

| Parameter | Default | Meaning |
|---|---|---|
| `lang` | `mr` | `mr`, `hi`, `en` (else `all`). Picks the title and keeps videos whose `lang` is this or `all` |
| `format` | '' | `short` (`vertical = 1`), `long` (`vertical = 0`), '' both |
| `topic` | '' | `aarti`, `bhajan`, `mantra`, `katha` |
| `deity` | '' | Deity key |
| `channel` | '' | `UC…` id |
| `q` | '' | Search words, max 80 chars (see below) |
| `order` | '' | `new` = strictly newest first; '' = newest first but channels take turns |
| `offset` | 0 | Paging |
| `limit` | 20 (1..50) | The app sends **12** |

Which videos are public: `active = 1 AND status = 'live' AND lang IN (?, 'all')` **and** either no channel or a channel that is switched on.

Search `q`: up to 5 words. The video matches if **every word** appears (SQL `LIKE`, with `\ % _` escaped) in any title or the channel name, **or** the words joined without spaces appear in the channel name with its spaces removed, **or** in the channel's handle ("jivanrang", "JivanRang_1905").

Ordering: `newest = COALESCE(NULLIF(published_at,''), created_at) DESC, id DESC`.
- `order=new` (the app always sends this): `ORDER BY sort_order, newest`.
- otherwise: `ORDER BY sort_order, turn, newest`, where `turn = ROW_NUMBER() OVER (PARTITION BY channel ORDER BY newest)` (videos without a channel are their own group). So every channel's newest video comes first, then every channel's second newest, and so on.

It fetches `limit + 1` rows to know `hasMore`. Response:

```json
{
  "videos": [ /* video objects */ ],
  "hasMore": true,
  "nextOffset": 12,
  "deities": [{"deity": "Lord Ganesha", "count": 31}],
  "topics":  [{"topic": "katha", "count": 30}]
}
```

`deities` and `topics` (counts of public videos, honoring `format`, most first) are only sent with `offset = 0`.

Video object:

```json
{
  "id": 74, "kind": "youtube", "youtubeId": "AbCdEfGhIjK", "videoUrl": null,
  "posterUrl": "https://i.ytimg.com/vi/AbCdEfGhIjK/hqdefault.jpg",
  "title": "…", "channel": "Jivan Rang", "channelId": "UC…", "channelAvatar": "https://yt3…",
  "channelUrl": "https://www.youtube.com/channel/UC…",
  "deity": "Goddess Lakshmi", "vertical": true, "topic": "aarti", "likes": 0,
  "publishedAt": "2026-12-17T10:00:00+00:00", "series": null
}
```

`posterUrl` is our own poster for kind `own`, else YouTube's `hqdefault.jpg`. `videoUrl` (kind `own`) is `/api/v1/watch/media/<32 hex>.mp4` or the R2 public URL.

### Other public endpoints

| Endpoint | Does |
|---|---|
| `POST /api/v1/watch/videos/{id}/view` | `views + 1` (only active videos). The app calls it once per video per feed visit. |
| `POST /api/v1/watch/videos/{id}/like` body `{"liked": bool}` | `likes ± 1` (never below 0); returns `{"likes": n}`; 404 if unknown. Anonymous. |
| `GET /api/v1/watch/media/{file}.mp4` | Serves our MP4 with Range support, or redirects to R2 |
| `GET /api/v1/config` | Remote config; `feature_flags.watch_tab` turns the tab on |

---

## 8. Server: admin API

All under `/api/v1/admin/watch`, protected by the header `X-Admin-Secret`.

| Endpoint | Does |
|---|---|
| `GET /videos?status=` | All videos (optionally one status), in public order |
| `POST /videos/youtube` `{url, deity, lang, vertical?, titleMr, titleHi, titleEn, sourceNote}` | Adds one video by link/id after the oEmbed check (400 if not embeddable, 409 if already there). `vertical` defaults to "the link is a /shorts/ link". |
| `POST /videos/upload` (multipart) | Our own MP4 (≤ 200 MB, must contain an `ftyp` box) + optional poster (≤ 3 MB); a `sourceNote` (who owns it) is required. Uploaded to R2 when active. |
| `PATCH /videos/{id}` | Titles, deity, lang, vertical, sourceNote, active (hide/show), sortOrder, status (`live`/`pending`/`skipped`; sets `skipped_by_admin`). A title change resets the topic. |
| `DELETE /videos/{id}` | Deletes the row and our files |
| `GET /channels` | Channels with counts: live, pending, skipped, blocked |
| `POST /channels` `{input, trusted, deity, lang}` | Resolve, insert, sync now; returns `added` counts and `readingHistory` |
| `PATCH /channels/{id}` `{trusted?, active?, deity?, lang?}` | A lang change is copied to all its videos |
| `POST /channels/sync-all` | Runs the scheduled sync now |
| `POST /channels/{id}/sync` | Syncs one channel now (+ older uploads in the background with a key) |
| `POST /channels/{id}/approve-all` | All its `pending` → `live` |
| `DELETE /channels/{id}` | Removes the channel **and every video it brought in** (only embeds, nothing on YouTube changes) |

Admin actions are written to the admin action log.

---

## 9. Admin panel (`/admin.html`, Watch section)

- **Summary** pill and **⟳ Check all channels now**.
- **Add a channel** form: link / `@handle` / video link, "trusted (goes live)" checkbox, optional deity (with a list of the app's deities) and language. The result toast says how many went live, to review, skipped, can't play outside YouTube, and whether older videos are being read in the background (or that a key is needed for them).
- **Channels list**: name (links to YouTube), `@handle`, ✅ goes live / 👀 review, ⏸ switched off, deity, language, counts "live · to review · skipped · 🚫 can't play outside YouTube", last check time, last error. Buttons: **⟳ Check now**, **✅ Approve N** (when there are pending), **Trust (go live)** / **Make review**, **Switch off** / **Switch on**, **Remove** (with confirm).
- **Waiting for review**: video cards with **Approve** / **Skip**.
- **Skipped** (collapsed): explanation "no devotional word in the title, or skipped by you"; **Approve anyway** / **Move to review**.
- **Can't play in the app** (collapsed): blocked videos with the reason (owner turned off embedding or made it private), **Open on YouTube**, and the note that they come back by themselves when allowed again (checked weekly).
- **In the app**: live videos (first 200), filter by channel, an inline **deity** field per video, **Hide** / **Show**.
- **Settings / status warnings**: "YOUTUBE_API_KEY is not configured — only the newest 15 short and 15 long per channel" when no key is set.
- Remote config page: the `watch_tab` feature flag. The server replaces the whole flag list on save, so always send every flag.

---

## 10. App: data flow

```
Admin panel ──► /api/v1/admin/watch/* ──► SQLite (watch_channels, watch_videos)
                                              ▲
YouTube feeds / Data API / oEmbed ──► sync every 3 h, rechecks (25 d, 7 d)
                                              │
App ──GET /api/v1/watch/videos (order=new, limit=12, offset…)──► JSON page
 │      ▲ cache first page in SharedPreferences (fallback offline)
 │      │
 ├─ WatchScreen (home rows, kinds, deities, continue watching)
 ├─ WatchFeedScreen (shorts pager / watch page) ──► POST …/view
 ├─ WatchChannelScreen (grid by channel)          ──► local history + seen list
 ├─ WatchSearchScreen (q=…)
 └─ WatchHistoryScreen (local only)
```

### 10.1 Repository (`MediaFeedRepository.fetchVideos`)

`GET {BACKEND_URL}/api/v1/watch/videos?lang=&format=&deity=&topic=&q=&channel=&order=new&offset=&limit=12`, timeout 8 s. On success the **first page** (offset 0, not search) is cached under the key in section 3. On any failure the cached first page is returned with `hasMore = false`; with no cache it throws. `recordView(id)` and `setLike(id, liked)` are fire-and-forget POSTs.

### 10.2 State (Riverpod)

- `typedef WatchQuery = ({String format, String deity, String topic, String q, String channel})`, built with `watchQuery(...)`. Records compare by value, so the home row and the feed it opens **share one list**.
- `watchFeedProvider` = `StateNotifierProvider.autoDispose.family<FeedNotifier<WatchVideo>, FeedState<WatchVideo>, WatchQuery>`, using the app language.
- `FeedState`: `items`, `deities`, `topics`, `loading`, `hasMore`, `failed`, `nextOffset`. `FeedNotifier.loadMore()` does nothing while loading or when there's no more; `retry()` starts over. Deities/topics are taken from the first page.
- Home queries: shorts `watchQuery(format: 'short')`, long `watchQuery(format: 'long')`; kind `watchQuery(topic: t)`; deity `watchQuery(deity: d)`; channel `watchQuery(channel: id, format: 'short'|'long')`; search `watchQuery(q: text)`.
- `watchHistoryProvider` (`WatchHistoryNotifier`): `opened`, `progress`, `remove`, `restore`, `clear`, `entryFor`.
- `watchSeenProvider` (`WatchSeenNotifier`, `Set<int>`): `seen(id)`. Read on the Watch home so it's loaded before a card is tapped.
- `watchTabEnabledProvider`: `featureFlags['watch_tab'] == true`.

### 10.3 Feed screen logic (`WatchFeedScreen`)

- `WatchFeedScreen.open(context, {query | videos, index, title})`: with a `query` it's a server feed; with `videos` a fixed list (history, continue watching). `index == null` means "start at the first unseen" (see all, kind, deity). Pushed on the **root navigator**.
- **Mode**: shorts pager if the starting video is vertical (or the query's format isn't `long`), else the watch page.
- `_onceOnly` = server feed **and** no channel **and** no search words. Then items are filtered: keep if not seen, or it's the start video, or it was already shown in this visit.
- `_shown(video)` (once per video per visit): `recordView`, `history.opened`, and (when `_onceOnly`) `seen.seen(id)`.
- Shorts pager: vertical `PageView` with `allowImplicitScrolling: true` (neighbours stay built), custom physics (section 2.3), the current page decided on `ScrollEndNotification` (`page.round()`), and a `+1` page for the spinner/end card. Loads more when 3 from the end. If everything loaded was seen, it keeps fetching automatically.
- Players exist for the current page and its two neighbours (`|i - current| ≤ 1`) while the app is visible; others show the poster.
- Resume position: read once per video from the history at build time (`resumable` → `pos`).

### 10.4 The player (`_InlinePlayer` + `watchPlayerHtml`)

A `WebView` (`webview_flutter`), JavaScript on, black background, `setMediaPlaybackRequiresUserGesture(false)` on Android, loading an HTML string with base URL `https://com.kaldhone.bhaktidhara/` (the embed origin; YouTube refuses embeds without one, error 153).

The HTML loads `https://www.youtube.com/iframe_api` and creates `YT.Player` with `playerVars: {autoplay:0, playsinline:1, rel:0, controls:1, fs:0, iv_load_policy:3, enablejsapi:1, loop:1, playlist:<id>, start:<seconds>, origin:<embed origin>}`.

- `onReady`: if **active** → unMute, volume 100, play; if **not active** (a neighbour) → mute and play ("prime").
- `onStateChange` to PLAYING: if active → post `playing`; if not active → pause and seek to the start position, so it waits fully buffered.
- `wpActivate()` (called when the page becomes current) → unMute + play. `wpDeactivate()` → pause + seek to 0.
- Every 5 s while active and playing → post `time:<pos>:<dur>` (saved as history progress).
- `onError` → post `error:<code>`; the app skips to the next video (immediately if active, or when it becomes active).
- For our own MP4s the same API is built on an HTML5 `<video>` (`autoplay` only when active, `preload="auto"` otherwise).

Flutter side: a `JavaScriptChannel` named `WatchPlayer` receives the messages. Until `playing` arrives the video's **thumbnail is shown over the WebView** (pointer-ignoring), and removed the moment it plays. Navigation guard: sign-in pages are blocked (`isSignInUrl`), and links to `youtube.com/watch`, `youtu.be`, `@handle`, `/channel`, `/shorts` open the **YouTube app** instead of inside the WebView. Analytics events: `watch_feed_open` (short/long) and `watch_unplayable`.

### 10.5 Smoothness on high refresh-rate screens (Android)

In `MainActivity`:
- `onCreate` / `onResume`: set `window.attributes.preferredDisplayModeId` to the display mode with the **highest refresh rate at the current resolution** (Android 6+).
- `onFlutterSurfaceViewCreated`: on the Flutter `SurfaceView`'s surface, call `surface.setFrameRate(<fastest rate>, FRAME_RATE_COMPATIBILITY_DEFAULT)` on create/change (Android 11+). Newer Android gives a surface that doesn't vote the "normal" rate (60 Hz on many 120 Hz phones); this makes swiping run at 120 fps.
- Don't enable Impeller (the project keeps it off).

---

## 11. Rebuilding it: checklist

1. Database tables and migrations (section 4).
2. YouTube helpers: id parsing, oEmbed check, channel resolve with the consent cookie, the three feeds, the optional Data API (section 5).
3. Filters and word lists (section 6, appendix).
4. Sync, reconsider-skipped, 25-day and 7-day rechecks, 3-hour schedule, background history reading (sections 5.3–5.4).
5. Public API with filters, search, two orderings, counts, paging (section 7); view and like endpoints.
6. Admin API and panel (sections 8–9); feature flag `watch_tab`.
7. App: repository with first-page cache, Riverpod family by query record, history and seen stores (sections 3, 10.1–10.2).
8. Screens: home, shorts pager, watch page, channel grid, search, history (section 2).
9. Player HTML and WebView with preloading, thumbnail until playing, resume, skip on error, YouTube links to the app (section 10.4).
10. Android refresh-rate code (section 10.5).
11. Tests: filter words (devotional and not), sync statuses, recheck/unblock, search by channel name/handle, ordering, the app's show-once rule, feed paging, watch page list, channel grid, history rules, player HTML.

---

## Appendix: word lists

Generated from `backend/app/watch_channels.py`. Matching rules are in section 6.

### Deities (`DEITY_WORDS`, checked in this order, first match wins)

| Deity key | Words |
|---|---|
| `Gajanan Maharaj` | gajanan maharaj, गजानन महाराज, शेगाव, shegaon |
| `Swami Samarth` | swami samarth, स्वामी समर्थ, akkalkot, अक्कलकोट |
| `Sai Baba` | sai baba, saibaba, shirdi, साई, साईं, शिर्डी |
| `Khatu Shyam` | khatu shyam, khatushyam, खाटू श्याम, खाटू |
| `Lord Ganesha` | ganesh, ganpati, ganapati, vinayak, ganesha, गणेश, गणपती, गणपति, विनायक, बाप्पा, सुखकर्ता, अथर्वशीर्ष, atharvashirsha |
| `Lord Hanuman` | hanuman, bajrang, maruti, हनुमान, बजरंग, मारुती, अंजनी |
| `Lord Vitthal` | vitthal, vithoba, pandurang, pandharpur, विठ्ठल, विठोबा, पांडुरंग, पंढरी |
| `Lord Datta` | dattatreya, datta guru, दत्तात्रेय, दत्त गुरु, गुरुदेव दत्त, दिगंबरा |
| `Lord Khandoba` | khandoba, malhari, jejuri, खंडोबा, मल्हारी, जेजुरी |
| `Lord Shani` | shani dev, shani, शनि, शनी |
| `Lord Shiva` | shiv, shiva, shivaya, shivay, shiv ji, mahadev, bholenath, shankar, mahakal, shambhu, शिव, महादेव, भोले, शंकर, शंभू, शम्भू, महाकाल, नमः शिवाय |
| `Lord Krishna` | krishna, kanha, kanhaji, govind, gopal, murli, shyam, govardhan, goverdhan, vrindavan, barsana, कृष्ण, कान्हा, गोविंद, गोपाल, मुरली, श्याम |
| `Radha` | radha, radhe, radhakrishna, radhekrishna, radhey, राधा, राधे |
| `Lord Rama` | shri ram, sri ram, jai shree ram, jai shri ram, ram ji, ramji, ram, ramayan, sitaram, siyaram, raghupati, ayodhya, ram lalla, ramlala, राम, रघुपति, सीताराम, सियाराम, रामायण, अयोध्या |
| `Goddess Lakshmi` | lakshmi, laxmi, mahalaxmi, mahalakshmi, ambabai, kolhapur, लक्ष्मी, महालक्ष्मी, अंबाबाई, करवीर |
| `Goddess Tuljabhavani` | tulja bhavani, tuljabhavani, तुळजा भवानी, तुळजाभवानी, भवानी |
| `Goddess Durga` | durga, ambe, devi, maiya, mata rani, मैया, माता रानी, देवी, navratri, sherawali, दुर्गा, अंबे, नवरात्र, शेरावाली |
| `Lord Vishnu` | vishnu, narayan, विष्णु, विष्णू, नारायण |
| `Lord Venkatesh` | venkatesh, tirupati, balaji, व्यंकटेश, वेंकटेश, तिरुपती, बालाजी |

### Devotional words (`DEVOTIONAL_WORDS`, whole words)

aarti, arti, bhajan, katha, mantra, stotra, chalisa, kirtan, abhang, bhakti, puja, pooja, jaap, jap, satsang, pravachan, stuti, naam, dhun, shloka, आरती, भजन, कथा, मंत्र, स्तोत्र, चालीसा, कीर्तन, अभंग, भक्ति, भक्ती, पूजा, जप, सत्संग, प्रवचन, स्तुति, स्तुती, नाम, धून, श्लोक, जय, god, gods, goddess, heaven, temple, holi, devi, muni, yama, diwali, deepavali, navratri, dussehra, dasara, devotional, chhath, chhat, kedarnath, badrinath, vaishno, amarnath, somnath, jyotirling, sawan, savan, kanwar, kawad, sita, veda, vedas, bhaktigeet, bhaktigeete, bhaktigeete, bhakti geet, kuldevi, kuldevta, kulswami, kuldaivat, mauli, jogwa, gondhal, palkhi, wari, kalubai, ekvira, ekavira, jogeshwari, yamai, renuka, saptashrungi, mhasoba, biroba, jyotiba, jotiba, sidhnath, siddhnath, bhojling, bhairav, bhairavnath, dnyaneshwar, tukaram, namdev, eknath, sant, भक्तीगीत, भक्तिगीत, भक्ती गीत, कुलदेवी, कुलदैवत, कुलस्वामी, कुलस्वामिनी, माऊली, माउली, जोगवा, गोंधळ, पालखी, वारी, काळूबाई, काळुबाई, एकवीरा, एकविरा, जोगेश्वरी, यमाई, रेणुका, सप्तशृंगी, म्हसोबा, बिरोबा, ज्योतिबा, जोतिबा, सिद्धनाथ, सिध्दनाथ, भोजलिंग, भोजलींग, भैरव, भैरवनाथ, ज्ञानेश्वर, तुकाराम, नामदेव, एकनाथ, संत

### Story stems (`STORY_STEMS`, match at the start of a word; also make a video `katha`)

mahabharat, ramayan, ramcharit, puran, bhagwat, bhagavat, gita, geeta, upanishad, vedic, sanatan, hindu, mytholog, dharma, devta, devata, rishi, avatar, asura, rakshas, yaksh, apsara, swarg, naraka, kailash, vaikunth, pandav, kaurav, bhishma, karna, arjun, draupadi, kunti, yudhishthir, bheem, duryodhan, drona, shakuni, abhimanyu, eklavya, shantanu, ganga, kurukshetra, ravan, lakshman, hanumant, vibhishan, kumbhkaran, meghnad, narasimha, narsimha, narsingh, prahlad, holika, hiranyakashyap, dhruv, vaman, parshuram, parashuram, samudra manthan, yamraj, chitragupt, indra, brahma, narad, markandey, savitri, nachiket, kaliyug, satyug, dwapar, treta, karma, moksha, vanvas, vanvaas, swayamvar, yagya, yajna, tapasya, mandir, janmashtami, shivratri, ambabai, kalubai, ekvira, jyotiba, jotiba, sidhnath, khandob, vitthal, pandurang, bhai dooj, bhaubeej, raksha bandhan, ekadashi, purnima, chaturthi, makar sankranti, वनवास, स्वयंवर, यज्ञ, तपस्या, मंदिर, दिवाली, होली, नवरात्रि, दशहरा, जन्माष्टमी, शिवरात्रि, भाई दूज, एकादशी, पूर्णिमा, चतुर्थी, महाभारत, रामायण, पुराण, भागवत, गीता, वेद, उपनिषद, सनातन, धर्म, देवता, देवी, ऋषि, मुनि, अवतार, असुर, राक्षस, स्वर्ग, नरक, पांडव, कौरव, भीष्म, कर्ण, अर्जुन, द्रौपदी, कुंती, रावण, सीता, लक्ष्मण, नरसिंह, प्रह्लाद, होलिका, समुद्र मंथन, यमराज, इंद्र, ब्रह्मा, नारद, कलियुग, श्राप, कवच

### Kinds (`TOPIC_WORDS`, checked in this order)

| Kind | Words |
|---|---|
| `aarti` | aarti, arti, aarati, आरती |
| `mantra` | mantra, mantras, stotra, stotram, jaap, jap, shloka, shlok, stuti, naamjap, मंत्र, मन्त्र, स्तोत्र, जप, श्लोक, स्तुति, स्तुती, नामजप |
| `bhajan` | bhajan, bhajans, kirtan, abhang, chalisa, dhun, song, songs, geet, bhakti geet, भजन, कीर्तन, अभंग, चालीसा, धून, गीत, गाणे, गाणी |
| `katha` | katha, kathayen, kahani, kahaniyan, kahaniya, story, stories, pravachan, episode, episodes, leela, lila, adhyay, कथा, कथाएं, कहानी, कहानियां, गोष्ट, गोष्टी, प्रवचन, एपिसोड, 'भाग ', लीला, अध्याय |
