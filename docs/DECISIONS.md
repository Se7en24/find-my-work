# Founder Decisions Log

Decisions made by the product owner. These override the defaults in PRODUCT_SPEC.md, BACKLOG.md and UX_FLOWS.md where they conflict.

| # | Date | Decision |
|---|---|---|
| D1 | 2026-11-21 | Launch area: Kottayam, Kerala. |
| D2 | 2026-11-21 | Platforms: Android + iOS from one Flutter codebase. |
| D3 | 2026-11-21 | Stage 1 payments: settled directly between employer and worker. Employer marks job completed; worker confirms "I was paid". The app records this but does not verify it. In-app payments are Stage 2. |
| D4 | 2026-11-21 | Applications need employer approval (apply, then employer accepts or rejects). |
| D5 | 2026-11-21 | **English only for the pilot.** Malayalam is deferred but stays in scope for later. All user-facing text is kept in a strings file so it can be added without rework. No Malayalam design or testing now. |
| D6 | 2026-11-21 | A worker may cancel after being accepted. Their reliability score drops (more for late cancellation, under 24 hours before start). |
| D7 | 2026-11-21 | Mutual rating system: employer rates worker, worker rates employer, after a completed and paid job. Ratings hidden until both submit or 7 days pass. Reliability score is built from attendance, completions and cancellations. |
| D8 | 2026-11-21 | Contact details stay visible for 48 hours after the job; revoked on cancel or block. |
| D9 | 2026-11-21 | **Backup headcount is in Stage 1** (see below). |
| D10 | 2026-11-21 | App name: **Find My Work** (short form FMW). Kept replaceable in code via a single config/theme token. |
| D13 | 2026-11-21 | Reliability ladder approved: normal at 0.60+; warning and "low reliability" tag under 0.60; restricted (1 active booking, no jobs starting within 24h) under 0.45; 7-day application pause under 0.30. Thresholds apply only after at least 3 scored events. Old events count half after 90 days. No permanent ban from score alone. |
| D14 | 2026-11-21 | Current phase: build and test locally only (local database, emulator, fixed test OTP). SMS/DLT registration, legal entity, store accounts and lawyer review are deferred until a real pilot is scheduled. Note: DLT takes weeks, so start it before the pilot, not at it. |

## D9: Backup headcount (approved design)
1. Employer sets Needed = N and optionally Backups = B when posting.
2. Accepted applicants beyond N become Backups (standby), ordered by acceptance time. Backups do not see the employer's contact details.
3. If a confirmed worker cancels, the first backup is promoted automatically: they are notified and contact details open up.
4. The day before the job, confirmed workers get a "Still coming?" prompt. Unconfirmed workers are flagged and the employer may swap in a backup.
5. Unused backups are released with no penalty and receive a small positive reliability credit.
6. Backups are never penalised when the employer cancels.
7. Employer can turn backups off.
8. Promotion and accepting must be race-safe in the database (no overbooking). Built in slice 4.

## D15: Employer late-cancel tiers (approved 2026-11-21)
24h or more before start: nothing. 8 to 24h: logged on the employer record, no compensation. Under 8h: compensation owed to each affected worker, 25% of the day's pay, capped (suggested cap 300 INR). Under 2h: 50%, same cap. Stage 1 has no money in the app, so the amount is recorded, the employer pays the worker directly, the worker taps "received", and the employer cannot post new jobs until settled. Repeat late cancels show on the employer profile. Genuine emergencies (employer picks a reason) are flagged for review instead of auto-counted. Stage 2 takes the compensation from the employer's payment automatically. Also approved: **same-day rescue**, where a late-cancelled worker gets an instant push listing open jobs for the same day, ranked first in the feed.

## D16: Platform order and UI quality (2026-11-21)
Android emulator first; iPhone after the app works. The UI must be distinctly well designed, not generic AI-template output: dedicated visual design pass and a finish-gate review before each slice ships.

## D17: v0.2 defaults accepted (founder said "go with defaults", 2026-11-21)
All defaults proposed in the v0.2 revision reports are approved:
- Un-accept: no penalty to the worker; under 24h before start the D15 compensation tiers apply to the employer (also under 8h per architect default); counts on the employer record.
- Excused cancellation: once per 30 days, applies to early and late cancels. Genuine emergencies are flagged for review.
- Compensation base: job minimum pay (hourly jobs: hourly x up to 8h), 25% / 50% tiers, capped (config).
- Contact for compensation: kept between the pair until settled or 7 days; unanswered "I received it" auto-settles after 7 days.
- New employers: a worker's number is shown only after the worker taps "Yes, I'm coming"; trusted employers get it on acceptance. First job of an unverified employer is always reviewed; founder verifies the first 20-30 employers in person to skip review.
- "Still coming?" prompt about 28h before start; unconfirmed swapped-out worker goes to Standby with no penalty.
- Min posting lead time: 120 min new employers, 60 min trusted.
- Backups default to 1 when needed workers >= 3.
- No seeker or job photos in the pilot. Household jobs allowed with approximate pin only.
- Location circle 750 m radius, 2 km distance bands.
- Ratings open after job completion (paid is a trust signal only): D7 wording is now "after a completed job".
- Reliability labels shown to employers: only "New" and "Low reliability" until thresholds are defined.
- Emergency employer cancel: flagged for review, posting not blocked until reviewed.
- Prepare a static Malayalam privacy notice later, subject to counsel (D5 otherwise unchanged).

## D18: Colour direction D2 "Graphite and Signal, lighter" (decided 2026-11-22)
Chosen after comparing BRAND.md directions A and B and three further options (C laterite/slate, D graphite/signal, E maroon/cream) and a lighter D2. Supersedes the palette recommendation in BRAND.md section 4 (A, Leaf and Turmeric); the rest of BRAND.md (personality, voice, mark concept, Kerala cues, do/don't rules) stands, except where a colour or the tile colour in the mark conflicts, in which case D2 wins.
Core values (contrast checked): ink #1B1F24, paper #F6F7F2, card #FFFFFF, signal lime #C9F23F (seeker accent), lime tint #EAF6BF, deep lime text #3E5400 on lime tint, employer blue #2459D6 (white text 6.0:1), blue tint #E3EBFC, muted text #586069, hairline #DDE1D6, sage chip #ECF0E4. Rules: light paper surfaces, graphite only for text and the main button (graphite button with lime label), lime marks the active/selected state and is never used as text or a border on light surfaces (1.2:1), dark mode deferred.

## D19: One account, two separate spaces, switch lives in Me (decided 2026-11-22)
Considered and rejected: locking the role at sign-up with a second role only by request (people really do move from worker to employer and back, and one phone number cannot hold two accounts because login is by phone OTP and one phone means one identity, which also protects the ban and reliability rules). Decision: one account holds both profiles. At sign-up the user picks a home space with two big cards ("I want work" or "I'm hiring"). The top bar shows only a plain, non-tappable label of the current space (lime "Finding work" or blue "Hiring"). The switch is a deliberate button in the Me tab. First switch to a space the user has not set up yet needs a short one-time setup (business details to hire, skills to work; date of birth and verified phone are already on file). Safety stays as designed: a ban applies to both spaces, reliability/record are kept per space, a user cannot apply to their own jobs, the two spaces never reveal contact details to each other, a new employer gets the normal first-job review. Possible later: a gentle prompt such as "Ready to hire?" for reliable workers. Supersedes feature F2 wording ("can switch") and UX flows that describe a switch pill in the top bar; docs to be updated with slice 1 planning. Implemented in the app on 2026-11-22 (top-bar label; switch stays in Me); sign-up role cards and the setup flow are slice 1.

## D20: Crash reporting = Firebase Crashlytics (decided 2026-11-22)
Chosen over Sentry: free, no extra vendor (a Firebase project is needed anyway for push notifications via FCM), crash-focused which is enough for the pilot. Lock-in is low because the app reports through the CrashReporter interface (mobile/lib/core/crash_reporter.dart); moving to Sentry later is a one-file swap. To do together with push notifications (slice 1 or 2): founder creates the Firebase project, then the packages (firebase_core, firebase_crashlytics) and google-services.json are added after explicit approval. Data is processed outside India: record in the privacy notice. Never attach phone numbers, names, messages or exact locations to reports; analytics stay opt-in and off by default.

## D21: PII and encryption: scoped review now, the rest before a real pilot (2026-11-22)
Do now (doc and design only, slice 1 era, because slice 1 creates the first PII tables and slice 2 adds job addresses): a field-by-field review by the Privacy Engineer and Application Security Engineer (already installed): for each PII field decide minimise / hash / encrypt / keep, retention, and what must never reach logs, crash reports, error messages, API responses, notifications or dumps. Output: docs/PII_ENCRYPTION.md and docs/PII_SECURITY_NOTES.md, then a short change list for the Backend Architect.
Deferred to "Before real pilot" (designed against the real hosted setup, per D14): key management and rotation (vault and peppers), backup encryption (local dumps in backups/ hold test data only and are plain files), breach-response plan, DPDP safeguards confirmation by counsel (rules name encryption, masking and access logging among expected safeguards: counsel to confirm), log retention rules, and the Security Architect and Secrets and Credential Hygiene Engineer agents (install when needed, with founder approval). Layers: in transit (TLS, hosted default), at rest (hosted platform encryption, verify at launch; local Docker data is unencrypted, test data only), field-level (decided per field; not blanket; the phone must stay readable for login/SMS).

## D22: PII change list decisions (2026-11-23, from docs/PII_ENCRYPTION.md section 3)
Approved: C2, C3, C4, C5, C6, C7, C8, C9, C10, C11, C12, C13, C14, C16. NOT approved: **C1 (the stored date of birth is KEPT**; DOB stays immutable with the admin correction path as designed). C15 (ratings: show month only, hide individual ratings until 3) is SKIPPED by the founder (2026-11-23); revisit when slice 6 (ratings) is planned, since a worker with one rating can be identified by exact time. Founder remarks: employer lists are not browsable (C11 confirmed: "browsing employers makes no sense"); household display label (C10) accepted; C16 sealing hooks for address_text/address_hint approved (hooks now, real key management still deferred per D21). Implementation: Backend Architect, as new timestamped migrations applied non-destructively, with all tests re-run. New finding to carry into purge_user: the phone number also lives in auth.identities and in every auth.audit_log_entries row (verified 65 of 65 locally), so account purge must delete those explicitly.

## D23: Slice 2 plan accepted, categories add-anytime, admin website (2026-11-23)
Slice 2 plan (BACKLOG v0.5, UX_FLOWS v0.5) accepted with its defaults: G14 the 11 seeded categories stay (incl. "Other", which already exists); G15 new employers N+B at most 5; G16 pay guard rails (soft warning below Rs 400/day or Rs 60/hr, "check the amount" above Rs 2000/day or Rs 400/hr, hard stop above Rs 50000); G17 "Cancel post" (jobs with no confirmed worker) pulled forward into slice 2; G19 service promise "usually within a day", generic removal message. G18 is SUPERSEDED: instead of calling admin functions from Studio snippets, build an admin WEBSITE (see below); the Studio runbook stays only as a fallback until it exists.
Categories: add-anytime. Categories live in the database table (slug, admin_label, sort_order, is_active); "Other" exists. Add a display name column (label_en) so the app shows names from the table (ARB text only as fallback) and an audited admin_upsert_category, so new categories need no app release.
Admin website (new slice "Admin site"): a small separate web app (TypeScript + Vite + supabase-js, no heavy framework; Flutter app untouched). Sign-in: email + password + TOTP second factor (aal2). The service-role key NEVER goes to the browser; every action goes through audited admin RPCs, so the site adds no new powers. Scope v1: sign-in and TOTP enrolment, dashboard, employer verification queue, held first-job queue (approve / remove with reason code), categories manager, audit log viewer, basic metrics; later: reports, users, bans. Needs: Frontend Developer agent (install with founder approval) and npm packages (founder approval before download). Hosting protection (IP allowlist or access gateway) belongs to the before-pilot list. Sequence: slice 2 backend first (builds the four admin functions), then the site, in parallel with the slice 2 app screens.

## D24: Admin website approvals (2026-11-23)
Founder approved G20 (install the Frontend Developer agent), G21 (npm packages: runtime `@supabase/supabase-js` only; dev-only `typescript`, `vite`, `vitest`, `@playwright/test`; no TOTP or QR package; exact versions pinned with a lockfile and ignore-scripts; downloaded only when the admin site build starts, with Playwright's browser download noted) and G23 (Playwright for browser tests). G22 (hosting protection: access gateway or IP allow-list, no captcha) is before-pilot; G24 (session rules: 15 min idle, 8 h total, fresh TOTP within 5 min for consequential actions) and G25 (who is an admin) accepted at their defaults. The admin website is built after the slice 2 backend lands.

## D25: Slice 2 screens and admin website v1 approved (2026-11-25)
Founder reviewed the screenshots and approved both: the slice 2 app screens (post form, preview, posted, held, limits, My Posts, detail, cancel) and the admin website v1 (sign-in with TOTP, employer queue, held-job queue, categories, audit log). Next: "admin backend 2" (dashboard counts, metrics, category reorder and create-only, server-side fresh-code check REAUTH_REQUIRED, audit filters, keyset paging, area name) so the website's dashboard and metrics become real, and slice 3 (the worker's real job feed, filters and job detail) planning.

## D26: Slice 3 plan accepted with defaults (2026-11-25)
BACKLOG v0.7 Slice 3 (worker's real job feed, filters, detail) approved with its defaults: G26 seeker location = saved area only, no GPS (adding GPS later needs one package, coarse permission, privacy notice and Play data-safety updates, about 1 to 1.5 days); G27 "Next 7 days" replaces "This week"; G28 filters = date, category chips (from the categories table), pay type with optional minimum, distance; G29 thin supply: when fewer than 4 jobs are in range at the default distance, show a "Farther away" section with up to 5 more within 50 km (an explicitly chosen distance is respected; with 0 jobs anywhere show an honest empty state); G30 "Verified" tag OFF in slice 3 (decide at the finish gate or in slice 4); G31 hide jobs starting in under 30 minutes; G32 an exact business point may show for a verified employer but the address text and landmark stay sealed until acceptance (D22 C16); G33 the detail map circle ships with development tiles. Apply is not built in slice 3 (slice 4); the detail screen shows a disabled "Applying opens soon" button. Slice 3 is for founder test devices only: report and block (slice 7) must exist before real users. Step 0 of the slice re-checks every plan claim against the live database, including whether a worker's own job could appear in their own feed. Migration numbering: slice 3 uses 20261126 and pgTAP suite 170 (admin backend 2 uses 20261125 and suite 160).

## D27: Slice 3 UX gaps settled at their defaults (2026-11-25)
UX_FLOWS v0.6 section 2.18 and BACKLOG v0.7 aligned. Defaults accepted: the "Farther away" 50 km call keeps the active filters; "No jobs match" shows whenever filters leave nothing (no extra call); a profile distance of 2 or 15 km shows as an extra selected chip; minimum pay options are Rs 500/700/1000 per day, Rs 60/100/150 per hour, Rs 1000/3000/5000 per whole job, kept as config for founder review; a cached first page older than 10 minutes shows a skeleton and is used only if the call then fails; distance chips are 5, 10, 25 km and Anywhere in Kottayam; approximate job cards also show the area name (e.g. "about 4 to 6 km, Nagampadam"), to be checked at 200 percent text at the finish gate. The "Applying opens soon" disabled Apply button is in slice 3 (BACKLOG S3-30 corrected to match D26).

## D11: Attendance never marked (decided 2026-11-21)
Remind the employer at job end + 24h and again at +48h. If still unmarked at +72h, the job auto-completes with no reliability effect and no ratings.

## D12: Location privacy (decided 2026-11-21)
Seekers must be able to judge distance, so they see an approximate area, not the exact pin, for private or home-based jobs: a map circle and a distance band ("about 4 to 6 km away"). The exact address unlocks on acceptance. The circle centre is a fixed offset stored per job (not re-randomised per request), so it cannot be triangulated by moving around. Business premises (workshop, restaurant, shop) may show the exact address.

## Still open (defaults apply unless changed)
- Reliability score consequences and un-accepting a confirmed worker: proposal pending founder approval (see conversation 2026-11-21).
See the founder-decision list in BACKLOG.md. Defaults: fixed pay only, no employer invites, Indian DLT-compliant SMS provider, phone-only employer verification, 10 km default radius.
