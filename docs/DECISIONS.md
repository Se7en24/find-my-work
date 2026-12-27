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

## D28: Slice 4 plan approved at the defaults (2026-12-05)
Founder approved all 37 defaults in UX_FLOWS section 2.19.12 (S4-Q1 to S4-Q37). Key points: the employer sees first name and initial only (never full name), two pills only ("New", "Low reliability"), no free-text apply message (three fixed phrases); Apply closes 30 minutes before start (same rule as the feed, G31); a rejection is final for that job; re-applying after a confirmed worker cancel is NOT allowed (the code and tests already say ALREADY_WITHDRAWN and the BACKLOG text was stale); phone numbers are fetched only when Call or WhatsApp is tapped (one audit row per tap) and never appear in lists, caches or screen-reader labels; a booked worker sees the employer number at acceptance and only the worker number waits for "Yes, I am coming" with a new employer; un-accept tiers 0 and 1 are live, tiers 2 and 3 are switched off by config until slice 5a ("Contact support"); My Jobs chips are Confirmed, Pending, Standby, Closed; mock Alerts removed ("No alerts yet"; push is slice 5b); screens refresh on open, pull-down and every 60 s. NEW PACKAGE APPROVED: url_launcher (calls, WhatsApp, maps). Backend: new list_applicants and my_applications, name and band helpers, application-aware get_job and job_visible_to_seeker, touch_activity on S4 actions, tighter applications column grants (employer must not read cancel_kind, seeker_id, apply counts directly), cancel and remove previews, confirmed_coming_at (the real column is confirmed_at) on the employer view, stable errors (JOB_FULL, APPLICATIONS_CLOSED, ALREADY_APPLIED). Migration numbering: 20261127 and pgTAP suite 180. Slice 4 is for founder test devices only. Gap analysis: docs/handoff/slice4_backend_gap.md.

## D29: Slice 5a plan approved at the defaults; built in two rounds (2026-12-09)
Founder approved all 37 defaults in UX_FLOWS section 2.20.15 (S5a-Q1 to S5a-Q37). ROUND 1 (now): employer job cancel with tiers and exact per-worker amounts, remove-worker tiers 2 and 3 going live (config flag cancel_tiers.remove_tiers_2_3_enabled flips only after the screens exist), compensation records with owed lists, "I paid" and "I received it", posting block naming the amount, attendance (Came / No-show per worker with an All came shortcut, one complete_job call, 48 h correction from completion, 72 h auto-complete), Done chip in My Jobs, employer "Cancels late" word, emergency reviews. ROUND 2 (later, separate approval to start): edit_job, respond_job_edit, 12 h re-confirm expiry, edit previews, version conflict; date/time locked in the last 24 h before start once anyone is confirmed (stops dodging the cancel tiers). Rules settled: unpaid compensation auto-settles 7 days after the record is CREATED (BACKLOG wins; the earlier code anchored on "I paid" and must change); backlog text that contradicts tested code is corrected to the code (docs/UX_FLOWS.md 2.20.16 lists 19 items). Privacy fix in round 1: employers must not read worker ids from compensation_records directly. No delight animations on money screens. No push exists until slice 5b: the 12 h and 7 day deadlines depend on the app being opened, acceptable for founder test devices only; slice 5b must ship before real workers. Migration numbering: 20261201 and pgTAP suite 210 (round 1). Gap analysis: docs/handoff/slice5a_backend_gap.md.

## D30: Pilot employer approval gate (approved 2026-12-10)
Employers cannot post until the team approves them (sign up, fill details, waiting screen, team calls and checks). Changing name, employer type or address, or moving the pin more than 100 m, needs a re-check before posting again. Defaults approved:
1. Phone approval replaces the first-job hold; the text check still holds risky jobs.
2. Phone approval is NOT "met in person" (`verification_level` unchanged): new-employer limits, the "Yes, I'm coming" number rule and the approximate pin stay until the first completed job or a visit.
3. Households allowed, same call. 4. During a re-check, live jobs stay up under the old approved name and applicants can be accepted; only new posting stops. 5. A refused change can be undone to the old approved details. 6. A different place for one job needs no approval.
7. Promise: a call within one working day, Monday to Saturday, 9 AM to 6 PM. If nobody answers: three tries over two working days, then a manual WhatsApp or SMS. Never auto-reject.
8. The team may see address and exact pin on the approval page, and reveal an approved employer's number with a reason; both audited. No ID documents or Aadhaar.
9. Suspend pauses new hiring only; confirmed workers keep contact, attendance and payment.
10. "Call us" needs a team number from the founder; hidden until one is set.
Plans: docs/handoff/employer_approval_ux.md and employer_approval_backend_gap.md. Where they differ, this entry wins (pin 100 m; suspend = hiring pause; the post draft is saved on the phone, which the code does not do today).

## D31: Slice 5b notifications approved at the defaults (2026-12-15)
Plans: docs/handoff/slice5b_backend_gap.md and slice5b_ux.md. Split: 5b-1 = backend, in-app Alerts, fake push server tests; 5b-2 = Firebase and real phone (founder creates the free Firebase project; last gate). Defaults approved:
1. Packages approved (versions pinned, listed by the builder before download): firebase_core, firebase_messaging, flutter_local_notifications, a settings-opener, one small Postgres library for the push function. 2. Job-edit notifications wait for round 2.
3. Still coming: prompt 28 h before start, nudge 25 h, "No reply" flag 18 h (all config). A worker who tapped Yes earlier is not asked again (BACKLOG wins); they still get the 3 h reminder. One nudge 3 h before a changed-job answer expires.
4. Pushes take about a minute (schedule ticks each minute). Night 10 PM to 6 AM IST: reminders go at once on a silent channel. First applicant pushes at once; more within 30 min update the same row.
5. Rescue: one merged push for cancel plus rescue; rescued jobs rank first to the end of the cancelled job's IST day; no push and no "we will tell you" promise when none are open (in-app note instead); still sent when an emergency cancel is held for review; backups, pending and swapped workers get none.
6. Push text never has a phone, address, name or reason; job titles and amounts allowed. All pushes private on lock screen; "Show job details in alerts" switch on by default, off shows "You have a new alert". No separate compensation-owed push.
7. Employers get push for approved, refused, re-check results, missed call, hiring paused (never the reason); waiting and re-check started are list rows only. Push for the other space shows a "Switch space?" sheet.
8. Permission asked after a worker's first Apply, after an employer's "Send for checking"; one second chance; generic battery guide once on first confirmed booking (brand steps later). Alerts kept 90 days (existing rule); push delivery details 30 days.
9. Admin site: only a hint line, a read-only "Last alerts" list, a failed-pushes tile.

## D32: Slice 6 approved at the defaults, two rounds (2026-12-20)
Plans: docs/handoff/slice6_backend_gap.md and slice6_ux.md. Round 1 = paid record, ratings, dispute plus admin dispute page and resolve action. Round 2 = reliability screens and apply limits (needs a separate go-ahead). Defaults approved:
1. Paid: workers marked Came on a completed job get "Did {place} pay you?" (Yes / Not yet; we keep a note, we do not check payments). Reminder at +24 h if silent, one repeat 3 days after "Not yet", then stop. Yes cannot be undone; Not yet can become Yes. Employer sees only "Paid confirmed x of y". No paid band shown to workers in the pilot. "I was paid" stays separate from 5a compensation records.
2. Ratings: 5 stars, one optional positive tag at 4 and 5 stars, 7 days from completion with day 7 accepted (fix existing bug), hidden until both rate or day 7, averages/counts change only at reveal, shown from the first rating (C15 leak accepted; individual ratings shown to the rated person only, month only, no name or job). No rating for No-show or auto-completed. One reminder on day 5.
3. Disputes: worker may dispute a No-show once per slot within 7 days (fixed reasons); penalty frozen until admin decides; admin dispute page and resolve action in round 1. The employer is told only while the 48 h correction window is open. Upheld dispute or No-show changed to Came opens a fresh 7-day rating window; Came changed to No-show removes the employer's rating of that worker.
4. Reliability: workers see five named steps (e.g. Good standing, Warning, Limited, Paused until a date), no numbers; employers see only "New" and "Low reliability". "1 active booking" counts Confirmed plus one waiting application, not Standby. "Cancels late" also for unsettled compensation, job detail only, with explanation sheet. Unused backups get the small credit (currently never written). Employer no-show alarm: 10+ marked slots in 90 days and 40%+ no-shows, admin list only.
5. Alerts: push for the paid question, paid reminder and rate prompt (plain text, no names or amounts); rating-visible, paused, dispute-opened are in-app only. Report buttons hidden until slice 7.

## D33: Slice 7 approved at the defaults, two rounds (2026-12-21)
Plans: docs/handoff/slice7_backend_gap.md and slice7_ux.md. Round 1 = report, block, admin reports queue, ban/suspend (must exist before real users, D26). Round 2 = delete account, purge, under-18 flow, demo login, final security pass. Defaults approved:
1. Six report reasons (Scam, Asked for a fee, Inappropriate or unsafe, Under 18, Not paid [worker side only], Other); optional 300-char note, server scrubs phones; 10 reports/day; 200 blocks max. Report and Block in a top-bar overflow menu only (no swipe). Report buttons hidden in slice 6 are switched on.
2. Auto-hold: 3 reporters with accounts at least 7 days old and an accepted application/worker; cap 2 auto-holds per employer per week; established employers (5+ completed jobs) never auto-held (dashboard Founder ping list). Report auto-hold uses a SEPARATE marker (hides from feed and blocks new applications only); confirmed workers keep contact and reminders.
3. Block is silent ("They will not be told"); blocked person sees only not-found / job closed. Blocking someone you are booked with cancels the booking, no reliability penalty, no new compensation; existing compensation stays owed (this overrides the UX plan's D15 charge for employers).
4. Admin round 1: reports queue, ban/restore, suspend 1 to 30 days with reason code and fresh code; banning an employer cancels their jobs with no worker penalty plus rescue push, money by hand; first choice for a suspected scam employer stays D30 pause hiring. Banned phone remembered forever; reliability history 24 months after deletion (privacy notice placeholder).
5. Deletion (round 2): fresh purpose OTP checked in SQL (amr, 5 min), nightly SQL purge, 7-day grace with Keep my account / Log out only; active bookings listed with cancel cost; allowed near a booking (worker = late cancel, employer = normal compensation); refused only while an employer owes compensation; no email/SMS about deletion; purge completeness via registry CI gate, sentinel scan of all schemas, read-path test. export_my_data and 24-month cleaning rules deferred (build before records reach 18 months; calendar reminder).
6. Under 18: reports go top of queue, never automatic; confirmed = ban and hide, photos removed, rest erased after 7 days unless restored; keyed phone fingerprint and audit line kept.
7. Terms/privacy placeholders with "Draft text. Not final." strip on test builds and a CI check failing release builds with draft text. Safety help line (112, 181, 1098, 1930) from config; founder must verify numbers before pilot. Two fixed demo reviewer accounts (worker, approved employer) on the review project only.
8. Security pass twice (after round 1 backend and at the end) by Application Security Engineer agent plus founder spot check of five listed items.
9. Amends item 3 (2026-12-21, after security finding S7-01: a free block is a free cancel). Employer blocks a worker with a confirmed booking: normal D15 tier compensation applies; the block itself stays instant and silent. Worker blocks an employer: no penalty, booking ends for good (no unblock-and-reapply). Money prompts, alerts and contact number stay available until compensation is settled.

## D11: Attendance never marked (decided 2026-11-21)
Remind the employer at job end + 24h and again at +48h. If still unmarked at +72h, the job auto-completes with no reliability effect and no ratings.

## D12: Location privacy (decided 2026-11-21)
Seekers must be able to judge distance, so they see an approximate area, not the exact pin, for private or home-based jobs: a map circle and a distance band ("about 4 to 6 km away"). The exact address unlocks on acceptance. The circle centre is a fixed offset stored per job (not re-randomised per request), so it cannot be triangulated by moving around. Business premises (workshop, restaurant, shop) may show the exact address.

## Still open (defaults apply unless changed)
- Reliability score consequences and un-accepting a confirmed worker: proposal pending founder approval (see conversation 2026-11-21).
See the founder-decision list in BACKLOG.md. Defaults: fixed pay only, no employer invites, Indian DLT-compliant SMS provider, phone-only employer verification, 10 km default radius.

## D34: Fixes from the final security review, approved at the defaults (2026-12-27)
Source: docs/handoff/security_review_slice7_final.md. High and medium findings are fixed before pilot; low ones can wait (except a web account-deletion page before Play launch).
1. A block never changes an application on a job that has started (start_at <= now); the block is still stored.
2. A worker who blocks before the start gets the same early/late reliability event as cancelling. Amends D33 item 9 ("worker blocks: no penalty"). The app must show this before confirming.
3. A job confirmed bad (report "actioned") never returns to the feed; admin can remove the job, pause hiring and open user actions from a job report.
4. An account is not purged while it owes compensation; the worker keeps the phone number while the employer is pending deletion and money is owed.
5. Employer deletion after finished, unmarked work keeps the workers' contact through the normal 48 hour window.
6. Admin restore clears the old deletion request.
7. Accounts with open reports are not purged.
8. Admin site gets "Mark as under 18" and a deletions list.
9. Release checks (legal draft, manifest) run automatically; release signing uses a key kept outside git (founder creates and backs it up).
10. Founder, at hosting time: SMS limits and spend alert, strong admin password, authenticator enrolled at account creation, no fixed test codes on production.

## D35: Slice 8 approved at the defaults (2026-12-27)
Plan: docs/SLICE8_PLAN.md.
1. The founder's lists live on the admin site, not in Supabase Studio views.
2. Number harvest warning: 15 or more different workers' numbers opened in 30 days and fewer than a third attended. Warning only. Numbers opened for jobs that have not ended yet are not judged.
3. M9 stays "no data".
4. No second admin in this slice.

## D36: The remaining low security findings, fixed at the defaults (2026-12-28)
Source: docs/handoff/security_review_slice7_final.md L-2 to L-8. Migration 20261229000100_low_fixes.sql.
1. After a deletion, the kept reliability record holds each event's date and lasts 24 months from the newest event. A returning number gets the events back with their dates, and an employer's late cancels come back too. Deleting again never makes the record longer.
2. A deleted employer's jobs keep only the area centre, never the exact shop point. Kept rows go when the purge registry says: consents 12 months after the erasure; ratings, settled money records and resolved reports 24 months. Money still owed and open reports stay.
3. Photos cannot be uploaded while they are switched off. Removing photos fails loudly. Before photos are switched on, removal must go through the Storage API (it does not yet).
4. A phone-only account cannot add a password. Admin email accounts are not affected.
5. The "job is being checked" notice reaches the employer 10 to 60 minutes after an automatic hold, not at the moment of the third report.
6. Three credible reporters across one employer's different jobs within 7 days put the job on the founder list (no hold).
7. A block moves backups up only after it has handled every application of the pair. Report counts on the admin list can use an index.
8. Accepted as they are: a ban of a very large employer is slow but bounded; a refused block_user call rolls its rate-limit count back (ids cannot be guessed); the login token on the phone is stored without extra encryption (app backup is off; adding encryption needs a new package, founder to approve). If an account is deleted from another phone, the files on this phone go at its next log out.
