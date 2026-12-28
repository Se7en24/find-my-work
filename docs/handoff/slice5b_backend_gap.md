# Slice 5b backend gap analysis (notifications, reminders, still-coming, same-day rescue)

Planning only. Written 2026-12-15 from the docs and `supabase/migrations/` (41 files, last 20261202000900). Nothing was run and no database was touched. Read the "Verify first" list at the end before building.

## 0. Headline

Most of the writer side already exists. Slice 5a, 4 and the S0 baseline already call `app_private.enqueue_notification` from about 40 places, the reminder and still-coming crons exist and use `app_private.clock()`, and `start_rescue` plus the feed boost are live. What is missing is the **delivery and reading side**: the Edge Function, the device-token RPCs, the in-app centre RPCs, the loopback test dispatcher, push text, the D30 approval events, the "no jobs open" rescue note, and the mobile work (Firebase, permission, centre, deep links).

So the backend part is smaller than the BACKLOG fears. The honest risk is the app side (FCM packages, battery onboarding, device proof) and the Firebase project, which only the founder can create.

## 1. What already exists

| Piece | State | Where |
|---|---|---|
| `notifications` table (type enum, payload, `dedupe_key`, `read_at`, `push` state, `push_attempts`, `push_next_at`, `push_error_code`) | Built. Unique index `(user_id, dedupe_key)`. Client can SELECT only `id,user_id,type,payload,created_at,read_at` through RLS `notif_own`. No DML grant. | baseline, tables, security, pii_schema (push_error renamed to `push_error_code`, 40 chars) |
| `notification_type` enum | 33 values incl. `same_day_rescue`, `confirm_attendance`, `worker_unconfirmed`, `job_reminder`, `mark_attendance_reminder`, `compensation_*`, `worker_unaccepted`, `job_cancelled`, `job_published`, `job_removed`, `account_notice` | baseline + s2_notification_types |
| `enqueue_notification(user, type, payload, dedupe)` | Built, idempotent (`ON CONFLICT DO NOTHING`), payload allow-list (17 keys, scalars only, strings at most 64) | pii_functions (C9) |
| `app_private.device_tokens` (token PK, user_id FK cascade, platform, app_version, last_seen_at) | Table only. No RPC. 60-day retention in `apply_retention`. | tables |
| `push-kick` cron (every minute, POSTs to `push_fn_url` with Bearer `push_fn_key` from Vault) | Built, a no-op until the two Vault secrets exist | cron_auth |
| Reminder scheduling (`schedule_application_reminders`) and crons `confirm-request`, `unconfirmed-flag`, `reminders` | Built, absolute due times, `due <= clock()`, backups never match, dedupe keys `confirm:`, `unconf:`, `remind:` | functions_2, cron_auth |
| Attendance reminders +24h/+48h and +72h auto-complete (`run_job_lifecycle`, 10 min cron) | Built, keys `attn1:`, `attn2:`, `autoc:` | functions_3 |
| Unconfirmed swap, un-accept tiers, cancel tiers, compensation records | Built in 5a. Swap refuses with `PROMPT_NOT_DELIVERED` when the `confirm:` notification is `push='failed'` and unread. | s5a_money |
| Same-day rescue: `rescue_windows`, `find_rescue_jobs`, `start_rescue` (dedupe `rescue:<worker>:<source job>`), feed boost (`active_rescue_day`, `rescue_rank`), `rescue_day` in `my_applications` | Built and tested (suites 030, 170, 210) | functions_2/3, pii_functions, hiring_pause |
| Clock | `app_private.clock()`, honours `app.test_now` only when local env | baseline |
| Mobile | Alerts tabs are placeholders ("No alerts yet", D28). No Firebase package in `pubspec.yaml` (D20 says approval needed). | mobile/lib/features/*/alerts |
| `supabase/functions/` | Does not exist | |
| RPC catalogue rows `register_device`, `unregister_device`, `rescue_jobs`, `list_notifications`, `mark_notifications_read`, `delete_notifications`, `unread_count` | `spec_only`, slice S5b | functions_3 |

Events already written and their dedupe keys (so they need no new writer): application_received `apply:<app>:<apply_count>`; accepted `acc:`; backup `bk:`; rejected `rej:`; promoted `prom:<promoted app>`; withdrawn; job_cancelled `jc:<app>` (carries `tier`, `compensation_inr`, `under_review`); worker_unaccepted `unacc:<app>`; swap `swap:<app>`; compensation paid-prompt `cpp:<rec>`, received `cr:<rec>` and `crauto:<rec>:e|w`; compensation_reminder `comprem:<rec>:<3-day bucket>`; job_published `published:<job>`; job_held `held:<job>`; job_removed; backup_released `brel:<app>`; rate/paid prompts and reminders (S6 content, they already enqueue).

## 2. What is missing

1. **Delivery**: Edge Function `push-dispatcher`, the DB claim/complete/drop-token functions, FCM credentials, local fake FCM.
2. **Device tokens**: `register_device`, `unregister_device` (second user on same device).
3. **In-app centre RPCs**: `list_notifications`, `unread_count`, `mark_notifications_read`, `delete_notifications`.
4. **Employer approval events (D30)**: `admin_approve_employer`, `admin_reject_employer`, `admin_set_hiring_pause` write no notification today, and the type enum has no value for them. The app only learns from `get_me` (SLICE0_LOG: "No push or SMS").
5. **Rescue gaps**: no in-app note when no jobs are open (BACKLOG asks for one; today `start_rescue` writes nothing); no `rescue_jobs` RPC (spec only) for the push tap target, although the feed already ranks rescue first.
6. **Compensation owed to the worker at cancel time**: today the worker is told through `job_cancelled`/`worker_unaccepted` payload (`compensation_inr`). A separate `compensation_owed` only fires after an emergency review resolves (`s5a_admin`, `s5a_review_scope`). That is probably enough (see section 3 and question 5).
7. **Push text**: no templates exist anywhere; no per-user "hide sensitive content" setting exists (ARCH L-11 promises it).
8. **Still-coming wording split**: one type `confirm_attendance` serves the 28 h prompt and the late "plain reminder plus Yes". The payload does not say which. Needs a `kind` key (`prompt` / `late`), already in the allow-list.
9. **Job edit events** (`job_edited`, `job_edit_reconfirm`): no writer because `edit_job` is slice 5a round 2, which is not approved. Keep them out of 5b.
10. Mobile: Firebase packages, permission in context, token registration on login/refresh/logout, centre screens with unread badge, deep links, battery-optimisation onboarding, foreground handling.

## 3. Notification event list

"Exists" means the writer is already in a migration. Payload keys must stay inside the C9 allow-list unless noted.

| # | Event | Recipient | Type | Idempotency key | Status |
|---|---|---|---|---|---|
| 1 | Application received | employer | application_received | `apply:<app>:<apply_count>` | exists |
| 2 | Accepted (confirmed) | worker | application_accepted | `acc:<app>` | exists |
| 3 | Accepted as backup | worker | application_backup | `bk:<app>` | exists |
| 4 | Rejected | worker | application_rejected | `rej:<app>` | exists |
| 5 | Promoted from standby | worker | backup_promoted | `prom:<app>` | exists |
| 6 | Job cancelled by employer (+ amount, tier, under review) | each accepted, backup and pending worker | job_cancelled | `jc:<app>` | exists. Backups get it but no rescue. |
| 7 | Un-accepted | worker | worker_unaccepted | `unacc:<app>` | exists |
| 8 | Unconfirmed swap to standby | worker | application_backup (`reason`) | `swap:<app>` | exists |
| 9 | Compensation owed (under review resolved) | worker | compensation_owed | check key in `s5a_admin` | exists, only after emergency review |
| 10 | Compensation paid, "I received it?" | worker | compensation_paid_prompt | `cpp:<rec>` | exists |
| 11 | Compensation received / auto-settled | employer, worker | compensation_received | `cr:`, `crauto:<rec>:e|w` | exists |
| 12 | Compensation reminder every 3 days | employer | compensation_reminder | `comprem:<rec>:<bucket>` | exists (uses `now()`, see section 9) |
| 13 | Employer approved (first approval) | employer | **employer_approved** (new) | `empappr:<employer>:<details_version>` | **missing** |
| 14 | Employer refused (payload `reason` is a code only) | employer | **employer_refused** (new) | `empref:<employer>:<details_version>` | **missing** |
| 15 | Re-check passed or refused change | employer | employer_approved / employer_refused with `kind=recheck` | same keys | **missing** |
| 16 | Hiring paused / resumed | employer | **hiring_paused**, **hiring_resumed** (new) | `pause:<employer>:<pause_row or epoch bucket>` | **missing** |
| 17 | "Still coming?" prompt | worker | confirm_attendance (`kind=prompt`, or `late`) | `confirm:<app>` | exists, add `kind` |
| 18 | Job reminder 3 h before | worker | job_reminder | `remind:<app>` | exists |
| 19 | Worker unconfirmed flag | employer | worker_unconfirmed (`has_backup`) | `unconf:<app>` | exists |
| 20 | Attendance reminder +24h, +48h | employer | mark_attendance_reminder (`n`) | `attn1:`, `attn2:<job>` | exists |
| 21 | Auto-completed at +72h | employer | job_auto_completed | `autoc:<job>` | exists |
| 22 | Same-day rescue with jobs | worker | same_day_rescue (`count`, `day`) | `rescue:<worker>:<source job>` | exists |
| 23 | Same-day rescue, none open: in-app note, no push | worker | same_day_rescue with `count=0` | same key | **missing**; row is written with `push='skipped'` |
| 24 | Job removed / published / held | employer | existing types | existing | exists |

Re-promotion edge: if a promoted application is later released and promoted again, `prom:<app>` would suppress the second push; the 5a design already treats an application as promoted once. Note it, do not change it.

A rescue duplicate for two different source jobs on the same day gives two pushes (two different cancels). Acceptable and matches "one per cancel"; the feed boost window is one per (worker, day).

## 4. Device tokens

Existing table is right: token is the primary key, so one token has one owner.

- `register_device(p_token text, p_platform text, p_app_version text)`: onboarded caller; `INSERT ... ON CONFLICT (token) DO UPDATE SET user_id = caller, platform, app_version, last_seen_at = clock()`. This is what moves a token from user A to user B on a shared device: A stops receiving at once, with no cooperation from A's session. Validate length (cap 4096) and platform; rate limit (30 a day per user); keep at most 5 tokens per user (evict oldest by `last_seen_at`).
- `unregister_device(p_token)`: deletes the row only `WHERE user_id = caller`, so a stale old session cannot remove the new owner's token. The app calls it before sign-out; if offline, the next login's `register_device` steals it anyway.
- Never returned to any client. Token strings never in logs or error text (add to the leak scan).
- Dispatcher drops a token on FCM `UNREGISTERED`/`INVALID_ARGUMENT`. Retention (60 days) already exists.
- Test: A registers T, B registers T on the same device, an A event goes to the fake FCM and must not carry T; B's does. A's `unregister_device(T)` after B's registration deletes nothing.

## 5. In-app centre RPCs (all `authenticated`, SECURITY DEFINER, own rows only, no table DML)

- `list_notifications(p_limit int default 30, p_before timestamptz default null, p_before_id uuid default null, p_unread_only boolean default false)` returns `id, type, payload, created_at, read_at` newest first, keyset on `(created_at, id)`, max 50. Returns only the closed key set already granted.
- `unread_count()` returns int, uses a partial index `(user_id) WHERE read_at IS NULL` (new).
- `mark_notifications_read(p_ids uuid[] default null, p_up_to timestamptz default null)` : specific ids, or "mark all up to now". Own rows only, idempotent, returns count changed. Max 100 ids.
- `delete_notifications(p_ids uuid[])`: own rows only. Deleting a `confirm:` row while the swap check looks at it: the N-14 check requires `push='failed' and read_at is null`, so a deleted row simply counts as delivered; acceptable, note it.
- No Realtime in this slice. The app refreshes on open, on pull-down, every 60 s (D28 pattern) and when an FCM data message arrives. Realtime is not in any migration today (ARCH said "Realtime on notifications only"; recommend dropping it for the pilot).
- Flip the seven catalogue rows to `written` in the same migration (CI gate 9).
- Permission-denied case: the centre reads the table, not FCM, so it works with push off. Server cannot know if the OS permission is denied, so the dispatcher only learns "no token" and sets `push='skipped'`.

## 6. Edge Function `push-dispatcher` and secrets

Design (ARCH 5.3 and 3.10 stand; the details below fill the gaps).

- **Trigger**: existing `push-kick` cron every minute POSTs when a row is `pending` and `push_next_at <= now()`. This meets "within 1 minute" worst case about 60 s plus run time. If the founder wants a tighter promise, add a `pg_net` call from a trigger on insert (kick on write); recommended default is no: cron only, and say "within about a minute".
- **Claim** (service-only SQL function, `FOR UPDATE SKIP LOCKED`, limit 100): selects pending rows, sets a 2-minute lease (`push_next_at = now() + 2 min`, `push_attempts + 1`) so a crash leaves the row retryable, returns `id, user_id, type, payload, tokens[]` (tokens of that user seen in the last 60 days, newest 5) and, only when the user allows details, the job title.
- **Send**: render English template by `type` (section 7), FCM HTTP v1 one request per token, collapse key per job for application_received. Success on any token marks `sent`. No tokens marks `skipped` (in-app only). `UNREGISTERED` drops the token. 5xx/429/timeout schedules retry 30 s, 2 m, 10 m, 1 h; attempt 5 marks `failed` with a short `push_error_code` (already 40 chars, codes only).
- **Complete** (service-only SQL function) writes the state. Idempotent: completing an already `sent` row is a no-op, so a double run cannot double count.
- **Access**: the function runs with `verify_jwt = false` and does its own check: constant-time compare of `Authorization: Bearer <PUSH_FN_KEY>` to the secret, or a JWT whose `role` is `service_role`. No secret, wrong secret, anon or authenticated JWT gets 401 with an empty body. It never takes ids from the request; it works only from the claim. Reaches the database through `SUPABASE_DB_URL` (a direct connection), so no service-only RPCs are exposed to PostgREST. Claim/complete/drop functions live in `app_private` with `REVOKE ALL FROM PUBLIC, anon, authenticated`.
- **Secrets**: Vault `push_fn_url`, `push_fn_key` (cron side, already designed). Function env: `PUSH_FN_KEY`, `SUPABASE_DB_URL`, `FCM_SERVICE_ACCOUNT_JSON` (Firebase), optional `FCM_API_BASE` and `FCM_TOKEN_URL` overrides **honoured only when `FMW_ENV=local`** so a hosted function cannot be pointed at a fake. Nothing in git, nothing in `supabase/config.toml`; local values live in an untracked env file and `seed_local.sql` (nothing local-only in migrations, per the existing rule).
- Other service-only functions that exist later (`account-purge` etc.) get the same helper and the same three-case test.

### Fake/loopback dispatcher for tests (no push provider locally)

1. `scripts/local/fake_fcm.js` (new, dev-only, no npm package needed): listens on `127.0.0.1:<port>`, answers the OAuth token URL with a fake token, accepts `POST /v1/projects/<id>/messages:send`, records every request in memory, exposes `GET /sent`, `POST /reset` and `POST /behave` (per-token: ok, 404 UNREGISTERED, 429, 500, timeout). The real `push-dispatcher` code runs unchanged against it via `FCM_API_BASE` and `FCM_TOKEN_URL`.
2. Layer A, pgTAP (no HTTP): claim returns pending rows and leases them; complete sets states; backoff schedule; 5 attempts then `failed`; `skipped` with no token; dedupe; token move; two claimers do not get the same row.
3. Layer B, API tests in `tests/api/` (Node, existing helper): start the fake, serve the function, make real events through RPCs, call the function with the key, assert on `/sent`: right token, right text, no forbidden content, retry after a forced 500, token dropped after a forced 404, and the three rejections (no secret, wrong secret, anon key).
4. Layer C, mobile: a `PushGateway` interface in Dart with a fake that injects a "notification tapped" payload, so deep-link tests need neither Firebase nor a device. One real-device pass with a real Firebase project is a founder gate at the end.

## 7. Push text rules

- Templates live in the function, keyed by `type`, English only (D5), keys in a table so Malayalam can be added later.
- Inputs are the payload allow-list only (ids, counts, codes, dates, rupee amount) plus, when allowed, the **job title and employer label**. Never: phone, WhatsApp, address text, landmark, coordinates, worker names, free-text notes, cancel reason text.
- Two hard guards, both tested: (a) the C9 allow-list already blocks bad payload keys at enqueue; (b) the renderer runs a scanner over the final title and body: any run of 6 or more digits, a `+91`, an `@`, or the sealed address text makes it fall back to the generic text for that type.
- "Hide sensitive content": a stored per-user flag (new column on the profile or a small settings row, written through `update_profile`), default **off in the pilot but generic text by default for money and approval types**. With it on, every push is "You have an update in Find My Work" with no job title, no amount. The data payload is only `type`, `notification_id`, `job_id` (opaque ids; the app fetches details after the tap).
- Android channel visibility = private so the lock screen shows the generic line for money and approval pushes.
- Examples: "You are confirmed for a job. Open to see details." not "Confirmed at 14 MG Road". Rescue: "3 jobs are open today near you" (no addresses). Cancel with money: "A job was cancelled. Compensation of Rs 150 is owed." only when hide is off.
- Test: render every type with hostile fixtures (title "Call 9999912345", address-like text, a 64-char string) and assert none appear.

## 8. Time-travel tests via `app_private.clock()`

pg_cron cannot be time-travelled, so the tests call the cron functions directly after `set local app.test_now = ...` (the existing pattern in 050). Plan:

- Acceptance leads 40 h, 28 h, 27h59m, 12 h, 2 h (BACKLOG): assert `confirm_prompt_due_at`, `unconfirmed_flag_due_at`, `reminder_due_at` per ARCH 4.1 table, then run `cron_confirm_requests`, `cron_unconfirmed_flags`, `cron_reminders` at, just before and just after each due time; exactly one row each, none for backups, none after start, none for a worker who tapped Yes. 050 already has T12, T12b, T12c; extend with the five named leads rather than duplicate (check what 050 covers first).
- E-03 same-day: job today, accepted 20 min ahead: prompt now, no flag, no reminder; a delayed tick still fires once.
- Attendance: +23h59m no row, +24h one row, +48h second row, +72h auto-complete; never twice on repeat runs.
- Rescue: cancel at 23h59m (tier 1) pushes, at 24h00m (tier 0) does not; none open gives a `count=0` skipped note and no push; rescue window ends at IST midnight (test 23:59 and 00:00 IST); a backup gets no rescue; a duplicate cancel call gives one row.
- Dispatcher timing uses **real** `now()` (push_next_at, leases and backoff are infrastructure, not business rules), tested by editing `push_next_at` directly. Do not route `claim` through `clock()`: a far-future test clock would make rows never due.
- "Within 1 minute" proof: the cron expression is asserted from `cron.job`, and a Layer B test measures event to fake-FCM receipt with the dispatcher called once (should be a second or two).

## 9. Small defects found while reading (fix in this slice, cheap)

- `cron_payment_nudges` uses `now()` for the compensation reminder age (`created_at < now() - 3 days`) while the paid reminder uses `clock()`; align so the clock tests can reach it. Created_at itself defaults to `now()`, so the test must set `created_at` directly.
- `run_job_lifecycle` reminders fire up to 10 minutes late (10-minute cron). Acceptable; say so in the acceptance note, or run it every 5 minutes.
- `notifications` has no index for unread counts; add the partial index.
- `start_rescue` is called for every tier >= 1 including emergency-under-review cancels. Confirm that is wanted (question 6).

## 10. Migration plan (new numbers 20261203xxxxxx, pgTAP suite 230; nothing run yet)

1. `20261203000100_s5b_types.sql`: `ALTER TYPE notification_type ADD VALUE` for `employer_approved`, `employer_refused`, `hiring_paused`, `hiring_resumed` (own file, same reason as `s2_notification_types`; the new values cannot be used in the same transaction).
2. `20261203000200_s5b_centre_devices.sql`: the seven RPCs, unread partial index, `register_device` limits, flip the seven catalogue rows to `written`, grants, add `rescue_jobs` (calls `find_rescue_jobs` for the caller's active window; safe fields only).
3. `20261203000300_s5b_events.sql`: `CREATE OR REPLACE` the D30 admin functions to enqueue 13 to 16; `start_rescue` writes the `count=0` skipped note; `confirm_attendance` cron adds `kind`; helper `app_private.enqueue_note_only` (a separate function, not a new signature, so no old call breaks); payload allow-list gains `recheck` if needed.
4. `20261203000400_s5b_push_dispatch.sql`: `push_claim_batch`, `push_complete`, `push_drop_token` in `app_private`, revoked from every client role; hide-details setting column; `apply_retention` clears push state after 30 days.
5. Outside migrations: `supabase/functions/push-dispatcher/`, `supabase/config.toml` function entry (`verify_jwt = false`), `scripts/local/fake_fcm.js`, local env file template, `tests/api/` suite, seed additions for local Vault keys.
6. Docs: BACKLOG S5b (the AC list mentions `job_edited` and `un-accepted`, align), ARCHITECTURE section 5.3 (direct DB URL, not PostgREST), COMMANDS.

Each migration is additive and re-runnable on a reset; no table rewrite, no backfill (old notifications stay as they are). Rollback is a forward fix; the enum values cannot be dropped, which is fine.

## 11. Tests that will break or need edits

- `060_grants_gates` (CI gate 9 and the `notifications.push` column privilege check): catalogue rows flip, new functions need revoked grants.
- `140_pii_changes` (C9 payload allow-list and `push_error_code` checks): if allow-list keys change.
- `030_cancel_tiers_compensation`, `210_s5a_money`: anything asserting "rescue pushes only when jobs exist" or counting notification rows; the new zero-count note adds a row with `push='skipped'`. ARCH test T-D15 says the same.
- `050_completion_lifecycle` (11 hits) if `cron_payment_nudges` changes; rows for `confirm_attendance` gain a `kind` key.
- `220_employer_approval`: counts of notifications after approve/refuse/pause will rise; also its catalogue check.
- `070_rls_matrix`: add the new functions and the token table (no client path).
- Mobile: `alerts_screen`, `employer_alerts_screen`, `app_shell` and router tests (the "No alerts yet" placeholder goes), release manifest check (`scripts/ci/check_release_manifest.js`) because Android gets `POST_NOTIFICATIONS` and Firebase config.
- New: pgTAP 230, API suite for the dispatcher, Dart tests with the fake push gateway.
- Concurrency suite: add one case (two dispatcher claims, two registrations of the same token).

## 12. Slice size

Backend alone (migrations, suite 230, function, fake FCM, API tests): **about 5 to 7 days**. Mobile (Firebase packages, permission in context, token lifecycle, centre screens with unread badge and deep links for about 20 types, foreground handling, battery-optimisation onboarding, screenshots): **about 5 to 8 days**. Real-device pass with a real Firebase project: 1 to 2 days, blocked on the founder. Total **11 to 17 days**, consistent with the BACKLOG "realistic 10 to 16", slightly above it if the centre has all D30 states. Recommend splitting: **5b-1 backend + centre + loopback tests** (no Firebase needed, founder can see an in-app centre), **5b-2 Firebase push and real-device proof**. Slice 5b must ship before real workers (D29).

## 13. Verify first (not read in full or not run)

- Existing key for `compensation_owed` in `s5a_admin`/`s5a_review_scope`.
- What 050 already asserts for T12/T12b/T12c, to avoid duplicate tests.
- Whether `confirm_attendance` sets `confirmed_at` at acceptance for trusted employers (affects whether the prompt is sent to them).
- `admin_approve_employer/reject/pause` current bodies before editing (they are the newest definitions, in `s30_admin`).
- Whether the installed Supabase CLI serves Edge Functions locally with `SUPABASE_DB_URL` set and Deno import of a Postgres client works offline (needs a one-off package fetch; flag it for approval).

## Founder questions (plain English, each with my recommended default)

1. **Firebase project.** Will you create a free Firebase project (and give me the test-only setup files) when we reach the real-phone step? Default: yes, later; build and prove everything first with a pretend push server on the laptop, and treat real phone delivery as the last gate.
2. **Split the slice?** Do you want 5b in two parts, first the in-app Alerts centre plus the pretend push test, then real Firebase push? Default: yes, two parts, so you can see Alerts working early.
3. **New packages.** Approve `firebase_core` and `firebase_messaging` for the app, and one small Postgres library for the push function? Default: yes, exact versions pinned, downloaded only when the work starts.
4. **What a lock-screen push may say.** Default: never a phone number, address, name or reason. Job title is allowed, money amounts are allowed. A "Hide details" switch makes every push just "You have an update". Switch off by default for pilot. OK?
5. **Compensation owed message.** Default: the worker gets one message at cancel time that already says "Rs X owed" (the existing cancel message), not a second one. OK, or do you want a separate message too?
6. **Rescue after an emergency cancel.** When an employer's cancel is flagged as an emergency and held for your review, should the booked worker still get the same-day rescue push now? Default: yes, the worker is not at fault and the rescue only lists other jobs.
7. **Speed promise.** Default: pushes arrive within about a minute (the schedule ticks once a minute). Is that enough, or do you want a faster instant trigger (more moving parts)?
8. **Employer approval pushes.** Default: the employer gets a push when approved, refused, paused or resumed, saying only that "there is an update on your account", with the details inside the app. OK?
9. **Job edit messages.** Default: not in 5b, because job editing (round 2) is not approved. They arrive when round 2 does. OK?
10. **Notifications age.** Default: keep in-app notifications 90 days (already the rule), push delivery details 30 days. OK?
