# Security Review: Stage 1 Design (ARCHITECTURE.md v0.1)

Reviewer: Application Security | Date: 2026-11-21 | Scope: ARCHITECTURE.md (all sections), cross-read against DECISIONS.md (D1 to D10) and PRODUCT_SPEC.md (F1, F14, F22, F32).
Method: desk review of unexecuted design SQL. Nothing was run. Every "exploit" below is derived by reading the DDL and function bodies, so each must be confirmed with a pgTAP or integration test once the migrations exist. Where a conclusion depends on Supabase platform behaviour I could not verify from the document, it is marked **(verify)**.

## 1. Summary

| Severity | Count |
|---|---|
| Critical | 2 |
| High | 8 |
| Medium | 21 |
| Low | 11 |

Top three, in order of urgency:

1. **C-01** The "clients never write directly" model is broken by table-level INSERT/UPDATE grants on `seeker_profiles` and `employer_profiles`. This lets a user skip onboarding (age gate, consents), self-assign `verification_level = 'verified'` (the `revoke update (col)` is a no-op after a table-level grant), and write unscreened public text and arbitrary coordinates.
2. **C-02** Contact reveal and accept are not tied to moderation state, to the other party's account state, or to any non-self-attested trust signal. A fake employer keeps harvesting after being held or removed, and "established employer" status (60 reveals/day, hold exemptions) can be farmed with two sock accounts in minutes.
3. **H-01** Any signed-in user can list and download every avatar and job photo. Folder names are user UUIDs, so this also enumerates every user and defeats the "seekers are visible only to employers they applied to" rule.

Overall: the core concurrency design (job-row lock first, application row second, counters under lock, exclusion constraint, CHECK backstops) is sound and well thought out. The weak areas are (a) the seams where the RPC-only principle has exceptions, (b) abuse economics of contact reveal, (c) Storage, and (d) account lifecycle (deletion, ban evasion, re-auth).

Severity key: Critical = exploitable now by any signed-in user with direct, serious harm or full control bypass. High = exploitable with modest effort, serious harm. Medium = real but needs preconditions or has bounded impact. Low = hardening.

---

## 2. Critical

### C-01 Direct-write grants on profile tables bypass every RPC control
**Where:** 3.2 grants (`grant insert, update on public.seeker_profiles`, `grant insert, update on public.employer_profiles`, `revoke update (verification_level) on public.employer_profiles`), policies `seeker_insert`, `seeker_update`, `employer_insert`, `employer_update` in 3.4. Contradicts section 0 ("clients never write ... directly") and 3.7 ("Age gate ... complete_onboarding").

**Problems, all via plain PostgREST:**
1. **Self-verification.** In PostgreSQL, `REVOKE UPDATE (col)` does not remove a privilege that was granted at table level. The earlier `grant insert, update on public.employer_profiles` still covers every column. Also INSERT is never restricted for that column. Exploit: `POST /rest/v1/employer_profiles {"user_id": "<me>", "business_name": "...", "location": "...", "verification_level": "verified"}` or `PATCH ... {"verification_level":"verified"}`. The badge is then shown to seekers and (per 3.3 of the spec) feeds trust decisions.
2. **Onboarding bypass.** A user who has only completed OTP (a `profiles` row exists via the auth trigger, `onboarded_at` is null) can insert a `seeker_profiles` row directly. `apply_to_job` only checks that a `seeker_profiles` row exists. `assert_active` does not check `onboarded_at`, `age_confirmed_at`, or the current terms version. So no age declaration, no `consents` row, no DOB, no 18+ gate is ever enforced. This is the minors problem (R5) made trivial, and a DPDP consent-record gap.
3. **Unscreened public text and fields.** `business_name`, `address_text`, `bio`, `photo_path`, `location`, `area_id`, `business_type` are written straight to tables that are readable by all signed-in users (employer) or by employers (seeker). `screen_job` only covers jobs. See also M-08.
4. **Arbitrary `location`** (outside the Kottayam pilot box, or on someone else's house) with no server validation.

**Fix:**
- Revoke direct DML on both tables from `authenticated`. Provide `upsert_seeker_profile(...)` and `upsert_employer_profile(...)` RPCs (SECURITY DEFINER, `assert_onboarded`, explicit column list, screening, bounding-box check, `verification_level` never accepted from the client). If you insist on direct writes, use column-level grants only, never a table-level grant:
  `revoke all on public.employer_profiles from authenticated; grant select on public.employer_profiles to authenticated; grant update (business_name, business_type, address_text, photo_path, area_id) on public.employer_profiles to authenticated;` and make INSERT RPC-only (location belongs to the RPC either way).
- Add `app_private.assert_onboarded(uid)` to the front of every non-onboarding RPC: requires `onboarded_at is not null` and that the latest `consents` rows for `terms` and `privacy` match `get_public_config()` versions. `complete_onboarding` must be one-shot (`where onboarded_at is null`).
- pgTAP: as user A with a fresh profile, every INSERT/UPDATE on `seeker_profiles`, `employer_profiles`, `saved_searches` must fail; assert `has_column_privilege('authenticated','public.employer_profiles','verification_level','UPDATE')` is false and the same for INSERT.

### C-02 Contact reveal is not gated on moderation or counterparty state, and anti-harvest caps are defeated by self-attested trust
**Where:** `decide_application` and `get_contact` (3.8), 3.6 contact rule, 6.2 limits, 6.3 "Established employers (>= 3 completed jobs ...) skip holds", `complete_job`, `post_job` limits, 6.4.

**Gaps:**
1. `get_contact` only rejects `jobs.status = 'cancelled'`. It never checks `moderation_status = 'clear'`. A job that was held (3 reports auto-hold) or removed by a moderator for being a scam still lets the employer call `get_contact` on already accepted workers. `decide_application` does not check `moderation_status` either, so the employer can keep accepting pending applicants on a held or removed job and reveal their numbers. Reporting and moderation therefore do not stop harvesting.
2. `get_contact` checks `assert_active` only for the caller. A suspended, banned or `pending_deletion` counterparty's number is still returned (3.9 claims "Revoked ... on account suspension or deletion", but the code does not do it).
3. The "established employer" cap relaxation reads `reputation.jobs_attended` for role `employer`, which is "jobs completed", set by the employer's own `complete_job`. Farming exploit: attacker creates employer E and three sock seekers S1..S3 (3 SIMs, cheap in India). E posts 3 jobs with `start_at = now() + 2 minutes` (nothing in `post_job` or `jobs_time_order` enforces lead time). S* apply, E accepts, waits 2 minutes, calls `complete_job` with everyone `attended = true` (`complete_job` only requires `now() >= start_at`, not `end_at`). E is now "established": cap rises from 15 to 60 reveals/day, hold exemption applies for flags (not block rules), and new-employer `needed_count <= 5` falls away (up to 100). Sock seekers also farm 5-star ratings and `jobs_attended`.
4. Cap counts `get_contact` calls, not distinct seekers, so honest re-fetches burn quota, while the attacker needs only one call per victim. Cancelled jobs cost the attacker nothing: reveal then `cancel_job`, then `repost_job`.
5. First-job pre-moderation is a config flag that "can drop once the queue is a burden". That control is the main brake, and it is switchable.

**Fix (defence in depth, in priority order):**
- Gate both `decide_application` and `get_contact` on `jobs.moderation_status = 'clear'` and counterparty `is_active_user`. Admin remove/hold must also set a revocation (nothing to do except the check, since the number is fetched live).
- Change what "established" means to something the employer cannot self-attest: count only jobs where at least one worker rated 3+ stars AND the worker account is at least 14 days old AND the worker is not on the same device/IP cluster, AND exclude pairs that only interact with each other (graph check: seekers who have applied to 1 employer only, repeatedly). Do not give "established" status from completion count alone.
- `post_job`: require `start_at >= now() + interval '2 hours'` and `<= now() + interval '60 days'`. `complete_job`: require `now() >= end_at` (or at least start_at + 50% of duration, min 1 hour). Reputation counts jobs only after the rating window or after at least one worker confirms attendance (`confirm_attendance`).
- Make the reveal opt-in from the worker: the employer receives the worker's number only after the worker has tapped `confirm_attendance` (and not earlier than T-24h). Seekers get the employer number at acceptance (low risk). This removes the scam model "accept 100 people, collect 100 numbers" because fake jobs never produce confirmations that people regret later; at minimum a worker sees a prompt "Employer X will see your number" before it is released.
- Per-employer reveal distinct-seeker count (`count(distinct subject_id)` over 24h) instead of call count, with an alert when reveals per employer greatly exceed `attended` per employer (the harvest signature is high reveals, zero attended, cancelled jobs).
- Keep `new_employer_first_job_review` always on in the pilot (remove the "can drop" language until fill/no-show data justifies it).
- Add `list_my_contact_reveals()` RPC (6.4 promises a seeker-visible "who got your number" list but no RPC or policy exists; today it is only in `export_my_data`).

---

## 3. High

### H-01 Storage: any signed-in user can list and read every avatar and job photo
**Where:** 3.5 `photos_read` (`bucket_id in ('avatars','job-photos')` for all authenticated).
**Exploit:** `supabase.storage.from('avatars').list('')` and `.list('<uuid>')` go through the same SELECT policy. The result is every user's UUID (folder name) and every file. "Unguessable paths" is irrelevant when listing is allowed. An attacker downloads all seeker faces (including women and any minors who lied about age) and obtains a UUID directory of all users. This bypasses the profile RLS design where seekers are visible only to employers with an application link, and feeds stalking and doxxing.
**Fix:** Split by bucket. `avatars`: allow SELECT when the folder is the caller, an admin, or `app_private.employer_sees_seeker(folder::uuid)`, or the folder owner has an employer profile (business photo is public). Cast safely (regex-check the folder as a UUID first, because a failed cast inside a policy raises an error). `job-photos`: allow SELECT when the caller can read the job that references the object (join through `jobs.photo_path`). Do not give the client `list` at all if avoidable: keep `storage.objects` SELECT narrow, and serve images by short-lived signed URLs minted by an RPC that applies the same rule. Add pgTAP cases: user B cannot list or read user A's folder.

### H-02 `ratings` rows expose rater identity and job history to every signed-in user
**Where:** `ratings_select` (3.4), grants (3.2: table-wide SELECT).
**Exploit:** For direction `seeker_to_employer`, `can_view_reputation(ratee, 'employer')` is true for any active employer, so after `visible_at` any signed-in user can `GET /rest/v1/ratings?ratee_id=eq.<employer>` and read `rater_id`, `application_id`, `job_id`, `stars`, `tag_slug`. Result: (1) each seeker who rated is deanonymised to the employer and to the public, enabling retaliation (the exact thing the hidden-until-both design prevents); (2) the seeker's work history (which employer, which job) becomes public, a privacy leak that RLS on `applications` was meant to prevent; (3) UUID enumeration of seekers.
**Fix:** Revoke table SELECT on `ratings` for non-raters. Grant column-level SELECT of `(stars, tag_slug, created_at, direction)` via a view or the `get_ratings` RPC that never returns `rater_id`, `application_id`, or `job_id` to third parties. Keep the full row only for the rater and admin.

### H-03 Ghost bookings: `accepted_period` survives job cancellation, enabling worker lock-out and forced penalties
**Where:** `applications_no_double_booking`, `cancel_job` (3.9 "does not touch ... applications' statuses"), `withdraw_application` (accepted only if job status in open, filled), `applications_period_when_accepted`.
**Exploit:** A rival employer (or a griefing account) posts a 14-day job, accepts the target workers, then cancels (or never cancels). Applications remain `accepted` with the 14-day `accepted_period`. The exclusion constraint now rejects any other employer who tries to accept that worker for any overlapping time (`SEEKER_UNAVAILABLE`), and after cancellation `withdraw_application` raises `INVALID_STATE` because the job is not open/filled, so the worker cannot even free themselves. If the job is still open and the worker withdraws, it is scored as a late cancel. Slot squatting on the best workers is a competitor-sabotage tool.
**Fix:** On `cancel_job`, null `accepted_period` for affected applications (or change the exclusion `WHERE` to also require the job not cancelled by moving the range off the application when cancelled). The simplest correct approach: add a distinct non-penalised terminal state or flag (`job_cancelled`), set `accepted_period = null` in the same transaction, keeping no reliability effect. Also: cap job duration for new employers (e.g. 1 day), and require worker consent to accept within the last N hours (see M-10 for pay/time edits).

### H-04 Server never checks onboarding, terms version, or age before RPCs run
**Where:** `app_private.assert_active` (3.8), `get_public_config`, `accept_terms`, `complete_onboarding`.
**Problem:** `assert_active` checks only `account_status = 'active'` and suspension. A user with only an OTP login can call `apply_to_job` (after C-01 route), `post_job`, `get_contact`, etc. Consent and the 18+ declaration are therefore advisory, and a terms re-acceptance (`privacy_version` bump) is client-enforced only.
**Fix:** As in C-01: `assert_onboarded` including current consent versions; make `onboarded_at` the single gate; test every public RPC with an un-onboarded user (expect `PT412 ONBOARDING_REQUIRED`).

### H-05 Exact home location and address hint of employers are readable by every signed-in user
**Where:** `employer_profiles.location`, `address_text`, `jobs.location`, `jobs.address_hint`, policies `employer_select`, `jobs_select`; open question 11. Business type `household` exists in the schema.
**Exploit:** A household employer (often a woman at home) posts help-wanted. Any account, no application needed, reads her exact pin and "Door 12 near church" hint through `GET /rest/v1/jobs` or the feed's `lat`/`lng`. Sweep the whole district with scraping.
**Fix:** Do not treat this as an open question. Store exact location in `app_private.job_location_exact` and `employer_private`, expose a snapped/jittered pin (about 500 m grid, deterministic per job) and `area_id` publicly, and release exact location and `address_hint` via an RPC only to accepted workers (same gate as `get_contact`, plus the window). For household employers force the approximate pin; for businesses the pin may be exact if `business_type` is not `household`. Revoke direct SELECT on `address_hint`/`address_text`/exact location columns (column grants or a view).

### H-06 OTP verification brute force and account takeover **(verify)**
**Where:** 6.1 control 3 ("per-IP verify rate limits left at defaults", OTP length 6, expiry 300 s).
**Problem:** The design bounds OTP *sending* per phone but not verification attempts per phone/OTP. If GoTrue allows repeated wrong guesses against a live OTP and only rate-limits per IP, a distributed attacker (many IPs or a rotating proxy pool) can try many 6-digit codes for a victim number during each 5-minute window, while triggering up to 5 fresh OTPs per hour by themselves. Phone number equals identity and gives full access to profile, accepted jobs and reveals. I am not aware of a per-OTP attempt lockout in GoTrue phone auth; confirm with a test against staging.
**Fix:** If no per-OTP lockout exists: (a) put Cloudflare (or similar) in front of the Auth domain with a rate rule keyed on the phone in the request body and on IP/ASN, (b) lower OTP validity to 120 to 180 s, (c) add a detective control: alert on more than N failed `/verify` for one phone (Auth logs), (d) longer-term: own the OTP (generate and hash in the SMS hook, verify in an Edge Function that mints the session through the Admin API), which gives an attempt counter. Document the chosen position in the runbook.

### H-07 Deletion and re-signup defeat bans, reliability history and late-cancel penalties
**Where:** 5.5 deletion flow, `reputation` deletion, `request_account_deletion` side effects ("withdrawn, not flagged as late"), `deletion_ledger` (user_id only).
**Exploits:**
1. A suspended user, or a seeker with no-shows, requests deletion; after the grace window `auth.users` is deleted, the phone is free, and they sign up again with a new UUID and a clean 0.800 reliability. A scam employer under investigation does the same. `deletion_ledger` holds only the old UUID.
2. A worker who accepted a job and wants out inside 24 h requests deletion: accepted future jobs are withdrawn "not flagged as late", so the late-cancel penalty (D6) is avoided, then they return.
**Fix:** Keep a minimal, justified fraud-prevention record: `app_private.identity_flags(phone_hmac bytea primary key, reason, created_at)` where `phone_hmac = HMAC-SHA256(secret pepper, e164)`. Write it on ban/suspend-at-deletion, on upheld reports, and on late/no-show counts above a threshold. The auth hook (`send-sms-hook` runs before the OTP is sent) checks it. Disclose in the privacy notice (legitimate purpose, retention period). Block `request_account_deletion` while the user has an accepted job starting within 24 hours (or apply the late-cancel record to the identity flag). Do not carry the pepper in the DB role used by clients.

### H-08 jsonb-parameter RPCs invite mass assignment
**Where:** `post_job(p_job jsonb)`, `save_job_draft(p_job jsonb)`, `edit_job(p_patch jsonb)` (4.2). Bodies are not in the design.
**Exploit:** If implemented with `jsonb_populate_record(null::public.jobs, p_job)` or a dynamic `UPDATE ... SET (cols) = ...` from the patch keys, a client sends `{"moderation_status":"clear","status":"completed","confirmed_count":0,"employer_id":"<victim>","version":1,"published_at":...}`: skips screening, forges state, or assigns jobs to another employer.
**Fix:** Specify explicitly in the design: each function reads a fixed allow-list of keys (`title, description, requirements, category_slug, pay_type, pay_min_inr, pay_max_inr, start_at, end_at, location (lat,lng), area_id, address_hint, needed_count, backup_count, photo_path`) into local variables with explicit casts and bounds, ignores everything else, rejects unknown keys with `PT422 UNKNOWN_FIELD`, forces `employer_id = uid`, and never lets the client set status, counters, moderation or timestamps. Add a pgTAP test that posts forbidden keys and asserts no effect. Validate `photo_path` is under the caller's folder (see M-16).

---

## 4. Medium

### M-01 Edge Function invocation auth is unspecified for service-role functions
**Where:** 4.3 `push-dispatcher`, `account-purge`, `screen-job-async`; cron `push-kick`.
**Problem:** Supabase Edge Functions with JWT verification enabled accept any valid JWT, including the public anon key and any user's token. If these functions rely on the default, any signed-in user (or anonymous caller with the anon key) can invoke `account-purge` or `push-dispatcher` at will (resource abuse, forced purge scan, notification re-send storms). If verification is disabled, anyone can.
**Fix:** In each service-only function, require a dedicated shared secret header (compared with a constant-time comparison) or check that the JWT `role` claim is `service_role`; reject otherwise. `account-purge` must derive the user list from the database (`deletion_requested_at < now() - 7 days`), never from the request body. `admin-user-action` must validate the JWT signature server-side, re-check `is_admin('admin')` and `aal2` in the database, and refuse acting on another admin or itself. DB webhooks (`screen-job-async`) must verify the webhook secret.

### M-02 Deadlock paths the T15 test will not exercise
**Where:** 3.8 lock-order claim ("job row first, then application rows"), `complete_job`, `submit_rating`, `promote_next_backup`, `request_account_deletion`, `block_user`, `admin_user_action`.
1. **Exclusion constraint across jobs.** Two txns accept the same seeker on different jobs. Each inserts a conflicting tuple, then each waits on the other for the exclusion check, so PostgreSQL can raise `deadlock_detected (40P01)` rather than `exclusion_violation`. The RPC only catches `exclusion_violation`, so the client sees a raw 500. Fix: take `pg_advisory_xact_lock(hashtextextended(seeker_id::text,0))` immediately before the status update, after the job lock; inside the promotion loop use `pg_try_advisory_xact_lock` and skip the candidate when busy (otherwise two promotions iterating overlapping backup pools lock in opposite order). Also catch `40P01` and `40001` and retry once.
2. **Reputation rows.** `complete_job` runs `refresh_reputation` for each seeker in arbitrary scan order; two completions of different jobs sharing seekers lock reputation rows in opposite order. `submit_rating` refreshes ratee then self: employer-rater order is (seeker, employer), seeker-rater order is (employer, seeker), so two simultaneous ratings on one application can deadlock. Fix: process user ids in `order by` ascending, or move reputation recompute to an asynchronous queue (cron batch) so no user-facing transaction holds reputation row locks.
3. **Multi-job lockers.** `request_account_deletion`, `admin_user_action(ban)` and `block_user` touch several jobs in one call. Without `order by job_id` when taking job locks, two of them (or one plus another multi-job caller) can deadlock.
4. **Rating reveal race.** Two raters committing simultaneously each fail to see the other's uncommitted row and neither triggers the reveal, so both ratings stay hidden for 7 days. Fix: `select ... from applications where id = p_application_id for update` first in `submit_rating` to serialise the pair.
Add these cases to T15 with the exact orders above, and run with `deadlock_timeout = 1s` and log scanning.

### M-03 `rate_limit` is racy and is rolled back by any later exception
**Where:** `app_private.rate_limit` (3.8).
**Problem:** read count then insert is not atomic: N parallel calls all read `n < max` and all insert, so limits can be exceeded under concurrency. Also, because every rate event is inserted inside the same transaction as the RPC, any later `RAISE EXCEPTION` rolls the event back. For `post_job` that makes screening `block` outcomes free to probe: an attacker can iterate unlimited drafts to learn which words pass (a screening-rule oracle). Same for `get_contact` error paths, `report_content`, `apply_to_job` failures.
**Fix:** `perform pg_advisory_xact_lock(hashtextextended(p_user::text || p_action,0))` at the start of `rate_limit`. For screening, return a result row (`{"moderation":"blocked","code":"POLICY"}`) instead of raising, so the transaction commits with the rate event, or write attempts through a separate path that survives rollback (e.g. an Edge Function counter for post attempts). Also count failed screening attempts toward a per-user daily "blocked attempts" ceiling that triggers account review.

### M-04 `BLOCKED` error codes reveal blocks to the blocked party
**Where:** `apply_to_job`, `decide_application`, `get_contact` raise `BLOCKED (PT403)`; jobs disappear for the blocked user through `jobs_select`. 3.6 and 3.4 promise "The blocked party cannot learn of it."
**Exploit:** A stalker or harassed employer's ex-worker learns they are blocked (distinct error code), and may escalate. Safety issue in a hiring context with household employers.
**Fix:** Return the same error as "not found" (`JOB_NOT_FOUND` / `NOT_FOUND`) in these paths for the blocked direction, and for `apply_to_job` the same as a closed job. Keep the real reason only in `audit_log`/server logs.

### M-05 `get_contact` does not check the counterparty's account state
**Where:** `get_contact` (3.8).
**Problem:** see C-02 item 2. Also, for a deleted counterparty `auth.users` no longer has the row; `'+' || ltrim(null, '+')` returns NULL and the function returns a JSON with null values (not an error). Also no `FOR SHARE` on the application, so a concurrent `withdraw`/`cancel` can race the reveal (low impact).
**Fix:** require `is_active_user(v_other)` and `v_phone is not null`; raise `NOT_ACCEPTED` otherwise.

### M-06 Contradiction: contact window 48 hours (D8, 3.9) versus "plus 14 days" (6.4)
**Where:** 6.4 final sentence says reveals auto-stop after job end plus 14 days; `get_contact` and D8 say 48 hours.
**Risk:** an implementer following 6.4 violates the founder decision and extends the exposure of numbers.
**Fix:** Delete the 14-day statement; store the window in `app_config` (`contact_window_hours = 48`) read by `get_contact`, with one test (T7 boundary at 47:59:59 and 48:00:01).

### M-07 Seeker identity is exposed to any employer with a pending application, via direct table reads
**Where:** `profiles_select`, `seeker_select` (3.4), `list_applicants`, Q17 (open).
**Problem:** Employer-with-application-link policies return the whole `profiles` row (including `account_status`, `suspended_until`, `deletion_requested_at`, `onboarded_at`, `locale`, `active_mode`) and `seeker_profiles` (bio, skills, `home_area_id`, `radius_km`). A fake employer needs only to post a job and receive applications to collect full name, photo and neighbourhood of every applicant, before accepting. Mitigations in 6.4 cover phone only.
**Fix:** Remove direct SELECT for employers on `profiles` and `seeker_profiles`; serve applicants only through `list_applicants` with masked fields (first name plus initial, no photo, area-level only) until acceptance; full name and photo after acceptance. Column-level grants for own-row reads (exclude `account_status`, `suspended_until`, `deletion_requested_at`).

### M-08 Free text is not screened outside job posts
**Where:** `display_name`, `business_name`, `address_text`, `bio`, `applications.message`, `reports.details` (6.3 covers `screen_job` only).
**Exploit:** `business_name = "Call 98xxxxxxx for easy income"`, a WhatsApp link in `bio`, or an impersonating name ("Kerala Govt Jobs", "Amazon HR") appears in feed rows and applicant lists, bypassing the accept-gated contact model and F32, and enabling off-platform scams that never trigger the job screen.
**Fix:** Apply a shared `app_private.screen_text()` (digit-run, URL, handle, brand/blocklist, zero-width stripping for the matching copy only) in the profile RPCs and in `apply_to_job` for `message`. Reject (not hold) for profile text. Reserve brand names via a `reserved_names` list that moderators maintain.

### M-09 Employer is sole authority over attendance (weaponised no-show) and `complete_job` can be called at start
**Where:** `complete_job`, `mark_attendance`, R7, Q5.
**Exploit:** An angry or malicious employer marks every worker `no_show` (3.0 penalty each; reliability 0.800 to about 0.69 after one), or a fake employer farms `attended`. Workers have no dispute path, and pay is off-platform (no evidence).
**Fix:** Build a seeker `dispute_attendance` RPC (sets a flag, freezes the penalty, routes to admin) for the pilot, not later. Add a worker "I've arrived" check-in tied to the job's coarse area (within approx 500 m of the job pin, one-shot, stored as boolean/time only, no location kept). Weight no-show penalties down when the worker had confirmed attendance, checked in, or the employer has a high no-show marking rate. Alert admin when an employer's no-show rate exceeds a threshold.

### M-10 `edit_job` bait-and-switch after acceptance
**Where:** `edit_job` (4.2).
**Exploit:** After workers are accepted, employer changes location or pay, or moves the start time. Workers who withdraw now get an early or late cancel penalty. Notification only, no consent.
**Fix:** After any acceptance, material fields (`start_at`, `end_at`, `location`, pay) require `re-confirm` by each accepted worker; a worker who declines is released with `decision_reason = 'job_edited'` and no penalty. Block pay reductions and location moves of over 2 km after acceptance. Log all edits in `audit_log`.

### M-11 Report auto-hold can be weaponised
**Where:** `report_content`: "3 distinct reporters on one job auto-hold it".
**Exploit:** Three fresh sock accounts report a competitor's job, and the listing vanishes. Cheap, repeatable (10 reports/day each).
**Fix:** Count only reporters with an aged, verified history (account at least 7 days old, one completed job or at least one accepted application, not blocked by the employer), cap auto-holds per employer per week, and for established employers ping a moderator instead of holding. Track reporter-level false-report rate and discount reporters who are frequently dismissed.

### M-12 Account-deletion re-authentication and session revocation are under-specified
**Where:** 4.2 `request_account_deletion` ("JWT issued < 5 min ago"), 5.5 step 3.
**Problem:** (1) `iat` on a Supabase access token is reset on every refresh (hourly), so a stolen refresh token gives a fresh `iat` and passes a "recent OTP" check based on `iat`. Use the authentication method timestamp in the `amr` claim (last OTP time), or require a freshly issued OTP verified by the call itself. **(verify)** (2) "Sessions revoked via Auth admin API (Edge Function)" has no caller: `request_account_deletion` is SQL and cannot call it; wire it explicitly (DB webhook to an Edge Function, or the app calls an Edge Function that does both). (3) `cancel_account_deletion` must be exempt from `assert_active` (otherwise a `pending_deletion` user can never cancel).
**Fix:** as described; add a test with a refreshed token.

### M-13 DPDP erasure and retention gaps
**Where:** 5.4, 5.5, R10, R11.
1. The purge delete-list omits `consents` (retained 12 months, fine), `ratings` (kept), `reports` and `audit_log` (retained), and does not mention `contact_reveals` (12 months, holds both user UUIDs), `rate_events` (30 days), `job_screening`, `app_private.deletion_ledger` is fine. Free text in `reports.details`, `audit_log.details` and `resolution_note` can contain phone numbers and names. These retained sets must be named in the privacy notice with the legal basis, and free text must be scrubbed (store reasons as codes, not prose; strip phones from notes).
2. Cascades: `on delete cascade` from `profiles` never fire because profiles are tombstoned and never deleted. Purge must delete each table explicitly (the list in 5.5 does so; add `contact_reveals` handling and a test that fails when a new table with `user_id` is added without a purge rule).
3. Nightly logical dump to a second location (R11) is not in the retention table: dumps keep erased data indefinitely. Set a retention (for example 14 days), and replay `deletion_ledger` on every restore, including restores from the dump.
4. Processors: Firebase Analytics/Crashlytics keyed by the profile UUID (call the deletion/reset APIs on purge), SMS provider message logs (phone plus OTP text), Supabase and Edge logs. Add each to the processor register with retention and deletion handling.
5. `export_my_data` must exclude counterparties' personal data (names, phones of other users) and include the reveals list.

### M-14 English-only consent and notice may not satisfy DPDP (confirm with counsel)
**Where:** 5.3, D5, Q9 ("DPDP accepts English or an Eighth Schedule language").
**Problem:** My reading of DPDP s.5 and s.6: the Data Principal must be given the *option* to access the notice and consent request in English or any Eighth Schedule language. Malayalam is an Eighth Schedule language and the audience is Kerala workers, many of whom read little English. D5 defers Malayalam entirely, which may leave the consent screen non-compliant when the Rules are in force, and weakens "informed" consent in practice.
**Fix:** Ship the privacy notice and consent request in Malayalam as well, even though the rest of the UI is English-only. Record the language shown in `consents.app_locale` (the column exists, but `profiles.locale` is constrained to `'en'`; the consent doc locale should be allowed to be `'ml'`).

### M-15 Minors: gate is weak and un-actionable
**Where:** 5.3, R5, `complete_onboarding`, `underage` report reason.
**Problems:** (1) Rejection at onboarding stores nothing, so the user retries with a different DOB. (2) DOB can be edited again if `complete_onboarding` is re-callable (see H-04). (3) There is no admin RPC for "treat as minor": `admin_user_action` supports only suspend, ban, restore. (4) Employers cannot see age, so they cannot self-protect, and the Child and Adolescent Labour (Prohibition and Regulation) Act exposes the operator as an intermediary. (5) The photo bucket (H-01) shows faces to everyone.
**Fix:** Log a failed age gate against a phone HMAC (see H-07) and increase friction after the first failure. Make DOB set once and immutable (admin-only correction with audit). Add `admin_flag_minor(p_user_id)`: ban, hide, quarantine the phone HMAC, purge photos immediately, and keep a minimal record. Consider the weak-signal checks the design already has (reports, number of reports for `underage`) feeding an automatic hold. Get counsel's opinion on needing verifiable age (R5).

### M-16 Storage: path validation, content, quota, moderation
**Where:** 3.5, `profiles.photo_path`, `employer_profiles.photo_path`, `jobs.photo_path`, `account-purge`.
1. **Cross-user references.** `photo_path` is free text. A user sets `photo_path = '<victim_uid>/<file>.webp'`; the victim's photo is displayed as the attacker's (impersonation). If `account-purge` deletes the objects named by `photo_path`, the attacker requests deletion and the victim's photo is destroyed. Fix: `CHECK (photo_path is null or photo_path ~ ('^' || id::text || '/[0-9a-f-]{36}\.webp$'))` on every photo column (adapted per table), and delete objects by folder prefix, not by column value.
2. **Content not verified.** The bucket's MIME allow-list trusts the client-declared Content-Type. An attacker can store anything (HTML, SVG, executables) up to 512 KB per file. No per-user object count or total-size quota exists (storage cost abuse). Fix: server-side re-encode on upload (Edge Function triggered by Storage webhook that decodes, strips metadata, re-encodes to WebP and replaces the object; only then does the path become usable), reject on decode failure, plus a per-user quota (count and bytes) enforced by an insert policy `with check` that counts existing objects in the folder.
3. **No moderation** of avatars or job photos (adult content, CSAM, scam posters with phone numbers). Add an upload-time check (hash list, vendor classifier) or at minimum report flow plus "photo held until approved" for new accounts. Storing and serving unlawful content is a legal exposure.
4. **EXIF/GPS.** The design says "do not rely on client stripping" and adds a "before launch" re-encode, but nothing specifies it. Job photos from a home can reveal location. Make the server re-encode a hard launch gate.
5. Suspended/pending-deletion users can still upload and read (policies ignore `account_status`).

### M-17 OTP pipeline: lockout, budget exhaustion, enumeration, profile spam
**Where:** 6.1.
1. **Targeted lockout.** Per-phone 5/hour, 10/day means an attacker who passes captcha can burn the quota of a victim number and prevent them logging in (a competitor or a worker before a shift). Fix: do not count requests that arrive without a prior valid session on the victim's trusted device; reserve capacity for a "recovery" path; reset counters on a successful verify.
2. **Budget exhaustion.** The global cap (about 3,000/day) can be consumed by an attacker using captcha-solving services to signal "100%" and block new signups. Add per-IP and per-ASN limits in front (Cloudflare), a separate smaller budget for unknown numbers vs returning numbers, and an alert path with a manual raise.
3. **Enumeration.** Ensure `shouldCreateUser` behaviour is the same for existing and new numbers (do not disable signups in a way that returns "Signups not allowed for otp" for unknown numbers). The hook's per-phone error ("too many requests") tells an attacker the number was recently used; return a uniform message. Banned-user errors from `/verify` ("User is banned") confirm that an account exists. Accept that, or map to a generic message at the app level, and document it.
4. **Profile spam.** The auth trigger creates a `profiles` row on `auth.users` insert, which GoTrue performs for every first OTP request even before verification, so the hook-rejected requests (non +91) and never-verified numbers still create rows. Create the profile on `phone_confirmed_at` set (UPDATE trigger) instead, and add a nightly purge of unconfirmed users older than 24 h.
5. **Hash of phone in hook logs** must be HMAC with a secret key, not a salted hash: the 10-digit Indian mobile space (about 4 x 10^9 values) is brute-forceable in minutes.
6. **Counters** in the hook need an atomic store (one SQL `INSERT ... ON CONFLICT DO UPDATE ... RETURNING`), not read-then-write from a stateless function.

### M-18 Identity attributes the client can change through Auth (phone, email, metadata)
**Where:** 3.6 ("single copy is `auth.users.phone`"), trigger on `auth.users`, 5.2 "Not collected: email".
**Problem:** Supabase lets a signed-in user call `updateUser({phone})`, `updateUser({email})` and `updateUser({data})`. Phone change sends an OTP through the same hook (cost path, and `get_contact` then returns the new number: a worker can change the number the employer sees after the reveal, or an employer can swap to a burner after acceptance). Email adds a PII element the data inventory says is not collected. `user_metadata` is user-writable and must never drive authorisation or profile defaults.
**Fix:** Block phone/email change with a Supabase Auth hook or by disabling email provider changes and routing phone change through an RPC with re-auth plus identity-flag checks (H-07); never read `raw_user_meta_data` in `handle_new_user` or any policy; use `app_metadata` only, and only for server-set values. Add a pgTAP/integration test that sets `user_metadata.role = 'admin'` and shows no effect.

### M-19 No temporal sanity constraints on jobs
**Where:** `jobs_time_order`, `post_job`.
**Problem:** `start_at` may be in the past or years away; combined with C-02 it allows instant fake completions and permanent open listings. Duration up to 14 days for any employer.
**Fix:** at post and edit: `start_at between now() + interval '2 hours' and now() + interval '60 days'`; new employers: duration at most 24 hours, one-day horizon; config-driven.

### M-20 Privilege baseline gaps (Supabase specifics)
**Where:** 2.1, 3.2, 3.3.
1. Only `postgres` default privileges are altered, though the comment says supabase_admin too. Supabase also sets default privileges for `supabase_admin`; migrations that run under another role would re-grant broad EXECUTE to `anon`. Add the statement for both roles and a CI query that fails on any function in `public` executable by `anon` or `PUBLIC`.
2. The DDL never shows explicit `GRANT EXECUTE ... TO authenticated` per RPC (only stated in prose). Provide an explicit list in the migration so the catalogue (4.2) equals the grants (nothing implicit).
3. `grant execute on all functions in schema app_private to authenticated` is broader than needed and its effect depends on migration ordering (runs before the 3.8 functions exist). The only functions RLS needs are `uid, jwt_aal, is_admin, is_blocked_either, is_active_user, owns_job, is_applicant, employer_sees_seeker, can_view_reputation`. Grant execute on exactly those, and add `alter default privileges in schema app_private revoke execute on functions from public`. If `app_private` is ever added to PostgREST's exposed schemas (for debugging), the broad grant makes `app_private.enqueue_notification`, `rate_limit`, `refresh_reputation` callable with arbitrary user ids (notification spoofing, reputation recompute).
4. The RLS-recursion avoidance relies on the function owner bypassing RLS (`postgres` has `BYPASSRLS` on Supabase). Never `FORCE ROW LEVEL SECURITY`. Add a CI check (`select rolbypassrls from pg_roles where rolname = <owner>`), because if it is false `jobs_select` and `applications_select` recurse through the helpers.
5. Trigger `handle_new_user` on `auth.users` is not shown; it must be `SECURITY DEFINER` with `set search_path = public, pg_temp`, must not trust `raw_user_meta_data`, and must be idempotent.

### M-21 Admin plane hardening
**Where:** 3.6 admin rule, R12, `admin_get_contact`, reference-data policies.
1. Admin signs in with email and password at the same public Auth endpoint as users: credential stuffing target. Require captcha on password login, IP allow-list at Cloudflare for the admin SPA origin, and alert on failed admin logins. Keep email signup disabled.
2. `admin_get_contact` has one approver and a free-text reason. Require a linked report or ticket id, alert (Slack/email) on each call, and rate-limit per admin.
3. Reference-data CRUD (`categories`, `areas`, `rating_tags`) is direct table write under an admin policy, so it bypasses `audit_log` ("every admin RPC writes audit_log"). Move to RPCs or add an audit trigger.
4. `admin` can ban any user including other admins; add "cannot act on admin_roles members" and require two admins to grant or revoke admin roles (granting is by direct SQL today; document it as break-glass only).
5. Admin SPA session in localStorage: strict CSP, no third-party scripts, short session.
6. `audit_log` immutability trigger covers UPDATE/DELETE per row but not TRUNCATE; add `before truncate` trigger and revoke TRUNCATE.

---

## 5. Low

- **L-01** Disable `pg_graphql` if unused (schema introspection exposes table and column names to `anon`), and `revoke create on schema public from public, anon, authenticated` (some Supabase projects grant it). Both reduce the surface for a search_path/function-shadowing attack against definer functions that put `public` first in `search_path`.
- **L-02** Column exposure in table-wide SELECT grants: `reports.reviewed_by/resolution_note` (reporter sees admin notes), `notifications.push_error/push_attempts/dedupe_key`, `jobs.moderation_reason/content_hash/client_request_id/search_matched_at` (tells scammers which rule fired). Move to column grants or views.
- **L-03** Functional defects that will push implementers to hacks: (a) `applications_period_when_accepted` requires `accepted_period IS NULL` for `no_show`, but `complete_job` and `mark_attendance` set `no_show` without nulling it, so any no-show fails the CHECK (either keep the period on `no_show` in the CHECK or null it); (b) `apply_to_job` re-apply leaves `cancel_kind` set, which violates `applications_cancel_kind_only_withdrawn` (fine) but if "fixed" by clearing `cancel_kind` it launders late-cancel penalties (a re-applied then free-withdrawn application loses its penalty): keep an immutable `penalty_events` table instead; (c) `release_unused_backups` selects jobs, then locks each one, but never re-checks the job status after the lock (a job cancelled in between would still release backups with credit).
- **L-04** `saved_searches` is directly writable by clients (policy `ss_all_own`) although 4.2 says `upsert_saved_search` caps at 5 and snaps the centre. The trigger that enforces both is not specified. Revoke direct DML and keep only the RPC, or write the trigger and test it (BEFORE INSERT OR UPDATE, count check with advisory lock, snapping with `ST_SnapToGrid` after cast to geometry).
- **L-05** Realtime: publish only `notifications` (and own `applications` if needed), not `jobs`, `profiles` or `ratings`. DELETE events leak primary keys only, but table choice matters. If Broadcast or Presence is ever used, add RLS on `realtime.messages`.
- **L-06** Hook log hashing and `audit_log` details: no phone numbers in `details`; assert in tests.
- **L-07** Availability: `jobs_select` evaluates three SECURITY DEFINER helpers per row, so `GET /rest/v1/jobs?select=*` repeated by a scraper is expensive; `map_jobs` accepts any bounding box. Cap bbox area and page size, require POST RPC for geo, set PostgREST `max-rows` to 100, wrap helper calls in scalar subqueries where possible.
- **L-08** Suspended or banned users keep read access until their access token expires (up to 1 hour), and `seeker_update`, `employer_update`, `saved_searches` and `notifications` policies do not check `account_status`. Make `is_active_user(auth)` part of those policies, and shorten the JWT lifetime to 15 to 30 minutes with refresh.
- **L-09** `apply_to_job` does not check that the job's employer is active (a temporarily suspended employer's jobs stay `open`). `FOR SHARE` on the job row writes a multixact per apply (hot-row bloat on viral jobs); `FOR KEY SHARE` plus the status check is enough.
- **L-10** `complete_job`: `p_attendance` is unbounded; reject arrays above 200 entries and non-UUID elements with a clean error.
- **L-11** Push: if logout cannot reach the server (offline), the previous user's device token keeps receiving that user's notifications on a shared phone. The re-register flow reassigns the token only when the next user logs in on the same device. Add server-side "last active device" rules and keep push bodies free of names when "hide sensitive content" is on.

---

## 6. What I checked and found sound

Authorization and RLS
- `anon` has no table privileges; default privileges on `public` are revoked; RLS is enabled on every table in `public` and `app_private` by a loop, with no policies in `app_private` (deny all). Fail-closed.
- `profiles` UPDATE is column-scoped (`display_name, photo_path, locale, active_mode`), so `account_status`, `suspended_until`, `deletion_requested_at`, `id` cannot be self-edited. `reputation` is a separate table with no write grant (reliability cannot be self-set).
- Jobs, applications, ratings, reports, blocks, notifications inserts have no client write path. Identity always comes from `app_private.uid()` (JWT), never from a parameter.
- Policy recursion between `jobs` and `applications` is correctly broken with SECURITY DEFINER helper functions (subject to the owner-bypass assumption in M-20).
- `nearby_jobs` is SECURITY INVOKER so RLS and block rules apply; it caps limit and radius, uses keyset pagination, and coordinates travel in POST bodies.
- Non-parties get 404 rather than 403 in `get_contact` and `submit_rating` (no existence oracle).

SECURITY DEFINER hygiene
- Every definer function sets an explicit `search_path` with `pg_temp` last, uses schema-qualified helper calls, and the RPC bodies shown contain no dynamic SQL (the only `format()` use is `%I`-quoted in the RLS-enable loop). No SQL injection path in the shown functions.
- State machines are enforced twice: RPC checks and triggers over transition tables. Illegal direct transitions fail even if an RPC has a bug.

Concurrency
- Single lock order (job row, then application rows) is applied consistently in `decide_application`, `withdraw_application`, `swap_in_backup`, `complete_job`, `release_unused_backups`. Counters change only under the job lock, with CHECK constraints as backstop and a nightly reconciliation.
- Double booking is declarative (exclusion constraint) and promotion handles `exclusion_violation` in a subtransaction. `swap_in_backup` rolls the swap-out back on `NO_BACKUP_AVAILABLE` by raising.
- Idempotency: `unique (employer_id, client_request_id)`, notification `dedupe_key` partial unique index with `ON CONFLICT`, and `SKIP LOCKED` outbox claiming.

Contact and privacy mechanics
- The phone number has a single copy in `auth.users`, is never copied to a table, never in notifications or analytics, and every disclosure is audited. Backups get no contact in either direction until promoted. Contact checks block state, job cancellation and the time window server-side.
- Seeker stored locations are snapped to about 1.1 km by trigger, precise GPS is per request and not persisted, so there is no stored precise seeker location to leak or triangulate. No endpoint returns distance from another user's stored location. The only exact coordinates exposed are job and employer pins (see H-05).
- Ratings carry fixed tags and no free text; they are immutable (no UPDATE/DELETE grant) and hidden until both submit or 7 days pass.

Auth, SMS, edge
- SMS hook design is correct in its essentials: Standard Webhooks signature verification, server-side captcha, `+91` regex allow-list, per-phone and global budgets, conversion-ratio monitor. Secrets for cron to Edge calls live in Vault, not in `cron.job` text.
- `screen-job-async` can only escalate `clear` to `held` and receives no user identifiers, so a prompt-injection in a job description cannot unhold or approve a scam post.
- Admin identity is separate from users, `aal2` is required and looked up live, the service-role key stays out of the SPA, and admin RPCs are audited (reference-data writes excepted, M-21).

Compliance
- Consent rows are versioned with withdrawal rows, retention table exists, tombstone approach preserves referential integrity, `deletion_ledger` replay is planned for restores, grace window is included, data minimisation (no email, ID, UPI, contacts) is stated.

---

## 7. Suggested order of work

1. Before any migration is written: fix C-01, C-02, H-01, H-02, H-04, H-05, H-08 in the design (these change the schema and grants, which is cheap now and expensive later).
2. Before first staging deploy: M-01, M-03, M-20, M-12, H-06 verification test against a staging Auth project, H-07 identity-flag table, M-16.
3. Before pilot users: M-02 (extend T15), M-09 dispute path, M-13/M-14/M-15 with counsel, M-17.
4. Add CI gates: tables without RLS, functions executable by anon/PUBLIC, owner lacks BYPASSRLS, columns writable by `authenticated` (list must equal the allow-list), policy-matrix pgTAP for every role (anon, user A, user B, blocked, suspended, un-onboarded, moderator, admin without aal2), and the new tests named above (forbidden jsonb keys, refreshed-token deletion, storage list isolation, user_metadata ignored).
