# Slice 5a backend gap analysis (read-only, 2026-12-09)

Method and limits. Docker was NOT running, so this is a code-only analysis: migrations 20261121 to 20261129, pgTAP sources `supabase/tests/src/*.sqlpart` (suites 010 to 200), `tests/api/*`, BACKLOG "Slice 5a", DECISIONS D1 to D28, ARCHITECTURE 4.4/4.8, UX_FLOWS 2.14 to 2.16 and 2.19. Nothing was run; "tested" below means "an assertion exists in the suite source" (STATUS.md claims 19 suites / 2178 tests pass after the last commit, not re-verified here). The live database, grants and `app_private.rpc_catalogue` were not queried; confirm with read-only psql when Docker is up.

## 1. Headline

The MONEY and TIME half of 5a is mostly built and tested, because it was pulled into the baseline: `cancel_job` (tiers, compensation records, emergency flag, rescue, ghost-booking release), `unaccept_worker` tiers 2/3 (behind a flag), `employer_mark_compensation_paid` / `confirm_compensation_received` / `waive_compensation`, `auto_settle_compensation` (cron `comp-autosettle`), exception B in `get_contact`, the posting block in `post_job`, `complete_job` / `mark_attendance`, `run_job_lifecycle` (+24h, +48h reminders, +72h auto-complete). What is MISSING is:

1. The whole EDIT half: `edit_job`, `respond_job_edit`, the 12 h re-confirm expiry cron, the `VERSION_CONFLICT` code. `jobs.version`, `applications.edit_reconfirm_due_at`, `applications.edit_reconfirmed_at` and the notification types `job_edited`/`job_edit_reconfirm` exist as columns/enum values only; catalogue rows `edit_job`, `respond_job_edit`, `my_compensation` are `spec_only`.
2. Every READ endpoint the app needs for money and completion: no employer owed list, no worker owed list, no cancel preview for a whole job, no edit preview, the posting-block error carries no amount, the lists do not reflect exception B, no Done bucket, no attendance fields.
3. The founder view (emergency reviews, auto-settled records, unsettled employers) and the review decision function.

Several BACKLOG sentences contradict the tested code (section 6); building to the BACKLOG text would break green tests.

## 2. Acceptance criteria status (24 rows; the BACKLOG edit bullet is split into its six clauses)

Legend: BT = already built and tested; BNT = built, not tested; PARTLY; MISSING.

### Edit (Security M-10)
| # | Clause | Status | Evidence / gap |
|---|---|---|---|
| E1 | Material edit (date, time, pay, location) makes accepted workers re-confirm | MISSING | no `edit_job` body. Only columns: `applications.edit_reconfirm_due_at`, `edit_reconfirmed_at`; notification enum `job_edited`, `job_edit_reconfirm`. Note `schedule_application_reminders` (functions_2) resets `confirmed_at`, `confirmation_requested_at`, flags: reuse needs care |
| E2 | Decline, or no answer in 12 h or before start if sooner: released, no penalty, next backup promoted | MISSING | no `respond_job_edit`, no cron. `decision_reason = 'job_edited'` is documented in the table comment only. `promote_next_backup` exists and is reusable |
| E3 | Pay reductions and location moves over 2 km blocked | MISSING | `app_private.place_centre`, `st_distance` available; no code. Note the published point is a fixed offset centre for approximate jobs: the 2 km test must run on the exact point in `app_private.job_private`, not on `public_location` |
| E4 | Version check, stale edit returns VERSION_CONFLICT | MISSING | `jobs.version integer default 1` exists and is client-readable; nothing increments it; the string `VERSION_CONFLICT` appears in no SQL (only admin-web error maps and docs) |
| E5 | Reducing Needed below confirmed blocked | MISSING | only the table CHECK `jobs_needed_count_ok` (raw 23514 if hit); no stable error code |
| E6 | Availability of accepted workers re-checked | MISSING | mechanism exists (exclusion constraint `applications_no_double_booking` on `accepted_period`, per-seeker advisory lock pattern in `decide_application`); no code that recomputes `accepted_period` on edit |

### Cancel with tiers (D15)
| # | AC | Status | Evidence / gap |
|---|---|---|---|
| C1 | 24 h or more: nothing recorded | BT | `cancel_job` (20261123000200, `app_private.cancel_tier`); 030 "tier 0: no incident/no compensation/no rescue push" and boundaries b1, b9 (exactly 24:00:00 = tier 0) |
| C2 | 8 to under 24 h: late cancel logged on employer record, no compensation | BT | 030 "tier 1: logged on the employer record", "tier 1: no compensation"; boundary b2, b3, b8 |
| C3 | Under 8 h: 25 %, under 2 h: 50 % of base, cap Rs 300; backups not compensated or penalised; backup recorded employer-cancelled with no event | BT (fixture numbers differ) | `app_private.comp_amount`; 030 tier 2 = 200, tier 3 = 300 for pay 800, per-worker one row, backups/pending none, `job_cancelled` for accepted AND backup, no ledger events; comp_amount hourly cases (100/h x 4 h = 100; 200/h x 12 h capped). The BACKLOG fixture cases (min pay 600 -> 150/300; 2000 -> 300; hourly 100 x 10 h -> base 800, 200, 300) are NOT asserted verbatim: cheap to add (3 asserts). Implementation uses `ceil` of job hours before the 8 h cap (a 1.5 h job counts as 2 h): record this in the BACKLOG |
| C4 | Owed: employer sees amount per worker; worker sees owed with "I received it"; posting blocked with message naming the amount; worker settles; 7-day auto-settle, "auto-settled" shown and in founder view; clock-mocked test day 6/day 7 | PARTLY | BUILT+TESTED: records, `employer_mark_compensation_paid`, `confirm_compensation_received`, `waive_compensation` (030), `COMPENSATION_OWED` block (030, also blocked while `employer_marked_paid`, cleared on received/waived), `auto_settle_compensation` with 6d23h (no) and 7d1m (yes) (030 D17c). MISSING: (a) no read endpoint (only a raw RLS table read of `compensation_records`); (b) `COMPENSATION_OWED` has no amount/hint; (c) founder view of auto-settled records: no admin function at all; (d) the anchor of the 7 days differs from the BACKLOG text (section 6, item 1): code auto-settles only `employer_marked_paid` records, 7 days after the employer's "I paid", NOT 7 days after record creation; an `owed` record the employer never marks stays blocking forever |
| C5 | Contact exception B for the affected pair until settled or 7 days after creation | BT (read side missing) | `get_contact` else-branch (functions_3); 020: allowed at created+6d23h59m59s, denied at +7d1s, denied after settlement, backup denied, block overrides, new-employer gate inside the exception (WORKER_NOT_CONFIRMED), tier-0 cancel still revokes at once (T7). Gaps: list endpoints ignore the exception (section 5, issue L1); the exception after an UN-ACCEPT (application `released`) is not asserted anywhere; "a Confirmed worker who is not owed still denied" is only shown for backups |
| C6 | Emergency reason: cancel flagged for founder review, posting not blocked, no compensation auto-counted until review decides | PARTLY | 030: `under_review: true`, records `flagged_review`, incident `pending`, posting allowed, 3rd claim in 90 days ordinary. No founder view and no decision function (`admin_resolve_cancel_review` is `spec_only`, S8): a `flagged_review` row never becomes `owed` or `void`. `unaccept_worker` accepts reason `emergency` but IGNORES it (no flag, compensation is `owed`), contradicting UX 2.19.7 ("We will review this") |
| C7 | Under 24 h cancel: each Confirmed worker flagged for same-day rescue | BT | `start_rescue` / `rescue_windows`; 030 line 53 (tier 1 push count equals `find_rescue_jobs` count), lines 117 to 120 (window row, no push for backups); 0 for tier 0 |
| C8 | Repeat late cancels change the employer profile band ("2 late cancels in 30 days shows Cancels late") | PARTLY | `app_private.employer_incidents` + `reputation.cancels_tier1/2/3_180d`, `unaccepts_180d` computed by `refresh_employer` (110 asserts the tier 2 count). No band logic, no 30-day window (counters are 180 days), no client-readable place (`employer_profiles` granted columns have no cancel field; `get_public_profile` is S6), no test of a band |
| C9 | Tier boundaries at exactly 24h00m, 8h00m, 2h00m with mocked clock | BT | 030 b1 to b9 (24:00:01, 23:59:59, 8:00:01, 7:59:59, 2:00:01, 1:59:59, exact 2:00:00, 8:00:00, 24:00:00; inclusive rule: `>=` is the lighter tier) via `app.test_now` |
| C10 | Cancel releases the accepted period (no ghost bookings, H-03) | BT | 030 "T9: every booked period cleared", "T9: rival employer can accept the freed worker" |

### Un-accept under 24 h
| # | AC | Status | Evidence / gap |
|---|---|---|---|
| U1 | Un-accept under 24 h produces the D15 consequence for that worker only (logged, compensation, posting block, exception B, same-day rescue); no reliability penalty | PARTLY | `unaccept_worker` writes `employer_incidents` + `compensation_records` (config `unaccept_compensation = true`) + `start_rescue` + `mark_dirty`; 030 T8 (flag forced on): tier 0 nothing, tier 1 logged, tier 2 = 200, tier 3 = 300, preferred backup, no worker penalty; 180 shows default flag OFF gives `REMOVAL_UNAVAILABLE` and tier 0/1 work. BUILT NOT TESTED: the positive same-day rescue after a tier >= 1 un-accept (030 only asserts "no rescue" for the swap), exception B contact after un-accept, posting block after an un-accept record. NOT BUILT: emergency flag on un-accept (above), the stored reason (p_reason is never persisted), read surfaces. Default flag is OFF, so as shipped the AC is not met |
| U2 | Swap of an unconfirmed worker: no compensation, no rescue flag | BT | 030 T-D17a (no event, no comp, no rescue, Standby, `NO_BACKUP_AVAILABLE`, `PROMPT_NOT_DELIVERED`, tier 3 logs an incident with no compensation) |

### Attendance and completion
| # | AC | Status | Evidence / gap |
|---|---|---|---|
| A1 | After end: mark each Confirmed worker Attended/No-show and complete; marking before end denied; correction 48 h; backups not marked | BT (minor gaps) | `complete_job(p_job_id, p_attendance jsonb)` is one call for all workers (not per-worker marking); 050: `NOT_ENDED` before end, `ATTENDANCE_INCOMPLETE`, `INVALID_PAYLOAD`, owner only, statuses, `mark_attendance` flips both ways, exactly 48 h still allowed and 48 h + 1 s refused, window not slidable, no flip after a visible rating. Gaps: an entry without `attended` (JSON null) is silently treated as NO-SHOW with a reliability event (`case when r.attended` is false for null); a backup id in the payload is silently ignored (untested); after an auto-complete `mark_attendance` answers `INVALID_STATE` (rows stay `accepted`), so a late marking is impossible |
| A2 | Unmarked: events at end +24 h and +48 h | BT | `run_job_lifecycle`; 050 (none at +23h59m, one at +24h, one at +48h, dedupe keys `attn1:`/`attn2:`). Event type `mark_attendance_reminder` |
| A3 | Still unmarked at +72 h: auto-complete, nobody marked, no reliability, no ratings, not in M4, counts in M5 | BT | 050 (not at +71h59m, completed + `auto_closed` at +72h, idempotent, accepted worker stays `accepted`, no event, no rate/paid prompt); `admin_metrics` M4 filters `not j.auto_closed`, M5 counts them (20261125000300) |
| A4 | Unused backups released at completion with no penalty | BT | `complete_job` and `run_job_lifecycle` set `released/unused_backup`; 050 line 32. NOTE: `release_unused_backups` (cron `backup-release`, 5 min) already releases backups at JOB START with the `backup_credit` event, so at completion there is usually nothing left (BACKLOG text says "at completion", code says "at start"; the credit itself is S6) |
| A5 | Scheduler clock-mocked tests: end +24 h, +48 h, +72 h and a job completed one second before +72 h | PARTLY | three boundaries covered (at exactly the instants, plus 1 minute before); the "completed one second before +72 h" case (employer calls `complete_job` at +71:59:59, no auto-close, ratings/prompts DO fire) is not asserted; tests probe +23h59m and +71h59m, not 1 second |
| A6 | Completion with one no-show succeeds (E-02) | BT | 050 T-E02 (J4 seed attended + no_show keep periods; `complete_job` lives_ok with attended + no_show) |

### Tally (24 rows)
- ALREADY BUILT AND TESTED: **13** (C1, C2, C3, C5, C7, C9, C10, U2, A1, A2, A3, A4, A6)
- PARTLY: **5** (C4, C6, C8, U1, A5)
- MISSING: **6** (E1 to E6)
- BUILT NOT TESTED as a whole row: 0, but sub-behaviours: positive rescue after un-accept, exception B after un-accept, un-accept posting block, null `attended`, backup id in attendance payload, BACKLOG compensation fixtures verbatim, auto-settle at exactly 7d00:00.
- Added requirements not stated as AC but needed to ship: read endpoints, founder review functions, flag flip (sections 4, 5, 7).

## 3. Current RPC signatures and result keys (from the migrations; confirm against the live DB)

Common: every function begins `assert_onboarded(uid)` (PT412 ONBOARDING_REQUIRED / CONSENT_OUTDATED, PT403 ACCOUNT_INACTIVE). SECURITY DEFINER, pinned search_path, executable only via the catalogue.

| Function | Signature | Success keys | Errors |
|---|---|---|---|
| cancel_job | `(p_job_id uuid, p_reason_code text, p_note text default null)`; codes `no_longer_needed, weather, venue_unavailable, found_worker_elsewhere, emergency, other` | `status('cancelled'), tier, compensation_per_worker_inr, under_review` (no `ok` key, unlike the S4 lists). Result-style reject `{ok:false, code:'TEXT_REJECTED'}` | INVALID_REASON 422, NOT_FOUND 404 (not owner), INVALID_STATE 409 (started, completed, cancelled) |
| unaccept_worker | `(p_application_id uuid, p_reason text, p_preferred_backup uuid default null)`; reasons `unconfirmed, found_other_worker, schedule_change, worker_concern, other, not_responding, worker_asked, emergency` | `released_application_id, worker_status, promoted_application_id, tier, compensation_inr` | INVALID_REASON 422, NOT_FOUND 404, INVALID_STATE, PROMPT_NOT_DELIVERED, NO_BACKUP_AVAILABLE, REMOVAL_UNAVAILABLE (hint contact_support, tiers 2/3 while flag off) |
| get_remove_preview | `(p_application_id uuid)` | `ok, tier, hours_to_start, available, amount_inr, cap_inr, percent, worker_name, backup_moves_up, backup_name, reasons[]` | NOT_FOUND 404, INVALID_STATE 409 |
| get_cancel_preview (worker) | `(p_application_id uuid)` | `ok, action, kind, free_until, late_from, would_be_excused, affects_reliability` | NOT_FOUND, INVALID_STATE |
| employer_mark_compensation_paid | `(p_record_id uuid)` | `status` ('employer_marked_paid') | NOT_FOUND 404 (also when already marked: a double tap looks like not-found) |
| confirm_compensation_received | `(p_record_id uuid)` | `status` ('received') | NOT_FOUND 404 (also after auto-settle or a repeat tap) |
| waive_compensation | `(p_record_id uuid)` | `status` ('waived'); no notification to the employer | NOT_FOUND 404 |
| complete_job | `(p_job_id uuid, p_attendance jsonb)`; array of `{application_id, attended}` | `job_id, status('completed')` | INVALID_PAYLOAD 422, NOT_FOUND 404, INVALID_STATE 409, NOT_ENDED 409, ATTENDANCE_INCOMPLETE 422 |
| mark_attendance | `(p_application_id uuid, p_attended boolean)` | `status` | NOT_FOUND 404 (also: job not completed), INVALID_STATE 409 (outside 48 h, row not attended/no_show, rating visible) |
| dispute_attendance / confirm_paid / submit_rating | S6 scope but present | `disputed` / `paid_confirmed` / `submitted` | see functions_3 |
| list_applicants | `(p_job_id uuid, p_status text default null, p_limit int default 30, p_after_at timestamptz default null, p_after_id uuid default null)`; status filter `pending, confirmed, backup, closed` | top: `ok, job{job_id,title,status,start_at,end_at,needed_count,confirmed_count,backup_count,backup_filled,under_review}, counts{pending,confirmed,backup,closed}, items[], next_cursor`. Item: `application_id, status, applied_at, decided_at, display_name, reliability_label, rating_avg, rating_count, jobs_done, notes[], backup_position, said_yes, confirmed_coming_at, contact_state, can_unaccept, can_swap` | INVALID_LIMIT/INVALID_FILTER/INVALID_CURSOR 422, NOT_FOUND 404 |
| my_applications | `(p_bucket text default null, p_limit int default 30, p_after_at timestamptz default null, p_after_id uuid default null)`; buckets `confirmed, pending, standby, closed` | top: `ok, as_of, counts, items[], next_cursor`. Item: `application_id, job_id, bucket, status, applied_at, decided_at, job{title,category_slug,pay_type,pay_min_inr,pay_max_inr,start_at,end_at,job_status,under_review,location_exposure,area_name}, employer_name, standby_position, moved_up, can_confirm, confirmed_at, cancel_action, contact_allowed, contact_expires_at, notes[], compensation_status, compensation_inr` | same |
| get_contact | `(p_application_id uuid)` | `phone_e164, whatsapp_url, expires_at, via('window'\|'compensation')` | NOT_FOUND, NOT_ACCEPTED 403, CONTACT_EXPIRED, WORKER_NOT_CONFIRMED, RATE_LIMITED |
| get_job | `(p_job_id uuid, p_area_id int default null)` | 32 keys incl. `job_status, under_review, applications_open, my_application` | JOB_NOT_FOUND 404, ... |
| post_job | `(p_job jsonb, p_client_request_id uuid)` | see S2 | `COMPENSATION_OWED` PT403 with NO hint and no amount |
| edit_job, respond_job_edit, my_compensation | catalogue `spec_only` | none | none |
| get_me | `()` | employer block has `tier, min_lead_minutes, posts_left_today, next_post_reviewed...`; no owed/blocked field | |

### Privacy review of these functions
- Closed world: all S4/S5 results are literal `jsonb_build_object` lists; none returns a phone, photo, seeker uuid, raw cancel/no-show counts or exact coordinates. `list_applicants` and `get_remove_preview` return first name + initial only. The API surface registries (`tests/api/employer_surface.json`, `seeker_surface.json`) mark `cancel_job`, `complete_job`, `mark_attendance`, `employer_mark_compensation_paid`, `confirm_compensation_received`, `waive_compensation`, `confirm_paid`, `dispute_attendance` as "exempt", i.e. there are NO closed-world key-list assertions for the 5a write RPCs yet (`unaccept_worker` and `list_applicants` do have them in `slice4_apply.test.js`).
- No phone in lists: confirmed for `list_applicants`/`my_applications` (`contact_state` / `contact_allowed` instead); the only phone paths are `get_contact` (audited in `app_private.contact_reveals`) and the admin reveals.
- PT404 for invisible rows: correct in `cancel_job`, `unaccept_worker`, `get_remove_preview`, `complete_job`, `mark_attendance`, `list_applicants`, `get_contact`, the three compensation functions (they conflate "not yours" with "wrong state", which is private but makes a retry look like not-found).
- Contact exception B: implemented in `get_contact` (blocks, inactive users, held/removed jobs still revoke; new-employer gate still applies). Not reflected in the lists (L1 below).
- LEAK: `public.compensation_records` has table-wide SELECT for `authenticated` plus policy `comp_select` (own rows). A worker reads `employer_id, application_id, job_id, tier, amount, status` and the EMPLOYER reads `worker_id` (a stable seeker uuid) and `application_id` of everyone they owe. Slice 4 deliberately revoked `applications` SELECT so employers cannot read `seeker_id`; this table re-opens it. 070 row 13 and the surface registries ("exempt, RLS own rows; S5a") expect it. Fix when `my_compensation` lands: revoke the grant, move the 070 expectation, replace the registry entry.
- `jobs` column grants include `cancel_tier`, `completed_at`, `auto_closed`, `version`; acceptable (job-level facts, readable only by visible/applicant/owner).
- Notification payload allow-list (`enqueue_notification`) has no keys for edit data (`start_at`, `field`, `respond_by`); a new migration must extend it (value must be scalar and at most 64 chars).

## 4. Read endpoints the app needs that do not exist

1. `my_compensation` (spec_only in catalogue; ARCHITECTURE: "records where I am worker or employer; amounts and statuses only"). Proposed two role-specific results in one function or two functions:
   - Worker view: `record_id, application_id, job_title, job_start_at, employer_name (display_label), amount_inr, tier, status ('owed' | 'paid_by_employer' | 'received' | 'waived' | 'under_review'; map `flagged_review` and hide `void`), created_at, contact_until (created + `compensation.contact_days`), auto_settles_at (if marked paid), can_contact (the exact gates of `get_contact`, no cap, no reveal), can_settle`. Never employer uuid or phone. Needed because `confirm_compensation_received(p_record_id)` takes a RECORD id and `my_applications` does not return it (it returns only `compensation_status`, `compensation_inr` of the latest record).
   - Employer view: `owed_total_inr, count, items[] {record_id, application_id, worker_name (first name + initial), amount_inr, tier, status, can_mark_paid, can_contact, contact_state}` plus `posting_blocked` (true when any record is `owed` or `employer_marked_paid`) and `flagged_review_count` (not blocking). Powers E15 and E16.
2. `get_me`: add `owed_total_inr`, `owed_count`, `posting_blocked` to the employer block so E16 is checked before the form opens; and give `COMPENSATION_OWED` an amount (`hint` is the pattern used elsewhere, e.g. `slots:5`): the BACKLOG requires the message to name the amount.
3. `get_job_cancel_preview(p_job_id)`: the whole-job counterpart of `get_remove_preview`. Keys: `ok, tier, hours_to_start, confirmed_count, backup_count, pending_count, per_worker_inr, total_inr, cap_inr, percent, emergency_available (claims left of `emergency_claims_per_90d`), will_block_posting, rescue_note`, plus `next_tier_at` so the sheet can update live (UX: "tier line updates live"). Today the app can only call `cancel_job` and learn the tier after the fact. Note the confirmed-worker cancel is currently hidden in the app ("To cancel this job, contact support").
4. `get_edit_preview(p_job_id, p_patch jsonb)` (or `edit_job(..., p_dry_run boolean default false)`): material fields, which accepted workers must re-confirm (count only), blocked reasons (`PAY_REDUCTION`, `LOCATION_MOVE`, `NEEDED_BELOW_CONFIRMED`), version.
5. Applicant list additions for attendance (E12): job header `completed_at, auto_closed, can_complete (end passed and status open/filled), needs_attendance`; item `attendance ('attended'|'no_show'|null)`, `attendance_marked_at`, `can_correct_until` (marked_at + `lifecycle.correction_hours`), `disputed` (worker disputed the no-show; employer should see only a bool), `edit_pending`, `edit_respond_by`. `no_show` workers currently fall under the `closed` filter, not `confirmed`.
6. Worker list additions: bucket `done` (see section 7), per-item `outcome` ('attended' | 'no_show' | 'not_marked' for auto-completed), `compensation_id`, `edit_pending`, `edit_respond_by`, `edit_changes` (from/to for start, end, pay, place name), `can_respond_edit`. Also `contact_allowed`/`contact_expires_at` must honour exception B.
7. Employer standing for workers: `employer_cancels_late` boolean on `employer_profiles` (column-granted, fed by `refresh_employer`) so feed cards, `get_job` and later `get_public_profile` can show "Cancels late" without a reputation grant. This changes the `nearby_jobs` and `get_job` key lists (tests S3 key assertions).
8. Employer "my posts": jobs are read directly. Still absent: pending count per job (known S4 gap), owed flag, "needs attendance" (computable from `end_at`, `status`), `auto_closed` (granted already), `version` (granted already).
9. Founder view (no function today): `admin_list_comp_reviews` (flagged_review records with job, employer, worker label, amount, reason code), `admin_list_auto_settled`, `admin_list_unsettled_employers`, and `admin_resolve_cancel_review(incident_id, outcome)` (upheld -> `owed` and count the incident; waived -> `void`, incident `waived`). Catalogue lists it as S8 but the S5a emergency AC cannot finish without it. `admin_dashboard_counts` and `admin_metrics` have no compensation or review counts.

## 5. Issues found in the existing code that 5a must fix

- L1. Lists ignore exception B. After a cancel or un-accept the application is `job_cancelled`/`released`, so `list_applicants.contact_state` is `none` (`employer_contact_state` only accepts `accepted`/`attended`) and `my_applications.contact_allowed` is false, while `get_contact` would answer with `via: compensation`. The app would hide Call/WhatsApp exactly where the BACKLOG promises it. Fix both helpers to look at `compensation_records` (owed or employer_marked_paid, created + 7 days, block, active, new-employer gate).
- L2. `my_applications` bucket logic: `accepted` on a job whose `end_at` passed but is not yet completed falls into `closed` (it needs a "waiting for the employer" state); attended/no_show/auto-completed rows are all `closed`. D28/S4-Q28 says the Done chip arrives in 5a.
- L3. `employer_mark_compensation_paid`, `confirm_compensation_received`, `waive_compensation`: not idempotent (second call is NOT_FOUND). Return the current status for the owning party instead.
- L4. `compensation_records.created_at` defaults to real `now()`, but exception B and the clock-mocked tests are written around it ("a now() column, not clock" in 020). If auto-settle moves to a created-at anchor, insert `created_at = app_private.clock()` explicitly (cancel_job, unaccept_worker) or the "day 6 / day 7" test depends on wall time. `cron_payment_nudges` also uses `now()`.
- L5. `unaccept_worker`: `p_reason` is validated but never stored, the `emergency` reason has no effect, `worker_unaccepted` carries the amount even when flagged.
- L6. `complete_job` treats a missing `attended` as no-show; reject null as `INVALID_PAYLOAD`. Also duplicates of one application id in the payload are order-dependent.
- L7. Compensation rows stay blocking forever if the worker's account is deleted/banned or never answers and the employer never taps "I paid" (status `void` is in the enum and never written). S7 purge and the auto-settle decision both need this.
- L8. `run_job_lifecycle` after a very late tick sends the +24 h and +48 h reminders and the auto-complete notice in one run. Harmless but noisy for S5b.
- L9. `cancel_job` result has no `ok` key and the TEXT_REJECTED branch is result-style; keep the convention but document it for the app.

## 6. Contradictions: BACKLOG vs DECISIONS vs code

1. Auto-settle anchor. BACKLOG S5a: "worker does not answer for 7 days after the record is created, then a scheduled job auto-settles it". D17/ARCHITECTURE 4.4/UX 2.16/code/test 030: only an `employer_marked_paid` record, 7 days after "I paid". SPEC 13.9 ("lets a non-paying employer clear a compensation block by silence") matches the BACKLOG, the code does not. Founder decision needed: (a) keep code (worker or employer can be stuck forever; add a 30-day founder queue, N-08), or (b) auto-settle `owed` after 7 days from creation (needs `created_at` from the clock, a founder list of auto-settled/unpaid records). Recommendation: keep the code, add the founder queue, and fix the BACKLOG test sentence.
2. Contact exception clock: the BACKLOG says "7 days after creation" (code agrees); BACKLOG's example "a job cancel that passed the window" is covered by 020.
3. "Edit": BACKLOG says a declining worker is released with no penalty; ARCHITECTURE N-13 says a start move of more than 2 h or to a later day counts as a cancel for tier purposes, or edits are locked under 24 h. Without one of them an employer can dodge D15: edit the start to a distant time, every worker declines and is released free, then cancel. Decide before writing `edit_job`.
4. Edit and Backups/Pending: BACKLOG is silent. Proposed: backups and pending applicants get a `job_edited` notice only (no re-confirm), accepted workers re-confirm.
5. BACKLOG "attendance: mark each Confirmed worker Attended or No-show and the job Completed" vs code: one `complete_job` call with the full array; `mark_attendance` exists only for the 48 h correction. UX E12 matches the code ("Complete job" button). Update the BACKLOG wording.
6. "Unused backups released at completion" vs `release_unused_backups` at job start.
7. Employer band: BACKLOG "2 late cancels in 30 days"; counters are 180-day; D17 labels for employers (D17: only "New" and "Low reliability" are worker labels shown to employers) are a different pair than the employer band "Cancels late". Fine, but the 30-day rule needs its own counter.
8. D17/UX: employer "Dispute" button on an owed line ("I do not owe this", sends to admin review, does not block). No function exists. Decide in or out.
9. SPEC 13 / D17 "emergency" on un-accept: UX says the review note applies, code ignores it (L5).
10. Compensation base rounding: BACKLOG "hourly rate x job hours up to 8"; code ceils partial hours first.
11. STATUS.md says the remove-tiers flag is "OFF until slice 5a"; the tests in 030 force it ON, 180 asserts the OFF behaviour (section 8).
12. `confirmed_coming_at` (BACKLOG, list_applicants key) vs column `confirmed_at` (carried over from S4).

## 7. Interaction with slice 4

- `my_applications` buckets today: confirmed, pending, standby, closed (D28/S4-Q28). 5a adds the `done` bucket. Proposed rule: `done` = status `attended` or `no_show`, or `accepted` on a job with `status = 'completed'` (auto-completed, outcome `not_marked`), plus accepted rows whose job ended but is not completed yet get the existing `confirmed` bucket with a flag `awaiting_completion` (or a separate `ended` state) rather than falling to `closed`. `closed` keeps rejected, withdrawn, released, job_cancelled, and anything never booked. This changes: the `counts` object (new `done` key), the 180 pgTAP key assertions, `tests/api/slice4_apply.test.js` MY_KEYS, `get_public_config` nothing, the Dart models and the chip row. UX 2.19: "Done" chip opens after the first completed job; rate/paid actions arrive with S6 (the keys must reserve `can_rate`, `can_confirm_paid` as false until then or omit them).
- `my_applications.compensation_status/inr` already surface the latest record; the worker's "I received it" needs the `record_id` (add `compensation_id`) and the owed card is "pinned at the top of My Jobs" (K15): needs either the `owed` flag in the counts or the separate `my_compensation` call.
- `list_applicants` `closed` filter gets no_show rows; the 4-chip UI must decide where "marked, can correct" workers appear (they are not `confirmed` any more).
- `get_job` for an applicant works in every state (S4 helper admits any applicant), so a cancelled/completed job can show an edit or outcome banner once `my_application` carries it.
- `can_confirm` (Yes, I'm coming) must be false while an edit re-confirm is pending, and the two taps must not be conflated: respond_job_edit(accept) should also set `confirmed_at` (otherwise a new employer's number gate sends the worker back through "Yes"). Note `schedule_application_reminders` currently resets `confirmed_at` unconditionally.
- Flag: see section 9.

## 8. Scheduler tests with the mocked clock (what exists, what is missing)

Mechanism: `app_private.clock()` honours `app.test_now` only when `app_config runtime.env = local` AND GUC `app.env = local`; pgTAP helpers `pg_temp.at(ts)` / `at_clear()`. Cron bodies are plain functions (`run_job_lifecycle`, `auto_settle_compensation`, `cron_*`, `release_unused_backups`), called directly in tests. 060 asserts the 16 cron job names exist (not their schedules).

| Case | Test | Status |
|---|---|---|
| attendance reminder 1 at end +24 h (none at +23h59m) | 050 | covered |
| reminder 2 at end +48 h | 050 | covered |
| auto-complete at end +72 h, not at +71h59m, idempotent | 050 | covered |
| complete one second before +72 h (employer path, not auto) | none | MISSING |
| tick at +80 h (all three events in one run) | none | MISSING |
| comp auto-settle: no at 6d23h, yes at 7d1m after "I paid" | 030 | covered; exact 7d00:00 and the BACKLOG day-6/day-7-after-creation anchor not tested |
| contact exception allowed at created+6d23h59m59s, denied +7d1s, denied after settle | 020 | covered (cancel path); un-accept path not |
| tier boundaries 24h/8h/2h | 030, 180 | covered |
| expiry of a job with nobody confirmed | 050 | covered |
| 12 h edit re-confirm expiry, or before start if sooner | none (function does not exist) | MISSING; plan: tests at 11h59m, 12h, 12h with start in 5 h (expires at start - 0), a late tick, idempotence, backup promoted once |
| cron schedule strings (10 min lifecycle, hourly :27 comp-autosettle) | none | a tick can be 10 min (lifecycle) or 60 min (settle) late; AC wording "written at end +24h" should say "within 10 minutes" |

Scheduler caveats to design for: absolute due times and `<= clock()` (already the pattern), `for update`/status re-check after the job lock (pattern in `run_job_lifecycle`), per-row failure isolation is NOT present (one bad row aborts the whole tick: add per-row exception handling to the new edit-expiry function), cron bodies are not executable by clients (gate 6).

## 9. What flipping `cancel_tiers.remove_tiers_2_3_enabled` requires

Today: config set false by migration 20261127000100 (`value || {'remove_tiers_2_3_enabled': false}`); read by `unaccept_worker` (raises `REMOVAL_UNAVAILABLE`, hint `contact_support`, nothing recorded, only for reasons other than `unconfirmed`) and `get_remove_preview.available`. Also exposed to the app through `get_public_config` (`limits.cancel_tiers`). The money code is already behind it and tested with the flag forced on (030 T8; 180 lines 517 to 531).

Preconditions before the value goes true:
1. App screens: E15 (employer pays), K15 (worker "I received it"), E16 full posting-block screen, owed lines in My Jobs. Without them the first tier 2/3 removal creates an owed record that blocks posting with only the static S2 screen and no way to settle (the app has no call to `employer_mark_compensation_paid` or `confirm_compensation_received` at all).
2. Read endpoints of section 4 (`my_compensation`, posting-block amount, `compensation_id`, exception B in the lists).
3. Emergency handling on un-accept (flag the incident and record `flagged_review`) or remove the `emergency` UI reason; persist the un-accept reason.
4. Exception B after an un-accept tested (020), plus a positive same-day-rescue assertion for un-accept at tier 1 and tier 2.
5. Founder review function and list (otherwise flagged rows never resolve).
6. Migration: new file `UPDATE app_private.app_config SET value = value || '{"remove_tiers_2_3_enabled": true}' WHERE key = 'cancel_tiers'` (or delete the key and the check). Tests to change: 180 (lines 609 to 616 and 486 to 491 in the src part expect `REMOVAL_UNAVAILABLE` by default, and a toggle block at 517 to 531), `tests/api/slice4_apply.test.js` line 286, and keep the toggle in 030 harmless. Regenerate `supabase/tests/database/*.test.sql` from `src/` with `scripts/local/build_pgtap.sh`. Mobile: the `removalUnavailable` branch in `remove_sheet.dart` becomes dead for tier 2/3 but should stay for rollback; the `removeTierOff` string is retired.
7. Docs: UX 2.19.7 "S4 reality" paragraph, STATUS, BACKLOG S4 AC E2.
8. Rollback plan: setting the flag back to false stops NEW tier 2/3 removals; existing records still block posting until settled.

## 10. Remaining backend work, honest estimate

New migration(s) `2026120x_s5a_*` + pgTAP suite `210_employer_lifecycle` (suites 010 to 200 used; 060 hard-codes "exactly 15 public tables" and "authenticated executes exactly the written catalogue functions", both must be updated for any new table or function) + API test `tests/api/slice5a_lifecycle.test.js` + registry flips in both surface JSONs.

| Work item | New / changed | Backend days |
|---|---|---|
| Decisions and BACKLOG corrections (section 6) | docs | 0.5 |
| `my_compensation` (+ employer variant), `get_me` owed fields, `COMPENSATION_OWED` hint, idempotent settle calls, revoke `compensation_records` SELECT, 070 and registry updates | 1 new fn, 4 changed, grants | 1.5 to 2 |
| Exception B in `employer_contact_state` and `my_applications.contact_allowed`; `compensation_id`; `done` bucket and outcome; attendance fields in `list_applicants`; `complete_job` null hardening | 3 changed | 1.5 |
| `get_job_cancel_preview`, `cancel_job` keys, employer band counter and `employer_cancels_late` column (feed/get_job key lists) | 1 new, 3 changed | 1.5 |
| Un-accept: emergency flag, persisted reason, flip the flag, exception B and rescue tests | 1 changed | 1 |
| Founder view: review list, auto-settled list, unsettled employers, `admin_resolve_cancel_review`, dashboard counts, audit entries | 4 new admin fns | 1.5 to 2 |
| `edit_job` (version, material diff, 2 km and pay-reduction guards, `place_centre`, rescreen, content hash, period recompute with seeker advisory locks in sorted order, reminders, audit, notifications), `respond_job_edit`, 12 h expiry cron, `get_edit_preview`, edit log table | 3 new fns, 1 cron, 1 table | 4 to 5 |
| Tests: boundary additions (one second before +72 h, BACKLOG fixtures, +80 h tick, exact 7d), edit suite, API contract tests, concurrency scenarios (edit vs accept, edit vs withdraw, cancel vs decline), CI gate/catalogue/060 updates | | 2.5 to 3 |
| Total | | about 14 to 17 days of single-threaded work, or about 9 to 12 elapsed days with the agent doing function and test drafting in parallel; compared with the BACKLOG's whole-slice estimate of 5 to 8 days, which assumed the compensation half was cheap |

The edit half is about 40 % of the total. It can be cut out as "5a-late" without blocking the rest: everything else (money, completion, Done) can ship in roughly 8 to 10 days.

## 11. Recommended build order

1. Decisions (30 minutes): auto-settle anchor; edit tier-dodge rule; backups and pending on edit; emergency on un-accept; `done` bucket definition; employer band rule; Dispute button in or out. Correct BACKLOG text per section 6.
2. Money read side first: `my_compensation`, `get_me` owed fields, posting-block amount, exception B in lists, `compensation_id`, idempotent settle, grant revoke. This unblocks E15, E16, K15 and is a precondition of the flag.
3. Cancel preview + band: `get_job_cancel_preview`, cancel result, `employer_cancels_late`.
4. Completion read side: `done` bucket, outcome, attendance fields, `complete_job` hardening, scheduler boundary tests.
5. Un-accept completion and the flag flip (needs steps 2 and 4, and the app screens).
6. Founder view and review resolution.
7. Edit suite (`edit_job`, `respond_job_edit`, expiry cron, preview) with its own pgTAP and concurrency tests.
8. API tests, registry flips, 060/070/CI gate updates, full pgTAP run, concurrency quick run, CI gates; docs and catalogue.

## 12. Top risks

1. Edit is entirely unbuilt and is the riskiest body (lock ordering across job and several seeker advisory locks, exclusion-constraint conflicts when periods move, re-confirm reset of `confirmed_at`, new-employer contact gate, a start-time move that lets an employer escape D15). Treat it as its own milestone with the concurrency harness.
2. Flipping the flag without the app screens and read endpoints creates blocked employers and unsettleable workers (no client call exists for "I paid" or "I received it").
3. The compensation lifecycle can deadlock a person: `owed` never auto-settles, `flagged_review` never resolves, `void` is never written; deleted or banned workers leave permanent posting blocks. A founder queue and the decision in section 6 item 1 are required before any real employer is exposed.
4. Privacy regressions: `compensation_records` direct table reads hand employers a stable `worker_id`; new lists must be added to the employer leak scanner (`tests/api/employer_surface.json`) with closed-world key assertions, and the 5a write RPCs flipped from "exempt" to asserted.
5. BACKLOG text contradicts the tested code in at least 8 places (section 6); test-first implementers following the BACKLOG would break green suites.
6. Clock inconsistencies: `created_at` columns use `now()` while rules use `clock()`; any new rule anchored on `created_at` (7-day contact, auto-settle) is untestable at will without a fix (L4).
7. `unaccept_worker` ignores the emergency reason and discards the reason entirely; once tiers 2/3 are live this is a user-facing broken promise ("We will review this").
8. Cron latency: lifecycle 10 min, auto-settle 60 min; AC wording should be tolerant, and one failing row aborts a whole tick (no per-row isolation).
9. This analysis was code-only: the live database state, grants and test pass/fail were not checked; rerun the read-only psql inventory (`select proname from pg_proc ...`, `app_private.rpc_catalogue`, `app_private.ci_gate_violations()`) before building.
