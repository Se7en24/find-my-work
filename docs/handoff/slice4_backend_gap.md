# Slice 4 backend gap analysis (read-only, 2026-12-05)

Source of truth checked: live local DB (functions, grants, policies, config via read-only psql), migrations 20261121 to 20261126, pgTAP sources `supabase/tests/src/*.sqlpart` (suites 010 to 170), `tests/concurrency`, `tests/api`, BACKLOG "Slice 4", DECISIONS D1 to D27, ARCHITECTURE. CI gate 9 (`app_private.ci_gate_violations()`) currently returns zero rows.

## 1. Headline

Most of the S4 write path was pulled into the baseline (slice 0) and is tested. What is missing is the READ side the app needs: `list_applicants`, `my_applications` (both still `spec_only` in `app_private.rpc_catalogue`), application-aware `get_job`/visibility, `activity_days` on S4 actions, plus a handful of boundary tests. Several BACKLOG ACs are stale versus ARCHITECTURE/code (section 5).

There is NO separate worker-cancel RPC. "Cancel my booking" is `withdraw_application` on an `accepted` row (status becomes `withdrawn` with `cancel_kind`; there is no status `cancelled` for a worker cancel).

## 2. Acceptance criteria status (31 criteria)

Legend: BT = already built and tested; PARTLY; MISSING; CONTRA = built, but differently from the BACKLOG text; N/A = explicitly later slice.

### Apply
| # | AC | Status | Evidence / gap |
|---|---|---|---|
| A1 | Apply creates one Pending; second impossible | BT | `apply_to_job` (unique constraint + `ALREADY_APPLIED`); 120 (apply, ALREADY_APPLIED), 010, concurrency T2 |
| A2 | Withdraw pending leaves employer list, no penalty, can re-apply | PARTLY | `withdraw_application`; 120 (withdraw, re-apply, apply_count 2), 040 (APPLY_LIMIT after 3). "Leaves the employer list" cannot be proven: `list_applicants` does not exist |
| A3 | Start passed, Apply disabled | BT | `JOB_STARTED` PT409; 120. NOTE G31/D26 says S4 uses the 30-minute rule; code only checks `start_at <= clock()` (see risks) |
| A4 | Employer sees first name+initial, band, rating, completed count; no phone/photo/raw counts | MISSING | no function. Data exists in `reputation` (no client grant) and `profiles.display_name` (own-row only). No "first name + initial" or band helper exists anywhere |

### Accept and backups (D9)
| # | AC | Status | Evidence / gap |
|---|---|---|---|
| B1 | N=2,B=1, three accepts: 2 Confirmed, 1 Backup, Filled; 4th rejected; rest stay Pending/rejectable | BT | `decide_application`; 010 scenario A (JOB_FULL on 4th, counters `filled:2/2:1/1`), 120 (reject) |
| B2 | Concurrent accepts exact capacity; overlapping jobs one wins SEEKER_UNAVAILABLE; advisory lock; no raw errors | BT | per-seeker `pg_advisory_xact_lock` + exclusion constraint; harness T1, T2, T5, T6 (`tests/concurrency`, 21 stored runs, STATUS: clean, 0 deadlocks); pgTAP 010 T6, 030 T9. Not a pgTAP test; "retry on deadlock" is not implemented (lock order job-then-seeker makes it unnecessary; T6 shows 0 deadlocks) |
| B3 | Backups ordered by acceptance, see no contact, show "Standby" in My jobs | PARTLY | order (`next_backup_at`, 010 C) and no contact (020 T7) tested. "Standby in My jobs" needs `my_applications` |
| B4 | Confirmed worker cancels: first backup promoted in same txn; no backup reopens; skip double-booked | BT | `promote_next_backup`; 010 A, B, C |
| B5 | Backups off => B=0, accept over capacity blocked | PARTLY | B=0 stored at post (080 T-D17d). The `JOB_FULL` branch is shared, but accept-over-N with B=0 is not asserted anywhere (010 only has B=1 full). "Turn off after posting" is `edit_job` (S5a) |
| B6 | Held/removed job: accept and contact fail | BT | `JOB_UNDER_REVIEW` (080, held); contact (020 hold). `removed` not separately asserted (same `<> 'clear'` test) |

### Worker cancel (D6)
| # | AC | Status | Evidence / gap |
|---|---|---|---|
| C1 | Cancel: early (>=24h)/late kind stored permanently, employer notified, contact revoked at once | BT (CONTRA on names) | `withdraw_application` (accepted branch); 040 boundary at exactly 24h00m = early; 020 withdraw denies both sides; notification `application_withdrawn`. Status is `withdrawn` not "cancelled". Extra rule not in BACKLOG: withdrawing within `free_withdraw_hours` = 2 h of acceptance/promotion is free (no kind, no event) (N-11) |
| C2 | Re-apply after confirmed cancel succeeds; second cancel recorded again | CONTRA | Code: re-apply raises `ALREADY_WITHDRAWN` PT409 and a second cancel is `INVALID_STATE` (ARCHITECTURE D-2, T-D2; tested 040). BACKLOG text is stale, see section 5 |
| C3 | First cancel in rolling 30 days excused; boundary day 29 and day 31 | PARTLY | `record_reliability_event` (advisory lock); 040 tests excused then non-excused only 2 days apart. No day-29 / day-31 boundary test |
| C4 | Account deletion inside 24h = late cancel | N/A | S7 per the AC itself |

### "Yes, I'm coming" (D17)
| # | AC | Status | Evidence / gap |
|---|---|---|---|
| D1 | Booking card shows Yes + Cancel for Confirmed, neither for Backup; promoted backup sees both | MISSING | no data source: needs `my_applications` fields (`can_confirm`, `can_cancel`, `confirmed_at`) |
| D2 | New employer, unconfirmed worker: every contact call returns not-found, every list/detail has no phone, card says "Waiting for X" | PARTLY | `get_contact` returns `WORKER_NOT_CONFIRMED` PT403 (020), NOT not-found, by design so the card can say "Waiting". No list exists yet, so "no phone anywhere in lists" is untestable; `list_applicants` must return a server-side `contact_state` |
| D3 | `confirm_attendance` sets once, second tap no-op, employer then gets number + audit row | BT (minor gap) | `confirm_attendance` (`coalesce(confirmed_at, now)`); 020 C-02; reveal row in `app_private.contact_reveals`. Second-tap no-op is not asserted. Column is `confirmed_at` (BACKLOG says `confirmed_coming_at`) |
| D4 | Trusted employer gets number at acceptance without tap | BT | 020 T7 trusted |
| D5 | Worker sees employer contact from acceptance | BT | 020 C-02 |
| D6 | After cancel/un-accept following Yes, employer denied | BT | 020 sp_wd, sp_un |
| D7 | Nothing in S4 waits for "Still coming?" | BT | trivially true (note: the S5b crons `cron_confirm_requests`, `cron_reminders`, `cron_unconfirmed_flags` already exist in baseline) |

### Un-accept (D17)
| # | AC | Status | Evidence / gap |
|---|---|---|---|
| E1 | Un-accept any time before start: no reliability event, contact revoked, employer record with hours + tier, promote backup; boundaries at 24h/8h/2h exact | PARTLY | `unaccept_worker`; 030 T8 tests 30h/12h/5h/1h, no-event, promotion, preferred backup. Exact 24:00:00 / 8:00:00 / 2:00:00 are tested only for `cancel_job` (030 b7 to b9, same `cancel_tier()`), not for un-accept |
| E2 | Tier 2/3: S4 only records tier; compensation is S5a | CONTRA (built ahead) | code already inserts `compensation_records` (config `cancel_tiers.unaccept_compensation = true`) and starts rescue; tested 030 T8 (200, 300 cap). Harmless but the S4/S5a boundary in BACKLOG is out of date |
| E3 | Swap of unconfirmed worker: Standby behind backups, no event/compensation/employer count; no backup => not offered | BT (CONTRA on count) | 030 sw1 to sw5 (also `PROMPT_NOT_DELIVERED`, `NO_BACKUP_AVAILABLE`). Code writes an employer incident for a tier-3 swap (N-14), contradicting "no employer-record count" |

### Contact window (D8)
| # | AC | Status | Evidence / gap |
|---|---|---|---|
| F1 | 48h window, boundary 47:59:59 and 48:00:01 | BT | 020 (also exact 48:00:00 allowed) |
| F2 | Pending, Rejected, Standby, Withdrawn never get phone | PARTLY | 020 covers pending, backup, withdrawn (both sides). Rejected not asserted. "RLS test" n/a: phone lives in `auth.users`, only reachable via `get_contact` |
| F3 | Denial after job cancel/worker cancel/un-accept; blocked/suspended/inactive fixtures | BT (minor gap) | 020: cancel, withdraw, un-accept, block (both directions), suspended worker, hold. Suspended EMPLOYER direction not asserted (same `is_active_user(v_other)` code path) |
| F4 | Each reveal audited; distinct-seekers daily cap; alert when reveals greatly exceed attended | PARTLY | row in `contact_reveals` (not `audit_log`) and cap tested (020 N-04, 15/16th distinct). Cap windows use `now()`, not `clock()`. The "alert" does not exist; the harvest-signature view is S8 |
| F5 | Exact address only via contact-gated function, to Confirmed workers until end+6h; boundaries | BT | `get_job_location(application_id)`; 110 (5:59:59 ok, 6h denied, block, withdraw), 140 C16. Returns `address_hint` (no separate address_text), real business name, exact lat/lng |
| F6 | Main action writes `activity_days` (M10) | MISSING | `touch_activity` is called only by `nearby_jobs` and `post_job`. Not called by apply, decide, withdraw, list_applicants, my_applications |

### Approximate location
| # | AC | Status | Evidence / gap |
|---|---|---|---|
| G1 | Non-accepted user never gets exact coordinates in any list/detail; scanned | PARTLY | scanner and S3-40 to S3-49 cover `nearby_jobs` and `get_job` (170, `tests/api/slice3_feed.test.js`, `seeker_surface.json`). `apply_to_job`, `get_contact`, `get_job_location` are registry-listed (denials scanned; `apply_to_job` still "exempt"). New RPCs must be added |

### "Tests required" line
T1 to T6 and T14: built (harness + 050/110). Promotion-order test: built (010). Un-onboarded denial: built for all existing RPCs (060 H-04). RLS positive/negative for new tables/functions: no new tables needed; the three new functions need entries in 060 H-04, 070-style probes and the surface registry.

### Tally (31 ACs)
- ALREADY BUILT AND TESTED (incl. minor gaps noted): **16** (A1, A3, B1, B2, B4, B6, C1, D3, D4, D5, D6, D7, E3, F1, F3, F5)
- BUILT BUT DIFFERENT FROM BACKLOG TEXT (CONTRA): **2** (C2, E2); plus deviations inside C1 and E3
- PARTLY: **9** (A2, B3, B5, C3, D2, E1, F2, F4, G1)
- MISSING: **3** (A4, D1, F6)
- N/A, later slice: **1** (C4)
- BUILT BUT NOT TESTED as a whole function: none. Sub-behaviours untested: un-accept exact boundaries, excuse day 29/31, B=0 accept, second confirm tap, rejected contact, suspended employer.

## 3. Current RPC contracts (live DB; all SECURITY DEFINER, search_path pinned, execute only via catalogue)

Common: every function starts with `assert_onboarded(uid)` (PT412 `ONBOARDING_REQUIRED`/`CONSENT_OUTDATED`, PT403 `ACCOUNT_INACTIVE`). Errors are stable codes via PTnnn.

| Function | Signature | Success keys | Errors (code, PT) |
|---|---|---|---|
| apply_to_job | `(p_job_id uuid, p_message text default null)` | `ok, application_id, standby_only`. Alt non-exception reject: `{ok:false, code:'MESSAGE_REJECTED'}` (note: result-style error, unlike all others) | RATE_LIMITED 429, SEEKER_PROFILE_REQUIRED 412, JOB_NOT_FOUND 404 (missing, held/removed, inactive employer, blocked), OWN_JOB 403, JOB_STARTED/JOB_FULL/JOB_NOT_OPEN 409, APPLICATIONS_PAUSED/RESTRICTED_SHORT_NOTICE/RESTRICTED_ONE_BOOKING 403, TOO_MANY_PENDING 429, ALREADY_APPLIED/ALREADY_WITHDRAWN/APPLY_LIMIT 409 |
| withdraw_application (also worker cancel) | `(p_application_id uuid)` | `application_id, status('withdrawn'), cancel_kind(null\|early\|late), free, excused, backup_promoted` | NOT_FOUND 404, INVALID_STATE 409 (rejected, already withdrawn, started, released, job_cancelled) |
| decide_application | `(p_application_id uuid, p_decision text 'accept'\|'reject')` | `application_id, outcome(confirmed\|backup\|rejected), job_id, job_status, confirmed_count, spots_left, backup_spots_left` | INVALID_DECISION 422, NOT_FOUND 404 (also other employer, blocked), INVALID_STATE 409, JOB_UNDER_REVIEW 403, JOB_NOT_OPEN/JOB_STARTED/JOB_FULL 409, SEEKER_UNAVAILABLE 409 (inactive, D13 block, overlap) |
| unaccept_worker | `(p_application_id uuid, p_reason text, p_preferred_backup uuid default null)`; reasons: unconfirmed, found_other_worker, schedule_change, worker_concern, other | `released_application_id, worker_status(released\|backup), promoted_application_id, tier, compensation_inr` | INVALID_REASON 422, NOT_FOUND 404, INVALID_STATE, PROMPT_NOT_DELIVERED, NO_BACKUP_AVAILABLE 409 |
| confirm_attendance | `(p_application_id uuid)` | `application_id, confirmed:true` | NOT_FOUND 404 (not own / not accepted / job closed or held), JOB_STARTED 409 |
| get_contact | `(p_application_id uuid)` | `phone_e164, whatsapp_url, expires_at, via('window'\|'compensation')` | NOT_FOUND 404 (non-party, blocked), NOT_ACCEPTED 403 (pending, backup, withdrawn, rejected, released, counterpart inactive, comp expired), CONTACT_EXPIRED 403, WORKER_NOT_CONFIRMED 403, RATE_LIMITED 429 |
| get_job_location | `(p_application_id uuid)` (worker only) | `lat, lng, address_hint, employer_name` | NOT_ACCEPTED 403 for every denial (including not own application) |
| get_job | `(p_job_id uuid, p_area_id int default null)` | job detail, published point only, no application state | JOB_NOT_FOUND 404 |
| nearby_jobs | 15-arg feed | S3, closed-world, tested | |
| cancel_job (employer) | `(p_job_id, p_reason_code, p_note default null)` | `status, tier, compensation_per_worker_inr, under_review` | exists, S5a-scope, tested 030 |

Does NOT exist yet (catalogue `spec_only`): `list_applicants`, `my_applications`, `list_my_contact_reveals`. There is no `get_applicant`/`get_application`. Existing employer-side list is direct table read of `jobs` (My Posts, S2).

### Privacy review of the existing functions
- Closed-world keys: results are literal `jsonb_build_object` lists, no row dumps. None leaks phone/photo/raw counts. No closed-world key-list ASSERTIONS exist in tests yet for apply/decide/withdraw/unaccept/confirm/get_contact (the S3 harness marks them "exempt"/"scanned denial only"); add them.
- `decide_application` returns the job's own counters to its owner only: fine.
- PT404 for invisible rows: apply (hidden/held/removed/blocked/inactive employer), decide/unaccept (not your job, blocked seeker), withdraw, confirm_attendance, get_contact (non-party/blocked) are correct. Weakness: `apply_to_job` reveals job states (`JOB_NOT_OPEN`, `JOB_FULL`, `JOB_STARTED`) to any signed-in seeker who knows a job uuid for a clear job (visibility is `moderation_status='clear'` only). Low risk (uuid unguessable) and consistent with the feed rule.
- `get_contact` uses 403 NOT_ACCEPTED (not 404) for every non-contact application state: the caller is already a party, so no existence leak. BACKLOG wording "not-found style" is satisfied in spirit.
- Direct table exposure (RISK): `applications` has column-level SELECT for `authenticated` and a policy letting the owning employer read every row of their jobs. Columns granted include `seeker_id, message, cancel_kind, apply_count, decision_reason, confirmed_at, unconfirmed_flagged_at, disputed_at, attendance_marked_at, paid_confirmed_at`. Employer can therefore see per-application `cancel_kind` and `apply_count` (and the stable `seeker_id`) without `list_applicants`, which sits awkwardly with "no raw cancel counts" (M-07/E-07). Mobile and admin-web do not read `applications` directly (grep). Recommend: when `list_applicants`/`my_applications` land, revoke client SELECT on `applications` columns `cancel_kind, apply_count, decision_reason, disputed_at, unconfirmed_flagged_at, attendance_marked_at, paid_confirmed_at, seeker_id` (or all of table SELECT), update 070 matrix expectations, and add a test. Employers cannot read `reputation`, `profiles` or `seeker_profiles` of others (verified: no grants or own-row policies).
- `jobs_select` lets any applicant (including rejected/withdrawn) read the job row directly (published point only, no exact location). Acceptable.

## 4. List endpoints the app needs

1. `list_applicants` (employer) - MISSING. Proposed: `list_applicants(p_job_id uuid, p_status text default null, p_after_id uuid default null, p_limit int default 30)`; owner-only else PT404 `NOT_FOUND`; blocked seekers excluded. Row keys (closed world): `application_id, status (pending|accepted|backup|rejected|withdrawn|released), applied_at, message, display_name (first name + initial for pending/rejected/backup; ARCHITECTURE 3.7 says full name only after acceptance: needs a one-line decision), area_name, skills, languages, reliability_band ('new'|'good'|'low'), rating_avg (null when none), rating_count, jobs_attended, backup_position, confirmed (bool), contact_state ('none'|'waiting_worker_confirm'|'available'|'expired'), unconfirmed_flagged (bool, drives the swap button), can_unaccept`. Never: phone, photo_path, early/late/no-show counts, seeker_id. `contact_state` is computed server-side with the same gates as `get_contact` so the UI never calls it blindly. Must call `touch_activity('employer')`.
   Band mapping to build (nothing exists): `new` if `scored_events < 3`; `low` if `reliability < 0.60` (states warning/restricted/paused); else `good`. Data in `public.reputation` (jobs_attended, rating_sum, rating_count, scored_events, reliability, reliability_state); no client grant, so the function must be DEFINER.
2. `my_applications` (worker) - MISSING. Proposed: `my_applications(p_bucket text default null, p_after ... , p_limit int default 30)`; keys: `application_id, job_id, bucket, status, job (title, category_slug, pay_type, pay_min_inr, pay_max_inr, start_at, end_at, area_name, location_exposure), employer_name (display_label; real name only when accepted/attended), backup_position, can_confirm, confirmed_at, can_cancel, cancel_preview ('free'|'early'|'late'), can_get_contact, contact_expires_at, compensation (status, amount) if any, decided_at, applied_at`. Needed because `withdraw_application` has no preview and the app cannot work out free/early/late or Standby position from table reads.
   Buckets: BACKLOG/user list is Pending, Confirmed, Standby, Rejected, Withdrawn; UX_FLOWS K08 says Pending, Confirmed, Standby, Done, Closed; ARCHITECTURE 2.3 says Pending, Accepted(+Standby chip), Completed, Rejected, Cancelled/Withdrawn. Needs ONE decision before building. Statuses to place: `withdrawn`, `released` (un-accepted by employer), `job_cancelled`, `attended`, `no_show`.
3. Employer "my posts" list: exists via direct jobs read (S2). Pending-applicant counts per job are not available anywhere (jobs has only `confirmed_count`, `backup_filled`); fold `pending_count` into `list_applicants` header or add to a tiny helper.
4. `get_job` must gain the caller's application (`my_application: {application_id, status}` or null) and `app_private.job_visible_to_seeker` must also admit "caller has an application on the job" (BACKLOG S3 handoff; NOT done: current function has no such clause, so an accepted worker opening a Filled/started job gets JOB_NOT_FOUND). Alternative: `my_applications` supplies the job summary and only the detail screen needs `get_job`.
5. `list_my_contact_reveals` - MISSING; promised in ARCHITECTURE/SECURITY_REVIEW (C-02), not required by an S4 AC. Recommend building last or deferring.

## 5. BACKLOG vs DECISIONS/code contradictions to fix in docs (or decide)

1. C2: "re-applies after a confirmed cancel succeeds" vs ARCHITECTURE D-2/T-D2 and tests 040: `ALREADY_WITHDRAWN`. Keep the code (a cancel stays un-launderable). Edit BACKLOG. Same for "second cancel recorded again" (code: INVALID_STATE).
2. Status wording "cancelled" vs actual `withdrawn` + `cancel_kind` (and `released`, `job_cancelled` for other causes).
3. Free withdrawal within 2h of acceptance (config `free_withdraw_hours`, N-11): not in BACKLOG ACs; add.
4. E2: un-accept tier 2/3 compensation, rescue and employer incidents are already built and tested (S5a work done early); the S4/S5a split in the text is obsolete.
5. E3: BACKLOG "no employer-record count" for swap vs code writing a tier-3 incident (N-14, deliberate anti-abuse). Decide; default keep code, update text.
6. D2: BACKLOG "not-found" for new-employer gate vs code `WORKER_NOT_CONFIRMED` (needed for the "Waiting for X" card).
7. G31/D26: "S4 uses the same 30-minute rule" is not implemented in `apply_to_job` or `decide_application` (feed hides jobs starting in <30 min, but apply/accept allow up to `start_at`). A job can be applied to and accepted while no longer in the feed. Decide: add `min_minutes_before_start` check (default per G31) or accept the gap.
8. A4 / D22: "first name plus initial" for pending vs ARCHITECTURE "full name after acceptance". Name formatting must come from `profiles.display_name` (free text, no first/last split): needs a deterministic splitter and a fallback test.
9. F4: "alerts when reveals greatly exceed attended slots" has no mechanism in S4 (S8 harvest-signature view); mark as S8.
10. D3: BACKLOG column `confirmed_coming_at` vs real `confirmed_at`.
11. `app_private.contact_reveals` (not `audit_log`) is the reveal audit store; the contact reveal cap uses real `now()` not `clock()`.
12. G30 "Verified" tag still undecided (D26: "decide at the finish gate or in slice 4"); affects `list_applicants`/`my_applications`? Only employer side display; not a backend blocker.
13. `apply_to_job` MESSAGE_REJECTED is returned as `{ok:false}` data, not a PT error; the client must handle both. Consider aligning (TEXT_REJECTED in `cancel_job` has the same style, so it is a project convention).

## 6. Remaining backend work (honest estimate)

New migration `20261127...` (suggested numbering) + pgTAP suite `180_apply_s4` (suite numbers 010 to 170 are used) + API test file.

New functions (3): `list_applicants`, `my_applications`, optionally `list_my_contact_reveals`; plus helper `app_private.applicant_display_name(text)` and `app_private.reliability_band(...)`.
Changes to existing (5): `get_job` (+`my_application`), `job_visible_to_seeker` (application clause; touches the feed, so re-run 170), `apply_to_job`/`decide_application`/`withdraw_application`/`unaccept_worker` (+`touch_activity`; optional 30-min rule), column grant tightening on `applications`, catalogue rows flipped to `written` + `grant_rpc_catalogue()`.
New/extended tests:
- 180: list_applicants (owner only, PT404 for others, masking, band thresholds at 2/3 events and 0.60, rating "New", no phone/photo/seeker_id/raw counts, contact_state in all 4 states, blocked excluded, paging, `activity_days`), my_applications (buckets, Standby position, can_confirm/can_cancel per status, cancel_preview at 24h/free window, compensation, hidden jobs still listed), get_job application-aware (accepted worker on filled/started job).
- Extend 010/020/030/040/060/070: B=0 accept; second confirm tap no-op; rejected contact; suspended employer; un-accept exact 24h/8h/2h; excuse day 29/31; 060 H-04 list + catalogue; 070 applications column probes.
- API: `tests/api/slice4_apply.test.js`, flip `apply_to_job`, `decide_application`, `confirm_attendance`, `withdraw_application`, `unaccept_worker`, `get_contact`, `get_job_location` registry entries, add `my_applications` (seeker surface) and a NEW employer-surface scan (sentinel phone, photo path, raw counts, exact coordinates) for `list_applicants`/`decide_application`. The scanner (`tests/api/lib/leak_scan.js`) is seeker-oriented; budget for adapting it.
- Concurrency: harness already covers; rerun without `--tolerate-backup-at` (README still describes DEFECT-A; `next_backup_at` appears to fix it) and add `list_applicants` as a read during T6.

Effort: about 4 to 6 backend days (functions 1.5 to 2, tests 2 to 3, docs/catalogue/leak harness 1), compared with the BACKLOG slice estimate of 13 to 22 days, the rest being app screens. Biggest uncertainty: the buckets decision and the employer leak scanner.

## 7. Recommended build order
1. Decisions first (5 minutes each): bucket list, name rule (first+initial vs full after accept), 30-minute rule, swap/tier-3 count, doc fixes in section 5.
2. Migration part 1: helpers (`applicant_display_name`, `reliability_band`), `list_applicants` + suite 180 sections (this unblocks the employer screens and the A4/D2/F6 ACs).
3. `my_applications` + `get_job`/visibility change + feed regression (170, API slice3 tests).
4. `touch_activity` in the five actions; optional 30-minute check.
5. Column-grant tightening on `applications` + 070/API probes (do after step 2/3 so nothing reads the table).
6. Missing boundary tests in existing suites (cheap, can run in parallel with 2 to 3).
7. API tests and the employer leak scan; update `seeker_surface.json`; run full gates (pgTAP all suites, API, concurrency full, CI gates).
8. `list_my_contact_reveals` last or defer to S7.

## 8. Top risks
1. READ-side missing: `list_applicants` and `my_applications` are the whole S4 app surface; none of the app screens can be real until they land. They carry the privacy-critical rules (masking, band, no counts).
2. Direct `applications` column grants let an employer read `cancel_kind`, `apply_count`, `seeker_id` today; fix with the lists.
3. BACKLOG text contradicts tested code in at least 6 places (re-apply, statuses, un-accept compensation, swap count, WORKER_NOT_CONFIRMED, 30-minute rule); building to the BACKLOG text would break green tests. Treat ARCHITECTURE + tests as authority and update BACKLOG.
4. Application-aware visibility is not done: an accepted/backup worker cannot open `get_job` once the job is filled or started, and a backup's job on a filled-full list disappears.
5. `activity_days` (M10) absent for S4 actions; trivial but easy to forget.
6. Name derivation from free-text `display_name` is unspecified; a bad splitter could leak a full name or break on single-word names.
7. Concurrency evidence is Node harness, not pgTAP; README still mentions an old DEFECT-A and the `--tolerate-backup-at` flag; confirm a full untolerated run before sign-off.
8. Employer leak scanner does not exist (S3 scanner is seeker-only).
