# Admin runbook (Studio fallback)

Status: written 2026-11-24 with the Slice 2 backend. This is the **fallback** until the admin website exists (D23). It is for the founder on the **local** stack only. Every snippet below is executed by `tests/api/post_job.test.js` (the block text is read from this file), so this page cannot rot unnoticed.

Two kinds of things only: **saved read-only queries** (Q1 to Q3) and **one audited function call per action** (V, X, P, A, R, plus category and un-verify calls). Nothing here changes data with an UPDATE. A mistake is corrected by another audited call, never by editing a table in Studio.

## 0. Where and what you need

- Studio SQL editor: <http://127.0.0.1:54323> (project is local, no password). The local stack must be running (`.\scripts\local\dev_up.ps1`).
- An **admin id**: the `auth.users.id` of an account that has a row in `app_private.admin_roles` (seed admin: `00000000-0000-4000-8000-000000000003`, or the one made in section 5).
- Replace the placeholders `<ADMIN_ID>`, `<EMPLOYER_ID>`, `<JOB_ID>` in each snippet with real ids (copy them from Q1 and Q2).
- The call snippets set the admin claims **by hand** (`aal2` is claimed, not proven). That is fine on a local stack with test data, and the audit row carries the real admin id. It proves no second factor. Real `aal2` sign-in is the admin website (TOTP) and a "before real pilot" item. A refused call rolls back with its transaction and is not logged.

## 1. Saved read-only queries

Run these as they are (Studio runs them as the database owner). Phones are masked; no address or exact point is ever selected.

**Q1 Employers waiting for our call** (new ones and changed details, longest waiting first; D30, section 10)
```sql
-- @snippet Q1
select e.user_id as employer_id, e.display_label, e.business_name, e.business_type, app_private.employer_state(e.user_id) as state,
       app_private.mask_phone(u.phone) as phone_masked, w.signed_up_at as submitted, app_private.approval_due_at(w.signed_up_at) as call_by,
       (select count(*) from public.jobs j where j.employer_id = e.user_id and j.moderation_status = 'held' and j.status = 'open') as held_jobs
  from app_private.waiting_employers() w
  join public.employer_profiles e on e.user_id = w.employer_id
  left join auth.users u on u.id = e.user_id
 order by w.signed_up_at;
```

**Q2 Held jobs, soonest start first** (what to approve or remove)
```sql
-- @snippet Q2
select j.id as job_id, j.title, j.description, j.requirements, c.label_en as category, j.pay_type, j.pay_min_inr as amount_inr, s.pay_flag,
       j.start_at at time zone 'Asia/Kolkata' as start_ist, s.score as screening_score, s.matches as screening_matches,
       e.display_label as employer, e.business_name, app_private.mask_phone(u.phone) as phone_masked, e.verification_level
  from public.jobs j
  join public.employer_profiles e on e.user_id = j.employer_id
  join public.categories c on c.slug = j.category_slug
  left join app_private.job_screening s on s.job_id = j.id
  left join auth.users u on u.id = j.employer_id
 where j.moderation_status = 'held' and j.status = 'open' and j.start_at > now()
 order by j.start_at, j.id;
```

**Q3 Recent audit rows** (newest 30; ids and codes only)
```sql
-- @snippet Q3
select id, created_at at time zone 'Asia/Kolkata' as at_ist, actor_kind, actor_id, action, target_type, target_id, details
  from app_private.audit_log order by id desc limit 30;
```

## 2. The claims wrapper (how every action below works)

Each action is one transaction: set the claims, switch to the `authenticated` role, call one function, commit. The function checks `is_admin()` at `aal2` itself, so a wrong id or a missing claim is refused with `FORBIDDEN`. Since 2026-11-25 every action that changes something (V, X, P, A, R, C and the category functions) also needs a **fresh second factor**: the claims must carry an `amr` entry `{"method":"totp","timestamp":<seconds>}` that is at most 5 minutes old, otherwise the call is refused with `REAUTH_REQUIRED` (see section 7). The wrapper above writes the current time into that entry, so each snippet is fresh the moment you run it. Reads (Q1 to Q3 and the list functions) never need it.

```sql
-- @snippet CLAIMS
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
-- one call goes here
commit;
```

If a call raises an error Studio shows it and the transaction is rolled back; nothing was written.

## 3. Actions

**V Verify an employer after meeting them** (`true` on the last argument = you helped them sign up, metric M11)
```sql
-- @snippet V
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_verify_employer('<EMPLOYER_ID>', true, 'met in person', true);
commit;
```
Effects: their next post skips review and may start 60 minutes ahead; the business pin is published exact; a worker's number is shown on acceptance (slice 4). Already-held posts **stay held** until you approve them (A). The note (64 characters, no phone numbers) is stored in a private record; the audit row only says a note exists. Repeating the call changes nothing (`"changed": false`). To take verification back: `select public.admin_verify_employer('<EMPLOYER_ID>', false);`.

**X Do not approve an employer, or refuse their changed details** (no ban; they cannot post until approved). The employer sees one fixed sentence per reason, never your note: `wrong_details`, `wrong_place`, `cannot_confirm_business`, `unsuitable_business` (final), `duplicate_account` (final), `other`. `not_met` is old and still accepted.
```sql
-- @snippet X
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_reject_employer('<EMPLOYER_ID>', 'wrong_details', 'details did not match');
commit;
```

**P Show one employer's phone number** to approve them (30 per hour; recorded). Purpose `verify` is refused for an approved or verified employer: use `recheck` or `follow_up` (section 10).
```sql
-- @snippet P
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_reveal_phone('<EMPLOYER_ID>', 'verify');
commit;
```

**A Approve a held job** (it goes live; the employer gets a "published" notification)
```sql
-- @snippet A
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_approve_job('<JOB_ID>');
commit;
```
If the start time has already passed the answer is `{"ok": false, "code": "JOB_STARTED"}` and nothing changes; the job expires by itself. A job that is already live answers `"changed": false`; a removed job answers `INVALID_STATE`.

**R Remove a job** (reasons: `scam_fee`, `off_platform_contact`, `adult`, `duplicate`, `wrong_category`, `other`; the employer sees only a generic "not published" and no reason)
```sql
-- @snippet R
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_remove_job('<JOB_ID>', 'scam_fee');
commit;
```
Anyone already on the job is released without any penalty or compensation and is told the job was cancelled.

**C Add or change a category** (no app release needed; a slug never changes once it exists; switching off hides it from pickers but old jobs and skills keep working; "other" cannot be switched off)
```sql
-- @snippet C
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_upsert_category('painting', 'Painting helper', 85, true);
commit;
```

## 4. The daily routine (pilot)

1. Q1: anyone new who has met you? Run P (if you need to match the phone) and V.
2. Q2: every held job, soonest start first. A for fine ones, R with a reason for the rest. A held job whose start passes first expires by itself ("Expired before review").
3. Q3: confirm the rows are there.

Not possible yet, on purpose: ban and restore (a hiring pause exists, section 10), reading a job address, reports and disputes (slices 7 and 8).

## 5. Create a local admin test user (tested)

```powershell
cd C:\Users\LENOVO\Desktop\app
$env:PATH = "$env:LOCALAPPDATA\Programs\DockerDesktop\resources\bin;" + $env:PATH
node scripts\local\create_admin_user.js            # admin@local.test, password printed, TOTP key printed
node scripts\local\create_admin_user.js --code     # the current 6-digit code for that key
node scripts\local\create_admin_user.js --email me@local.test --role moderator
```
The script refuses to run against anything that is not 127.0.0.1, creates the auth user, the `admin_roles` row and a verified TOTP factor, signs in with the code and proves the session is `aal2`. The key is kept in `backups/local-admin-totp.json` (ignored by git, test data). Use the printed key in any authenticator app to sign in to the admin website locally.

Manual equivalent for an account that already exists (Studio SQL editor): `insert into app_private.admin_roles(user_id, role) values ('<USER_ID>', 'admin');` (role `admin` or `moderator`; moderators cannot manage categories or read the audit log). To switch an admin off: `update app_private.admin_roles set revoked_at = now() where user_id = '<USER_ID>';`.

## 6. Errors you may see

| Message | Meaning |
|---|---|
| `FORBIDDEN` | the claims are wrong, not `aal2`, or the id is not an active admin |
| `NOT_FOUND` | no such employer or job |
| `INVALID_STATE` | a removed job cannot be approved; a verified employer cannot be rejected or revealed |
| `JOB_STARTED` (answer, not an error) | the start passed; nothing changed |
| `INVALID_REASON`, `INVALID_NOTE`, `INVALID_PURPOSE` | fix the code or shorten the note; nothing was written |
| `RATE_LIMITED` | more than 30 phone reveals in an hour |
| `REAUTH_REQUIRED` | the last second-factor code is older than 5 minutes (or the token has none): get a fresh one, section 7 |
| `CATEGORY_EXISTS`, `CATEGORY_PROTECTED` | a category with that slug exists (create never overwrites); `other` cannot be switched off |
| `INVALID_ORDER`, `INVALID_PERIOD`, `INVALID_ACTION`, `INVALID_RANGE`, `INVALID_CURSOR`, `INVALID_LIMIT` | fix the argument; nothing was written |

## 7. REAUTH_REQUIRED: how to get a fresh second factor (SA-08)

Rule: verify, reject, reveal phone, approve, remove and every category change need a TOTP verification **no older than 5 minutes** (300 seconds). The server reads the `amr` list of the access token: GoTrue writes `{"method":"totp","timestamp":<epoch seconds>}` when a code is verified. A token **refresh keeps the old timestamp**, so a session that has been open for an hour is not fresh even though its token was just renewed. The error is HTTP 403, code `PT403`, message `REAUTH_REQUIRED`, hint `reauth`; nothing was written and nothing is logged.

- **Admin website:** the site asks for a new 6-digit code (challenge and verify), which issues a new token; repeat the action.
- **Studio SQL editor with the claims wrapper (section 2):** nothing to do, the wrapper stamps the current time. If you copied an older claims line without the `amr` entry, paste the wrapper again.
- **A real token on the local stack** (for scripts and curl): `node scriptslocalcreate_admin_user.js --token` signs in as the local admin, verifies the current code and prints a token that is fresh for 5 minutes (add `--email` for another account). To check the age of a token: the `amr` entry with method `totp` in its payload, compared with the current Unix time.
- Hosted project: same rule, sign in again with the authenticator code. This is not verified against a hosted GoTrue yet (the local stack is the only one tested).

## 8. Why a worker cancelled (founder follow-up)

When a worker cancels a **confirmed** booking the app asks why (medical or family emergency, I feel unsafe, transport, got another job, other) and tells them "We will review this" for the first two. Those are **your** queue. The reason can reveal a medical or safety matter: it is stored privately, the employer never sees it, it is not in notifications, and only the `admin` role may read it (a moderator may not). It is deleted 180 days after the job. The dashboard count `cancel_reasons_to_review` is the number of unreviewed unsafe and emergency items.

**Snippet K: the queue** (unsafe and emergency first, newest first)
```sql
-- @snippet K
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_list_cancel_reasons();
commit;
```

**Snippet KR: mark one reviewed** after you have dealt with it (needs a fresh second factor; audited, the audit row does not contain the reason). Take the `id` from K.
```sql
-- @snippet KR
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_mark_cancel_reason_reviewed(<REASON_ID>);
commit;
```

**Snippet KP: reach the worker (safety follow-up).** The list has no phone number. For an **emergency** or **unsafe** row only, and only when you are going to contact the person about it, reveal the worker's number for that one row (needs a fresh second factor; `admin` role only; 30 a day; every reveal is written to the audit log as `reveal_safety_phone` with the row id and the purpose, never the number or the reason). A reviewed row can still be revealed until it is deleted.
```sql
-- @snippet KP
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_reveal_safety_phone(<REASON_ID>);
commit;
```
Do not copy the number into notes, chats or tickets. What this does **not** give you: the employer's number. `admin_reveal_phone` only shows the number of a not yet verified employer, for verification, so there is no audited way to see a verified employer's number for a safety matter.

| Answer | Meaning |
|---|---|
| `FORBIDDEN` | not the `admin` role at `aal2` (a moderator cannot) |
| `REAUTH_REQUIRED` | your code is older than 5 minutes (section 7) |
| `INVALID_STATE` | the reason of that row is not emergency or unsafe |
| `NOT_FOUND` | no such row, it is past its 180 days, or the account was deleted |
| `RATE_LIMITED` | more than 30 safety reveals in a day |

## 9. Late cancels, money owed and emergency reviews (slice 5a)

An employer who cancels a job (or removes a confirmed worker) less than 8 hours before the start owes the affected workers money: 25 percent of the pay, capped, under 8 hours; 50 percent under 2 hours. The app records it, blocks the employer from posting until each worker says "I received it" (or 7 days pass after the record was created: the server then closes it by itself, "closed automatically") and lets the pair keep each other's number for those 7 days. You do not handle normal cases.

**Emergency.** When the employer says "Medical or family emergency" (the first two in 90 days), nothing is owed and posting is not blocked until you decide. The worker only reads "We are checking this cancel". The dashboard count `compensation_reviews_to_decide` is the number waiting.

**Snippet CR: the queue** (reviews waiting first, then records the server closed by itself in the last 60 days; first name and initial, no phone)
```sql
-- @snippet CR
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_list_compensation_issues();
commit;
```

**Snippet CRR: decide a review** (`admin` role, fresh second factor, audited with the outcome only). Take the `id` from CR. `upheld` means the money is owed: the records become owed, the worker is told, and the 7 days start now. `waived` means nothing is owed: the records are voided and the incident does not count toward the employer's "Cancels late" word.
```sql
-- @snippet CRR
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_resolve_cancel_review('<INCIDENT_ID>', 'upheld');
commit;
```

| Answer | Meaning |
|---|---|
| `FORBIDDEN` | not the `admin` role at `aal2` (a moderator cannot) |
| `REAUTH_REQUIRED` | your code is older than 5 minutes (section 7) |
| `NOT_FOUND` | no such review (or it was not an emergency claim) |
| `INVALID_STATE` | the review was already decided the other way |
| `INVALID_OUTCOME` | the outcome is not `upheld` or `waived` |

**The "Cancels late" word.** Two late cancels (8 to under 24 hours, or under 8 hours, including removing a worker that late) inside 30 days make workers see "Cancels late" on that employer's jobs. Never a number. It clears by itself 30 days after the earlier one. An emergency under review does not count until you uphold it.

**The switch.** Removing a confirmed worker under 8 hours was switched off ("Contact support") in slice 4 and is switched on by migration `20261201000900_s5a_remove_tiers_on`. To switch it off again run `update app_private.app_config set value = value || '{"remove_tiers_2_3_enabled": false}' where key = 'cancel_tiers';` (existing records keep blocking until settled).

## 10. Employer approval (D30)

Nobody can post until approved. Approval is not "met in person": V (verify) is still only for a real visit, and it also approves.

**The promise:** call within one working day, Monday to Saturday, 9 AM to 6 PM. If nobody answers: record each try (CA), three tries over two working days, then one WhatsApp or SMS by hand. Never reject because someone did not answer. No ID documents and no Aadhaar.

**The call:** (1) the owner answers the registered number; (2) the place is at the pin (ask what is next door; for a home, a landmark); (3) the work they hire for is allowed.

**RV Open one request** (shows the address and the exact pin; recorded every time). Note the `details_version`.
```sql
-- @snippet RV
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_get_employer_review('<EMPLOYER_ID>');
commit;
```

**AP Approve** (a new employer, or their changed details). `<VERSION>` is the number from RV; `STALE_DETAILS` means they edited meanwhile: run RV again.
```sql
-- @snippet AP
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_approve_employer('<EMPLOYER_ID>', <VERSION>, 'checked on the phone');
commit;
```

Tell them to open the app and pull down.

**CA Nobody answered**
```sql
-- @snippet CA
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_log_call_attempt('<EMPLOYER_ID>');
commit;
```

**FU Call an approved employer** about a complaint, a payment or safety (reason: `complaint`, `payment`, `safety`, `other`)
```sql
-- @snippet FU
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_reveal_phone('<EMPLOYER_ID>', 'follow_up', 'complaint');
commit;
```

**HP Pause hiring** (suspend). Stops new posts, new applications and new accepts, and hides their jobs. Confirmed workers keep contact, attendance and payment. Reason: `complaint`, `safety`, `non_payment`, `suspected_fraud`, `other`. The answer says how many workers are confirmed.
```sql
-- @snippet HP
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_set_hiring_pause('<EMPLOYER_ID>', true, 'complaint');
commit;
```

**HU Lift the pause**
```sql
-- @snippet HU
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_set_hiring_pause('<EMPLOYER_ID>', false);
commit;
```

A job that is itself unsafe is removed with R. Removing releases every worker with no compensation and closes their contact, so phone confirmed workers first.

**Team number ("Call us"):** hidden in the app until `app_config` key `approval`, field `team_phone`, is set. Setting it is a one-line config migration once the founder has the number.

## 11. Alerts and pushes (slice 5b-1, D31)

Every event is a row in the person's Alerts list first. A push is a courtesy that follows within about a minute (the schedule ticks once a minute). If a push fails, nobody loses the message: the row is there when they open the app. Rows stay 90 days; delivery details (attempts, error code) are cleared after 30 days.

**What a push may say:** a job title (28 characters), a place label, a rupee amount, a time. Never a phone number, an address, a person's name, or a reason. With "Show job details in alerts" off on the phone it says only "You have a new alert". The approval results (approved, refused, call missed, hiring paused) say only that there is an update; the reason stays on the card in the app.

**PD How are pushes doing** (counts only, no text, no person)
```sql
-- @snippet PD
select push, coalesce(push_error_code, '-') as code, count(*) from public.notifications where created_at > now() - interval '24 hours' group by 1, 2 order by 3 desc;
```
`pending` older than 5 minutes means the dispatcher is not running (check the two Vault secrets `push_fn_url` and `push_fn_key`, and the function's own `PUSH_FN_KEY`). `skipped / no_token` is a person with no registered phone: they still see the row. `skipped / unregistered`: the phone was gone, its token was dropped.

**PF Failed pushes** (ids and types only)
```sql
-- @snippet PF
select id, type, created_at, push_attempts, push_error_code from public.notifications where push = 'failed' order by created_at desc limit 50;
```

**Secrets** (never in git, never in a chat): the cron side reads `push_fn_url` and `push_fn_key` from Vault; the function reads `PUSH_FN_KEY` (the same value), `FCM_SERVICE_ACCOUNT_JSON` (from the Firebase project, created by the founder in slice 5b-2) and gets `SUPABASE_DB_URL` from the platform. Locally the tests start the function with a throw-away key and a pretend FCM server; `FCM_API_BASE` and `FCM_TOKEN_URL` are honoured only when `FMW_ENV=local`.

**Employer approval results** now also create an alert for the employer when you approve (AP), refuse, log a missed call (CA) or pause hiring. Telling them to open the app and pull down is no longer the only way they learn.

## 12. Disputes and marking anomalies (slice 6 round 1, D32)

A worker can dispute a No-show once, up to 7 days after the job was completed. Until you decide, the mark does not count against them. The employer is told in the app only while they can still correct the mark themselves (48 hours); after that you decide.

**DQ Open disputes** (oldest first; worker and place labels only, no phone)
```sql
-- @snippet DQ
select a.id as application_id, j.title, a.dispute_reason, a.disputed_at, a.attendance_marked_at
  from public.applications a join public.jobs j on j.id = a.job_id
 where a.disputed_at is not null and a.dispute_resolved_at is null and a.status = 'no_show' order by a.disputed_at, a.id;
```
**DR Decide** (needs the admin role and a fresh second factor; `upheld` = the worker was there, `rejected` = the mark stands)
```sql
-- @snippet DR
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_resolve_dispute('<APPLICATION_ID>', 'upheld', 'checked with both');
commit;
```
Upheld: the slot becomes Came, the penalty is cancelled, the worker gets the "Did they pay you?" question and a fresh 7 days to rate. Rejected: the No-show counts from that day. If the employer already corrected the mark the dispute is closed and there is nothing to decide.

**MA Marking anomalies** (employers who mark 10 or more slots in 90 days with 40 percent or more No-shows; a list to look at, nothing happens automatically; thresholds in `app_config` key `marking_anomaly`)
```sql
-- @snippet MA
select j.employer_id, count(*) as marked, count(*) filter (where a.status = 'no_show') as no_shows
  from public.applications a join public.jobs j on j.id = a.job_id
 where a.status in ('attended', 'no_show') and a.attendance_marked_at > now() - interval '90 days'
 group by j.employer_id having count(*) >= 10 and count(*) filter (where a.status = 'no_show')::numeric / count(*) >= 0.4;
```
**What a worker's "I was paid" means:** we keep their note, we do not check payments. Employers see only "paid confirmed x of y" for a finished job. A "Not yet" is never shown to the employer; use the paid share in the metrics (M7) when looking at an employer.

## 13. Where a worker stands (slice 6 round 2, D32 #4)

Workers see one of five words: New (under 3 scored events), Good standing, Low (score under 0.60), Limited (under 0.45: one active booking, nothing starting within 24 hours), Paused (under 0.30, applications paused 7 days). Employers see only "New" or "Low reliability". Nobody sees the number.

**WS A worker's step** (read-only; the score and events are for you, never repeat them to the worker)
```sql
-- @snippet WS
select r.user_id, app_private.seeker_step(r.user_id) as step, r.paused_until, r.scored_events, r.reliability
  from public.reputation r where r.role = 'seeker' and r.user_id = '<WORKER_ID>';
```
A pause ends by itself on its date; within about 10 minutes the worker gets the "you can apply again" row. "Cancels late" on a job also appears when the employer has had compensation unpaid for more than 7 days (the app says which). Unused standby places give the worker a small credit when the job starts.

## 14. Reports, blocks, ban and suspend (slice 7 round 1, D33)

People report from the app; nobody is told what we decide. A job with 3 reports from people who were confirmed on it is hidden from the feed and takes no new applications (confirmed workers keep everything). At most 2 such holds per employer per week; an established employer (5 or more completed jobs) is never held, he shows on the Founder list. Pause hiring (section 10) is still the gentler first step for an employer; Suspend and Ban stop everything.

**RQ Open reports** (Under 18 first, then oldest; the reporter is never shown)
```sql
-- @snippet RQ
select r.id, r.reason, r.counts_toward_hold as counted, r.created_at, r.target_job_id, r.target_user_id
  from public.reports r where r.status in ('open', 'reviewing') order by (r.reason = 'underage') desc, r.created_at, r.id;
```
**RD Report decision** (moderator or admin, fresh second factor; `dismissed` on a held job's reports lifts the hold when fewer than 3 remain)
```sql
-- @snippet RD
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_resolve_report('<REPORT_ID>', 'dismissed', 'not_a_violation');
commit;
```
**UB Ban, suspend, restore** (admin role, fresh second factor; reason codes `scam, fee_asked, unsafe, under_18, abuse, other`; suspend 1 to 30 days)
```sql
-- @snippet UB
begin;
select set_config('request.jwt.claims', json_build_object('sub', '<ADMIN_ID>', 'role', 'authenticated', 'aal', 'aal2', 'amr', json_build_array(json_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
set local role authenticated;
select public.admin_user_action('<USER_ID>', 'ban', 'scam');          -- or 'suspend', 'scam', 7 / 'unsuspend' / 'restore'
commit;
```
A ban cancels an employer's open jobs with no penalty to workers and no compensation (workers get "job cancelled" and the same-day rescue line); money is handled by hand from the compensation screen. The phone number is remembered for ever (a keyed hash, not the number). Restore lifts the ban; cancelled jobs stay cancelled.

## 15. Deletions, under 18 and the review project (slice 7 round 2, D33)
Read the queue of deletions (fresh second factor not needed, admin only; no name, no phone, a short reference):
```sql
select public.admin_list_deletions(50);   -- as an admin session
```
A deletion that failed three nights running shows `failed: true`; the cause is a SQLSTATE in the audit line (`purge_failed`). Fix the data, the next 22:15 UTC run retries.
Flag a person you are sure is under 18 (fresh second factor; the person is banned and hidden at once, the rest is erased in 7 days):
```sql
select public.admin_flag_minor('<user id>', 'looks about 15');   -- the note stays out of the audit log
```
Inside the 7 days a restore cancels the erasure and lifts both flags: `select public.admin_user_action('<user id>', 'restore');`.
Run the purge by hand (service role, local or after a failure): `select app_private.run_account_purge();`
Demo reviewer accounts (review project only): set `insert into app_private.app_config(key, value) values ('runtime', '{"env":"review"}');` once, add the two test phone numbers `919999900101` and `919999900102` with a fixed code in Auth settings, then run `scripts/review/seed_reviewer.sql` with psql (see the header of the file). It refuses on any other project.
Help-line numbers (112, 181, 1098, 1930) live in `app_config.safety_help`; after the founder checks them: `update app_private.app_config set value = jsonb_set(value, '{verified}', 'true') where key = 'safety_help';`

## 16. After a confirmed bad job report, held purges (D34)
Marking a job report `actioned` keeps the job hidden for ever (it is not released after 24 hours). To take the job down, call `admin_remove_job(job_id, 'scam_fee')`; to stop the employer, `admin_set_hiring_pause(employer_id, true)` or `admin_user_action(employer_id, 'ban', 'scam')`. The report list returns `employer_id` and the flags `job_actioned`, `job_removable`, `job_removed`, `hiring_paused` for that.
A deletion that does not happen after seven days is held on purpose: `admin_list_deletions` shows `held_reason` `compensation` (the person still owes money; it runs once the compensation is received, waived or void) or `reports` (an open report on the person or their jobs; resolve it). `held_count` is the number of such accounts.
Under 18: use `admin_flag_minor`, not a ban with reason `under_18` (a ban alone does not start the 7 day erasure). It also closes the open under-18 reports on that person.

## 17. Metrics and watch lists (slice 8, D35)

All three are admin role only and read only.

- **Metrics:** M1 to M12 for all time, 28 days or 7 days. A rate appears only when there are enough cases; below that, read the counts and do not judge. "Download totals (CSV)" holds totals only.
- **Watch lists, compensation not settled:** money still owed, or marked paid and not yet confirmed, oldest first.
- **Watch lists, phone number warnings:** an employer opened 15 or more workers' numbers for jobs that ended in the last 30 days and fewer than a third of those workers attended. Attendance is the employer's own mark, so no warning does not prove good behaviour. It changes nothing by itself. Check "Attendance never marked" first: an employer who simply forgets to mark attendance also shows here. Then decide on account actions.
- **Restoring a backup:** follow "Deleted accounts must stay deleted" in docs/BACKUP_RESTORE.md.

## 18. Someone asks by email to delete their account (security review L-6)

The public page website/delete-account/ tells people who cannot use the app to write in with the number of the account.

1. Do not act on the email alone. Call or message that number yourself and check that its owner asked. Never ask them for a code or a password.
2. Start within 7 days of confirming. On the admin site: User actions, Delete on request. Type the number, tick the box, confirm with your code.
3. Reply to the email with the erasure date the page shows. Then delete the email; it holds the number.
4. "Must be settled first" means the employer still owes a worker money: tell them, and try again once it is settled.
5. A request for an account that is banned or has an open report is still taken; the erasure waits as the Deletions page explains.
