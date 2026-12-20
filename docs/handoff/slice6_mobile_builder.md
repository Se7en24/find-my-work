# Slice 6 round 1 app side: handoff note (Mobile App Builder)

Paid note, ratings both sides, dispute of a No-show, "Your ratings", Alerts rows. Built on the committed round 1 backend (D32, SLICE0_LOG "Slice 6 round 1 backend"). Round 2 (reliability steps, apply limits, Cancels late extension, backup credit, standing) is NOT built. No package added; nothing in `supabase/`, `admin-web/`, `tests/`; nothing committed or reset.

## What is built
**Data** (`mobile/lib/data/work/`): `my_applications` +6 keys (`paid_state`, `rated`, `can_rate`, `rate_until`, `dispute_state`, `can_dispute`), `list_applicants` rows (`rated`, `can_rate`, `rate_until`, `disputed`) and job header (`paid_confirmed {confirmed,total}`), models `PaidState`, `DisputeState`, `DisputeReason`, `PendingRating`, `RatingsView`. `WorkApi`: `confirmPaid`, `paidNotYet`, `submitRating`, `pendingRatings`, `ratings(role)`, `disputeAttendance`. Error codes: `RATING_WINDOW_CLOSED`, `NOT_RATEABLE`, `ALREADY_RATED`, `INVALID_STARS`, `INVALID_TAG`, `TOO_MANY_DISPUTES`. Alert type `dispute_resolved`; payload key `rate_until`.

**Worker** (`features/ratings/`): `PaidCard` ("Did {place} pay you?", honesty line above the buttons, Yes final, Not yet can become "I was paid now", sheet with Call/WhatsApp while the window is open, else "A way to report this is coming." and no Report button); `RateCard` and `RatingSheet` (5 stars as one slider for a screen reader, one optional positive tag at 4 and 5 stars, private-until and "cannot change" lines, fixed copy for closed, already rated, not rateable, offline, server error, never queued); `DisputeSheet` (fixed reasons, optional, "You can only dispute once"), "Under review" pill beside Done and the frozen line, "mark stands" after a rejection. K08 Done card gets small answer lines and the Under review pill.

**Employer**: E07 completed shows "Paid confirmed x of y" with an info sheet (no per-worker answers), the in-app note while a dispute is open in the 48 h window (no name, no reason), "Rate your workers" for Came workers (run of "1 of 2", Not now ends it), and a Rate button on attended rows in the applicant list.

**Your ratings** (`/my-ratings`, Me tab row, both spaces): average and count, then stars, tag word and month only; refreshed on every open.

**Alerts**: paid question, reminder and repeat, rate prompt (worker names the place, employer "Rate your workers", close date from `rate_until`), "You have a new rating", dispute opened (employer), dispute resolved (worker, upheld or rejected). Words match the server's push text (a test reads the migration). Tap: worker to the booking, employer to the job page (attendance for a dispute).

## Verified
- `flutter analyze`: no issues. `flutter test`: **1032 passed**, 0 failed (951 before round 1: new `slice6_data_test` 10 on a loopback server, `slice6_worker_test` 38, `slice6_employer_test` 11, `slice6_alerts_test` 22). Privacy tests kept and extended: every slice 6 ARB key has no "verif", "!", digit run, emoji, rupee glyph or Report word (except the one approved "way to report is coming" line); no print, animation or haptic in `features/ratings`.
- `flutter build apk --release` then `node scripts/ci/check_release_manifest.js`: PASS.
- Emulator walk on the freshly reset local database (debug build, `ALLOW_SCREENSHOTS`, `FMW_FAKE_PUSH=granted`), screens in `docs/screens/slice6/`, real flows: `01` K08 Done card lines; `02` K09 paid and rate cards; `03` Not-yet sheet, contact open; `04`/`05` answered Not yet, then "I was paid now"; `06`/`07` rating sheet empty and at 4 stars with tags; `08` sent snackbar and card; `09` Your ratings empty; `10` Not-yet sheet, window closed; `11`/`12`/`13` No-show, dispute sheet, Under review; `14` K08 Under review pill; `15` worker Alerts dispute rows; `16` worker Alerts paid and rate rows; `17` employer Alerts; `18` E07 (Paid confirmed 1 of 1, dispute note, Rate your workers); `19` info sheet; `20` employer rating sheet (employer tags); `21` rated; `22` Your ratings with data (employer); `23` E07 at 200%; `24` Your ratings with data (worker, after the reveal); `25` K09 after Yes and rating; `26`/`28` K09 and paid card at 200%; `27` Alerts at 200%.
- Time was moved with SQL on the seeded completed job (start, end, completion and mark times set to a few hours ago) so the contact, correction and rating windows were open; "window closed" used a second shift. The dispute, paid answers, ratings and the reveal were real calls.

## Fixed during the walk
- After rating, `my_applications` sends no `rate_until`, so the card printed "…, or ." Now "You rated {place}." (the app cannot know whether the rating was revealed, so it makes no promise about privacy once rated; the sheet and the sent snackbar carry the private-until words).
- Your ratings was served from a stale cache; it now reloads on every open.

## Deviations and gaps
1. No per-slot received rating exists in the contract, so the other side's stars and tag are not on the shared job card; the rated person sees them only in Your ratings (month only).
2. `pending_ratings` is wired in the API but no screen uses it (K09, E07 and the alert rows carry the state).
3. The rating sheet closes at once after Send with the snackbar (no 1.5 s sent state, to avoid a timer).
4. The Rate your workers run was walked with one Came worker (the seed has one); the "1 of 2", "2 of 2" sequence is covered by tests.
5. The employer's dispute note is on E07 only, not also on E12. It shows only inside the 48 h window (the server sets `disputed` only then).
6. The new fields are not in the saved My Jobs copy, so a cached card never shows a stale paid or rating state.
7. Not walked on the emulator (tests cover them): employer-side "Not now" mid-run, offline and server error copy, TalkBack on a phone, iOS.

## Local test data (emulator walk)
Seeded with the real writers: 8 notifications (paid ask, repeat, rate prompts, rating visible, dispute resolved x2 and so on); the real flows added 2 ratings, 1 dispute (with the real dispute-opened row), paid answers, 1 device token and 6 `register_device` rate events. **Removed afterwards:** 11 notifications (the 4 reset-time rows left, unread again), 2 ratings, 1 device token, 6 rate events; the seeded completed job (id ending 004) got its original start, end and completion times back; its two applications lost the dispute, paid, rating-window and mark-time changes; the no-show reliability event got `disputed` back to false. After cleaning: notifications 4, ratings 0, device tokens 0, rate events 0, jobs 6, applications 8. Reputation aggregates recomputed by the flows were not rewound (a reset restores them). No `db reset`. The emulator is signed in as test worker 919999900012.
