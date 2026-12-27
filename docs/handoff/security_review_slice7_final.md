# Final pre-pilot security review: Find My Work

Reviewer: independent application security pass, 2026-12-27. Branch `docs/slice2-admin-site-plans`, HEAD `788d8e5`.
Everything was run on the local stack only. No product code or migration was changed. Nothing was committed or pushed.

**Counts: critical 0, high 3, medium 6, low 8.**

**Verdict: not ready for real users until the three High items are fixed.** They are not break-ins. They are ways for an ordinary user, using ordinary buttons, to escape a penalty, escape a debt, or keep a scam job visible.

What was run: database reset; pgTAP (29 files, 3254 tests, all pass); `slice7_safety` API test (47 pass); `slice7_deletion` API test (34 pass); release manifest check (pass, on the build already on disk); my own probe scripts over the real HTTP API.

"Reproduced" means I made it happen on the local stack. "Code reading" means I did not run it.

---

## High

### H-1. Blocking someone after the work has started wipes the attendance record
**Reproduced.** `app_private.cancel_pair_applications` has no start-time condition. This is the same class of mistake as first-pass S7-04, which was fixed for ban and suspend but not for block.

- **Worker side.** A worker is booked, never turns up, and after the job ends taps Block before the employer marks attendance. Result: booking becomes `withdrawn`, zero reliability events, and the employer's `complete_job` answers `INVALID_STATE`. The no-show can never be recorded. A worker can do this every time.
- **Employer side.** A worker does the work, then the employer taps Block before marking attendance. Result: the booking becomes `job_cancelled`. The worker has no "attended" record, no "Did they pay you?" question (`confirm_paid` answers `NOT_FOUND`), no rating. A tier 3 compensation record (Rs 300 here) is created for work that was actually done.
- **Related, before the start (approved in D33 item 9, please reconsider).** Three hours before a job, the cancel preview said `late` and "affects reliability". Blocking instead of cancelling left zero events. The late-cancel penalty is optional for anyone who knows this.

**Reproduce:** book a worker; move the job so it has ended; call `block_user` from either side; then try `complete_job`.
**Fix:** in `cancel_pair_applications`, leave applications alone when the job has `start_at <= now` (still store the block). For a worker blocking before the start, record the same early or late event that `withdraw_application` records. Add tests for both.

### H-2. A confirmed scam job comes back after 24 hours, and the admin site cannot remove it from the report
**Reproduced (backend); admin screen by code reading.**

- Three reports held a job. I marked all reports `actioned` (the admin agreed it was bad). After 24 hours `cron_report_hold_expiry` released the hold and the job was back in another worker's feed.
- `admin_resolve_report('actioned')` does nothing to the job. The text says "use Pause hiring, Remove job or User actions", but `admin-web/src/screens/reports.ts` has no button or link for any of these on a job report. "Open user actions" appears only for reports about a person. `admin_list_reports` does not even return the employer's id. "Remove job" exists only on the Held jobs page, which lists jobs waiting for text review, not report-held jobs.

**Effect:** during the pilot the only way to take down a reported scam job is hand-written SQL.
**Fix:** the expiry must skip jobs that have an `actioned` report (and `actioned` should arguably remove the job). Return `employer_id` in `admin_list_reports`. Add Remove job, Pause hiring and User actions buttons to the job report dialog.

### H-3. Deleting the account is a way to avoid paying compensation
**Reproduced.** Deletion is refused while the employer already owes money. It is not refused when the deletion itself creates the debt.

1. Employer has a confirmed worker on a job 5 hours away. Calls `request_account_deletion`. Jobs are cancelled; a Rs 200 `owed` record is created.
2. The worker immediately gets `NOT_ACCEPTED` from `get_contact`, so they cannot even phone. D33 item 9 says the number stays available until settled.
3. After 7 days the purge erases the employer. The record stays `owed` for ever against "Removed job".
4. The same phone signs up again: `posting_blocked: false`, `owed_count: 0`, and a new job posts.

The purge writes a `comp_owed` flag on the phone fingerprint, but **no code ever reads it** (searched every function: only `purge_user` mentions it).

**Fix:** keep the account in the grace state (do not purge) while it owes money; let the worker's `get_contact` compensation exception work when the employer is `pending_deletion`; and either read `comp_owed` in `handle_phone_confirmed` (block posting) or remove the flag and write down that the debt is forgiven.

---

## Medium

### M-1. Employer deletes after the work is done: the worker loses the number and the record
**Reproduced.** Job finished, not yet marked. `get_contact` worked for the worker. Employer requested deletion. The same call then answered `NOT_ACCEPTED`. The employer can no longer mark attendance, so the job closes by itself with no paid record. A worker who has not been paid has no way to reach the employer inside the app.
**Fix:** treat started, unmarked jobs like money owed: keep contact through the normal 48 hour window even if the other side is `pending_deletion`, and either refuse deletion until attendance is marked or auto-mark them attended.

### M-2. After an admin "restore", a later ban erases the person the same night
**Reproduced.** `restore` sets the account active but leaves `profiles.deletion_requested_at` filled. Sequence: user asks to delete, admin bans during the grace, admin restores, weeks later admin bans again for something else. The nightly purge treats that as "banned with an old deletion request" and erases the account at once. I watched it become "Former user" with no auth row. This cannot be undone and destroys the evidence.
**Fix:** `restore` (and the under-18 restore path) must clear `deletion_requested_at` and the `deletion_ledger` row, or return the account to `pending_deletion` with a fresh 7 days.

### M-3. A reported person can delete the account and come back clean
**Partly reproduced** (the purge writes no ban flag); the reported-person case is **code reading**. Deletion is allowed while reports are open. After purge, the admin cannot ban (`INVALID_STATE`), no `ban` fingerprint exists, and the job title and description are blanked. A scammer can post, collect, delete, wait 7 days and start again with the same phone.
**Fix:** hold the purge while the account has open or `actioned` reports, or write a flag from the reports before purging and keep the job text for those jobs.

### M-4. No screen for the under-18 flow or the deletions list
**Code reading (searched `admin-web/src`).** `admin_flag_minor` and `admin_list_deletions` exist in the database but the admin site never calls them. An "Under 18" report sits at the top of the queue with no button for the promised action. Banning with reason `under_18` from the site does **not** start the 7 day erasure and does not remove photos. A failed purge (`purge_failed`) is visible to nobody.
**Fix:** add a "Mark as under 18" action and a small Deletions page, or write both SQL snippets into the runbook for the hosted project and rehearse them.

### M-5. The release safety checks are not connected to anything
**Code reading.**
- `.github/workflows/ci.yml` runs neither `scripts/ci/check_legal_final.js` nor `check_release_manifest.js`. D33 item 7 promises a check that fails release builds with draft text.
- The legal text is still `"legalTextStatus": "draft"`, and release builds hide the "Draft text. Not final." strip. So a release APK made today shows placeholder terms to real users with no warning.
- `mobile/android/app/build.gradle.kts` signs release builds with the **debug key**. An APK handed to pilot users this way cannot later be updated by a properly signed one without uninstalling.
**Fix:** a release script that runs both checks and then builds; a real release signing key kept outside git (with a backup).

### M-6. Hosted sign-in settings are not decided
**Code reading of `supabase/config.toml`; no hosted project was looked at.** Phone sign-up is open to anyone, there is no captcha, and each sign-up attempt sends a paid SMS. Someone can script this ("SMS pumping") and run up the bill or exhaust the hourly SMS quota so real users cannot sign in. Admin accounts are email and password with a minimum length of 6 and no complexity rule; if an admin account exists without its authenticator enrolled, whoever has the password can enrol their own.
**Fix:** before the pilot, set on the hosted project: captcha or per-IP limits, SMS limits and a spend alert, minimum password length 12 or more, and enrol the admin authenticator the moment the account is created. Compare the hosted settings with `config.toml` line by line.

---

## Low

**L-1. A block can still be noticed (first-pass S7-02 only partly fixed). Reproduced.** For an ordinary cancel, `get_job` and `my_applications` return `employer_id` and `job_status 'cancelled'`, and a direct read of `jobs` returns the row. For a blocked worker: `employer_id` is null (so the Report and Block menu would disappear), `my_applications` says `job_status 'open'` with `closed_reason 'job_cancelled'`, and the direct read returns nothing. `get_contact`, `apply_to_job` and `get_job.job_status` now match. Fix: map `job_status` in `my_applications` too, and keep or drop `employer_id` the same way in both cases.

**L-2. History after deletion is only half restored. Reproduced and code reading.** The carry stores `employer_late_cancels` but `handle_phone_confirmed` never restores it, so an employer resets their "Cancels late" history by deleting. For workers, restored events are dated "today", so old penalties become fresh, and deleting again extends the 24 months.

**L-3. Purge leaves more than planned. Pin reproduced; retention by code reading.** A purged employer's cancelled jobs keep the exact map point of business premises, which can identify the shop. The purge registry says consents are kept 12 months and ratings, money records and reports 24 months, but `apply_retention` deletes none of them on those dates (D33 item 5 deferred this; put a date in the calendar). Fix: blank `public_location` to the area centre during purge.

**L-4. Photo erasure will not actually erase. Code reading.** `remove_user_photos` deletes rows in `storage.objects`; the stored files stay behind, and errors are swallowed (returns -1, purge still reports success). Harmless today because no storage bucket exists locally. If buckets are created, the upload policy lets any active user upload even though photos are switched off. Fix before enabling photos: delete through the Storage API and fail loudly.

**L-5. A stolen session can add a password. Reproduced.** With an access token, `PUT /auth/v1/user {password}` returns 200 on a phone-only account, giving the thief a way back in that does not need the SMS. (Changing the phone number is correctly blocked, and deletion still needs a fresh SMS code.) Fix: block password changes in the same trigger that blocks phone changes, or turn the option off in Auth.

**L-6. Banned or suspended people cannot delete their account, and there is no other route. Code reading.** The website has no deletion request page. Google Play expects a web link for account deletion, and data protection law gives the right to everyone. Fix: a page with an email address and a written manual process.

**L-7. Small leftovers on the phone. Code reading.** Log out and delete clear the feed, My Jobs, Alerts and post-draft files. The "seen" marks and alert settings files stay (ids only). The login token is stored in app-private preferences without extra encryption (backup is off). If someone deletes the account from another phone, files on this phone remain until the app next signs out.

**L-8. First-pass items still open.** S7-07a (the hold notice arrives the instant the third person reports, which can point to them), S7-08a and b (rare deadlock between two blocks; slow ban for a big employer), S7-08h (slow report list at scale), S7-06d (reports spread over several jobs of one employer never hold anything), and the rate limit on a failed `block_user` is rolled back.

---

## First-pass findings: are they fixed?

| Finding | Result |
|---|---|
| S7-01 free block cancel | Employer before the start: fixed (seen: tier charged). Worker side and after-start: see H-1 |
| S7-02 block can be detected | Mostly fixed, see L-1 |
| S7-03 one dismissal releases hold | Fixed (code and pgTAP 290) |
| S7-04 ban cancels started work | Fixed (reproduced: started booking untouched) |
| S7-05 ban edges | Fixed: ban from grace, 100 year Auth ban, returning phone, restore flag, table reads. Suspended employer now answers `PARTY_UNAVAILABLE` |
| S7-06 hold trade-offs | Cap, lock and 24 hour expiry done. The expiry causes H-2. 06d not built |
| S7-07 reporter privacy | b, c, d, e fixed (b reproduced). a open |
| S7-08 robustness | c, d, e, f, g, i fixed. a, b, h open |

## Round 2 checks that passed

- **Fresh code for deletion:** a password session got `403 REAUTH_REQUIRED`; refreshing a session does not renew the code's time; changing the phone number is blocked by the database.
- **What a pending-deletion token can still do:** `get_me`, public config, deletion status, keep my account. Everything else I tried answered `ACCOUNT_INACTIVE` or empty. It can still read its own consents and seeker profile directly. That is acceptable.
- **Person ids:** only returned when the two share an application; not in the feed; anonymous callers are refused. The only problem is L-1.
- **Reviewer seed script:** needs both the typed confirmation and `runtime.env = 'review'`. Read, not run. Keep the review project separate from production, and keep its fixed codes private.
- **Help line:** a release build shows nothing until `verified` is set to true in the database. Verify the four numbers, then set it, or pilot users will see no help line.
- **Admin authorisation:** a normal user is refused on admin functions; a moderator cannot ban. The admin site uses no raw HTML insertion and has a strict content security policy.
- **Secrets:** no live key, private key or hosted project address found in the files or git history (pattern search). The push function uses a shared secret compared in constant time.

---

## Five things you can check yourself

Use test phones and the local or review setup, never real users.

1. **Block after a job.** Book a test worker on a job starting very soon. After the end time, block the employer from the worker's phone. Then try to mark "did not come" as the employer. Today you cannot (H-1).
2. **Delete with a booking.** As a test employer with a confirmed worker a few hours away, start account deletion. Then on the worker's phone open the money screen and try to call. Today the money shows as owed but there is no number (H-3).
3. **Report a job.** Have three eligible test accounts report one job. In the admin site, open a report and look for a way to remove that job. Today there is none (H-2).
4. **Release build.** Ask for the release APK and open Terms of use. If it shows placeholder text, it is not ready to hand out (M-5).
5. **Admin account.** Open the hosted Supabase dashboard yourself: check the admin has a long password and an authenticator, SMS limits and a billing alert are set, and no test phone numbers with fixed codes exist on the production project (M-6).

## What I did not cover

- No hosted project, real SMS provider, Firebase or real phone. Real push delivery was not tested.
- The app was not run on an emulator and no new APK was built. Phone storage findings come from reading the code.
- The admin site was read, not driven in a browser; its end-to-end tests were not run.
- Website: only a search for forms, scripts and deletion text.
- Concurrency harness and the other API test files were not run; no load or performance testing.
- No dependency vulnerability scan (`npm audit`, Dart packages) and no scan of the GitHub repository settings.
- Database backups and restore (including replaying the deletion ledger) were not tested.
- Legal compliance wording (DPDP, Play policy) needs a lawyer.

## Status of the low findings (2026-12-28)

| Finding | Status |
|---|---|
| L-1 | Fixed earlier |
| L-2 | Fixed (D36 #1): dated record, employer history carried, no extension on a repeat deletion |
| L-3 | Fixed (D36 #2): area centre only; registry periods enforced by apply_retention |
| L-4 | Partly (D36 #3): uploads refused while photos are off, removal fails loudly. Storage API removal still needed before photos are switched on |
| L-5 | Fixed (D36 #4): password blocked on phone-only accounts, checked through the real Auth API |
| L-6 | Fixed: website/delete-account/ and admin Delete on request (needs a team email before launch) |
| L-7 | Fixed (D36 #8): seen marks and alert settings cleared at log out; token encryption not added (needs a package) |
| L-8 | S7-07a, S7-06d, S7-08a, S7-08h fixed; S7-08b and the block_user rate-limit rollback accepted (D36 #8) |
