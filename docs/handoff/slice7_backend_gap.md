# Slice 7 backend gap analysis (safety, account deletion, store compliance)

Planning only. Read: BACKLOG Slice 7 and Before-real-pilot, DECISIONS D3 D8 D15 D22 D26 D30 D32, ARCHITECTURE 3.x (identity, deletion re-auth), 6.4, 6.5, 7.x, Appendix B, SECURITY_REVIEW (H-07, M-04, M-05, M-11, M-12, M-13, M-15), SECURITY_REVIEW_v0.2, PII_SECURITY_NOTES (F-02, F-19), STATUS, SLICE0_LOG, and migrations up to 20261205000500. The database was not started or queried; everything below is from the files.

## 1. Headline

Slice 7 is mostly NOT built, but the foundations are good. Tables, enums, indexes, RLS policies, the block helper and the ban-at-sign-up check are all there from the S0 baseline. Every S7 function is still a catalogue row marked `spec_only` (`report_content`, `block_user`, `unblock_user`, `list_blocks`, `export_my_data`, `request_account_deletion`, `cancel_account_deletion`, `admin_resolve_report`, `admin_flag_minor`, `admin_user_action`) and `purge_user` has no body. The real risk is not the report and block functions (small). It is **purge completeness**: since the S0 purge design, about 20 new tables and columns arrived (approval, change requests, notifications with job titles, devices, cancel and removal reasons, disputes, paid, rating windows). The purge list must be rebuilt from the live schema, and a test must stop it rotting.

Two conflicts to settle (questions 4 and 5): ARCHITECTURE says deletion is refused near a booked job, BACKLOG says it counts as a late cancel; ARCHITECTURE puts re-auth in an Edge Function, but it can be pure SQL.

BACKLOG says 6 to 9 days. This analysis says about 10 to 12 agent-days across backend, admin and app. Recommend two rounds like D32 (section 11).

## 2. What exists (do not rebuild)

| Area | Exists | Where |
|---|---|---|
| `reports` table | reporter, target job or user (CHECK one only), reason enum, details (cap 300, C13), status open/reviewing/actioned/dismissed, `counts_toward_hold`, unique per (reporter, target), queue index. Reporter reads own rows only; reviewer columns hidden | 000200, 000300, pii_schema |
| Report reasons | enum: scam_or_fee, fake_job, harassment, adult_content, underage, wrong_info, no_show_or_nonpayment, other | 000100 |
| `blocks` table | (blocker, blocked), reverse index, own-row read policy, `app_private.is_blocked_either(a,b)` | 000200, 000300 |
| Block honoured on reads and writes | RLS on jobs, employer storefront, applications; `NOT_FOUND`/`JOB_NOT_FOUND` in apply, decide, get_contact, withdraw, feed, get_job, list_applicants, my lists, compensation contact (`'none'`), promotion | 000300 and later |
| Account status | enum active, suspended, banned, pending_deletion, deleted; `suspended_until`; `deletion_requested_at`; `is_active_user` honours status and suspension; `assert_active` raises `ACCOUNT_INACTIVE` in every RPC; `get_me` works in any state | 000100, 000400 |
| Banned phone hash | `app_private.identity_flags(phone_hmac, kind, carry, expires_at, pepper_v)`; kinds ban, minor_attempt, age_gate_fail, reliability_carry, comp_owed; `phone_hmac()` fails closed without the pepper; `handle_phone_confirmed` makes a banned or minor_attempt phone sign up as `banned` and applies the reliability carry once | 000200, 000500 |
| Age gate | DOB immutable, 30-day cooldown, 3 failures permanent | 000400 |
| `deletion_ledger` | (user_id, requested_at, purged_at) | 000200 |
| Purge hooks | `kick_account_purge` (no-op without secrets), `reliability_events` delete allowed only with `app.purge = on`, cascades noted for activity_days, cancel_reasons, removal_reasons | 000500, 000200 |
| Retention | `apply_retention` short-lived parts incl. notifications 90 d, push detail 30 d, devices 60 d, rate_events, report details nulling, cancel and removal reasons 180 d, expired flags | latest 20261203000400 |
| Admin | `admin_roles` (admin, moderator), `is_admin` aal2 live, fresh-code check `REAUTH_REQUIRED`, audit log (append-only, guard on phone shapes), `admin_approve_job`, `admin_remove_job`, `admin_set_hiring_pause` (D30), employer approve/reject, `admin_reveal_safety_phone`, disputes list/resolve, dashboard counts, audit viewer | various |
| Employer trust | an employer with an `actioned` report is excluded from the trusted tier (000400 line 175) | 000400 |
| In-app legal | `legal_text_screen.dart` and consent screen exist in the app | mobile |
| Test scaffolding | pgTAP 010 to 270, API tests with surface contract JSON, concurrency T1 to T8, CI gates 8 and 9 (catalogue honest) | tests |

## 3. What is missing (the work)

1. Functions with no body: `report_content`, `block_user`, `unblock_user`, `list_blocks`, `request_account_deletion`, `cancel_account_deletion`, `admin_resolve_report`, `admin_user_action`, `admin_flag_minor`, plus new `admin_list_reports`. `export_my_data` is also catalogued for S7 but the BACKLOG Deferred list defers it (question 13).
2. `app_private.purge_user`, the nightly runner, and the purge registry plus completeness tests.
3. Auth-side cleanup: `auth.sessions`, `auth.refresh_tokens`, `auth.identities`, `auth.audit_log_entries` (phone in every row, F-02), MFA rows, then `auth.users`.
4. Sweep of block errors on paths not yet covered (section 5.3).
5. Auto-hold mechanics: credible-reporter test, weekly cap, established-employer ping, release memory.
6. Admin site screens (section 9) and a dashboard tile.
7. Demo reviewer login and seed (section 10).
8. Security pass M2 (section 10).

## 4. Reports

**`report_content(p_target_type, p_target_id, p_reason, p_details default null)`**, any onboarded user, 10 a day (rate event, 7.1). Rules:
- Reason is checked against the enum. UI shows six chips mapped to the enum: scam and fee asked both map to `scam_or_fee`; inappropriate maps to `adult_content` or `harassment` (one chip "Inappropriate or unsafe", stored as `harassment`; recommend adding nothing to the enum); underage; unpaid maps to `no_show_or_nonpayment`; other. `fake_job` and `wrong_info` stay for admin use and later UI.
- Details: optional, 300 chars, phone numbers stripped (reuse the phone-shape pattern from migration 20261123000600) and digit runs of 8+ removed. Never raise on bad text; scrub and store. No screening rejection.
- Target must be reachable by the reporter (job visible to them, or a user they share an application or job with), else `NOT_FOUND`. Stops probing of user ids. Own job or self returns `NOT_FOUND`. A blocked pair can still report (reports are the escape hatch), through a path that does not reveal the block.
- Duplicate report (unique index) returns `{ok:true}` as if new, no second row, no count change. No oracle.
- Return `{ok:true}` only. Reporter gets no status of others.
- Entry points to build: K05 job detail, K09, applicant card, K15, E15 (UX_FLOWS lines 2196 and 2781). Paid "Not yet" help sheet already mentions Report.

**Credible reporter (M-11)**, evaluated at insert and stored in `counts_toward_hold`: account at least 7 days old, at least one prior accepted application (as worker) or one accepted applicant on their own job (as employer), not blocked by the target employer, and not a "frequent false reporter" (3 or more dismissed and over half of their reports dismissed). All numbers in `app_config` (key `safety.report`).

**Auto-hold:** after insert, in the same transaction, lock the job row first (lock order), count distinct counted reporters with open reports. At 3 or more:
- Employer is "established" (config: approved and at least N completed jobs, default 5): no hold. Write an audit row and mark the report `priority`; the admin dashboard shows a "Founder ping" list. No push to the founder in the pilot.
- Else if this employer already had its cap of auto-holds this week (default 2): no hold, same ping.
- Else set the job moderation to held with reason code `reports`, audit, notify the employer with the existing generic held wording. No shadow-ban.
- `job_private` or `jobs` gets a `report_hold_released_at`; after an admin releases, only reports newer than that count, so the same three cannot hold it again.

**Important side effects to decide before building (question 7):** a held job (`moderation_status <> 'clear'`) today stops `get_contact` for confirmed workers and stops the Still-coming prompts (`cron_confirm_requests`), and 66 places test `moderation_status = 'clear'`. A report-hold on a job with confirmed workers would strand them. Recommended: auto-hold only hides the job from the feed and blocks new applications; confirmed workers keep contact and prompts (the same idea as D30 hiring pause). This needs a separate marker (for example `report_held_at`) rather than reusing `moderation_status`, plus a check of every `clear` test. Bigger than it looks (about 1 day including tests).

**User reports:** no auto-action on users. `underage` report from any counted reporter puts the user at the top of the admin queue. Report on a user never hides them.

**Admin RPCs:** `admin_list_reports(status, cursor)` (job or user summary, reason, counted flag, how many open reports on the target, credibility yes or no, scrubbed details; no reporter name or phone, reporter id only in a detail call with an audit row), `admin_resolve_report(report_id, outcome, note_code)` outcomes actioned or dismissed (an actioned report feeds trust demotion, N-05, already wired). All aal2; resolve needs fresh code.

## 5. Block

**`block_user(p_user_id)`**, `unblock_user`, `list_blocks` (name shown as the app's neutral display name only). 50 a day. Target must be reachable like reports, else `NOT_FOUND`. Cannot block self or an admin account. Idempotent.

### 5.1 What a block does, in one transaction (lock order: job rows by id, application rows by id, then advisory per user)
- Pending applications between the pair: withdrawn. To the blocked side they look like a closed job (same alert wording as an ordinary close; no word "blocked").
- Confirmed or accepted applications between the pair: cancelled. See question 6 for money and reliability. Recommended: no reliability penalty to anyone, an `excused` marker, no D15 compensation created by the block itself, but any compensation record that already exists stays owed and still auto-settles at 7 days. Block never erases a debt.
- Standby promotion, rating windows and paid prompts for cancelled slots follow existing cancel paths; reuse the existing cancel internals rather than writing a second copy.
- Contact: `get_contact` and the compensation contact already deny on `is_blocked_either` (exception B included, line 75 of 5a money). Verify with an end-to-end test, as the acceptance asks.
- Notifications: unread alerts naming the pair's jobs removed for both sides.

### 5.2 Identical errors (M-04)
Rule: for the blocked party every response is byte for byte the same as a missing or closed row (same code, message, hint, shape, status). Confirmed already for apply, decide, get_contact, withdraw, get_job, feed and list_applicants. To audit and fix (step 0 of the build): `confirm_attendance`, `confirm_paid`, `submit_rating`, `dispute_attendance`, compensation RPCs (`employer_mark_compensation_paid`, `confirm_compensation_received`, `waive_compensation`), `unaccept_worker`, `mark_attendance`, `complete_job` for blocked slots, `get_job_location`, `get_public_profile`, `get_ratings`, notification payload reads, `my_applications` and `my_compensation` rows. Also timing: no extra work only on the blocked path that is visible to the client.

### 5.3 The test that proves it
Catalogue-driven test: for every public function that takes a job, application, compensation or user id, call it as the blocked party and as a stranger with a random id, and assert the error JSON is identical. A new function without an entry fails CI (same style as gate 9). Include the four-way matrix: blocker, blocked, banned, deleted counterparty. Deleted counterparty must return an error, not nulls (`get_contact` already raises `NOT_ACCEPTED`; add the same expectation for every list that shows a name: a purged counterparty shows a neutral name such as "Former user", never null and never a 500).

### 5.4 Ratings, existing history
A block after a completed job does not delete a rating either way. Ratings between a blocked pair are still submitted and revealed on schedule but never expose each other's identity (already true: month only, no names). Default, low risk.

## 6. Account deletion

### 6.1 Request (`request_account_deletion`)
- **Fresh OTP, done in SQL.** The app asks the user to verify a new SMS code for their own number (normal `verifyOtp`; the new session gets a new `amr` entry with a fresh timestamp). The RPC reads the `amr` claim in the JWT and requires the newest `otp` entry to be 5 minutes old at most. A refreshed token keeps the old `amr` time, so a stolen refresh token fails. No Edge Function needed; the same call will work from the future web deletion page with the same code (Play requirement, Before real pilot). Verify with a real local GoTrue round trip in the API test (T-M "refreshed token cannot delete"), plus a pgTAP test that forges claims.
- State: `account_status = pending_deletion`, `deletion_requested_at = now()`. The account is inaccessible at once: `assert_active` blocks every RPC except `get_me`, `cancel_account_deletion` and `get_public_config`; jobs and profile disappear (`is_active_user` already hides them). Do **not** use the Auth ban flag, or the user could not sign in to cancel.
- Revoke sessions in SQL: delete the user's rows in `auth.sessions` and `auth.refresh_tokens` (the definer function already deletes from `auth.users` in `purge_unconfirmed_users`; verify the same rights work for these tables in step 0). Access tokens last up to an hour, but the status gate makes them useless immediately. Device tokens deleted.
- Side effects, in job-id order: pending applications withdrawn; booked (accepted, confirmed) future slots cancelled as the worker. If the job starts in under 24 hours it is recorded as a late cancel on the normal reliability path (BACKLOG; question 4). The employer's open and confirmed jobs cancelled with the D15 tiers (compensation computed as normal, and the existing `comp_owed` identity flag written if unsettled). Standby promotion and rescue pushes work as usual for affected workers (existing paths; the alert text must say "job cancelled", never "account deleted").
- Refusals (stable codes): employer owes unsettled compensation (`COMPENSATION_OWED`). Worker owed money may still delete (their choice; record stays 24 months). Idempotent on repeat.
- Reply shows the purge date.

### 6.2 Cancel
`cancel_account_deletion`: exempt from onboarding and consent checks (M-12). Only from `pending_deletion` and before purge; sets active. Does not restore cancelled jobs or applications (the confirm screen must say this). The user signs in with the normal OTP; `get_me` routes them to a "deletion pending, cancel?" screen.

### 6.3 Purge (`app_private.purge_user`, nightly `run_account_purge`)
- Cron picks `pending_deletion` with `deletion_requested_at < now() - 7 days` from the database only; up to 20 per run; each user in its own transaction with its own exception block, so one failure cannot block the rest; errors go to the audit log as codes. Idempotent and resumable. Recommend running purge as plain SQL on pg_cron (no Edge Function), replacing the `kick_account_purge` HTTP ping; photos are off in the pilot, so the Storage step is a check that the folder is empty (an Edge Function is needed only when photos return; question 5).
- Order: compute the phone HMAC from `auth.users.phone` first, write identity flags and ledger, delete private data, scrub the profile to a tombstone, delete auth rows, last step `auth.users`.
- **Purge registry:** new table `app_private.purge_registry(schema, table, column, rule, note)` with rules `delete`, `anonymise`, `retain_until_<n>_months`, `tombstone_ref`. `purge_user` is driven by it where possible.

### 6.4 Rebuilt purge list (from the live schema; suggested rules)

| Data | Rule |
|---|---|
| `profiles` | tombstone: status `deleted`, names, area, flags blanked, row kept so FKs and ratings point at it |
| `seeker_profiles`, `employer_profiles`, `profile_private` (DOB, name), `employer_private` (address, pin) | delete |
| `place_centres` (by `owner_id`, with `app.purge = on`) | delete |
| `job_private`, job text and exact location of their jobs (blank `title`, `description`, `requirements`, `address_hint`; keep category, pay, dates for metrics) | blank or delete |
| `applications` (as worker) | keep skeleton, null messages and dispute reason text |
| `ratings` | keep, ratee or rater is the tombstone (C15 accepted, month-only) |
| `reputation`, `employer_trust`, `activity_days`, `rate_events`, `reputation_dirty`, `rescue_windows`, `saved_searches` | delete |
| `reliability_events` (with purge flag) | delete after aggregating into the identity flag carry |
| `employer_incidents` | delete after aggregating (late-cancel count into the carry) |
| `compensation_records` | keep until settled and 24 months (money record, two parties); no names |
| `cancel_reasons`, `removal_reasons` | delete (medical or safety text) |
| NEW: `employer_approval`, `employer_change_requests` (old and new name, address, pin), `employer_verification_records` | delete (keep only the tiny approved or refused code in the audit log) |
| NEW: `notifications` (job titles, amounts, rating text) | delete all of the user's rows |
| NEW: `device_tokens` | delete |
| NEW: slice 6 columns on `applications`: `paid_*`, `dispute_*`, `rating_basis_at` | keep as record, no free text exists (fixed reasons) |
| `consents` | retain 12 months after deletion (counsel to confirm) |
| `contact_reveals` (both ids) | retain 12 months, ids only |
| `reports` filed by the user | keep row, null details; reports about the user keep until 24 months after resolution |
| `audit_log` | retain (codes and ids only; the guard already blocks phone shapes) |
| `blocks` (both directions) | delete |
| `identity_flags`, `deletion_ledger` | written (below) |
| `auth.identities`, `auth.sessions`, `auth.refresh_tokens`, MFA tables, one-time tokens, `auth.audit_log_entries` (phone in `payload`), `auth.users` | delete explicitly |
| Storage (avatars, folder prefix) | delete by prefix; empty in the pilot |
| `net._http_response` and Edge logs | check no PII (push bodies carry none, D31) |

### 6.5 Completeness test (the acceptance asks for a scan of all tables)
Three layers:
1. **Structural gate (CI):** every column that holds a user id, in every schema, must have a registry row. A new table without one fails the build.
2. **Sentinel scan:** a pgTAP test creates a user in both roles with a unique sentinel in every text field the API allows (name, bio, address, job text, application message, report details, cancel reason, change request fields) and the user's phone and UUID. After purge it scans all text, jsonb and bytea columns in `public`, `app_private`, `auth` and `storage` for the sentinel, phone digits and the UUID. Allowed hits are exactly the retained list. Also checks `auth.audit_log_entries` for the phone.
3. **Read-path test:** after purge, every read function called by a counterparty works and shows a neutral name (surface JSON contracts for both roles).

### 6.6 Banned or deleted phone (H-07)
Mostly built. Missing pieces:
- `admin_user_action(ban)` writes the `ban` flag at ban time (so a banned user who then deletes the account stays banned), `restore` removes it.
- Purge writes the `reliability_carry` (counts of no-shows and late cancels, and employer late-cancel count), `comp_owed` if the user was an employer who owes, and keeps any `ban` or `minor_attempt` flag. Carry is an upsert that replaces the count (idempotent, N-10). Flags are keyed by HMAC with `pepper_v`; no phone stored. Expiry: carry 24 months (config), bans none.
- Test: ban, delete, purge, sign up again with the same number, result is `banned`; late-cancel history carries once.
- Privacy notice wording (Before real pilot): placeholder paragraph added now.
- Grace edge: a phone still in `pending_deletion` signs back into the same account; no duplicate.

### 6.7 Backups
After any restore, replay `deletion_ledger` before reopening (BACKUP_RESTORE.md; the restore drill script should include the replay and a test that a purged user stays gone). Dump retention 14 days is already documented.

## 7. Underage (`admin_flag_minor(user_id)`)
Triggered by an `underage` report or an admin check. Recommended: ban (status `banned`, Auth sessions revoked), hide jobs, purge photos by folder prefix at once, cancel their live jobs and bookings without penalty to others, write the `minor_attempt` flag by HMAC, audit row. Personal data purged after a 7-day window, by reusing the deletion pipeline with reason `minor`, so a wrongly flagged adult can be restored (admin restore within 7 days cancels the purge). Minimal record kept: HMAC flag, tombstone, audit entry (question 9). Needs fresh code. Cannot act on an admin.

## 8. Ban, restore, suspend (`admin_user_action(user_id, action, reason_code, days)`)
- Actions: `ban`, `restore`, `suspend` (sets `suspended_until`, 1 to 30 days), `unsuspend`. Cannot act on admins. Audited, aal2, fresh code (REAUTH_REQUIRED), rate-limited.
- Ban: status banned, Auth `banned_until` set in SQL if GoTrue honours it (verify) and sessions deleted; jobs hidden (already via `is_active_user`); the user's open and confirmed jobs cancelled with no compensation created by the ban and no penalty to workers (question 8), rescue path for workers; pending applications withdrawn; `ban` identity flag; reports on the user marked actioned optionally.
- Relation to D30: **hiring pause is the gentler first step** (`admin_set_hiring_pause`: new hiring stops, confirmed workers keep contact, attendance and payment). Suspend and ban stop everything including contact for confirmed workers in both directions. The reports queue offers Pause hiring first for employers, Suspend and Ban as the stronger options, with a one-line description of each.
- Restore: status active, clear flag, jobs stay cancelled.

## 9. Admin site needs (admin-web)
- **Reports queue screen:** list (oldest first, priority and underage pinned), counted vs not counted badge, target summary, open report count on the target, scrubbed details, detail view with Dismiss and Actioned plus jump to the job or user.
- **User page (new, small):** status, role summary, open reports, reliability word, hiring pause state, buttons Pause hiring, Suspend (days), Ban, Restore, Flag as minor. Reuse the fresh-code dialog and reason-code dropdown from existing screens.
- **Dashboard:** tiles for open reports, auto-held by reports, founder-ping list (established employers with 3 reports), pending deletions with purge date, minors flagged in window.
- Contract JSON and Playwright tests extended as in the earlier rounds.

## 10. Store, demo login, security pass
- **Terms and privacy in-app:** placeholder text screens exist. Add links in Me, Settings and sign-in; version string kept in `app_config.versions`; a version bump forces re-accept (already built).
- **Demo login (non-production):** local and test builds use the Auth test OTP list (config, commented out today). Hosted store review: Supabase test phone numbers for one reviewer seeker and one employer, created by a seed script outside migrations (CI gate forbids hosted commands), with sample data and an already approved employer (D30). Never present in a production build; fixed OTP must be removed or its numbers removed before launch. Store text is in Before real pilot.
- **Security pass M2 (milestone gate):** a non-author agent (Application Security Engineer, not the Backend Architect who wrote it) runs an adversarial review of RLS per table, column grants against the allow-list, `rpc_catalogue` grants, definer functions (pinned search path, no dynamic SQL from input), storage policies, auth hooks and triggers, the new block oracle, the report weaponisation cases, the deletion fresh-OTP bypass cases (refreshed token, forged claims, replay), purge completeness, admin aal2 bypass, and a re-check of every open finding in SECURITY_REVIEW_v0.2 and PII_SECURITY_NOTES (F-02, F-19 especially). Founder spot check: five items chosen from the report (suggest: block oracle, refreshed-token deletion, report weaponisation, admin ban without fresh code, purge scan). Findings fixed, accepted ones recorded. Output: SECURITY_REVIEW_v0.3.md. Run it once after round 1 backend (reports, blocks, admin) and again at the end.

## 11. Tests
- pgTAP 280 safety (report rules, credible reporter, 3-report hold, cap, established ping, release memory, block effects, identical-error matrix, rate limits, reachability `NOT_FOUND`); 290 deletion and purge (request side effects, refusals, cancel in grace, grace boundary at 7 days minus and plus one second, purge registry, sentinel scan, carry idempotent, banned stays banned); 300 admin safety (aal2, fresh code, cannot act on admin, ban effects, minor flow, restore).
- API: `slice7_safety.test.js` (real session, real fresh OTP for deletion, refreshed token refused, user_metadata role ignored), `slice7_deletion.test.js`, surface JSON updated.
- Concurrency T9: two reports racing to the third (one hold only); block versus accept on the same pair; deletion versus cancel; purge versus apply; purge versus nightly crons; deadlock check with job-id lock order.
- CI: purge registry gate; block-oracle catalogue gate; `rpc_catalogue` rows for new functions; the new API tests added to `npm run test:api`.

## 12. Migration plan (numbering 20261206, pgTAP 280 to 300)
Round 1 (needed before any real user, D26):
1. `20261206000100_s7_types.sql`: config keys `safety.report`, `safety.block`, flag kinds, notification wording if any, catalogue.
2. `..000200_s7_reports.sql`: `report_content`, credible reporter, auto-hold, cap, released-at memory.
3. `..000300_s7_blocks.sql`: block, unblock, list, sweep.
4. `..000400_s7_block_sweep.sql`: patches to the paths listed in 5.2.
5. `..000500_s7_admin_reports.sql`: `admin_list_reports`, `admin_resolve_report`, `admin_user_action` (ban, restore, suspend), dashboard tile counts.
Round 2:
6. `..000600_s7_deletion.sql`: request, cancel, gate changes, session revoke, side effects.
7. `..000700_s7_purge.sql`: registry, `purge_user`, runner, cron, retention for `auth.audit_log_entries` (30 days) and `auth.sessions`, identity flag writes.
8. `..000800_s7_minor_demo.sql`: `admin_flag_minor`, demo seed support (seed itself is a script).
Existing migrations are not edited; superseded functions are replaced with `create or replace` in the usual way.

## 13. Size (agent-days, sequential)
Round 1: backend 3 (reports 1, blocks and sweep 1.5, admin 0.5), admin site 1.5, app 2 (report sheets, block, blocked list, safety tips), security pass A 0.5. About 7.
Round 2: backend 3.5 (deletion 1, purge and registry and scan 2, minor and demo 0.5), admin 0.5, app 2 (delete flow, grace screen, links), security pass B and fixes 1.5. About 7.5 (parallel work can bring calendar time down to 9 to 11 days).
Deferred and not counted: export_my_data (about 1), 24-month blanking, public web deletion page, appeals.

## 14. Founder questions (each with a recommended default)

1. **Split slice 7 into two rounds, like slice 6?** Round 1 = report, block, admin queue and ban (these must exist before any real user). Round 2 = delete account, purge, underage, demo login, final security check. Default: yes, two rounds.
2. **Report reasons shown to people.** Six choices: Scam, Asked for a fee, Inappropriate or unsafe, Under 18, Not paid, Other. Default: yes. (Scam and fee are stored as one reason; I add nothing new to the database list.)
3. **Who counts toward an automatic hold?** A reporter whose account is at least 7 days old and who has had at least one accepted application (as worker) or one accepted worker (as employer). Three such people holds a job. Default: yes, with a cap of 2 automatic holds per employer per week, and established employers (5 or more completed jobs) never auto-held; you see them in a "Founder ping" list on the dashboard instead.
4. **Deleting an account when a worker is booked in the next 24 hours.** The architecture doc says refuse; the backlog says allow and count it as a late cancel. Default: allow, count it as a late cancel for a worker, apply the normal cancellation compensation for an employer, and refuse only when an employer still owes compensation.
5. **How the fresh code and purge run.** Default: no new server function; the app asks for a new SMS code, and the database checks it was entered in the last 5 minutes. Purge runs inside the database every night. (An outside function only becomes necessary when photos come back.) The same flow will power the web deletion page later.
6. **What a block does to a worker already booked with the person who blocked them (or the reverse).** Default: the booking is cancelled, nobody gets a reliability penalty, the block creates no new compensation, but compensation that already exists stays owed. The blocked person only ever sees "job closed".
7. **When a report auto-holds a job that already has confirmed workers.** Default: hide it from the feed and stop new applications only; confirmed workers keep contact and their reminders. This needs a separate marker from the normal hold (about 1 day extra) because today a held job also cuts off workers' contact.
8. **When you ban an employer who has confirmed workers.** Default: their jobs are cancelled, workers get no penalty and a rescue push, no automatic compensation (you handle money cases by hand from the compensation screen). First choice for a suspected scam employer stays Pause hiring (D30) so workers are not cut off.
9. **Under 18 flagged.** Default: ban and hide at once, photos removed at once, everything else erased after 7 days unless you restore the person, and only a coded phone fingerprint plus an audit line is kept forever. Reports for "Under 18" go to the top of your queue and never act automatically.
10. **How long we remember a banned or deleted phone.** Default: bans for ever; the reliability history (no-shows, late cancels) for 24 months after deletion; stated in the privacy notice (placeholder now, lawyer later).
11. **Suspend lengths.** Default: 1 to 30 days chosen by you, with a reason code, always with a fresh authenticator code.
12. **24-month cleaning rules (blanking old job text, ageing reports and incidents).** Nothing can reach 24 months for two years. Default: do not build now; build before the first records reach 18 months; add a calendar reminder. The shorter rules (login logs after 30 days, sessions) are built now.
13. **"Download my data" (`export_my_data`).** It is on the S7 function list but also on the deferred list. Default: defer; ask the lawyer whether it is needed at launch.
14. **Demo login for store reviewers.** Default: two fixed test numbers (one worker, one employer already approved, with sample jobs), created by a script, hosted only on the review project, removed from production before launch.
15. **Security pass timing and who.** Default: run it twice (after round 1 backend and at the end), by the Application Security Engineer agent (not the author), plus your spot check of five items I list for you; you accept or fix every finding.


## Update 2026-12-21 (D33 #9, security review S7-01 to S7-06)

Section 5.1 and question 6 are amended: a block is instant and silent, but an employer blocking a confirmed worker pays the normal D15 tier (incident, compensation, rescue); a worker blocking an employer leaves without penalty and the booking ends for good (no re-apply after an unblock). Money prompts, alerts and the contact number stay available while compensation is unsettled. Section 4 (auto-hold) is amended: the weekly cap counts only holds an admin dismissed, a hold expires after 24 hours onto the Founder list, and a report is released only when no counted report is left open. Section 5.2: the blocked party gets the answers of an ordinarily ended application (NOT_ACCEPTED, JOB_NOT_OPEN, the job shown as cancelled). See docs/SLICE0_LOG.md, Slice 7 round 1 fixes.
