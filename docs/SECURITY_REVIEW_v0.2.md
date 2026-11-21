# Security Re-Review: ARCHITECTURE v0.2 and docs/sql 01 to 07

Reviewer: Application Security | Date: 2026-11-21 | Predecessor: SECURITY_REVIEW.md (2 critical, 8 high, 21 medium, 11 low; left unchanged)
Method: desk review. I read ARCHITECTURE sections 8 and 11, DECISIONS D1-D16 and every line of 01 to 07. **Nothing was run.** Every exploit and every SQL error below comes from reading, and must be confirmed by a pgTAP or integration test in slice 0. "Verify" marks things that depend on Supabase/GoTrue/CLI behaviour I cannot see.

## 1. Summary

| Severity | New findings in v0.2 | Notes |
|---|---|---|
| Critical | 0 | Both original criticals are closed in the SQL |
| High | 2 | N-01 location averaging, N-02 first-job review bypass |
| Medium | 13 | N-03 to N-15 |
| Low | 10 | N-16 to N-25 |
| SQL defects (section 4) | 10 | 4 would break local runs; they are listed separately, not in the counts above |

Original findings: C-01, C-02(partly), H-01(partly), H-02, H-03, H-04, H-05(partly), H-08 (partly, spec-only for edit_job) are materially fixed in the SQL. H-06 is unverifiable until hosted Auth. H-07 is only partly fixed because the deletion RPC is spec-only and the carry logic is buggy.

Verdict: **go for slice 0**, after the short "must fix before slice 0" list in section 5 (all are SQL errors or seed gaps that would fail the first `supabase db reset` or the first test run, not design changes).

---

## 2. Verification of every original critical and high finding

| Id | Verdict | Evidence (file / function) |
|---|---|---|
| C-01 direct-write grants | **Fixed** | `03_security.sql`: only `grant select` (column lists for profiles, employer_profiles, jobs, applications, reports, notifications). No INSERT/UPDATE/DELETE grant anywhere; baseline revokes default privileges for both owner roles. Writes only via `accept_terms`, `complete_onboarding` (one-shot, `ALREADY_ONBOARDED`), `upsert_seeker_profile`, `upsert_employer_profile` (`04_functions.sql`). `verification_level` is never a parameter. Caveat: gate 3/4 (no DML, column list equals fixture) must be a real CI test. |
| C-02 contact reveal | **Partly** | Fixed: `get_contact` and `decide_application` now require `moderation_status = 'clear'`, `is_active_user(counterparty)`, not blocked; backups cannot reveal (status must be accepted/attended); one window definition (end_at + 48h); `employer_tier()` is server-computed; `complete_job` needs `clock() >= end_at`; `post_job` lead-time rule; new employers need worker `confirmed_at` before the number is released; distinct-seeker cap. Not fixed: (a) first-job review is bypassable (N-02); (b) the distinct cap is racy (N-04); (c) "established" is never revoked and can be built by two colluding employers with aged sock workers (N-05). |
| H-01 storage list/read | **Partly** | `03_security.sql` `avatars_read` / `jobphoto_read` narrow SELECT per bucket, listing no longer enumerates strangers, raw uploads are confined to `{uid}/incoming/*`, final names cannot be written by clients (insert policy requires `[2]='incoming'`). Gap: `can_read_avatar` grants read of the WHOLE folder `{uid}/` of any employer, which includes a dual-role user's seeker avatar, superseded avatars and raw `incoming` objects (N-06). |
| H-02 ratings | **Fixed (table level)** | `ratings` and `reputation` have no grant at all; no policy needed. Residual: `get_ratings`, `get_public_profile`, `pending_ratings` are spec-only, so the masking cannot be confirmed yet. |
| H-03 ghost bookings | **Fixed with residual** | `cancel_job` clears `accepted_period` for accepted and backup rows and sets `job_cancelled`; `withdraw_application` and `unaccept_worker` null the period; `applications_period_when_booked` CHECK ties status to period; no_show/attended keep the period deliberately (E-02, consistent with the CHECK). Residual: a rival can still squat a worker's window with a live job and the worker pays a penalty to leave (N-11); `edit_job` and `admin_moderate_job` are spec-only and must also keep the period in sync (N-13). |
| H-04 onboarding gate | **Fixed** | `app_private.assert_onboarded` (onboarded_at plus latest terms/privacy consents equal to config versions) is the first call of every implemented write RPC. Gap: the invoker feed `nearby_jobs` has no such gate (N-17, low). |
| H-05 exact location | **Partly** | Exact points live only in `app_private.job_private` / `employer_private`; `jobs`/`employer_profiles` expose `public_location` (column grants). Distance and band come from the published point, so band edges cannot triangulate beyond the published centre. `get_job_location` releases exact only to accepted/attended, not blocked, and for the window. **But** the offset is fixed per job, not per location: every new job re-fuzzes (N-01). |
| H-06 OTP brute force | **Not verifiable** | Design only (`sms_counters`, `otp_challenges` Plan B). Must be tested against hosted GoTrue; keep as launch gate. |
| H-07 deletion / ban evasion | **Partly** | Tables exist (`identity_flags` keyed by HMAC, `reliability_carry`), `handle_phone_confirmed` blocks banned phones. But `request_account_deletion`, `admin_user_action`, `purge_user` are spec-only; the carry copies only no_shows and is not idempotent (N-10); `age_gate_fail` flags are written but never read, and onboarding can be retried at once (N-03); hmac is NULL if the vault secret is missing (D-4). |
| H-08 jsonb mass assignment | **Fixed for post_job; Partly overall** | `post_job` calls `assert_keys` with a 17-key allow-list, reads each key with explicit cast, forces `employer_id = uid`, status `'open'`, moderation computed server-side; `photo_path` CHECK pins the employer folder. `edit_job`, `respond_job_edit`, `repost_job` are spec-only; the same pattern must be used (N-13). |

---

## 3. New findings

### High

**N-01 Cross-job averaging recovers a household's exact location** (`04_functions.sql` `post_job`, `fuzz_point`; D12)
`upsert_employer_profile` keeps the profile offset fixed (re-fuzz only if the point moved >50 m). `post_job` does not: it takes `lat/lng` from the request and calls `fuzz_point` again for every job. A household that posts N jobs publishes N independent centres, each uniform in a disk of 0.6 x 750 = 450 m around the true point. A scraper averages them; standard error per axis is about 225 m / sqrt(N), roughly 75 m after 9 jobs and 45 m after 25. Reposts and edits (spec-only) would repeat it. D12 says "fixed offset" and "cannot be triangulated"; this satisfies it per job but not per place.
Fix: derive the centre deterministically from the exact point: `offset = HMAC(pepper, snapped_exact_to_25m)` mapped to (distance, bearing), or look up `employer_private`/previous `job_private` for the same exact point (within 50 m) and reuse its published centre. Apply the same in `repost_job`, `edit_job`. Test: post 20 jobs at one pin, assert one distinct `public_location`.

**N-02 First-job pre-moderation is bypassed by posting a second job** (`post_job`)
`v_new_ct` counts jobs with `status <> 'draft'`. The first job is inserted as `status='open', moderation_status='held'`, so immediately afterwards `v_new_ct = 1` and the second job (new employers may post 2 per day) goes live as `clear` with no review. A scam employer posts one benign decoy and one real scam. The disposition table claims "first-job review always on".
Fix: hold while the employer has no job that a moderator released: e.g. `employer_trust.first_job_cleared boolean` set by `admin_moderate_job(clear)`, or hold every job of a `new` employer until one has been released. Skip only for `verified`. Test: new employer posts two jobs back to back, both held.

### Medium

**N-03 Age gate can be retried immediately; failure flag is inert** (`complete_onboarding`, `handle_phone_confirmed`)
A failed DOB returns `AGE_NOT_ELIGIBLE` and increments `age_gate_failures`, but nothing reads the counter, and the profile is still not onboarded, so the user calls again with another DOB. The `age_gate_fail` identity flag is not in the list `handle_phone_confirmed` honours (`ban`, `minor_attempt`). Fix: if `age_gate_failures >= 1` or an unexpired `age_gate_fail` flag exists, always return `AGE_NOT_ELIGIBLE`; allow only an admin reset. State clearly in counsel notes that self-declared DOB is not verification.

**N-04 Contact reveal cap is raceable** (`get_contact`)
The distinct-seeker cap is a plain count then insert with no lock and no `rate_limit`. N parallel calls over N accepted workers each see `v_n < cap`. Fix: `pg_advisory_xact_lock(hashtextextended('reveal:'||uid,0))` before the count, or take it from `rate_limit` semantics. Note also the cap uses `now()`, the rest uses `clock()`.

**N-05 "Established" is never revoked; ring still feasible** (`evaluate_employer_trust`, `employer_tier`)
The nightly function only upserts rows that still qualify, ignores `employer_incidents`, held/removed jobs, bans and upheld reports, and never sets `established=false` for an employer who now has incidents (only re-evaluates those present in the join). A ring of two employers plus three workers aged 14 days, attending each other's jobs, satisfies "each worker also attended a different employer". Time cost is about 3 weeks; payoff is no worker-confirm gate and a 60/day cap. Fix: demote on any tier>=2 incident, upheld report, hold/removal or ban; require that the "different employer" is itself `established` or `verified`; add an admin "freeze trust" switch. Also see D-3: the nightly job does not even run yet.

**N-06 Dual-role users expose their whole avatar folder to all signed-in users** (`can_read_avatar`)
The rule "folder belongs to an active employer" opens `{uid}/*` to everyone, including raw `{uid}/incoming/*` objects (pre-reencode, may carry EXIF) and old avatars. Seekers who also have an employer profile (one `auth.users` row, `active_mode`) are common. Fix: separate bucket or prefix for business photos (`business-photos`), compare `name` to `employer_profiles.photo_path`, never expose `incoming/`.

**N-07 Default PUBLIC EXECUTE on new functions** (`01_baseline.sql`)
`alter default privileges ... in schema public revoke execute on functions from public` does not remove the built-in global default (PUBLIC has EXECUTE on new functions). Protection therefore depends on `grant_rpc_catalogue()` being the last statement of every migration that adds a function. A forgotten call exposes a SECURITY DEFINER function to `anon` through PostgREST. Same for `app_private` (not exposed, but defence in depth). Fix: also run `alter default privileges for role X revoke execute on functions from public;` without `IN SCHEMA`, and add gate 2 as a blocking CI test. (Gate 2 as written is correct in direction; keep it.)

**N-08 Compensation can be used to hold an employer hostage; no timeout path** (`employer_mark_compensation_paid`, `confirm_compensation_received`, `post_job`)
Posting is blocked until the worker taps received/waive. A worker (or a hostile account that applied to a victim employer's job and was accepted) can refuse indefinitely and demand more money off-app. `flagged_review` rows never expire and `admin_resolve_cancel_review` is spec-only. Fix: auto-settle `employer_marked_paid` after 7 days unless the worker objects; objection opens an admin dispute; `owed` older than 30 days turns into admin review; add per-worker cap on simultaneously held comps. Also cap comp per employer per 30 days.

**N-09 Dispute freeze is unlimited; attendance flips slide the window** (`dispute_attendance`, `mark_attendance`, `refresh_seeker`)
Any no_show can be frozen with one tap, and `admin_resolve_dispute` is spec-only, so a chronic no-show can dispute everything. `mark_attendance` resets `attendance_marked_at` on every flip, so the 48 h correction window can be extended by flipping, enabling post-reveal retaliation (attended to no_show after a bad rating), and a fresh no_show on the same application cannot be disputed because `disputed_at` is already set. Fix: max 2 open disputes per worker, SLA on admin queue, no flip after rating reveal, do not update `attendance_marked_at` on flips, clear `disputed_at` when the status changes.

**N-10 Reliability carry is not idempotent and covers only no-shows** (`handle_phone_confirmed`)
Every UPDATE of `phone_confirmed_at` re-inserts N carried `no_show` events (null `application_id`, so the unique index never conflicts). Fix: run the carry only when the profile row was actually created (`insert ... returning`), and carry late cancels too. `request_account_deletion` must write the carry (spec-only): deletion must also be refused when an accepted job starts within 24 h and when compensation is owed.

**N-11 Slot squatting by a rival employer** (`decide_application`, `withdraw_application`)
A (fake) employer accepts a target worker for a window, which blocks the worker's real acceptance elsewhere (exclusion constraint). Leaving costs a withdrawal penalty (early cancel weight 0.75, excused once per 30 days). Fix: penalty-free withdrawal within 2 h of acceptance; cap simultaneous accepts per new employer (max_needed is 5, fine); the first-job review (N-02) is the main control.

**N-12 Test OTP and local seed can reach a hosted project** (`ARCHITECTURE 8.2`, `07_seed_local.sql`)
Gate 8 is a grep on a config file. `supabase config push` and `supabase link` + `db reset --linked` use `config.toml` and `seed.sql`, which contain the fixed code `123456`, nine fixed phones and (per the seed plan) an admin. Fix: keep test_otp and seed in `config.local.toml`/a separate seed path used only by a local-only script; hosted remote override `[remotes.<name>.auth.sms] test_otp = {}`; CI refuses to run `supabase config push` or `db reset --linked`; seed.sql should abort itself when `current_setting('app.env', true)` is not `local` or when `auth.users` already holds non-seed rows. Use phone numbers from a range you control (the 99999 xxxxx series may belong to real subscribers).

**N-13 Spec-only mutators carry the original risks** (`edit_job`, `respond_job_edit`, `repost_job`, `admin_moderate_job`, `request_account_deletion`)
Nothing is wrong yet, but the rules must be stated in the slice: edit must use `assert_keys`, must not re-fuzz location (N-01), must re-derive `accepted_period` for accepted rows (otherwise the exclusion constraint no longer matches the real window), and must not let an employer shift `start_at` to dodge the cancel tier (treat a start move >2 h or any move to a later day as a cancel for tier purposes, or lock edits under 24 h). `repost_job` must apply the `COMPENSATION_OWED` block and the new-employer limits. `admin_moderate_job(remove)` must clear periods and not create comp records.

**N-14 Un-accept "unconfirmed" lets employers drop workers penalty-free to themselves and penalises workers** (`unaccept_worker`)
After the flag, an employer can un-accept inside the last 2 h with no incident and no compensation, and the worker takes an `unconfirmed_swap` event even if the push never arrived (`push` may be `failed`). Fix: require `notifications.push = 'sent'` (or in-app seen) for the confirm prompt before the swap is scored; log an employer incident for un-accepts under 2 h regardless of reason.

**N-15 Same-day rescue boost helps scam funnels** (`nearby_jobs`, `start_rescue`)
Rescued workers see every open job on that IST day first (rank 0), including jobs of brand-new employers. A scam employer posting same-day jobs reaches desperate workers first. Fix: boost only `verified/established` employers or jobs with released review; keep the push body count-only (it is: no job details, no location). The push cannot leak location to the employer; it is sent to the worker only.

### Low

- **N-16** `cancel_job` `p_note` (300 chars) is unscreened and readable by applicants (`jobs.cancel_reason` is in the column grant): an off-platform contact channel. Run `screen_text(...,'profile')`.
- **N-17** `nearby_jobs` is an invoker function with no `assert_onboarded` and no rate limit: any OTP-only account can scrape all jobs and employer profiles.
- **N-18** `upsert_employer_profile` keeps the old published point when the old and new exact points are within 50 m, even if `business_type` changed to `household`: an exact point stays published under an `approx` label. Re-fuzz when exposure changes.
- **N-19** `app_private.reliability_events` is not append-only at DB level (audit_log is). Add a trigger forbidding DELETE and all UPDATEs except `voided`/`disputed`.
- **N-20** `app_private.active_rescue_day(uuid)` and `is_blocked_either(uuid,uuid)` are executable by `authenticated` with arbitrary arguments (oracles) if `app_private` is ever exposed. Keep `[api] schemas = ["public"]` (CI-assert it); make `active_rescue_day` take no argument.
- **N-21** `post_job` idempotent replay always returns `moderation:'clear'` even if the job is held.
- **N-22** `now()` and `app_private.clock()` are mixed (`is_active_user`, `nearby_jobs`, `mark_attendance`, `submit_rating`, cron bodies): time-travel tests will pass or fail inconsistently and some rule edges are untestable. Not exploitable.
- **N-23** `block_identity_change` relies on a GUC the Auth service cannot set; legitimate phone changes and admin API edits will fail, and the trigger may collide with GoTrue flows (verify on the installed version).
- **N-24** `complete_job` does not check `moderation_status`: a held job can be completed, producing reputation and "established" credit.
- **N-25** `accept_terms` inserts three consent rows per call with no limit.

---

## 4. SQL defects found by reading (nothing was executed)

| # | File / function | Defect | Effect |
|---|---|---|---|
| D-1 | `04` `cancel_job` | `insert into compensation_records ... select ..., case when v_emerg then 'flagged_review' else 'owed' end from applications` : a CASE of two unknown literals resolves to text, which has no assignment cast to `comp_status` | Likely `column "status" is of type comp_status but expression is of type text` for every tier 2/3 cancel. Fix: `(case ... end)::comp_status`. |
| D-2 | `04` `apply_to_job` vs `02` `applications_cancel_kind_only_withdrawn` | Re-apply sets `status='pending'` but keeps `cancel_kind`; the CHECK demands `cancel_kind is null or status='withdrawn'` | A worker who withdrew from accepted gets a raw 23514 error when re-applying. Decide intent: raise `ALREADY_WITHDRAWN` explicitly (preferred, keeps laundering blocked) or drop the CHECK. |
| D-3 | `05` `nightly` | Calls `reconcile_counters`, `apply_retention`, `kick_account_purge` (spec-only, do not exist). The command is one transaction, so `evaluate_employer_trust` rolls back too. Also `select distinct user_id, 'seeker'` into an enum column may be typed text after DISTINCT (verify) | Nightly job fails every run; trust is never evaluated. Add stub functions or split into separate `cron.schedule` entries; cast `'seeker'::app_mode`. |
| D-4 | `04` `phone_hmac`, `07` seed | The vault secret `phone_pepper` is never created. `hmac(text, NULL, 'sha256')` returns NULL | `identity_flags.phone_hmac` is the PK, so the age-gate failure path raises NOT NULL instead of returning `AGE_NOT_ELIGIBLE`; ban lookup silently matches nothing. Seed `vault.create_secret(...)` locally. |
| D-5 | `05` `handle_phone_confirmed` | Not idempotent (see N-10) | Penalty multiplication. |
| D-6 | `04` `start_rescue` / `cancel_job` | Called inside the loop before the job row is set to cancelled; the cancelled job itself passes `find_rescue_jobs` when `confirmed_count < needed_count`, since the worker's own period has just been cleared | Rescue push may count the job that was just cancelled. Call after the job update, and exclude `p_source_job`. |
| D-7 | `07_seed_local.sql` | Is a comment plan, not SQL (only the `runtime` row and the auth.users loop run). `uuid_generate_v5`/`uuid_ns_url()` need uuid-ossp and a schema-qualified call; no profiles, jobs or admin exist | Tests T1 to T6 and the slice 0 exit criteria cannot run from this seed. |
| D-8 | `01_baseline.sql` | `alter default privileges for role supabase_admin ...` needs membership in that role; `drop extension pg_graphql` needs ownership | May fail under the local `postgres` role (verify). |
| D-9 | `04` `refresh_seeker` | Ratings visible after 7 days are only counted when the user is marked dirty; `fold_visible_ratings` (the job that does it) is spec-only | Delayed ratings never reach `reputation`/`employer_profiles.rating_avg`. |
| D-10 | `03` storage policies | Creating policies on `storage.objects` from a migration requires the right role (verify); `jobs_feed_*` partial indexes use `status in (...)` with an enum literal list, fine | None expected, confirm in slice 0. |

Things I checked and found sound: every SECURITY DEFINER function I read sets `search_path` (gate 7 will hold); lock order in accept/withdraw/cancel/unaccept/promote is consistent (job row, applications by id, per-seeker advisory lock, try-lock in promotion); application and job transition tables cover every status change the functions perform; keyset pagination row comparison types match; `nearby_jobs` column list lines up with its alias list (27) and return table (26 output).

## 5. Verdict and work lists

**Acceptable to start slice 0** (local build and run of the migrations). None of the new High findings blocks local development; they are design bugs to be fixed in the first slices, with tests.

**Must fix before slice 0 (so `db reset` and the first tests run):**
1. D-1 enum cast in `cancel_job`.
2. D-2 re-apply vs CHECK (pick behaviour).
3. D-3 nightly cron: stubs or split, `'seeker'::app_mode`.
4. D-4 vault `phone_pepper` secret in local seed.
5. D-7 write the real `seed.sql` (profiles, onboarding rows, jobs, admin, uuid-ossp call qualified).
6. N-12 move test_otp and seed out of the default `config.toml`/seed path, add the CI refusal; this is cheap now and expensive later.
7. N-02 first-job review rule (one-line logic change, and it is the main C-02 brake).
8. N-01 deterministic published centre (changes `post_job` signature behaviour, easier before data exists).

**Verify during slice 0:**
- `supabase db reset` with zero errors under the local `postgres` role (D-8, D-10, trigger on `auth.users`, `block_identity_change` with GoTrue first-time phone confirm, N-23).
- All 8 CI gates as real tests; add a gate that every `rpc_catalogue` name has a function and every public function is in it (N-07).
- pgTAP: as an un-onboarded user every RPC returns PT412; column privileges equal the fixture; ratings/reputation have no SELECT; blocked user gets NOT_FOUND; backup cannot `get_contact`/`get_job_location`; held job blocks `get_contact`.
- Concurrency (T6/T9/T15): parallel `get_contact` cap (N-04), cross-job accept, withdraw+promote, rating reveal pair.
- Time travel via `app.test_now` end to end, and reconcile `now()` vs `clock()` (N-22).
- Storage: user B cannot list or read user A's avatar, incoming objects, or a dual-role user's folder (N-06).
- D15 flows after D-1 and D-6: tier boundaries 24h/8h/2h, emergency claims, posting block, un-accept comp, rescue push content.
- Hosted-phase items (keep as launch gates): H-06 OTP per-phone attempt behaviour, `amr` for M-12, Cloudflare rules, retention figures with counsel.

**Fix in the slice that builds the spec-only functions:** N-03, N-05, N-08, N-09, N-10, N-11, N-13, N-14, N-15, and the Low list.
