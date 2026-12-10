# Employer approval before posting: UX plan (2026-12-10)

Planning only. Founder decisions of 2026-12-10: an employer cannot post until the team approves them (the team phones first). An approved employer who changes name or location is checked again before they can post.

Where this differs from UX_FLOWS (2.1.10, 2.9, 15.10, 16.2) and ADMIN_SITE_UX 4.5, this file wins once approved. Backend work is covered by a separate gap analysis; section 8 only lists what this UX needs. Defaults marked (Qn) are in section 10.

## 1. Rules

1. Approval is **permission to post**. It is not a badge. Workers never see "Verified", "approved" or "being checked".
2. The server decides. The app shows the status and never lets a stale screen post.
3. Waiting is never a dead end: the employer can write a draft, edit details, switch to finding work and call the team.
4. A new or changed name or place is **not shown to workers** until the team approves it.
5. Never post automatically after approval. The employer taps "Post job".
6. No ID documents, no Aadhaar, no photos of people or homes. The app and the call never ask for them.

## 2. States

| State | How it starts | Can post | Leaves by |
|---|---|---|---|
| `waiting` | Hiring details sent | No | Approve, reject |
| `approved` | Team approves | Yes | Checked change, suspension |
| `rejected` | Team rejects with a reason | No | Send again (not for every reason) |
| `recheck` | Approved employer saves a checked change | No | Approve, reject |
| `recheck_rejected` | Team rejects the change | No | Fix and send again, or use old details |
| suspended (account) | Team suspends | Nothing works, both spaces (D19) | Team lifts it |

"We could not reach you" is not a state or a rejection. It is a line on `waiting` or `recheck`.

Order when several apply: suspended, then approval, then money owed (E16).

**Checked changes:** business or person name; pin moved more than 50 m; address text (ignoring case and spaces); kind of employer (Q3). Not checked: the place of a single job ("Another place" in E03, Q5).

## 3. What each screen shows

### 3.1 After sign-up (new screen E20, once)

E01's button becomes "Send for checking" (setup variant S21: the same). E20 follows, then My Posts. It is not shown again; the My Posts card carries the status.

```
+--------------------------------+
| (clock) Waiting for            |
| verification by our team       |
| We will call +91 98765 43210   |
| within one working day.        |
| Our hours: Mon to Sat,         |
| 9 AM to 6 PM.                  |
| On the call we ask:            |
|  - what work you hire for      |
|  - where your place is         |
| We never ask for ID or Aadhaar.|
| [     Write a job now      ]   |
| [     Go to my posts       ]   |
+--------------------------------+
```

No drawing, no celebration, no progress bar.

### 3.2 Tabs by state

| State | My Posts | Post (centre) | Alerts | Me |
|---|---|---|---|---|
| `waiting` | Status card on top; empty list with "Write a job" | E03 opens; draft only (3.3) | "No alerts yet" | "Hiring details" row with status word "Waiting"; edit allowed |
| `approved` | Normal. One-time card "You are approved" | Normal | Unchanged | No status word |
| `rejected` | Card with reason and actions | E03 opens; draft only | Unchanged | Status word "Not approved"; edit allowed |
| `recheck` | Card "Checking your new details"; **all existing jobs listed and usable** | E03 opens; draft only | Unchanged | Status word "Checking"; details show the new values and "Workers still see your old details." |
| `recheck_rejected` | Card with reason; existing jobs usable | E03 opens; draft only | Unchanged | Status word "Change not approved" |
| suspended | Full-screen account explanation replaces all tabs (existing `blockedTitle`, `blockedBody`, plus "Call us") | | | |

The Post tab stays enabled in every non-suspended state. A greyed tab explains nothing. The status card is an icon, a word and a sentence, never colour alone; it is the first focus after the heading and cannot be dismissed (except the approved card).

### 3.3 Draft while waiting

- E03 is the normal form with one info row on top (`approvalDraftBanner`). "Preview and post" is labelled "Preview".
- E05 shows the card as usual. "Post job" is disabled with the reason line `approvalPostReason`. A second button "Done" returns to My Posts. Snackbar: "Draft saved on this phone."
- Existing draft rules hold: on this phone only, one draft, 7 days, a passed date becomes Tomorrow, cleared at log out. The team does not see it.
- After approval the card offers "Open my draft", which opens E03 with the draft.
- If the server refuses a post because status changed (stale screen), keep the draft, refresh status, show the card.

### 3.4 Rejected, and sending again

The card shows one fixed sentence per reason code. The admin's note is never shown.

| Code | Employer sees | Actions |
|---|---|---|
| `wrong_details` | `approvalReasonDetails` | Fix details, Call us |
| `wrong_place` | `approvalReasonPlace` | Fix details, Call us |
| `cannot_confirm_business` | `approvalReasonConfirm` | Fix details, Call us |
| `unsuitable_business` | `approvalReasonWork` | Call us |
| `duplicate_account` | `approvalReasonDuplicate` | Call us |
| `other` | `approvalReasonOther` | Fix details, Call us |

"Fix details" opens E01 prefilled with the button "Send again" (enabled even with no edit, since the team may have been wrong). It returns to `waiting` with a new one-day promise. After 3 rejections only "Call us" shows.

### 3.5 Warning before saving a checked change

Applies only in `approved`. The edit screen shows `approvalEditNote` above the button. On Save, if a checked field differs, a dialog appears **before** anything is sent:

```
+--------------------------------+
| Posting will pause             |
| You changed: name, place.      |
| We will call you to check.     |
| Until then you cannot post     |
| new jobs.                      |
| Your jobs and booked workers   |
| stay as they are.              |
| [      Keep editing        ]   |
| [   Save and pause posting ]   |
+--------------------------------+
```

"Keep editing" takes first focus; both buttons have equal size. Unchecked edits save with no dialog. In `waiting`, `recheck` or rejected states there is no dialog, because posting is already off. Saving needs a connection; nothing is queued.

### 3.6 Existing jobs and workers during a re-check

| Item | Rule (Q4) |
|---|---|
| Live and filled jobs | Stay as they are, including their own saved place |
| Name workers see | The last approved name, on every job, until the new one is approved |
| New applications and accepting | Allowed |
| Confirmed workers | Keep address, landmark and contact. They are told nothing |
| Cancel, remove, attendance, pay, ratings | Unchanged, including late-cancel tiers |
| Edit job (E10) | Time, pay and details allowed. Changing the place is off: `approvalEditPlaceOff` |
| New post | Blocked |

A rejected change does not remove jobs. If the team believes a job is unsafe, they remove it or suspend the account. "Use my old details" restores the last approved name and place and returns to `approved` at once.

Suspension is different: contact closes at once (existing rule, section 8). The team must phone any confirmed workers; add this step to the runbook.

## 4. Time promise and how the employer learns the result

- Promise: "We will call within one working day." Default working time: Monday to Saturday, 9 AM to 6 PM IST, not public holidays (Q6). Hours come from config, not code.
- There is **no push, SMS or in-app message** today. So:
  1. **The call is the notice.** The team approves or rejects during or just after the call and says: "Open the app and pull down."
  2. The app re-reads status on open, on return, on pull down, and every 60 seconds while My Posts is in front.
  3. A change shows the new card on My Posts and is announced to a screen reader.
- Never write "We will tell you in the app" or "We will send a message".
- **No answer:** try 3 times over 2 working days (Q7). After a logged attempt the card adds `approvalMissed` with "Call us".
- **Late:** after one working day with no logged attempt, the card shows `approvalLate` with "Call us".
- "Call us" needs a team phone number, which the app does not have yet (Q8). Without one, hide the button and the "Call us" sentences.

## 5. Households

Same states and the same approval. Differences:

- Never say "shop" or "business" to a household. Use the `Home` strings.
- Workers still see only "Home in {area}" and an approximate circle. Approval never changes that.
- The call asks what work they need help with and for a landmark near the home. No visit is required and no photo is asked for.
- A name change still triggers a re-check although workers do not see the name before confirmation (the confirmed worker does).
- Changing kind from Household to a business would publish an exact address, so it is a checked change.

## 6. Strings (ARB keys, English)

Shared and status:

| Key | English |
|---|---|
| approvalSend | Send for checking |
| approvalSendAgain | Send again |
| approvalStatusWaiting | Waiting |
| approvalStatusRejected | Not approved |
| approvalStatusRecheck | Checking |
| approvalStatusRecheckRejected | Change not approved |
| approvalWaitingTitle | Waiting for verification by our team |
| approvalWaitingBody | We will call {phone} within one working day. |
| approvalHours | Our hours: {hours}. |
| approvalHoursValue | Monday to Saturday, 9 AM to 6 PM |
| approvalAsk | On the call we ask what work you hire for and where your place is. |
| approvalAskHome | On the call we ask what help you need and where your home is. |
| approvalNoId | We never ask for ID or Aadhaar. |
| approvalWriteNow | Write a job now |
| approvalGoPosts | Go to my posts |
| approvalWriteJob | Write a job |
| approvalCardWaiting | You can post after our team approves you. |
| approvalMissed | We called but could not reach you. We will try again. Or call us. |
| approvalLate | This is taking longer than we said. Call us. |
| approvalCallUs | Call us |
| approvalApprovedTitle | You are approved |
| approvalApprovedBody | You can post jobs now. |
| approvalOpenDraft | Open my draft |
| approvalClose | Close |

Draft:

| Key | English |
|---|---|
| approvalDraftBanner | You can write your job now. You can post it after approval. |
| approvalPreview | Preview |
| approvalPostReason | You can post after our team approves you. |
| approvalDraftDone | Done |

Rejected:

| Key | English |
|---|---|
| approvalRejectedTitle | We could not approve you yet |
| approvalRejectedFinalTitle | We could not approve this account |
| approvalReasonDetails | Some of your details did not match what we heard. |
| approvalReasonPlace | We could not find your place at the pin. Check the pin and address. |
| approvalReasonConfirm | We could not confirm your business. Check your details. |
| approvalReasonConfirmHome | We could not confirm your home. Check your details. |
| approvalReasonWork | We cannot list this kind of work. |
| approvalReasonDuplicate | You already have another account. |
| approvalReasonOther | Call us to find out what to fix. |
| approvalFix | Fix details |

Change and re-check:

| Key | English |
|---|---|
| approvalEditNote | Changing your name, kind or place pauses posting until we check it. |
| approvalWarnTitle | Posting will pause |
| approvalWarnChanged | You changed: {fields}. |
| approvalFieldName | name |
| approvalFieldKind | kind |
| approvalFieldPlace | place |
| approvalWarnBody | We will call you to check. Until then you cannot post new jobs. |
| approvalWarnJobs | Your jobs and booked workers stay as they are. |
| approvalWarnKeep | Keep editing |
| approvalWarnSave | Save and pause posting |
| approvalRecheckTitle | Checking your new details |
| approvalRecheckBody | We will call {phone} within one working day. Your jobs stay as they are. |
| approvalOldShown | Workers still see your old details. |
| approvalEditPlaceOff | You can change the place after we check your new details. |
| approvalRecheckRejectedTitle | We could not approve your change |
| approvalUseOld | Use my old details |
| approvalUsedOld | Your old details are back. You can post now. |

`{fields}` is built from whole localised words with a list formatter, not string joining. `{phone}` is the employer's own number.

Existing strings to change:

| Key | New text |
|---|---|
| employerNoteReview | Our team calls you before you can post. |
| heldBody | We are checking this job before workers see it. Your job is saved. |
| previewNoteFirst, previewNoteStillChecked, postExpoFirst | Remove if Q1 default is accepted |

## 7. Admin site

**Queue** (`/employers`, renamed "Employers to approve"):
- Filters: New, Changed details, Could not reach, Not approved. Default view: New and Changed together, oldest due first.
- Columns: name, type, area, kind of request ("New" or "Change"), waiting time, due, call attempts. "Due soon" and "Late" are words with icons.
- Dashboard tile shows the count and how many are late.

**One request** (`/employers/:id`, moves from v1.1 to now):
- Details: name, type, address text, exact pin with a map link, masked phone with the audited reveal. The reveal and the address must also work for a change request (today refused for verified employers). Address and pin views are audited (Q2).
- **What changed** (change requests): a table Field, Approved before, New. Pin shows distance moved ("Moved 1.2 km") and two map links. Number of live jobs and confirmed workers.
- **Call checklist** (all three ticked to enable Approve):

| Check | Business | Household |
|---|---|---|
| 1 | The owner or manager answered the registered number | The person answered the registered number |
| 2 | The shop exists at the pin (ask what is next door; compare with the map) | The home is near the pin (ask for a landmark) |
| 3 | They said what work they hire for, and it is allowed | They said what help they need, and it is allowed |

- Line under the checklist: "Do not ask for ID, Aadhaar or photos."
- Actions: **Approve** (dialog with effects), **Not approved** (reason code required, preview of the exact sentence the employer sees, optional private note, no phone numbers), **Could not reach** (logs time of attempt, stays in queue).
- After Approve or Not approved, the success line says: "Tell them to open the app and pull down."
- Assisted flag and the audit rules stay as today.
- Old copy to remove: "Their first job is still checked. They are not told why."
- Runbook Q1, V and X snippets need the same states and reason codes.

## 8. What this UX needs from the backend

- One status for the owner: state, reason code, requested at, last call attempt, previous approved values.
- Posting refused with one stable code (for example `EMPLOYER_NOT_APPROVED`), plus the same block on moving a job's place in a re-check.
- Approved snapshot of name, kind, address and pin; workers read the snapshot.
- "Use my old details" and "send again" calls.
- Admin: call-attempt log, new reason codes (replace `not_met`), reveal for change requests.
- Existing accounts: already verified become `approved`; all others become `waiting`. Open or held jobs of unapproved accounts need a one-time team decision before release.

## 9. Tests to cover

Each state on all four tabs; draft kept across approval; stale approved screen refused by server; warning only for checked fields and only when approved; old name shown to workers during re-check; confirmed worker unaffected; reject codes with and without "Fix details"; household strings; no "Verified" in any worker screen or accessibility tree; status card readable at 200 percent.

## 10. Founder questions (recommended default)

| # | Question | Default |
|---|---|---|
| Q1 | After a phone approval, is the first job still held, and do new-employer limits stay? Today "verified" means met in person and also lifts the limits | No first-job hold (the text check still holds risky jobs). Keep the new-employer limits, the "Yes, I'm coming" number rule and the approximate pin until the first job is done or the team has met them. So approval and "verified" are two separate things |
| Q2 | May the admin see the address and exact pin to check them (today hidden)? | Yes, only on the approval page, recorded in the audit log |
| Q3 | Does changing the kind of employer also need a re-check? | Yes |
| Q4 | During a re-check, do live jobs stay up and can applicants be accepted? | Yes to both, showing the old approved name |
| Q5 | Does a different place for one job need approval? | No. Caterers and event organisers need it. Review later if misused |
| Q6 | Working hours for the one-day promise | Monday to Saturday, 9 AM to 6 PM, not public holidays |
| Q7 | How many call attempts, and may the team send a WhatsApp or SMS by hand if there is no answer? | 3 attempts over 2 working days, then one manual message. Stay `waiting`, never auto-reject |
| Q8 | Which phone number does "Call us" use? | One dedicated team number, answered in the same hours, set in config |
| Q9 | Households: is the phone call enough? | Yes |
