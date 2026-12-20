# Slice 6 backend gap analysis (I was paid, ratings, reliability ladder)

Planning only. Read: BACKLOG Slice 6, DECISIONS D3 D7 D9 D11 D13 D15 D17 D29-D31, ARCHITECTURE 3.7 / 4.3 / 4.6 / 4.7, PRODUCT_SPEC F23 F24 F40 M7, STATUS, SLICE0_LOG, and the migrations up to 20261204000200. Database was not touched.

## 1. Headline

Most of slice 6 was written in the S0 baseline and never finished. The core is there and tested (reliability ledger, score and ladder, enforcement, `confirm_paid`, `submit_rating`, `dispute_attendance`, `fold_visible_ratings`, golden fixtures in suite 040). What is missing is the read side (what each screen needs), the admin half of disputes, backup credit, a "Not yet" record, push text, and a few bugs. This is a mid-sized slice, not 10 to 16 days of backend. Backend about 4 to 6 days; the app screens are the bigger part.

## 2. What exists

| Area | Exists (migration) | Notes |
|---|---|---|
| Ledger | `reliability_events` append-only, unique (application, kind), `excused`, `disputed`, `voided` (000200, 000401) | Done. Delete blocked outside purge. |
| Score and ladder | `refresh_seeker`: prior 4/5, weights 3.0 / 2.0 / 0.75, credit 0.25, 90-day half, min 3 scored, warn 0.60, restrict 0.45, pause 0.30 for 7 days, set once on a new negative event | Config key `reliability` (000600). Async via `reputation_dirty` + `refresh_dirty` (every minute) + nightly `queue_decay_refresh`. |
| Golden fixtures | Suite 040: new, 5 att, 3+1ns 0.636, 2+1ns 0.600, 1+1+1late 0.455, 1+2ns 0.417, 0+3ns 0.286 paused, excused late, 2-event case, early weight, credits, 90d +/- 1 s, 24h00m boundary, excused once per 30 days | This is already the acceptance table. Missing fixture: "unconfirmed swap to Standby writes no event" (add; code already writes none). |
| Enforcement | `seeker_booking_block` used by apply, decide, promotion (APPLICATIONS_PAUSED, RESTRICTED_SHORT_NOTICE, RESTRICTED_ONE_BOOKING) | Server side done. Nothing tells the app in advance (see 4). |
| Employer-view label | `reliability_label` -> 'new' / 'low' / null in `list_applicants` | Matches D17: only two words, no counts. |
| Employer "Cancels late" | `employer_cancels_late` (2 late cancels in 30 days, config `employer_band`), in `get_job`, my lists | Done (5a). Backlog also says "unsettled compensation" shows the band: not in the function today (see Q6). |
| I was paid | `applications.paid_confirmed_at`, CHECK attended-only; `confirm_paid(app)` worker only, completed job, idempotent, marks employer dirty; cleared if corrected to no-show | One answer only (Yes). No "Not yet" record. |
| Paid/rate prompts | `complete_job` enqueues `paid_prompt` (`paid:<app>`), `rate_prompt` (`rate:<app>` worker, `rate:emp:<job>` employer). `cron_payment_nudges` (hourly) sends `paid_reminder` once at completion + 3 days (`paidrem:<app>`) | Auto-complete writes none of these (correct, D11). |
| Ratings | `ratings` table (unique application + direction, no client SELECT), `rating_tags`, `submit_rating` (row lock on the application serialises both raters; both-rated reveals both, enqueues `rating_revealed` keyed per user); `fold_visible_ratings` (every 10 min) marks dirty once a rating is visible by time; `refresh_*` sum only visible ratings | No-show cannot be rated (needs attended). Paid is not required. Aggregates feed `list_applicants`, `get_job`, `nearby_jobs` (null until a rating exists, count shown). |
| Dispute | `dispute_attendance`: no-show only, 7 days, max 2 open, advisory lock, freezes the ledger event, audits | No notification, no admin side. |
| Notification types | `paid_prompt`, `paid_reminder`, `rate_prompt`, `rating_revealed`, `dispute_opened`, `applications_paused` exist; app has enum entries and a placeholder text branch | All are "row only, never pushed" per D31 (generic push text). |
| Metrics | M7 paid-confirmed rate in `admin_metrics`; `reputation.paid_confirmed / paid_eligible` kept per employer | Not exposed to workers. |

## 3. What is missing or wrong

Bugs and mismatches with the acceptance text:
1. **Rating window boundary.** Code rejects at exactly day 7 (`now >= completed_at + 7d`). Acceptance: accepted at day 7, rejected at day 7 plus one second. Change to `>` and add the second-level test (suite 050 line 93 area).
2. **Backup release credit is never written.** `record_reliability_event(... 'backup_credit')` has no caller; `complete_job` releases unused backups silently. Add credit for each `backup` row released by a marked completion (not auto-complete, not employer cancel). Idempotent through the unique key. Fixture 411 tests the maths only.
3. **No "Not yet" answer** and the reminder cannot repeat. Cron key `paidrem:<app>` fires once. Needs a stored answer and a count-based key.
4. `rating_revealed` payload has only `application_id`; the space router and the alert row need `job_id` (and the title) like the other rows.
5. `dispute_attendance` leaves `dispute_resolved_at` null forever if the employer corrects the mark to attended (the open-dispute count ignores it, but admin queue must not list it). Handle in `mark_attendance` (set resolved, outcome `corrected_by_employer`).

Missing RPCs and keys:
6. `pending_ratings()`: attended slots I can still rate, with `rate_until` (completed_at + 7d) and `partner_label`; one list for both roles (spec-only in the catalogue).
7. `get_ratings(user)` and `get_public_profile` are spec-only. Under H-02 and D22 C11 (employers are not browsable) no third party needs a profile screen. Recommend: no public profile RPC at all. Third parties get aggregates already on cards. Add only `get_my_standing()` for the worker's own screen (below) and `get_ratings` for the caller's own received revealed ratings (stars, tag, month; C15 month-only, no rater, no job). Admin reads raw in SQL.
8. `get_my_standing()` (worker, own data): state (good / warning / restricted / paused), `paused_until`, whether "New", rating avg and count, jobs done, a "what helps" code. Today nothing returns the worker's own state, so warning banner, restricted/paused Apply sheet and the greyed feed cards (UX 3.x slice 6 hook) cannot be built. Decide whether to show the number (Q4).
9. Greyed-card and Apply-sheet data: `nearby_jobs` and `get_job` need a per-row `blocked_reason` (null / RESTRICTED_SHORT_NOTICE / RESTRICTED_ONE_BOOKING / APPLICATIONS_PAUSED) computed with `seeker_booking_block`. Adds a key to two exact-key contracts.
10. Done-job rows (`my_applications`, `my_jobs`/attendance list, `list_applicants` confirmed bucket) need: worker side `paid_state` (none / yes / not_yet), `can_rate`, `rated`, `rate_until`; employer side per worker `rated`, `can_rate`, `rate_until`, and whether the worker answered paid (yes only, no "not yet" detail to the employer). Reveal state: `their_rating` only after reveal (stars and tag).
11. Employer "paid confirmed" band for workers to see (job detail): from `reputation.paid_confirmed/paid_eligible`, with a minimum sample. Band words not defined anywhere (Q5).
12. Employer ratings aggregate decimals differ: `get_job` / feed 2 decimals, `list_applicants` 1 decimal. Pick one (recommend 1 decimal, round at the server).

Admin and M-09:
13. `admin_list_disputes` (open first, oldest first; job, worker label, employer label, marked at, dispute age, employer's recent no-show rate) and `admin_resolve_dispute(app, outcome, note)` (spec-only). Outcomes: `upheld` (worker was there: status -> attended, void the no-show event, write an attended event, clear paid fields rules) or `rejected` (no-show stands: unfreeze). Fresh aal2 like the other admin writes, audited, idempotent, sets `dispute_resolved_at`.
14. Marking anomaly list (M-09): employers whose no-show share is high. New config `marking_anomaly` {min_slots 10, min_share 0.4, window_days 90}. `admin_list_marking_anomalies()` plus a tile count in `admin_dashboard_counts`. Also unmarked (auto-completed) rate is already `reputation.unmarked_jobs`; show alongside.
15. Low paid-confirmed share employers feed admin review (ARCH 4.7): same list or a second filter, optional.

Notifications (reuse the 5b outbox; no new queue):
16. Texts for `paid_prompt`, `paid_reminder`, `rate_prompt` (worker and employer variants), `rating_revealed`, `applications_paused`, `dispute_opened` in `push_text` and in the alert row wording. Today they are row-only by D31 decision 6 / the SLICE0 note, but BACKLOG says the paid reminder is "push from S5b". Needs the founder to flip these to pushed (Q2). Channel: new `bookings`-class or `account`. No names or amounts in text.
17. Idempotency keys (existing, keep): `paid:<app>`, `rate:<app>`, `rate:emp:<job>`, `revealed:<app>:<user>`, `pause:<user>:<date>`. New: `paidrem:<app>:<n>` (n = 1, 2), `raterem:<app>:<user>` (one reminder on day 5, only to who has not rated, Q3), `disp:<app>` (to the employer, in-app row only, while the 48 h correction window is open).
18. Payload allow-list for the alert centre must gain `rate_until`, `job_title`, `kind` for the above.

## 4. The "I was paid" flow (and how it differs from 5a compensation)

- Two separate records. Compensation (5a, `compensation_records`) is money owed because an employer cancelled or removed a worker. "I was paid" is a flag on an attended slot for the normal day's wages. Do not reuse the table, RPCs or states; they only share the outbox and the contact rule. Compensation owed and pay-for-work never appear on one card.
- States per attended slot: `none` (no answer) -> `yes` (`paid_confirmed_at`) or `not_yet` (`paid_not_yet_at`, new column). `not_yet` can later become `yes`. `yes` is final (a later wrong "yes" is a report case, S7). No state changes rating, ever (D17).
- RPCs: keep `confirm_paid(app)` as is (Yes). Add `paid_not_yet(app)` (worker only, attended, completed job, idempotent, sets `paid_not_yet_at`, no effect if already yes). Reminder cron: first reminder at completion + 3 days for no answer or at `paid_not_yet_at` + 3 days for Not yet, at most 2 reminders, stop at yes or after 10 days. Screens and text must say "FMW records this but does not verify" (app work).
- Employer sees nothing about the worker's individual answer; only the band (Q5). Contact window is 48 h after job end, so a worker saying Not yet at day 3 has no number; the screen points to Report (S7). Say so on the screen.

## 5. Ratings rules, checked against the code

| Rule | Status |
|---|---|
| One per side, 1-5, optional fixed tag of the right direction | Done (INVALID_STARS, INVALID_TAG, ALREADY_RATED). |
| 7-day window to the second | Bug (item 1). |
| Both rated -> both reveal; day 7 -> reveal | Done (reveal by `visible_at`, fold every 10 min). One-sided late rating after day 7 is born visible. Fine. |
| Simultaneous submissions | Done (application row lock). Add a two-session concurrency test in `tests/concurrency` (none today). |
| No rating for No-show / auto-completed | Done (needs attended + completed; auto-complete leaves accepted). Add explicit tests for auto-completed job. |
| Open whatever the paid answer | Done and tested (050). Extend test to paid = not_yet. |
| Third parties: stars and tag only | `ratings` has no SELECT; masked aggregates only. No `get_ratings` yet (item 7). |
| "New" until a rating, count shown | Server returns null avg + count 0; "New" word is app side. `reliability_label` 'new' is the separate 3-event word for workers. Do not mix them: workers show "New" for both reasons (D17 wording). |
| Lag | Aggregates update within about a minute (dirty queue). Document; tests must call `refresh_dirty()`. |

## 6. Reliability ladder checklist

Weights, thresholds, decay, min 3 events, pause once, excused cancel, free withdraw (no event), `unconfirmed swap` (no event), auto-complete (no event), employer cancel (no worker event): done. To finish: backup credit (item 2), own-standing read (8), `blocked_reason` (9), pause visible end date (8), swap fixture (section 2), and the paused -> restricted-after-expiry state shown in `get_my_standing`. No code changes to the score formula. Employer side: labels only "New" / "Low reliability" for workers; "Cancels late" for employers; never raw counts (already so; add a test that no key named like `no_shows`, `late_cancels`, `reliability` numeric leaks in any employer-facing or worker-facing-employer payload).

## 7. Privacy checks to test

No raw counts or the numeric score to the other side; `get_ratings` returns no rater, application or job id; employer cannot learn who of several workers rated them beyond what the one-job context already implies (a one-worker job reveals it: accept, state in privacy notes); dispute data admin only; reveal never early for one-sided ratings (test with two sessions); `paid_not_yet_at` never in employer payloads.

## 8. Admin site needs

New screens in `admin-web`: Disputes queue (list, detail, resolve with note, audited), Marking anomalies list (with the employer's counts, admin may see raw), dashboard tiles (open disputes, anomalies). Existing: M7 in Metrics already; compensation issues unchanged. Admin functions need aal2 fresh token like the others, and the copy.ts action labels (`dispute_attendance` is there; add `admin_resolve_dispute`).

## 9. Tests that will break

- Exact-key contract tests: `get_job` (33 keys), `nearby_jobs` (24 keys), `list_applicants` items, `my_applications` / `my_jobs` items (180 line 173, 210), `tests/api/seeker_surface.json` and `employer_surface.json` (add `paid_not_yet`, `pending_ratings`, `get_my_standing`, `get_ratings`, admin RPCs).
- 050 rating-window test (boundary change), 060 grants and catalogue (spec_only rows become written; new functions need revoke from public and a grant list), 070 RLS matrix (new probes), 240/250 push tests (generic text for the six types changes if pushed), `list_notifications` key tests, 210 compensation tests only if shared helpers change (avoid).
- Mobile: alert text tests, the `AlertType` fixtures, `my_applications` model parsing, release manifest check (new strings).
- New: golden fixture additions (swap), backup credit, second-level window, paid answers x rating, concurrency ratings, dispute resolve both ways, anomaly thresholds, dedupe keys, auto-complete creates no rows.

## 10. Migration plan (expand-only, new files after 20261204000200)

1. `20261205000100_s6_core.sql`: `applications.paid_not_yet_at`, dispute outcome/resolved-by columns, config keys (`marking_anomaly`, `paid_band`, `lifecycle.rating_reminder_day`, `lifecycle.paid_reminder_max`), column grants, fix `submit_rating` boundary, `confirm_paid` unchanged, `paid_not_yet`, `mark_attendance` dispute-clear, `complete_job` backup credit, `cron_payment_nudges` rewrite, new `cron_rating_reminders`, catalogue rows.
2. `20261205000200_s6_reads.sql`: `pending_ratings`, `get_ratings` (own), `get_my_standing`, `blocked_reason` on `nearby_jobs` and `get_job`, paid/rating keys on my lists and `list_applicants`, employer paid band, one-decimal rating helper.
3. `20261205000300_s6_notify.sql`: push text and allow-list for the six types, `rating_revealed` payload with job id, `dispute_opened` writer, space routing.
4. `20261205000400_s6_admin.sql`: `admin_list_disputes`, `admin_resolve_dispute`, `admin_list_marking_anomalies`, dashboard counts.
Order inside is safe to deploy one by one (old apps ignore new keys). Rollback note: drop new functions and columns; no data rewritten. No backfill needed (no past ratings or events at pilot).

Verification at the end: pgTAP suite 270 for slice 6 plus edited 040/050/060/070/240/250, API test `slice6_*.test.js`, concurrency T-ratings, gates.

## 11. Size and split

Backend about 4 to 6 days, app 6 to 9 days (rate sheet, paid prompt, Done rows, standing screen, warning/restricted/paused states, greyed cards, alerts), admin site 2 days. Recommend two rounds: **6a** = paid + ratings (items 1, 3, 4, 6, 7, 10, 12, 16 for these types, admin none) and **6b** = reliability surfaces + disputes (2, 5, 8, 9, 11, 13 to 15, 18). Each is a normal slice size.

## 12. Founder questions (plain English, with my recommended default)

1. **Split into 6a and 6b?** Default: yes. Paid and ratings first (workers and employers feel it), then standing words, greyed jobs and disputes.
2. **Push for these messages?** Today "Did the employer pay you?", "Rate this job", "Your rating is visible" and "Applications paused" are only inside the Alerts tab. Default: push the paid question, the paid reminder and the rate prompt (plain text, no names or amounts); keep "rating visible", "paused" and "dispute opened" in-app only.
3. **One reminder before the 7-day rating window closes?** Default: yes, one on day 5 to whoever has not rated; none after.
4. **Does a worker see their own reliability number?** Default: no number. They see a word (Good standing, Warning, Limited, Paused until date) plus one line on what helps (turn up, cancel early).
5. **What does the employer "paid confirmed" band look like?** Default: show only a positive "Usually confirmed paid" once an employer has at least 5 attended slots and at least 80% were confirmed; show nothing otherwise; never a negative word. A low share goes to the admin list instead.
6. **Does "Cancels late" also appear when an employer has unsettled compensation?** Backlog says yes, code says only repeat late cancels. Default: add unsettled compensation older than 7 days to the band so one pill covers both.
7. **If the admin upholds a worker's no-show dispute,** the worker's slot becomes attended and the penalty is voided, but the rating window (7 days from completion) stays closed. Default: yes, keep it closed, simple and fair to both sides.
8. **Tell the employer when a worker disputes?** Default: yes, an in-app note while the 48-hour correction window is open, so they can fix a mistake themselves without admin.
9. **Employer no-show alarm level.** Default: flag employers with at least 10 marked slots in 90 days and 40% or more no-shows; review in the admin list only, no automatic action.
10. **Rating decimals and who sees a received rating.** Default: one decimal everywhere; a person sees the stars and tag they received (no name, no job, month only) after reveal; nobody else sees individual ratings.
