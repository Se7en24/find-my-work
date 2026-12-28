# Slice 7 UX plan: Report, Block, Delete account, terms and privacy, store compliance

Status: planning only. Nothing here is built. Sources: BACKLOG "Slice 7", DECISIONS D15, D17, D22, D32, UX_FLOWS S11, S12, S14, S15, S17, S23 and section 9, slice6_ux sections 2.3, 3.8, 6 (the hidden Report routes), and the voice of `app_en.arb`.

## 0. Principles

1. **Safety actions are calm, short and never punishing to the person using them.** Reporting and blocking are one or two taps from where the problem is. No lecture, no "are you sure you want to be safe".
2. **The other person never learns they were reported or blocked.** No notification, no state label, no changed wording. A blocked person sees exactly what a person sees for a closed job or a missing profile (security M-04, UX_FLOWS section 9).
3. **We promise only what we do.** We say "we look at every report". We never promise a time, an outcome, or that the person will be told.
4. **No "Verified" badge anywhere** in these screens, in Blocked people, in the report confirmation, or in admin copy that the app shows. Employer trust stays as already built (rating, "New", "Cancels late").
5. **No phone number appears anywhere in this slice**, including report text echo, the blocked list, and the delete screens.
6. **All strings in ARB, English only, plain words, rupees and times as main characters.** Strings below use ARB-style keys with the prefixes `report`, `block`, `blocked`, `del`, `legal`, `safetyHelp`.
7. **Every flow has loading, error, offline and 200 percent text states** (section 9).

## 1. Surface map

| Where | Today | Slice 7 adds |
|---|---|---|
| K05 job detail (worker) | Employer block, Apply | Top-bar overflow "More options" with "Report this job", "Report this employer", "Block this employer" |
| K09 booking detail (worker) | Contact, paid card | Same overflow on the employer line; paid card "Report this" (slice 6, 2.3) and rating row "Report" (slice 6, 3.8) switch on |
| K15 contact section (worker) and E15 (employer) | Call, message | Small text link "Report a problem" under the contact buttons (UX_FLOWS section 9: reportable from the contact section) |
| Employer applicant card and applicant detail (E-side) | Masked card, accept | Overflow "Report this person", "Block this person" |
| Employer confirmed worker row (E09) | Worker name, attendance | Same overflow |
| Me > Settings (S11) | Alerts rows | Rows: "Blocked people", "Terms of use", "Privacy notice", "Delete account" |
| Me > Safety (S14) | Safety tips (S4, static) | New block at the top "If you are in danger" with call buttons, plus "Report a problem" row |
| Me > Help | Help | Row "Report a problem" (opens Report with no target, reason picker only: `other` plus a "what is it about" note) |
| Login after delete | n/a | Grace screen (section 6.5) |
| Review build only | n/a | Fixed test OTP for store reviewers; no UI change except a build flag |

Report buttons added by slice 6 (`paidReport`, `rateProblem` row, the "Report this" on the Done paid card) were hidden until now. Slice 7 removes `paidNotYetClosedSoon` and shows the real buttons. `paidReport` opens Report with target = the job and reason `unpaid` preselected (still editable).

## 2. Report

### 2.1 What can be reported

| Target | Opened from | Reason list shown |
|---|---|---|
| A job | K05, K09, rating row, paid card | scam, fee_asked, inappropriate, underage, unpaid, other |
| A person (employer from a worker, worker from an employer) | Overflow menus, K15, E15 | scam, fee_asked, inappropriate, underage, unpaid, other |
| No target (Help) | Me > Help | other only, with the note field required |

`unpaid` is shown only to a worker reporting an employer or a job where the worker was confirmed (server checks and ignores it from others; the UI hides it for employers reporting a worker). `fee_asked` is "asked me for money" in both directions. `underage` wording differs by target (below).

Codes are the stored values: `scam`, `fee_asked`, `inappropriate`, `underage`, `unpaid`, `other`. Labels are ARB strings, never stored.

### 2.2 The Report sheet (S12)

A bottom sheet, full height at 200 percent, scrollable, button bar pinned.

```
Report this job                       (title; person: "Report this person")
Pick the closest reason.              (help line)
( ) Looks like a scam
( ) Asked for money
( ) Not appropriate
( ) Someone looks under 18
( ) Did not pay
( ) Something else
Anything to add? (optional)           (multiline, 300 characters, counter)
Please leave out phone numbers. We remove them.
[ Send report ]                       (disabled until a reason is picked)
[ Cancel ]
```

- Radio list, whole row 48 dp, no reason preselected except `unpaid` from the paid card.
- Free text is optional except for `other` from Help. Client trims, caps 300 characters, and shows the live counter. A client check warns softly if it sees a digit run of 8 or more digits: "That looks like a phone number. We will remove it." It never blocks sending. The server is the real scrub: it strips any run that looks like a phone number (digits with spaces, dashes, plus signs, "O" for zero tricks, number words are best effort) and stores only the scrubbed text. The sheet never echoes the stored text back.
- The sheet never shows who else reported, how many reports exist, or the state of the target.
- Duplicate: the same reporter, same target and reason within 24 hours is accepted silently and the person sees the normal confirmation (do not reveal dedupe). Rate limit: 10 reports per day per account, then `reportErrLimit`.
- A target that no longer exists or is not visible to the reporter (closed, blocked, deleted): the server returns success shape and the app shows the normal confirmation. The reporter learns nothing about visibility. The row is stored against the id if it exists.

### 2.3 Confirmation

Replaces the sheet content, not a toast, so it can be read with TalkBack and at 200 percent.

```
Thank you. We have your report.
We look at every report. We may not be able to tell you what we decide.
Block this person too?               (shown only when the target is a person, or the job's employer)
[ Block ]  [ Not now ]
[ Done ]
```

- For a job target, the block offer reads "Block this employer too?".
- "Block" goes straight to the block confirmation (section 3.2), not around it.
- Focus moves to the title and TalkBack announces it. Done returns to the screen that opened the sheet, with the focus on the overflow button.

### 2.4 Auto-hold and founder ping (invisible to users)

Per BACKLOG: 3 distinct reporters whose accounts are 7 or more days old, each with a prior accepted application on that job, auto-hold the job pending review; fewer or newer reporters do not; established employers get a founder ping instead. User-facing effect: the employer sees the existing neutral "Under review" (S2 held wording). Nobody sees a report count. Reporters are never told a hold happened.

### 2.5 Underage

Label by target: job: "Asks for someone under 18" ; person: "Someone looks under 18". The sheet adds no extra questions. Server marks the report for admin quarantine action (section 8). No change in app behavior for the reported person until the admin acts.

## 3. Block

### 3.1 Where

Overflow menu entries on the surfaces in section 1 plus the confirmation offer after a report. There is no Block button on lists and no swipe to block, to avoid accidents.

Who can block whom: a worker can block an employer (from a job or booking) and an employer can block a worker (from an applicant or confirmed row). Blocking works across both spaces of one person (D19: one phone, one identity), so a blocked person is blocked in both spaces.

### 3.2 Confirmation sheet

```
Block {name}?                        (employer: business name; worker: first name and initial)
You will not see each other's jobs, applications or profile.
Any application between you is cancelled, and phone numbers stop working between you.
They will not be told that you blocked them.       (omit this line if founder prefers silence; see Q4)
[ Block ]   [ Cancel ]
```

- `Block` is the destructive button style (filled with the error colour and the word, never colour alone).
- Names never include phone numbers. A worker with an unconfirmed application is shown as the masked card name.
- If there is a Confirmed booking between the two people, a second block of text appears above the buttons, reading from the cancel tier rules (section 3.4).

### 3.3 What blocking does (user view)

For the blocker, immediately: the other person's jobs (if employer) vanish from feeds, search and detail; their applications vanish from the applicant list; their profile and ratings screens are not found; any open application between the two is cancelled; contact is revoked in both directions, including exception B compensation contact. The blocker sees a snackbar "{name} is blocked. You can undo this in Settings." (`blockDone`) with no undo button in the snackbar (see 3.5 for why).

### 3.4 Block with a Confirmed booking

This is the hard case. Default behavior (Q3):
- **Worker blocks employer, booking Confirmed:** the booking is cancelled with no reliability penalty to the worker (safety exit). If it starts in under 24 h, the worker's cancel is recorded as an excused safety cancel, not a late cancel. The employer sees the ordinary "A worker cancelled" outcome and the rescue push logic runs as for any cancel.
- **Employer blocks worker, booking Confirmed:** treated as an employer cancel under D15 tiers (more than 24 h nothing; 8 to 24 h logged; under 8 h 25 percent; under 2 h 50 percent; cap Rs 300). Compensation owed to that worker stays recorded, which the sheet states: "Booked workers starting in under 8 hours are owed part of the pay." The block sheet shows the amount line `blockOwes` when it applies. The blocked worker sees the booking as cancelled by the employer, the same words as any employer cancel. No block wording.
- In both cases the other side's notification text is the existing cancel text. No new strings reach the blocked person.

### 3.5 Unblock, and what unblock does not do

Settings > Blocked people (S11 row). Unblock restores visibility only. Cancelled applications and bookings stay cancelled; compensation owed stays owed. Contact revoked earlier stays revoked for those bookings. A snackbar with Undo is not used for block (a mistaken block that auto-restores would conflict with the cancelled application and the contact revocation). The unblock confirmation says so.

```
Blocked people                       (title)
Employers    (grouped heading, only if any)
  Anand Hardware           [ Unblock ]
Workers
  Meera K                  [ Unblock ]
```

- Row: name, small label "Employer" or "Worker", date "Blocked 3 Dec". No phone, no rating, no "Verified".
- Empty state: "You have not blocked anyone." with the line "If someone bothers you, open their job or profile and tap the three dots."
- Unblock confirm: title `Unblock {name}?`, body "You will see each other's jobs again. Applications we cancelled stay cancelled." Buttons "Unblock", "Cancel".
- A cap of 200 blocked people per account (config). At the cap the Block button shows `blockErrLimit`.

### 3.6 What the blocked person sees (identical to not-found)

| Blocked person does | They see | Same as |
|---|---|---|
| Opens a job of the blocker (deep link, old card, push) | "This job is no longer available" | Closed job |
| Lists jobs | The jobs are absent | Never existed or filled |
| Opens the blocker's profile or ratings | "We could not find this." | Missing id |
| Has an open application to the blocker | Row shows the standard "Job cancelled" or "Ended" state | An employer cancel |
| Tries to apply (race, cached card) | Same error as a closed job: `jobClosedErr` ("This job is no longer available") | Closed job |
| Tries to fetch contact | The contact function returns the same error as a missing contact window ("The call window has closed") for a worker, or the standard not-found for an employer | Closed window |
| Tries to report the blocker | Normal confirmation (section 2.2) | Any target |
| Pull to refresh | No error banner | n/a |

Error codes, timing and response sizes are the same as for those cases (the database test already planned for M-04 checks this). No "blocked" string exists in any ARB shown to another person.

## 4. Safety help line

Added to S14 Safety (Me > Safety) as the first block, and linked from the first-apply line "Pay is settled directly with the employer" (already present) and from the Report confirmation as a second text link "Need help right now?".

```
If you are in danger
Call 112 now. It is free and works on every phone.        [ Call 112 ]
Women's helpline 181.                                      [ Call 181 ]
Child helpline 1098.                                       [ Call 1098 ]
Cyber fraud, money lost online: 1930.                      [ Call 1930 ]
We are not an emergency service. We cannot send help to you.
```

- Each button opens the phone dialer with the number typed in (a dial intent). The app never places the call itself and needs no phone permission. Numbers are text, so they can be read and copied.
- The four numbers are national Indian lines; the founder must verify them again before the pilot (Q7). Config, not hard-coded, so they can change without a release.
- Below the block, existing tips stay (meet in public, never pay to get a job, do not share OTPs, tell someone where you are going).
- Wording rule: say "If you are in danger", never "emergency" as a feature we offer.

## 5. Terms and privacy

- Me > Settings > "Terms of use" and "Privacy notice" open S23, the same plain scrolling page used from S17. Title, version and date line, no accept button. Bundled text, so it works offline.
- Links also appear: in the Delete account first screen ("How we handle your data": Privacy notice), in Help, and in the store listing (outside the app).
- Placeholder text for now: the pilot build shows a top strip "Draft text. Not final." on S23 using a build flag `showLegalDraftStrip`. Release builds must fail a CI check if the placeholder marker is present (the "real users must never see placeholders" rule). The text itself is a short honest placeholder written by the founder, not the lawyer.
- Version shows from config (`terms_version`, `privacy_version`), as in S17.
- Open question for the lawyer, tracked not blocking: hosted public page for the privacy policy and the deletion web page (BACKLOG "Before real pilot").

## 6. Delete account (S15)

### 6.1 Entry and what is on screen

Me > Settings > Delete account. Same row for worker and employer spaces (one person, one account, D19). Style: text row with the error colour label, chevron, no icon-only.

### 6.2 Step 1: What will happen

```
Delete your account
Your account will close right away. Your details are deleted after 7 days.
You can change your mind during those 7 days.

What is deleted
 Your name, area, skills, business details and phone number.
 Your applications and jobs that are not finished.
What stays
 Ratings you gave and got stay, with your name removed.
 A short record that your number was used, so the number cannot start again with a clean history.
 Money owed for a late cancel stays on record until it is settled.   (shown only if it applies)

Read the Privacy notice
[ Continue ]  [ Keep my account ]
```

- The "short record" line is mandatory disclosure of the keyed phone hash (security H-07) in simple words and links to the Privacy notice.
- If the person has active bookings or jobs, the next block appears here (6.3), above the buttons.

### 6.3 Active bookings and jobs (shown when they exist)

Title: "You have {count} active jobs." with each row: job title, date and time, and one effect line from the tier rules.

Worker deleting:
- Confirmed booking starting in more than 24 h: "Cancelled. Counts as an early cancel."
- Confirmed booking starting in under 24 h: "Cancelled. Counts as a late cancel." (BACKLOG: recorded as a late cancel.) The sheet notes the employer may not find someone in time.
- Applied or backup: "Withdrawn."
- Mid-job today or finished but unpaid: the Delete button stays available, the row reads "Cancelled" and a note says the employer is told. No new reliability penalty beyond the late-cancel record.

Employer deleting:
- Open jobs with no confirmed worker: "Closed."
- Confirmed workers, D15 tiers: more than 24 h "No cost"; 8 to 24 h "Logged on your record"; under 8 h "You owe each worker 25 percent of the day's pay, up to Rs 300"; under 2 h "50 percent, up to Rs 300". Totals shown as "You would owe about Rs {amount}." using the sum, capped per worker.
- Link "Finish or cancel my jobs first" (opens My Posts) beside Continue. Copy is firm but not blocking: deletion is allowed (Q5).

Cancel tier numbers come from the same config as the cancel flow so the screen cannot disagree with it.

### 6.4 Steps 2 and 3: fresh OTP and final confirm

Step 2 "Confirm it is you": the app sends a new code to the phone on the account (masked in the screen as "+91 98xxxxx210": last 3 digits only; the phone number is never typed again or shown in full). The same six-box OTP field as login; resend after 30 s; 5 wrong codes lock the step for 10 minutes (`delErrLocked`). A login token timestamp is not accepted; the server requires an OTP issued for this purpose and used once within 10 minutes (BACKLOG: fresh OTP).

Step 3 final confirm (sheet over the success of step 2):

```
Delete my account?
This closes your account now and deletes your details on {date}.
[ Delete my account ]   [ Keep my account ]
```

`{date}` is today plus 7 days in the phone's local format ("28 Dec"). The destructive button is distinct in style and text, not a color-only cue. No typing "DELETE" (hostile on a low-end keyboard); the fresh OTP is the guard.

### 6.5 After deleting, and the grace period

Immediately: sessions revoked server-side; the app clears local data (draft, caches, tokens), shows the closing screen, then signs out.

```
Your account is closed.
Your details will be deleted on {date}.
To change your mind, log in with your number before then.
[ Done ]
```

During the 7 days:
- The account is inaccessible: jobs hidden, profile not found, no contact function works, applications gone, push tokens revoked, no alerts.
- Logging in with the number and a code reaches only the grace screen:

```
Your account is closing.
It will be deleted on {date}.
[ Keep my account ]   [ Log out ]
```

- "Keep my account" cancels deletion and restores profile and settings. It does not restore cancelled bookings, applications, jobs that were closed, or compensation recorded. It says so in the line under the button: "Jobs and applications we cancelled stay cancelled."
- After the date: the purge runs; a completeness test scans all tables for the user id (BACKLOG). Logging in with that number afterwards starts a fresh sign-up; the keyed hash only flags the number to the founder (not shown to the person) and does not show the person any message about history.
- No email or SMS is sent about the deletion; the push is revoked. The on-screen date is the only reminder (Q6).

### 6.6 What the other side sees

- A counterparty whose account was deleted: errors, not nulls. A worker with a booking is shown "This booking was cancelled" (existing cancel states). An employer sees "A worker cancelled" with normal reliability effect shown to staff only. A rating left by a deleted person shows as before but the name label reads "Former user" where a name was ever shown (slice 6 already shows only stars, tag, date).
- Contact function denies the next fetch in both directions (BACKLOG).

## 7. Errors, offline and slow states

All strings follow the existing `commonNoInternetKept`, `commonServerError`, `commonSlow` patterns.

| Situation | Behavior |
|---|---|
| Report, Block, Unblock, Delete offline | The primary button stays; tap shows the sheet error `commonNoInternetKept` (selections and typed text are kept). Nothing is queued. |
| Server error | `commonServerError`, text kept, Retry |
| Slow (over 8 s) | `commonSlow` under the spinner; button stays disabled while pending, double tap does not send twice |
| Report rate limit | `reportErrLimit` |
| Block cap | `blockErrLimit` |
| Delete: wrong OTP | `delErrCode` "That code is not right. Try again." |
| Delete: expired OTP | `delErrExpired` "That code has expired. Send a new one." |
| Delete: too many tries | `delErrLocked` |
| Blocked list fails to load | Error with Retry, no stale list shown as current |
| Block or report target gone | Treated as success (no leak), see 2.2 |
| Delete while a booking changes under you | The summary is rechecked on confirm; if it changed: `delErrChanged` "Your jobs changed. Check them and try again." and Step 1 reloads |
| App killed mid-delete | The server state is the truth. If the final step succeeded the next launch finds a revoked session and shows the signed-out login; if not, the person restarts at Step 1 |

## 8. Admin site needs (admin-web)

Existing screens: dashboard, held, categories, cancels, compensation, employers, employerReview, metrics, disputes, audit. Backlog marks the reports queue and user ban screens as deferred (S8 SQL); the minimum recommended for S7 is below (Q8).

1. **Reports queue** (new `screens/reports.ts`): rows by target with reason code, counts of distinct reporters, whether auto-hold fired, age. Detail shows scrubbed free text (never phones), the target summary (job or masked person), reporters as masked ids only, and the history on the target. Actions with the existing fresh-TOTP rule: dismiss, hold or remove job (existing `admin_remove_job` and hold), warn employer (a note, not a message), set "flag employer" (founder ping), ban or restore user (S8 function, needs backend), quarantine for underage (purge photos, keep minimal record).
2. **Founder ping list**: established employers reported (instead of auto-hold), shown at the top of the queue.
3. **Underage queue**: reason `underage` reports, with quarantine action and a confirmation.
4. **Deletions panel** (read-only): accounts in the 7-day grace, purge date, purge run result and the completeness-test result; failed purges highlighted. Never shows phone or profile data.
5. **Blocks counts** on user detail: count only, "blocked by n people" (never who). Admin can see a count but not use it as a ban rule.
6. **Dashboard tile**: open reports, underage open, accounts closing.
7. Audit entries for every action (existing append-only audit).
8. Copy rules: admin copy never says "Verified"; the existing employer approval wording is unchanged.

## 9. Accessibility and 200 percent text

- Overflow menu button: 48 dp, label "More options for {title}", state announced when the menu opens; items read as "Report this job, button".
- Report sheet: radio group semantics ("Reason, 3 of 6, not selected"), the title announced on open, focus order: title, help line, reasons, note, counter, Send, Cancel. The note field has a label and a hint, not just a placeholder.
- At 200 percent the sheet scrolls, the button bar is pinned and wraps to two lines, labels wrap and never truncate. The block confirmation, delete steps and the blocked list rows wrap; the Unblock button drops below the name when needed (stacked layout).
- Delete: step changes announce "Step 2 of 3, confirm it is you". OTP boxes behave as one field (existing). Error text is a live region. Destructive buttons are marked by text and icon, not colour alone.
- Danger call buttons are 48 dp, read as "Call 112, button, opens the phone app".
- The blocked list item announces "Anand Hardware, employer, blocked 3 December. Unblock button."
- No timeouts shorter than 30 seconds on any of these screens except the 10 minute OTP.
- Touch targets and contrast follow the design tokens (4.5:1 text, 3:1 focus ring).

## 10. Exact English strings (ARB)

```
"reportMenuJob": "Report this job",
"reportMenuEmployer": "Report this employer",
"reportMenuPerson": "Report this person",
"reportMenuProblem": "Report a problem",
"reportMoreOptions": "More options for {title}",
"reportTitleJob": "Report this job",
"reportTitlePerson": "Report this person",
"reportTitleProblem": "Report a problem",
"reportHelp": "Pick the closest reason.",
"reportReasonScam": "Looks like a scam",
"reportReasonFee": "Asked for money",
"reportReasonInappropriate": "Not appropriate",
"reportReasonUnderagePerson": "Someone looks under 18",
"reportReasonUnderageJob": "Asks for someone under 18",
"reportReasonUnpaid": "Did not pay",
"reportReasonOther": "Something else",
"reportNoteLabel": "Anything to add? (optional)",
"reportNoteLabelRequired": "Tell us what happened",
"reportNoteHint": "Please leave out phone numbers. We remove them.",
"reportNoteCount": "{count} of 300",
"reportNoteLooksPhone": "That looks like a phone number. We will remove it.",
"reportSend": "Send report",
"reportCancel": "Cancel",
"reportDoneTitle": "Thank you. We have your report.",
"reportDoneBody": "We look at every report. We may not be able to tell you what we decide.",
"reportBlockOfferPerson": "Block this person too?",
"reportBlockOfferEmployer": "Block this employer too?",
"reportBlockOfferYes": "Block",
"reportBlockOfferNo": "Not now",
"reportDone": "Done",
"reportNeedHelp": "Need help right now?",
"reportErrLimit": "You have sent many reports today. Try again tomorrow.",
"reportContactLink": "Report a problem",
"blockMenuPerson": "Block this person",
"blockMenuEmployer": "Block this employer",
"blockTitle": "Block {name}?",
"blockBody": "You will not see each other's jobs, applications or profile.",
"blockBody2": "Any application between you is cancelled, and phone numbers stop working between you.",
"blockBodySilent": "They will not be told that you blocked them.",
"blockOwes": "Booked workers starting in under 8 hours are owed part of the pay.",
"blockWorkerSafety": "You can leave this booking without it counting against you.",
"blockConfirm": "Block",
"blockCancel": "Cancel",
"blockDone": "{name} is blocked. You can undo this in Settings.",
"blockErrLimit": "You have blocked as many people as we allow. Unblock someone first.",
"blockedTitle": "Blocked people",
"blockedEmployers": "Employers",
"blockedWorkers": "Workers",
"blockedRoleEmployer": "Employer",
"blockedRoleWorker": "Worker",
"blockedOn": "Blocked {date}",
"blockedUnblock": "Unblock",
"blockedUnblockTitle": "Unblock {name}?",
"blockedUnblockBody": "You will see each other's jobs again. Applications we cancelled stay cancelled.",
"blockedUnblockConfirm": "Unblock",
"blockedEmptyTitle": "You have not blocked anyone.",
"blockedEmptyBody": "If someone bothers you, open their job or profile and tap the three dots.",
"blockedLoadFailed": "Could not load this list. Try again.",
"safetyHelpTitle": "If you are in danger",
"safetyHelp112": "Call 112 now. It is free and works on every phone.",
"safetyHelp181": "Women's helpline 181.",
"safetyHelp1098": "Child helpline 1098.",
"safetyHelp1930": "Cyber fraud, money lost online: 1930.",
"safetyHelpCall": "Call {number}",
"safetyHelpNote": "We are not an emergency service. We cannot send help to you.",
"legalTermsRow": "Terms of use",
"legalPrivacyRow": "Privacy notice",
"legalDraftStrip": "Draft text. Not final.",
"legalVersionLine": "Version {version}, {date}",
"delRow": "Delete account",
"delTitle": "Delete your account",
"delIntro": "Your account will close right away. Your details are deleted after 7 days. You can change your mind during those 7 days.",
"delGoneHeading": "What is deleted",
"delGoneBody": "Your name, area, skills, business details and phone number. Your applications and jobs that are not finished.",
"delStaysHeading": "What stays",
"delStaysRatings": "Ratings you gave and got stay, with your name removed.",
"delStaysHash": "A short record that your number was used, so the number cannot start again with a clean history.",
"delStaysOwed": "Money owed for a late cancel stays on record until it is settled.",
"delPrivacyLink": "Read the Privacy notice",
"delContinue": "Continue",
"delKeep": "Keep my account",
"delActiveTitle": "{count, plural, =1{You have 1 active job.} other{You have {count} active jobs.}}",
"delActiveWorkerEarly": "Cancelled. Counts as an early cancel.",
"delActiveWorkerLate": "Cancelled. Counts as a late cancel.",
"delActiveWorkerWithdrawn": "Withdrawn.",
"delActiveEmployerClosed": "Closed.",
"delActiveEmployerFree": "No cost.",
"delActiveEmployerLogged": "Logged on your record.",
"delActiveEmployerOwes25": "You owe each worker 25 percent of the day's pay, up to Rs {cap}.",
"delActiveEmployerOwes50": "You owe each worker 50 percent of the day's pay, up to Rs {cap}.",
"delActiveEmployerTotal": "You would owe about Rs {amount}.",
"delActiveLateNote": "The employer may not find someone in time.",
"delFinishFirst": "Finish or cancel my jobs first",
"delOtpTitle": "Confirm it is you",
"delOtpBody": "We sent a code to the number ending {last}. Enter it to continue.",
"delOtpResend": "Send a new code",
"delOtpResendIn": "Send a new code in {seconds} s",
"delStep": "Step {n} of 3",
"delErrCode": "That code is not right. Try again.",
"delErrExpired": "That code has expired. Send a new one.",
"delErrLocked": "Too many tries. Wait 10 minutes and try again.",
"delErrChanged": "Your jobs changed. Check them and try again.",
"delConfirmTitle": "Delete my account?",
"delConfirmBody": "This closes your account now and deletes your details on {date}.",
"delConfirmButton": "Delete my account",
"delClosedTitle": "Your account is closed.",
"delClosedBody": "Your details will be deleted on {date}. To change your mind, log in with your number before then.",
"delGraceTitle": "Your account is closing.",
"delGraceBody": "It will be deleted on {date}.",
"delGraceKeep": "Keep my account",
"delGraceLogout": "Log out",
"delGraceNote": "Jobs and applications we cancelled stay cancelled.",
"delGraceKept": "Welcome back. Your account is open again.",
"commonNotFound": "We could not find this.",
"jobClosedErr": "This job is no longer available."
```

`commonNotFound` and `jobClosedErr` may already exist under other keys; reuse the existing ones and do not add duplicates. `commonNoInternetKept`, `commonServerError`, `commonSlow` are reused as is. Remove `paidNotYetClosedSoon` when S7 lands.

## 11. Priority order for the build

1. Backend: reports, blocks, deletion state machine, purge job, keyed phone hash, uniform errors, contact denial (and database tests for M-04 uniformity).
2. App: Report sheet and confirmation, overflow menus, switch on slice 6 buttons.
3. App: Block, blocked list, block with booking logic.
4. App: Delete flow and grace screen.
5. App: Safety help block, terms and privacy rows, draft strip and release CI check.
6. Admin: reports queue, underage queue, deletions panel, dashboard tile.
7. Review demo login on a non-production build; security pass and milestone gate.

## 12. Founder questions with recommended defaults

1. **Report reason list.** Six codes: scam, asked for money, not appropriate, under 18, did not pay, something else. Default: yes, as listed. `unpaid` is shown only to the worker side.
2. **Free text in reports.** Optional, 300 characters, phone numbers removed by the server. Default: yes.
3. **Block with a Confirmed booking.** Worker blocks employer: no reliability penalty. Employer blocks worker: D15 compensation tiers apply to the employer. Default: as in 3.4.
4. **Should the block sheet say "They will not be told"?** Default: yes, it reassures people and costs nothing.
5. **Employer with unpaid compensation deletes the account.** Default: allowed, but the owed record stays (amount and worker) until settled, disclosed in the delete screen and Privacy notice. Lawyer to confirm.
6. **No email or SMS about deletion; only the on-screen date.** Default: yes, no outbound message (we do not hold an email).
7. **Helpline numbers 112, 181, 1098, 1930.** Default: show all four, stored in config, verified by the founder before the pilot.
8. **Admin site scope for S7.** Default: build the reports queue, underage queue, deletions panel and a dashboard tile now (about 1 to 2 days); ban and restore stay in S8 SQL.
9. **Legal text.** Default: short plain placeholder with the "Draft text. Not final." strip on test builds; a CI check fails any release build that still has the placeholder marker.
10. **Grace period login.** Default: logging in during the 7 days shows only "Keep my account" or "Log out"; restoring does not undo cancelled bookings.
11. **Reports per day and blocks cap.** Default: 10 reports per day, 200 blocked people.
12. **Block entry from list cards (swipe or long press).** Default: no, overflow menu only, to prevent accidents.
13. **Delete wording on the Help row.** Default: "Delete account" in Settings only; Help links to it.
14. **Review demo login.** Default: non-production build only, fixed test OTP on a test phone number; no visible UI change.
