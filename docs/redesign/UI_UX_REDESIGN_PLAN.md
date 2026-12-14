# BhaktiDhara: UI/UX Restructure & Liquid Glass Redesign Plan

**Audience:** users aged 50+, many new to smartphones, using the app in Marathi, Hindi or English, mostly on Android phones.
**Goal:** a first-time user can find any aarti, light the diya, or check today's tithi in **3 taps or fewer**, without help.
**Stack:** Flutter (Riverpod). The plan uses Flutter vocabulary throughout.

---

## Part 1: What is wrong today (analysis)

### 1.1 Navigation is confusing

Current bottom bar (from `dashboard_screen.dart`): **Home · Mandir · Horoscope · Bhandar · More**.

| Problem | Where | Why it hurts a 50+ user |
| --- | --- | --- |
| **"Mandir" looks like a tab but isn't one.** Tapping it pushes a full screen (`openGarbhagriha`), so the tab bar disappears. | `dashboard_screen.dart`, `onTap` → `_DashTab.mandir` | Users lose the bottom bar and don't know how to get back. A tab should switch views, not open a new screen. |
| **The number of tabs changes.** Horoscope is behind a remote flag, so the bar has 4 or 5 items. | `if (on(AppRemoteConfig.horoscope))` | Muscle memory breaks: "the 4th button" means different things on different days. |
| **Bhandar and More are two "everything else" drawers with the same contents.** | `bhandar_screen.dart`, `more_screen.dart` | The user has to guess which one has the thing. |
| **Tab labels are drawn inside custom icons and scale down** (`showSelectedLabels: false` + `NavTabIcon`). | nav bar | Small, shrinking labels are the first thing older eyes lose. |
| **Double back to exit**, with a snackbar. | `PopScope` | Seniors press back once and think the app is frozen. |

**The same feature is reachable from up to 3 places:**

| Feature | Home | Bhandar | More | Tab |
| --- | :-: | :-: | :-: | :-: |
| Puja Vidhi / Puja Book | ✅ | ✅ | ✅ | |
| Calendar | | ✅ | ✅ | |
| Granth (scriptures) | | ✅ | ✅ | |
| Kundali / Milan / Grahan | | ✅ | ✅ | |
| Horoscope | | ✅ | | ✅ |
| Naam Jaap | ✅ | ✅ | | |

### 1.2 The Home screen is overloaded

Before the user sees a single deity, Home stacks **8 blocks**:

1. App bar (logo, VIP badge, language dropdown)
2. **Banner ad**
3. Remove Ads card + Puja Vidhi card
4. Naam Jaap card + Greetings card
5. Pinned search bar (with mic)
6. "Request a deity in 24 hours" banner
7. State/region filter chips
8. Deity grid: **3 columns, aspect 0.72**, so each card is roughly 110 pt wide on a normal phone

Then a "request deity" form at the bottom, plus **two floating buttons** (scroll to top and the voice orb), plus app notice banners on top.

For our audience this produces "where do I tap?" paralysis. The deity grid, the main reason people open the app, is pushed below the fold.

### 1.3 Things that interrupt the user

`festive_offer_popup`, `devotional_review_dialog`, app-open ad, rewarded interstitial on the Horoscope tab, `remote_notices` banners, `premium_blurred_gate`/`premium_content_blur`, the ghee offering prompt.
A 50+ first-time user often **can't tell an ad or popup from the app itself**, taps it by accident, and abandons the app.

### 1.4 The visual system is fragmented (measured in `lib/`)

| Metric | Count | Healthy target |
| --- | --- | --- |
| Hard-coded `Color(0x…)` uses | **1,634** (651 unique colors) | < 20 named tokens |
| Distinct `fontSize` values | **64** | 6–7 |
| Font families in use | **13** (Mukta, Plus Jakarta, Tiro, Noto ×4, Inter, Yatra, Cormorant, Martel, Cinzel, Roboto Mono) | 1, plus 1 display face |
| Text set at **≤ 12.5 pt** | **~170 places** (some at 9–10 pt) | 0 below 15 pt for this audience |
| Distinct corner radii | **22** | 4 |
| Files opening bottom sheets | 30 | Same thing, but one shared sheet style |
| Near-identical per-deity song screens | **~25** (`ganesha_songs_screen`, `hanuman_songs_screen` …) | **1** data-driven `DeityScreen` |

### 1.5 Contrast (computed, WCAG)

| Pair | Ratio | Verdict |
| --- | --- | --- |
| `textDark #3E2723` on cream `#FCF6E8` | 12.8:1 | ✅ excellent, keep |
| `textMuted #756E66` on cream | 4.66:1 | ⚠️ passes, but too faint for older eyes at small sizes |
| `primarySaffron #D84315` **as text** on cream | 4.12:1 | ❌ fails 4.5:1 for normal text |
| White on `cardPrimaryButton #E84A12` | 3.87:1 | ❌ fails for normal text; passes only because button text is 18 pt bold |

### 1.6 What already works (keep it)

- Warm saffron/maroon/cream palette: it fits the subject and isn't a template. **Keep the brand and refine it.**
- Mukta as the main face: excellent Devanagari + Latin. **Make it the only UI face.**
- `AppMotion` tokens already ban ease-in curves and keep durations short. That's a good base for Apple-style springs.
- The Mandir/garbhagriha screen is a strong signature experience, and the ideal place for glass controls.
- Voice search and the voice agent are great for users who struggle to type.

---

### 1.7 Device walkthrough (v1.2.33+55, Android 16, 14 Dec 2026)

The first draft was written from the code alone. The running app was then walked screen by screen on a real phone in debug mode. That walkthrough found screens and features the first draft had missed, and some problems that only show at runtime.

**Screens and features that are in the app but were missing from the first draft**

| Area | What the app has | Where it lives in the redesign |
| --- | --- | --- |
| Onboarding | Language, Ishta Devta grid (search, saints, Ashtavinayak, gramdaivat, state filter), then two permission prompts in a row | Onboarding: Language → Ishta Devta → aarti reminders (Part 5) |
| Mandir | 10+ sevas (flowers, bell, ghee diya, aarti thali, naivedya, dhoop, jal and milk abhishek, shankh, charan sparsh, naamjap), daily sankalp checklist, dhyan mode, clean view, sing-along (karaoke) aarti, deity switcher | Mandir tab: dock of 5 plus an "अधिक सेवा" sheet of 12; sankalp sheet; dhyan overlay; clean-view eye button |
| Naam Jaap | Counter with 108-bead mala, mantra choice, audio, history | Its own screen, opened from Today, the Mandir sheet and Rashi remedies |
| Horoscope | Daily and weekly rashi, ratings, lucky colour, number and direction, remedy, AI questions | Rashi screen, opened from Panchang and Today |
| Calendar | Month grid with tithi and festivals | Calendar screen, opened from Panchang ("महिना पहा") |
| Grahan | Upcoming eclipses with visibility and sutak | Card on the Panchang tab |
| Puja Vidhi | Library of vidhis and vrats, each with samagri, steps and mantras | Granth tab list and the Vidhi screen |
| Granth reader | Gita and other granths, shloka by shloka, with meaning | Reader screen (one shloka at a time, उच्चार toggle, text size) |
| Greetings | Festival greeting cards with photo and name | Greetings screen, opened from Today and Granth |
| Kundali and Milan | Birth chart form and matching | Kundali screen, opened from Panchang |
| Premium (VIP) | Monthly ₹51, 3 months ₹129, 6 months ₹229, yearly ₹399 | Premium sheet, opened from the ⚙︎ sheet |
| Reminders | Kakad and evening aarti notifications | Onboarding step 3 and an "आठवणी" group in the ⚙︎ sheet |
| Deity library | 16+ deities incl. saints (Dnyaneshwar, Gajanan Maharaj, Swami Samarth), gramdaivat (Khandoba, Renuka), state filters, "request a deity" | Aarti tab: chips for state and saints, request card at the end |
| Deity page | Aarti, Bhajan, Mantra, Stotra lists, mixed Marathi and Hindi items, some audio-only | Deity page: 4 segments, language pill and "वाचा · ऐका" / "फक्त ऐका" on every row |

**Problems seen on the device**

- *Interruptions*
  - Onboarding asks for notification and location permission back to back, then drops the user straight into the Mandir with no explanation.
  - Leaving the Mandir pops a reminder sheet.
  - A banner ad loads in onboarding.
  - Banners load late and push the layout down. A tap meant for a button hit an ad and opened the phone's app store.
  - An app-open interstitial appears when the app resumes.
  - The Horoscope tab forces a 30-second rewarded video before any text shows.
  - Large install ads sit right above the tab bar.
- *Duplication*
  - Puja Vidhi, Naam Jaap, Granth and Kundali each appear in 2 or 3 places.
  - Bhandar repeats the deity directory.
- *Language*
  - Dismissing the language dropdown with the Back button switched the app to Hindi.
  - The Gita meaning showed in Hindi while Marathi was selected.
  - Calendar festival names and the month header ("kartika") are in English.
  - Test notifications ("ffff", "mhasoba") are in Hindi.
- *Data to verify before release*
  - Daily Panchang showed वार रविवार on Monday 14 Dec.
  - Nakshatra हस्त and moonrise 01:20 AM look wrong for that day.
  - The day sheet showed राहू काळ at 20:41–22:04, which is at night.
  - The calendar tithis skip purnima.
  - The computed panchang and `assets/panchang/2026.json` differ by one day for some events (संकष्टी 27 vs 26 Dec, कालाष्टमी 31 vs 30 Dec).

**Constraint found:** the YouTube embed must stay visible (at least 200×200) while it plays. The redesigned player therefore keeps a full-width video card at the top of the lyrics screen and never hides it behind glass or a mini-player.

All of the screens above are now drawn in the design canvas, in the row "Screens the first draft missed", and are wired into the prototype.

---

## Part 2: New structure (information architecture)

### 2.1 Principle: one home for every feature

Every feature lives in **exactly one** place. Shortcuts on the Today screen are allowed, but they open the same screen the tab does.

### 2.2 New tab bar: 5 fixed tabs, always labelled, never hidden

| # | Tab (mr / hi / en) | Icon | What lives here |
| - | --- | --- | --- |
| 1 | **आज / आज / Today** | sun | Personal home: today's tithi & festival, "continue where you left off", my Ishta Devta, 4 big shortcuts |
| 2 | **आरती / आरती / Aarti** | book | All deities → one deity page → Aarti · Bhajan · Mantra · Stotra · Chalisa. Search lives here. |
| 3 | **मंदिर / मंदिर / Mandir** | diya | The garbhagriha, now a **real tab** (the tab bar floats over it as glass) |
| 4 | **पंचांग / पंचांग / Panchang** | calendar | Today's Panchang, Calendar, Horoscope, Kundali, Milan, Grahan & Sutak |
| 5 | **ग्रंथ / ग्रंथ / Granth** | scroll | Sacred Granths, Puja Vidhi (Puja Book), Greetings |

- **Settings, language, Premium, Help, Request a deity** move to a single round **profile/settings button** at the top right of Today, which opens a glass sheet. This replaces both **Bhandar and More** (both are deleted).
- **Naam Jaap** becomes a shortcut on Today, and a button inside Mandir (chanting happens at the altar).
- Horoscope moves inside Panchang, so remote flags hide a **row** and never a **tab**.
- Back button: a single press from a tab goes to Today; from Today, a single press shows a gentle "Close BhaktiDhara?" sheet with two large buttons. No timed double-press.

### 2.3 Sitemap

```
Today ─┬─ Today's tithi card ─────────────► Panchang (tab 4)
       ├─ Continue: "Ganpati Aarti" ───────► Aarti player
       ├─ My Ishta Devta card ─────────────► Deity page
       ├─ Shortcuts: Aarti · Diya · Jaap · Panchang
       └─ ⚙︎ (glass sheet): Language · Text size · Premium · Help · Request deity

Aarti ─┬─ Search (voice + text, recent + popular when empty)
       ├─ Region filter (one button → sheet, not a chip row)
       └─ Deity grid (2 columns) ──► Deity page ─┬─ [Aarti|Bhajan|Mantra|Stotra|Chalisa]
                                                 └─► Player / lyrics reader

Mandir ─── Garbhagriha (glass controls: Aarti · Ghanti · Shankh · Diya · Jaap · Change deity)

Panchang ─ Today ▸ Calendar ▸ Horoscope ▸ Kundali ▸ Milan ▸ Grahan

Granth ─── Granths ▸ Puja Vidhi ▸ Greetings
```

**Depth rule:** no feature is more than **3 taps** from launch.

### 2.4 Screen wireframes (compact phone, 360–393 pt wide)

**Today**
```
┌───────────────────────────────────┐
│ शुभ प्रभात 🙏                   (⚙︎) │ ← large title; ⚙︎ = glass button
│ सोमवार, १४ डिसेंबर                 │
│ ┌───────────────────────────────┐ │
│ │ 🌙 मार्गशीर्ष शुक्ल पंचमी         │ │ ← today card (content layer, opaque)
│ │ राहु काळ 07:30–09:00   ›        │ │
│ └───────────────────────────────┘ │
│ ┌───────────────────────────────┐ │
│ │ [Ganpati image]  पुढे चालू ठेवा  │ │ ← "Continue": the #1 action
│ │ सुखकर्ता दुःखहर्ता    ▶ ऐका      │ │
│ └───────────────────────────────┘ │
│ ┌──────────┐ ┌──────────┐         │
│ │  आरती    │ │ दिवा लावा │         │ ← 2×2 big shortcuts, ≥ 96 pt tall
│ ├──────────┤ ├──────────┤         │
│ │ नामजप    │ │ पंचांग    │         │
│ └──────────┘ └──────────┘         │
│   (one banner ad, here, max)      │
│ ╭───────────────────────────────╮ │
│ │ ☀︎आज  📖आरती  🪔मंदिर  📅पंचांग  📜ग्रंथ│ │ ← floating glass tab bar
│ ╰───────────────────────────────╯ │
└───────────────────────────────────┘
```

**Aarti library**
```
┌───────────────────────────────────┐
│ आरती                               │ ← large title, collapses to glass nav bar on scroll
│ ╭ 🔍 देवाचे नाव शोधा…        🎤 ╮   │ ← glass search field
│ [ सर्व राज्ये ▾ ]                    │ ← one filter button → sheet
│ ┌──────────────┐ ┌──────────────┐ │
│ │   [image]    │ │   [image]    │ │ ← 2 columns, image + 20 pt name
│ │   गणपती       │ │   हनुमान      │ │
│ │  १२ आरत्या    │ │  ८ आरत्या     │ │
│ └──────────────┘ └──────────────┘ │
└───────────────────────────────────┘
```

**Deity page** (replaces ~25 per-deity screens)
```
┌───────────────────────────────────┐
│ (‹)                         (♡)  │ ← glass circle buttons over the hero image
│        [ large deity image ]      │ ← hero morphs from the grid card
│ ─────── गणपती ───────               │
│ ╭ आरती │ भजन │ मंत्र │ स्तोत्र │ चालीसा ╮ │ ← glass segmented control (sticky)
│ ┌───────────────────────────────┐ │
│ │ सुखकर्ता दुःखहर्ता      ▶ 4:12  │ │ ← 64 pt rows, play button on the right
│ ├───────────────────────────────┤ │
│ │ जय गणेश देवा           ▶ 3:40  │ │
│ └───────────────────────────────┘ │
└───────────────────────────────────┘
```

**Player / lyrics reader**: lyrics at 22–26 pt (adjustable), auto-scrolls with audio, plus a **glass mini-player** above the tab bar: ⏮ ▶ ⏭ and one large "Aarti mode" button that opens Mandir with this aarti.

---

## Part 3: Visual design system: "Glass Mandir"

### 3.1 What "macOS / iOS Liquid Glass, same to same" means in practice

Apple's own rule is that Liquid Glass is used **only on the floating control layer**: tab bars, toolbars, navigation bars, sheets, popovers, menus, and media controls. Content (cards, lists, lyrics, images) stays opaque. That is what makes macOS Tahoe and iOS 26 look the way they do. To look **exactly** like Apple, we follow that rule too. Putting glass everywhere is what makes imitations look cheap and hard to read, and readability matters most for our audience.

| Gets glass (functional layer) | Stays opaque/solid (content layer) |
| --- | --- |
| Floating capsule tab bar | Deity cards, lists, rows |
| Collapsing top navigation bar (with scroll-edge blur) | Lyrics text |
| Search field | Today/Panchang cards |
| Bottom sheets & menus (settings, filters, language) | Kundali charts, calendar grid |
| Mini audio player | Images |
| Round back/♡/⚙︎ buttons over images | Ads (must never look like app controls) |
| Mandir controls over the murti (*clear* glass + 35% dim) | |
| Segmented control on deity page | |

**Honest limits in Flutter on Android:**
- Flutter has no native Liquid Glass. We rebuild it: `BackdropFilter` blur + saturation, a translucent tint, a 1 px specular rim, an inner highlight, and a soft shadow. That covers about 90% of the look. True **lensing/refraction** at the edges needs a custom fragment shader. That is phase 6 polish, enabled only on capable devices.
- **SF Pro and SF Symbols are licensed only for Apple platforms**, and SF Pro has no Devanagari. We keep **Mukta** (it already matches SF's proportions well) and use rounded, filled icons in the SF style from an open-licensed set (e.g. `cupertino_icons`, or custom vector icons).
- Blur is expensive on budget Android phones, which many of our users have. Every glass surface needs a **performance tier** (§3.6).

### 3.2 Color tokens (all ratios computed)

| Token | Light | Dark | Contrast | Role |
| --- | --- | --- | --- | --- |
| `bg` | `#FCF6E8` cream | `#1C1512` | n/a | Page background (gives the glass something warm to pick up) |
| `surface` | `#FFFFFF` | `#2A211D` | n/a | Opaque cards |
| `textPrimary` | `#3E2723` | `#F5EDE3` | 12.8:1 / 15.5:1 | Titles, body, lyrics |
| `textSecondary` | **`#5C534B`** (was `#756E66`) | `#BFB3A6` | 7.0:1 / 8.8:1 | Subtitles, captions |
| `accent` (saffron) | **`#B3360E`** for text/icons | `#FF8A50` | 5.7:1 / 7.7:1 | Selected tab, links, status |
| `accentFill` | `#C2410C` | `#E8591E` | white on it: 5.2:1 | **Only** primary buttons (max 1 per screen) |
| `maroon` | `#7B1E1E` | `#D9827A` | n/a | Festival/brand moments in content only |
| `gold` | `#C58B25` | `#E0B05A` | n/a | Decorative only, never for text |
| `glassTint` | white @ 62% | `#1C1512` @ 55% | n/a | Regular glass fill |

Rules: brand color stays **off** the glass bars except the selected-tab icon and one primary button. Saffron lives in the content (images, festival cards) and shows through the glass. That is how Apple says to carry a brand on glass.

Dark mode follows the **system** setting (no in-app toggle), but a "Night pooja" option can dim the Mandir.

### 3.3 Typography (one family: Mukta; Tiro Devanagari only for lyrics/granth display)

Sized for 50+. Every style scales with the phone's text size up to 200%.

| Style | Size / weight | Use |
| --- | --- | --- |
| `largeTitle` | 34 / 700 | Screen titles (Today, Aarti…) |
| `title` | 26 / 700 | Deity name, section heads |
| `headline` | 20 / 600 | Card titles, list row titles |
| `body` | 19 / 400 | Default text |
| `lyrics` | 24 / 500, line height 1.6 (Tiro Devanagari) | Aarti/granth reading, user-adjustable 20–34 |
| `callout` | 17 / 500 | Buttons, tab labels (labels are always shown) |
| `caption` | 15 / 500 | Smallest text allowed anywhere |

Remove: Plus Jakarta, Inter, Cormorant, Cinzel, Martel, Yatra One, Roboto Mono, Noto Serif (keep any that a **generated share image** needs, but not in the UI).

### 3.4 Shape, spacing, touch

- Spacing on a 4/8 grid: 4, 8, 12, 16, 24, 32, 48.
- Radii: **4 only**. `12` small controls, `20` cards, `28` sheets and big tiles, `capsule` for the tab bar, search and pills. Use continuous ("squircle") corners via `ContinuousRectangleBorder` (or a superellipse) to get the Apple look.
- Touch targets: **minimum 56×56 pt** for this audience (Apple's default is 44), and 64 pt list rows.
- One primary button per screen. Every icon has a text label.

### 3.5 Motion: the Apple feel

Apple's motion is **spring-based**, not duration-based. We add spring tokens to `AppMotion`:

| Token | Flutter `SpringDescription` (approx.) | Used for |
| --- | --- | --- |
| `snappy` | response 0.30 s, damping 0.85 | Button press, toggle, tab selection |
| `smooth` | response 0.45 s, damping 1.0 | Sheets, navigation pushes, nav bar collapse |
| `bouncy` | response 0.50 s, damping 0.70 | Glass blob morph, success moments (diya lit, jaap mala complete) |

Signature micro-interactions:
1. **Tab bar glass droplet**: the selected-tab lozenge *slides and stretches* like liquid between tabs (springs to `bouncy`), and briefly **expands and brightens** under the finger on press.
2. **Press response on glass**: scale 0.96 + specular highlight that follows the touch point + light haptic.
3. **Scroll-edge effect**: content blurs and fades as it scrolls under the top bar and tab bar; the large title collapses into the glass nav bar.
4. **Tab bar stays full size.** iOS 26 shrinks the tab bar to an icon-only capsule on scroll, but we **deliberately skip that**: hiding labels makes tabs harder to find for our 50+ users.
5. **Hero morph**: deity card → deity page image (Flutter `Hero` + spring).
6. **Sheets** rise with `smooth`, support medium and large detents, and have a grabber. The page behind scales to 0.94.
7. **Glass morphing**: adjacent glass buttons (Mandir controls) merge into one capsule when they get close, using a `GlassGroup` with a metaball shader in the capable tier.

**Reduce motion** (`MediaQuery.disableAnimations`) replaces all of this with 150 ms cross-fades.

### 3.6 Performance & accessibility tiers for glass

| Tier | When | Rendering |
| --- | --- | --- |
| **Full** | Capable device (benchmark at first run + RAM ≥ 6 GB), no accessibility flags | Blur 30 + saturation 1.4 + shader refraction + specular |
| **Lite** | Mid devices | Blur 20 + tint + rim, no shader |
| **Solid** | Low-end, `highContrast`, or in-app "Clear display" toggle | Opaque `surface` at 96% + 1 px border, no blur |

An in-app **"साधा दिसणे / Simple display"** setting in ⚙︎ forces Solid. Flutter can't read the OS "Reduce transparency" setting, so this toggle stands in for it.

### 3.7 Component kit to build (`lib/core/design/`)

`GlassSurface` · `GlassTabBar` · `GlassNavBar` (large title + collapse) · `GlassSearchField` · `GlassSheet` · `GlassButton` (circle / capsule / prominent) · `GlassSegmentedControl` · `GlassMiniPlayer` · `GlassGroup` (morphing) · `BhaktiCard` (opaque) · `BhaktiListRow` · `ShortcutTile` · `AppTokens` (colors, type, spacing, radii, springs) · `GlassTier` provider.

All screens use only these. A lint/test that fails on new `Color(0x` or `fontSize:` literals outside `lib/core/design/` keeps it that way.

### 3.8 Mandir tab: "दिव्य आकाश" (decided 14 Dec 2026)

The brown garbhagriha look (sanctum photo, arch, toran, bells, brass diya, kalash, teak doors) is dropped. Only the deity images stay; everything else is drawn in code.

- **Scene:** the murti sits on a pink lotus on a lake, in front of a sun (or moon) halo with slowly turning rays, hills and two small temple silhouettes. Clay diyas float on the water. Agarbatti and the naivedya plate rest on lily pads.
- **Sky follows the prahar** that `real_garbhagriha_screen.dart` already computes:

  | Prahar | Sky | Glass |
  | --- | --- | --- |
  | प्रातः | indigo to rose to peach, birds | light glass |
  | मध्यान्ह | blue sky, green hills, clouds | light glass |
  | संध्या | violet to coral to amber | light glass |
  | शयन | navy, moon, stars, fireflies | dark glass |
- **Sevas:**
  - The tray shows all 10 sevas as colourful round tiles, each with its own gradient and a white icon. Each of the 5 sankalp sevas ticks its own tile.
  - Each seva plays its own moment:

    | Seva | What happens |
    | --- | --- |
    | Ghanta | a bell comes down and swings |
    | Pushpanjali | petals fall, then a marigold garland stays |
    | Jal / milk | a lota pours, with a sheen over the murti |
    | Ghee | drops fall into the akhand diya and the flame grows |
    | Shankh | a spinning mandala |
    | Charan | flowers at the feet |
    | Aarti | a thali circles the deity |
- **Entrance:** saffron silk curtains part on arrival and when the deity changes, while the bell rings.
- **When a tray or sheet opens,** only the deity group zooms out. The sky and lake stay full-bleed, so no edges show.
- **Fix from the device walkthrough:** in nirmal darshan, the "माझी पूजा शेअर करा" pill overlaps the back arrow. In the new design, darshan view shows a single "सेवा दाखवा" pill.

---

## Part 4: Ads, premium and popups (business trade-off)

Ads and premium pay for the app, so this plan **moves** them rather than removing them.

| Today | New rule |
| --- | --- |
| Banner at top of Home, under the app bar | One banner on Today, **below** the shortcuts, labelled "जाहिरात / Ad" in a clearly different card style. No banners in the player, Mandir or lyrics. |
| Interstitial when opening the Horoscope tab | Interstitial only on **exit** from a completed flow (after an aarti ends, after a Kundali result), never on tab switch, max 1 per session. |
| Festive popup, review dialog, notices, app-open ad can all appear in the first minutes | **At most one interruption per session**, never in the first session, never on launch. Review prompt only after a completed aarti on the 3rd+ day. |
| "Remove Ads" card on Home | Moves into ⚙︎ sheet + one quiet row on Today after day 3. |
| Premium blur over content | Keep, but the lock shows a large, plain-language button ("Unlock with Premium") and never blurs navigation. |

Measure revenue per user before and after (Phase 7) and adjust.

---

## Part 5: Onboarding (first run)

3 steps, large buttons, voice-over friendly:
1. **Language** (मराठी / हिंदी / English): three huge buttons, each written in its own script.
2. **Your Ishta Devta**: a grid of 9 deities, plus "Skip".
3. **Aarti reminders**: two toggles (काकड आरती 6:00, संध्याकाळची आरती 6:30) and "हो, आठवण द्या" / "आत्ता नको". The notification permission is asked only if the user says yes here.
→ Lands on **Today** with the chosen deity's aarti ready under "Continue". Text size is offered from the ⚙︎ sheet and the A−/A+ buttons in the reader.

Location permission is asked **only in context**: the first time Panchang is opened, with the reason shown (sunrise and Rahu Kaal for your city). No ads in onboarding, and no forced video ad before the horoscope.

---

## Part 6: Phased roadmap

| Phase | Scope | Main files touched | Done when |
| --- | --- | --- | --- |
| **0. Foundations** (1 wk) | `AppTokens`, springs, `GlassSurface` + tiers, widget gallery debug screen | new `lib/core/design/`, `theme.dart`, `motion.dart` | Gallery shows every component in light/dark/solid/large-text |
| **1. Shell & navigation** (1 wk) | 5-tab `GlassTabBar`, Mandir becomes a real tab, delete Bhandar + More, ⚙︎ sheet, new back behaviour | `dashboard_screen.dart` (split it up: it is 3,400 lines), `bhandar_screen.dart`, `more_screen.dart` | Every old destination reachable in ≤ 3 taps; tests updated |
| **2. Today** (1 wk) | New Today screen, "Continue", shortcuts, today card | new `today_screen.dart` | Task test: "open yesterday's aarti" < 10 s |
| **3. Aarti + unified Deity page** (2 wks) | 2-column library, glass search, one data-driven `DeityScreen` replacing ~25 song screens | `deity_aarti_list_screen.dart`, `*_songs_screen.dart`, catalogs | All `*_songs_flow_test.dart` pass against the new screen |
| **4. Player & reader** (1 wk) | Lyrics reader, adjustable size, glass mini-player | `altar_screen.dart`, audio service | Lyrics ≥ 22 pt default; controls ≥ 56 pt |
| **5. Mandir, Panchang, Granth** (2 wks) | Clear-glass Mandir controls, Panchang hub, Granth hub | `real_garbhagriha_screen.dart`, panchang/calendar/kundali screens, granth screens | Visual parity with gallery |
| **6. Motion & glass polish** (1 wk) | Refraction shader, droplet tab morph, `GlassGroup` merging, haptics | `lib/core/design/` | 60 fps on a reference low-end phone in Lite tier |
| **7. Ads/popup policy + onboarding** (1 wk) | Part 4 + Part 5 | ad services, `remote_notices`, onboarding | One interruption per session max |
| **8. Validate** (ongoing) | 5–8 users aged 55–75, in person, on their own phones | n/a | Success rate on the 5 core tasks ≥ 90% |

**5 core usability tasks** (measure before and after, with Clarity + in-person sessions):
1. Play Hanuman Chalisa.
2. Light the diya in the Mandir.
3. Find today's tithi and Rahu Kaal.
4. Make the aarti text bigger.
5. Go back to the home screen from a lyrics page.

---

## Part 7: Decisions needed before Phase 1

1. **Tab set**: confirm the 5 tabs (Today · Aarti · Mandir · Panchang · Granth).
2. **Ad placement changes** in Part 4: they affect revenue, so they need your sign-off.
3. **Prototype first?** Recommended: build a clickable HTML prototype of Today, Aarti, Deity page and the glass tab bar with the real animations, and test it with 3–5 seniors **before** changing Flutter code.
