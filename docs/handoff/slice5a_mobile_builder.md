# Slice 5a round 1 app side: handoff note (Mobile App Builder)

Employer cancel with the server's tier, removal at every tier, money (owed list, "I paid", "I received it", posting block), attendance and completion, the Done chip, and the worker's owed, cancelled, removed and done views. Built on the committed backend (e4f84c3, "slice 5a round 1"). No job editing (round 2). Nothing was committed, pushed or pulled.

## What is built

**Data** (`mobile/lib/data/work/`): allow-list models for `my_compensation` (worker and employer blocks), `get_job_cancel_preview`, the `cancel_job` and `unaccept_worker` answers, the 25 `my_applications` keys (Done bucket, outcome, `awaiting_completion`, `closed_reason`, rescue day, own owed amount and word) and the new `list_applicants` keys (attendance, `can_correct_until`, job header `can_complete`, `auto_closed`, `auto_complete_at`). New `WorkApi` calls: `jobCancelPreview`, `cancelJob`, `myCompensation`, `markCompensationPaid`, `confirmCompensationReceived`, `completeJob`, `markAttendance`; `unaccept` now returns its result. `cancelJob` moved from `EmployerJobsApi` to `WorkApi` (it needs the preview beside it). `get_me` posting block, `get_job.employer_cancels_late` and the `jobs` columns `completed_at`, `auto_closed` are read. New codes: `NOT_ENDED`, `ATTENDANCE_INCOMPLETE`, `CORRECTION_WINDOW_CLOSED`.

**State** (`app/work_providers.dart`): `CompensationController` (memory only, never on disk; refreshes on open, return and every 60 s through `VisibleRefresh` in the tab shell and in each money screen), `PostHeaders` (the server's "ready to mark" flag per live post, read with the waiting counts), My Jobs loads the Done bucket (Done and Closed are 20 a page).

**Employer screens** (`features/employer/`): `cancel_job_sheet.dart` (E11), `owed_screen.dart` (E15, route `/employer/owed`, secure window), `owed_blocked.dart` (E16 as the Post tab gate `PostGate` and as the `COMPENSATION_OWED` screen with the hint amount), `attendance_screen.dart` (E12, route `/posts/:id/attendance`), `post_moment.dart` and `post_moment_widgets.dart` (the moment of a post, E02 attention strip and chips), E07 rewritten around the moment, E14 returns `RemoveOutcome` (snackbar with "See who is owed"), Me tab "Owed" row with the "Cancels late" record line.

**Worker screens** (`features/seeker/`): `owed_card.dart` (K15 card, "I received it" sheet, strip above the chips with its offline fallback), K08 Done chip and every stub of 2.20.6 and 2.20.8, K09 closed and done views with the rescue line (display only) and the owed card, the My Jobs tab dot (spoken "Money is owed to you"), "Cancels late" pill in the K05 employer block. Call and WhatsApp go through the existing `ContactButtons` (`get_contact` on tap only), now with `dated:` for week-away deadlines.

**Copy**: 138 new keys from section 19 (round 1 only) in `app_en.arb`. Removed: `cancelTitle`, `jobDetailCancelSupport`. Text changed: `cancelKeep`, `owedBody` (plural), `owedCta`. Reused instead of duplicated: `statusDone`, `statusReceived`, `cancelButton`, `cancelDone`, `cancelReasonLabel`, `myJobsEmptyCta`, `myJobsEmptyChip`.

## Rules kept
- No phone number in any list, cache, state, label, log or report: tests search the tree and the parsers drop unknown keys. The number lives in a local variable between the tap and the dialler (as slice 4).
- Nothing sensitive on disk: the money lists are memory only; the saved My Jobs list holds the worker's own owed amount and word (no record id), max 24 h, cleared at log out.
- FLAG_SECURE on E15 and on K09 while the booking is accepted or money is owed. E12 shows names only.
- Only server flags drive the screens: tier, amounts and `emergency_available` from the preview; `can_complete`, `auto_complete_at`, `can_correct_until`, `contact_state`, `contact_allowed`, `can_settle`, `can_mark_paid`, `closed_reason`, `rescue_day`.
- No delight on these screens (a test fails if a 5a file uses an animation, haptic or Lottie). No new package.

## Verified (what was run)
- `flutter analyze`: no issues.
- `flutter test`: 750 passed, 0 failed (599 before; 151 new in `s5a_data_test` 25, `s5a_employer_test` 40, `s5a_money_test` 37, `s5a_worker_test` 35, `s5a_cross_test` 14). Six existing tests were rewritten because the behaviour they pinned is gone (the support line, the light cancel sheet, E16 minimal, the "Keep job" text).
- `node scripts/ci/check_release_manifest.js` after `flutter build apk --release`: PASS.
- Emulator-5554 against the local stack, both sides, screenshots in `docs/screens/slice5a/`: employer cancels a job with two confirmed workers at tier 2 (sheet, amounts, E15 with the top line), "I paid", Post tab blocked (E16), removes a worker at tier 2 (E14, snackbar), marks attendance with a no-show confirm and completes (E12, E07 Done, E02 pills, attention strip), Me row; worker sees the owed strip and tab dot, "I received it", the cancelled and removed views, the Done chip (present and not there), the "Cancels late" pill, 200 percent text on the strip.

## Deviations and honest limits
1. **Booked worker versus backup on a job cancelled 24 h or more ahead.** `my_applications` gives no flag that tells them apart (no rescue day, no money, no confirm tap). Both read "This job was cancelled."; the booked-worker line ("The employer cancelled this job. This does not affect your reliability.") shows only when the server gave a rescue day, an amount, a review or a confirm tap. Needs a server flag (for example `was_booked`).
2. **"Started" on E07** has no server flag, so "This job has started." and the Cancel button's visibility read the phone clock; every action is judged by the server (INVALID_STATE and the started line are handled).
3. **No-show confirm sheet** says "You can change it until 48 hours from now." because the server date exists only after completion; the completed screen shows the real date.
4. **Week-away deadlines** (7-day settle and contact) are written with the date ("Wed 16 Dec 9:14 PM"), not only the weekday, which would read as today.
5. **E07 completed** takes the correction time from the applicants' `can_correct_until` (latest); none open reads "Attendance is closed."
6. **Edit is absent** (round 2). The "cancel this job and post it again" line stays for a post with nobody confirmed because it is still true. `removeTierOff` stays for a server that still answers `available: false` or `REMOVAL_UNAVAILABLE` (2.20.11 asks for that line).
7. **Tier boundaries** (24 h, 8 h, 2 h and a second either side) are the server's: the app has no tier code, so its tests use the tier the server sends; the boundary proof is the pgTAP and API suites.
8. **K15 on My Jobs is not a secure window** (it has buttons, no number); K09, E15 and the number fallback sheet are.
9. **Not done (round 2 or later):** E10, K18, the 12 h re-confirm, push, dispute and "Forgive" buttons, ratings. No TalkBack walk and no iOS build.
10. E02 loads the "ready to mark" flag with one `list_applicants` call per live post (up to 20), as the waiting counts already did.
11. `dart format` was run on lib folders by mistake, then 21 unrelated files were restored from git; a few format-only line changes remain inside files that were edited anyway.

## Local test data (emulator walk)
A temporary script outside the repo (`s5ademo`) posted three "S5a Demo" jobs for the seeded employer 919999900002 and had workers 011, 012, 015, 016 apply and be accepted; job C was moved into the past with SQL so it could be marked; moderation of the three was set to clear with SQL; each run cleared `app_private.rate_events` for the seeded test phones (needed for the post limit). Removed afterwards: the three jobs and their applications, compensation records, incidents, reliability events, rescue windows, and the notifications created during the walk; reputations of the four workers and the employer were recomputed with `refresh_seeker` and `refresh_employer`. After cleaning: jobs 6, applications 8, compensation records 1 (the seeded one), cancel reasons 0, S5a demo rows 0. No `db reset`. The emulator was shut down; its app is still signed in as a test worker.
