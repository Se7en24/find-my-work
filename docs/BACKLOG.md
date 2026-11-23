# Stage 1 Backlog: Find My Work (FMW), Kottayam Pilot

Version 0.6. Founder gates: see the section "Founder gates" near the end. Source: PRODUCT_SPEC.md v0.5 and DECISIONS.md (D1 to D23, authoritative; D23 is new since v0.5). Numeric values come from the ARCHITECTURE.md "Canonical parameters" table. Phase per D14: build and test locally (local Supabase, Android emulator, fixed test OTP). Android first, iPhone after (D16).

## Changelog

### v0.6 (2026-11-23)
- New slice **SA, Admin site** (after Slice 2), per D23: a small separate web app in `admin-web/` (TypeScript, Vite, `@supabase/supabase-js`, static build; Flutter app untouched). Detail, all acceptance criteria and the ordered steps are in `docs/ADMIN_SITE_PLAN.md`; the slice entry below is the summary. v1: email, password and TOTP sign-in (`aal2`), dashboard, employer verification queue, held first-job queue (approve, remove with a fixed reason code), categories manager (`admin_upsert_category`), audit log viewer, basic metrics M1 to M12 as aggregates. Later: reports, users and bans, bulk actions. Estimate 9 to 13 working days, confidence medium.
- Security stated as acceptance criteria (SA-01 to SA-44), each with a proof layer: `aal2` for every admin call, no service role key in the browser or repo, only audited admin RPCs, phone masked by the server with an audited reveal, 15-minute idle and 8-hour session limits, fresh TOTP (5 minutes, also enforced by the server) for consequential actions, strict CSP, no third-party scripts, exact dependency pins and lockfile, rate limits, local test admin creation with TOTP.
- G18 (Studio snippet) is SUPERSEDED by D23: the Studio runbook stays only as a fallback until the site passes its finish gate. S2 still builds the four admin functions and `admin_list_*`; this slice adds `admin_dashboard_counts`, `admin_metrics`, `admin_reveal_phone`, `admin_reorder_categories` and a fresh-`aal2` check.
- Founder gates: new G20 (install the Frontend Developer agent), G21 (npm packages, exact list), G22 (hosting protection), G23 (Playwright for browser tests), G24 (session rules), G25 (who is an admin), F8 (finish gate). "Before real pilot" gains six admin-site rows (access gateway or IP allow-list, hosted Auth settings, production admin accounts, security pass, log access, captcha decision).
- S8 reduced: the admin web app is no longer deferred (it is SA); S8 keeps the SQL views, ban and restore functions, minor quarantine and the metric definitions, and the site gains screens for them later.
- Correction (stale text): S1 step 6 (pin picker) is DONE (landed and G12 approved on 2026-11-23); the lines saying S2 cannot start until the pin picker is done were removed.
- Heads-up for the Backend Architect: ARCHITECTURE 3.11 says admin login has captcha on the password path; a captcha needs a third-party script, which this plan forbids on the admin site. Proposed replacement: access gateway or IP allow-list plus Auth rate limits (gate G22). Not decided until the founder answers.

### v0.5 (2026-11-23)
- Slice 2 rewritten to be buildable now (S0 and S1 are done; PII changes C2 to C14 and C16 of D22 are applied). Stories, every AC tagged [P] pgTAP, [A] API contract, [W] widget or [M] emulator, an ordered step list (verify, backend first, then app), a "what already exists" list so nothing is rebuilt, an explicit NOT-in-slice list and a founder decision table.
- D22 applied to S2: household employers appear only as "Home in <area>" (C10); the job address note is stored sealed and never returned (C16); exact job point and address are deleted 7 days after the job (C4); an exact business pin is published only for a verified employer or after the first job is released (C10); a job category is the same slug list as seeker skills (C5); no screen or call lists employers (C11).
- Backend work named exactly (ARCHITECTURE Appendix B, S2 rows): `get_my_admin_role`, `admin_verify_employer`, `admin_approve_job`, `admin_remove_job` get bodies. `post_job` already has a body and 100+ pgTAP tests (suite 080); S2 hardens it (no raw database errors for bad input, single fixed pay amount, pay-floor flag, `use_profile_place`, address note required for private places, `activity_days`, photo key removed).
- Founder procedure stated exactly (no admin app): Supabase Studio saved queries to read the queue, then the audited admin function called from the Studio SQL editor by a documented snippet (runbook `docs/ADMIN_RUNBOOK.md`, written in S2). The snippet simulates the admin sign-in claims; real `aal2` sign-in is a "Before real pilot" item.
- What the employer sees while a job is held, and how each state is tested, is now an AC group (S2-70 to S2-76).
- Pulled forward (recommendation, founder gate G17): "Cancel post" for a post with no confirmed worker, using the existing and already tested `cancel_job`. Without it a typo in a held post can only be fixed by the founder.
- Estimate republished: S2 3 to 5 working days (was 4 to 7). Calibration: S1 was estimated at 7 to 11 working days and took about 2 calendar days with agents; the overall 90 to 140 range is NOT changed here, it is reviewed at the S1/S2 velocity checkpoint after S2 closes.
- Founder gates: new G14 to G19 (S2 decisions with defaults); G7 reworded; O1 now points at the runbook; D21 and D22 noted.
- Not touched, flagged for their owners: S3 AC "employer name" must show the display label for household employers (D22 C10); S3 "no phone number in any response" test should also scan for the household real name.

### v0.4 (2026-11-22)
- Slice 1 rewritten for D19 (one account, two spaces): sign-up path with role cards, logout/login straight to the last space, Me-tab switch with one-time setup on first switch, plain non-tappable top-bar label. Every AC now carries its proof layer ([P] pgTAP, [A] API contract, [W] widget, [M] emulator). Existing security ACs kept.
- Explicit "NOT in slice 1" list (photos, deletion UI, ratings, real SMS, captcha, Malayalam, push, Crashlytics).
- Employer pin picker made a separable last step of S1 (step 6): OpenStreetMap via `flutter_map` and `latlong2` (founder approval needed), OSM public tiles for development only. S1 core no longer waits for the map; S2 does.
- S1 estimate republished with S0 done: 7 to 11 working days (core 5 to 8, pin picker 2 to 3), was 4 to 7. Overall 90 to 140 range unchanged until the S1/S2 velocity checkpoint.
- Founder gates: G2 reworded (dev tiles now, production tile source later); new S1 gates G12 (packages), G13 (D19 setup fields). D20 noted (Crashlytics with push, not in S1).
- Fixed note: local phone login with test OTP is built (S0 follow-up); S1 does not need to wait for it.

### v0.3 (2026-11-22)
- D17 reconciliation. S2: lead time 120/60 min, backups default (N >= 3, N + B within cap), no skip_first_review flag (verified employer instead), photos none. S6: rating gate rewritten (ratings open at completion, paid is only a trust signal). S5a: compensation base (job minimum pay, hourly x up to 8 h) and 7-day auto-settle replace the 14-day founder resolve. S5b: "Still coming?" about 28 h before start; swapped-out worker goes to Standby, no penalty. Employer labels "New" and "Low reliability" only.
- S4: new "Yes, I'm coming" ACs (new and trusted employers); un-accept allowed at any time with D17 consequences (replaces "blocked under 24 h, use Cancel job"); compensation-contact exception AC; 30-day excused cancel AC.
- S4 forward references removed: employer-cancel/backup AC moved to S5a; block/deletion contact ACs moved to S7 (S4 tests the same revoke conditions with fixture rows).
- Founder creates verified employers and approves held posts via audited admin functions (`admin_verify_employer`, `admin_approve_job`, `admin_remove_job`) built in S2, not S8. Map provider and employer pin picker decision moved to before S1.
- M10/M11 data capture added (`activity_days` in S2/S3/S4; `assisted_onboarding` in S2). M11 informational.
- Estimate republished: 90 to 140 working days overall with reasons; S0, S4, S5b, S6 marked under-sized; per-slice numbers unchanged.
- Added "Founder gates" (one page).
- S0 checklist: the three definite SQL defects and environment fixes from REALITY_CHECK_v0.2 section 6 are listed verbatim as the exit test.

### v0.2 (2026-11-21)
- Added S0 (bootstrap). S1 is identity only. Exit test for S0: migrations apply in CI and concurrency tests T1 to T6 run for real and pass.
- Split old S5 into S5a (employer lifecycle, cancel tiers, time-based lifecycle) and S5b (notifications, reminders, still-coming, same-day rescue push).
- Removed forward references. Each slice depends only on earlier slices. Cross-slice behaviour is named in the slice that builds it.
- Added time estimates (working days, solo founder plus AI agents, honest ranges) and slice-sized Definition of Done with milestone gates.
- New acceptance criteria: D3 I was paid (S6), D6 worker cancel (S4), D9 backups (S4, S5b, S6), D13 ladder (S6), D15 cancel tiers (S5a) and same-day rescue (S5b), un-accept (S4 and S5a), auto-complete (S5a, D11), approximate location (S2, S3, S4), contact window (S4), backups of data (S0, S8).
- Slice-level security acceptance criteria added from SECURITY_REVIEW.md.
- Applied cut/defer list: admin SPA replaced by SQL views (S8), seeker map tab, saved searches, repost, dark theme, T7 to T13/T15, captcha, seeker and job photos deferred.
- D5 applied: English only, ARB files, no language switcher, no Malayalam work.
- Non-code launch items moved to "Before real pilot (deferred per D14)" with lead times.
- Pilot success metrics moved to PRODUCT_SPEC section 10 with formulas; this file points at them.
- Rule added: no real outside user touches the app before S7 and S8 are done.

### v0.1 (2026-11-21)
Initial 9-slice backlog.

---

## Rules
1. **No real outside user uses FMW before S7 (report, block, account deletion) and S8 (minimal admin) are done and the "Before real pilot" section is complete.** Exceptions: the founder, internal testers, and hand-onboarded employers with the founder present, and only on a build with test data.
2. Every slice depends only on earlier slices and is demoable on its own on the emulator.
3. Nothing is added to a slice silently. Changes go in the changelog as accept, defer or reject.
4. All user-facing strings go in ARB files from S0. English only (D5).
5. Writes go through database functions only (RPC-only). No direct table writes from the app.
6. Time estimates are ranges for one founder plus AI agents, working days, including founder review and bug fixing. Total build ranges below do not include the non-code track.

## Estimates and order

| Slice | Content | Estimate (working days) |
|---|---|---|
| S0 | Bootstrap, CI, concurrency harness, design foundation | 6 to 10 (UNDER-SIZED: realistic 10 to 15) |
| S1 | Identity, onboarding, two spaces (D19), profiles; pin picker is a separable last step | was 4 to 7; **v0.4: 7 to 11** (core 5 to 8 plus pin picker 2 to 3) |
| S2 | Employer posts a job (incl. four founder admin functions, D22 location and address rules) | was 4 to 7; **v0.5: 3 to 5** |
| SA | Admin site (separate web app, `admin-web/`; v1 queues, categories, audit, metrics; D23) | **v0.6: 9 to 13** (see `docs/ADMIN_SITE_PLAN.md`) |
| S3 | Seeker feed, filters, detail (list only) | 4 to 6 |
| S4 | Apply, accept, backups, worker cancel, un-accept, contact, "Yes, I'm coming" | 9 to 15 (UNDER-SIZED: realistic 13 to 22) |
| S5a | Employer lifecycle, cancel tiers, auto-complete | 5 to 8 |
| S5b | Notifications, reminders, still-coming, same-day rescue | 7 to 11 (UNDER-SIZED: realistic 10 to 16) |
| S6 | Payment record, ratings, reliability ladder | 7 to 11 (UNDER-SIZED: realistic 10 to 16) |
| S7 | Safety, deletion, store-ready compliance (Android) | 6 to 9 |
| S8 | Minimal admin (SQL views and remaining functions) and metrics | 3 to 5 |
| Milestone gates (after S4, after S7) | Real-user walkthrough, independent security pass | 4 to 6 |
| Sum of the per-slice numbers above (as originally sized) | | 59 to 95 working days |
| **Published overall estimate (REALITY_CHECK_v0.2 section 5)** | | **90 to 140 working days, roughly 5 to 7 calendar months, to the end of S7/S8** |

The per-slice numbers are the original sizing and are kept so they can be compared with actuals. Do not add them up for planning; use the overall range. Track velocity after S1 and S2 and re-publish the range then.

Why 90 to 140 and not 59 to 95:
1. Nothing has run. About 160 KB of SQL has never executed and reading found three definite bugs; the real S0 includes Docker/WSL2 setup, the design foundation, the concurrency harness, the conventions file and SQL fixes (10 to 15 days, not 6 to 10).
2. About 38 in-scope RPC bodies are still signatures only (for example `edit_job`, `purge_user`, `list_applicants`, `get_public_profile`, `report_content`, `block_user`).
3. About 49 screens with all states, custom components and a design review at two font scales per slice (D16): 25 to 45 days of work overlapping the slices.
4. The founder is the only reviewer (UI sign-off, non-author review, two milestone gates) and also answers every founder gate; context switching is not in the per-slice numbers.
5. S0, S4, S5b and S6 look 30 to 50 percent short (S4 alone carries apply, accept, backups, cancel, un-accept, contact, the Yes surface and the concurrency suite).
6. The non-code "Before real pilot" track (6 to 8 weeks of lead time) is excluded by design (D14) and should start early.

Confidence: S1, S3 medium; S2, S8 medium-high; S0 medium; S4, S5a, S5b, S6, S7 low. Expect one extra revision cycle on S4, S5a and S7.

Coverage map: F1-F6 and F33(data model) S0/S1 | F16, F30, F31, F32 and approximate location S2 | F7, F9, F10 S3 | F11-F14, F18, F19, F22, F39, F41(part), F45(placement and promotion) S4 | F20, F21, F42, F46 S5a | F26, F27, F44, F45(still-coming) S5b | F23, F24, F40, F45(credit), reliability ladder S6 | F28, F29, F33(deletion) S7 | admin views S8. Deferred: F8, F15, F17, F34-F38 (as SPA), photos.

---

## Slice 0: Project bootstrap (new)
**Estimate:** 6 to 10 days as originally sized; **under-sized, realistic 10 to 15 days** (Docker/WSL2, SQL never executed, design foundation, harness, conventions file). **Goal:** An agent can build, test and run everything from a clean checkout; the unexecuted backend design is proven to run.
**Includes**
- Repo layout, a conventions file for agents (state management, routing, package choices, ARB setup, environment config, test commands). One page.
- Flutter app skeleton (Android first) with theme tokens, app name as a single config token, ARB strings setup (English), error and loading components, routing shell.
- Design foundation (D16): colour, type scale, spacing, button, card, form field, empty/loading/error states; reviewed against a short "not generic" checklist.
- Supabase local stack (Docker on Windows verified), migrations folder, seed scripts for areas (Kottayam centroids), categories, rating tags, screening rules (English, Manglish, Malayalam script), test OTP numbers with fixed codes.
- CI pipeline: apply all migrations to a fresh database, run pgTAP, run Flutter analyze and tests.
- Crash reporting (one tool) wired. Product analytics opt-in, off by default.
- Documented database dump and restore script, restore tested once (D9 data backups, local phase).
**Acceptance**
- Given a fresh clone, when I run the documented setup, then the local stack starts, migrations apply with no error, and the app launches on the emulator showing the themed shell with the name from config.
- Given CI runs on a clean database, then all migrations apply and the run is green. The CI log is kept as evidence.
- Given the concurrency tests T1 to T6 from ARCH, then they run for real against the migrated database (not mocks) and pass. T1 to T6 includes: parallel accept at capacity, double apply, promotion order, withdraw/accept race, exclusion double-booking, lock order. T14 also runs. T7 to T13 and T15 are not required.
- Given the migration includes an accepted-then-no_show application, then the golden test that completes a job with one no-show passes (ARCH defect E-02 fixed first).
- Given a standing CI query set, then CI fails on: any public table without RLS, any function in `public` executable by anon or PUBLIC, any direct INSERT/UPDATE/DELETE grant to `authenticated` on application tables, the function owner not having BYPASSRLS.
- Given I add a string in code without an ARB key, then the lint or test fails.
- Given the dump script, when I restore into an empty database, then row counts match.
- Given the known unexecuted-SQL defects (REALITY_CHECK_v0.2 section 6), then each is found, fixed and covered by a test: (1) `handle_phone_confirmed` inserts a CASE of text literals into the `account_status` enum (cast needed); (2) `cancel_job` inserts a CASE into the `compensation_records.status` enum (cast needed); (3) re-apply after a confirmed cancel fails the `applications_cancel_kind_only_withdrawn` CHECK, and a second cancel of the same application records no penalty; plus the missing vault secret `phone_pepper`, the seed's `uuid_generate_v5`/`uuid_ns_url` schema qualification, the non-existent nightly functions (`reconcile_counters`, `apply_retention`, `kick_account_purge`: stub or write), the baseline privilege statements on the real local role, and a seed that is real (consents, profiles, 3 jobs, applications, one no-show job, one owed compensation).
- Given the map decision (founder gate G2, v0.4), then the chosen map package and tile source are recorded in the conventions file before S1 step 6 starts (not before S1).
**NOT in slice:** any product feature, iOS, SMS provider, store accounts.
**Exit test:** the CI log shows migrations applied plus T1 to T6 green and the defects above recorded as found and fixed. S1 does not start until this passes. (S0 is done as of 2026-11-22; see SLICE0_LOG.md. The only S0 acceptance still open is the first CI run on GitHub.)

## Slice 1: Identity (phone OTP, age gate, consent, one account with two spaces, profiles)
**Estimate (v0.4, S0 done):** 7 to 11 working days in total = core 5 to 8 days (steps 1 to 5) plus the separable pin picker 2 to 3 days (step 6). Honest basis: S0 already delivered the stack, shell, theme, ARB setup, crash hook, CI, local phone login with test OTP, and 1018 passing pgTAP tests that already cover onboarding, the age gate, consent, screening and the ONBOARDING_REQUIRED gate. What remains is mostly Flutter screens with all states (about 9 screens), the D19 space model (role cards, Me switch, first-switch setup, last-space routing), and the few database items marked "verify" below. The original 4 to 7 days did not include D19 or the pin picker. Confidence: medium (the screens and the setup resume rules are where it grows). Re-publish the overall range after S1 and S2 as already planned.
**Covers:** F1 to F6 (F2 rewritten by D19), F33 (consents; deletion data model already exists, UI is S7). **Depends on:** S0 only. Steps 1 to 5 do not depend on the map decision; only step 6 does (gate G2).
**Terms used.** A "space" is Finding work (seeker profile) or Hiring (employer profile). A space is "set up" when its profile exists. "Home space" is the one chosen at sign-up. "Last space" is the one the user was in when they last left the app; it is stored on the account (server side) so it survives logout and a new phone.
**Proof layers (every AC carries one tag).** [P] pgTAP database test (`scripts\local\run_pgtap.ps1`). [A] API contract test: a script that calls the real local PostgREST/auth endpoints as a signed-in user and asserts status codes and response bodies (extends `tests/`). [W] Flutter widget test (`flutter test`) with a fake repository. [M] manual on the Android emulator with a short recording, only where no automated layer can prove it; each [M] says why. Anything not tagged is not accepted.
**Stories**
1. As a new user I sign up with my phone and OTP, confirm my age, accept the terms, choose "I want work" or "I'm hiring", fill the short profile for that space and land on Home.
2. As a returning user I log out and log in again and go straight to the space I was last in.
3. As a user I can deliberately switch space from the Me tab; the first time needs a short one-time setup, later switches are instant.
4. As a user I always see which space I am in, as a plain label that cannot be tapped by mistake.
5. As an employer I place a pin for my business on a map (last step, separable).

### Steps (build and demo in this order; 1 to 5 are the slice's core; step 6 is separable. All six steps are DONE as of 2026-11-23, so S2 is not blocked by S1)
1. Welcome, phone, OTP (screens, resend timer, errors).
2. Age and DOB, terms and privacy consent.
3. Role cards and the profile for the chosen space; Home with the plain label.
4. Logout and login for an existing user; last-space routing; resume of unfinished setup.
5. Me tab switch and first-switch setup.
6. **Employer pin picker (separable, needs gate G2 package approval).** Until it lands, the employer profile in step 3 and 5 saves business name, type and address text, and the pin is shown as "Pin not set". Step 6 is finished (2026-11-23); S2 posting still refuses an employer with no pin (tested in S2).

### Acceptance: sign-up path (new user)
- S1-01 Given the app is opened signed out, then the welcome screen shows the app name from the config token and one primary "Get started" button. [W]
- S1-02 Given a phone field, when I enter fewer than 10 digits, a number not starting with 6 to 9, or letters, then Continue stays disabled with an inline message; only Indian mobile numbers (+91) are accepted. [W]
- S1-03 Given a test number with a fixed OTP (local phase, D14), when I request an OTP and enter the fixed code, then I am signed in and the next screen is age and DOB. [A] (auth endpoints); screen transition [W].
- S1-04 Given I am on the OTP screen, then "Resend" is disabled with a visible countdown from 60 seconds and becomes enabled at 0; tapping it requests a new code and restarts the countdown. [W] (fake clock). Given the server, a second OTP request for the same phone inside 60 seconds is refused. [A]
- S1-05 Given a wrong code, then I see "That code is not right" and stay signed out; a code older than 300 seconds is rejected with "That code has expired, request a new one". [A] for the wrong code and for the configured expiry value (`otp_expiry = 300` read from the auth config the local stack is running with); the real 300-second expiry of a delivered SMS code is only provable on the hosted/real-SMS phase, so locally [M] with a short note and carried to "Before real pilot". Messages [W].
- S1-06 Given I am signed in but not onboarded, when I close and reopen the app, then I resume at the first unfinished onboarding step (no data loss for fields already saved). [W] for routing; [A] for the onboarding state returned by the server.
- S1-07 Given the age screen, when I enter a DOB that makes me under 18, or I leave the "I am 18 or older" box unticked, then onboarding stops with a plain message, no profile is created, and the cooldown rules of the existing age gate apply (re-entry blocked for the cooldown; permanent after 3 failures). [P] (suite 080, already green: keep as regression) and [W] for the screen.
- S1-08 Given DOB is accepted, then it is stored once through the onboarding RPC and cannot be edited afterwards by the user or by a direct write; only an audited admin correction can change it. DOB is collected once, here, for everyone. [P] (suite 080) and [A] (an update attempt through the API fails).
- S1-09 Given I have not ticked the terms and privacy boxes, then Continue is disabled and the onboarding RPC refuses; given I accept, then a `consents` row with the version and a timestamp is stored. [P] and [W].
- S1-10 Given the terms or privacy text links on the consent screen, then they open in-app placeholder text (lawyer text is "Before real pilot"). [W]
- S1-11 Given onboarding (DOB and consent) is complete, then the role screen shows two big cards, "I want work" and "I'm hiring", each with one line of explanation and nothing else tappable except Back; I cannot continue without choosing. The choice sets my home space and my last space. [W] for the screen and the disabled state; [A] for the stored home and last space.
- S1-12 Given I chose "I want work", then the seeker profile screen asks for name (shown to employers as first name plus initial, F18), skills or interests (from the seeded category list), preferred radius (default 10 km), and a coarse area picked from the seeded Kottayam area list (no map, no GPS in S1). On save I land on Home in the Finding work space. [W] and [A] (the saved row via the profile RPC).
- S1-13 Given I chose "I'm hiring", then the employer profile screen asks for business or person name, business type (including private or home-based) and address text; the pin is added in step 6. On save I land on Home in the Hiring space. [W] and [A].
- S1-14 Given a name or any free-text profile field that contains a phone number (including spaced digits, Malayalam or full-width digits, +91), a link, or a reserved brand name, then the profile is rejected with a field message that does not reveal the rule list. [P] (suite 090, already green: regression) and [A] for the message on the API; [W] shows the message.
- S1-15 Given I save a profile, then the write goes only through the profile RPC; a seeker or employer cannot set `verification_level` or any server-owned field, and unknown fields are rejected. [P] and [A].
- S1-16 Given I am quitting midway through the profile step, then nothing half-written exists, and on next login I return to that profile step (not to the role cards) with the space I chose. [W] and [A].
- S1-17 Given Home after sign-up, then it shows the correct empty state for the space (feed and posts arrive in S2 and S3) and the plain label (see "Top bar label"). [W]

### Acceptance: logout and login for an existing user
- S1-20 Given I am on the Me tab, when I tap Log out and confirm, then my session ends, local cached user data is cleared, and I see the welcome screen. [W] and [A] (the old token no longer works).
- S1-21 Given an existing, onboarded user with at least one profile, when they sign in with phone and OTP, then they go straight to Home in their last space, with no role cards, no age screen and no consent screen. [W] (routing with fake onboarded state) and [A] (state returned after sign-in) and [M] once end to end on the emulator (log out, log in with the test number) because the route depends on real session restore.
- S1-22 Given a user whose accepted terms version is older than the current one, then after sign-in they see only the consent screen and then Home; every other RPC fails with ONBOARDING_REQUIRED until they accept. [P] (CONSENT_OUTDATED already covered, suite 060) and [W] for the screen.
- S1-23 Given a banned, suspended or deleted-pending account, then sign-in does not reach Home; the user sees a neutral "This account cannot be used" message, in both spaces alike. [P] (ACCOUNT_INACTIVE, suite 060/080) and [W].
- S1-24 Given I sign in on a second phone or after a reinstall, then I still land in my last space (it is held on the account, not on the device). [A]

### Acceptance: the Me tab switch and the one-time setup (D19)
- S1-30 Given the Me tab, then it shows a "Switch to Hiring" (or "Switch to Finding work") button for the space I am not in, with the plain label of the space I am in. There is no other switch control anywhere in the app. [W]
- S1-31 Given I have set up both spaces, when I tap the switch button, then the space changes instantly with no extra screen and no network wait on the UI path beyond the single last-space write; the label and the tabs update; my last space is stored. [W] (state change) and [A] (last space stored); second tap back works the same.
- S1-32 Given I have not set up the other space, when I tap the switch button, then a short one-time setup opens: business details to hire (name, business type, address text, pin in step 6), or skills and area to work. It does not ask for DOB, phone, consent or OTP again. [W]
- S1-33 Given the one-time setup is saved, then I land in the new space (last space updated) and my other space remains unchanged; given I back out or the app is killed before saving, then I stay in the space I was in, no profile for the new space exists, and the switch button still triggers the setup next time. [W] and [A].
- S1-34 Given I switch spaces, then no contact detail, application, post or private field of the other space is visible; each space only shows its own data. The spaces never reveal contact details to each other. [P] (RLS: seeker and employer rows read as a third user and as the same user across spaces return only what the active role's functions allow; no phone in any profile response) and [A].
- S1-35 Given I hold both spaces, then the reliability record and ratings are kept per space (keyed by user and role); a seeker no-show does not touch my employer record and the reverse. [P] (schema and one fixture: write an event in one role, assert the other role's score and record are unchanged).
- S1-36 Given a ban or suspension on the account, then it applies to both spaces at once (one account status; one phone hash). [P] (suite 080 auth triggers already cover the ban; add one assertion that a user with two profiles is blocked in both).
- S1-37 Given a user with both spaces, then they cannot apply to their own jobs (OWN_JOB) from the seeker space. [P] (suite 120 already covers OWN_JOB; add the two-profile fixture as a regression; the application screen is S4).
- S1-38 Given a user who sets up Hiring through the switch, then they are a new employer with the normal first-job review in S2 (no inherited trust from their worker record). [P] (verification level defaults to unverified on profile creation).
- S1-39 Given I am a seeker only and never tap the switch, then the Hiring space does not exist for me and nothing about it appears except the switch button. [W]

### Acceptance: top bar label (D19)
- S1-40 Given any signed-in screen, then the top bar shows a plain label of the current space: lime "Finding work" or blue "Hiring" (D18 colours); it has no tap action, no ripple, no chevron, no semantics button role; a screen reader reads it as text (for example "Current space: Hiring"). [W] (tap does nothing, no button semantics, colour tokens, text from ARB) and [M] only for the visual colour check at the finish gate (F1).
- S1-41 Given a font scale of 1.3 and 2.0, then the label does not truncate or overlap the top bar. [W] (golden or layout test at both scales).

### Acceptance: security and data rules carried from the earlier slice 1
- S1-50 Given user A, when A queries user B's seeker or employer profile row via the API, then RLS denies it (positive: A reads own; negative: A reads B, anon reads nothing). [P] (suite 070) and [A].
- S1-51 Given any app function other than onboarding, when an un-onboarded user calls it (no DOB, no consent, or old terms version), then it fails with ONBOARDING_REQUIRED (PT412) (security C-01, H-04). [P] (suite 060, 21 RPCs) and [A] for one call through HTTP.
- S1-52 Given a client attempts a direct INSERT, UPDATE or DELETE on `seeker_profiles` or `employer_profiles`, then it fails; profile writes only via RPC. [P] and [A]. Rate limit on profile updates stays as built. [P]
- S1-53 Given a seeker profile, then only a coarse area (about 1 km grid) is stored; the stored value is snapped, and precise coordinates are never stored. [P] (assert on the stored value for a fixture input that is off-grid).
- S1-54 Given a signed-in user tries to change phone or email via the auth API, or to set `user_metadata.role = admin`, then it has no effect (security M-18). [P] (suite 080 auth triggers, JWT user_metadata admin ignored) and [A] for the auth endpoint.
- S1-55 Given there is no language screen and no language setting, then every string comes from the ARB files and the lint or test fails on a string added in code (D5). [W] (existing ARB lint test; also a test that no language picker widget exists).
- S1-56 Given the app name appears on a screen, then it comes from the single config token (D10). [W]
- S1-57 Given the crash reporter, then no phone number, name, DOB or location is attached to any report (D20 rule), and the call site in S1 screens goes through the CrashReporter interface. [W] (fake reporter records payloads; assert none contain test phone or name).
- S1-58 Given every S1 screen, then it has empty, loading, error and offline states, works at 200% font scale, has 48dp targets and screen-reader labels, and passes the founder finish gate (F1) at 1.0x and 1.3x. [W] for states, scale and semantics; [M] for the founder sign-off (a human judgement by design).

### Acceptance: step 6, employer pin picker (separable)
- S1-60 Given the employer profile or first-switch hiring setup, when I open "Set business location", then a map (OpenStreetMap data through `flutter_map`) opens centred on Kottayam; I drag or tap to place one pin, the address text field stays required, and there is no address search and no geocoding service. [W] (with a fake tile provider; the pin position is returned) and [M] once on the emulator to see real tiles.
- S1-61 Given I confirm the pin, then latitude and longitude go through the profile RPC and are stored; a pin outside the pilot bounding box (Kerala) is refused with a clear message. [P] and [A].
- S1-62 Given the map tiles fail to load or there is no network, then the picker shows a clear error with Retry, and I can save the profile without the pin only as "Pin not set"; S2 posting refuses an employer with no pin (tested in S2). [W]
- S1-63 Given the tile layer, then the OSM attribution is visible and the request carries an identifying user agent; the tile URL comes from one config value so the production provider can replace it without code changes. [W] (attribution widget present, URL read from config).
- S1-64 Given the pin is stored, then it is not readable by other users through the API (the employer's own pin, and the public location policy for jobs is S2). [P] and [A].
- **Package and tile conditions.** `flutter_map` and `latlong2` must be approved by the founder before they are added (gate G2). OpenStreetMap public tile servers (tile.openstreetmap.org) are for development only: low volume, attribution, identifying user agent, no bulk or production use. A production tile source and key are a "Before real pilot" item.

### NOT in slice 1
Photos (seeker, employer, job; none in the pilot, D17); account deletion UI (S7; the data model exists); ratings and reliability effects (S6; the per-space structure is only proven by fixtures); real SMS, DLT and the real 300-second code behaviour from a provider (D14; hosted phase); captcha on OTP (deferred, accepted risk); Malayalam and any language setting (D5); push notifications and the Firebase project and Crashlytics (D20, decided for later, slice 1b or 2 together with FCM); social login and email login; address search or geocoding; seeker map tab; a "Ready to hire?" prompt for reliable workers (D19 possible later); posting jobs (S2), the feed (S3), applications (S4); a drawer, pill or any second switch control; admin screens. Nothing here is added silently; record any change in the changelog.

### Tests required for the slice
Extend suites 060, 070, 080, 090, 120 with the two-profile fixtures named above (new assertions, not new suites, unless an RPC for first-switch setup or last-space needs a suite). Add `tests/api/` contract script for S1-03, 05, 15, 24, 31, 33, 50, 51, 52, 54, 61. Widget tests per screen and one routing test table (new user, unfinished onboarding, onboarded, outdated terms, inactive). CI stays green; the dump and restore script is run once on the S1 schema (SPEC 5.12).
### Database items to verify at the start of S1 (may add a small migration; not assumed to exist)
1. Where the last space is stored and the RPC that sets it (account-level column), and that it is returned by the post-sign-in state call.
2. That the profile RPC can create the second space's profile for an already-onboarded user without asking for DOB or consent again (S1-32, S1-33), and creates the employer profile as unverified (S1-38).
3. Whether the employer pin is nullable at profile creation (step 6 separation, S1-62); if not, a migration relaxes it for the profile and S2 enforces it at post time.
4. That reliability and record tables are keyed by user and role (S1-35); if not, record it as a defect and fix before S6.
Any of these found missing is estimated in the first day of S1 and reported, not absorbed silently.
**Exit test:** all tagged tests green in CI, the emulator walk-through (new user to Home in both spaces, logout and login, switch with first-time setup) recorded, founder finish gate F1 signed off, pin picker either done (step 6) or explicitly moved with S2 start blocked.

## Slice 2: Employer posts a job
**Estimate (v0.5, S0 and S1 done):** **3 to 5 working days** (was 4 to 7). Step table below: verify 0.5, backend 1 to 1.5 (pgTAP first), API contract tests and runbook 0.5, app screens 1 to 1.5, emulator pass, review and finish gate 0.5 to 1. Honest basis: S0 and S1 left the stack, shell, theme, ARB lint, `post_job` (with 100+ pgTAP tests in suite 080), `cancel_job`, `set_employer_verified`, `release_held_job`, `place_centre`, `seal`/`unseal`, screening rules, the pin picker and the 13 pgTAP suites in place, so S2 writes four small RPC bodies plus one hardening migration and about five screens. What can grow it: the Studio impersonation snippet not working as designed (step 0 finds out on day 1), the post form (the one dense screen: date and time, steppers, place, pay warning, all states at 200% font), and founder answers to G14 to G19. Calibration: S1 was sized 7 to 11 days and took about 2 calendar days with agents, so the working-day numbers are conservative; they are kept until the velocity checkpoint after S2 and the overall 90 to 140 range is not changed here. Confidence: medium-high.
**Covers:** F16, F30, F31, F32; approximate location and sealed address data for jobs (D12; D22 C3, C4, C10, C16); M10 and M11 data capture; the founder's four audited admin functions. **Depends on:** S0, S1 (steps 1 to 6; the pin picker landed and G12 was approved on 2026-11-23). Nothing else, no new package (date and time pickers are built into Flutter; `flutter_map` was approved at G2/G12). A user posts only from the Hiring space (D19); a worker who first switches to Hiring goes through the S1 setup and is then a new employer.
**Terms used.** "New employer" = `verification_level` unverified and not established (`employer_tier` = new). "Trusted" = verified (by the founder) or established. "Held" = `moderation_status` held (job exists, status open, invisible to seekers). "Place" = the exact point plus address note of a job. "Profile place" = the employer's own pin and address from S1, which only the server can read (the owner view of the sealed address is deferred, D21). Proof layers and tags are exactly as in Slice 1 ([P] pgTAP, [A] API contract in `tests/api/`, [W] widget, [M] emulator, only where nothing automated can prove it; each [M] says why). Anything not tagged is not accepted.

### What already exists (verified in the repo and logs on 2026-11-23; do not rebuild, extend)
- `post_job(p_job jsonb, p_client_request_id uuid) returns jsonb`: allow-listed keys (`title, description, requirements, category_slug, pay_type, pay_min_inr, pay_max_inr, start_at, end_at, lat, lng, area_id, address_hint, site_kind, needed_count, backup_count, photo_path`), lead time 120/60, 60-day horizon, caps, backups default, COMPENSATION_OWED block, rate limit, idempotent replay, screening, first-job hold, `place_centre`, sealed `address_hint` (D22 C16), exact pin only when `may_expose_exact` (C10). Success: `{ok:true, job_id, moderation:'clear'|'held', backup_count}` (+`replayed:true`); `{ok:false, code:'POLICY', moderation:'blocked'}` (HTTP 200). Errors: PT412 `ONBOARDING_REQUIRED`, `CONSENT_OUTDATED`, `EMPLOYER_PROFILE_REQUIRED`; PT403 `ACCOUNT_INACTIVE`, `COMPENSATION_OWED`; PT429 `RATE_LIMITED`, `TOO_MANY_ACTIVE_JOBS`; PT422 `UNKNOWN_FIELD`, `INVALID_PAYLOAD`, `START_OUT_OF_RANGE`, `INVALID_COUNTS` (hint `needed_count`/`backup_count`), `NEW_EMPLOYER_LIMIT` (hint `slots:<cap>` or `hours`), `OUTSIDE_PILOT_AREA`.
- `cancel_job(p_job_id uuid, p_reason_code text, p_note text default null)`: reasons `no_longer_needed, weather, venue_unavailable, found_worker_elsewhere, emergency, other`; errors `INVALID_REASON` (PT422), `NOT_FOUND` (PT404), `INVALID_STATE` (PT409), `{ok:false, code:'TEXT_REJECTED'}`; tiers and compensation tested in suite 030. `edit_job(id, patch, version)` has NO body (S5a).
- `app_private.set_employer_verified`, `app_private.release_held_job` (sets `employer_trust.first_job_cleared_at`; releasing re-publishes the profile pin as exact for business types, C10), `employer_trust.assisted_onboarding`, `job_screening`, `job_private` (exact point, sealed hint, deleted 7 days after the job by `apply_retention`, C4), `place_centres` (snapped point, reuse 75 m, C3), `app_private.audit_log` (monthly partitions, details content guard: strings up to 64 characters, no run of 8 or more digits), `get_me.employer` (`verification_level`, `location_exposure`, `display_label`), `get_public_config`. Owner read of `jobs` is a plain column-granted select under RLS (includes `status`, `moderation_status`, counts, times; not `moderation_reason`, not any address). The seed has a verified employer, a new household employer, a held first job, and an ADMIN persona with an `admin_roles` row.
- **No body yet (Appendix B, S2 rows):** `get_my_admin_role`, `admin_verify_employer`, `admin_approve_job`, `admin_remove_job`.

### Stories
1. As an employer I post a job in about a minute: what, which category, when, where, how much, how many people and how many backups.
2. As a new employer I understand that my first post is checked, and I always know the state of each of my posts.
3. As a household employer I post without my name, street or exact pin ever being shown to strangers.
4. As the founder I verify an employer after meeting them, so their posts go live at once.
5. As the founder I approve or remove a held post in a few minutes a day, with every action recorded.
6. As an employer who made a mistake in a post that nobody has taken, I can withdraw it myself (founder gate G17).

### Steps (build and demo in this order)
0. **Verify (0.5 day, report before coding, nothing assumed).** (a) Read the live `post_job` body after the D22 migrations and the table CHECKs on `jobs` (title, description, requirements, pay, time and count constraints) to learn which bad inputs still end in a raw 22xxx or 23xxx error; (b) `activity_days` exists or not; (c) `employer_trust.assisted_onboarding` and the exact signatures of `set_employer_verified` and `release_held_job` (what they notify, what they audit); (d) the `job-lifecycle` cron expires a held job whose start has passed; (e) the Studio snippet works: in the local Studio SQL editor, `begin; select set_config('request.jwt.claims', '{"sub":"<seed admin id>","role":"authenticated","aal":"aal2"}', true); set local role authenticated; select ...; commit;` can call an admin function and `is_admin()` is true; if not, fall back to the small script `scripts/admin/call_admin.js` (signs in as the admin, calls the RPC) and re-estimate; (f) which `app_config` keys `get_public_config` already returns (lead times, caps, pay thresholds). Anything missing is estimated in this step and reported, not absorbed.
1. **pgTAP first (backend):** new suite `150_post_job_s2` (and extensions to 060, 070, 080) that fails for every AC marked [P] below.
2. **Migration `20261123..._s2_post_admin.sql`** (a NEW file, applied non-destructively with `npx supabase migration up`, never `db reset` on the shared stack; take a dump first): (i) replace `post_job` (hardening list in "Backend changes" below); (ii) the four admin RPC bodies, catalogue rows set to written, execute grants through the catalogue; (iii) `activity_days` if absent (RLS on, no policy, unique `(user_id, day, role)`), and a purge note for S7; (iv) config keys for the pay thresholds, returned by `get_public_config`; (v) `job_screening.pay_flag`. Gates, gate 9 and the whole pgTAP run stay green.
3. **Founder tooling:** `supabase/admin/queries.sql` (saved Studio queries: employers waiting for verification, held jobs by start time, recent audit rows, jobs flagged for pay) and `docs/ADMIN_RUNBOOK.md` (the exact snippets, copy-paste, with what each returns and how to undo a mistake). The API test executes the same snippet text, so the runbook cannot rot.
4. **API contract tests** (`tests/api/post_job.test.js`, run by `npm run test:api`): posting as a new and a trusted employer, held visibility, error codes through HTTP, the leak scan, the admin flow through `psql` with the runbook snippet.
5. **App data layer:** `JobRepository` (postJob, myPosts, cancelPost), models, error mapping for the new codes, ARB strings (English), fake repository for widget tests.
6. **Screens in this order:** E02 My Posts (all chips and states), E03 Post a job, E05 Preview and publish, E06 Under review / posted result, E16 Posting blocked and the limit messages, E07 own-post detail (read only: status, schedule, counts; no applicants until S4), E19 reuse for "A different place". "Cancel post" (G17) goes in E07.
7. **Emulator pass** with a recording: new employer posts, sees Under review, founder runs the snippet in Studio, My Posts flips to Live; verified employer posts straight to Live; household employer preview shows "Home in <area>". Review by a non-author agent against the DoD checklist, then the founder finish gate F2 at 1.0x and 1.3x.

### Backend changes to `post_job` (what step 2 does to the existing body)
1. Map every bad input to a stable PT422 code with a `hint` and never a raw error: `INVALID_CATEGORY` (not an active `categories.slug`), `INVALID_PAY` (hint `amount`, `type`, `range`), `INVALID_SCHEDULE` (end not after start; unparsable time), `INVALID_SITE_KIND`, `INVALID_TEXT` (hint `title`, `description`, `requirements`: length limits per the table CHECKs, found in step 0), `INVALID_ADDRESS` (private place without an address note, or note over 200 characters), `INVALID_PLACE` (see item 4), `INVALID_PAYLOAD` (a required key missing or of the wrong JSON type). This is the S1 lesson (three raw database errors leaked from profile RPCs).
2. Pay is ONE amount: `pay_max_inr` becomes optional and defaults to `pay_min_inr`; a different value gives `INVALID_PAY`. Hard bounds 1 to 50 000 (config). Soft flags `low` and `high` are written to `job_screening.pay_flag` (thresholds in `app_config`, see S2-51 and S2-52). The response gains `warnings` (array of codes) so the app can show it after the fact.
3. `photo_path` leaves the allow-list (no photos in the pilot, D17); sending it gives `UNKNOWN_FIELD`.
4. New key `use_profile_place` (boolean): the server copies the employer's profile pin and sealed address into this job's `job_private` (re-sealed, new ciphertext) and the app never reads either. Mutually exclusive with `lat`/`lng`/`address_hint` (`INVALID_PLACE`). Without it the form needs the map picker for every post, which breaks the one-minute goal, and the app cannot read the profile pin back (S1-64, D21). `site_kind = private` always needs `lat`, `lng` and an `address_hint`.
5. `address_hint` is screened like the other free text (phone numbers and links) and returns `{ok:false, code:'TEXT_REJECTED'}`; the screening input also includes it.
6. Upsert one `activity_days` row (user, IST day, `employer`) inside the same transaction (M10).
7. Nothing else changes: lead times, caps, backups default, first-job hold, `place_centre`, sealing and the response shape stay as they are.

### Acceptance: posting
- S2-01 Given a trusted (verified) employer in the Hiring space, when I submit title, category, description, pay (one amount and a type), date, start, end, place, Needed (N) and optional Backups (B) from the preview, then the job is saved Open and clear, the response is `{ok:true, job_id, moderation:'clear'}`, and it is first in My Posts with the chip "Live". [P] [A] [W]
- S2-02 Given a new (unverified) employer submits the same form, then the job is saved Held (`moderation_status = held`, status open) and the chip is "Under review". The same holds for every later job of that employer until the founder approves one (N-02). [P] [A] [W]
- S2-03 Given Backups default (D17): new employer N=2 gives B=0, N=3 gives 1, N=4 gives 1, N=5 gives 0; trusted employer N=5 gives 1. An explicit B is never changed by the server; N + B above the cap (5 for a new employer, 100 for others) gives `NEW_EMPLOYER_LIMIT` with hint `slots:5`; B can be turned off (0). The steppers on the form already prevent an over-cap combination (no hidden rejection) and show the default B. [P] for the server cases; [W] for the steppers and the default.
- S2-04 Given N is above 1 or B is above 0, then the form explains standby in one sentence. [W]
- S2-05 Given the form, then it has exactly: title, category (a list read from the `categories` table, the same slugs as the seeker skills list, D22 C5), description, optional requirements, pay amount and type (per day, per hour, fixed total), date, start time, end time, place, Needed, Backups; it has no photo field, no pay range, no "negotiable", and no phone, WhatsApp or link field. [W]
- S2-06 Given a double tap on Publish or a retry after a lost response with the same `client_request_id`, then exactly one job exists and the second answer has `replayed:true`; the button is disabled after the first tap and the id is reused on retry. [P] [W]
- S2-07 Given the payload has extra keys (`status`, `moderation_status`, counters, `employer_id`, `version`, `photo_path`), then the call fails with `UNKNOWN_FIELD` (hint = key) and no row is written (security H-08). [P] [A]
- S2-08 Given times typed on the form, then they are interpreted and shown in IST and sent with the +05:30 offset; a job starting 00:30 IST appears under that IST date. [W]

### Acceptance: validation (no raw database errors, no lost data)
- S2-10 Lead time: start 119 minutes ahead is refused and 120 accepted for a new employer; 59 refused and 60 accepted for a trusted employer; more than 60 days ahead refused (`START_OUT_OF_RANGE`). The form shows the same rule inline before submit, using the numbers from `get_public_config`. [P] (mocked clock) [W]
- S2-11 Schedule: end not after start gives `INVALID_SCHEDULE`; for a new employer a duration over 24 hours gives `NEW_EMPLOYER_LIMIT` hint `hours` (24h00m accepted, 24h01m refused). [P] [W]
- S2-12 Given a table of malformed inputs (unparsable start, unknown or inactive category, unknown pay type, pay 0 or negative or text or above the hard bound, unknown site kind, title and description outside their limits, needed 0 or 101, backups negative or 21, latitude or longitude as text or outside the pilot area, address note over 200 characters), then each returns the stable PT422 code and hint named above and the SQLSTATE class is never 22 or 23. [P] (one table-driven test) and [A] (three samples over HTTP).
- S2-13 Given a field error from the server, then the app shows it next to the field (never a generic failure) and keeps everything typed. [W]

### Acceptance: limits and blocks
- S2-20 Given a new employer, then the limit is 2 posts in a rolling 24 hours (a blocked or held attempt counts, M-03) and the 3rd gives `RATE_LIMITED` with a plain message; other employers get 5. [P] [W]
- S2-21 Given a new employer with 3 active posts (open or filled, held counts), then the 4th gives `TOO_MANY_ACTIVE_JOBS`. [P] [W]
- S2-22 Given an employer with an owed compensation record (seeded fixture; the records themselves arrive in S5a), then posting gives `COMPENSATION_OWED` and the app shows E16 with the amount and the way out. [P] [W]
- S2-23 Given a user without an employer profile, then `EMPLOYER_PROFILE_REQUIRED` and the app opens the S1 one-time setup. Given an inactive, banned or suspended account, then `ACCOUNT_INACTIVE` in both spaces. [P] [W]
- S2-24 Given any limit message, then it states the rule in plain words and what to do next, and does not name internal codes. [W]

### Acceptance: screening and review (F30, F31)
- S2-30 Given a post whose text contains a blocked pattern (registration fee, deposit, adult, a phone number in any digit form, a URL, Manglish or Malayalam equivalents), then the result is HTTP 200 `{ok:false, code:'POLICY', moderation:'blocked'}`, nothing is saved, the attempt is rate-counted, and the app says "This post cannot be published. Check the posting rules" without naming the rule. [P] [A] [W]
- S2-31 Given a hold-level score, then the job is Held and the employer sees E06. The T-SCR fixtures stay green: "Starts 23-11-2026, Rs 800 per day" and "9 to 5, 2 helpers, 1500 rupees" are clear; "98765 43210", "+91-98765-43210" and spaced or Malayalam digits are held or blocked. [P] (regression, suite 090) and [A]
- S2-32 Given an address note containing a phone number, link or reserved word, then `{ok:false, code:'TEXT_REJECTED'}` and the note is neither stored nor echoed. [P] [A] [W]
- S2-33 Given a held job whose start passes before review, then the lifecycle job expires it, it never becomes visible to seekers, and the employer sees "Expired before review. Post again." [P] (mocked clock; step 0 confirms the cron covers held jobs, else a small fix is part of S2) [W]
- S2-34 Given a held job, then it holds no seeker-visible state: it is absent from every seeker read, and an applicant cannot exist (a seeker's `apply_to_job` on a Held job is refused; the exact error is whatever the S0 body returns and is asserted as is, step 0 records it). [P]

### Acceptance: location, address and household rules (D12, D22)
- S2-40 Given the Place step, then I choose "My business place" (sends `use_profile_place: true`; the app never receives the profile pin or address) or "A different place" (E19 pin picker plus an address note). The first is the default for a business that is not a household. [P] (copy works; both forms together give `INVALID_PLACE`; a profile without a place gives `INVALID_PLACE`) [A] [W]
- S2-41 Given a household employer (business type household) or any job with `site_kind = private`, then the job is `location_exposure = approx`, radius 750 m, published centre from `place_centre`; an address note is required (`INVALID_ADDRESS` if empty). [P] [W]
- S2-42 Given `site_kind = business_premises` for a non-household employer, then the published point is exact only if the employer is verified or has a released first job (C10): a new unverified employer's job is approx; after `admin_verify_employer` their NEXT job is exact (earlier jobs keep what they published); after `admin_approve_job` of their first job the next job is exact. [P]
- S2-43 Given 20 posts at one place (and at the profile place), then there is exactly one distinct published centre; a pin within the reuse distance of the stored snapped point reuses it; a pin 200 m away gets a different centre; `place_centres.exact` holds the snapped point, not the typed one (C3). [P] (regression, suites 080 and 140)
- S2-44 Given the address note, then it is stored only as `job_private.address_hint_enc` (bytea) with `key_id`; there is no plaintext column; `unseal` returns the typed text; the stored bytes do not contain the typed text; the note is in no response, granted column, notification payload or error. After publishing, the app shows "Address saved. Workers see it only after you accept them" and never reads it back (the owner view is deferred, D21). [P] [A] [W]
- S2-45 Given the exact job point and the sealed note, then they live in `job_private` only and are deleted 7 days after the job is completed or cancelled unless a dispute or compensation is open (C4). [P] (regression, suite 140; S2 adds: the row exists right after posting)
- S2-46 Given the whole S2 flow run with sentinel values (an address note "ZZ-SENTINEL-12", a household business name "Sentinel House", a typed pin), then no response of `post_job`, the owner's `jobs` reads, the held notification payload, any error body or any other user's reads contains the sentinel text, exact coordinates, or the household real name; the employer-facing preview shows only the label "Home in <area>". [A] [W]
- S2-47 Given a pin outside the pilot bounding box, then `OUTSIDE_PILOT_AREA` with a clear message; given the map tiles fail, the picker shows Retry and "A different place" cannot be published without a pin. [P] [W]
- S2-48 Given the form and the picker, then no pin, address or note is sent to the crash reporter or written to logs. [W] (fake reporter, sentinel values)

### Acceptance: pay (F16)
- S2-50 Given pay, then it is one amount plus a type; the server stores `pay_min_inr = pay_max_inr = amount`; a different max gives `INVALID_PAY` hint `range`. The amount is the compensation base later (S5a): per day and fixed total use the amount; per hour uses amount x job hours up to 8. [P] [W]
- S2-51 Given an amount below the floor (per day under Rs 400, per hour under Rs 60, fixed total whose per-hour equivalent over the job length is under Rs 60), then the app warns before publishing ("This is below usual pay near Kottayam. Fewer people may apply.") with Change and Publish anyway; the post is allowed, `job_screening.pay_flag = 'low'`, and the job shows in the founder's flagged query. Boundaries 399/400 and 59/60. [W] [P]
- S2-52 Given an amount above Rs 2 000 per day or Rs 400 per hour (or fixed over the same per-hour equivalent), then the app asks "Check the amount" and the flag is `high`; above Rs 50 000 it is refused (`INVALID_PAY` hint `amount`). Defaults, founder gate G16. [P] [W]
- S2-53 Given the thresholds, then they come from `app_config` through `get_public_config`; changing the config changes the warning without an app release. [A] [W]

### Acceptance: founder admin functions (F30, F31; O1)
- S2-60 `get_my_admin_role()` returns the caller's role only when allow-listed at `aal2`, otherwise an empty result; it never lists other admins. [P]
- S2-61 `admin_verify_employer(p_employer uuid, p_assisted_onboarding boolean, p_note text default null)` sets `verification_level = verified` and `verified_at`, stores `assisted_onboarding` (M11), re-publishes the profile pin as exact for business types (household stays approx), and writes one append-only audit row (actor, action code, employer id, `{assisted: bool}`); calling it again is a no-op that still returns ok. `p_note` (optional, at most 64 characters, no run of 8 or more digits) is the only free text and is not stored in the audit details; anything else gives `INVALID_NOTE`. [P]
- S2-62 Given the employer is verified, then the NEXT post uses the 60-minute lead time and goes Open if screening is clear, `get_me.employer.verification_level` is `verified`, and a worker's number is returned on acceptance (tested in S4). Their already Held jobs stay Held until approved. [P] [A]
- S2-63 `admin_approve_job(p_job uuid)` on a Held job sets moderation clear, sets `first_job_cleared_at` if null, writes an audit row, and the job becomes readable by a seeker; if the start has already passed it returns `{ok:false, code:'JOB_STARTED'}` and changes nothing; on a job that is not Held it raises `INVALID_STATE`; a second call is idempotent. [P]
- S2-64 `admin_remove_job(p_job uuid, p_reason text)` takes a reason CODE from a fixed list (`scam_fee`, `off_platform_contact`, `adult`, `duplicate`, `wrong_category`, `other`; else `INVALID_REASON`), sets moderation removed, clears every `accepted_period`, sets applications to `job_cancelled`, creates no compensation record, writes an audit row, and the job disappears for everyone but the owner. [P]
- S2-65 Given any non-admin caller, an admin at `aal1`, a revoked admin, or a JWT with `user_metadata.role = admin`, then all four functions are refused (PT403) and write nothing; every function is in the RPC catalogue, has an execute grant only through it, and CI gates 1 to 9 return no row. [P] (extend suites 060 and 070)
- S2-66 Given the visibility rules of D22 C11, then a seeker with no relationship to an employer whose only job is Held reads zero `employer_profiles` rows for that employer; after `admin_approve_job` they read the row; after `admin_remove_job` zero again. [P]
- S2-67 Given the founder runbook (below), then each snippet runs in the local Studio SQL editor and produces the audit row; the API test runs the same text through `psql`. [A] [M] once in Studio (a human in a browser; nothing else proves the Studio path).

### Founder procedure (no admin app; written in `docs/ADMIN_RUNBOOK.md` in step 3)
- **Where.** Local Studio (`http://127.0.0.1:54323`, SQL editor). Everything below is two things only: saved read-only queries and one audited function call per action. There is no admin screen in the app.
- **Verify an employer (normal path, done before they post).** (1) The employer signs up in the app in front of the founder (Hiring space, business name, type, pin). (2) Founder runs saved query Q1 "Employers waiting for verification" (user id, phone, display label, real business name, type, signed-up time). (3) Founder matches the phone to the person in front of them and runs snippet V: set the admin claims for the seed or named admin id at `aal2`, `set local role authenticated`, `select public.admin_verify_employer('<employer id>', true, 'met in person');` (`true` = assisted onboarding, M11). (4) Founder runs Q3 "Recent audit rows" and sees the row. Effects: first post skips review, 60-minute lead time, exact pin for business premises, number on acceptance (S4).
- **Approve or remove a held post (exception path: self-signup employers, keyword holds).** (1) Q2 "Held jobs, soonest start first" (job id, title, description, requirements, category, pay and `pay_flag`, start time, screening score and matches, employer label, real name, phone, verification state, first job cleared). It never shows an address (sealed). (2) Snippet A `admin_approve_job('<job id>')` or snippet R `admin_remove_job('<job id>', 'scam_fee')`. (3) Q3 confirms. A held post is looked at daily in the pilot; one whose start passes first expires (S2-33), which is why query Q2 sorts by start time and why verifying employers in person first is the main path (D17).
- **What is not possible yet, on purpose.** Un-verify, ban, restore, read a sealed address, resolve reports and disputes (S7, S8). A mistake is corrected by a new audited call, never by an UPDATE in Studio.
- **Honest limit.** The snippet sets the admin claims by hand, which is fine on a local stack with test data and is audited with the real admin id; it does not prove a second factor. Real `aal2` sign-in for the founder (script or small web page) is a "Before real pilot" item. Denied attempts roll back with their transaction and are not logged (S8 may add logging).

### Acceptance: what the employer sees and how it is tested (held, live, removed)
- S2-70 Given My Posts (E02), then it lists my own posts newest first with a status chip: "Live" (open, clear), "Under review" (held), "Not published" (removed), "Cancelled", "Expired", "Filled" (appears with S4); each card shows title, when, pay, places and the chip; there is a calm empty state with one "Post a job" button, a loading state, an error state with Retry, an offline banner showing the last list, and pull-to-refresh. [W] with a fake repository for every chip and state; [A] the same list read over HTTP returns only my rows.
- S2-71 Given I publish and the job is Held, then E06 says: "Your post is under review. We check every new employer's first post, usually within a day. You will see it go live in My Posts." and, when the start is within 24 hours, adds "If your start time passes first, you will need to post again." There is no edit action, no applicant badge and no share action on a held card. [W]
- S2-72 Given a held post, then its detail (E07) shows the chip, schedule, pay, headcount and "Address saved", and nothing seekers can act on; it does not show the founder's reasons or any screening detail. [W]
- S2-73 Given the founder approves, then My Posts shows "Live" on the next refresh or screen open (no push in S2); given the founder removes, then it shows "Not published. This post did not meet our posting rules." with no reason code. [W] (fake repository returning each state) and [M] once end to end: new employer posts, founder runs snippet A in Studio, pull to refresh, chip flips (real Studio plus real app; no automated layer spans both).
- S2-74 Given a held job, then the owner reads it (`moderation_status = held`) over the API, and another employer, a seeker and anon read nothing; after approval a seeker reads it; after removal nobody but the owner. [P] (RLS probes, persona matrix of suite 070) [A] (HTTP, owner and one other user)
- S2-75 Given the in-app notification `job_held` written on hold, then its payload is ids only and passes the key allow-list; the Alerts centre is S5b, so S2 shows nothing there. [P]
- S2-76 Given "Cancel post" (G17, if accepted), then it is offered only for my own post that has no confirmed worker and starts in the future; it asks for one of the six reasons and calls `cancel_job`; the post leaves Live or Under review, it frees an active-jobs slot, there are no compensation or incident records (tier 0), and it is not offered otherwise. [P] (regression, suite 030, plus a held-job case) [W] [A] (one call)
- S2-77 Given the Hiring space, then there is no screen, route, list or call that shows other employers or other employers' posts (D22 C11: employer lists are not browsable); the Finding work space has no Post action. [W] (route table test and a widget that asserts no employers list) [P] (RLS regression)
- S2-78 Given a user who is also a worker, then they cannot apply to their own post from the Finding work space (`OWN_JOB`, regression) and the post never appears in their own feed. [P]

### Acceptance: data capture, security and quality
- S2-80 Given an employer posts, then one `activity_days` row (user, IST day, `employer`) exists; two posts the same day leave one row; no content, no location; clients cannot read the table. [P]
- S2-81 Given `admin_verify_employer`, then `assisted_onboarding` is stored for M11; a self-signup employer defaults to false. [P]
- S2-90 Given any S2 RPC, then writes happen only through it (no DML grant on `jobs`, `job_private`, `job_screening`, `employer_trust`), it starts with `assert_onboarded` (admin functions: `is_admin()` at `aal2`), and an un-onboarded user gets PT412. [P] (extend suite 060's list)
- S2-91 Given any error or result of S2 RPCs, then no message echoes user text (title, description, note) and uses only the stable `message` code and `hint`. [A]
- S2-95 Given every S2 screen, then it has empty, loading, error and offline states, works at 200% font scale, has 48dp targets and screen-reader labels, takes all text from ARB files, and passes the founder finish gate F2 at 1.0x and 1.3x. [W] for states, scale and semantics; [M] for the founder sign-off (a human judgement by design).
- S2-96 Given the post form at 200% font scale, then the p95 frame time is under 32 ms measured on the emulator in profile mode; the physical low-end phone measurement happens at milestone M1 (after S4). [M] (no automated frame-time layer on a real GPU)
- S2-97 Given time to post, then the founder posts once with "My business place" and times it on the emulator as a baseline (target under 60 seconds); the median over 5 first-time employers (target under 90 seconds, fix if over 3 minutes) is measured at M1. [M]

### NOT in slice 2
- **Feed and apply:** seeing a job as a seeker, filters, job detail (S3); applying, applicant list, accept, backups in action, contact, "Yes, I'm coming" (S4). S2 proves visibility only at the database level (S2-66, S2-74).
- **Job photos and seeker photos**, repost and templates (F17), saved searches and alerts (the table was dropped, C12), drafts (the `draft` state exists in the database; no screen), recurring jobs.
- **Edit post** and cancel with applicants, tiers and compensation UI (S5a); `edit_job`, `respond_job_edit`, `my_compensation` keep no body. Only the zero-confirmed "Cancel post" (G17) is pulled forward.
- **Push and the Alerts centre** (S5b; no Firebase project in S2), reminders, rating, attendance (S5a, S6).
- **Owner view of the sealed address** and sealing of the exact points (deferred, D21); the founder cannot read a sealed address either.
- **An admin app or polished admin views, ban and restore, un-verify, reports** (S7, S8); employer self-request for verification; document upload.
- **Pay ranges, negotiable pay, tips, pay in kind**; employer invites; employer public profile page (S3/S6); the household "this place is also my home" switch (a home business uses business type household).
- **Malayalam** (D5), iPhone, dark mode.

### Dependencies (S2)
| Need | Owner | Status |
|---|---|---|
| S0 and S1 (stack, shell, profiles, pin picker, `get_me`) | done | complete 2026-11-23 |
| D22 migrations C2 to C14, C16 (sealing, label, exposure, retention) | done | applied, suites 140 green |
| Categories seeded (11, PRODUCT_SPEC section 7) | done | confirm at G14 |
| Seed admin persona with `admin_roles` row | done (seed) | step 0 checks the Studio snippet with it |
| Four admin RPC bodies, `post_job` hardening, `activity_days` | Backend | S2 steps 1 and 2 |
| Founder answers G14 to G19 | Founder | defaults apply if silent; none blocks step 0 to 2. G18 is superseded by D23 (admin site, slice SA); the Studio runbook is the fallback until SA passes |
| Admin list functions `admin_list_*` and `admin_upsert_category` (with `label_en`), and `is_admin_fresh` (fresh `aal2`) | Backend | S2 steps 1 and 2, because slice SA needs them (shapes agreed in SA step 1) |
| New Flutter packages | none | none needed |

### Tests required for the slice
New suite `150_post_job_s2` (post hardening, admin functions, limits, location and address, activity days) plus new assertions in 060 (catalogue and un-onboarded list), 070 (RLS probes for held, removed, `employer_profiles` visibility), 080 (regression of N-01, N-02, D17d, D17e after the replacement of `post_job`: these must stay green unchanged), 090 (address note screening), 140 (retention, sealing). `tests/api/post_job.test.js` for S2-01, 02, 07, 12, 30, 31, 32, 44, 46, 53, 62, 67, 74, 76, 91. Widget tests per screen and one repository-error table (every code to its message). CI stays green; CI structural gates unchanged. The dump and restore script is run once on the S2 schema.
**Exit test:** all tagged tests green in CI, the emulator walk-through recorded (new employer posts and is held, founder verifies and approves in Studio, verified employer posts live, household preview shows the label, a limit and a policy block shown), runbook snippets proven in Studio once, founder finish gate F2 signed off, G14 to G19 answered or defaults recorded, BACKLOG and DECISIONS changelogs updated.

### Founder decisions for S2 (defaults apply if not answered; "Needs founder" = a real choice only the founder can make)
| Gate | Decision | Default | Needs founder? |
|---|---|---|---|
| G14 | Category list for jobs and seeker skills (same slugs): Catering and waiter, kitchen helper, workshop assistant, automotive helper, shop assistant, delivery, event staff, loading and unloading, farm and field work, cleaning, other | Keep the 11 as seeded | Yes, a quick confirm or edit (changing it later means re-checking seeker skills) |
| G15 | Largest team a NEW employer can request | Keep D17: Needed plus Backups at most 5 and at most 24 hours long; trusted up to 100; being verified (O1) is how an employer gets the higher cap | No (already decided by D17); confirm only if the founder wants a different pilot number |
| G16 | Pay rules: one amount only; soft warning floor Rs 60 per hour and Rs 400 per day (G7); soft "check the amount" above Rs 400 per hour and Rs 2 000 per day; hard stop above Rs 50 000 | As stated | Yes for the high-side numbers (new); the floor is already G7 |
| G17 | Pull "Cancel post" (no confirmed worker only) forward from S5a into S2 | Yes, wiring only, about half a day | Yes (it is a scope change) |
| G18 | How the founder calls admin functions in the local phase | Studio SQL editor with the documented claims snippet; real `aal2` sign-in script before the pilot | Yes, acknowledge the security trade-off |
| G19 | What an employer is told about a removed post, and the "within a day" promise | Generic message, no reason shown; "usually within a day" while the founder is the only reviewer (change it to the founder's real hours before the pilot) | Yes, because it is a service promise |
Decided by the PM (no founder time needed): `use_profile_place` instead of letting the app read the profile pin; address note required for private places and optional for business premises (PII review OQ-12); a held job expires at its start time; held jobs count as active posts; admin function `note` is at most 64 characters and not stored in the audit details; reason for removal is a code from a fixed list; the founder's saved queries sort held jobs by start time (S8 may change this).

## Slice SA: Admin site (new in v0.6, D23)
Full detail, every acceptance criterion with its proof layer, the backend table, risks and the package list: **`docs/ADMIN_SITE_PLAN.md`**. This entry is the summary and the dependency record.
**Estimate:** 9 to 13 working days (spike 0.5, backend additions and pgTAP 1.5 to 2, local admin script 0.5, scaffold 0.5 to 1, auth and session 1 to 1.5, dashboard and queues 1.5 to 2, categories 0.5 to 1, audit and metrics 1 to 1.5, browser tests, security review, runbook and gate 2.5 to 3). Confidence medium. Without Playwright (G23 declined): about 0.5 day less overall, every browser test becomes a recorded manual check.
**Goal.** A small separate web app, `admin-web/` (TypeScript strict, Vite, `@supabase/supabase-js`, no UI framework, static build), so the founder (and later moderators) review employers and held posts, manage categories, read the audit log and see pilot metrics, with every action an audited admin RPC under an `aal2` session. The service role key never goes near the browser or the repo; the site adds no powers the database does not already enforce.
**Depends on:** S0, S1, and S2 backend (the four admin functions, `admin_list_*`, `admin_upsert_category`, the `label_en` column, all built in S2 steps 1 and 2). Steps 0 to 5 can run in parallel with the S2 app screens; the queue screens need the S2 admin functions merged. It does not depend on S3 to S7. Metrics M1 to M12 are shown honestly as "no data" until S4 to S6 produce data; S8 finishes the metric views.
**v1 scope.** Email and password sign-in, TOTP enrolment and verification (`aal2`); dashboard with counts; employer verification queue and verify (assisted flag); held first-job queue with approve and remove (fixed reason codes); categories manager (add, rename, reorder, hide and show); audit log viewer; basic metrics M1 to M12 aggregates without PII; masked phone with audited reveal; idle and absolute session limits; fresh TOTP for consequential actions.
**Later (not in this slice):** reports queue (needs S7), user search, ban and restore (S8 functions), bulk actions, dispute and compensation queues, a narrower moderator role.
**Stories (SA-01 to SA-99 in the plan).** Founder signs in with a second factor and sees what waits; verifies an employer in under a minute; approves or removes a held post before it expires; adds or hides a category with no app release; reads the audit log and metrics without seeing a full phone number by accident.
**Acceptance (headline criteria, proof layer in brackets; the full list is in the plan)**
- SA-04 Given an `aal1` session, then every admin RPC fails with PT403 and the site requests nothing. [P] [A] [U]
- SA-08 Given verify, approve, remove, reveal or category hide, when the last TOTP verification is older than 5 minutes, then the site asks for a new code and the server also refuses (`REAUTH_REQUIRED`). [P] [A] [B]
- SA-07 Given 15 minutes idle or 8 hours since sign-in, then the site signs out and clears the page. [U] [B]
- SA-20 Given source, build output and repo, then no service role key exists and a build with one fails. [U] [A]
- SA-21 and SA-22 Given the preview build, then a strict CSP is sent (`default-src 'none'`, scripts from self only, connect to self and the Supabase URL only) with zero violations on every screen and no third-party request. [B]
- SA-23 Given script-like text in a job title or business name, then it is shown as text and nothing runs. [U] [B]
- SA-24 Given dependencies, then exact pins, committed lockfile, `npm ci`, `ignore-scripts`, no high or critical audit finding at the gate. [U] [M]
- SA-25 Given the data layer, then only Auth, `get_my_admin_role` and `admin_*` RPC calls exist, no table access. [U] [B]
- SA-40 and SA-41 Given any admin response, then phones are masked by the server (last 3 digits); Reveal is audited, rate limited, fresh-TOTP gated and auto-hides after 30 seconds. [P] [A] [B]
- SA-42 Given any admin function, then no sealed address, exact point or DOB is ever returned. [P] [A]
- SA-29 Given any admin write, then exactly one append-only audit row with codes and ids only; reads write none (reveal excepted). [P]
- SA-30 Given the local admin script, then it creates an admin with a verified TOTP factor for tests, only against a local target. [A]
- SA-61, SA-71, SA-72, SA-81 to SA-84 Given verify, approve, remove and category changes through the site, then each calls the named audited RPC, handles the idempotent and "already handled" outcomes calmly, and the app sees new categories with no release. [P] [A] [B]
- SA-99 Given every screen, then loading, empty, error and expired-session states, keyboard use, 4.5:1 contrast, 1280 and 768 px widths, shared tokens, environment banner; founder finish gate F8. [B] [M]
**Backend needed beyond S2 (new in this slice):** `admin_dashboard_counts`, `admin_metrics`, `admin_reveal_phone`, `admin_reorder_categories`, `app_private.is_admin_fresh`, a per-admin rate limit, local config for TOTP (plan section 5). Written pgTAP first (suite `160_admin_site`).
**Steps:** 0 spike (local TOTP, `amr` timestamp, CORS, CSP) and report; 1 API contract with the Backend Architect; 2 backend and pgTAP; 3 local admin script and config; 4 scaffold with guard tests and CI; 5 auth and session; 6 dashboard and employer queue; 7 held jobs; 8 categories; 9 audit and metrics; 10 browser tests, adversarial review by a non-author agent, runbook, gate.
**NOT in slice:** reports, user search, ban and restore, bulk actions, un-verify, reading sealed addresses, password reset by email, any third-party script, captcha, a server of our own, hosting setup (a "Before real pilot" item), changes to the Flutter app.
**Needs (founder approval before work starts):** G20 Frontend Developer agent installed; G21 npm packages (runtime: `@supabase/supabase-js`; dev: `typescript`, `vite`, `vitest`, `@playwright/test`); G23 Playwright. No download or install happens before these answers.
**Exit test:** all tagged tests green in CI (pgTAP, API, unit, browser or recorded manual), local walk-through recorded (create local admin, enrol TOTP, verify an employer, approve and remove a held post, add and hide a category, reveal a phone, see all of it in the audit log), security review findings fixed, runbook `docs/ADMIN_SITE_RUNBOOK.md` written, finish gate F8 signed, BACKLOG and DECISIONS updated.

## Slice 3: Seeker feed, filters, detail (list only)
**Estimate:** 4 to 6 days. **Covers:** F7, F9, F10. **Depends on:** S0 to S2. Map tab is Deferred.
**Acceptance**
- Given Open jobs, when I open the feed, then only Open, clear (not Held, Cancelled, past, or removed) jobs from active employers are shown, ordered by IST day, then distance. Page size 20, keyset pagination.
- Given a job is Filled but still has backup places, then it stays in the feed marked "Open for standby" and is applyable (ARCH defect E-01 fixed); given no places of either kind, it leaves the feed.
- Given 1,000 jobs in the database on the reference device and network profile, then the first page loads in under 2 seconds p75, measured and logged.
- Given the feed is re-opened offline, then the last pages show from cache with an offline banner.
- Given a seeker opens the feed, then one `activity_days` row for (user, today, seeker) is upserted (feeds M10; no feed-fetch log, no location).
- Given the same-day rescue rank (computed in `nearby_jobs` from S0), then a test asserts a worker with a rescue flag sees today's jobs ranked first and everyone else sees normal order; the rescue push itself is S5b.
- Given the "Today" filter, then only jobs starting today appear. Pay filter compares the right pay type (per day, per hour, fixed) and the semantics are written in the filter sheet help text.
- Given location permission denied, then I pick an area manually and the feed works.
- Given a private or home-based job, then the card and detail show a distance band (for example "about 4 to 6 km away") and a circle (radius 750 m) in the detail, never the exact pin or address; distance bands are uniform 2 km steps; given business premises, the exact address may show (D12). The feed API response contains no exact coordinates for private jobs (test).
- Given job detail, then it shows description, pay and type, schedule, headcount, spots left, standby places left, employer name and rating ("New" if none) and nothing about phone numbers.
- Given any API response in this slice, then no employer or seeker phone number appears (test).
- Given an empty feed, then the empty state shows no saved-search action (Deferred).
**NOT in slice:** applying (S4), map tab, saved searches, alerts, ratings data (placeholder "New"), same-day rescue push (S5b).

## Slice 4: Apply, accept, backups, worker cancel, un-accept, contact reveal
**Estimate:** 9 to 15 days as originally sized; **under-sized, realistic 13 to 22 days**. **Covers:** F11 to F14, F18, F19, F22, F39, F41, F45 (placement and promotion), F48, D8 window. **Depends on:** S0 to S3 only. Database-first slice; no push, no scheduled jobs. Refresh or polling is fine. Rule for this slice: no AC below depends on `cancel_job` (S5a), block or deletion (S7); where a behaviour is built later, the AC says "tested in S5a/S7" and S4 only tests the condition with fixture rows.
**Stories**
- Apply and withdraw. Employer accepts; extra accepts become backups. Worker taps "Yes, I'm coming". Worker cancels; a backup is promoted. Employer un-accepts. Both sides see contact only while allowed.
**Acceptance: apply**
- Given an Open job with places (or standby places), when I tap Apply and Send, then one Pending application is created. A second application to the same job is impossible (unique constraint).
- Given I withdraw a Pending application, then it leaves the employer list with no penalty and I can re-apply.
- Given the job start has passed, then Apply is disabled.
- Given a pending applicant, the employer sees first name plus initial, reliability band, rating and completed count; no phone, no photo, no raw cancel counts (security M-07).
**Acceptance: accept and backups (D9)**
- Given Needed N = 2 and Backups B = 1, when the employer accepts 3 applicants, then the first 2 are Confirmed, the 3rd is a Backup, and job status is Filled with standby open. A 4th accept is rejected with a clear message. Remaining Pending applicants stay Pending and can be rejected.
- Given two employer devices accept simultaneously at capacity, then exactly the capacity succeeds and no over-booking happens (T1, T2 pass). Given the same seeker is accepted on two overlapping jobs at once, then exactly one succeeds and the other returns SEEKER_UNAVAILABLE, never a raw server error (T6; advisory lock per seeker, retry on deadlock, security M-02).
- Given backups, then they are ordered by acceptance time and see no employer contact, and their status shows "Standby" in My jobs.
- Given a Confirmed worker cancels, then the first backup is promoted automatically inside the same transaction; given no backup, then the job reopens in the feed. Promotion skips a backup who is now double-booked and tries the next. (T3, T4.)
- Given the employer turns backups off for a job, then B = 0 and accepted-over-capacity is blocked.
- Given a held or removed job (`moderation_status` not clear), then accept and contact reveal both fail (security C-02).
**Acceptance: worker cancel (D6)**
- Given a Confirmed worker taps "Cancel my booking" and confirms, then the application becomes cancelled, kind is early if 24 hours or more before start, late if under; the kind is stored permanently and cannot be erased by re-applying (penalty event table); the employer's view updates; contact is revoked at once (except exception B, tested in S5a). Reliability effects are applied in S6; S4 only records the event.
- Given a worker re-applies after a confirmed cancel, then the application succeeds and the earlier cancel is still recorded (the S0 CHECK fix); given a second cancel of the same application, then it is recorded again.
- Given a worker's first cancel in a rolling 30 days, then the event is stored as excused (early or late); a second cancel within 30 days is not excused. Boundary test at day 29 and day 31. (The score effect is S6.)
- Given a worker deletes their account with a Confirmed job inside 24 hours, then that is recorded as a late cancel (enforced and tested in S7).
**Acceptance: "Yes, I'm coming" (D17, SPEC 6.2)**
- Given a worker is accepted as Confirmed, then the booking card shows "Yes, I'm coming" and "Cancel my booking"; a Backup sees neither; given a Backup is promoted, then they see both.
- Given a **new (unverified) employer** and a Confirmed worker who has not tapped Yes, then every contact function call by the employer for that worker returns not-found (test of the function and of every list/detail response: no phone anywhere), and the employer card says "Waiting for [first name] to confirm" with no call action.
- Given the same worker taps "Yes, I'm coming" (RPC `confirm_attendance`), then `confirmed_coming_at` is set once, a second tap is a no-op, and the employer's next contact call returns the worker's number and writes an audit row; the employer sees "Call" and "WhatsApp".
- Given a **trusted (verified) employer**, then the worker's number is returned on acceptance without any tap; tapping Yes only sets `confirmed_coming_at` and changes nothing else.
- Given a worker has not tapped Yes, then the worker already sees the employer's contact from acceptance (only the worker's number is gated).
- Given a Confirmed worker cancels or is un-accepted after tapping Yes, then the employer's contact fetch is denied again (subject to exception B).
- Given the job is accepted when start is less than 28 hours away, then nothing in S4 waits for a "Still coming?" prompt; the Yes button is the only gate (the prompt itself is S5b).
**Acceptance: un-accept (D17, approved)**
- Given the employer un-accepts a Confirmed worker at any time before start, then the worker is released with no reliability event, contact is revoked (except exception B), the un-accept is recorded on the employer record with its hours-before-start and tier (0 at 24h or more, 1 at 8h to under 24h, 2 at 2h to under 8h, 3 under 2h), and the first backup is promoted. Boundary tests at exactly 24h00m, 8h00m, 2h00m with the mocked clock.
- Given the un-accept falls in tier 2 or 3, then S4 records the tier; the compensation amount, posting block, settlement and same-day rescue are built and tested in S5a/S5b.
- Given a worker flagged unconfirmed (flag set by a test fixture in S4; the prompt that sets it is S5b) and a backup exists, then the employer's swap moves the worker to Standby behind existing backups, with no reliability event, no compensation and no employer-record count, and promotes the first backup. Given no backup exists, the swap is not offered.
**Acceptance: contact window (D8, one definition, SPEC 6)**
- Given a Confirmed worker on a clear, non-cancelled job, then each side can fetch the other's phone and WhatsApp only through the contact function (subject to the Yes gate above), until `job.end_at + 48 hours`. Boundary tests at 47h59m59s (visible) and 48h00m01s (denied).
- Given Pending, Rejected, Standby or Withdrawn applications, then phone is never returned (RLS test both directions).
- Given job cancel, worker cancel or un-accept, then the next fetch is denied with a not-found style error. Given a fixture where either user is flagged blocked, suspended or inactive (set directly in the test, because block, ban and deletion are built in S7 and S8), then the same denial holds; the end-to-end versions are tested in S7.
- Given each reveal, then an audit row is written; the employer reveal cap counts distinct seekers per day and alerts when reveals per employer greatly exceed attended slots (security C-02).
- Given the job's exact address (private jobs), then it is returned only by the same contact-gated function to Confirmed workers from acceptance until `job.end_at + 6 hours` (SPEC 6.3 exception A); everyone else gets the circle only (D12, security H-05). Boundary tests at 5h59m59s and 6h00m01s.
- Given an employer or worker performs a main action (decide, view applicants, apply), then an `activity_days` row exists for that user and day (M10).
**Acceptance: approximate location**
- Given a private job, when a non-accepted user calls any API, then the exact coordinates are never in the response; a test scans all list and detail responses.
**Tests required:** T1 to T6 plus T14 on the real database; RLS matrix (positive and negative) for every new table and function; promotion-order test; un-onboarded user denied.
**NOT in slice:** push, the "Still coming?" prompt, scheduled jobs, attendance, ratings, reliability effects, compensation amounts and settlement, same-day rescue, employer job cancel (S5a), block, ban and account deletion (S7, S8).

## Slice 5a: Employer lifecycle, cancel tiers, auto-complete
**Estimate:** 5 to 8 days. **Covers:** F20, F21, F42, F46, un-accept under 24h. **Depends on:** S0 to S4. Time-based work runs from a scheduled database job; no push (S5b delivers notifications; this slice writes the events).
**Acceptance: edit**
- Given a job with applicants, when the employer edits date, time, pay or location, then the edit is a "material edit"; accepted workers must re-confirm; a worker who declines (or does not respond in 12 hours, or before start if sooner) is released with no penalty and the next backup is promoted. Pay reductions and location moves over 2 km after acceptance are blocked. The edit uses a version check; a stale edit returns VERSION_CONFLICT. Reducing Needed below confirmed count is blocked. Availability of accepted workers is re-checked. (Security M-10.)
**Acceptance: cancel with tiers (D15)**
- Given a job cancelled 24 hours or more before start, then nothing is recorded against the employer.
- Given 8 to under 24 hours, then a "late cancel" is logged on the employer record, no compensation.
- Given under 8 hours, then each Confirmed worker is owed 25% of the compensation base (D17: the job's minimum pay; hourly jobs: hourly rate x job hours up to 8), capped at Rs 300; given under 2 hours, then 50% of the same base, same cap. Fixture cases: min pay 600 gives 150 (under 8h) and 300 (under 2h); min pay 2000 gives 300 (cap); hourly 100 x 10 h job gives base 800, 200 and 300 (cap). Backups are not compensated and not penalised, and a job cancel records the backup as employer-cancelled with no event (moved here from S4).
- Given compensation is owed, then the employer sees the amount per worker and the worker sees "Owed, to be paid directly by employer" with an "I received it" tap; the employer cannot post new jobs while any amount is unsettled, with a message naming the amount. Worker "I received it" settles it. Given the worker does not answer for 7 days after the record is created, then a scheduled job auto-settles it (D17), the record shows "auto-settled" and appears in the founder view; the clock-mocked test covers day 6 (unsettled) and day 7 (settled).
- Given compensation is owed, then the employer and that affected worker (only that pair) keep each other's contact through the contact function until the record is settled or 7 days after creation, whichever is first (SPEC 6.3 exception B). Tests: fetch allowed on day 6 after a job cancel that passed the window; denied on day 7; denied right after settlement; Backups and workers who are not owed still denied; a non-compensation cancel still revokes at once.
- Given the employer picks an emergency reason, then the cancel is flagged for founder review and posting is not blocked until reviewed (D17); no compensation is auto-counted until the review decides.
- Given an employer job cancel, then every affected Confirmed worker is flagged for same-day rescue when the cancel is under 24 hours before start (any tier 1 or above); delivery is S5b.
- Given repeat late cancels, then the employer profile band changes (for example 2 late cancels in 30 days shows "Cancels late").
- Given tier boundaries, then tests at exactly 24h00m, 8h00m, 2h00m (inclusive rule written in the test) use a mocked clock.
- Given a cancel, then the accepted period of affected applications is released (no ghost bookings; security H-03).
**Acceptance: un-accept under 24 hours**
- Given the employer un-accepts a Confirmed worker under 24 hours before start, then the tier recorded in S4 now produces the D15 consequence for that worker only: 8h to under 24h logged, under 8h and under 2h compensation per the cancel ACs above (same base, cap, posting block, contact exception B), and the worker is marked for same-day rescue (delivered in S5b). The worker gets no reliability penalty.
- Given a swap of an unconfirmed worker (S4 behaviour, flag set by the S5b prompt), then no compensation and no rescue flag are created.
**Acceptance: attendance and completion**
- Given the job end time has passed, then the employer can mark each Confirmed worker Attended or No-show and the job Completed. Marking before end is denied. Attendance can be corrected for 48 hours. Backups are not marked.
- Given the job has ended and the employer has not marked attendance, then events are written at end +24h and end +48h (reminders sent in S5b).
- Given still unmarked at end +72h (D11), then the job auto-completes, no worker is marked, no reliability effect is applied, no ratings open, and it is excluded from M4 (counts toward M5 as auto-completed).
- Given unused backups at completion, then they are released with no penalty (credit applied in S6).
- Given the scheduler runs, then the clock-mocked tests cover end+24h, +48h, +72h and a job completed one second before +72h.
- Given a completion with one no-show, then it succeeds (database constraint fixed per E-02).
**NOT in slice:** push delivery, rating, paid prompt, reliability formula.

## Slice 5b: Notifications, reminders, still-coming, same-day rescue
**Estimate:** 7 to 11 days as originally sized; **under-sized, realistic 10 to 16 days** (FCM, Edge Function, battery-optimisation onboarding, time-travel tests). **Covers:** F26, F27, F44, D9.4. **Depends on:** S0 to S5a. Needs a Firebase project (free tier, local/test device only; no store accounts, D14).
**Acceptance**
- Given an event (application received, accepted, rejected, promoted from standby, job cancelled, job edited, un-accepted, compensation owed, compensation received), then an in-app notification row exists in the same transaction and a push is sent within 1 minute; tapping opens the right screen.
- Given push permission denied, then the in-app centre still shows everything, with unread count and mark read.
- Given an accepted application and a job starting more than 28 hours after acceptance, then about 28 hours before start the worker gets "Still coming?" (Yes is the same action as "Yes, I'm coming" from S4; Cancel follows the early-cancel rule, since 28 h is outside the 24 h line); a worker who already tapped Yes gets no prompt. Given no answer by the configured flag time, then the worker is flagged unconfirmed and the employer is notified and can swap in the first backup (the swapped-out worker goes to Standby, un-penalised and uncompensated, S4). Given accepted less than 28 hours before start, then no prompt is sent and the worker gets a plain reminder plus the Yes button instead. Given accepted under 3 hours before start, then an immediate reminder is sent instead of the 3-hour one. Given a normal case, then a reminder is sent 3 hours before start. Tests with the mocked clock at acceptance leads of 40 h, 28 h, 27h59m, 12 h and 2 h.
- Given the employer has not marked attendance, then reminders go out at end +24h and +48h only.
- Given any employer job cancel or un-accept under 24 hours before start (D17 trigger), then within 1 minute each affected Confirmed worker gets one push listing open jobs for the same day (same-day rescue, D15), and until the end of that day (IST) those jobs rank first in that worker's feed. If none are open, no push is sent and an in-app note says so. Backups are not sent rescue pushes because they were not booked.
- Given duplicate events, then notifications are deduplicated (idempotent keys); a worker never gets two rescue pushes for one cancel.
- Given the service-only background functions, then each rejects a call without the service secret (security M-01).
- Given push text, then it contains no phone numbers and no exact address.
- Given a second user logs in on the same device, then the previous user's device token no longer receives their pushes.
- Given a test clock, then reminder windows and rescue timing are verified, including the E-03 same-day cases.
**NOT in slice:** rating prompts and "I was paid" prompts (S6), saved-search push (Deferred), email/SMS fallback.

## Slice 6: Payment record, ratings, reliability ladder
**Estimate:** 7 to 11 days as originally sized; **under-sized, realistic 10 to 16 days** (ladder, rating reveal races, dispute and paid flows). **Covers:** F23, F24, F25, F40, D13, D9.5 credit, M-09 dispute flag. **Depends on:** S0 to S5b.
**Acceptance: I was paid (D3), a trust signal only (D17)**
- Given the employer marks a job Completed, then each Attended worker gets a prompt "Did [employer] pay you?" with Yes and Not yet. The screen states that FMW records this but does not verify payment.
- Given the worker taps Yes, then the slot is marked paid-confirmed; given Not yet, then the prompt repeats at +3 days (push from S5b), and the screen offers Report (S7) as the route if still unpaid after the contact window closes. Neither answer, nor silence, changes whether rating is open (see ratings below). The paid answer feeds the employer's paid-confirmed band and M7 only.
- Given an employer profile, then it can show "paid confirmed x of y" (decision: show a simple band, not raw counts).
- Auto-completed jobs have no paid prompt and no ratings (D11).
**Acceptance: ratings (D7)**
- Given an attended slot on a completed job (marked by the employer; not auto-completed), then rating is open immediately after completion, whatever the paid answer is (D17), and both parties can rate once, 1 to 5 stars plus an optional fixed tag, within 7 days of completion. Test: a slot with paid = not answered, paid = not yet and paid = yes can all be rated; a rating at day 7 is accepted and at day 7 plus one second is rejected.
- Given only one side has rated, then the other cannot see it until both submit or 7 days pass. Two simultaneous submissions both reveal (serialised). Third parties can read stars and tag but never who rated or which job (security H-02).
- Given a No-show slot, then no rating is possible for that worker.
- Given ratings exist, then feed cards, detail and applicant list show average and count; with none they show "New". Ratings show from the first rating with the count visible.
- Given a worker disputes a No-show, then a dispute flag is recorded, the penalty is frozen, and it appears in the founder SQL view (the Report entry point itself arrives in S7); an employer who marks many no-shows is flagged in the same view (security M-09).
**Acceptance: reliability (D7, D13)**
- Given scored events (attended, early cancel, late cancel, no-show, backup release credit), then the score uses the weights in app config and the fixture table of golden cases passes (this fixture table is the acceptance test). The fixtures include: a first cancel in 30 days (excused, no effect, early and late), a second cancel within 30 days (counts), and an unconfirmed swap to Standby (no event).
- Given fewer than 3 scored events, then the band is "New" and no restriction applies.
- Given score 0.60 or higher, then no action. Given below 0.60, then the worker sees a warning and employers see a "low reliability" tag. Given below 0.45, then the worker is limited to 1 active booking and cannot apply to jobs starting within 24 hours. Given below 0.30, then applications are paused for 7 days with a visible end date. Boundary tests at 0.60, 0.45, 0.30, and at 2 and 3 events.
- Given events older than 90 days, then they count half. Given a job auto-completed (D11), then no event is written.
- Given an unused backup released at completion, then a small positive credit is applied and no penalty; given the employer cancelled, then backups get nothing negative.
- Given worker cancel kinds (early lower, late higher penalty per config), then S4's recorded events feed the score.
- Given the employer view, then only two labels exist (D17): "New" (under 3 scored events) and "Low reliability" (under 0.60); a worker in good standing shows no label; never raw cancel or no-show counts. No permanent ban comes from score alone.
- Given an employer with unsettled compensation or repeat late cancels, then those show as an employer band ("Cancels late"); employer reliability from ratings only.
**NOT in slice:** appeals workflow, public review text, Report entry point (S7).

## Slice 7: Safety, deletion, store-ready compliance (Android)
**Estimate:** 6 to 9 days. **Covers:** F28, F29, F33 (deletion), Android store compliance features. **Depends on:** S0 to S6. After S7 and S8, outside users are allowed only once the "Before real pilot" section is done.
**Acceptance**
- Given any job or user, when I tap Report and pick a reason (scam, fee asked, inappropriate, underage, unpaid, other), then a report row is stored and I see a confirmation. Report reasons are codes, free text is scrubbed of phone numbers.
- Given 3 distinct reporters with accounts at least 7 days old and a prior accepted application on a job, then it is auto-held pending review; fewer or newer reporters do not hold it; established employers get a founder ping instead of an auto-hold (security M-11).
- Given I block a user, then neither sees the other's jobs, applications or profile; existing applications between us are cancelled; contact is revoked; and every error the blocked party gets is identical to "not found" or "job closed" (security M-04).
- Given I tap Delete account, re-authenticate with a fresh OTP (not just a token timestamp), and confirm, then the account is inaccessible immediately, sessions are revoked, and personal data is purged after the 7-day grace; I can cancel during the grace. A deleted account with a Confirmed job inside 24 hours is recorded as a late cancel; active jobs are cancelled (D15 tiers apply); ratings remain anonymised. A completeness test scans all tables for the user id after purge.
- Given I block a user, or either account is deleted or banned, then the contact function denies the next fetch in both directions, including during exception B (compensation contact is also revoked by block), and a counterparty whose account was deleted returns an error, not nulls (end-to-end versions of the S4 fixture tests).
- Given a banned or deleted phone, then a keyed hash (not the number) is stored so the same number cannot silently re-register with a clean history (security H-07); disclosed in the privacy notice (text work is in Before real pilot).
- Given terms and privacy links, then they open in-app (English; placeholder text until lawyer review).
- Given the underage reason is used, then an admin function (S8 SQL) can quarantine the account, purge photos, and keep a minimal record.
- Given a store review reader, then a demo login (fixed test OTP) exists on a non-production build.
- Given a full policy review, then a security pass of all row-level security, grants and storage rules is done by someone other than the author (agent adversarial review plus founder spot check) and findings are fixed. Milestone gate (see Definition of Done).
**NOT in slice:** appeals, ID verification, iOS review account, public web deletion page (Before real pilot).

## Slice 8: Minimal admin (SQL views, three functions) and metrics
**Estimate:** 3 to 5 days. **Covers:** admin needs for the pilot; replaces F34 to F38 SPA (Deferred). **Depends on:** S0 to S7.
**Acceptance**
- Given the founder opens Supabase Studio, then saved SQL views exist for: held jobs (oldest first), reports queue, employers with unsettled compensation, dispute flags and marking anomalies, emergency-cancel reviews, harvest signature (reveals vs attended), and the pilot metrics M1 to M12 exactly as defined in PRODUCT_SPEC section 10 (formula, denominator, sample size, and an "attendance-dependent" column).
- Given the admin functions (approve job, remove job and verify employer from S2; ban or restore user and flag minor added here), when called by an allow-listed admin, then they work and write an append-only audit entry; a non-admin call fails (test). Ban logs the user out of new sessions and hides their jobs. The founder is the only caller until a named backup exists.
- Given the M10 and M11 views, then M10 reads `activity_days` and M11 reads `assisted_onboarding` (SPEC section 10); no other data source is assumed. If either table is empty the view says "no data", not zero.
- Given each metric view, then it shows its sample size and a "decision-grade yes/no" flag using the minimums in section 10.
- Given a metrics export, then the CSV has no phone numbers.
- Given the data backup procedure, then a documented restore drill is repeated once on the final schema.
**NOT in slice:** the admin web app (now slice SA, v0.6; S8 adds its later screens only if the founder asks), multiple admin roles, support ticketing. Founder named backup is an open decision.

---

## Deferred (with trigger)
See PRODUCT_SPEC section 12. Short list (the admin web app moved to slice SA in v0.6; only its later screens remain deferred: reports, users and bans, bulk actions): seeker map tab, saved searches F15, repost and templates F17, seeker and job photos, dark theme, intro cards, offline write queue, tests T7 to T13 and T15, captcha, share deep link, export-my-data, Malayalam UI, iPhone build, employer invites.

---

## Definition of Done (slice-sized)

**Every slice (solo founder plus agents):**
1. Acceptance criteria demonstrated on the Android emulator, with a short screen recording or test log attached to the slice notes.
2. CI green: unit and widget tests for logic, an integration test for the slice's main flow, database tests (positive and negative) for every new table, grant and function. CI structural checks from S0 pass.
3. An agent code review against a fixed checklist (RPC-only writes, allow-listed inputs, no PII in logs, uniform not-found errors, lock order) with findings fixed or logged. The author-agent is not the reviewer-agent.
4. All strings in ARB files; no hard-coded text; app name from the config token.
5. Accessibility basics: 48dp tap targets, contrast 4.5:1, works at 200% font scale, screen-reader labels.
6. Finish gate (D16): screens reviewed against the design foundation: all states designed (empty, loading, error, offline), spacing and type scale used, nothing that looks like a default template; founder signs off the screens.
7. Crash reporting on; analytics events for the slice's key actions are opt-in only.
8. BACKLOG and DECISIONS changelogs updated; scope changes recorded.

**Milestone gates (not every slice):**
- After S4: walkthrough with 2 to 3 real employers or seekers from Kottayam, founder present, test data, on a physical low-end Android device; time-to-post measured; P0/P1 triaged.
- After S7: independent security pass (agent adversarial review of RLS, grants, storage, auth, plus founder spot check), full end-to-end walkthrough, and the CI structural checks re-run.
- iPhone check: only when the iPhone track starts (after S6 and an Apple account exists).

---

## Before real pilot (deferred per D14)

Nothing below blocks building S0 to S8 locally. All of it blocks the first real outside user. Lead times are estimates to verify; start the long ones about 6 to 8 weeks before the planned pilot date, not at it. Owner is the founder unless stated.

| Item | Why | Lead time (estimate, verify) | Start when |
|---|---|---|---|
| Legal entity decision and registration (proprietorship, LLP or private limited) | Counterparty for terms, SMS registration, organisation store accounts, grievance officer | 1 to 4 weeks | Pilot date set, minus 8 weeks |
| SMS provider and DLT registration (entity, sender header, OTP template). Template wording contains the brand, so the name must be final; Android SMS autofill hash changes by signing key. Line up a second provider | Real OTP login | Days to several weeks; start before the pilot | Pilot minus 6 to 8 weeks, after entity |
| Replace fixed test OTP with real provider, test on real phones; keep a test number for store reviewers | Go-live | 2 to 3 days | After DLT approval |
| Lawyer review of terms and privacy policy; DPDP notice and consent, a Malayalam rendering of the notice (static document, not app UI), grievance officer named, IT Rules takedown timers, retention periods, "matching platform, not employer; pay settled directly" wording, minors and age gate wording, any registration question for placing casual workers | Terms shown in S1 are placeholders | 2 to 4 weeks | Pilot minus 6 weeks |
| Google Play developer account (organisation needs a D-U-N-S number; personal accounts may need a closed test with a minimum number of testers for 14 days before production, verify current rule), data safety form, content rating, privacy policy URL, listing, screenshots (English) | Android release | 3 to 4 weeks including review | Pilot minus 6 weeks; start the closed-test clock with an S5 or later build |
| Public web page for account deletion and privacy policy hosting (a domain) | Play requirement | 1 to 3 days after domain | With Play listing |
| Apple Developer account, cloud Mac CI (for example Codemagic), APNs key in Firebase, TestFlight, real iPhone, review demo account, UGC rules | iPhone release (D16: after Android) | 2 to 4 weeks | After Android works |
| Production Supabase project, automated daily backups with 14-day retention and deletion-ledger replay on restore, point-in-time recovery decision, uptime alert, crash reporting dashboard | Real data | 2 to 4 days | Pilot minus 3 weeks |
| Monthly cost sheet (SMS at about Rs 0.15 to 0.25 per OTP, database plan, domain, map provider if billed) and budget alerts | No budget exists | 1 day | With provider quotes |
| Production map tile source and key for the employer pin picker (OSM public tiles are for development only). Package approval is gate G2 (S1 step 6); this row is the production provider choice, key and usage-limit check | S1 pin picker in production | 1 day | Pilot minus 3 weeks |
| **Admin site hosting protection (G22):** the admin site is never reachable by the open internet. Either an access gateway in front of the static host (identity login restricted to named admin emails) or an IP allow-list at the host or CDN; or no public hosting at all (run `npm run preview` on the founder's laptop against the hosted project). TLS with HSTS on the admin host; the strict CSP headers file deployed and checked | The admin site can approve posts and reveal phones; a password plus TOTP alone should not be the only barrier on the open internet | 1 to 2 days (plus a domain if hosted) | Pilot minus 3 weeks |
| **Hosted Auth settings for admins:** TOTP MFA on, email sign-up off, redirect URL list holds only the admin origin, sign-in and MFA rate limits set, session inactivity and time-box if the plan supports them (verify), settings recorded with a screenshot or export | Local config is not proof of the hosted setup (SA-26) | 0.5 day | Pilot minus 3 weeks |
| **Production admin accounts:** founder creates the admin user, enrols TOTP immediately with a second authenticator, then adds the `admin_roles` row; recovery procedure tested once (SA-11) | Real `aal2` sign-in replaces the Studio snippet (G18, superseded) | 0.5 day | Pilot minus 3 weeks, with L5 |
| **Adversarial security pass of the deployed admin site** (non-author agent, plus founder spot check): CSP in production, no third-party requests, no service key, `npm audit`, `aal2` and fresh-TOTP bypass attempts | Milestone gate M2 covers the app; the admin site needs its own pass | 1 to 2 days | After SA, repeated on the deployed copy |
| **Auth log and admin-identity retention:** who may read Auth logs, retention for `auth.audit_log_entries` that now hold admin emails and IPs (PII_SECURITY_NOTES F-02) | Admin emails are personal data | 0.5 day | With L5 |
| **Captcha decision for the admin password path (ARCHITECTURE 3.11):** captcha needs a third-party script, which SA forbids; confirm that the gateway or IP allow-list plus Auth rate limits replaces it, and update ARCHITECTURE 3.11 | Avoid a silent contradiction | 0.25 day | With G22 |
| Named backup admin and support hours (suggest 9am to 9pm IST), WhatsApp support number | Single-person operations | 1 day | Pilot minus 2 weeks (gate G3) |
| Employer supply: list of 40+ businesses, sign 20 to 30, field onboarding (2 weeks), 30 to 50 real seed jobs, employer first-post sessions | Cold start | 2 to 3 weeks of founder time | Pilot minus 3 weeks |
| Seeker supply: 200 seekers registered before launch day through colleges, ITIs, polytechnics, WhatsApp groups | Cold start | 2 to 3 weeks | Pilot minus 3 weeks |
| Launch-week targets: 200 seekers registered, 30 jobs live, 5 applications per job in week 1 (M12) | Replaces "density review" | n/a | Set at launch |
| Weekly metrics review against PRODUCT_SPEC section 10; go/no-go for expansion after 8 weeks using the decision rule for small samples | Learning | Weekly | Launch |

Gate: pilot date is set only when S7 and S8 are done, the entity, DLT and lawyer review items are complete or on a dated path, and the data backup drill has passed.

---

## Founder gates (one page)

The points where the founder must decide or approve. Nothing here is a surprise: each has a default, a trigger and what stops if it is missed. Closed by DECISIONS.md (D1 to D22) and not repeated: un-accept rules, backups default, rating gate, photos, lead times, compensation base, labels, verified-employer approach, PII decisions (D22: household label, sealed address, 7-day address deletion, categories as skills, no employer browsing).

**A. Decisions (needed before the named slice starts)**

| Gate | Decision | Recommendation or default | Before | If missed |
|---|---|---|---|---|
| G1 | Approve this v0.3 spec and backlog as the baseline | Approve | S0 | S0 starts on unreconciled docs |
| G2 | Map for the employer pin picker (S1 step 6). Approve the packages `flutter_map` and `latlong2` | OpenStreetMap data via `flutter_map`; pin only, no address search. Development uses OSM public tiles (development only: low volume, attribution, identifying user agent). A production tile provider and key are chosen at "Before real pilot", not now. Free, no billing account, no Google key coupling | S1 step 6 only (steps 1 to 5 do not wait) | Pin picker waits; employer profile saves with "Pin not set". DONE and approved 2026-11-23, no longer blocks S2 |
| G12 | Approve the S1 sign-up and switch design: two role cards, plain top-bar label, switch only in Me, first-switch setup fields (hire: business name, type, address text, pin; work: skills, area, radius) | As written in S1 | S1 start | Agent builds the defaults |
| G13 | Slice 1 finish gate F1 (see B) and the Crashlytics/Firebase project (D20) timing: with push, not in S1 | Defer Firebase to S5b or earlier if the founder wants crash reports on device sooner | S5b | Local crash logger stays |
| G3 | Named backup admin and support hours | One named person; 9am to 9pm IST | Real pilot | No cover for the single point of failure |
| G4 | Reliability weights and ladder fixture table | Approve ARCH weights and fixtures | S6 | Ladder tests have no oracle |
| G5 | Emergency cancel reason list | Illness, accident, bereavement, venue unavailable, other | S5a | Emergency flag cannot be built |
| G6 | Cancel cap and tier percentages as config | 25%, 50%, Rs 300 (D15, D17) | S5a | Already decided; only confirm config |
| G7 | Fixed pay only (one amount, no range), no employer invites, 10 km default radius, minimum pay warning Rs 60/hr or Rs 400/day (a warning and a founder flag, never a block) | Defaults stand; S2 builds them (S2-50, S2-51) | Now | Defaults apply |
| G14 | S2: category list for jobs and seeker skills (same 11 slugs, PRODUCT_SPEC section 7) | Keep as seeded | S2 step 5 (form) | Seeded list is used |
| G15 | S2: largest team a new employer can request (D17: Needed plus Backups at most 5, at most 24 hours) | Keep | S2 | D17 values stand |
| G16 | S2: pay guard rails: soft "check the amount" above Rs 400/hr or Rs 2 000/day, hard stop above Rs 50 000 | As written | S2 step 2 | Defaults apply |
| G17 | S2: pull "Cancel post" (post with no confirmed worker, existing `cancel_job`) forward from S5a | Yes (about half a day) | S2 step 6 | Cut; the founder removes mistaken posts with `admin_remove_job` |
| G18 | **SUPERSEDED by D23 (2026-11-23).** Was: Studio SQL editor with a claims snippet. Now: the admin website (slice SA); the Studio runbook (S2 step 3) is only the fallback until SA passes its gate | n/a | n/a | Fallback runbook stays |
| G19 | S2: wording and promise for held and removed posts ("usually within a day", generic removal message, no reason shown) | As written; change the promise to real hours before the pilot | S2 step 6 | Defaults apply |
| G20 | SA: install the Frontend Developer agent (not installed today); the Application Security Engineer (installed) does the review | Install | SA step 4 (scaffold) | Site cannot be built by an agent with the right skills; steps 0 to 3 (spike, backend, script) still proceed |
| G21 | SA: approve npm packages before any download. Runtime: `@supabase/supabase-js` (Auth, MFA, RPC; brings its `@supabase/*` sub-packages). Dev only: `typescript`, `vite`, `vitest`, `@playwright/test` (with G23). No UI framework, no TOTP or QR package, no web fonts. Exact pins, lockfile, `ignore-scripts` | As listed | SA step 4 | Nothing is installed; SA waits |
| G22 | SA: hosting protection (access gateway or IP allow-list, or no public hosting until a second moderator exists) | Gateway, or laptop-only preview | Pilot minus 3 weeks (not needed locally) | Admin site stays local-only; pilot blocked on the "Before real pilot" row |
| G23 | SA: approve Playwright (browser UI tests, dev dependency, downloads a test Chromium) | Approve | SA step 10 (tests are written alongside from step 5) | Browser criteria become manual recordings (about 0.5 day net extra) |
| G24 | SA: session rules: idle sign-out 15 min, absolute 8 h, fresh TOTP within 5 min for verify, approve, remove, reveal and category hide | As written | SA step 5 | Defaults apply |
| G25 | SA: who is an admin in v1 (founder only) and when a named backup or moderator role is added (links to G3) | Founder only | Real pilot | Single point of failure remains |
| G8 | App name final enough for DLT and stores | "Find My Work" (D10) | Pilot minus 8 weeks | DLT template and store listing delayed |
| G9 | Entity type | See "Before real pilot" | Pilot minus 8 weeks | SMS, stores and legal delayed |
| G10 | Malayalam privacy notice | Ask counsel, prepare static notice | Pilot minus 6 weeks | Legal review incomplete |
| G11 | Open product assumptions in SPEC 13 (items 8 and 9: employer number on acceptance; auto-settle by silence) | Defaults as written | S4 / S5a | Defaults apply |

**B. Approvals (the founder is the gate, per D16 and the milestone rules)**

| Gate | Approval | When |
|---|---|---|
| F0 | Design foundation finish gate: theme tokens, type scale, components, "not generic" checklist | End of S0 |
| F1 to F7 | (F1 is the slice 1 finish gate, not feature F1.) Slice finish gate: every screen of S1, S2, S3, S4, S5a/S5b, S6 and S7 reviewed with all states (empty, loading, error, offline) at 1.0x and 1.3x font scale; sign-off recorded in the slice notes | End of each slice (D16) |
| F8 | Admin site finish gate (slice SA): founder walks the site (sign-in with TOTP, verify, approve, remove, categories, audit, metrics), sees the security criteria SA-04, 08, 20, 21, 22, 41 demonstrated, and accepts the screens at 1280 and 768 px | End of SA |
| M1 | Milestone walkthrough after S4: 2 to 3 real people from Kottayam, founder present, physical low-end phone | After S4 |
| M2 | Milestone security pass after S7: findings fixed or accepted by the founder, spot check done | After S7 |
| O1 | Founder verifies each of the first 20 to 30 employers in person and runs `admin_verify_employer`; approves or removes each held post (from S2). Exact steps: from slice SA, the admin website (`docs/ADMIN_SITE_RUNBOOK.md`); until it passes F8 the fallback is Slice 2 "Founder procedure" and `docs/ADMIN_RUNBOOK.md` (Studio saved queries plus one audited function call per action) | Ongoing from S2, daily in pilot |
| O2 | Founder reviews emergency-cancel flags, dispute flags and auto-settled compensation records (from S5a, S6) | Weekly in pilot |

**C. Store, legal and launch gates (deferred per D14; each blocks the first real outside user)**

| Gate | Approval | Lead time to start early |
|---|---|---|
| L1 | Entity registered | 1 to 4 weeks |
| L2 | DLT registration and OTP template approved | Start 6 to 8 weeks before the pilot |
| L3 | Lawyer sign-off on terms and privacy notice | 2 to 4 weeks |
| L4 | Google Play account, data safety form, closed-test clock started | 3 to 4 weeks |
| L5 | Production Supabase, backups with restore drill passed | 2 to 4 days |
| L6 | Pilot date set (only after S7, S8, L1 to L3 and L5) | n/a |
| L7 | iPhone track start (Apple account, cloud Mac) | After Android is stable |

Estimate checkpoint: after S1 and S2 the founder reviews actual velocity against the 90 to 140 day range and re-publishes it.
