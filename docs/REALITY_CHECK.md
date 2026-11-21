# Reality Check: Stage 1 Plan (Kottayam Pilot)

Reviewer: skeptical gatekeeper. Date: 2026-11-21.
Documents reviewed in full: PRODUCT_SPEC.md (126 lines), BACKLOG.md (206), UX_FLOWS.md (581), ARCHITECTURE.md (1907), DECISIONS.md (29). DECISIONS.md is treated as authoritative where it conflicts.
Method: read-only document review plus cross-checking of constraints and function bodies in the unexecuted SQL. Nothing was run. No app code exists, so there is no screenshot or runtime evidence to cite, and none is claimed.
External facts (store rules, TRAI/DLT, DPDP, labour law) come from general knowledge, not from fetched sources. Each is marked "verify". Do not treat them as legal advice.

---

## 1. Verdict

**NEEDS WORK. Do not start slice coding yet.**

| Dimension | Grade | Why |
|---|---|---|
| Backend design depth (ARCHITECTURE.md) | B | Strong on RLS, atomicity and abuse. Not executed, with at least one definite build-breaking bug (E-02) and one product-logic flaw that defeats D9 (E-01). |
| Plan integrity (the five docs together) | C | Three of the four older docs predate D3, D5, D6, D8 and D9 and contradict them. The backlog does not implement D3, D6 or D9 at all. |
| Slice sizing and ordering | C | No estimates anywhere. S1, S3 and S5 hide large setup work. S6 and S4 reference later slices. |
| Acceptance criteria | C+ | Good in S1 to S4 and S7. Missing or untestable for D3, D6, D9, metrics, and several store and legal items. |
| Launch readiness (non-code) | D+ | The long poles (legal entity, DLT, store accounts, lawyer, app name, iOS build path) are either last in the checklist or absent. |
| Scope vs a solo founder with AI agents | C- | Design is sized for a team: admin SPA with roles, 20+ cron/edge components, 15 concurrency tests, dark theme, saved searches, share deep links, offline write queue. |

The technical core (Postgres as the application, RPC-only writes, job-row lock, exclusion constraint, contact reveal via `get_contact`) is sound and worth keeping. The problem is the plan around it, which can still be fixed in about a week of document work.

Realistic expectation: one more full revision cycle of the docs, then at least two revision cycles of the code before a public pilot. The first code slices will surface the E-class defects below.

---

## 2. Findings

Severity scale: **BLOCKER** (stops coding or launch), **HIGH** (causes rework or a broken core flow), **MEDIUM** (ambiguity or risk, fix before the affected slice), **LOW** (tidy).

### A. Contradictions between documents

**C-01 | HIGH | D5 (English only) not propagated**
Docs: DECISIONS D5. SPEC F6 and the §5.1 heading. BACKLOG header ("Malayalam/English string files"), S1 Goal and last AC ("toggle language... Malayalam and English"), S5 last AC ("Malayalam or English per user language"), S7 AC ("both languages"), DoD #6 (native Malayalam review, Malayalam script length), launch checklist ("English + Malayalam summary", "screenshots in both languages"). UX conventions line ("every key in ml and en"), S01 language-pick screen, §3.1 step 1, §4.2 (Malayalam reading level, native review), all of §5.1 and §5.2 (fonts, line height, golden tests in Malayalam), §5.3, §6 Q2. ARCHITECTURE is already aligned (`profiles.locale check in ('en')`).
Problem: an agent following BACKLOG will build a language switcher, bundle Noto Sans Malayalam, and write Malayalam goldens. This is exactly the work D5 removed.
Correction: edit the five places above to "English only, strings in ARB files, no language switcher, no S01". Move §5.1 and §5.2 of UX_FLOWS and DoD #6 into a `DEFERRED_MALAYALAM.md`. Keep ARB and `intl` from day one, which is cheap.
Caveat (see L-05): the DPDP notice rules may still require a Malayalam rendering of the privacy notice, which is a static document, not app UI.

**C-02 | HIGH | D9 backups not in SPEC, BACKLOG or UX, and UX contradicts it**
Docs: DECISIONS D9. SPEC F19. BACKLOG S4. UX §2.10, §6 Q10.
- SPEC F19 and S4 AC ("headcount 2, accepts 2, status Filled atomically; a concurrent third accept fails") describe the pre-D9 world. Under D9 the third accept becomes a Backup.
- UX Q10 says to "Defer [backups] to Stage 1.5 unless no-show rate above 25%". D9 overrides this.
- UX §2.10 says that when filled, the other applicants are auto-rejected after a confirmation. Under D9 those are exactly the pool of future backups.
- D9 item 8 says "Built in slice 4", but items 3 to 5 need push (S5), the day-before cron (S5) and reliability credit (S6). The backlog slice order cannot satisfy that.
Correction: add D9 acceptance criteria to S4 (database only: placement, race safety, promotion on cancel, tests T1 to T6). Move item 4 (Still coming? prompt and swap) to S5, and item 5 (credit) to S6. Rewrite UX §2.10 and Q10. Replace "auto-reject the rest" with "remaining applicants stay Pending until the job completes, or the employer rejects them".

**C-03 | HIGH | D6 (worker cancels after acceptance) has no acceptance criteria anywhere**
Docs: DECISIONS D6. BACKLOG S4, S5, S6. UX §3.7, §6 Q4. ARCH §2.2 and §3.9.
- No slice has a story or AC for "Cancel my attendance" (arch `withdraw_application` handles it).
- UX Q4 sets the late/early split at 12 hours. D6 and ARCH say 24 hours.
- S6 reliability is `attended / (attended + no-shows)`, which ignores cancellations, so D6 and D7 are not implemented.
Correction: add to S4: "Given an Accepted worker, when they cancel, then the spot reopens or a backup is promoted, the cancel is recorded `early` if 24 h or more before start and `late` if under, and the employer is told." Fix UX Q4 to 24 h. Fix S6 (C-04).

**C-04 | HIGH | Reliability formula and display rule differ in three places**
Docs: BACKLOG S6 AC and decision 7. ARCH §3.9. UX §2.10 and §6 Q17. D7.
- S6: `attended / (attended + no-shows)`, shown after "3 jobs".
- ARCH: Bayesian `(good+4)/(good+penalty+5)` with weights, "New" until 3 scored events (which include cancels).
- UX shows "Reliable 96%". UX Q17 shows stars only after 3 ratings. S6 shows average and count for any rating.
- The band labels ("Reliable", "Some cancellations") have no thresholds anywhere ("a client string and threshold concern").
Correction: S6 adopts the ARCH formula verbatim, with the weights in `app_config`. Pick one display rule (suggest: "New" until 3 scored events, ratings shown from the first rating with the count visible). Write the band thresholds into S6 AC. Keep the golden fixture table (T11) as the acceptance test.

**C-05 | HIGH | D3 "I was paid" and D7 "completed and paid" are not implemented in SPEC, BACKLOG or UX**
Docs: DECISIONS D3, D7. SPEC §4, F21, F23. BACKLOG S5, S6. UX §2.11. ARCH `confirm_paid`, `paid_prompt`, `submit_rating`.
- D3 and ARCH have the worker tap "I was paid". No screen, story or AC exists for it.
- D7 says rating happens "after a completed **and paid** job". ARCH `submit_rating` requires `completed` and `attended`, not paid. These are different products. If rating waits for the paid tap, workers who never tap block all ratings. If it does not, D7's wording is wrong.
Correction: founder decides (recommend: rating is allowed after completion regardless of paid, and "paid" is only a trust signal, as in ARCH). Then update D7's wording, and add to S5/S6: the paid prompt screen, a reminder at +3 days (ARCH Q15), and the employer-facing "paid confirmed x of y" display (or cut that display for the pilot).

**C-06 | MEDIUM | Contact visibility window has five definitions**
Docs: D8. UX §4.6, §6 Q5. ARCH §3.6, §3.9, §6.4. BACKLOG S4.
- D8: "48 hours after the job".
- UX §4.6: "job day plus 48 hours after completion".
- UX Q5: "48 hours after job end date".
- ARCH `get_contact`: `end_at + 48h`.
- ARCH §6.4: "reveals auto-stop after the job ends plus 14 days".
- S4 has no expiry AC at all.
Correction: one definition, `job.end_at + 48 hours` (matches the function). Delete the 14-day sentence. Add an S4 AC with boundary tests at 47h59m and 48h01m, plus revocation on cancel, block and cancel-attendance. Note the consequence for D3: a worker who is not paid loses the employer's number 48 hours after the job, so the "unpaid" resolution path is the report flow only. State that on the paid prompt.

**C-07 | MEDIUM | Four different "when can attendance be marked and the job completed"**
Docs: ARCH `complete_job`, `run_job_lifecycle`. UX §2.11. BACKLOG S5 and decision 12.
- ARCH allows `complete_job` from `start_at`. UX says from end time. S5 says "the day after the job ends".
- BACKLOG decision 12 allows completing until 7 days after. ARCH auto-completes at end plus 72 h.
- ARCH has a 48 h correction window (`mark_attendance`). S5 does not mention it.
Correction: choose: allowed from `end_at`, nudged at end plus 2 h and end plus 24 h, auto-closed at end plus 72 h, correctable for 48 h. Put it in S5 AC.

**C-08 | MEDIUM | Rating window: 14 days (S6) vs 7 days (ARCH, SPEC F25)**
S6 says "within 14 days". ARCH sets the window to close at `visible_at = completed_at + 7 days`. Correction: 7 days, matching SPEC F25 and ARCH.

**C-09 | MEDIUM | OTP resend timing and attempt limits cannot be built as written**
Docs: BACKLOG S1 AC. UX §2.1, §3.7. ARCH §6.1.
- UX and S1: resend after 30 s. ARCH hook limit: 1 per 60 s. Between 30 and 60 s the user taps resend and gets a hook error.
- S1 AC "max 5 attempts/hour/number" and UX "too many attempts: lock 15 min". The ARCH hook only gates **sending**. Supabase Auth's verification limits are per IP, and there is no per-number verify lockout hook for phone OTP (verify against current Supabase docs). A 6-digit code with 5 minute expiry can be brute-forced across IPs.
Correction: align resend to 60 s everywhere (UX, S1, hook, Auth setting). For attempt limiting, either (a) drop the AC and accept per-IP limits plus short expiry for the pilot, recording it as an accepted risk, or (b) add a custom verify wrapper. Do not leave an AC that cannot be satisfied.

**C-10 | MEDIUM | Posting limits and "first post is held" conflict with S2**
Docs: BACKLOG S2 AC, decision 11. ARCH §6.2. SPEC F30. UX §2.9.
- S2: under 7 days old, 3 posts per 24 h, then 10 per 24 h. ARCH: 5/day normal, new employers 2/day, max 3 active, needed at most 5.
- ARCH §6.2: the first job of a new employer is pre-moderated (held until approved). S2 says a valid post is saved as Open. UX promises "post in under 60 seconds".
- The pilot target is median time to first applicant under 2 h (decision 15), and the review SLA is 24 h (decision 9). A held first post defeats that metric for the 20 to 30 hand-onboarded employers, and the founder is the only reviewer.
Correction: one limits table (suggest the ARCH one). Set `new_employer_first_job_review = false` for the hand-onboarded cohort (you meet them in person), true only for self-signups. Put the config flag in S2 AC.

**C-11 | MEDIUM | DOB: when is it collected, and from whom?**
S1 AC rejects under-18 by DOB at signup. UX §3.1 step 10 and Q3 collect DOB at first apply. ARCH `complete_onboarding` requires `p_dob` for every user, but UX never asks employers for DOB. Correction: collect DOB once, in S05, for everyone. Remove the inline mini-form in the apply sheet. This also keeps apply a true one-tap-plus-send.

**C-12 | MEDIUM | Alerts and repost are deferred in BACKLOG but designed into UX and ARCH**
BACKLOG puts F15 and F17 in S9 stretch. UX bakes them into the Jobs tab bell, filter sheet toggle, K11 and K12, the Me tab, empty-state actions, the centre Post tab (E04), and flow 3.4. ARCH carries `saved_searches`, the matcher cron, and `repost_job`. Alert caps differ (3 per day in S9, 5 per day in ARCH). Correction: mark these UI elements "S9, hidden behind a feature flag" in UX, and remove saved searches from S3 filter sheet and empty states. Alternatively cut F15 and keep only repost (see Section 5).

**C-13 | LOW | Smaller mismatches that will cost an agent an hour each**
- Feed page size: UX 10, BACKLOG 20, ARCH 20 (max 50). Pick 20.
- Feed order: S3 "start time then distance". ARCH `nearby_jobs` orders by IST **day**, then distance. The results differ within a day. Pick the ARCH rule and say so in S3.
- Pay filter: UX shows one "pay per day" slider, but jobs have `per_day`, `per_hour` and `fixed` types and ARCH compares `pay_max_inr >= p_pay_min` across types. F9's "full-day vs hourly" is mapped to `pay_type`, which is not the same as job length. Define the semantics.
- "Apply with one tap" (F11) vs two taps in UX (open sheet, then Send).
- ARCH RPC catalogue lists `withdraw_application` twice.
- Deletion: S7 says erased "within 30 days", ARCH is a 7-day grace then purge. Align to ARCH. S7 omits the public web deletion page that ARCH §5.5 says Google Play requires.
- ARCH §6.1 item 3 says "no email for end users" while the admin panel needs email, password and TOTP users. State: email provider on, public signups off, admin users created by invite.
- Backups default: D9.7 says employers "can turn backups off" (implies on by default). UX Q10 and ARCH default to 0 and bury it in a collapsed "Details" section. At 0 the feature is never used. Decide the default (see Section 6).

### B. Spec features with no backing in architecture or UX

**B-01 | HIGH | Map and geocoding have no provider and no backing**
F8 (map), E01 ("address autofilled from pin"), UX §4.4 (reverse geocoding), K03 (clusters) need a map SDK key, a tile source and a geocoder. None is chosen. ARCH names `map_jobs` but gives no SQL. Google Maps needs a billing account. OSM public tiles prohibit app-scale use (verify). Correction: decide the provider before S1 (the employer pin in E01 is in S1), or defer the seeker Map tab and use a minimal pin picker (see Section 5).

**B-02 | MEDIUM | "Share job to WhatsApp" deep link (UX Q14, §3.3)**
Needs a domain, Android App Links and iOS Universal Links, a landing page, and a store fallback. None of this is in ARCH or BACKLOG. Correction: cut for the pilot, or ship a plain-text share with no deep link.

**B-03 | MEDIUM | Employer public profile with "jobs history" (K07)**
ARCH `jobs_select` exposes only `open` and `filled` jobs to non-owners, and there is no `employer_jobs` RPC. A job history screen cannot be built as designed. Correction: K07 shows rating, fill stats and "N jobs completed" only (from `reputation`).

**B-04 | MEDIUM | Pay hints and guardrail**
UX "Typical here Rs 700-900" needs area medians that do not exist at cold start (ARCH uses medians only for the screening heuristic and does not compute them). BACKLOG decision 5 (warn below Rs 60/hour or Rs 400/day) is not in ARCH, and ARCH Q14 treats minimum pay as open. Correction: ship static hint chips and the fixed-threshold warning from `app_config`. Drop median hints until data exists.

**B-05 | MEDIUM | Photos: three size limits, no thumbnail pipeline, re-encode promised but unlisted**
Seeker photo 100 KB (UX Q12), job photo 300 KB (S2), bucket limit 512 KB (ARCH), feed thumbnails about 20 KB (UX §3.5). ARCH §3.5 says a "server-side re-encode step before launch" for EXIF but no such Edge Function appears in §4.3. Correction: one rule (client compresses to at most 300 KB, strips EXIF). Pilot feed shows no photos (data saver is already the default direction). Decide whether server re-encode is launch-blocking. EXIF GPS on a seeker photo is a real leak, so if photos ship, re-encode ships.

**B-06 | MEDIUM | "Undo" on accept and reject (UX §2.10)**
ARCH accept is final and atomic, with notification enqueued in the same transaction. There is no undo RPC and no `accepted -> pending` transition. Correction: implement undo purely as a client-side 5 s delay before calling the RPC, and say so (decisions are lost if the app is killed in that window), or cut it.

**B-07 | HIGH | D9 and D3 UI is missing from UX_FLOWS**
Not designed anywhere: Backups stepper on E03, Standby status and segment on K08/K09, backup list and swap action on E08, the "Still coming?" prompt, the "worker unconfirmed" alert, the "I was paid" prompt, promoted-from-standby notification states, the seeker-visible "who received your number" list (ARCH §6.4 relies on it), the captcha step (ARCH §6.1), and the battery-optimisation onboarding (ARCH R8). Correction: UX v0.2 adds these screens (low-fi is enough), or they are explicitly cut.

**B-08 | MEDIUM | No client architecture document**
ARCH is backend only. Missing: state management, routing, package choices (Supabase, FCM, maps), offline cache store, optimistic and retry queue, push handling, deep links, ARB setup, environment config, and the repository layout and conventions an AI agent needs (a CLAUDE.md or equivalent). UX §3.5 commits to offline-first reads and a write queue that survives restarts. That is a major client subsystem with no design.

**B-09 | LOW | Trust badges that mislead**
UX §4.5 shows a "phone-verified" badge on every card. Every user is phone-verified, so the badge carries no information and can imply identity checks (Aadhaar, ID) that do not exist. ARCH `verification_level = 'verified'` is unused. Correction: drop the badge in the pilot or label it honestly ("number confirmed").

**B-10 | MEDIUM | Safety gaps that the pilot would actually hit**
- Household jobs: `business_type = 'household'` (ARCH) puts a home pin, precise and visible to any signed-in user. S3 AC claims "no exact-address leak beyond what the employer chose" but a home pin is exactly that. ARCH Q11 is open. Correction: for the pilot, do not offer the household type, or show an area-level pin until accepted.
- Seeker photos readable by any signed-in user (ARCH §3.5, Q12). Correction: decide before S1: employer-sees-applicant only, or no seeker photos in the pilot.
- Employer profile text fields (`business_name`, `address_text`) are not screened for phone numbers, so F32 can leak there.

**B-11 | MEDIUM | Reference data nobody owns**
Needed by S2: Kottayam `areas` with centroids, 11 categories, rating tags, screening rules (English, Manglish, Malayalam script). D5 says "no Malayalam work", but screening must still catch Malayalam and Manglish scam text (ARCH §6.3). Correction: name an owner (founder), list the seeds as an S1 or S2 deliverable, and state that Malayalam text handling for screening is in scope even though the UI is English.

### C. Scope versus slice size

**S-01 | HIGH | No sizing, no calendar, no target date**
Nothing in five documents states an estimate, a team capacity or a launch date. "Realistic" cannot be verified. Correction: size each slice in agent sessions plus founder-review hours, and set a target launch date that works backwards from the long poles in Section D.

**S-02 | HIGH | S1 hides a project bootstrap**
S1 is billed as "identity", but it also requires: Supabase project and local stack, Docker on Windows, migration pipeline, pgTAP and CI, Firebase project, crash reporting and analytics, the send-SMS hook and provider integration, captcha, consents, RLS baseline, the Flutter app skeleton and client architecture (B-08), all of S01 to S08/K01/E01 UI, and the map pin picker (B-01). Correction: add **S0 Foundations** (repo, CI, local stack, config, test OTP numbers, Firebase, app skeleton, client conventions) and keep S1 for identity only.

**S-03 | HIGH | S5 is two slices**
Edit and cancel with re-validation, attendance and completion, FCM and APNs push, the dispatcher, the reminder cron, the notification centre, deep-link routing from push, and (after C-02) the day-before prompts and swap. Correction: S5a lifecycle (edit, cancel, attendance, completion). S5b notifications (outbox, dispatcher, centre, reminders, still-coming).

**S-04 | MEDIUM | S3 and S4 are each heavy**
S3: feed, filters, map, detail, pagination, offline cache, perf test at 1,000 jobs. Defer the Map tab (Section 5). S4: apply, accept, backups, promotion, contact reveal, RLS tests both directions, plus T1 to T6 concurrency harness. This is correct work, but it is the riskiest slice in the plan. Keep it narrow: no push, no prompts, tests T1 to T6 only.

**S-05 | MEDIUM | Forward references break "depends only on earlier slices"**
S6 AC: "seeker can dispute via Report (S7)". S4: "blocked-by relation (S7 later), n/a here". S2 creates user-generated content before report and block exist (S7). That is acceptable for internal testers but must be explicit: **no external user touches the app before S7 and S8 are done.** Reword S6 so the dispute is "a flag recorded for admin", and move the Report entry point to S7.

**S-06 | MEDIUM | Definition of Done is sized for a team**
Every slice demands: real low-end Android **and** iOS device, a non-author security review, a PM walk-through with 2 to 3 real Kottayam users, native Malayalam review (obsolete), accessibility checks, and release notes. For a solo founder, nine slices times ten gates is the schedule. Correction: tiered DoD. Every slice: tests green, agent code review with a checklist, Android device smoke. Milestones (after S4, and S7): the real-user walk-through, iOS device check, and independent security review.

**S-07 | MEDIUM | The pilot checklist runs the human work after the coding**
Employer onboarding (1 person, 2 weeks), 30 to 50 seed jobs, 200 seekers, lawyer review, store accounts and DLT are all in a checklist at the end. They have lead times that dominate the calendar. They must start before S1 (Section D).

### D. Missing and untestable acceptance criteria

| # | Severity | Item | Fix |
|---|---|---|---|
| AC-01 | HIGH | "Fill rate", "no-show rate", "median time to first applicant", "repeat-posting employers" are listed in S8 as "matching section 10 definitions". SPEC §10 contains names only, no definitions or denominators. | Write the formulas (for example fill rate = jobs that reached `filled` / jobs published that reached their start time, excluding held, removed and employer-cancelled). Publish them in SPEC §10 before S8. |
| AC-02 | HIGH | Metrics depend on employers marking attendance. If they do not, there is no no-show rate, no reliability, no ratings. ARCH leaves unmarked jobs "neutral". Decision 15's "no-show under 15%" is unmeasurable without it. | Add a metric: "attendance-marked rate". Decide the default for unmarked workers (ARCH Q6). Add employer nudges to S5. |
| AC-03 | MEDIUM | Decision 15 thresholds (2nd-post 40%, fill 50%, no-show 15%) with 20 to 30 employers and 30 to 50 seed jobs. 40% of 25 employers is 10 people. No minimum sample size. | State n for each metric and the decision rule when n is too small. |
| AC-04 | MEDIUM | Launch checklist "100 installs per employer-posted job density review" is not a testable target. | Replace with explicit numbers (for example 200 seekers registered, 30 jobs live, 5 applicants per job in week 1). |
| AC-05 | MEDIUM | Performance claims: "p75 under 2 s on 4G with 1,000 jobs", "works on low-end Android (2 GB RAM) without jank", "throttled 3G". No reference device, network profile, or measurement method. | Name one reference phone, one throttle profile, and a metric (cold start time, p95 frame time on the post form). |
| AC-06 | MEDIUM | S1 AC "localized error" (obsolete), "SMS arrives" (needs DLT or test numbers), "only approximate area stored" (no test described). | Rewrite using Supabase test OTP numbers for CI and a database assertion for the grid snap. |
| AC-07 | MEDIUM | S2: "post in under 60 seconds" is a UX goal. Only the form-at-200%-font AC is measurable. | Measure it in the real-user walkthrough: median time for 5 first-time employers. |
| AC-08 | MEDIUM | S5 edit: no AC for `needed_count` below `confirmed_count`, version conflict, re-validation of accepted seekers' availability, or what counts as a "material" edit. | Add ACs from ARCH `edit_job` (VERSION_CONFLICT, availability re-check). |
| AC-09 | MEDIUM | S4/S5 for D9: no AC for promotion order, standby contact hiding, unused-backup release, or backups unaffected by employer cancel. | Lift T1 to T10 into BACKLOG as ACs. |
| AC-10 | MEDIUM | S7 deletion: OTP re-auth, 7-day grace, purge, tombstone, public web deletion page. The "ratings remain anonymised" AC has no test. | Add the ARCH §6.4 "scan all tables for the user id" completeness test. |
| AC-11 | MEDIUM | S8 AC "app picks up category and area edits without a release" has no test. | Add a client cache TTL AC. |
| AC-12 | LOW | "Held" SLA: ARCH says "usually within N hours". Decision 9 says 24 h. Employer copy must not promise a number the founder cannot meet. | Fix the copy to "usually within a day" and measure queue age. |
| AC-13 | LOW | SPEC §8 "Analytics and crash reporting from day one" vs ARCH analytics opt-in (default off, so product analytics will be thin). | Decide: server-side metrics are the source of truth for §10 (already true in ARCH). Keep analytics opt-in, crash reporting on. |

### E. Defects in ARCHITECTURE.md found by reading the SQL

**E-01 | HIGH | Backups can mostly not exist: the job closes to applicants the moment it fills**
`apply_to_job` requires `status = 'open'`. `decide_application` flips the job to `filled` when `confirmed_count = needed_count`. The feed excludes filled jobs (UX §3.7, §2.3). So once the employer accepts N workers, no new seeker can apply, and a backup can only come from applicants already pending at that moment. In a cold-start pilot with a handful of applicants per job, B is always 0 in practice, and D9 has no effect.
Correction: while `backup_filled < backup_count`, a filled job stays applicable. For example add a `job_phase` rule: the feed and `apply_to_job` accept `status in ('open','filled') and (confirmed_count < needed_count or backup_filled < backup_count)`. Show "Open for standby" on the card. Add an S4 AC and a test. Decide what pending applicants see when the job fills (see C-02).

**E-02 | HIGH | `complete_job` will violate a CHECK on any no-show**
`applications_period_when_accepted` requires `(status in ('accepted','attended')) = (accepted_period is not null)`. `complete_job` and the `attended -> no_show` correction set `status = 'no_show'` without clearing `accepted_period`. For that row, the left side is false and the right side is true, so the constraint fails and the whole completion rolls back. The reverse correction (`no_show -> attended`) needs `accepted_period` restored, which can itself raise the exclusion constraint.
Correction: either include `no_show` in the constraint and the exclusion predicate (a no-show still occupied that time window), or null `accepted_period` on the transition and handle the reverse correction explicitly. Add a golden test: complete a job with one no-show. This is exactly why DDL marked "unexecuted" must run in CI before any slice builds on it.

**E-03 | MEDIUM | Same-day jobs break the "Still coming?" machinery**
Core use is "today" and short-notice work (UX §2.3 "Starting soon", Q13 allows start 1 h from now). For a job accepted at 2 PM starting at 4 PM, `confirm-request` fires immediately, `unconfirmed-flag` fires 3 hours later (after the start), and the 3-hour reminder window (`start_at between now+170 and now+185 min`) is already past, so no reminder is ever sent. Correction: define rules for jobs accepted under 24 h (skip the day-before prompt) and under 3 h (send an immediate reminder instead). Add tests T12b and T12c.

**E-04 | MEDIUM | `complete_job` and lifecycle leave no safe path when the employer never marks attendance**
After auto-complete at end plus 72 h the accepted workers remain `accepted`, ratings never unlock, and reliability and metrics get nothing. See AC-02. Correction: pick a default (for example treat as attended after 72 h unless a no-show is recorded, with the employer notified at +24 h and +48 h) and write it into S5.

**E-05 | LOW | "Precise specification" overstates what is there**
Full SQL exists for roughly a dozen functions. `post_job`, `edit_job`, `cancel_job`, `mark_attendance`, `screen_job`, `block_user`, `report_content`, `purge_user`, `run_job_lifecycle`, `match_saved_searches`, `reconcile_counters`, `apply_retention` and the admin RPCs are signatures only. Treat them as design intent. The header's own warning (unexecuted) is correct.

**E-06 | LOW | `my_applications` buckets (`backup`, `cancelled`) do not match the four UX segments**
UX has Pending, Accepted, Completed, Rejected. ARCH has six. Withdrawn-by-self and standby need a home. Correction: UX adds Standby inside Accepted (with a chip) and "Withdrawn" under Rejected or history.

**E-07 | LOW | Employer sees raw cancel and no-show counts**
`list_applicants` returns `early_cancels`, `late_cancels`, `no_shows`. UX shows a percent and a band. Pick one. Raw counts invite disputes and are more sensitive personal data.

### F. Over-engineering for a pilot of roughly 25 employers

These are not wrong. They are the wrong order. Each is a day or more of agent time plus review, plus ongoing operation.

| Item | Where | Recommendation |
|---|---|---|
| Admin web SPA with moderator and admin roles, `aal2`, break-glass `admin_get_contact`, audit log | S8, ARCH §4.2 | Defer the SPA. Use Supabase Studio plus 4 to 5 saved SQL views and 3 admin RPCs (approve, remove, ban). Keep the audit log table. Founder is the only admin. |
| Captcha in a WebView for every OTP | ARCH §6.1 | Decide consciously (see L-03). Not in UX or BACKLOG today. |
| 15 concurrency tests including a 5-minute 50-session deadlock run | ARCH §3.9 | Keep T1 to T6 and T14. Defer T7 to T13, T15 until after launch (several are covered by the unit tests of each RPC). |
| Saved searches, matcher cron, push caps | F15, S9 | Defer (already decided). Remove UI hooks. |
| Repost and templates | F17, E04 | Keep a one-screen "copy from last post". Defer the templates picker. |
| `export_my_data`, contact-reveal audit list for seekers, `consents.doc_type` set, number-recycling prompt | ARCH §5, §6 | Keep `consents` and deletion. Defer export and recycling prompt. Serve data-access requests by email through the grievance route. |
| Dark theme, "Data saver" toggle, voice dictation, pseudo-localization, S02 intro cards, role colour bands | UX | Cut dark theme and intro cards. Keep OS-level dictation (free). |
| Offline write queue that survives restarts, optimistic UI | UX §3.5 | Keep read caching. Replace the write queue with "retry on failure" for the pilot. |
| Crashlytics and Sentry, correlation IDs, SLO table, partition and read-replica plan, Cloudflare WAF | ARCH §6.5 | Pick Crashlytics. Defer the rest. |
| OpenAPI generation, `name_v2` versioning, contract tests | ARCH §4.1 | Keep `min_supported_app_version`. Defer the rest until there is a second client. |
| `screen-job-async`, model classifier | ARCH §4.3 | Already optional. Keep deferred. |
| `job_transitions` and `application_transitions` tables and triggers | ARCH §2.3 | Keep. They are cheap and catch agent mistakes. |

### G. Launch blockers (non-code)

**L-01 | BLOCKER | No legal entity or identity decision**
ARCH §5.1 names "the operating company" as Data Fiduciary. No document says one exists. Required downstream: DLT entity registration, Apple and Google organisation accounts (D-U-N-S), ToS counterparty, grievance officer, processor agreements with Supabase, Firebase and the SMS vendor, bank account for SMS top-ups. Correction: founder decides now (proprietorship, LLP, or private limited), starts registration, and records the decision in DECISIONS.md. Everything in L-02 to L-05 waits on it.

**L-02 | BLOCKER | DLT registration is last in the checklist and depends on an undecided name**
ARCH R1 correctly calls DLT "the long pole". BACKLOG puts SMS provider "before S1" but DLT only in the final launch checklist. Facts to verify with the chosen aggregator: entity registration on an operator DLT portal needs company documents, then sender header and OTP template approval, which typically takes days to a few weeks. The OTP template text normally contains the brand name, so **D10 (name undecided) blocks DLT**. Changing the name later means re-registering the template. An Android SMS Retriever hash in the message also changes between debug, release and Play App Signing keys. Correction: (1) decide the name or a safe working name before registering. (2) Start DLT on day 0, in parallel with S0. (3) Develop against Supabase test phone numbers with fixed OTPs, so no slice waits on SMS. (4) Line up a second provider (ARCH R1 says this already).
Cost note: ARCH's 3,000 SMS per day cap at the BACKLOG's Rs 0.15 to 0.25 per OTP is Rs 450 to 750 per day, so up to about Rs 13,500 to 22,500 per month if the cap is actually hit. That is an abuse ceiling, not a forecast, but the budget line is nowhere in the docs.

**L-03 | HIGH | OTP abuse controls vs. UX**
The captcha (ARCH §6.1 item 1) adds a WebView step to the first screen on low-end phones for 18-year-olds and older shopkeepers. It is not in UX or S1. Without it, a hostile script can burn the global daily budget and lock out real signups (budget exhaustion is a denial of service on signup). Correction: decide explicitly for the pilot. Recommended: ship without captcha, with `+91` only, per-phone limits, the global budget alert and the conversion-ratio monitor, and add captcha only if abuse appears. Record it as an accepted risk. If kept, add the screen to UX and an S1 AC.

**L-04 | HIGH | iOS build and release path is not planned**
D2 requires iOS. The founder's machine is Windows. Flutter iOS builds need macOS or cloud macOS CI (Codemagic, GitHub macOS runners). Also needed: an Apple Developer account (individual is quick, organisation needs a D-U-N-S number), an APNs key uploaded to Firebase for push, TestFlight, and a real iPhone for the DoD. App Review also expects demo login credentials. With phone-OTP-only auth, the reviewer cannot receive an Indian SMS, so a Supabase test number with a fixed OTP is required for the review account. UGC apps must show filtering, reporting, blocking, and published contact information to pass review. These are S7 deliverables, and S7 is the last slice. Correction: either (a) revisit D2 to launch Android first (the Kottayam seeker base is overwhelmingly Android) and add iOS as a parallel track, or (b) add an "iOS enablement" task in S0 with cloud CI and TestFlight, and include the review demo account in S7 AC.

**L-05 | HIGH | Legal review has not started and has a D5 interaction**
Lawyer-reviewed ToS and privacy policy is a checklist item, but S1 AC already requires versioned acceptance. Items for counsel (verify all):
- DPDP: the notice must be available in English or any Eighth Schedule language at the user's option. English-only (D5) may need a Malayalam version of the privacy notice and consent text even though the UI stays English.
- Obligations on intermediaries under the IT Rules 2021 (grievance officer, acknowledgement and resolution timelines, takedown handling). S7/S8 should build these timers, not just name an officer.
- Whether placement or recruitment of casual workers needs any registration or licence in Kerala, and how the labour codes' treatment of platform and gig workers applies to a free matching board.
- Minimum wage and discriminatory-posting rules for screening (UX Q8 already asks for review).
- Minors and the age gate (ARCH R5), and the 18+ declaration wording.
- Retention periods (ARCH §5.4, Q9).
- Clear "matching platform, not employer, pay settled directly" language (D3). This is a liability statement and needs the lawyer's wording.
Correction: engage counsel in S0. Give them SPEC, DECISIONS, ARCH §5. Expect turnaround of weeks.

**L-06 | HIGH | Store requirements are under-estimated at "1 to 2 weeks buffer"**
Verify current rules before planning:
- Google Play: newly created **personal** developer accounts have been required to run a closed test with a minimum number of testers (recently 12) for 14 consecutive days before applying for production. Organisation accounts need D-U-N-S verification. Data safety form, account-deletion URL (ARCH §5.5 covers), content rating, target API level, and a reviewer test login.
- Apple: account deletion in-app (covered by S7), privacy nutrition labels, UGC guidelines, demo account.
- Both need the final app name and screenshots (D10 again), and a privacy policy URL that resolves.
Correction: plan 3 to 4 weeks of store lead time and start the Play closed-test clock early with a build from S4 or S5 (internal testers must be real accounts).

**L-07 | MEDIUM | Maps and Firebase keys, billing, and budget**
Maps provider (B-01), Supabase Pro plus PITR (ARCH §6.5), Firebase (free tier), SMS top-up, domain for privacy and deletion pages. No budget exists in any document. Correction: add a one-page monthly cost estimate to DECISIONS.md.

**L-08 | MEDIUM | Single-person operations**
Founder is: product owner, employer onboarder (2 weeks in the field), moderator (24 h SLA on held posts and reports), support (WhatsApp), on-call (checklist), code reviewer, and the sole admin (decision 14 adds only "one backup"). Correction: name the backup person now. State the SLA hours (for example 9 am to 9 pm IST, not 24/7). Keep first-post pre-moderation off for the hand-onboarded cohort (C-10) so the review queue stays small.

**L-09 | MEDIUM | English-only is a demand-side assumption, not a fact**
D5 is the founder's call and stays. But workshop owners, caterers and many seekers in Kottayam may be Malayalam-first. Add two pilot signals: employers who complete their first post unaided, and drop-off at each onboarding step. If either is poor, Malayalam moves up. Keep the strings-file discipline so that decision stays cheap.

---

## 3. What is solid (so it does not get re-opened)

- Postgres-as-the-application with RPC-only writes and a single lock order (job, then applications). Correct for the race that matters.
- Exclusion constraint against double-booking. Good, and tested by T6.
- Contact reveal only through `get_contact`, phone stored once in `auth.users`. Directly satisfies F14, F22, F32.
- English-only handled correctly in the data model (stable keys, `locale` column ready).
- Notification outbox with idempotent dedupe keys.
- Consent records, in-app deletion with grace, and the tombstone design match store and DPDP needs.
- Slice order S1 to S8 is mostly sensible. Deferring S9 is right.

---

## 4. Minimum changes before coding starts

Do these in order. None needs code. Estimated as document and decision work, not calendar time.

1. **Founder decisions into DECISIONS.md** (Section 6): entity, app name (working name safe for DLT), platform plan (iOS), map provider, captcha, attendance default, paid-gating of ratings, backups default, household type, seeker photos.
2. **Start the long-pole tracks on day 0**: entity formation, DLT registration through the chosen aggregator, Apple and Google accounts, counsel engaged, Supabase test OTP numbers for development.
3. **Docs v0.2 pass** (one agent session, founder reviews): apply D3, D5, D6, D8, D9 to SPEC, BACKLOG and UX. Use C-01 through C-13 as the checklist. Add a "Superseded" banner at the top of each older doc pointing at DECISIONS.md.
4. **Fix E-01 and E-02 in ARCHITECTURE.md** (apply gating for standby, no-show constraint) and add E-03 rules and E-04 default. Record "SQL verified in CI: yes/no" per function in an appendix.
5. **Re-cut the slices**: S0 foundations, S5a and S5b, Map deferred, D9 split across S4/S5/S6, forward references removed (Section 5).
6. **Write the metric definitions** (AC-01, AC-02, AC-03) into SPEC §10 and BACKLOG decision 15.
7. **Add the missing ACs** for D3, D6, D9, contact expiry, completion timing, edit, deletion (Section D).
8. **Client architecture note** (B-08): one page (state management, routing, packages, offline cache, push, conventions file for agents).
9. **UX v0.2 screens** for the D9 and D3 flows (B-07), or an explicit cut list.
10. **Pilot sizing and calendar** (S-01) and the monthly cost line (L-07).
11. **Execute the migration in CI before S1 starts**: load ARCH §2.3 and §3 DDL into local Supabase, run the pgTAP RLS matrix and T1 to T6, and fix what breaks. Do this as S0 exit criteria, not as part of S1.

Exit test for "ready to code": a fresh agent can implement S1 from BACKLOG plus DECISIONS alone, without finding a conflict that needs a human answer.

---

## 5. What to cut or defer to ship the pilot sooner

Ordered by schedule saved relative to damage to the pilot's learning goals.

| # | Cut or defer | Saves | Cost to the pilot |
|---|---|---|---|
| 1 | **Admin web SPA.** Use Supabase Studio, saved SQL views, and 3 admin RPCs. | An entire UI, auth path and two roles. | Founder works in SQL. Acceptable for one admin. Build the SPA when a second moderator exists. |
| 2 | **Seeker Map tab and clustering (S3b).** Keep list feed and a single pin-picker for employers. | Map SDK on the feed, `map_jobs`, a11y alternative, offline tile handling. | Slightly less browsing delight. Distance in km on cards covers the "near me" job. |
| 3 | **iOS at pilot start** (needs D2 revisit). Keep the code cross-platform and add iOS by cloud CI once Android is stable. | Mac or cloud macOS, APNs, TestFlight, iOS review cycle on the critical path. | Excludes iPhone users, a minority among the target seekers and employers. |
| 4 | **Saved searches and alerts (F15), templates picker, share deep link.** Keep "copy last post". | S9 and UX/ARCH weight. | Retention lever deferred. Decision 16 already says so. |
| 5 | **Captcha** (if L-03 recommendation accepted). | WebView step, low-end-device testing. | Accepted abuse risk with budget cap monitor. |
| 6 | **Backup extras:** `swap_in_backup`, the day-before prompt, the unconfirmed flag cron, and unused-backup credit. Ship D9 core (placement and auto-promotion on cancel) first. | Two crons, three notification types, three UI screens, tests T8, T12. | Founder-approved D9 items 4 and 5 arrive in the first post-launch drop. Needs founder sign-off because D9 says "Stage 1". |
| 7 | **Offline write queue, dark theme, intro cards, data-saver toggle, "typical pay" medians, role colour coding.** | Many small tasks, a lot of review. | None that matter for the learning goals. |
| 8 | **`export_my_data`, number-recycling prompt, seeker-facing contact audit list.** Serve DPDP access requests manually via the grievance email until the Rules require more. | Three RPCs and screens. | Compliance posture relies on counsel's view. Confirm in L-05. |
| 9 | **Test and ops extras:** T7 to T13 and T15, second crash tool, SLO dashboards, OpenAPI contract tests, Cloudflare. | Days of agent and CI work. | Slightly higher regression risk. Mitigated by per-RPC tests. |
| 10 | **Seeker photos** (until B-10 decision). | Storage policy, EXIF handling, moderation. | Cards show initials. The reliability badge carries trust anyway. |

Proposed re-cut order:

- S0 Foundations (including migration in CI, test OTP numbers, client architecture note, iOS decision)
- S1 Identity (no language switcher; DOB for everyone)
- S2 Employer posts (limits table from C-10, screening rules seeded)
- S3 Seeker feed, filters, detail (list only)
- S4 Apply, accept, backup placement and promotion, withdraw and cancel, contact reveal (tests T1 to T6)
- S5a Employer lifecycle: edit, cancel, attendance, completion (with the C-07 timing)
- S5b Notifications: outbox, dispatcher, centre, reminders (+ still-coming if kept)
- S6 Ratings, reliability (ARCH formula), paid tap
- S7 Safety, deletion, store compliance (report, block, deletion page, review demo account, grievance timers)
- S8 Minimal admin (SQL views plus 3 RPCs) and metrics
- S9 Deferred: alerts, repost templates, map, share link

Parallel business track (starts day 0, owned by founder): entity, name, DLT, store accounts, counsel, employer list, reference data seeds (areas, categories, screening rules), seeker recruitment.

Hard rule to add to BACKLOG: **no real user touches the app before S7 and the minimal S8 are complete.** Internal testers and the hand-onboarded employers (with the founder present) are the only exception.

---

## 6. Founder decisions required (with a recommended default)

| # | Decision | Recommended default |
|---|---|---|
| 1 | Legal entity type and timing | Decide this week. Everything in Section G depends on it. |
| 2 | App name for DLT and bundle IDs | Pick a final-enough name now, even if the brand is revisited. D10's "placeholder" cannot go into the DLT template or the application ID. |
| 3 | iOS in the pilot (revisit D2) | Android first, iOS in a parallel track via cloud CI, unless iPhone users are a known target segment. |
| 4 | Map and geocoding provider | Pick one with a free tier. Employer pin picker only; defer the seeker Map tab. |
| 5 | Captcha | No for the pilot, with budget and ratio alerts. |
| 6 | Rating gate | Rating allowed after completion. "Paid" is a trust signal only. Reword D7. |
| 7 | Unmarked attendance default | After 72 h treat as attended unless the employer recorded a no-show, with reminders at +24 h and +48 h. |
| 8 | Backups default | Off by default for 1 to 2 workers. Suggest B = 1 when N is 3 or more, shown on the post form (not hidden), and filled jobs remain open for standby applicants (E-01). |
| 9 | Household category and seeker photos | No household type and no seeker photos in the pilot. |
| 10 | First post pre-moderation | Off for the hand-onboarded cohort, on for self-signups. |
| 11 | Malayalam privacy notice | Ask counsel. Prepare a static Malayalam notice regardless. |
| 12 | Backup admin and support hours | Name the person and the hours. |

---

## 7. Final status

**Status: NEEDS WORK.**
Required fixes before production consideration: Sections 4 items 1 to 11.
Revision cycle required: yes. Expect one document revision and at least two code revisions per risky slice (S4, S5, S7).
Re-assessment: after docs v0.2 and the S0 exit test (migration executes in CI with T1 to T6 green). Evidence required at that point: the CI log of the migration, the pgTAP output, and a signed-off DECISIONS.md covering Section 6.
