# Copyright review and complaint handling

Internal handover for the BhaktiDhara rights system. Nothing here has been
deployed, no production data was read or changed, and enforcement is off.

## How it fits together

| Part | Where |
| --- | --- |
| Text identity (Unicode NFC + whitespace only) | `backend/app/rights/textnorm.py`, `lib/domain/rights/lyric_fingerprint.dart` (shared vectors in `test/fixtures/lyric_fingerprint_vectors.json`) |
| Inventory of every lyric page | `tool/export_lyric_pages.dart` (bundled app text), `backend/app/rights/inventory.py` (remote catalog, web pages) |
| Read-only dry run and review CSV | `python -m app.rights.dry_run` |
| Pre-release check for new bundled text | `python -m app.rights.release_check` |
| Reversible migration | `python -m app.rights.schema up / down / status` |
| Decisions, licences, pauses, enforcement | `backend/app/rights/service.py`, `policy.py` |
| Complaint inbox, cases, reminders, alerts | `backend/app/rights/cases.py`, `alerts.py` |
| Admin screen | `/admin/rights` (personal staff token, roles viewer < reviewer < admin) |
| Public report form | app: "Report a copyright concern" on song, video and Puja Book pages; web: `/copyright-report` |
| App policy | `GET /api/v1/content-policy`, cached on device, rechecked on launch, resume, every 15 min and after reconnect |

Precedence on every surface: **pause → awaiting approval → enforcement → shown**.
A pause beats every approval and setting. Pausing the original text also hides
its linked Roman text and translations. The official YouTube player stays when
only the text is withheld and the video is not paused.

## Dry run (read-only)

```bash
# 1. Export the text bundled in this checkout (no network, no DB)
dart run tool/export_lyric_pages.dart --out exports/private/rights/bundled_lyric_pages.json

# 2a. Against a production DB copy (opened with mode=ro, never written)
cd backend && python -m app.rights.dry_run \
  --bundled ../exports/private/rights/bundled_lyric_pages.json \
  --db /path/to/copy-of-bhaktidhara.db --out ../exports/private/rights --territory IN

# 2b. Without production access: a saved catalog snapshot, clearly labelled
cd backend && python -m app.rights.dry_run \
  --bundled ../exports/private/rights/bundled_lyric_pages.json \
  --remote-catalog data/live_catalog.json --out ../exports/private/rights \
  --label "SAMPLE (local checkout + saved catalog snapshot) - NOT PRODUCTION"
```

Outputs (mode 600, folder 700, git-ignored): `rights_dry_run_report.json`,
`rights_review_queue.csv` (one row per text version, highest page count first),
`rights_exact_duplicates.csv`, `rights_similar_versions.csv` (manual review only;
similar versions are never merged).

### Sample result — NOT PRODUCTION

Source: this checkout plus `backend/data/live_catalog.json` (23 remote aartis,
provenance and date unknown). Production was not available; the local DB copies
have no remote rows. YouTube embeddability was not checked.

| Measure | Value |
| --- | --- |
| Song pages | 3,236 (566 song, 2,479 video-only, 171 Puja Book, 17 jaap, 3 web) |
| Pages with lyrics | 580 |
| Distinct text versions | 889 (530 original, 293 Roman, 66 translation) |
| Exact duplicates | 33 versions used on 110 pages |
| Similar pairs flagged for manual review | 79 (3 punctuation only, 50 possible added verses, 26 overlapping) |
| Would lose lyrics if review were required today | 580 (all "unreviewed": zero rights records) |
| …of those still with a YouTube embed | 389 |
| Roman texts / translations that would also be withheld | 320 / 66 |

Largest duplicate: the Shiva aarti "ॐ जय शिव ओंकारा" (8 pages across `guj_*`,
`uk_*` and `shiv_aarti`).

## Release check for bundled text

Bundled text ships inside the app and cannot be recalled from builds that never
update, so new or edited bundled lyrics must be decided **before** release:

```bash
dart run tool/export_lyric_pages.dart --out exports/private/rights/bundled_lyric_pages.json
cd backend && python -m app.rights.release_check \
  --bundled ../exports/private/rights/bundled_lyric_pages.json --db /path/to/copy-of-bhaktidhara.db
```

Exit 1 lists every version that is new/edited or awaiting approval with no
active decision. Then upload the export (`POST /api/v1/admin/rights/inventory/bundled`
or `RIGHTS_BUNDLED_EXPORT`) so the server knows the build's text.

## Rollout

1. Configure the items in "Configuration" below. Leave `RIGHTS_ALLOW_ENFORCEMENT` unset.
2. Deploy as usual. On start-up the server runs migration `rights_0001_initial`
   (adds `rights_*` tables only), indexes remote and web text, and records it as
   the existing baseline. Nothing is withheld: there are no pauses and enforcement is off.
   From this point **new or edited remote lyrics wait for a reviewer's decision**
   before they are published; the video stays.
3. Create staff with the admin secret (`POST /api/v1/admin/rights/staff`,
   `{"name","email","role","designatedContact"}`); each token is shown once.
4. Upload the current bundled export so app text is indexed.
5. Release an app build containing this client. Older builds ignore the policy.
6. Review the CSV queue, highest page count first, recording decisions with evidence.
7. Only when the impact is acceptable: set `RIGHTS_ALLOW_ENFORCEMENT=1`, run
   **Enforcement → Impact preview**, then confirm with its token within 30
   minutes and type `ENFORCE APP` (or `ENFORCE WEB`). Turning it off needs no token.

## Rollback

* **Stop withholding unapproved text**: switch enforcement off in the admin
  screen (pauses stay in force; lift each one with a documented review).
* **Remove the feature**: deploy the previous backend; the extra tables are ignored.
* **Remove the tables**: `python -m app.rights.schema down --db <db> --backup-dir <private dir> --confirm-drop-rights-records`.
  A JSON backup of every rights table is written first; only `rights_*` tables
  and triggers are dropped. Content tables are never touched. Without the flag it refuses.
* The app falls back to showing everything when the policy endpoint is gone
  (its last cached policy stays until a successful fetch replaces it).

## What to do when a copyright notice arrives

1. **Log it** in the Complaint inbox (or check the in-app/web report). Channel
   (email, post, app store, platform), notice type, date received. Court orders,
   legal notices and platform notices are flagged urgent automatically.
2. **Record any deadline only from the notice itself**, with its source (e.g.
   "Play Console notice, 7 days"). No deadline is assumed. Reminders follow at 72 h, 24 h and overdue.
3. **Attach the notice** and evidence (stored encrypted). Assign a reviewer.
4. **Identify the material**: search by title, page URL, song ID or YouTube ID;
   open the page and note the exact text version(s) and every page carrying them.
5. **Decide whether to pause now**: lyrics (hides linked Roman text and
   translations, keeps the video), video, or the whole page — or the disputed
   version on every page. Check the affected-pages preview, give the reason, confirm.
   A public report never pauses anything by itself.
6. **Get legal advice** before any reply. The system sends no replies; do not
   send automated or template legal responses.
7. **Investigate**: evidence of ownership, licence terms, publication history.
   Never rely on a devotional title, a "traditional" label, an AI answer or YouTube embeddability.
8. **Record the outcome** as a decision on the version (status, evidence,
   reviewer, permitted uses, territories, expiry) and add a case note.
9. **Restoring**: a reviewer records a restoration review (findings + evidence
   reference); then an admin restores. Closing a case never restores anything.
10. **Check older builds**: if the text is bundled, note which app versions
    still contain it (see below) and record that in the case.

## What cannot be withdrawn

* Text bundled in app builds that predate this client, or that are never
  updated and never go online. A Shorebird patch can remove text from patched
  builds; anything older stays on device.
* Copies users already took (screenshots, copied text from `SelectableText`).
* Search engine and third-party caches of the web lyric pages (request removal separately).
* Text in an app build only until it next fetches the policy (launch, resume,
  15-minute refresh, or reconnect with backoff 30 s → 15 min).

## Configuration needed

* `ADMIN_SECRET` on the server (compose falls back to a weak default) and the first staff tokens.
* `RIGHTS_PII_KEY` (Fernet key) or keep `/app/data/private/rights_pii.key`; back the key up
  separately and keep it out of DB backups. Losing it makes claimant data unreadable.
* Alerts: `RIGHTS_ALERT_WEBHOOK_URL` and/or `RIGHTS_ALERT_EMAIL_TO` + `RIGHTS_SMTP_*`;
  mark a designated contact. Without these, alerts appear only in the admin screen.
* `RIGHTS_BUNDLED_EXPORT` must be a path inside the container (e.g. under `/app/data/private/`),
  or upload the export after each release.
* Nginx: route `/ganesh-aarti`, `/shiv-aarti`, `/hanuman-chalisa` (and `.html`),
  `/copyright-report` and `/admin/rights` to FastAPI. `deploy.sh` copies static
  files to the web root, so Nginx would otherwise serve lyric pages directly and bypass withholding.
* Territory comes from Cloudflare's `CF-IPCountry`; without it territory is `ZZ` (unknown).
* `RIGHTS_ALLOW_ENFORCEMENT=1` only when you decide to enforce.

## Needs human review

* All 889 text versions in the review queue; zero rights records exist.
* The 79 similar pairs (possible added verses or edits of the same text).
* `regional_lyrics_catalog.dart` says text was taken from a lyrics source per video, but no source links are recorded.
* Puja Book: new, unreleased text that was baselined as existing; review before release.
* Granth reader translations (separate API, shares verses and meanings) — not covered by this system.
* Privacy policy (`docs/privacy.html`) should describe complaint data, retention and access.
* Whether each video's embedding is permitted (not verified with YouTube).
* Greeting cards and other generated images were not inventoried as lyric surfaces.
