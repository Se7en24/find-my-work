# Project status (2026-11-23)

**Find My Work (FMW)**: free hyperlocal micro-job app, Kottayam pilot. Flutter (Android first) + Supabase (local Docker). Decisions: docs/DECISIONS.md (D1 to D22). Commands: docs/COMMANDS.md. Private repo: github.com/Se7en24/find-my-work.

## STATE 2026-12-27, slice 8 (newest)
- **Slice 8 built locally (D35, docs/SLICE8_PLAN.md), the last numbered slice:** metrics page, watch lists (unsettled compensation, number harvest warning), deletion replay after a restore, drill on the final schema (docs/BACKUP_RESTORE.md).
- **Account deletion web page built (L-6):** website/delete-account/, admin "Delete on request", release check scripts/ci/check_site_ready.js (fails until a team email is set and the wording is final).
- **Low security findings fixed (D36):** L-2 to L-5, L-7 and L-8 (migration 20261229000100_low_fixes.sql, pgTAP suite 350, app log-out cleanup). Accepted limits are listed in D36 item 8.
- **Open:** scheduled off-site export of the deletion list at hosting time; slice 5b-2 (Firebase push); Storage API photo removal before photos are switched on; founder to-dos below.
- PR 1 (slices 2 to 7) is open and not merged; slice 8 is not pushed.

## STATE 2026-12-27 (older)
- **Slice 7 complete locally, including fixes from the final security review (D34):** round 2 app 788d8e5; review docs/handoff/security_review_slice7_final.md; fixes 513c58a, 65bf48a, 9eb0830 plus the admin screens. Verified by the main session: pgTAP 31/3364, API and concurrency clean, gates clean, app 1191 tests, admin clean-database Playwright 74/74 and 71 unit.
- **Founder to do:** create release signing key (docs/RELEASE_SIGNING.md); check help numbers 112/181/1098/1930; final legal text; hosting settings in D34 item 10; team phone number; read new wording.
- **Open:** low findings L-2 to L-8 (L-6 web deletion page needed before Play launch); E15 report link needs worker_id on my_compensation; slice 8 (admin metrics, backup drill, not planned); slice 5b-2 (Firebase).
- Pushed to GitHub up to e5b2ac9; later commits local.

## STATE 2026-12-21 (older)
- **Slice 6 round 2 and slice 7 round 1 done and verified by the main session, local (D32, D33 incl. item 9):** 6r2 app edb8304; 7r1 backend 8c49245 plus security fixes 95abaee (pgTAP 28/3144); 7r1 admin 68d4f42 (clean-database Playwright 71/71, 69 unit); 7r2 backend 153ec54 (delete account + purge + registry gate, under-18, party ids, safety help line, reviewer seed script; pgTAP 29/3254, API 931, concurrency clean, gates clean); 7r1 app f18a0e6 (analyze clean, 1140 tests, manifest PASS, 23 screenshots docs/screens/slice7/).
- **Next:** 7r2 app screens (delete account, safety help line, terms rows, under-18 copy), add worker_id to my_compensation for the E15 report link, soften block sheet line about phone numbers, final security pass (Application Security Engineer), then slice 8 (admin metrics, backup drill; not yet planned). Reviewer seed script not run anywhere. Safety help numbers unverified (founder must check).
- Pushed to GitHub up to 6e627e3; later commits local.

## STATE 2026-12-20 (older)
- **Slice 6 round 1 (D32) complete and verified by the main session, local:** backend 51e93b7 (26 pgTAP suites / 2874, API 827, concurrency incl. T8, gates), admin disputes f1fbecf (clean-database Playwright 64/64, 65 unit), app (analyze clean, 1032 tests, release manifest PASS, 28 screenshots docs/screens/slice6/, note docs/handoff/slice6_mobile_builder.md). Paid record, ratings, disputes + admin resolve, Your ratings, Alerts rows.
- **Round 2 not started (needs founder go-ahead):** reliability steps screen (get_my_standing), apply limits and blocked_reason, "Cancels late" for unsettled compensation, backup credit, employer paid band, pending_ratings use.
- Known gaps: other side's stars only in "Your ratings"; rating 1-of-2 run and offline copy not seen on emulator; no TalkBack walk; dispute-resolved alert is row only (one-line change to push).
- Pushed to GitHub up to cf16208; later commits local.

## STATE 2026-12-17 (older)
- **Slice 5b-1 follow-up done and verified (local):** backend 1c62d5a (25 pgTAP suites / 2736, API 786, concurrency clean, gates clean): alert rows carry job_title/start_at/amount_inr, flag_at, remind_worker, hide_rescue, employer_waiting rows. App: analyze clean, 951 tests, release manifest PASS, screenshots 20-27 in docs/screens/slice5b/.
- Remaining gap: E08 has no "prompt sent" flag, so Remind shows for every booked worker who has not said yes (server answers INVALID_STATE before the prompt). No TalkBack walk.
- **Slice 5b-1 is complete.** Next: 5b-2 (Firebase real push; founder creates free Firebase project, tell us the test phone), or slice 6 ratings/reliability, slice 7 safety, round 2 job editing (needs go-ahead).
- Pushed to GitHub up to b106478; later commits local.

## STATE 2026-12-15 (older)
- **Slice 5b-1 (D31) built and verified by the main session, local, not pushed:** backend e1e0953 (24 pgTAP suites / 2684, API 775, concurrency T1-T7, gates), app (analyze clean, 930 tests, release manifest PASS, 19 screenshots docs/screens/slice5b/, note docs/handoff/slice5b_mobile_builder.md). Alerts tab both roles, Still coming? sheet, rescue strip/note, permission sheets behind a fake PushGateway, settings, battery guide. No Firebase/packages yet.
- Follow-ups needed (small backend round): add job_title, start_at (and amount for money rows) to list_notifications payload; send flag_at with the application; employer Remind call; rescue Hide on server; waiting/re-check-started row writers. Also TalkBack walk on a real phone.
- 5b-2 (later): Firebase project (founder creates, free), firebase_core/messaging/flutter_local_notifications, real-phone delivery, brand-specific battery steps (tell us the test phone).
- Not pushed since 4bc4f89. Founder owes: team phone number for "Call us".

## STATE 2026-12-13 (older)
- **Employer approval gate (D30) complete and verified by the main session, local only, not pushed:** backend eee4932 (pgTAP 22 suites / 2488, API 714, concurrency, gates), admin screens (clean-database full Playwright 57/57, 62 unit), app screens (analyze clean, 820 tests, release manifest PASS, 30 screenshots docs/screens/approval/, note docs/handoff/employer_approval_mobile.md).
- Also done: admin compensation screen, was_booked flag (worker sees booked vs backup on early-cancelled jobs), slice 5a review-scope money bug fix.
- Known limits: draft file lives in app code cache (cleared on app update); no real "Call us" number yet; final-refusal card and worker view during a re-check not captured; job-edit place lock waits for round 2.
- Gate is ON in the local database (migration 20261202000900). Founder owes: team phone number.
- Next options: slice 5b notifications (needed before real workers), slice 6 ratings, slice 7 safety, round 2 job editing (needs go-ahead). Portfolio notes: docs/portfolio/case_study_and_interview_prep.md.

## PAUSED 2026-12-12 (older)
- App approval screens: re-checked by main session (analyze clean, 820 tests). Emulator walk and screenshots (docs/screens/approval/) still TODO; needs the gate on and a way to approve/reject/pause (admin RPCs).
- Admin approval screens: builder fixed the 4 browser-test failures (list redraw bug, fixtures, races) and reports 57/57 on a used database. My clean-database full run (reset, then full Playwright, ~15 min) was STOPPED before finishing: re-run it first, then commit as verified.
- Resume order: dev_up.ps1, db_reset_local.ps1, admin full Playwright, then app emulator walk (one at a time, shared database), commit, ask before pushing.
- Founder questions answered this session: viability/monetization discussed (employers-pay later, free until the pilot proves use; costs table given). Validate demand with 15-20 local employers/workers before spending on legal/registration.

## EARLIER PAUSE 2026-12-10
Done, verified and committed: slice 5a (admin compensation screen f805c7c), D30 plans, approval gate backend + was_booked + review-scope fix (eee4932: pgTAP 22 suites / 2488, API 714, concurrency quick, gates).
Saved as WIP commits, NOT verified by the main session:
1. App approval screens: builder finished and reports analyze clean, 820 tests. TODO: re-run analyze/test and release manifest check; emulator walk and screenshots docs/screens/approval/ (builder needs gate on and a way to approve/reject/pause/set team number); handoff note check.
2. Admin approval screens: builder STOPPED mid-run. Typecheck clean, 62 unit tests pass, screenshots in docs/screens/admin-approval/. TODO: full Playwright suite (was still running when stopped), README/HANDOFF finish, review.
Order on resume: dev_up.ps1, db_reset_local.ps1, verify admin (full Playwright), then app walk (shared database, so one at a time), commit, ask before pushing.
Founder still owes: team phone number for "Call us". Not approved: job editing (round 2), slice 5b notifications.

## STATE 2026-12-09
- **Slice 5a round 1 built and verified locally, not pushed.** Backend e4f84c3 (20 pgTAP suites / 2387 tests, API 72+116+144+120+133+92, concurrency clean). App: flutter analyze clean, 750 Flutter tests, release manifest PASS, 33 screenshots in docs/screens/slice5a/, handoff docs/handoff/slice5a_mobile_builder.md.
- Built: employer cancel with exact amounts, remove at all tiers, owed list "I paid", posting-blocked screen, attendance Came/No-show + complete, Done bucket; worker owed card "I received it", cancelled/removed views, "Cancels late" pill.
- Gaps: my_applications cannot tell booked worker from backup on early cancel (needs a was_booked flag); E07 started line uses phone clock; no tier 0/1/3 screenshots; no push yet (slice 5b).
- Not built: job editing (round 2, needs founder go-ahead), admin site screen for compensation issues, push, ratings, safety slice.
- Website: public site built, temporary Vercel deploy (noindex); needs real-phone/Safari test, privacy and deletion pages.

## SAVED TO GITHUB 2026-12-08
- Branch docs/slice2-admin-site-plans pushed to GitHub (no PR, main untouched).
- Complete and verified: slices 0 to 4, admin website v1 + admin backend 2, cancel reasons (backend, app, admin screen).
- Safety follow-up phone reveal COMPLETE and verified (f2412bb backend: 19 pgTAP suites / 2178 tests, API 72+116+144+120+133; admin site: 52 unit, 38 Playwright). Admin-only, unsafe/emergency rows, fresh code, audited, 30 a day.
- How to open everything: docs/COMMANDS.md Quick start.
- NEXT: slice 5a (employer lifecycle, cancel tiers, auto-complete).
- Small open items: admin Metrics screen and category note out of date; audit log shows raw codes for category actions; no audited reveal of a verified employer number for safety.

## STATE 2026-12-08 (detail)
- **Slice 4 built and verified by the main session:** backend 6dc6cb5 (17 pgTAP suites / 2056 tests, API 72+116+126+120+109, concurrency quick clean, gates clean after db reset) and app (analyze clean, 593 Flutter tests, url_launcher 6.3.3, emulator run of both sides, 23 screenshots in docs/screens/slice4/, handoff docs/handoff/slice4_mobile_builder.md). Pending founder review of screens.
- **Cancel reasons are now saved and reviewable** (b634059 backend: 18 pgTAP suites / 2135 tests, API 72+116+138+120+124; 4ba43fc app: 599 Flutter tests; admin site screen: typecheck, 50 unit, 35 Playwright). Admin-only, 180-day retention.
- **OPEN (founder decision, before pilot):** no audited way to get a worker phone number for a safety follow-up. Also: privacy notice must mention the 180 days; check hosted API logs do not record the reason.
- Admin site: Metrics screen and category-order note are out of date (server functions now exist).
- Other gaps: server cannot distinguish left-standby / cancelled / withdrew; no batch waiting count for My Posts (one call per live post every 60 s); employer call-until computed in app; release-manifest check was run on a build slightly older than the last Dart fixes; fallback number sheet, remove tiers 0/2/3 and offline states not seen on device; no iOS build.
- Next: slice 5a (employer lifecycle, cancel tiers, auto-complete); wire admin site to admin backend 2.
- Git: local commits only, nothing pushed.

## STATE 2026-12-05
- **Slice 3 complete and verified by the main session:** backend (a4e39f1: 16 pgTAP suites / 1831 tests, API 72+116+126+120, concurrency quick clean, gates clean, after full db reset) and app (b1d73cc: analyze clean, 447 Flutter tests; run on emulator with demo data; 19 screenshots in docs/screens/slice3/; handoff docs/handoff/slice3_mobile_builder.md). Real worker feed, filters, Farther away, job detail with DISABLED Apply (applying is slice 4). Own-jobs-in-own-feed defect found and fixed.
- Admin-web e2e: all 28 pass on full re-run (a few tests take 30-60 s; one passed alone in 4 s, so timing-sensitive waits are worth tightening).
- Pending founder review: slice 3 screenshots, slice 2 screens, admin website.
- Not done in slice 3: 2 s phone budget and scroll frame time not measured; Show more/less for long text; auto refresh after 5 min; map non-interactive.
- NEXT: slice 4 (worker applies, employer accepts/rejects, backups) per BACKLOG; wire admin site to admin backend 2 functions; small follow-ups below.
- Git: branch docs/slice2-admin-site-plans, local commits only (nothing pushed), no PR, never git pull. Local backup copy in C:UsersLENOVODocumentsmw-backup-2026-11-25 (from 2026-11-25).

## STOP POINT 2026-11-25 (older) (read this first; founder is moving to a new Claude account)
- **Admin backend 2 done and verified after a full db reset:** 15 pgTAP suites / 1695 tests pass, API 72 + 116 + 126 pass (admin_backend2 now in `npm run test:api`), concurrency quick passes (0 deadlocks), gates clean. Migrations 20261125000100 to 0400, suite 160. Admin-web e2e after backend 2: 27 of 28 pass; the one failure is e2e/session.spec.ts:103 (moderator then revoked admin: the Refresh button click times out). Not yet diagnosed (may be the new dashboard/refresh behaviour or a flaky wait). Re-run `npm run test:e2e` in admin-web (write calls now need a fresh aal2 token: `node scripts/local/create_admin_user.js --token`).
- **Slice 3 plan approved (D26, D27)** but NOT started. Next: Backend Architect builds the slice 3 backend (migrations 20261126*, suite 170; see BACKLOG slice 3 and UX_FLOWS 2.18), then Mobile App Builder replaces the mock seeker feed.
- Then wire the admin site dashboard/metrics/category reorder/audit filters to the new functions (admin-web/HANDOFF.md).
- Git: branch `docs/slice2-admin-site-plans`, several local commits not on GitHub; no PR; never `git pull`; ask before pushing.
- Agents live in `C:\Users\LENOVO\.claude\agents` (user level). Old agent ids do not carry over: start fresh agents.

## State on 2026-11-25 (earlier; superseded by the stop point above)
- **Slice 2 complete and verified by the main session:** backend (14 pgTAP suites / 1508 tests, API 72 + 116, concurrency clean, gates clean, after a full db reset), app screens (analyze clean, 321 Flutter tests, run on the emulator: post, preview, success, held, limits, My Posts Live/Cancelled/Not published, cancel), app security fixes (261 tests at that point; release manifest check; secure screens blank in screenshots; ALLOW_SCREENSHOTS debug-only switch).
- **Admin website v1 built and verified** (admin-web/): typecheck clean, 46 vitest tests, build OK (79 KB gzip), 28 Playwright tests pass against the real local stack, npm audit 0, no real key in bundle or source. Packages (exact pins, ignore-scripts): @supabase/supabase-js 2.119.0; dev: typescript 7.0.2, vite 8.3.6, vitest 5.1.0, @playwright/test 1.65.0. Not built (shows "Not available yet"): dashboard and metrics; need backend functions admin_dashboard_counts, admin_metrics, admin_reorder_categories, a server-side freshness check (is_admin_fresh, REAUTH_REQUIRED), a create-only category flag, audit filters (p_action, p_from, p_to), keyset paging and area name on the admin list functions (see admin-web/HANDOFF.md).
- Pending founder review: slice 2 screens and the admin website screenshots.
- Git: branch `docs/slice2-admin-site-plans`; only commit 63a8af1 is on GitHub; later commits are local. No PR exists. Never run `git pull`.
- Polish list: audit log shows one raw action code ("cancel_job") and a placeholder admin "000000" for employer actions; aged-seed pgTAP test 060 T-E01 should be relative to now; wire check_release_manifest.js into the CI workflow; add an admin-web job to CI; seeker screens are still mock until slice 3.

## State at the last stop (2026-11-23/24)
- **Git:** work is on branch `docs/slice2-admin-site-plans` (4 commits ahead of main; pushed only up to the docs commit 63a8af1; the app security commit f1529e1, backend b8e8571 and runbook 3dbfa39 are LOCAL only). No pull request exists (a PR was a misclick, never created). `main` on GitHub is still 3a4cd59. Never run `git pull` (founder instruction).
- **Verified and committed:** app security fixes (261 Flutter tests; release manifest check; secure screens screenshot black); slice 2 backend (after a full db reset: 14 pgTAP suites / 1508 tests, API 72 + 116, concurrency clean, gates clean).
- **PAUSED, uncommitted, unverified:** (1) Slice 2 app screens by the Mobile App Builder, note docs/handoff/slice2_mobile_builder.md; (2) Admin website v1 by the Frontend Developer in admin-web/, note admin-web/HANDOFF.md. Read those notes first on resume, then run analyze/tests yourself; do not trust summaries.
- Known follow-ups: make the aged-seed pgTAP test (060 T-E01 standby_open) relative to now; wire scripts/ci/check_release_manifest.js into the CI workflow; admin website needs backend functions admin_dashboard_counts, admin_metrics, admin_reorder_categories and a fresh-aal2 helper; seeker screens are still mock until slice 3.
- Decisions to date: D1 to D24 in docs/DECISIONS.md (D23 slice 2 accepted, categories add-anytime, admin website; D24 agent and package approvals: Frontend Developer installed; packages supabase-js, typescript, vite, vitest, @playwright/test).

## Done and verified (by the main session, not just agent reports)
- **Slice 0 complete**, incl. GitHub Actions CI (first run passed: database 3m20s, mobile 1m50s).
- **Slice 1 complete** (identity, D19): sign-up path (welcome, phone, code, consent, date of birth, under-18, role cards, area, seeker and employer profiles), routing from `get_me`, Me tab with the one-time setup and switch, logout, employer map pin picker (OpenStreetMap, development tiles only). Founder approved the design (gate G12) on 2026-11-23.
  - Flutter: analyzer clean, 241 tests pass. Verified on the emulator against the local stack (agent run plus a main-session login test after the PII migrations).
  - Database: 13 pgTAP suites (1281 tests) pass, API contract test 72 of 72, gates clean.
- **PII work (D21, D22):** C2 to C14 and C16 applied (C1 not done: date of birth is kept; C15 skipped). docs/PII_ENCRYPTION.md is the reference. Phone numbers also live in auth.identities and every auth.audit_log_entries row: purge_user must delete them (slice 7).

## Not done / known gaps
- Feed, posting, applying are still mock data (slices 2 to 4). Home screens show demo job cards.
- Not built in slice 1: S07 location primer and "use my current location" (no GPS package approved), the "this place is also my home" switch (no server field), S10 Profile edit screen.
- Quitting mid sign-up resumes at the date of birth step (server creates the home space in one call).
- Not verified on device: lockout after 5 wrong codes, expired and offline states, animation feel, TalkBack, skill/area chip order after the last fix.
- AppSec leak review (docs/PII_SECURITY_NOTES.md) is a DRAFT with TODO sections; its handoff note is docs/handoff/pii_appsec.md. Finish it against the real app code.
- Local only: real SMS, DLT, legal entity, store accounts, Firebase/Crashlytics (D20), key management and backup encryption (D21) are all before-pilot items.

## Waiting on the founder
- Push to GitHub (runs CI) when ready.
- Small defaults to confirm: seeker skills/radius required at home onboarding too; exact-address window 6 h vs 48 h; UX Q22 to Q34 defaults (docs/UX_FLOWS.md section 12).

## Next steps
1. Finish the AppSec leak review against the real app code, then fix its findings.
2. Docs that still say "mode pill": DESIGN_SYSTEM 1.5 and 5.10, WHIMSY M4, PRODUCT_SPEC F2.
3. Slice 2: employer posts a job (post form, preview, screening, first-job hold).

## How to run (see docs/COMMANDS.md for everything)
- Docker Desktop first, then `.\scripts\local\dev_up.ps1`.
- App: `cd mobile; flutter run -d emulator-5554 --dart-define=SUPABASE_PUBLISHABLE_KEY=<from npx supabase status>` (never commit the key).
- Test phones: +919999900011 to 16 (seeded users), 31 to 35 (API tests), 41 to 45 (manual sign-up). Fixed code 123456, local only.
- Emulator problems (no window / black screen): docs/COMMANDS.md section 4 and `scripts\local\show_emulator.ps1`.
