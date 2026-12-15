# Wallpapers: plan

Date: 2026-12-15. Status: built (Direction A), tested locally and on the emulator; not yet deployed.

## What the user gets

1. **Today tab:** a new "वॉलपेपर" card. It shows three of the newest wallpapers and a count, and opens the wallpaper section.
2. **Deity grid:** one tile per category (हनुमान, गणपती, विठ्ठल …), each with a cover image and how many wallpapers it holds.
3. **Deity's wallpapers:** a grid of that category's wallpapers, newest first, loading more as you scroll.
4. **Viewer:** full screen, swipe left and right through the category. Buttons: set as wallpaper (home screen, lock screen, or both), save to gallery, share.

Everything above comes from the server. A new category or wallpaper added in the admin panel shows in the app the next time the section is opened or pulled to refresh. No app update is needed.

## What exists today

- `backend/app/wallpapers.py`: a `wallpapers` table with a free-text `deity` column, public list and download-count routes, and admin upload, edit and delete routes. **It is not connected:** `main.py` never includes its routers, so none of these routes are live.
- Admin upload is capped at **3 MB**, reads the whole file into memory, and nginx is set to `client_max_body_size 20m`.
- `admin.html` has **no wallpaper section**.
- App: `wallpapers_screen.dart` (one grid with deity filter chips), `WallpaperSetter` calling the native channel `bhaktidhara/wallpaper`. **The Android side of that channel is missing** (lost along with yesterday's Watch wiring), so "set as wallpaper" can't work yet.
- The app already has the `wallpapers` remote flag, `cached_network_image` and `gal` (save to gallery).

## Backend

### Data

New table `wallpaper_categories`:

| Column | Meaning |
|---|---|
| `id` | number |
| `slug` | stable id used by the app, e.g. `hanuman` |
| `deity_key` | optional link to a catalog deity, e.g. `Lord Hanuman`. Gives the app the deity's names and lets "Hanuman" here match Hanuman elsewhere in the app |
| `name_mr`, `name_hi`, `name_en` | shown names; filled from the catalog deity when linked, editable |
| `cover_wallpaper_id` | which wallpaper is the tile's cover; empty means "newest" |
| `sort_order`, `active` | order in the grid, and hidden/visible |
| `created_at`, `updated_at` | |

Categories don't have to be deities: सण (festivals), निसर्ग, मंदिरे work the same way.

`wallpapers` gains `category_id`, `original_file` (the untouched upload), `original_bytes` and `title`. Existing rows are moved into categories made from their `deity` text, once, on startup.

### Public API (the app)

- `GET /api/v1/wallpapers/categories`: visible categories in order, each with names, cover thumbnail, count and the newest date. Sent with an ETag so a repeat open costs almost nothing.
- `GET /api/v1/wallpapers?category=hanuman&cursor=…`: 30 at a time, newest first (or the admin's order).
- `POST /api/v1/wallpapers/{id}/download`: already exists; counts sets and saves.

### Admin API

- Categories: create, list, edit (names, link to deity, cover, visible), reorder, delete.
- Wallpapers: upload many at once, edit (title, move to another category, hide, reorder), delete, delete or move many at once.
- **Deleting a category that still has wallpapers** asks: delete them too, or move them to another category. Nothing is deleted silently.
- Every change goes to the existing admin action log.

### Large uploads ("no limit")

No size limit is set in the app or the admin panel. To make that safe:

- The upload is **streamed to disk in pieces**, never read whole into memory, so a 200 MB file doesn't crash the server.
- nginx: `client_max_body_size 0` (no limit) and longer timeouts, **only on the admin wallpaper upload route**. Everything else keeps its current limits.
- The admin panel uploads each file separately with its own progress bar, and a failed file can be retried without re-sending the rest.
- **Phones never download the original.** From each upload the server makes:
  - a thumbnail (WebP, 480 px wide, ~40 KB) for grids,
  - a phone version (JPEG, 1600 px wide, ~600 KB) for the viewer and for setting the wallpaper,
  - and keeps the original in R2 for your records and future higher-resolution phones.

  A 40 MB photo therefore costs a user about 600 KB, not 40 MB.
- Portrait check stays (wallpapers must be taller than wide). Tiny images (under 1080 px wide) get a warning in the admin panel but are allowed.
- Images are re-encoded, which strips location data and other metadata.

The server's disk and R2 bucket are the only real limit. The admin page shows total storage used.

## Admin panel

A new "Wallpapers" section in `admin.html`:

1. **Categories list:** cover, names, count, visible toggle, drag to reorder, "+ नवीन श्रेणी" (pick a catalog deity or type a name).
2. **Category page:** drop many images at once, a progress bar per file, the grid of its wallpapers with select-many → move / hide / delete, click one to edit its title or make it the cover.
3. A preview of how the category tile looks in the app.

## App

- **Today card** (`today_view.dart`), shown only when the `wallpapers` flag is on and the server returns at least one category.
- **New screens:** `WallpaperCategoriesScreen` (deity grid), `WallpaperCategoryScreen` (one deity's grid, endless scroll, pull to refresh), `WallpaperViewer` (swipe, set, save, share). The current `wallpapers_screen.dart` is replaced.
- **Android:** add the missing `bhaktidhara/wallpaper` channel in `MainActivity.kt` using `WallpaperManager` (home, lock or both). Setting a wallpaper needs only the `SET_WALLPAPER` permission, which shows no prompt.
- **Caching:** the category list is kept on the phone, so the grid opens at once and offline shows what was seen before.
- **Analytics:** opening a category, setting, saving and sharing, per wallpaper.

## Order of work

1. Backend: tables, migration, public and admin routes, streamed upload, the three image sizes, tests. Connect the routers in `main.py`.
2. Admin panel section.
3. App: data layer, three screens, Today card, Android setter.
4. Check end to end on the emulator against a local server, then on your phone.
5. Deploy: you run the server deploy and the nginx change, since they touch production.

## Decisions for you

- **Design:** pick one of the three directions on the canvas.
- **Ads:** none in the wallpaper section (recommended), or a banner on the deity grid only.
- **Premium:** all wallpapers free (recommended to start), or some marked premium.

## Going live

1. Deploy the backend (`app/wallpapers.py`, `app/main.py`, `app/static/admin.html`). On first start it creates the categories table and moves any older wallpapers into one category per deity.
2. nginx: add the `location = /api/v1/admin/wallpapers` block from `backend/README.md`, then `sudo nginx -t && sudo systemctl reload nginx`. Without it, nginx's 20 MB limit still applies to uploads.
3. The upload is first written next to the media folder on the server, so the server needs free disk space for the largest file you upload (plus the original, kept on R2 when R2 is on).
4. Admin panel → Wallpapers: create categories and upload.
5. Admin panel → App Control: turn on the `wallpapers` feature flag. The Today card stays hidden until the flag is on and at least one category has a wallpaper.
6. Ship the app update (new screens, the Today card, and the Android code that sets the wallpaper).

## Decided during the build

- Ads: unchanged from the earlier wallpaper screen (the interstitial before set and save). No new ads were added.
- All wallpapers are free.
- Largest single image: 200 megapixels (a 144 MP PNG needed about 1 GB of server memory to process). File size itself is not limited.
- Setting a wallpaper on Android 12+ makes the system re-colour itself and recreate the app's screen. The app now keeps its state through that (it comes back in about half a second, on the same wallpaper), and the app-open ad no longer treats it as the user returning.
