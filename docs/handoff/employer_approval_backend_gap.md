# Employer approval before posting: backend gap analysis (2026-12-10)

Planning only. Read from migrations, test sources, admin-web and mobile code; nothing was run and the database was not queried or changed. State names match `employer_approval_ux.md`.

Founder decisions: (1) no posting until a team member approves the employer; (2) an approved employer who changes name or location is checked again and cannot post meanwhile.

## 1. Today, and what changes

| Area | Today | Change |
|---|---|---|
| Unverified employer | Can post. All jobs are held until one is released (`jobs.first_job_review`, `employer_trust.first_job_cleared_at`) | `post_job` refuses with `EMPLOYER_NOT_APPROVED` (PT403, hint = state). First-job hold off (config `first_job_review=false`, no code). Text screening can still hold a job |
| `verification_level` (`phone`/`verified`) | "Met in person". Drives tier: posting limits, the "Yes, I'm coming" number rule, exact pin | **Keep as is. Approval is a separate state** (Q1) |
| Rejected | Still posts (held); leaves the queue for good; no way back | Cannot post; can fix and send again |
| `may_expose_exact` | Verified, or first job released | Also requires approved. Without the first-job hold nothing sets `first_job_cleared_at`, so set it at the first completed (not auto-closed) job |
| `employer_tier` | verified, established (>=3 jobs, strict), else new | Under Q1: also leave `new` after the first completed job |
| Profile edits | `upsert_employer_profile` overwrites live at once; no rate limit; the app has no edit screen for it | Checked changes are staged (section 3); add a rate limit |

Why not reuse `verification_level` for approval: setting it back during a re-check would drop the employer to `new`, hide numbers of already confirmed workers who have not tapped "coming", and change limits.

## 2. Status model

`app_private.employer_approval`: `user_id`, `state` (waiting, approved, rejected), `reason_code`, `submitted_at`, `decided_at`, `details_version`, `approved_location`.
`app_private.employer_change_requests`: proposed name, type, area, exact point, sealed address; `status` (pending, rejected, approved, withdrawn); one open row per employer.

| State shown | Meaning | Can post |
|---|---|---|
| waiting | Never approved, in queue | No |
| rejected | With a reason code | No |
| approved | No open change | Yes |
| recheck | Approved, change pending | No |
| recheck_rejected | Change refused | No |

- Employer RPCs: `request_employer_review()` (send again; saving edited details while rejected does the same) and `withdraw_employer_change()` ("use my old details", back to approved at once). Rate limit about 3 a day.
- Some reasons (duplicate account, unsuitable business) do not allow resubmission. Take the new reason list from the UX plan; old codes stay valid for history.
- `get_me.employer` adds `approval_state`, `reason_code`, `submitted_at`, `last_call_attempt_at`, `can_post`, and the pending values.
- Order in `post_job`: replay of an earlier success first, then approval, then money owed.
- No push exists in the app (no Firebase package). The waiting screen refreshes `get_me`; an in-app `account_notice` row can be added.

## 3. Which edits trigger a re-check

| Edit | Re-check? | Rule |
|---|---|---|
| Name | Yes | Ignore case and extra spaces |
| Pin | Yes if more than **100 m** from the last approved point | Measure from the approved point, so small steps cannot add up. 50 m (UX draft) is within normal re-pinning error on a phone |
| Address text | Yes | Ignore case and spaces |
| Area | Yes | It is the public label for households ("Home in X") |
| Business type | Yes | It decides what is published (household vs business) |
| Place of one job | No | `post_job` accepts any pilot-area point, so a caterer can work at venues. This is also a way around the location re-check (Q5) |

While `waiting` or `rejected`, edits apply directly. When approved, a checked change is **staged**: the live profile keeps the approved values (so no reader function changes, and workers never see an unchecked name), and is overwritten only on approval. Validation and text screening run at submit time.

## 4. A re-checking employer's existing work

Recommendation: **only new posting stops.**

| Item | During recheck / recheck_rejected |
|---|---|
| Live and filled jobs, their own place | Unchanged, old approved name |
| Applications, accepting, backup promotion | Continue |
| Confirmed workers, contact reveal | Unchanged |
| Cancel, remove, late tiers, compensation | Unchanged |
| Attendance, completion, auto-settle | Unchanged |
| Moving a job's place (`edit_job`, slice 5a round 2) | Refused |

A dangerous job is handled with `admin_remove_job`. Warning: removal releases every worker with no compensation and closes contact and attendance, so phone them first.

## 5. Pause hiring (suspend)

No suspend or ban function exists. `profiles.account_status` is honoured but nothing sets it, and a suspended account loses everything, including attendance, "I paid" and contact. That strands confirmed workers.

Recommend a **hiring pause** using the unused-in-practice `employer_trust.frozen` flag (today it only stops "established"): `admin_set_hiring_pause(employer, on, reason, note)`. While paused: no posting, jobs hidden from feed, no new applications, accepts or backup promotions. Confirmed work, contact and money continue. Size: small (one admin RPC, predicates in feed, detail, apply, decide, promote; about half a day with tests). Never touch job `moderation_status` for a pause. Full account ban stays a later slice. This differs from the UX draft, which treats suspension as account-wide (Q6).

## 6. Drafts and existing employers

- No server drafts. The app's draft is in memory for the session only (`PostDraftNotifier`); the UX draft assumes it is saved on the phone for 7 days. That is new mobile work.
- Migration: `verified` becomes approved; latest record `rejected` becomes rejected; everyone else waiting. `established` but unverified also becomes waiting.
- Their already live jobs stay live. Held jobs stay held for a team decision; `admin_approve_job` must refuse for an unapproved employer (releasing sets `first_job_cleared_at`).
- The docs point to test data only (no hosted pilot yet), so the backfill risk is low. Not checked against any database.

## 7. Admin side

Already there: waiting queue (`admin_list_employers_to_verify`: name, label, type, area, masked phone, signup time, assisted flag, held count), dashboard count, `admin_verify_employer`, `admin_reject_employer`, `admin_reveal_phone`, held-job queue, audit log, fresh-code check.

Missing:

| Need | Proposal |
|---|---|
| Approve without calling them "met in person" | `admin_approve_employer(id, details_version, note)`; `admin_reject_employer` gains the version and handles changes. Stale version returns `STALE_DETAILS`, so nobody approves details edited during the call |
| See what to check | `admin_get_employer_review(id)`: address, exact pin, old vs new values, distance moved, live jobs, confirmed workers, call attempts. Fresh code and audited. Today the address cannot be read at all (Q2) |
| Re-check queue | Same queue with `kind` new or change, ordered by `submitted_at` (not signup date) |
| Contact person | Add the account's display name |
| "Could not reach" | `admin_log_call_attempt(id)` |
| Phone of an approved employer | `admin_reveal_phone` refuses `verified`. Add purposes `recheck` (open change) and `follow_up` (any employer, reason code required), same audit and 30/hour limit (Q4) |
| Pause | Section 5 |
| Site and runbook | Employers screen (shows "Area 3" rather than the returned `area_name`), dashboard tile, copy that mentions first-job checks, runbook Q1, V, X, P |

`admin_verify_employer(true)` keeps meaning "met in person" and also approves. `(false)` removes trust only, and still re-locks numbers for unconfirmed workers; do not use it as a pause.

## 8. Tests that will break (from source search, not run)

- pgTAP: let `mk_employer` create an approved employer for both `p_verified` values, which spares most suites. Expect rewrites in 150 (held first post, `next_post_reviewed`, admin function count), 160 (queue, reject, reveal), 080, 110 and 140 (first-job release, exact pin, profile edits), and checks in 020, 170, 180, 210.
- API: `post_job.test.js` (built around held first posts); `admin_backend2`, `slice3_feed`, `slice4_apply`, `slice5a_lifecycle` need an approve step; closed key lists and both surface registries need the new RPCs and `get_me` keys.
- `scripts/local/seed_demo_feed.js` posts as unapproved employers. Runbook snippets are executed by tests.
- Mobile first-post notes and held-screen tests; admin-web employer and dashboard tests. Concurrency harness inserts jobs directly: no change expected.

## 9. Migration plan

1. Tables and backfill (section 6). Nothing reads them yet.
2. Functions: `post_job` gate behind `jobs.require_approval` (ship false), staged writes, `get_me`, employer and admin RPCs, pause, catalogue grants, trust lift.
3. Ship admin site, then the app's waiting and edit screens.
4. One later migration sets `require_approval=true` and `first_job_review=false`. Rollback is the two flags. An older app would show a generic error on refusal.

## 10. Size

Estimates: backend 3 days with tests (3 to 4 migrations, 6 new RPCs, about 8 changed functions); admin site 2 days; mobile 3 days (waiting states, an edit-details screen that does not exist, saved draft). Build it as its own slice, not inside 5a round 2.

## 11. Questions for the founder

1. Does a phone approval count the same as meeting the person? **Default: no.** They can post, but new-employer limits, the "Yes, I'm coming" number rule and the approximate pin stay until the first completed job or an in-person visit. The separate first-job check is dropped.
2. May the team see the employer's address and exact pin to check them? **Default: yes,** only on the approval page, and every view is recorded.
3. While a change is being checked, do current jobs stay up and can applicants be accepted? **Default: yes to both,** showing the old approved name.
4. May the team reveal an approved employer's number to follow up a complaint or payment? **Default: yes,** with a reason, recorded.
5. Should a single job at a different place need approval? **Default: no.** Review if misused.
6. When the team suspends an employer, should confirmed workers keep contact, attendance and payment? **Default: yes:** pause new hiring only.
7. If a change is refused, may the employer go back to the old approved details and post again by themselves? **Default: yes.**
