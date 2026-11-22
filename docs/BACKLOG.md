# Stage 1 Backlog: Find My Work (FMW), Kottayam Pilot

Version 0.4. Founder gates: see the section "Founder gates" near the end. Source: PRODUCT_SPEC.md v0.4 and DECISIONS.md (D1 to D20, authoritative; D19 and D20 are new since v0.3). Numeric values come from the ARCHITECTURE.md "Canonical parameters" table. Phase per D14: build and test locally (local Supabase, Android emulator, fixed test OTP). Android first, iPhone after (D16).

## Changelog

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
| S2 | Employer posts a job (incl. two founder admin functions) | 4 to 7 |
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

### Steps (build and demo in this order; 1 to 5 are the slice's core, 6 can slip without blocking S2 planning but S2 cannot start without it)
1. Welcome, phone, OTP (screens, resend timer, errors).
2. Age and DOB, terms and privacy consent.
3. Role cards and the profile for the chosen space; Home with the plain label.
4. Logout and login for an existing user; last-space routing; resume of unfinished setup.
5. Me tab switch and first-switch setup.
6. **Employer pin picker (separable, needs gate G2 package approval).** Until it lands, the employer profile in step 3 and 5 saves business name, type and address text, and the pin is shown as "Pin not set". S2 (posting) does not start until step 6 is done.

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
**Estimate:** 4 to 7 days. **Covers:** F16, F30, F31, F32, approximate location data, and the founder's two audited admin functions (`admin_verify_employer`, `admin_approve_job`/`admin_remove_job`). **Depends on:** S0, S1 including step 6 (employer pin). A user posts from the Hiring space (D19); a worker who first switches to Hiring goes through the S1 setup, then is a new employer.
**Acceptance**
- Given an onboarded employer, when I submit title, category, pay amount and type, date, start and end, pin, Needed (N) and optional Backups (B), then the job is saved Open (or Held, see below) and shown under "My posts". Backups default (D17): B = 1 only when N is 3 or more and N + B fits the employer's cap, else 0; visible on the form and can be turned off (D9.7). Test cases: new employer N=2 gives B=0; N=3 gives B=1; N=4 gives B=1; N=5 gives B=0 (cap 5 in total); trusted employer N=5 gives B=1.
- Given end before start, start less than 120 minutes ahead (new employer) or less than 60 minutes ahead (trusted employer), or start more than 60 days ahead, then I see a field error and nothing is saved. Boundary tests at 119/120 minutes (new) and 59/60 minutes (trusted).
- Given a new employer, then limits come from one config table: 2 posts per day for new, 5 per day normal, at most 3 active jobs, Needed plus Backups at most 5 in total and duration at most 24 hours for new employers. The 3rd post in a day for a new employer is rejected with a clear message. Given N + B above the cap, then the error names the cap.
- Given a post contains blocked keywords (registration fee, deposit, adult, a phone number, a URL, Manglish or Malayalam equivalents), then status is Held, the employer sees "under review, usually within a day", and seekers cannot see it. The rejection path returns a result, it does not raise an error, so the attempt is rate-counted (security M-03).
- Given a first job from an unverified employer, then it is always Held for review (D17); given a verified employer, then it goes Open directly. There is no separate skip flag: "verified" is the only switch.
- Given the founder calls `admin_verify_employer(employer_id, assisted_onboarding, note)` in Supabase Studio, then the employer becomes verified (trusted lead time, number-on-acceptance, no first-post review), `assisted_onboarding` is stored (feeds M11), and an append-only audit row records who, when and why. Given any non-admin caller, then it fails (pgTAP). This is how the first 20 to 30 employers are created before S8.
- Given a Held job, then the founder can call `admin_approve_job(job_id)` or `admin_remove_job(job_id, reason)` from Studio; each writes an audit row; a non-admin call fails; approving makes the job visible to seekers. The held queue is a saved Studio query in S2 (S8 adds the polished view).
- Given an employer posts, then one `activity_days` row for (user, today, employer) is upserted (feeds M10; no content stored).
- Given the app calls post_job with extra keys (status, moderation_status, counters, employer_id), then they are ignored or rejected with UNKNOWN_FIELD and the job is created for the caller only (security H-08, pgTAP test).
- Given pay below Rs 60 per hour or Rs 400 per day, then a warning (not a block) shows and a flag is stored on the job for the founder queue.
- Given the job minimum pay field, then it is stored as the compensation base (S5a); for hourly jobs the base is the hourly rate x job hours up to 8.
- Given any job form, then there is no photo field (none in the pilot, D17).
- Given business type is private or home-based, then the exact pin is stored privately, and the job gets a fixed offset circle centre stored once (never recomputed per request). Given business premises, then the exact address may be public (D12). Employer address text is not readable by other users through direct table access.
- Given Backups B is above 0 or N is above 1, then the form explains standby in one sentence.
- Post form works at 200% font scale and on the reference device with p95 frame time under 32 ms.
- Median time to post for 5 first-time employers is measured in the S4 milestone walkthrough (target under 90 seconds; fix if over 3 minutes).
**NOT in slice:** edit/cancel (S5a), repost and templates (Deferred), photos (Deferred), applicants (S4), push (S5b).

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
**NOT in slice:** admin web app, multiple admin roles, support ticketing. Founder named backup is an open decision.

---

## Deferred (with trigger)
See PRODUCT_SPEC section 12. Short list: admin web app, seeker map tab, saved searches F15, repost and templates F17, seeker and job photos, dark theme, intro cards, offline write queue, tests T7 to T13 and T15, captcha, share deep link, export-my-data, Malayalam UI, iPhone build, employer invites.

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
| Named backup admin and support hours (suggest 9am to 9pm IST), WhatsApp support number | Single-person operations | 1 day | Pilot minus 2 weeks (gate G3) |
| Employer supply: list of 40+ businesses, sign 20 to 30, field onboarding (2 weeks), 30 to 50 real seed jobs, employer first-post sessions | Cold start | 2 to 3 weeks of founder time | Pilot minus 3 weeks |
| Seeker supply: 200 seekers registered before launch day through colleges, ITIs, polytechnics, WhatsApp groups | Cold start | 2 to 3 weeks | Pilot minus 3 weeks |
| Launch-week targets: 200 seekers registered, 30 jobs live, 5 applications per job in week 1 (M12) | Replaces "density review" | n/a | Set at launch |
| Weekly metrics review against PRODUCT_SPEC section 10; go/no-go for expansion after 8 weeks using the decision rule for small samples | Learning | Weekly | Launch |

Gate: pilot date is set only when S7 and S8 are done, the entity, DLT and lawyer review items are complete or on a dated path, and the data backup drill has passed.

---

## Founder gates (one page)

The points where the founder must decide or approve. Nothing here is a surprise: each has a default, a trigger and what stops if it is missed. Closed by DECISIONS.md (D1 to D17) and not repeated: un-accept rules, backups default, rating gate, photos, lead times, compensation base, labels, verified-employer approach.

**A. Decisions (needed before the named slice starts)**

| Gate | Decision | Recommendation or default | Before | If missed |
|---|---|---|---|---|
| G1 | Approve this v0.3 spec and backlog as the baseline | Approve | S0 | S0 starts on unreconciled docs |
| G2 | Map for the employer pin picker (S1 step 6). Approve the packages `flutter_map` and `latlong2` | OpenStreetMap data via `flutter_map`; pin only, no address search. Development uses OSM public tiles (development only: low volume, attribution, identifying user agent). A production tile provider and key are chosen at "Before real pilot", not now. Free, no billing account, no Google key coupling | S1 step 6 only (steps 1 to 5 do not wait) | Pin picker waits; employer profile saves with "Pin not set"; S2 cannot start |
| G12 | Approve the S1 sign-up and switch design: two role cards, plain top-bar label, switch only in Me, first-switch setup fields (hire: business name, type, address text, pin; work: skills, area, radius) | As written in S1 | S1 start | Agent builds the defaults |
| G13 | Slice 1 finish gate F1 (see B) and the Crashlytics/Firebase project (D20) timing: with push, not in S1 | Defer Firebase to S5b or earlier if the founder wants crash reports on device sooner | S5b | Local crash logger stays |
| G3 | Named backup admin and support hours | One named person; 9am to 9pm IST | Real pilot | No cover for the single point of failure |
| G4 | Reliability weights and ladder fixture table | Approve ARCH weights and fixtures | S6 | Ladder tests have no oracle |
| G5 | Emergency cancel reason list | Illness, accident, bereavement, venue unavailable, other | S5a | Emergency flag cannot be built |
| G6 | Cancel cap and tier percentages as config | 25%, 50%, Rs 300 (D15, D17) | S5a | Already decided; only confirm config |
| G7 | Fixed pay only, no employer invites, 10 km default radius, minimum pay warning Rs 60/hr or Rs 400/day | Defaults stand | Now | Defaults apply |
| G8 | App name final enough for DLT and stores | "Find My Work" (D10) | Pilot minus 8 weeks | DLT template and store listing delayed |
| G9 | Entity type | See "Before real pilot" | Pilot minus 8 weeks | SMS, stores and legal delayed |
| G10 | Malayalam privacy notice | Ask counsel, prepare static notice | Pilot minus 6 weeks | Legal review incomplete |
| G11 | Open product assumptions in SPEC 13 (items 8 and 9: employer number on acceptance; auto-settle by silence) | Defaults as written | S4 / S5a | Defaults apply |

**B. Approvals (the founder is the gate, per D16 and the milestone rules)**

| Gate | Approval | When |
|---|---|---|
| F0 | Design foundation finish gate: theme tokens, type scale, components, "not generic" checklist | End of S0 |
| F1 to F7 | (F1 is the slice 1 finish gate, not feature F1.) Slice finish gate: every screen of S1, S2, S3, S4, S5a/S5b, S6 and S7 reviewed with all states (empty, loading, error, offline) at 1.0x and 1.3x font scale; sign-off recorded in the slice notes | End of each slice (D16) |
| M1 | Milestone walkthrough after S4: 2 to 3 real people from Kottayam, founder present, physical low-end phone | After S4 |
| M2 | Milestone security pass after S7: findings fixed or accepted by the founder, spot check done | After S7 |
| O1 | Founder verifies each of the first 20 to 30 employers in person and runs `admin_verify_employer`; approves or removes each held post (from S2) | Ongoing from S2, daily in pilot |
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
