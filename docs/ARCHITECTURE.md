# Architecture: Find My Work (FMW), Stage 1 (Kottayam pilot)

Version 0.3 (2026-11-22) | Author: Backend Architect | Inputs: PRODUCT_SPEC.md, DECISIONS.md (D1 to D17, authoritative), SECURITY_REVIEW.md and SECURITY_REVIEW_v0.2.md, REALITY_CHECK.md and REALITY_CHECK_v0.2.md
Status: design for review. **All SQL in this document and in `docs/sql/` is unexecuted design-time DDL; v0.3 changed most of it and none of the changes has been run either.** It has never been run. It becomes trusted only after `supabase db reset` plus the pgTAP suite in section 9 pass in CI (slice 0 exit criterion). Treat it as a precise specification, not tested code.

## Changelog

**v0.3 (2026-11-22)** fixes from SECURITY_REVIEW_v0.2 and REALITY_CHECK_v0.2 and applies D17 exactly. In place edits, no structural rewrite. **Everything below is unexecuted.**

| Area | Change |
|---|---|
| New section | **Canonical parameters** (below): every tunable in one table. Other docs cite it; values live in `app_config` (`06_reference_data.sql`). |
| SQL bugs | (D-1) `cancel_job` casts the CASE to `comp_status`; `handle_phone_confirmed` casts to `account_status`; `'seeker'::app_mode` in the decay refresh. (D-2) re-apply after a confirmed cancel raises `ALREADY_WITHDRAWN` (no CHECK violation, a cancel stays un-launderable), and `record_reliability_event` returns the stored excused flag. (D-3) the nightly cron is split into six separate entries; `reconcile_counters`, `apply_retention` (short-lived data), `kick_account_purge` now have bodies; cron bodies are functions. (D-4) `phone_hmac` raises `PEPPER_MISSING` instead of returning NULL; the local seed creates the vault secrets. (D-6) rescue starts after the cancel and excludes the source job. (D-7) real seed. (D-8) baseline privilege statements tolerate a non-superuser role. (D-9) `fold_visible_ratings` written. Phone-number screening regex no longer matches dates. Zero-width characters are written as escapes. |
| N-01 (high) | Published circle centre is **deterministic per place** (`place_centre`: reuse within 50 m, else HMAC of the snapped point with a vault pepper). 20 posts at one pin give one centre. Radius 750 m and 2 km bands unchanged. |
| N-02 (high) | First-job review: every job of a `new` employer is held until a moderator releases one (`employer_trust.first_job_cleared_at`). Second job no longer bypasses it. Held jobs cannot be completed (N-24). |
| N-03 / N-10 | Age gate: cooldown (30 days) and permanent block after 3 failures, read from the account and from the phone-HMAC flag; `identity_flags` key is now `(phone_hmac, kind)`. Reliability carry runs once, only when the profile is created, and carries late cancels too. |
| Local safety (N-12) | `test_otp`, the seed and `runtime.env` moved out of the default config: default `config.toml` is hosted-safe, local overlay and seed live under `supabase/local/`, applied only by a local script that guards the target; `clock()` also needs the DB GUC `app.env = 'local'`. **Gate 8 is now a real check** (`ci_gate_violations()` database half plus a TOML-parsing script). All 8 gates are real queries plus a new gate 9 (catalogue vs functions). |
| D17 | "Still coming?" 28 h before start; an unconfirmed swapped-out worker goes to **Standby with no penalty** (`unconfirmed_swap` removed from enum, ledger, weights); lead time 120/60 min; backups default 1 only when N >= 3 and N + B within the cap; rating allowed after completion (paid only a trust signal); compensation base and **7-day auto-settle**; **compensation contact exception** in `get_contact`; un-accept allowed with D15/D17 consequences; free withdrawal within 2 h of acceptance or promotion. |
| Other review items | N-04 reveal-cap lock; N-05 `established` demotion; N-06 per-object avatar read; N-07 global PUBLIC-execute revoke; N-09 attendance window cannot be slid, 2 open disputes max; N-14 prompt delivery and tier-3 incident for swaps; N-15 rescue boost only for trusted employers; N-16 cancel note screened; N-17 empty feed for un-onboarded callers; N-18 exposure recomputed; N-19 ledger append-only trigger; N-20 `active_rescue_day()` takes no argument; N-21 replay returns real moderation; N-22 `clock()` used for business timestamps; N-24; N-25. |
| Catalogue | `app_private.rpc_catalogue` carries `status` (written / spec_only) and `slice`. **Appendix B lists every in-scope RPC still without a body (37) with its slice.** Bodies written now for S0 and S1: `update_profile`, `set_active_mode` (plus the S0 `get_public_config`). `admin_moderate_job` is split into `admin_approve_job` and `admin_remove_job` (BACKLOG v0.3, S2). |
| Categories | The 11 categories now match PRODUCT_SPEC section 7. |

**Still open after v0.3 (see 12.1):** how the new-employer "Yes, I'm coming" opens at acceptance (default: a button available from acceptance, S4), unconfirmed-swap exemption from the employer's tier 1 and 2 record, and the phone range used for local test accounts.

**v0.2 (2026-11-21)** rewritten as one coherent document (not a diff). Main changes:

| Area | Change |
|---|---|
| Security | All 2 critical and 8 high findings fixed in the design (H-06 with a hosted launch gate); 17 of 21 mediums and all 11 lows fixed; M-14 deferred, M-09, M-16, M-21 partly deferred, M-13 needs counsel figures, with reasons (section 11). |
| Write path | `authenticated` now has **no INSERT/UPDATE/DELETE on any table**, not even self-owned profile columns. Column-level SELECT only. Every write is an RPC. Profile and storefront writes moved to `upsert_*` RPCs (C-01). |
| Gate | New `assert_onboarded()` (onboarded + current terms/privacy consent) at the front of every RPC except onboarding (H-04). |
| Location | D12: exact points live only in `app_private`; the API schema holds a published point (exact for business premises, fixed per-job offset circle otherwise), distance bands, exact address released on acceptance (H-05). |
| Reliability | D13 ladder as a scored-event ledger (`reliability_events`) with 90-day half-weight decay, 3-event minimum, excused cancellation once per 30 days, warning/restricted/paused states. |
| Employer cancels | D15 tiers, owed-compensation records, posting block until the worker confirms receipt, emergency flag, same-day rescue push and feed boost, and employer un-accept of a confirmed worker. |
| Lifecycle | E-01 filled jobs stay open for standby until start. E-02 booked window kept for `no_show`. E-03 absolute due-time reminders (same-day safe). D11 auto-complete at +72h with +24h/+48h reminders. |
| Contact | ONE window definition: until `job.end_at + 48h`. The 14-day sentence is gone. |
| Ratings | Allowed after completion for attended workers regardless of paid. Paid is a trust signal only. |
| Local-first | New section 8 (D14): Supabase CLI + Docker, fixed local-only test OTP, seed data, migration layout. |
| Admin | No admin SPA in the pilot: Supabase Studio plus audited admin RPCs (REALITY section F). |
| Branding | App name is Find My Work (FMW); the name is a single config token, not in the schema. |

Document map: this file = design and rules. `docs/sql/01_baseline.sql` ... `07_seed_local.sql` = DDL and function bodies (unexecuted), one file per migration (section 8.4).

---

## Canonical parameters

**One table for every tunable value.** Other documents (SPEC, BACKLOG, UX_FLOWS) cite this table instead of repeating numbers. The value lives in `app_private.app_config` (seeded by `06_reference_data.sql`) unless the Source column says otherwise. All values are D17 defaults, unexecuted, and changeable without a deploy except where noted.

| Parameter | Value | Config key / source | Used by |
|---|---|---|---|
| "Still coming?" prompt | **28 h before start**; immediately at acceptance when lead is under 28 h | `reminders.confirm_prompt_hours_before` = 28 | `schedule_application_reminders`, cron `confirm-request` |
| Unconfirmed flag to employer | prompt + min(6 h, lead / 4); never later than start - 30 min, otherwise none | `reminders.flag_grace_max_hours` = 6, `flag_min_before_start_minutes` = 30 | cron `unconfirmed-flag` |
| Job reminder | start - 3 h, only if the prompt is earlier than that | `reminders.reminder_hours_before` = 3 | cron `reminders` |
| Worker cancel early / late split | **24 h**: 24 h or more is early, under is late (exactly 24 h is early) | `reliability.late_cancel_hours` = 24 | `withdraw_application` |
| Free withdrawal | within **2 h** of acceptance or promotion: no penalty, no cancel record | `reliability.free_withdraw_hours` = 2 | `withdraw_application` |
| Excused worker cancel | first cancel (early or late) in any rolling **30 days** | `reliability.excuse_window_days` = 30 | `record_reliability_event` |
| Employer cancel / un-accept tiers | tier 0: **24 h** or more, nothing; tier 1: 8 h to under 24 h, logged; tier 2: 2 h to under 8 h, **25 %**; tier 3: under 2 h, **50 %** | `cancel_tiers.tier1_hours` = 24, `tier2_hours` = 8, `tier3_hours` = 2, `pct2` = 25, `pct3` = 50 | `cancel_job`, `unaccept_worker` |
| Compensation cap | **INR 300** per affected worker | `cancel_tiers.cap_inr` = 300 | `comp_amount` |
| Compensation base | job minimum pay (`pay_min_inr`); hourly jobs: hourly rate x min(8, job hours) | `compensation.base`, `hourly_max_hours` = 8 | `comp_amount` |
| Emergency claims | 2 in 90 days are flagged for review; further claims count as ordinary | `cancel_tiers.emergency_claims_per_90d` = 2 | `cancel_job` |
| Un-accept compensation | on (tiers 2 and 3) | `cancel_tiers.unaccept_compensation` = true | `unaccept_worker` |
| Compensation contact | the employer and worker of that pair keep each other's number until settled or **7 days** after the record was created | `compensation.contact_days` = 7 | `get_contact` |
| Compensation auto-settle | an unanswered "I received it" (status `employer_marked_paid`) settles after **7 days** | `compensation.auto_settle_days` = 7 | cron `comp-autosettle` |
| Same-day rescue trigger | **any employer cancel or un-accept under 24 h before start** (tier 1 or above); not for an unconfirmed swap | `rescue.trigger_hours` = 24 (= `cancel_tiers.tier1_hours`) | `cancel_job`, `unaccept_worker` |
| Rescue candidates | same IST day, start more than 45 min ahead, within max(15 km, worker radius), at most 20, only jobs of verified / established / already-cleared employers | `rescue.min_lead_minutes` = 45, `radius_m` = 15000, `max_jobs` = 20 | `find_rescue_jobs`, `nearby_jobs` rank |
| Distance band | **2 km** wide ("about 4 to 6 km") | `location.band_km` = 2 | `nearby_jobs` |
| Approximate circle | radius **750 m**; published centre within 0.6 x radius of the true point and **fixed per place** (reused within 75 m since 2026-11-23, because the stored point is now the snapped one) | `location.approx_radius_m` = 750, `offset_max_fraction` = 0.6, `place_reuse_m` = 50 | `place_centre` |
| Exact address window | until job end + 6 h | `location.exact_after_end_hours` = 6 | `get_job_location` |
| Pilot area | bounding box 9.30, 76.30 to 9.95, 76.95 | `location.pilot_bbox` | `in_pilot_area` |
| Contact window | job `end_at` + **48 h** | `contact.window_hours_after_end` = 48 | `get_contact` |
| Reveal caps | distinct workers per day: 15 new employers, 60 verified / established | `contact.daily_distinct_cap_new` = 15, `daily_distinct_cap_established` = 60 | `get_contact` |
| New-employer worker gate | on: a new employer gets a number only after the worker's "Yes, I'm coming" | `contact.new_employer_gate` = true | `get_contact` |
| Rating window | **7 days** after completion; ratings hidden until both submit or 7 days pass; allowed after completion whether or not paid | `lifecycle.rating_window_days` = 7 | `submit_rating` |
| Attendance | reminders to the employer at end + 24 h and + 48 h; auto-complete at end + **72 h**; correction window 48 h; dispute window 7 days, 2 open disputes per worker | `lifecycle.attendance_reminder_hours`, `auto_complete_hours` = 72, `correction_hours` = 48, `dispute_window_days` = 7, `max_open_disputes` = 2 | lifecycle cron, `mark_attendance`, `dispute_attendance` |
| Paid reminder | completion + 3 days (repeats for 7 more days) | `lifecycle.paid_reminder_days` = 3 | cron `payment-nudges` |
| Posting lead time | **120 min** new employers, **60 min** verified / established; horizon 60 days | `jobs.min_lead_minutes_new` = 120, `min_lead_minutes_trusted` = 60, `max_horizon_days` = 60 | `post_job` |
| Posting caps | new: 2 posts/day, 3 active jobs, at most 24 h long, **N + B at most 5**; others: 5 posts/day, N + B at most 100 | `jobs.new_employer_posts_per_day`, `new_employer_active_jobs`, `new_employer_max_hours`, `new_employer_max_slots` = 5, `posts_per_day`, `max_slots` | `post_job` |
| Backups default | server default B = 1 **only when N is 3 or more**, trimmed so N + B stays within the cap (N=2 gives 0, N=5 new gives 0); an explicit B is validated, never changed; B at most 20 | `jobs.backup_default` = 1, `backup_default_min_needed` = 3 | `post_job` |
| First-job review | every job of a `new` employer is held until a moderator releases one job; verified employers skip | `jobs.first_job_review` = true; `employer_trust.first_job_cleared_at` | `post_job`, `release_held_job` |
| Application limits | 30 per day, 20 pending, 3 applications per job | `limits.apply_per_day`, `apply_pending_max`, `apply_max_reapply` | `apply_to_job` |
| Other action limits | report 10/day, block 50/day, export 3/day, accept terms 5/day | `limits.*` | respective RPCs |
| Reliability score | prior 4 good of 5; weights no-show 3.0, late 2.0, early 0.75; backup credit 0.25; events older than 90 days count half; thresholds apply from 3 scored events | `reliability.prior_good`, `prior_total`, `w_*`, `credit_backup`, `decay_days` = 90, `decay_factor`, `min_scored` = 3 | `refresh_seeker` |
| Ladder | normal 0.60 and up; warning under 0.60; restricted under 0.45; paused under 0.30 for 7 days | `reliability.warn`, `restrict`, `pause`, `pause_days` | `refresh_seeker`, `seeker_booking_block` |
| OTP | expiry **300 s**; resend 60 s; per-phone hook budget 1 per 60 s, 5 per hour, 10 per day; the fixed test code exists only in the local overlay | hosted Auth settings and `send-sms-hook` (not in `app_config`); local: `supabase/local/config.local.toml` | Auth |
| Age gate | 18 or older; after a failed date of birth no retry for **30 days**; permanent after 3 failures (admin reset only) | `age_gate.min_age`, `cooldown_days` = 30, `max_failures` = 3 | `complete_onboarding` |
| API and paging | page 20, max 50; `max_rows` 100; `statement_timeout` 8 s; client timeouts 10 s read, 15 s write; JWT 1800 s; attendance array at most 200 | PostgREST / Auth config, `complete_job` | client and server |
| Retention | notifications 90 d; `rate_events`, `sms_counters` 30 d; device tokens 60 d; `contact_reveals` 12 months; ledger, incidents, compensation 24 months; dump 14 d; PITR 7 d; deletion grace 7 d | `apply_retention` (short-lived data) and section 6.4 | nightly crons, S7 |


## 0. Guiding decisions

| Decision | Choice | Reason |
|---|---|---|
| Pattern | Modular monolith: Postgres is the application. Rules live in SQL functions. Edge Functions only where SQL cannot reach (SMS, FCM, Auth admin API, Storage re-encode and delete). | Small team, one datastore, one security model. |
| Write path | **Clients never write any table.** `authenticated` holds column-scoped SELECT only. All mutations are SECURITY DEFINER RPCs with an explicit execute allow-list (`app_private.rpc_catalogue`). | Atomicity, state machines, screening, rate limits and trust rules cannot be client-side (C-01, L-04). |
| Read path | PostgREST reads under RLS and column grants for simple lookups. RPC for the feed, applicants, reputation, ratings, contact and location. | Anything crossing a privacy boundary is an RPC that returns a masked shape. |
| Identity | `profiles.id` = `auth.users.id`, no FK. Policies call `app_private.uid()`. Profile is created when the phone is **confirmed**. | Tombstones survive auth deletion. |
| Time | `timestamptz`. IST (`Asia/Kolkata`) for day logic. Rule-bearing functions use `app_private.clock()` so tests can time-travel (local only). | Same-day logic must be testable (E-03). |
| Region | Supabase `ap-south-1` (Mumbai) when hosted. Not needed locally (D14). | Latency and DPDP optics. |
| Language | English only (D5). DB holds stable keys only; strings live in client ARB files and notification templates. `profiles.locale` is ready for a second language. | Adding Malayalam later is content, not migration. |
| Money | None in Stage 1 (D3). Pay and compensation amounts are recorded INR integers; parties settle directly. | Escrow is Stage 2. |
| Admin | Founder is sole admin. Studio + audited RPCs. No admin SPA until a second moderator exists. | REALITY section F. |

---

## 1. System overview

```mermaid
flowchart LR
  subgraph Client
    APP[Flutter app<br/>Android first, iOS after - D16]
  end
  subgraph Supabase["Supabase (local stack now, hosted ap-south-1 later)"]
    AUTH[Auth / GoTrue<br/>phone OTP]
    HOOK[Edge Fn send-sms-hook<br/>hosted only]
    REST[PostgREST + RPC<br/>JWT -> role -> RLS + column grants]
    RT[Realtime<br/>notifications only]
    ST[Storage<br/>avatars, job-photos]
    EF[Edge Fns: push-dispatcher, account-purge,<br/>photo-reencode, account-delete]
    subgraph PG["Postgres 15+"]
      CORE[(public: tables + RPC)]
      PRIV[(app_private: exact locations, ledgers,<br/>audit, identity flags, queues)]
      EXT[PostGIS, btree_gist, pgcrypto,<br/>pg_cron, pg_net, vault]
    end
  end
  SMS[SMS provider - DLT, deferred D14]
  FCM[Firebase Cloud Messaging]
  APP -- OTP --> AUTH
  AUTH -. hosted: send-sms hook .-> HOOK -.-> SMS
  APP -- JWT: column reads and RPC --> REST --> CORE
  APP -- own notifications --> RT
  APP -- raw upload to incoming/ --> ST
  ST -- webhook --> EF
  CORE --- PRIV
  CORE --- EXT
  EXT -- pg_cron + pg_net --> EF
  EF -- service role --> CORE
  EF -- HTTP v1 --> FCM --> APP
  EF -- admin API --> AUTH
```

Portability, unchanged in spirit: schema, constraints, RLS and RPC are plain SQL in `supabase/migrations/`. Supabase-specific surface is enumerated and small: `auth.uid()/auth.jwt()` (wrapped in two functions), `auth.users.phone` (read in `get_contact`, `phone_hmac` callers and the confirm trigger), `storage.objects` policies, `vault`, the Realtime publication, and the `PTnnn` error mapping. Extensions: `postgis`, `btree_gist`, `pgcrypto`, `pg_cron`, `pg_net`. Edge Functions are I/O adapters, never business rules.

---

## 2. Data model

DDL is in `docs/sql/02_tables.sql` (unexecuted). This section is the contract.

### 2.1 Conventions

- Schemas: `public` (PostgREST: column-granted tables and RPC) and `app_private` (not exposed: exact locations, ledgers, queues, config, audit). `app_private` tables have RLS on and no policy.
- Defaults locked down for **both** owner roles (`postgres`, `supabase_admin`) in `public` and `app_private`; `CREATE` on `public` revoked; `pg_graphql` dropped (M-20, L-01).
- Every SECURITY DEFINER function sets `search_path` explicitly (`pg_temp` last). Execute is revoked from PUBLIC/anon, then granted from a catalogue (section 3.2).
- Migrations are expand-and-contract only (section 8.4).

### 2.2 Job state machine

```mermaid
stateDiagram-v2
  [*] --> draft
  draft --> open: post_job (screening may set moderation held)
  draft --> cancelled: discard
  open --> filled: confirmed_count = needed_count (in decide_application / promotion)
  filled --> open: a confirmed worker leaves and no backup could be promoted
  open --> cancelled: cancel_job, or auto-expire (start passed, 0 confirmed)
  filled --> cancelled: cancel_job (D15 tiers)
  open --> completed: complete_job (after end_at), or auto-complete at end+72h (D11)
  filled --> completed: complete_job (after end_at), or auto-complete at end+72h (D11)
```

Moderation is a separate axis (`clear | held | removed`). **Feed and apply eligibility (E-01):** `status in ('open','filled') AND moderation_status = 'clear' AND start_at > now() AND (status = 'open' OR backup_filled < backup_count)`. A filled job with a free standby slot is shown as "Open for standby" (`listing_state = standby_open`) and still accepts applications until start. Pending applicants are **not** auto-rejected when the job fills; they remain Pending until the employer decides, the job starts (then rejected `job_closed`), or the job closes.

### 2.3 Application state machine

```mermaid
stateDiagram-v2
  [*] --> pending: apply_to_job (job open, or filled with a free standby slot)
  pending --> accepted: employer accepts, confirmed slot free
  pending --> backup: employer accepts, confirmed full, standby slot free
  pending --> rejected: employer, or job closed
  pending --> withdrawn: seeker
  withdrawn --> pending: re-apply (max 3 total) only when the withdrawal carried no cancel_kind; after a confirmed cancel apply_to_job raises ALREADY_WITHDRAWN
  backup --> accepted: auto-promotion (first by backup_at) or employer preference
  backup --> withdrawn: steps down, no penalty
  backup --> released: job starts unused (small credit, no penalty)
  backup --> job_cancelled: employer cancels (no penalty)
  accepted --> withdrawn: worker cancels (early >= 24h, late < 24h; excused once per 30 days; free within 2h of acceptance)
  accepted --> released: employer un-accept (worker not penalised, D15 consequences for the employer)
  accepted --> backup: unconfirmed swap (D17: worker goes to Standby, last in the queue, no penalty, no compensation)
  accepted --> job_cancelled: employer cancels (no penalty; D15 compensation may be owed)
  accepted --> attended: complete_job
  accepted --> no_show: complete_job
  attended --> no_show: employer correction within 48h
  no_show --> attended: employer correction within 48h, or upheld dispute
```

Key rules:

- **Booked window (E-02, H-03).** `accepted_period` is set for `accepted`, `attended` and `no_show` (a no-show still occupied the window) and is cleared on every other exit. CHECK: `(status in ('accepted','attended','no_show')) = (accepted_period is not null)`; the exclusion constraint uses the same status set. `complete_job` and attendance corrections therefore never touch the period, so a no-show cannot violate the CHECK and a correction cannot raise a spurious exclusion error. `cancel_job` moves accepted and backup rows to `job_cancelled` and clears the period in the same transaction, so a cancelled job can never lock a worker out (H-03).
- **Backups.** Hold no time slot, see no contact either way, are never penalised, and are released at start with a small credit.
- Applications on a closed job are bucketed by `(application.status, job.status)`. "My jobs" buckets (E-06): Pending, Accepted (with a Standby chip), Completed, Rejected, Cancelled/Withdrawn.
- `paid_confirmed_at` is a flag on an `attended` application, not a status. It never gates rating.

### 2.4 Contact visibility window (single definition)

**Except for the three documented exceptions below, a phone number can be revealed only while the application is `accepted` or `attended`, the job is not cancelled and is `moderation clear`, neither account is blocked or inactive, and `now() <= job.end_at + 48 hours`** (`app_config.contact.window_hours_after_end`). It is revoked immediately when the application leaves `accepted/attended` (withdraw, un-accept, swap-out, job_cancelled), on cancel, on block, on moderation hold or removal, and on suspension or deletion of either party. Backups get nothing until promoted. Boundary tests: 47:59:59 allowed, 48:00:01 expired. Every reveal is logged. A worker not paid after the window loses the number and uses the report flow (the paid prompt says so).

Two further trust rules (C-02): (1) an employer in tier `new` (not admin-verified, not established) receives a worker's number only after that worker has tapped "Yes, I'm coming" (`confirm_attendance` sets `confirmed_at`); the worker can tap it from the accepted card at any time after acceptance (S4) and the "Still coming?" prompt (28 h before start, 4.1) offers it again; seekers always receive the employer's number at acceptance. (2) The employer reveal cap counts **distinct workers per day** (15 new, 60 established/verified), not calls, and is taken under a per-employer advisory lock (N-04).

**The window has exactly three documented exceptions** (SPEC section 6 must list the same three): (a) the exact address is released until job end + 6 h (`location.exact_after_end_hours`), a different datum from the phone number; (b) **D17 compensation contact:** when an employer cancel or un-accept left an unsettled compensation record (`owed` or `employer_marked_paid`) for that application, the employer and worker of that pair keep each other's number until the record is settled or 7 days after it was created, whichever is first; a block, an inactive account, a non-clear job or rule (c) still apply; (c) the new-employer worker-confirmation gate above, which also applies inside (b). Every reveal records which rule allowed it (`contact_reveals.via` = `window` or `compensation`).

### 2.5 Table summary

| Table | Notes |
|---|---|
| `profiles`, `app_private.profile_private` | DOB set once (trigger; admin-only correction). Location snapped to ~1.1 km by trigger. `photo_path` constrained to `{id}/{uuid}.webp`. |
| `seeker_profiles`, `employer_profiles`, `app_private.employer_private` | Written only by `upsert_seeker_profile` / `upsert_employer_profile`. `verification_level` set only by `admin_verify_employer`. Exact business point and address in `employer_private`; `employer_profiles.public_location` is exact for business premises, a fixed offset centre for household. Server-maintained `rating_avg/rating_count/jobs_completed` live here so the feed needs no reputation access. |
| `app_private.place_centres`, `app_private.employer_trust` | `place_centres`: exact point to published centre, one row per place (N-01). `employer_trust`: `established`, `frozen`, `first_job_cleared_at` (N-02), `assisted_onboarding`; never self-attested. |
| `public.reputation` | Server-written aggregates. **No client grant.** Read via `get_public_profile` (masked) only. |
| `app_private.reliability_events` | Append-only scoring ledger (D13); a trigger forbids DELETE and every UPDATE except `voided`/`disputed` (N-19). Reputation is recomputed from it, so re-apply or status churn cannot launder a penalty (L-03b). |
| `jobs`, `app_private.job_private` | `jobs` carries `public_location`, `public_radius_m`, `location_exposure`, `site_kind`. Exact point and `address_hint` only in `job_private`. |
| `applications` | Adds absolute due times (`confirm_prompt_due_at`, `unconfirmed_flag_due_at`, `reminder_due_at`), edit re-confirm and dispute columns. |
| `compensation_records` | D15 owed compensation. Visible to the two parties only. |
| `app_private.employer_incidents` | D15 late-cancel and un-accept log with tier and emergency review state. |
| `ratings` | Immutable. **No client SELECT** (H-02). |
| `app_private.identity_flags` | Keyed by `(HMAC of the phone, kind)` (H-07): a ban, an age-gate failure and a reliability carry can coexist. Aggregate carry only, never raw phone. |
| `app_private.rate_events`, `contact_reveals`, `audit_log`, `screening_rules`, `reserved_names`, `deletion_ledger`, `reputation_dirty`, `rescue_windows`, `sms_counters`, `otp_challenges` (Plan B), `rpc_catalogue`, `app_config` | Private operational tables. |

Counters: `confirmed_count` and `backup_filled` change only under the job row lock, with CHECK backstops and a nightly `reconcile_counters()`. `job_cancelled`/`released`/`withdrawn` rows are not counted, and `cancel_job` zeroes both counters.

---

## 3. Security model

### 3.1 Threat model

Authenticated users are untrusted: they hold a JWT and the public anon key and can call PostgREST directly. `anon` has no privileges. `authenticated` has column-level SELECT plus EXECUTE on the RPC catalogue and a short helper allow-list in `app_private`. Everything else is deny.

### 3.2 Grants, RLS and execute allow-list (C-01, L-02, M-20)

- **No DML grant** on any table for `authenticated`. Column-level SELECT only, so internal columns (`moderation_reason`, `content_hash`, `client_request_id`, `push_*`, `dedupe_key`, `reviewed_by`, `resolution_note`, `profiles.suspended_until`, `deletion_requested_at`, all due-time and exact-location columns) are not readable. The column lists in `03_security.sql` are the allow-list; a CI test asserts `has_column_privilege` equals it.
- `public.reputation` and `public.ratings`: no SELECT at all.
- Policies (read-only world): profiles and seeker_profiles = own row only (employers see applicants only through `list_applicants`); `employer_profiles` = any signed-in user for active, unblocked employers (the storefront), columns limited; `jobs` = owner, applicants, or eligible public listing; `applications` = the seeker, or the owning employer; `compensation_records` = the two parties; reports, blocks, notifications, consents, saved_searches = own. Admin reads go through audited `admin_*` RPCs, not broad policies.
- RLS recursion is avoided with SECURITY DEFINER helpers; the owner role must have `BYPASSRLS` (CI-checked) and `FORCE RLS` is never used.
- **Execute:** `app_private.grant_rpc_catalogue()` revokes everything in `public` then grants only names in `rpc_catalogue`. In `app_private`, only an explicit helper list is executable by `authenticated` (`uid, jwt_aal, clock, is_admin, is_blocked_either, is_active_user, owns_job, is_applicant, is_uuid_text, can_read_avatar, can_read_job_photo, storage_quota_ok, active_rescue_day, caller_onboarded, band_km, rescue_boost_ok`). The baseline also revokes the global PUBLIC execute default (N-07). The CI gates are real queries in `app_private.ci_gate_violations()` (zero rows = pass, section 8.6).
- `handle_new_user` equivalent (`handle_phone_confirmed`) is SECURITY DEFINER with explicit `search_path`, idempotent, fires on phone confirmation, and never reads `raw_user_meta_data`.

### 3.3 Onboarding gate and profile writes (C-01, H-04, M-15)

- `assert_active` (account not suspended/banned/pending deletion) is used only by `accept_terms` and `complete_onboarding`. **Every other RPC starts with `assert_onboarded`**: onboarded, and latest `terms` and `privacy` consent rows match `app_config.versions`. A bumped version forces re-acceptance server-side (`PT412 CONSENT_OUTDATED`). `cancel_account_deletion` is exempt from both.
- `complete_onboarding` is one-shot. DOB is stored once and is immutable (trigger; admin correction audited). A failed age gate is **returned** (`{ok:false, code:'AGE_NOT_ELIGIBLE'}`), not raised, so the failure commits, increments `age_gate_failures`, stamps `age_gate_failed_at` and writes an `age_gate_fail` flag keyed by phone HMAC (30 days). **N-03:** the failure state is read BEFORE the new date of birth is evaluated, so a retry with another date is refused with `AGE_NOT_ELIGIBLE` during the cooldown (`age_gate.cooldown_days` = 30) and permanently after `age_gate.max_failures` (3) until an admin reset; the flag survives account deletion. A self-declared date of birth is not verification (counsel note, R5). `admin_flag_minor` bans, hides, purges photos by folder prefix and flags the HMAC.
- `upsert_employer_profile` never accepts `verification_level`; household forces an approximate public point; business pin outside the pilot bounding box is rejected. All user free text passes through `screen_text(..., 'profile')` and `reserved_names` (M-08). Profile text decisions are returned, not raised.

### 3.4 Mass-assignment defence (H-08)

Every jsonb-parameter RPC calls `assert_keys(payload, allow_list)` first. Unknown keys raise `PT422 UNKNOWN_FIELD`. `post_job` allow-list: `title, description, requirements, category_slug, pay_type, pay_min_inr, pay_max_inr, start_at, end_at, lat, lng, area_id, address_hint, site_kind, needed_count, backup_count, photo_path`. `employer_id`, status, counters, moderation, timestamps and `version` are never read from the payload. `edit_job` uses the same list minus immutable keys. pgTAP posts forbidden keys and asserts no effect.

### 3.5 Location privacy (D12, H-05)

| Aspect | Rule |
|---|---|
| Storage | Exact job point and `address_hint` in `app_private.job_private`. Exact business point and address in `employer_private`. The API schema holds only `public_location`. |
| Who gets an exact public point | `site_kind = business_premises` AND employer `business_type <> household` (founder: business premises may show the exact address). Everything else, including every household employer, is approximate. |
| Offset (N-01) | The published centre is a **deterministic function of the place, not of the job or the request** (`place_centre`): (1) if a published centre already exists for an exact point within 50 m (same radius), reuse it; (2) otherwise derive it as `HMAC-SHA256(vault location_pepper, snapped cell : radius)` mapped to a distance of at most 0.6 x 750 m and a bearing, applied to the point snapped to a 0.00025 degree grid (about 27 m), and store it in `app_private.place_centres`. Jobs, edits, reposts, the employer profile and a second account at the same address all publish the same centre, so averaging any number of posts recovers only the offset-shifted centre, never the true point. Radius 750 m and 2 km bands are unchanged. Fail-closed: a missing pepper raises `PEPPER_MISSING`. Test: 20 posts at one pin give exactly one distinct `public_location`. |
| What the seeker sees | A map circle (`public_location`, `public_radius_m`) and a distance **band** of 2 km width ("about 4 to 6 km away"). Exact jobs show distance rounded to 100 m. |
| Triangulation | Distance and band are computed from the **published** point, never the true point, so moving around and watching a band flip can only ever locate the published centre, which is already public. The feed is a POST RPC with coordinates in the body (not in URL logs). `map_jobs` caps bounding-box area and page size. |
| Unlock | `get_job_location(application_id)` returns exact lat/lng and address hint only to a seeker whose application is `accepted` or `attended` (confirmed slot, not backup), job not cancelled/held, not blocked, until `end_at + 6h`. Employers read their own exact data through the owner variant of `get_job`. |

### 3.6 Contact harvesting (C-02, M-05, R2)

Controls, defence in depth: (1) `decide_application` and `get_contact` both require `moderation_status = 'clear'` and an active counterparty (`JOB_UNDER_REVIEW`, `NOT_ACCEPTED`); (2) "established" is computed nightly by `evaluate_employer_trust()` from facts the employer cannot self-attest (>= 3 completed non-auto-closed jobs ended >= 7 days ago, >= 3 distinct workers whose accounts were >= 14 days old at the time and who also attended a job of a different employer **that is itself verified or established**, >= 2 of them rating >= 3 stars) and is **revoked** by any tier >= 2 incident in 180 days, a removed job, an actioned report, an inactive account or an admin freeze (`employer_trust.frozen`) (N-05); "verified" is set only by `admin_verify_employer` after meeting the employer; (3) `post_job` requires `start_at` between `now + 120 min` (new) or `+ 60 min` (verified/established) and `+ 60 days`; new employers are limited to 24 h duration and `needed + backup <= 5`; (4) `complete_job` requires `now >= end_at`; (5) the new-employer worker-confirmation gate and distinct-worker cap in 2.4; (6) first-job pre-moderation is on for `new` employers until a moderator releases one job: **every** job of a `new` employer is held while `employer_trust.first_job_cleared_at` is null, so a second job cannot bypass the review (N-02); in-person verification (`admin_verify_employer`) is the way to skip it; (7) `list_my_contact_reveals()` shows a worker who received their number; (8) nightly alert when an employer's reveals greatly exceed attended workers (harvest signature).

### 3.7 Ratings and reputation visibility (H-02, E-07, M-07)

- `get_ratings(user)` returns `{stars, tag_slug, created_at, direction}` only, never `rater_id`, `application_id` or `job_id`, and only rows past `visible_at`.
- `get_public_profile(user, role)` is the only read path to reputation. Employers see a seeker as a **band** (`new` under 3 scored events, `good` at 0.60 or above, `low` below 0.60), jobs attended, and average rating with count. Raw cancel and no-show counts are never shown to others (E-07). A seeker sees their own score, state and next-recovery hints. Employer profiles show jobs completed, rating, paid-confirmed share, and **late-cancel tiers and un-accept counts over 180 days** (D15 "repeat late cancels show").
- `list_applicants` returns a masked seeker until acceptance: first name plus initial, area only, skills, languages, band; full name and photo (if the seeker-photo flag is on) only after acceptance.

### 3.8 Storage (H-01, M-16)

Buckets `avatars` and `job-photos` are private, 512 KB, `image/webp` only. Path `{owner_uid}/{uuid}.webp`.
- SELECT is narrowed per bucket: avatars via `can_read_avatar(object name)`, decided **per object** (N-06): owner, admin, an active employer's CURRENT business photo (`employer_profiles.photo_path` equals the object), or with `features.seeker_photos` on the CURRENT avatar of a seeker whose application with that employer is accepted/attended; `incoming/` raw uploads and superseded files are never readable by anyone but the owner; job photos via `can_read_job_photo(name)` (visible job, applicant, owner, admin). Folder strings are regex-validated before any cast. The same SELECT policy governs `list`, so a client can only list what it may read; there is no unfiltered listing.
- Clients upload raw to `{uid}/incoming/`. Edge Function `photo-reencode` (service role, Storage webhook) decodes, strips EXIF/GPS, re-encodes to WebP, writes the final object with `metadata.reencoded = true`, deletes the original. `set_photo` accepts only such objects. CHECK constraints accept only the final path pattern, so a user cannot point `photo_path` at someone else's file (impersonation or destroying a victim's photo at purge).
- Insert policy requires an active user and a per-user quota (5 avatars, 30 job photos). No UPDATE policy. Purge deletes by folder prefix, not by column value.
- Launch gate: the re-encode function must exist before any photo feature is enabled for real users. **Pilot default: seeker photos off** (`features.seeker_photos = false`); decision recorded in section 12.

### 3.9 Identity and auth hardening (H-06, H-07, M-12, M-17, M-18)

- **OTP verification brute force (H-06).** Position: OTP 6 digits, expiry 300 s, resend 60 s (matches hook and UX), per-IP limits on `/verify`, and on hosted environments an edge rule (Cloudflare) keyed on the phone in the request body. Detective alert on more than 10 failed verifies per phone per hour (Auth logs). **Launch gate test T-AUTH-1:** from many source IPs, 100 wrong guesses for one phone against staging must not authenticate and must be rate-limited per phone. If GoTrue offers no per-phone attempt bound, switch to **Plan B** (schema already present: `app_private.otp_challenges`): the hook generates the code, stores `HMAC(code)` with an attempts counter (max 5) and expiry; an Edge Function `verify-otp` checks it and mints the session via the Auth admin API. Not needed locally (fixed test OTP).
- **Phone HMAC.** `phone_hmac(e164) = HMAC-SHA256(vault 'phone_pepper', e164)`; it raises `PEPPER_MISSING` when the secret is absent (never a NULL hash). Hosted rollout creates `phone_pepper` and `location_pepper` once, before the first sign-up (8.6); locally the seed creates marked test peppers. Not executable by clients. Used by the hook (logs, counters), the age gate, bans and the deletion carry. Never a salted plain hash (10-digit space is brute-forceable).
- **Deletion and re-signup (H-07).** At purge, `identity_flags` receives: `ban` (suspended/banned/minor), and `reliability_carry` (aggregate no-show/late counts, retained 12 months, disclosed in the privacy notice) so deletion plus re-signup is not a clean reset. `handle_phone_confirmed` honours bans and re-applies the carry. `request_account_deletion` is **blocked** while the user has an accepted job starting within 24 h or an owed compensation record (either side); otherwise withdrawals follow the normal early/late logic (a deletion cannot dodge a late-cancel record).
- **Deletion re-auth (M-12).** The check uses the last-OTP time in the `amr` claim (not `iat`, which resets on token refresh) **(verify)**. The sequence is an Edge Function `account-delete` that verifies recent OTP, calls the RPC, and revokes sessions through the Auth admin API (SQL cannot call it). Test: a refreshed token cannot delete.
- **Identity attributes (M-18).** A trigger on `auth.users` blocks user-initiated `phone`/`email` changes (phone change becomes a future RPC with re-auth plus flag checks). `user_metadata` is never read for authorisation. Email provider enabled with public signup **off**; admin users are created by invite or by the seed locally.
- **Enumeration and lockout (M-17).** Hook errors are uniform ("try again later"); `shouldCreateUser` identical for new and existing numbers; successful verify resets the per-phone counters; separate smaller budget for unknown numbers; hook counters are one atomic `INSERT ... ON CONFLICT DO UPDATE ... RETURNING` on `sms_counters`; unconfirmed `auth.users` older than 24 h are purged nightly. Captcha is **off for the pilot** (accepted risk, REALITY L-03) with +91 allow-list, per-phone limits, global budget alert and the conversion-ratio monitor; revisit trigger: conversion under 40 percent or budget alert.

### 3.10 Edge Function invocation (M-01)

Service-only functions (`push-dispatcher`, `account-purge`, `photo-reencode`, `account-delete`'s admin step, `screen-job-async`) reject any request whose JWT `role` is not `service_role` or whose shared-secret header fails a constant-time compare. `account-purge` derives its user list from the database (`deletion_requested_at < now() - 7 days`), never from the request. DB webhooks verify the webhook secret. `send-sms-hook` verifies the Standard Webhooks signature. In the pilot there is no `admin-user-action` function: admin RPCs run under an `aal2` JWT in Studio-assisted use, and the Auth ban call is a script run by the founder (until the admin SPA exists).

### 3.11 Admin plane (M-21)

Admin identities are Auth users listed in `app_private.admin_roles` (no client path). `is_admin()` requires `aal2` and is checked live. All admin functions are RPCs that write `audit_log` (codes and ids, never prose or phones). Reference-data edits go through `admin_upsert_reference` (audited), not table writes. `admin_get_contact` requires a linked report id, alerts on use, and is rate-limited. `audit_log` blocks UPDATE, DELETE and TRUNCATE. Admins cannot act on other admins (the two-admin rule is deferred, section 11). Admin login: captcha on the password path and an IP allow-list on any future SPA origin.

---

## 4. Business rules

### 4.1 Reminder and prompt schedule (E-03, D17)

Due times are stored as absolute timestamps by `schedule_application_reminders()` at acceptance, promotion and job-time edits. Crons select `due_at <= clock()` with an unsent flag, so a late tick still fires once, and there is no between-window miss. Values come from `reminders.*` (Canonical parameters).

| Case (accepted `lead` before start) | "Still coming?" prompt | Unconfirmed flag to employer | 3-hour reminder |
|---|---|---|---|
| lead >= 28h | start - 28h | prompt + 6h (= start - 22h) | start - 3h |
| 3h <= lead < 28h | immediately at acceptance | prompt + min(6h, lead/4), only if that is still >= 30 min before start | start - 3h only if the prompt was earlier than that, else the prompt is the reminder |
| lead < 3h (same-day) | immediately at acceptance (it is also the reminder) | prompt + lead/4 if still >= 30 min before start, else none | none |

**Why 28 h (D17):** the prompt must arrive while an answer of "I cannot come" is still an EARLY cancel (24 h line), so the worker is never pushed into the late window by the prompt itself. Examples: accepted 3 days ahead -> prompt at start - 28h, flag at start - 22h, reminder at start - 3h. Accepted 10 h ahead -> prompt now, flag in 2.5 h, reminder at start - 3h. Accepted 2 h ahead -> prompt now, flag in 30 min, no separate reminder. Accepted 20 min ahead -> prompt now, no flag. Promoted backups follow the same table from the promotion instant. Backups never match the cron predicates (`status = 'accepted'`). Tests T12, T12b (accepted 2 h ahead), T12c (accepted 20 min ahead). One rule for late acceptance (REALITY 3.2): under 28 h the prompt fires immediately, because it is also the surface that opens the new-employer gate. `confirm_attendance` ("Yes, I'm coming") works at any time after acceptance; S4 shows it as a button on the accepted card.

### 4.2 Backups (D9, E-01)

N confirmed + B standby slots. Acceptance beyond N places the applicant in `backup` by `backup_at`. **While `backup_filled < backup_count` the job stays discoverable and applicable until start**, which is what makes standby workable with few applicants. Promotion on cancel is atomic, in the same transaction and under the same job lock, first by `backup_at` then `id`, skipping backups who are blocked, inactive, restricted/paused (D13), or booked elsewhere (per-seeker advisory try-lock plus exclusion handling). Promoted workers get a prompt per 4.1. At start, unused backups are released with a small credit and no penalty. Backups are never penalised for employer cancellation. Employers may set B = 0. **D17 server default:** when `backup_count` is not sent, B = 1 only when N >= 3, trimmed so that N + B never exceeds the cap (new-employer cap 5: N=2 gives 0, N=3 gives 1, N=4 gives 1, N=5 gives 0; a trusted employer with N=5 gets 1). An explicit B is validated and rejected (`NEW_EMPLOYER_LIMIT`) when N + B exceeds the cap; B is at most 20. A worker swapped out as unconfirmed (4.4) re-enters the standby queue at the end.

### 4.3 Reliability ladder (D13)

Every scored outcome is a row in `app_private.reliability_events`. `refresh_seeker()` recomputes idempotently (async, from `reputation_dirty`, never inside a user transaction).

```
decay    = 0.5 if event_at older than 90 days else 1.0        (applies to good and penalty events)
good     = sum(decay x attended) + 0.25 x sum(decay x backup_credit)
penalty  = 3.00 x no_show + 2.00 x late_cancel + 0.75 x early_cancel     (excused and disputed events excluded; D17: there is no swap event)
score    = (good + 4) / (good + penalty + 5)         prior = 4 good of 5, so a new user is 0.800
scored   = attended + no_show + late + early, minus excused and disputed; backup_credit is NOT scored
```

| Score (only when scored >= 3) | State | Effect |
|---|---|---|
| >= 0.60 | `normal` | none |
| 0.45 to < 0.60 | `warning` | "low reliability" tag shown to employers (band `low`), warning shown to the worker |
| 0.30 to < 0.45 | `restricted` | max 1 active (future accepted) booking; cannot apply to or be accepted for a job starting within 24 h |
| < 0.30 after a new negative event | `paused` | no applying or accepting for 7 days (`paused_until`); afterwards the user is `restricted` until the score recovers; no permanent ban from score alone |
| scored < 3 | `normal` | thresholds do not apply; UI shows "New" |

Excused cancellation: the first cancel (early or late, config `excuse_window_days = 30`) by a worker in any rolling 30 days is recorded `excused` and not scored; the response says so. A per-user advisory lock prevents two parallel cancels both being excused. **Free withdrawal (D17, N-11):** withdrawing within 2 h of being accepted or promoted writes no ledger event and no `cancel_kind` (the worker may re-apply). **A confirmed cancel is final for that job:** `apply_to_job` raises `ALREADY_WITHDRAWN` for an application that carries a `cancel_kind`, so a penalty cannot be laundered by re-applying and the `cancel_kind` CHECK can never fail; a second cancel of the same application cannot occur. Disputed no-shows are frozen out of scoring while the dispute is open. Enforcement points: `apply_to_job` (explicit error: `APPLICATIONS_PAUSED`, `RESTRICTED_*`), `decide_application` (generic `SEEKER_UNAVAILABLE` to the employer), and promotion (skip).

Golden fixtures (T11): new 0.800 | 5 attended 0.900 | 3 attended + 1 no-show 7/11 = 0.636 normal | 2 attended + 1 no-show 6/10 = 0.600 normal (boundary) | 1 attended + 1 no-show + 1 late 5/11 = 0.455 warning | 1 attended + 2 no-shows 5/12 = 0.417 restricted | 0 attended + 3 no-shows 4/14 = 0.286 paused 7 days | 5 attended + 1 excused late 0.900 (not scored). Boundaries tested at 24h00m for early/late and at 90 days for decay.

Employer-side counters (jobs completed, tier counts, un-accepts, unmarked jobs, paid-confirmed share) live on `reputation` role `employer` and are recomputed the same way.

### 4.4 Employer late-cancel tiers and compensation (D15)

Computed in `cancel_job` from `hours_before = start_at - now()` when the job has at least one confirmed (accepted) worker.

| Hours before start | Tier | Record | Compensation owed to each confirmed worker |
|---|---|---|---|
| >= 24 | 0 | none | none |
| 8 to < 24 | 1 | logged on employer record | none |
| 2 to < 8 | 2 | logged | 25 percent of the day's pay, capped at 300 INR |
| < 2 | 3 | logged | 50 percent of the day's pay, capped at 300 INR |

Day's pay (D17 compensation base) = `pay_min_inr` for `per_day` and `fixed`; `pay_min_inr x min(8, job hours)` for `per_hour`. Example: day pay 800 -> tier 2 = 200, tier 3 = 400 capped to 300. Backups and pending applicants are never owed anything and are never penalised. Cancelling after start is not allowed (use `complete_job` or report).

Compensation lifecycle (`compensation_records`): `owed` -> employer taps "I paid" (`employer_marked_paid`, worker prompted) -> **worker taps "received"** (`received`) clears it; the worker may instead `waive`. **Posting block:** `post_job` (and `repost_job`) raise `COMPENSATION_OWED` while any record of that employer is `owed` or `employer_marked_paid`. Reminders every 3 days to the employer. **D17 auto-settle:** an `employer_marked_paid` record the worker never answers settles itself after 7 days (cron `comp-autosettle`, `auto_settled = true`); the worker may still tap received or waive before then. **D17 contact:** the pair keeps contact until settlement or 7 days after the record was created (2.4 exception b). `owed` records older than 30 days and a per-employer cap on compensation per 30 days are admin-queue items (S8, N-08). Stage 2 deducts automatically from the employer's payment.

Emergency flag: reason `emergency` (one code since 2026-11-23, C7; the sheet label stays "Medical or family emergency") marks the incident `review_status = 'pending'` and the compensation `flagged_review`. They do not count toward the employer record and do not block posting until `admin_resolve_cancel_review` upholds (then they become `owed` and count) or waives. Abuse limit: after 2 emergency claims in 90 days, further claims are treated as ordinary. The worker is told it is under review.

**Employer un-accept of a confirmed worker (`unaccept_worker`, D15 + D17).** Allowed at any time before start. The worker is **never penalised**.
- *Ordinary reasons:* the worker is `released`; the first eligible backup is promoted in the same transaction; the employer record counts an `unaccept` incident at the tier by time-to-start (24 h: nothing; 8 to 24 h: logged; under 8 h: compensation 25 %; under 2 h: 50 %, same base and cap as a cancel, `cancel_tiers.unaccept_compensation` = true); the worker is marked for same-day rescue.
- *Reason `unconfirmed`* (only for a worker flagged unconfirmed by the 28 h prompt and still unconfirmed): the worker goes to **Standby** (`backup`, last in the queue, no penalty, no compensation, no rescue); a backup must be promotable, otherwise the call fails with `NO_BACKUP_AVAILABLE` and nothing changes. N-14: the swap is refused (`PROMPT_NOT_DELIVERED`) if the worker's prompt push failed and was never seen, and an employer incident (no compensation) is logged when the swap happens under 2 h before start. It replaces the old `swap_in_backup` RPC. (Open, 12.1: whether tier 1 and 2 swaps should also be logged.)

### 4.5 Same-day rescue (D15)

When a confirmed worker is affected by a tier >= 1 cancel or an un-accept at tier >= 1, `start_rescue` (a) writes a `rescue_windows` row for the cancelled job's IST day, which makes `nearby_jobs` rank that day's open jobs first for that worker (`rescue_rank = 0`), and (b) enqueues one `same_day_rescue` push with the count, but only if the count is not zero. The rescue query (`find_rescue_jobs`) returns jobs that are open with free confirmed slots, start more than 45 minutes from now on the same IST day, are clear and active, not blocked, do not overlap the worker's booked windows, and fall within 15 km of the worker's coarse home (or their radius if larger). **Trigger (D17): any employer cancel or un-accept under 24 h before start.** It never fires for an unconfirmed swap, excludes the cancelled job itself, runs after the cancel row is written (D-6), and only counts and boosts jobs of verified, established or already-cleared employers (N-15). Rescue never exposes anything beyond the normal feed row.

### 4.6 Completion, attendance and auto-complete (D11, E-04)

- `complete_job`: employer only, allowed once `now >= end_at`; the attendance array (max 200) must cover every accepted worker; writes `attended`/`no_show` and ledger events; rejects pending, releases leftover backups, sends rate and paid prompts. Attendance can be corrected for 48 h (`mark_attendance`), which voids the old ledger event and writes the new one; switching to `no_show` clears `paid_confirmed_at`.
- Never marked: reminders to the employer at `end_at + 24h` and `+ 48h`; at `end_at + 72h` the job auto-completes (`auto_closed = true`). Accepted workers stay `accepted`, **no reliability events, no ratings, no paid prompt**. `reputation.unmarked_jobs` records it so the pilot can track the attendance-marked rate.
- Dispute (M-09): a worker marked `no_show` may `dispute_attendance` within 7 days. The ledger event is frozen (ignored) and the case enters the admin queue; `admin_resolve_dispute` voids or confirms it. The admin also gets an alert when an employer's no-show marking rate exceeds a threshold. The one-shot "I've arrived" proximity check (M-09) is deferred (section 11).

### 4.7 Ratings and paid (D3, D7 clarified)

Rating is allowed for an `attended` application on a `completed` job within 7 days of completion, for both directions, **regardless of the paid tap**. "I was paid" is recorded, never verified, and is a trust signal (employer profile shows the confirmed share; a low share feeds admin review). Visibility: both submitted or 7 days pass. Mutual-reveal race fixed by locking the application row first. Aggregates are folded asynchronously. Auto-completed jobs produce no ratings (D11).

### 4.8 Editing after acceptance (M-10)

After any acceptance, material changes (start, end, location, pay) trigger per-worker re-confirmation (`job_edit_reconfirm`); `respond_job_edit` lets a worker decline and be `released` with reason `job_edited` and no penalty (backup promoted). Pay reductions and location moves over 2 km are rejected outright. Reminder due times are recomputed. Every edit is audited. `needed_count` cannot drop below `confirmed_count`. Rules the S5a body must follow (N-13): `assert_keys`; publish the centre through `place_centre` (never re-fuzz); recompute `accepted_period` of accepted rows; treat a start move of more than 2 h or to a later day as a cancel for tier purposes (or lock edits under 24 h); a deferred `repost_job` must apply `COMPENSATION_OWED` and the new-employer limits; `admin_remove_job` clears periods and creates no compensation.

---

## 5. API surface

### 5.1 Conventions

PostgREST RPC `POST /rest/v1/rpc/<name>`; coordinates only in POST bodies. Errors are stable codes mapped from `PTnnn` SQLSTATEs: `401 UNAUTHENTICATED`; `403 ACCOUNT_INACTIVE, NOT_ACCEPTED, CONTACT_EXPIRED, WORKER_NOT_CONFIRMED, JOB_UNDER_REVIEW, COMPENSATION_OWED, APPLICATIONS_PAUSED, RESTRICTED_*`; `404 NOT_FOUND, JOB_NOT_FOUND` (also returned for blocked, held and inactive-counterparty cases so a block is not revealed, M-04); `409 JOB_FULL, JOB_NOT_OPEN, JOB_STARTED, NOT_ENDED, INVALID_STATE, ALREADY_APPLIED, ALREADY_WITHDRAWN, APPLY_LIMIT, SEEKER_UNAVAILABLE, NO_BACKUP_AVAILABLE, PROMPT_NOT_DELIVERED, VERSION_CONFLICT, ALREADY_ONBOARDED, DOB_IMMUTABLE`; `412 ONBOARDING_REQUIRED, CONSENT_OUTDATED, SEEKER_PROFILE_REQUIRED, EMPLOYER_PROFILE_REQUIRED`; `422 INVALID_*` (incl. `INVALID_COUNTS`, `INVALID_NAME`, `INVALID_AREA`, `INVALID_BUSINESS_TYPE`), `UNKNOWN_FIELD, START_OUT_OF_RANGE, NEW_EMPLOYER_LIMIT` (hint `slots:<cap>` or `hours`), `OUTSIDE_PILOT_AREA, ATTENDANCE_INCOMPLETE`; `429 RATE_LIMITED, TOO_MANY_PENDING, TOO_MANY_ACTIVE_JOBS, TOO_MANY_DISPUTES`; `500 PEPPER_MISSING` (a vault secret is absent: fail closed). Outcomes that must commit a rate/failure record are returned as `{ok:false, code}` with HTTP 200: `POLICY` (job blocked), `TEXT_REJECTED`, `MESSAGE_REJECTED`, `AGE_NOT_ELIGIBLE`. Idempotency: `client_request_id` on creates. Keyset pagination, page 20, max 50. Client timeouts 10 s (reads) and 15 s (writes); server `statement_timeout` 8 s for `authenticated`; `max_rows` 100. A deadlock (`40P01`) or serialisation failure (`40001`) is retried once by the RPC wrapper in the client.

### 5.2 RPC catalogue (authoritative list is `app_private.rpc_catalogue`)

SQL status: **W** = body written in `docs/sql/04_functions.sql` (unexecuted), **S** = signature and rules here, body written in its slice with pgTAP first. Authoritative per-RPC status and slice: Appendix B and `app_private.rpc_catalogue(status, slice)` (CI gate 9).

| RPC | Caller | Summary | SQL |
|---|---|---|---|
| `get_public_config()` | signed in | versions, feature flags, limits | W |
| `accept_terms`, `complete_onboarding` | user | consents + age declaration; one-shot onboarding with DOB, area, coarse location | W |
| `upsert_seeker_profile`, `upsert_employer_profile` | user | the only profile writers; screened; no verification field | W |
| `update_profile`, `set_active_mode` | user | display name (screened); mode (never creates a profile) | W |
| `set_photo` | user | photo path from a re-encoded object (Deferred, D17) | S |
| `register_device`, `unregister_device` | user | a token belongs to exactly one user: re-registering moves it; sign-in as another user on the same device unregisters the previous owner | S |
| `nearby_jobs(...)` | seeker | feed: published point, distance band, `listing_state`, `rescue_rank`; invoker + RLS | W |
| `map_jobs(bbox, filters)` | seeker | same predicate, capped bbox area (S9, flag) | S |
| `get_job(id)` | any | job + employer card; owner variant adds exact location and counts | S |
| `get_job_location(application_id)` | accepted worker | exact lat/lng and hint (3.5) | W |
| `apply_to_job(job, message)` | seeker | open job or standby-open filled job; D13 checks; message screened; `ALREADY_WITHDRAWN` after a confirmed cancel | W |
| `withdraw_application(id)` | seeker | pending/backup free; confirmed = early/late (24 h line), excused once per 30 days, free within 2 h of acceptance; promotes backup | W |
| `my_applications(bucket, ...)` | seeker | buckets 2.3, `can_get_contact`, `needs_confirmation`, `backup_position`, compensation info | S |
| `get_contact(application)` | either party | 2.4 | W |
| `list_my_contact_reveals()` | any | who received my number | S |
| `post_job(payload, client_request_id)` | employer | 3.4, returns `{moderation: clear|held|blocked}` | W |
| `edit_job(id, patch, version)` / `respond_job_edit(app, accept)` | employer / worker | 4.8 | S |
| `cancel_job(id, reason_code, note)` | employer | 4.4 and 4.5 | W |
| `repost_job(id, start, end, request_id)` | employer | copy, new screening, same posting block | S |
| `list_applicants(job, status, ...)` | employer | masked until acceptance (3.7), band only | S |
| `decide_application(id, accept|reject)` | employer | atomic confirmed vs standby; C-02 and D13 gates | W |
| `unaccept_worker(app, reason, preferred_backup)` | employer | 4.4 | W |
| `confirm_attendance(app)` | worker | "Yes, I'm coming" | W |
| `confirm_paid(app)` | worker | trust signal only | W |
| `complete_job(id, attendance)` / `mark_attendance(app, attended)` | employer | 4.6 | W |
| `dispute_attendance(app)` | worker | 4.6 | W |
| `submit_rating`, `pending_ratings`, `get_ratings`, `get_public_profile` | any | 3.7, 4.7 | W / S |
| `rescue_jobs()` | seeker | the rescue query for the in-app card | S |
| `employer_mark_compensation_paid`, `confirm_compensation_received`, `waive_compensation`, `my_compensation` | employer / worker | 4.4 | W / S |
| `report_content` | any | 10/day; auto-hold counts only credible reporters (account >= 7 days, at least one accepted application or completed job, not blocked by the target); auto-holds capped per employer per week; established employers get a moderator ping instead (M-11) | S |
| `block_user`, `unblock_user`, `list_blocks` | any | block rejects pending and withdraws between the pair; errors never reveal a block | S |
| `list_notifications`, `mark_notifications_read`, `delete_notifications`, `unread_count` | any | the only notification mutators (no table DML) | S |
| `upsert_saved_search`, `delete_saved_search` | seeker | S9, feature flag; max 5, centre snapped; RPC only | S |
| `export_my_data()` | any | own data and own reveals list only; no counterparty personal data (M-13.5) | S |
| `request_account_deletion`, `cancel_account_deletion` | any | 6.5 | S |
| `admin_review_queue`, `admin_approve_job`, `admin_remove_job`, `admin_resolve_report`, `admin_user_action`, `admin_get_contact`, `admin_verify_employer`, `admin_flag_minor`, `admin_resolve_dispute`, `admin_resolve_cancel_review`, `admin_upsert_reference`, `admin_metrics`, `get_my_admin_role` | admin/moderator | all audited, `aal2`; metrics are aggregates without PII | S |

### 5.3 Edge Functions (all service-only ones authenticate per 3.10)

| Function | Trigger | Responsibility |
|---|---|---|
| `send-sms-hook` (hosted only) | Auth Send-SMS hook | +91 allow-list, per-phone 1/60 s, 5/h, 10/day via atomic `sms_counters`, global budget, conversion monitor, HMAC phone in logs, DLT template ids |
| `push-dispatcher` | pg_cron kick | claim outbox with `FOR UPDATE SKIP LOCKED` (`app_private.push_claim_batch`, 2 min lease), English text made in SQL (`app_private.push_text`, privacy guards), FCM v1, backoff 30 s/2 m/10 m/1 h, 5 attempts then `failed` (dead letter). Built in slice 5b-1: reaches the database by `SUPABASE_DB_URL` (direct, not PostgREST), `verify_jwt = false` plus a constant-time shared-secret check, FCM address overrides only when `FMW_ENV=local` |
| `photo-reencode` | Storage webhook | 3.8 |
| `account-delete`, `account-purge` | app / pg_cron | 3.9 and 6.5; purge is idempotent and DB-driven |
| `verify-otp` (Plan B only) | app | 3.9 |
| `screen-job-async` | deferred | optional second opinion; can only escalate `clear` to `held` |

### 5.4 Scheduled jobs (`docs/sql/05_cron_auth.sql`)

Every cron body is a function (testable with `app.test_now`); `push-kick` (1 min), `reputation-refresh` (1 min), `confirm-request`, `unconfirmed-flag`, `reminders` (1 min, absolute due times), `backup-release` (5 min), `job-lifecycle` (10 min: expire, +24h/+48h reminders, +72h auto-complete), `fold-ratings` (10 min), `payment-nudges` (hourly: paid reminder at +3 days, compensation reminder every 3 days), `comp-autosettle` (hourly, D17 7-day auto-settle), and six separate nightly entries from 03:00 IST so one failure cannot roll back the others (D-3): `nightly-trust`, `nightly-reconcile`, `nightly-retention`, `nightly-purge-kick`, `nightly-unconfirmed-users`, `nightly-decay-refresh`. Cron-to-Edge secrets live in Vault.

---

## 6. Privacy and data handling (India DPDP Act 2023)

Engineering mapping, not legal advice; counsel confirms obligations and dates. Until DPDP commences, IT Act s.43A and SPDI Rules apply, and the design satisfies both.

### 6.1 Roles

The operating entity (not yet decided, REALITY L-01) is the Data Fiduciary. Supabase, Firebase and the SMS vendor are processors needing data processing terms. A Grievance Officer with an in-app route is named before any real pilot (D14 defers this until a pilot is scheduled).

### 6.2 Data inventory (changes in v0.2)

| Data | Where | Handling |
|---|---|---|
| Phone | `auth.users.phone`, `auth.identities.identity_data`, and every `auth.audit_log_entries` row (`payload.actor_username`), verified 65 of 65 locally (PII review 2026-11-23) | the first copy is read by `get_contact` (audited); account purge must delete all three explicitly; HMAC (not the number) in flags and hook logs |
| DOB | `profile_private` | set once; never leaves the DB |
| Seeker location | none (since 2026-11-23, C2/C12): the home area (`seeker_profiles.home_area_id`) and its `areas.centroid` are all that is used | the old `approx_location` column and the `saved_searches` table are dropped; a point sent at sign-up only picks the nearest area and is never stored |
| Job and business exact location, address | `job_private`, `employer_private` (address text and hint stored sealed: `*_enc` bytea plus `key_id`, `app_private.seal/unseal`; since 2026-11-23); `place_centres.exact` holds the snapped cell point only | API never returns them except `get_job_location` after acceptance and the owner view (D12); the exact job data is deleted 7 days after the job unless a dispute or compensation is open (C4) |
| Reliability ledger | `reliability_events` | derived scoring facts, retained 24 months |
| Employer incidents, compensation | `employer_incidents`, `compensation_records` | amounts recorded, not verified; retained 24 months after settlement |
| Identity flags | `identity_flags` | HMAC only; bans 24 months, reliability carry 12 months, age-gate fails 30 days; disclosed in the privacy notice (legitimate purpose: fraud and safety), counsel to confirm |
| Photos | Storage | re-encoded, metadata stripped; deleted by folder prefix on purge; seeker photos off in the pilot |
| Others | unchanged | applications, ratings (stars + fixed tag), reports, blocks, device tokens, consents, analytics opt-in |

Not collected: email (except admin), government ID, bank/UPI, contacts, continuous location, seeker home address.

### 6.3 Consent and notice

English notice before the OTP screen, separate checkboxes for terms/privacy and the 18+ declaration, versioned `consents` rows, server-enforced re-acceptance (`assert_onboarded`). **Open (M-14):** DPDP gives the user the option of English or an Eighth Schedule language; Malayalam is one. D5 keeps the app UI English, but a **static Malayalam rendering of the privacy notice and consent text** may still be required. `consents.app_locale` accepts `ml` for this. Founder decision with counsel (section 12).

### 6.4 Retention

| Data | Retention |
|---|---|
| Notifications | 90 days in-app; push state 30 days |
| `rate_events`, `sms_counters` | 30 days |
| Device tokens | delete on logout; prune after 60 days |
| Jobs, applications, ratings | 24 months after job end, then description, requirements and messages are blanked; aggregates kept |
| `reliability_events`, `employer_incidents`, `compensation_records` | 24 months (compensation: from settlement) |
| `contact_reveals` | 12 months |
| Reports, `audit_log` | 24 months after resolution; free text avoided (codes and ids only) so there is nothing to scrub |
| `consents` | 12 months after account deletion (counsel to confirm) |
| `identity_flags` | per 6.2 |
| Backups and the nightly logical dump (R11) | PITR 7 days; the dump kept 14 days; after **any** restore, replay `deletion_ledger` before reopening the app |
| Processors | Firebase (call user deletion/reset on purge), SMS provider message logs, Supabase and Edge logs: each recorded in a processor register with retention and deletion handling |

### 6.5 Account deletion

Entry: Settings > Account, plus a public web page and request form (Play requirement). Steps: warn with counts; require recent OTP via `account-delete` (3.9); `request_account_deletion` is blocked when an accepted job starts within 24 h or compensation is owed; otherwise `pending_deletion` (invisible at once), employer's future jobs cancelled (with the D15 tiers applied, so deletion cannot avoid a late-cancel record), seeker's pending applications withdrawn and accepted future ones withdrawn under the normal early/late logic, device tokens deleted, sessions revoked. 7-day grace with `cancel_account_deletion`. `account-purge` then deletes private tables (including `place_centres` rows by `owner_id`, with `app.purge = 'on'` where the append-only ledger trigger must allow it), Storage by folder prefix, scrubs `profiles` to a tombstone, blanks the user's job text and exact location, nulls application messages, keeps ratings pointing at the tombstone, retains items in 6.4, writes `identity_flags` and `deletion_ledger`, and finally deletes the `auth.users` row. A completeness test scans every table with a user-id column and fails when a new such table has no purge rule. Access and correction: `export_my_data` and profile edit.

### 6.6 Cross-border

Primary data in Mumbai when hosted. FCM/Crashlytics/analytics receive tokens, device info, crash traces and the profile UUID only; analytics is opt-in, ad ID disabled. Push bodies carry no phone numbers; names are omitted when the user enables "hide sensitive content".

---

## 7. Abuse and scale

### 7.1 Application-level limits (values in `app_config`)

| Action | Limit |
|---|---|
| `apply_to_job` | 30/day; 20 pending; paused/restricted per 4.3 |
| `post_job` | 5/day normal; **new** employer 2/day, 3 active jobs, duration <= 24 h, **needed + backup <= 5**, lead >= 120 min; trusted lead >= 60 min; horizon 60 days; backups default per 4.2 |
| Every job of a `new` employer | held for review until a moderator releases one (N-02) |
| `get_contact` (employer) | 15 distinct workers/day new, 60 verified/established |
| `report_content` 10/day, `block_user` 50/day, `export_my_data` 3/day | |

Counters are serialised with an advisory lock per `(user, action)` (M-03). Later exceptions roll back a rate event, so outcomes that must cost the caller are returned, not raised.

### 7.2 Concurrency

Lock order everywhere including cron: **job row, then application rows ordered by id, then the per-seeker advisory lock** (`seeker:<id>`; promotion uses `pg_try_advisory_xact_lock` and skips busy candidates). Reputation rows are never locked inside a user transaction: recompute is queued (`reputation_dirty`, drained in `user_id` order with `SKIP LOCKED`). Multi-job callers (deletion, ban, block) take job locks in `job_id` order. `submit_rating` locks the application row first. The exclusion constraint can surface as `40P01`; the advisory lock makes that rare and the client retries once.

### 7.3 Screening (M-08, M-11)

`screen_text` runs on job text, display and business names, bio, address text, application messages. NFKC, lowercase, zero-width stripped except ZWJ/ZWNJ (Malayalam shaping), Malayalam digits mapped. Rules are admin-editable data in English, Manglish and Malayalam script (upfront money, off-platform contact, scams). Jobs: `block` returns `{ok:false, code:'POLICY'}`; score >= 70 holds; 40 to 69 publishes flagged. Profile and message text: reject, never hold. Heuristics: pay outlier (when data exists), duplicate `content_hash` from another employer within 7 days, burst posting, new account plus high pay plus high headcount, location outside the pilot box. A per-user daily blocked-attempt ceiling triggers review. Held jobs tell the employer they are under review (no shadow-banning).

### 7.4 Scale and operability

Pilot scale is thousands of users and low thousands of open jobs: one small Postgres instance. Feed is one indexed geo query (partial GiST over `status in ('open','filled')` and clear) returning at most 50 narrow rows. Hosted: Pro plan with PITR, pooled connection endpoint, JWT lifetime 15 to 30 minutes (L-08; also add `is_active_user` to suspended-user checks in RPCs), Realtime on `notifications` only (L-05). Observability: structured logs with correlation id, SLOs (feed p95 < 300 ms, push enqueue-to-send p95 < 60 s), alerts on outbox age, SMS budget, cron failure, reconciliation mismatch, harvest signature, `RATE_LIMITED` spikes, unsettled compensation over 14 days. Path to scale unchanged (replicas for metrics, partitions, queue for push fan-out).

---

## 8. Local development (D14)

Current phase is build and test locally. No hosted Supabase, SMS provider, DLT, store accounts or lawyer needed to start. (DLT takes weeks: start it before the pilot is scheduled, not at it.)

### 8.1 Toolchain (Windows 11)

Docker Desktop with the WSL2 backend; Supabase CLI (scoop or npm); Flutter; Android emulator. Commands: `supabase init` (once), `supabase start` (Postgres, Auth, Storage, Studio, Edge runtime, Inbucket), `supabase db reset --local` (drops, applies every file in `supabase/migrations/` in order; **the default config has no seed**, the local seed is applied by `scripts/local/db_reset_local.ps1`, 8.6), `supabase test db` (pgTAP in `supabase/tests/`), `supabase db lint`, `supabase migration new <name>`, `supabase functions serve`, `supabase stop`.

### 8.2 Fixed test OTP and local configuration (local only, N-12)

**Principle: nothing local-only lives in a file the Supabase CLI reads by default.** `supabase config push`, `supabase link` followed by `db reset --linked`, and `db push` read `supabase/config.toml` and `[db.seed]`; v0.2 put the fixed code `123456`, nine fixed phones and the seed there, which one wrong command could have pushed to a hosted project. v0.3 splits it:

| File | Committed | Contains | Read by |
|---|---|---|---|
| `supabase/config.toml` | yes | hosted-safe settings only: **no `test_otp`, `[db.seed] enabled = false`, no `supabase/seed.sql`** | the CLI always, including `config push` |
| `supabase/local/config.local.toml` | yes | only the test OTP table (and the dummy SMS provider block if the installed version needs one) | `scripts/local/dev_up.ps1`, merged for the seconds `supabase start` runs |
| `supabase/local/seed_local.sql` | yes | `docs/sql/07_seed_local.sql` | `scripts/local/db_reset_local.ps1` through `psql` only |

```toml
# supabase/config.toml  (COMMITTED, hosted-safe; CI gate 8 parses it)
[api]
schemas = ["public"]            # app_private is never exposed; graphql not used
max_rows = 100
[db.seed]
enabled = false                 # the local seed is applied by script with psql, never by `db reset`
[auth]
jwt_expiry = 1800
enable_signup = true
enable_anonymous_sign_ins = false
[auth.email]
enable_signup = false           # admin users are seeded locally, created by invite when hosted
[auth.sms]
enable_signup = true
enable_confirmations = true
max_frequency = "60s"
[auth.mfa.totp]
enroll_enabled = true
verify_enabled = true
# Hosted OTP expiry (300 s) and per-phone limits are dashboard / send-sms-hook settings, not keys here. NEVER add [auth.sms.test_otp] to this file.
```

```toml
# supabase/local/config.local.toml  (LOCAL OVERLAY, never merged into a committed file)
[auth.sms.test_otp]             # phone (digits, no +) = fixed 6-digit code
919999900001 = "123456"
919999900002 = "123456"
919999900003 = "123456"
919999900011 = "123456"
919999900012 = "123456"
919999900013 = "123456"
919999900014 = "123456"
919999900015 = "123456"
919999900016 = "123456"
```

(Verify key names against the installed CLI version; GoTrue may need a dummy `[auth.sms.<provider>]` block even though test numbers never call it, and that block also goes in the overlay.) Local guard rails: `send-sms-hook` is disabled locally. `app_private.clock()` honours `app.test_now` only when **both** `app_config.runtime.env = 'local'` (written by the seed) **and** the database GUC `app.env = 'local'` (set by `db_reset_local.ps1` after every reset, never present in a hosted project) are true. The phones are fictional placeholders from a range that may belong to real subscribers (N-12); that is why the four guards in 8.3 and 8.6 exist, and the other docs cite these numbers, so they are kept (open question 12.1 #14).

### 8.3 Seed data (`supabase/local/seed_local.sql`, from `docs/sql/07_seed_local.sql`)

A real, runnable script with literal UUIDs (unexecuted). Reference data (categories, Kottayam areas, rating tags, screening rules, config) is a **migration** (06) so every environment gets it; the seed re-asserts it idempotently and adds three local-only screening rules for pgTAP. Personas (fixed ids documented at the top of the file): employer NEW (household, approximate pin), employer TRUSTED (admin-verified restaurant, exact pin), ADMIN (`admin_roles` row; `aal2` simulated in pgTAP through JWT claims, never by weakening `is_admin`), seekers NEW, RELIABLE (0.9+), RESTRICTED (0.417), PAUSED (0.286), BACKUP, and BLOCKED-PAIR (has blocked the new employer). Sample data: one exact open job, one approximate home job, one FILLED job with one free standby slot (E-01), one completed job with an attended and a no_show worker (E-02), one cancelled tier-2 job with an `owed` compensation record (D15, blocks that employer from posting), one HELD first job (N-02), applications in every state, consents, profiles, ledger events, and the vault pepper step (marked local test peppers `phone_pepper` and `location_pepper`, created before the first user insert because `handle_phone_confirmed` needs them).

Guards, all enforced by the file itself: (1) psql meta-commands make the CLI, Studio and any non-psql client reject it, and psql refuses unless `-v fmw_local_confirm=yes-this-is-a-local-database` is given; (2) database GUC `app.env = 'local'`; (3) `auth.users` must be empty (a seed never merges into existing data); (4) `runtime.env` must not be set to anything else. The hosted path never contains the file.

### 8.4 Migrations as files (slice 0 can run them)

| Migration file under `supabase/migrations/` | Source (unexecuted) |
|---|---|
| `20261121000100_baseline.sql` | `docs/sql/01_baseline.sql` extensions, privilege baseline, enums, `uid/clock/cfg` helpers |
| `20261121000200_tables.sql` | `02_tables.sql` tables, constraints, indexes, transition triggers, RLS enable |
| `20261121000300_security.sql` | `03_security.sql` grants, helpers, policies, storage policies, catalogue-grant function, CI gate queries |
| `20261121000400_functions.sql` | `04_functions.sql` guards, RPC bodies, lifecycle, catalogue insert |
| `20261121000500_cron_auth.sql` | `05_cron_auth.sql` auth triggers and pg_cron schedules |
| `20261121000600_reference_data.sql` | `06_reference_data.sql` config, categories, areas, tags, rules (idempotent) |
| `supabase/local/seed_local.sql` (**not** `supabase/seed.sql`) | `07_seed_local.sql`, local only, applied with psql (8.6) |

Rules: one concern per file; later changes are new timestamped files (never edit applied ones); expand-and-contract (add nullable column, dual-write, backfill, enforce, drop in a later release); every migration has a rollback note; seeds idempotent; never `ALTER TYPE ... ADD VALUE` in the same transaction as its first use; each migration is applied twice in CI (fresh and upgrade-from-previous) and `supabase db lint` must be clean. Order dependency to watch: `01` creates `app_config` before `clock()`; `03` grants exist before `04` creates the functions they reference by name only through the catalogue; `grant_rpc_catalogue()` runs at the end of `04` and `05`.

### 8.5 Slice 0 exit criteria

`supabase start` works on the founder's machine through `dev_up.ps1`; `db_reset_local.ps1` applies all six migrations plus the local seed with zero errors **after the known defects have been found and fixed with a test each** (D-1 to D-9 in 11.3: the two enum casts, re-apply after a confirmed cancel, the vault peppers, the nightly functions, the seed, the baseline privilege statements); `app_private.ci_gate_violations()` returns zero rows after migration and after seed, and gate 8 (both halves) is green; the pgTAP suites in 9 (at least T1 to T6, the RLS matrix, the no-show completion test, the grants tests, T-D1, T-D2, T-D4) pass; time travel works through `set local app.test_now`. Record "SQL verified in CI: yes/no" per function in Appendix B.

### 8.6 Local scripts, CI gate 8 and the hosted rollout checklist (designs, not yet run)

**`scripts/local/dev_up.ps1`** is the only way to start the stack with the test OTP:

```powershell
$ErrorActionPreference = 'Stop'
$cfg = 'supabase/config.toml'; $bak = "$cfg.committed"
Copy-Item $cfg $bak -Force
try {
  Set-Content $cfg ((Get-Content $bak) + (Get-Content 'supabase/local/config.local.toml')) -Encoding utf8
  supabase start
} finally {
  Move-Item $bak $cfg -Force     # the merged file never survives this script, even on error
}
```

**`scripts/local/db_reset_local.ps1`**: hard-codes the local URL (never read from an environment variable or `supabase link`):

```powershell
$u = 'postgresql://postgres:postgres@127.0.0.1:54322/postgres'
supabase db reset --local                                   # never --linked; the default config has no seed
psql $u -v ON_ERROR_STOP=1 -c "alter database postgres set app.env = 'local'"
psql $u -v ON_ERROR_STOP=1 -v fmw_local_confirm=yes-this-is-a-local-database -f supabase/local/seed_local.sql
psql $u -tA -c "select gate, detail from app_private.ci_gate_violations()"    # must print nothing
```

**CI gate 8 is a real check in two halves, not a grep.** (1) *Database half*, part of `app_private.ci_gate_violations()` and run against EVERY database CI or an operator touches, including staging and the hosted project: a row is returned if `runtime.env = 'local'` exists while the GUC `app.env` is not `local`, if any seed phone (`9199999000%`) exists in `auth.users`, or if a vault secret carrying the local-pepper marker exists, in a non-local database. (2) *File half*, `scripts/ci/gate8.py`, which **parses** the committed config with `tomllib` rather than searching text:

```python
import pathlib, sys, tomllib
bad = []
cfg = tomllib.loads(pathlib.Path('supabase/config.toml').read_text(encoding='utf-8'))
def walk(d, path=''):                       # covers [auth.sms.test_otp] and every [remotes.<name>.auth.sms.test_otp]
    for k, v in d.items():
        if k == 'test_otp' and v: bad.append(f'{path}.{k} is not empty')
        if isinstance(v, dict): walk(v, f'{path}.{k}')
walk(cfg)
seed = cfg.get('db', {}).get('seed', {})
if seed.get('enabled') or seed.get('sql_paths'): bad.append('[db.seed] is enabled or has sql_paths')
if pathlib.Path('supabase/seed.sql').exists(): bad.append('supabase/seed.sql exists (the CLI default seed path)')
if cfg.get('api', {}).get('schemas') != ['public']: bad.append('[api] schemas must be exactly ["public"]')
if cfg.get('auth', {}).get('email', {}).get('enable_signup', True): bad.append('[auth.email] enable_signup must be false')
for f in pathlib.Path('supabase').rglob('*'):          # local-only content may exist only under supabase/local/
    if f.is_file() and 'local' not in f.parts and f.suffix in ('.toml', '.sql'):
        t = f.read_text(encoding='utf-8', errors='ignore')
        if 'test_otp' in t or "'env':'local'" in t.replace(' ', '') or '"env":"local"' in t.replace(' ', ''): bad.append(f'{f} contains local-only content')
sys.exit('GATE 8 FAILED: ' + '; '.join(bad) if bad else 0)
```

The pipeline definition additionally fails the build if any workflow or script invokes `supabase config push`, `supabase db reset --linked` or `supabase db push` against anything but a named staging project (a deliberate allow-list, reviewed in the same PR).

**Hosted rollout checklist (when a pilot is scheduled, D14):** (1) run `ci_gate_violations()` against the target: must be empty; (2) create the two vault secrets once, before the first sign-up, with fresh random values different from any local value: `select vault.create_secret('<64+ random chars>', 'phone_pepper'); select vault.create_secret('<64+ random chars>', 'location_pepper');` (without them sign-up fails closed with `PEPPER_MISSING`); (3) apply migrations 01 to 06 only, never the seed; (4) confirm in the dashboard that no test OTP exists and exposed schemas are `public` only; (5) enable the SMS hook, run T-AUTH-1.

---

## 9. Tests required before any real user (pgTAP unless noted)

Setup for races: a job with N, B and many pending applicants from distinct seekers. Concurrency runs use multiple connections (a small Node or pgbench script).

| # | Test | Pass condition |
|---|---|---|
| T1 | `N+B+K` concurrent accepts | exactly N accepted, B backup, K fail `JOB_FULL`; invariants I1 to I5 hold; 200 randomised repeats |
| T2 | two sessions accept the last confirmed slot | one confirmed, the other backup or `JOB_FULL` |
| T3 | M confirmed workers cancel concurrently with a backup queue | exactly `min(M,B)` promoted in `backup_at` order, each once; job ends `open` when backups run out |
| T4 | cancel racing accept on a full job | one winner for the freed slot; counters valid |
| T5 | head-of-queue backup booked elsewhere | skipped, next promoted, skipped one stays standby |
| T6 | same seeker accepted by two employers for overlapping shifts | one succeeds, other `SEEKER_UNAVAILABLE` (and no raw 40P01 reaches the client) |
| T7 | contact window | denied for backups; allowed after promotion; denied after cancel, block, withdraw, un-accept, hold; 47:59:59 ok and 48:00:01 expired; **compensation exception (2.4 b) tested in T-D17b** |
| T8 | `unaccept_worker` | worker not penalised, backup promoted, employer incident logged at the right tier, compensation per config; reason `unconfirmed` needs the flag and moves the worker to Standby (T-D17a) |
| T9 | employer cancels with confirmed workers and backups | applications become `job_cancelled`, periods cleared, **a rival employer can now accept the freed worker (H-03)**, no worker or backup ledger effect |
| T10 | job reaches start with unused backups | released with credit, no penalty |
| T11 | reliability goldens (4.3) incl. excused cancel, 90-day decay, 3-event minimum, state transitions, pause once, disputed frozen | exact values and states |
| T12 | crons fire once and never for backups or after start | idempotent |
| T12b | accepted 2 h before start | prompt now, flag at +30 min, no separate reminder |
| T12c | accepted 20 min before start | prompt now, no flag, no reminder; a delayed cron tick still fires once |
| T13 | `confirm_paid` | worker only, attended on completed job, idempotent; rating allowed without it |
| T14 | nightly reconciliation after each test | zero mismatches |
| T15 | deadlock mix with exact orders from 7.2 incl. cross-job accepts, parallel completions sharing seekers, parallel ratings on one application, multi-job deletion; `deadlock_timeout = 1s`, 50 sessions, 5 minutes | zero deadlocks in logs (deferred past launch per REALITY F except the cross-job accept case, kept in T6) |
| T-E01 | apply to a filled job with a free standby slot; and with none | allowed then `JOB_FULL`; feed shows `standby_open` |
| T-E02 | `complete_job` with one attended and one no-show; correction both ways | succeeds; CHECK and exclusion hold |
| T-D11 | unmarked job | reminders at +24h/+48h, auto-complete at +72h, no events, no ratings |
| T-D15 | cancel at 24:00:01, 23:59:59, 8:00:01, 7:59:59, 2:00:01, 1:59:59 hours | tiers 0,1,1,2,2,3; amounts and cap; emergency path; posting blocked until received; rescue push only when jobs exist |
| T-D12 | location | exact absent from every granted column; offset identical across reads and reposts; band computed from published point; exact released only to accepted worker and only until end+6h; household forced approximate |
| T-C01 | grants | `authenticated` has no DML privilege anywhere; `verification_level` cannot be set; fresh un-onboarded user fails every RPC with `PT412` |
| T-C02 | harvest | held/removed job cannot accept or reveal; new employer gets no number before worker confirmation; farm scenario cannot reach `established` |
| T-H01/H02 | storage and ratings | user B cannot list or read user A's avatar folder; `ratings` and `reputation` unreadable; `get_ratings` never returns rater ids |
| T-H08 | forbidden jsonb keys | `UNKNOWN_FIELD`, no row written |
| T-M | misc | refreshed-token deletion refused; `user_metadata.role='admin'` ignored; block gives `NOT_FOUND`; screening oracle costs a rate event; double-submitted ratings reveal both; no-show dispute freezes and resolves |
| T-N01 | 20 posts, edits and the employer profile at one pin, and pins within 50 m of it | exactly one distinct `public_location`; true point within about 475 m of it; distance bands computed from it; a pin 200 m away gets a different centre |
| T-N02 | a new employer posts two jobs back to back; moderator releases the first | both `held`; after `release_held_job` the next job is `clear`; a verified employer's first job is `clear`; a held job cannot be completed |
| T-N03 | wrong then right date of birth: same session, new session, deleted and re-created account | `AGE_NOT_ELIGIBLE` each time for 30 days; after 3 failures still refused after 31 days; `PEPPER_MISSING` when the secret is absent (T-D4) |
| T-D1 | cancel at tier 2 and 3, with and without an emergency reason; phone confirmation for a normal and a banned phone; the nightly functions | compensation rows have the right `comp_status`; profile is `active` or `banned`; every cron function runs without error |
| T-D2 | confirmed cancel then re-apply; free withdrawal then re-apply; double cancel attempt | `ALREADY_WITHDRAWN` (never a raw 23514); re-apply allowed after a free withdrawal; exactly one ledger event per cancel |
| T-N10 | confirm the same phone repeatedly; delete and re-sign up with a carried no-show and late cancel | carried events inserted once each |
| T-D17a | swap an unconfirmed worker | worker is `backup` and last in the queue, no ledger event, no compensation, no rescue; next backup promoted; `NO_BACKUP_AVAILABLE` and no change when none can be promoted; `PROMPT_NOT_DELIVERED` when the prompt push failed unread |
| T-D17b | compensation contact | after a tier-2 cancel and after a tier-2 un-accept both parties pass `get_contact` until settled or day 7, then are denied; a new employer without worker confirmation is denied; a block or a held job denies |
| T-D17c | auto-settle | `employer_marked_paid` older than 7 days becomes `received` with `auto_settled`; posting is unblocked |
| T-D17d | backups default and cap | new employer N=2,3,4,5 gives B=0,1,1,0; trusted N=5 gives 1; explicit N+B above the cap is rejected |
| T-D17e | lead times | 119 min rejected and 120 accepted (new); 59 rejected and 60 accepted (verified or established) |
| T-GATE | `ci_gate_violations()` | zero rows after migration and after the local seed; gate 8 returns a row when `runtime.env = local` exists without the GUC; gate 9 returns a row for a stale catalogue status |
| T-SCR | screening fixtures | clear: "Starts 23-11-2026, Rs 800 per day", "9 to 5, 2 helpers, 1500 rupees"; held: "98765 43210", "+91-98765-43210", "call 9 8 7 6 5 4 3 2 1 0" (also with Malayalam digits) |
| T-AUTH-1 | OTP brute force (staging, hosted only) | per-phone bound holds, else enable Plan B |
| RLS matrix | every table and role: anon, user A, user B, blocked, suspended, un-onboarded, moderator, admin without `aal2`, admin with | as 3.2 |
| Deletion completeness | scan all tables with a user-id column | no personal data left; fails on a new table without a purge rule |

CI also runs `select * from app_private.ci_gate_violations()` (gates 1 to 9, zero rows = pass) plus `scripts/ci/gate8.py` on every migration change, and the database half of gate 8 against every non-local database it touches.

---

## 10. Build order

1. Slice 0: migrations 01 to 06, seed, CI gates, T1 to T6 and RLS matrix green (8.5). Fix what breaks; record "SQL verified in CI: yes/no" per function in the appendix.
2. pgTAP for each slice written **before** its RPCs.
3. RPCs in dependency order: onboarding and profiles, post and screen, nearby, apply, decide, withdraw and un-accept, contact and location, complete and attendance, rating, cancel tiers and compensation, safety.
4. Cron jobs and outbox dispatcher, then push.
5. Hosted-only (when a pilot is scheduled): SMS hook, DLT, Cloudflare rules, T-AUTH-1, photo re-encode, Mumbai project, PITR.
6. Admin RPCs (Studio-assisted), deletion flow and web deletion page.
7. Load test: 200 concurrent feed readers, 50 concurrent accepts on one job, OTP flood against staging with a fake provider.

---

## 11. Findings disposition

### 11.1 SECURITY_REVIEW.md

| Id | Disposition |
|---|---|
| C-01 | **Fixed.** No DML grants; `upsert_*` RPCs; column-level SELECT; `assert_onboarded`; tests T-C01 |
| C-02 | **Fixed.** Moderation and counterparty gates; server-computed established/verified; lead-time and end-time rules; new-employer worker-confirmation gate; distinct-worker cap; first-job review always on; `list_my_contact_reveals`. The optional global "worker opt-in for every employer" is replaced by the narrower gate for unproven employers (reason: avoids blocking the normal flow for trusted employers) |
| H-01 | **Fixed.** Narrow per-bucket SELECT, re-encode, quota, signed access only for permitted objects |
| H-02 | **Fixed.** No SELECT on `ratings` or `reputation`; masked RPCs |
| H-03 | **Fixed.** `job_cancelled` status clears the window; counters zeroed; T9 |
| H-04 | **Fixed.** `assert_onboarded` with consent versions |
| H-05 | **Fixed.** D12 design (3.5) |
| H-06 | **Fixed in design with a launch gate.** Compensating controls plus T-AUTH-1 and a fully specified Plan B; real per-phone behaviour must be verified on hosted Auth (marked verify) |
| H-07 | **Fixed.** HMAC identity flags, reliability carry, deletion blocked near a late-cancel window and while compensation owed |
| H-08 | **Fixed.** `assert_keys` allow-lists |
| M-01 | Fixed (3.10) |
| M-02 | Fixed (7.2): advisory locks, async reputation, ordered locks, rating lock, test additions. T15 itself is deferred past launch except the cross-job accept case (T6) |
| M-03 | Fixed (rate limit lock; returned outcomes) |
| M-04 | Fixed (`NOT_FOUND` for blocks) |
| M-05 | Fixed (`get_contact`) |
| M-06 | Fixed (one definition, 2.4) |
| M-07 | Fixed (own-row policies; masked `list_applicants`) |
| M-08 | Fixed (`screen_text`, reserved names) |
| M-09 | **Partly fixed.** Dispute path, frozen scoring, employer no-show alert fixed. "I've arrived" proximity check **deferred**: needs device location permission and UX, adds precision-location handling; revisit if disputes occur |
| M-10 | Fixed (4.8); implementation is S (spec) until the S5 slice |
| M-11 | Fixed (credible reporters, caps) |
| M-12 | Fixed in design (`amr` last-OTP time, Edge wrapper, cancel exempt); `amr` behaviour **(verify)** |
| M-13 | **Mostly fixed** (retention table, explicit purge rules, processor register, dump retention, export scope, free text avoided). Retention figures need counsel |
| M-14 | **Deferred, needs founder and counsel.** D5 is a founder decision; schema allows `ml` consent locale; static Malayalam notice is a content task (section 12) |
| M-15 | Fixed (immutable DOB, failure logging, `admin_flag_minor`). Verifiable age and counsel opinion deferred |
| M-16 | Fixed (path CHECKs, re-encode gate, quota). Automated moderation of photos is **deferred** because photos are off for seekers in the pilot; report flow covers job and employer photos |
| M-17 | Fixed (atomic counters, uniform errors, confirm-time profile, HMAC, budgets). Cloudflare per-IP/ASN rules are hosted-phase work (D14) |
| M-18 | Fixed (identity-change trigger, no metadata use) |
| M-19 | Fixed (time rules) |
| M-20 | Fixed (both roles, catalogue, helper allow-list, BYPASSRLS check, trigger spec) |
| M-21 | **Mostly fixed** (RPC-audited reference edits, truncate trigger, admin cannot act on admins, `admin_get_contact` controls). **Deferred:** two-admin grant rule (one founder admin in the pilot) and admin SPA hardening (no SPA exists) |
| L-01 | Fixed |
| L-02 | Fixed (column grants) |
| L-03 | Fixed: (a) no-show window retained, (b) penalties in the ledger, (c) status re-checked after lock |
| L-04 | Fixed (RPC-only, S9 flag) |
| L-05 | Fixed (Realtime on `notifications` only) |
| L-06 | Fixed (audit details are codes and ids) |
| L-07 | Fixed (bbox cap, page cap, `max_rows`, POST body, helper calls in initPlans) |
| L-08 | Fixed (JWT 30 min; active-user checks in RPCs and policies) |
| L-09 | Fixed (`FOR KEY SHARE`, employer active check) |
| L-10 | Fixed (attendance array cap 200) |
| L-11 | Fixed (one owner per token, previous owner unregistered on sign-in, no names in push when hidden) |

### 11.2 REALITY_CHECK.md section E and related

| Id | Disposition |
|---|---|
| E-01 | **Fixed** (2.2, 4.2, `apply_to_job`, feed predicate, T-E01) |
| E-02 | **Fixed** (booked window retained for `no_show`; T-E02) |
| E-03 | **Fixed** (4.1 absolute due times; T12b, T12c) |
| E-04 | **Fixed per D11** (reminders +24h/+48h, auto-complete +72h, no effect). This replaces the review's suggested "treat as attended" default |
| E-05 | Addressed: appendix lists which functions have bodies; all unexecuted |
| E-06 | Fixed (buckets in 2.3) |
| E-07 | Fixed (band only, 3.7) |
| C-05 / D7 wording | Fixed: rating allowed regardless of paid (4.7); founder to reword D7 |
| C-06 | Fixed: one contact definition |
| C-07, C-08 | Fixed: complete from `end_at`, auto at +72h (D11), correction 48 h, rating window 7 days |
| C-09 | Fixed: resend 60 s everywhere; attempt limiting per 3.9 |
| C-13 (deletion, backups default, feed order) | Aligned: 7-day grace, B recommendation, feed order day then distance then id with rescue rank first |

### 11.3 SECURITY_REVIEW_v0.2.md and REALITY_CHECK_v0.2.md (v0.3)

| Id | Disposition (all unexecuted) |
|---|---|
| N-01, N-02 | **Fixed** (3.5, 3.6, `place_centre`, `employer_trust.first_job_cleared_at`); tests T-N01, T-N02 |
| N-03, N-10 | **Fixed** (3.3, `complete_onboarding`, `handle_phone_confirmed`); T-N03, T-N10. Deletion refusal while compensation is owed or an accepted job starts within 24 h stays with `request_account_deletion` (S7) |
| N-04, N-05, N-06, N-07 | **Fixed** (`get_contact` lock; `evaluate_employer_trust` demotion; `can_read_avatar(object)`; baseline global revoke) |
| N-08 | **Partly**: 7-day auto-settle done; 30-day `owed` review and a per-employer cap are S8 admin-queue items |
| N-09 | **Partly**: marking window cannot slide, no flip after a visible rating, 2 open disputes; admin SLA and `admin_resolve_dispute` in S6/S8 |
| N-11 | **Partly**: free withdrawal within 2 h; a per-employer simultaneous-accept cap is not added (the new-employer limits and first-job review are the control) |
| N-12 | **Fixed** (8.2, 8.3, 8.6); open: phone range (12.1 #14) |
| N-13 | **Recorded** as rules in 4.8 and Appendix B; bodies in S5a |
| N-14, N-15, N-16, N-17, N-18, N-19, N-20, N-21, N-24, N-25 | **Fixed** (see the changelog row "Other review items") |
| N-22 | **Mostly fixed**: business timestamps use `clock()`, `created_at` defaults stay on `now()` (documented convention, 01); remaining mixed uses are in `rate_limit` and `contact_reveals` caps |
| N-23 | **Verify** on the installed GoTrue (the trigger now tolerates NULL and empty email) |
| D-1 to D-9 (SECURITY) and 6.1 to 6.12 (REALITY) | **Fixed in SQL, unexecuted**: enum casts, `ALREADY_WITHDRAWN`, cron split and stubs, vault peppers, rescue order, real seed, tolerant baseline, `fold_visible_ratings`, regex, `clock()` use. D-10 (storage policies need the owner role) stays a slice 0 verification |
| REALITY 3.1, 3.2 | **Fixed**: 28 h prompt; one rule for late acceptance (4.1) |
| REALITY 3.5, 3.6, 3.7 | **Fixed in ARCH and SQL**: new-employer "Yes" button from acceptance (default, open 12.1 #12); compensation contact exception; swap to Standby with no penalty, un-accept allowed any time |
| REALITY 3.8 to 3.13, 3.14 to 3.19 | SQL and this document follow D17 and the Canonical parameters table; SPEC, BACKLOG and UX are other agents' files and must cite that table (categories 3.14 aligned to SPEC section 7 in 06; distance bands 3.16: SQL is the truth; OTP expiry 3.17: 300 s) |

---

## 12. Founder decisions needed, risks, assumptions

### 12.1 Decisions: D17 ratified the v0.2 defaults; what is still open

All eleven v0.2 defaults (excused cancel for early and late, un-accept compensation, compensation base, new-employer worker gate, first-job review with in-person verification, lead times 120/60, seeker photos off and household approximate-only, a static Malayalam privacy notice, backups default 1 when N >= 3, 750 m and 2 km, rating after completion) were approved by D17 on 2026-11-21 and are applied in v0.3. New defaults applied until answered:

| # | Decision | Default in this doc |
|---|---|---|
| 12 | How does the new-employer "Yes, I'm coming" open at acceptance (REALITY 3.5)? | A button on the accepted card from the moment of acceptance (S4); the 28 h prompt repeats it. Alternative: state in the S4 ACs that the pilot cohort is `verified`, which skips the gate |
| 13 | Does an unconfirmed swap log an employer incident at tiers 1 and 2? | No (the swap is the designed remedy, D9.4); under 2 h an incident without compensation is logged (N-14). D17 text is silent |
| 14 | Local test phone range (`91 99999 000xx` may belong to real subscribers, N-12) | Kept, because SPEC, BACKLOG and UX cite these numbers; four guards (8.3, 8.6) keep them away from a hosted project. Changing the range means editing every doc |
| 15 | Who resets a failed age gate after 3 failures? | Admin only (S8). Self-declared date of birth is not verification; counsel to advise |
| 16 | Prompt-delivery rule for a swap (N-14) | Refuse only when the prompt push `failed` and was never read; locally push is never sent, so it never blocks |
| 17 | `nearby_jobs` for an un-onboarded caller | Empty feed (a SQL function cannot raise); the client is already gated by onboarding |

### 12.2 Risks retained

R1 DLT lead time (start before the pilot, D14). R2 contact harvesting (3.6). R3 SMS pumping (3.9, hosted phase). R4 RLS/grant misconfiguration (CI gates). R5 minors (3.3 plus counsel). R6 weak Malayalam/Manglish detection (editable rules, native review). R7 attendance disputes (4.6). R8 push on low-end Android. R9 rating retaliation. R10 restore resurrecting erased data (`deletion_ledger` replay). R11 Supabase dependence (nightly dump). R12 admin compromise (single admin, `aal2`, audit). R13 hot-job notification burst (collapse keys). R14 backup gaming (cap 20, strict order, credit). R15 new: employer evades D15 by abandoning the account (mitigated by posting block, un-accept incidents, deletion block while owed); amounts remain unverified until Stage 2.

### 12.3 Assumptions

Compensation is recorded, not collected (D3, D15). Backups are not owed compensation. Cancel after start is not offered. Accepting after start is not offered (a walk-in worker is accepted before start or not at all). Reliability recompute lags by up to a minute. Coordinates for Kottayam areas are approximate. Hosted-only behaviours (Auth rate limits, `amr`, GoTrue triggers) are marked **(verify)** and tested on staging when a pilot is scheduled.

---

## Appendix A. SQL status (all unexecuted)

| File | Contents | Bodies |
|---|---|---|
| `sql/01_baseline.sql` | extensions (incl. `supabase_vault`), tolerant privilege baseline with global PUBLIC-execute revoke, enums (no `unconfirmed_swap`), helpers, `app_config`, `clock()` (needs `runtime.env` and the GUC `app.env`) | complete |
| `sql/02_tables.sql` | all tables, constraints, indexes, transition tables (incl. `accepted -> backup`), `place_centres`, `employer_trust` flags, ledger append-only trigger, catalogue with `status` and `slice`, RLS enable | complete |
| `sql/03_security.sql` | grants, helpers, policies, per-object avatar read, storage policies, catalogue grant, `ci_gate_violations()` (gates 1 to 9) | complete |
| `sql/04_functions.sql` | 25 RPC bodies plus internal helpers: guards, peppered HMACs, `place_centre`, trust, release and verify helpers, reminders, reliability, rescue, compensation, contact, ratings fold, feed, lifecycle, catalogue | W written; S in Appendix B |
| `sql/05_cron_auth.sql` | confirm trigger (fixed), identity-change trigger, cron functions, `reconcile_counters`, `apply_retention` (short-lived data), `kick_account_purge`, 15 schedules | complete |
| `sql/06_reference_data.sql` | config (all tunables), categories (SPEC section 7), areas, tags, screening rules (phone regex fixed) | complete (data to be verified) |
| `sql/07_seed_local.sql` | psql-only local seed: guards, vault peppers, reference re-assert, 9 personas, 6 jobs, 8 applications, ledger, owed compensation | complete, runnable once S0 verifies it |

Known gaps to close in slice 0 (verify, do not assume): `st_project`, `st_snaptogrid` and `normalize(... NFKC)` on the target Postgres; the `supabase_vault` extension name and `vault.create_secret` signature; the `auth.users` and `auth.identities` columns the seed writes and GoTrue's token columns; `alter database ... set app.env` as the local role; psql `\if` and `\gset` in the installed psql; storage policies and `delete from auth.users` under the migration role; GoTrue behaviour with `block_identity_change` and `handle_phone_confirmed`; the full `apply_retention` (24-month rules, counsel figures) and `purge_user`.

## Appendix B. In-scope RPCs and internal functions without a body (37 RPCs)

Source of truth: `app_private.rpc_catalogue` rows with `status = 'spec_only'` (CI gate 9 fails when this goes stale). "Slice" is the first slice that cannot be accepted without it (BACKLOG v0.3). Each body is written in that slice, pgTAP first, and must start with `assert_onboarded` (admin RPCs: `is_admin()` with `aal2` and an `audit_log` row), take locks in the 7.2 order and screen free text.

| Slice | RPC | Rules the body must follow |
|---|---|---|
| S2 | `get_my_admin_role` | role from `admin_roles`; no audit; never reveals other admins |
| S2 | `admin_verify_employer(employer, assisted_onboarding, note)` | wraps `app_private.set_employer_verified`; aal2; audited; skips first-job review, 60 min lead, number on acceptance |
| S2 | `admin_approve_job(job)` | wraps `app_private.release_held_job` (sets `first_job_cleared_at`, N-02); aal2; audited |
| S2 | `admin_remove_job(job, reason)` | moderation `removed`; clears every `accepted_period`; sets applications `job_cancelled`; no compensation record; notifies |
| S3 | `get_job(id)` | same visibility as the `jobs` policy; employer card from `employer_profiles`; owner variant adds exact location and counts; band from the published point |
| S4 | `my_applications(bucket, ...)` | buckets 2.3; `can_get_contact`, `needs_confirmation`, `backup_position`, compensation info; keyset pagination |
| S4 | `list_applicants(job, status, ...)` | masked until acceptance (3.7); band only; E-07 |
| S4 | `list_my_contact_reveals()` | who received my number and under which rule (`via`) |
| S5a | `edit_job(id, patch, version)` | `assert_keys`; no re-fuzz (`place_centre`); recompute periods; start-move rule; audit (N-13) |
| S5a | `respond_job_edit(app, accept)` | decline releases the worker with no penalty and promotes a backup |
| S5a | `my_compensation()` | records where I am worker or employer; amounts and statuses only |
| S5b | `register_device`, `unregister_device` | a token belongs to exactly one user; re-registering moves it |
| S5b | `rescue_jobs()` | `find_rescue_jobs` for the caller's active rescue window; no new fields beyond the feed row |
| S5b | `list_notifications`, `mark_notifications_read`, `delete_notifications`, `unread_count` | the only notification mutators; own rows; no table DML |
| S6 | `pending_ratings()` | attended applications I can still rate (7 days) |
| S6 | `get_ratings(user)` | stars, tag, date, direction only; never rater, application or job ids; only past `visible_at` |
| S6 | `get_public_profile(user, role)` | the only read path to reputation; "New" and "Low reliability" for employers' view of seekers (D17); never raw counts |
| S6 | `admin_resolve_dispute(app, outcome)` | void or confirm the no-show; clears `disputed`; audited |
| S7 | `report_content`, `block_user`, `unblock_user`, `list_blocks` | 10 and 50 per day; credible-reporter rule; a block rejects pending and withdraws between the pair; errors never reveal a block |
| S7 | `export_my_data()` | own data and own reveals only (M-13.5) |
| S7 | `request_account_deletion`, `cancel_account_deletion` | blocked while an accepted job starts within 24 h or compensation is owed (either side); N-10 carry written at purge; 7-day grace |
| S7 | `admin_resolve_report(report, outcome)` | audited; actioned report feeds trust demotion (N-05) |
| S8 | `admin_review_queue` | held jobs oldest first, reports, disputes, emergency reviews |
| S8 | `admin_user_action(user, action)` | ban or restore; hides jobs; writes the `ban` identity flag; cannot act on admins |
| S8 | `admin_get_contact(report, ...)` | needs a linked report id; alerts; rate-limited |
| S8 | `admin_flag_minor(user)` | bans, hides, purges photos by folder prefix, flags the HMAC |
| S8 | `admin_resolve_cancel_review(incident, outcome)` | upheld makes the compensation `owed` and counts the incident; waived voids it |
| S8 | `admin_upsert_reference(...)` | audited reference-data edits (categories, areas, tags, rules) |
| S8 | `admin_metrics()` | aggregates without PII; M1 to M12 per SPEC section 10 |

Deferred out of the pilot (in the catalogue with `in_scope = false`, no slice): `set_photo`, `map_jobs`, `repost_job`, `upsert_saved_search`, `delete_saved_search`.

**Written for S0 and S1 in v0.3** (no longer in the list): `get_public_config` (S0); `update_profile`, `set_active_mode` (S1). Also written because earlier slices need them: `app_private.release_held_job`, `app_private.set_employer_verified` (S2), `fold_visible_ratings`, `auto_settle_compensation`, `reconcile_counters`, `apply_retention` (short-lived data only), `kick_account_purge`.

**Internal functions still without a body:** `purge_user` (S7, deletes by `owner_id` in `place_centres`, sets `app.purge = 'on'` for the ledger, writes `identity_flags` carry and `deletion_ledger`), the 24-month part of `apply_retention` (S7, counsel figures), `match_saved_searches` (Deferred); Edge Functions `account-purge`, `photo-reencode`, `push-dispatcher`, `account-delete`, `send-sms-hook` (S5b, S7, hosted).

---

## Appendix: Slice 2 backend facts (2026-11-24)

Facts only; the log with request and response shapes is `docs/SLICE0_LOG.md` section "Slice 2 backend 2026-11-24". New tables (RLS on, no policy): `app_private.activity_days (user_id, day, role)` primary key, `app_private.employer_verification_records (employer_id, decision, reason_code, note, actor_id)`. New columns: `categories.label_en` (not null), `job_screening.pay_flag`. New config key `pay` (also in `get_public_config().limits.pay`). New enum value `notification_type.job_published`. Admin functions live in `public`, are in `rpc_catalogue` (slice S2), check `app_private.assert_admin(min_role)` (`is_admin()` at `aal2`, no app profile needed) first and write one audit row per state change (details: ids, codes and booleans only). `app_private.verify_employer_core` is the audited verification step; `set_employer_verified(employer, assisted, actor)` keeps its three-argument signature and calls it. A removed job (`moderation_status = removed`) does not count toward a new employer's active-post cap.
