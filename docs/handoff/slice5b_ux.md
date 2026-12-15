# Slice 5b UX plan: notifications, reminders, "Still coming?", same-day rescue

Status: PLAN ONLY (2026-12-15). Nothing here is built. Written for the founder to approve and for the mobile builder and backend architect to build from. A backend gap analysis is written separately; where this plan needs something from the backend it says "needs backend" and the gap note should pick it up.

Sources read: BACKLOG "Slice 5b" (lines 681 to 694), DECISIONS D9, D11, D15, D17, D19, D22, D28 to D30, UX_FLOWS 2.17, 3.8, 7.2, K16/K17/K19 block (lines 1150 to 1189), 2.20.9, 10.4, open questions 7, 13, 39, 56, handoff/employer_approval_ux.md, the existing ARB voice, and the two Alerts screens (`mobile/lib/features/seeker/alerts_screen.dart`, `mobile/lib/features/employer/employer_alerts_screen.dart`). Today both are an `EmptyState` only, with no list, no badge and no state.

## 0. Principles (apply to everything below)

1. **The in-app Alerts list is the truth. Push is a courtesy.** Every event writes a row in the same transaction (BACKLOG). A phone with push off, blocked by battery saving, or offline still sees everything on opening the app. No screen may ever say or imply "you will get a message" as a promise. Wording says what the app shows, not what it will send, except where a push is built and tested (see 8).
2. **One text, two places.** The push title and body are exactly the row's title and body. One key pair per event (`notif<Event>Title`, `notif<Event>Body`). No separate "context line".
3. **Plain English, short.** Title 38 characters or fewer, body 120 or fewer, so it fits two lines on a small phone and survives 200% text. Sentence case, no exclamation marks, no emoji, "Rs 150" not the rupee glyph (matches existing ARB).
4. **Absolute times, never relative ones, inside pushes.** A push is frozen when sent and may be read hours later. Use "Sat 9 AM" or "today 9 AM", never "in 3 hours". In-app rows can show relative age ("2 h ago") for the time of the alert itself only.
5. **Privacy, always.** No phone numbers. No street address, landmark or pin. Employer shown as the display label workers already see ("Hotel Anand", or "Home in Nagampadam" for a household, never a household's name before confirmation). Workers shown to employers as first name and initial ("Arun K.", D28). Never the cancel reason, the rejection reason, or the team's note. Server scrubs any run of 6 or more digits from `{job}` before sending (defence in depth; the job text check already holds risky titles).
6. **Never a stale prompt.** A tap opens the screen in its current state. If "Still coming?" was already answered, the screen shows the answer, not the question.
7. **Two spaces stay separate (D19).** A worker-space event never appears in the Hiring Alerts list and vice versa (rows carry a `space`). See 1.6 for a push that arrives for the space you are not in.

## 1. The Alerts tab (S09, both spaces)

### 1.1 Layout

```
Alerts                         [Mark all read]   <- text button, only when unread > 0
+------------------------------------------------+
| (banner, only if phone alerts are off, see 2.4) |
| Today                                           |
| (o) You are confirmed                      (.)  |
|     Tea stall helper, Sat 9 AM.   New    2 h ago|
| (o) Still coming?                               |
|     Tea stall helper, Sat 9 AM.        Yesterday|
| Earlier                                         |
| ...                                             |
+------------------------------------------------+
```

- Day headers: "Today", "Yesterday", then "Sat 12 Dec" (IST). Rows newest first.
- Row = kind icon in a tinted chip (seeker lime tint, employer blue tint, D18), title (semi-bold when unread), body (up to 3 lines, wraps freely at 200%), age at the bottom right (stacks under the body at 200%).
- **Unread** = a filled dot at the row's trailing edge **plus the word "New"** (never colour alone). Read rows lose the dot and word and drop to regular weight.
- Whole row is one tap target, at least 64 dp tall.
- Pull down to refresh. Refresh on open, on return to app, and every 60 s while the tab is in front (same rule as 2.19.0, config `apply.refresh_seconds`). Paging: 30 rows per page, loads the next page when scrolling near the end (keyset by created time and id). Skeleton rows on first load.
- Retention: the server keeps 30 days and at most 200 rows per user per space; a footer line at the end of the list says "Alerts older than 30 days are removed." (`alertsFooter`).
- Last page cached on the phone so the tab opens instantly offline; cache cleared at log out (shared-device rule, BACKLOG).

### 1.2 Unread count and badge

- The bell tab shows a count badge (1 to 9, then "9+"). Source: server `unread_count` per space, read with the list call and on every 60 s poll. Semantics label already exists: `alertsBadgeSemantics`.
- Opening the tab does **not** mark anything read (otherwise the count vanishes before the person has looked at it).
- A row is marked read when tapped (before navigating). "Mark all read" marks every row in this space. After it, announce "All alerts marked read" and focus stays on the tab title. Read state is stored on the server, so it survives reinstall and a second phone.
- Mark read is idempotent and works offline (queued once, replayed on reconnect; the only write queue in this slice, small and safe).
- Optional per-row TalkBack custom action "Mark as read" (no swipe gestures; keep it keyboard and screen-reader reachable).

### 1.3 Empty state

Keep the existing `EmptyState`: title `alertsEmptyTitle` "No alerts yet". Body stays `emptyAlertsBody` "We will tell you when something changes." (worker) and `emptyEmployerAlertsBody` "You will see replies to your posts here." (employer). Note: the worker body now becomes true. The banner in 2.4 still shows above the empty state if phone alerts are off.

### 1.4 Loading and error

Skeleton rows while loading. If the call fails and a cache exists, show the cache with one line "Could not refresh. Pull down to try again." (`alertsRefreshFailed`). If no cache, use the existing generic error state with Retry. Never an empty "No alerts yet" for an error.

### 1.5 Tap-through (deep link) by event

Screen ids are the ones in UX_FLOWS. The builder confirms current route names; where a target no longer exists or is no longer visible to the person, open the nearest list and show a snackbar "That job is no longer available." (`alertTargetGone`).

| Event | Opens |
|---|---|
| Confirmed (worker) | K09 booking detail; for a new employer the K19 "Yes, I'm coming" sheet over it |
| Standby, Swapped to standby | K09 (Standby view) |
| Rejected | K08 My Jobs, Closed chip |
| Promoted from standby | K17 "A spot opened" sheet over K09 |
| Still coming? and its nudge | K16 sheet over K09 (or K09 showing the answer if already answered) |
| Reminder (3 h, soon, "Yes" waiting, employer "Remind") | K09 |
| Job cancelled, Removed (with or without owed) | K09 closed view; owed card K15 on top when owed; the rescue line and "Find jobs" button |
| Compensation owed (standalone), employer says paid, settled | K15 owed card on K09 |
| Job changed (re-confirm), edit expired | K18 review screen (or closed K09 for expired) |
| Rescue (merged into cancel and removal, see 5) | Jobs tab with the "Same-day work for you" group at the top |
| Application received, applicant cancelled, no reply, backup confirmed | E08 applicant list for that job |
| Worker said yes | E08, that worker's row |
| Attendance +24 h, +48 h | E12 mark attendance for that job |
| Job closed automatically | Job detail, closed view |
| Edit answers (accepted, declined, expired) | E08 (confirmed list) |
| Compensation received, settled, "you owe" | E15 compensation screen |
| Job held, released, removed | My Posts, that job's card |
| Approval: approved, rejected, re-check results, missed call, hiring paused | My Posts with the status card on top (employer_approval_ux 3.2) |

### 1.6 Push for the space you are not in

A tap on a push whose row belongs to the other space must not silently switch (D19: the switch is a deliberate act). Show a sheet: title "This is for your Hiring space" / "This is for your Finding work space" (`switchSpaceTitleHiring`, `switchSpaceTitleWork`), body "Switch to see it." (`switchSpaceBody`), buttons "Switch" and "Not now". "Switch" reuses the Me-tab switch action and then opens the target. Also: a small dot on the Me tab while the other space has unread alerts, with a line on the Alerts tab "{n} new in Hiring" / "{n} new in Finding work" that opens the same sheet (`alertsOtherSpaceLine`). If the user is logged out when a push is tapped: sign in first, then open the target only if the row belongs to the signed-in user, else open Alerts.

### 1.7 App in front

When the app is open, no system notification appears. The bell count updates and the affected card gets the existing neutral "Updated" dot. TalkBack gets one polite announcement: "New alert: {title}". Exception: a due "Still coming?" and a due re-confirm show as a card at the top of K08 and K09 (already planned in 2.20.4 for re-confirm).

## 2. Permission, battery, and the denied state

### 2.1 When we ask (Android 13 and up needs a runtime permission; below 13 it is already granted)

Never at launch, never at sign-up (UX_FLOWS 2.17, question 13). Ask only right after the person did something whose result arrives by alert.

| Who | Trigger | Why it fits |
|---|---|---|
| Worker | Right after the first successful Apply (the "You applied" confirmation) | The answer arrives later |
| Employer | Right after "Send for checking" succeeds (the Waiting screen), not at first post because posting is blocked while waiting (D30) | The result of the team's check is the thing they wait for |
| Fallback | Anyone who tapped Not now: asked once more at the next Apply or the first acceptance, then never again | Two chances, no nagging |

### 2.2 Our own sheet first (the "pre-prompt"), then the system dialog

The system dialog can be shown only a limited number of times, so we spend it only when the person says yes.

Worker sheet:
- Title `permAskTitle`: "Get alerts about your jobs"
- Body `permAskBodyWorker`: "We will tell you when an employer replies, and before a job starts."
- Primary `permAskAllow`: "Allow alerts" (opens the system dialog)
- Secondary `permAskLater`: "Not now"

Employer sheet body `permAskBodyEmployer`: "We will tell you when our team has checked your details, and when workers reply."

If the person taps "Allow alerts" and then denies in the system dialog, show a snackbar: "Alerts are off. You can still see everything in the Alerts tab." (`permDeniedSnack`). No second ask in the same session.

### 2.3 Settings (S11, Me tab)

Rows (only these, no per-event switches, because "Still coming?" and cancel notices must not be switchable off):
1. "Alerts on this phone" with status word On or Off (`settingsAlertsRow`). Tapping opens the phone's own notification settings for the app (an Android intent; it needs a small package or platform channel, see founder question 13).
2. "Show job details in alerts" switch, default On (`settingsAlertDetails`), helper text "Turn off to show only 'You have a new alert' on the lock screen." See 6.
3. "Make sure alerts arrive" (`settingsBatteryRow`), opens the battery guide (2.5), Android only.

### 2.4 Permission-denied state

The in-app centre is unchanged (everything shows). Additions, all calm and none blocking:
- **Alerts tab banner** at the top, shown when permission is denied or alerts are blocked in phone settings: icon, "Alerts are off on this phone." (`alertsOffBannerTitle`), body "You can still see everything here. Open the app before your jobs to check." (`alertsOffBannerBody`), button "Turn on alerts" (`alertsOffBannerCta`). It opens the system dialog if it can still be shown, otherwise the phone's notification settings. A close control hides it for 7 days (stored on the phone); it returns after that or whenever the person books a job while alerts are off.
- **K16 and K19 cards** while alerts are off get one extra line: "Alerts are off, so open the app before {time}." (`stillComingAlertsOff`, `{time}` is the flag time). This is the one place where the cost of denial is real.
- Re-check on app resume: if the person turned alerts on in phone settings, the banner disappears with no restart.
- No guilt wording, no repeated pop-ups, no blocked features.

### 2.5 Battery-optimisation guidance (Android only)

Cheap Android phones stop background apps, so a push for "Still coming?" can arrive late or never (ARCH R8, UX_FLOWS 10.4). We cannot reliably detect it, so we explain, once, and keep a Settings row.

- **When:** once, the first time the worker opens a Confirmed booking (K09 after first acceptance), as a bottom sheet, not a blocking dialog. UX_FLOWS 10.4 says "after first apply or accept"; this plan picks the accept because that is when a missed push first costs something, and the apply moment already carries the permission ask (never two asks at once). Employers: not shown in pilot (their events are less time-critical); the Settings row still exists.
- **Content:**
  - Title `batteryTitle`: "Make sure alerts arrive"
  - Body `batteryBody`: "Some phones stop apps to save battery. Then alerts come late. You can stop that for Find My Work."
  - Steps (numbered, each its own line, `batteryStep1..3`): "1. Open Settings, then Apps, then Find My Work." "2. Tap Battery." "3. Choose Unrestricted, or Don't optimise."
  - Buttons: "Open settings" (`batteryOpen`, goes to the app's system page) and "Not now" (`batteryLater`).
  - Small line: "Menus look different on each phone." (`batteryNote`)
- Shown once; "Not now" and "Open settings" both mark it seen. The Settings row reopens it any time.
- The sheet never claims it fixes everything. The app keeps working without it because of the in-app list and the 60 s refresh.
- Phone brand: the guide stays generic for the pilot. If the founder test phone is one with aggressive saving (Xiaomi, Realme, Oppo, Vivo, Samsung), add one extra step line for that brand later (founder question 12).

## 3. Notification channels (Android)

Four channels so the person can mute a class in phone settings without losing the rest. Names are ARB keys.

| Channel id | Name key and English | Importance | Carries |
|---|---|---|---|
| `bookings` | `chBookings` "Job updates" | High | confirmed, standby, rejected, promoted, cancelled, removed, changed, rescue, compensation |
| `reminders` | `chReminders` "Reminders" | Default | Still coming?, nudge, 3 h reminder, attendance reminders |
| `hiring` | `chHiring` "Hiring updates" | High | applicants, said yes, cancelled, no reply, edit answers |
| `account` | `chAccount` "Account and approval" | High | approval results, held/removed job |

Night rule (founder question 6): send at once, but between 10 PM and 6 AM IST the reminders-class pushes use a quiet variant of the `reminders` channel (no sound, no heads-up). Delaying them would eat into the early-cancel window; silencing keeps the window and the sleep.

## 4. Exact notification text

Placeholders: `{job}` job title (server shortens to 28 characters with an ellipsis), `{place}` employer display label, `{when}` weekday and time ("Sat 9 AM", or "today 9 AM" when the start is the same IST day as the send), `{time}` a clock time ("9 AM"), `{first}` first name and initial, `{n}` count, `{day}` "today", "tomorrow" or "Sat 23 Nov" (reuse `rescueDayToday` and `rescueDayTomorrow`), `{amount}` rupees as a whole number, `{by}` a deadline as `{when}`.

Rule check on every line below: no phone number, no address or landmark, no reason code, English only.

### 4.1 Worker space

| Key prefix | Title | Body | Notes |
|---|---|---|---|
| notifConfirmed | You are confirmed | {job}, {when}. Tap to see the details. | Trusted employer |
| notifConfirmedNew | You are confirmed | {job}, {when}. Tap to say you are coming. | New employer (K19 step); the number rule is unchanged |
| notifStandby | You are on standby | {job}, {when}. We will tell you if a spot opens. | Accepted as backup |
| notifRejected | Not selected | {job}, {when}. Other jobs are open near you. | Final for that job (D28); "Other jobs are open" must be removed if the feed would be empty (builder checks N or drops the sentence) |
| notifPromoted | A spot opened | You are confirmed for {job}, {when}. Tap to answer. | K17. New-employer variant `notifPromotedNew`: "...Tap to say you can come." |
| notifStillComing | Still coming? | {job}, {when}. Tap to answer. | See 5 |
| notifStillComingNudge | Please answer: still coming? | {job}, {when}. Answer by {by}. | Sent only if no answer after the nudge window |
| notifReminder | Job starts at {time} | {job} at {place}. Tap for details. | 3 h reminder, worker already said yes (or trusted employer) |
| notifReminderAnswer | Job starts at {time} | {job} at {place}. Tap to say you are coming. | Accepted under 28 h before start, no K16, no yes yet |
| notifReminderSoon | Starting soon | {job} starts at {time}. Tap for details. | Accepted under 3 h before start: sent at once instead of the 3 h one |
| notifSwapped | You are on standby | The employer is covering {job}, {when}. We will tell you if a spot opens. | Neutral. Never says "unconfirmed" or "no reply". No penalty (D17) |
| notifCancelled | Job cancelled | {place} cancelled {job}, {when}. This does not affect your reliability. | Tier 0 and 1, no work open |
| notifCancelledRescue | Job cancelled | {place} cancelled {job}. {n, plural, one{1 job is} other{{n} jobs are}} open {day} near you. | Rescue push; see 5 |
| notifCancelledOwed | Job cancelled | {place} cancelled {job}. Owed Rs {amount}, paid directly by the employer. | Tier 2 and 3, no work open |
| notifCancelledOwedRescue | Job cancelled | {place} cancelled {job}. Owed Rs {amount}. {n, plural, one{1 job is} other{{n} jobs are}} open {day}. | Both |
| notifCancelledReview | Job cancelled | {place} cancelled {job}. We are checking this cancel. | Emergency under review; owed shows later |
| notifRemoved* | Removed from {job} | The same four bodies as above with "{place} removed you from {job}" | Same keys with Removed in place of Cancelled; never a reason |
| notifCompOwed | Rs {amount} is owed to you | {place} owes you for {job}. Tap to see how it works. | Standalone only: when a review ends and money is owed |
| notifCompPaid | {place} says they paid you | Rs {amount} for {job}. Tap to say you received it. | Employer tapped "I paid" |
| notifCompSettled | Marked as settled | Rs {amount} from {place} for {job} is marked settled. | Auto-settle at 7 days |
| notifEdited | Job changed | {job} was changed. Please check and answer by {by}. | Re-confirm needed (S5a round 2), 12 h expiry |
| notifEditedMinor | Job updated | {place} changed details of {job}. Tap to see. | No answer needed |
| notifEditExpired | Spot released | You did not answer in time, so your spot for {job} was released. No penalty. | Cause `no_answer` |
| notifAutoClosed | Job closed | {job} was closed automatically. | In-app row only, no push (see 4.4) |

### 4.2 Employer space

| Key prefix | Title | Body | Notes |
|---|---|---|---|
| notifApplicant | New applicant | {job}, {when}. Tap to review. | Count variant `notifApplicants`: "{n} new applicants". Collapsing in 8.2 |
| notifSaidYes | {first} is coming | {job}. You can now call them. | New-employer unlock; no number in text |
| notifWorkerCancelledBackup | {first} cancelled | {job}, {when}. A backup took the spot. | |
| notifWorkerCancelledOpen | {first} cancelled | {job}, {when}. The spot is open again. | No backup available |
| notifNoReply | {first} has not answered | {job}, {when}. You can use a backup. | Unconfirmed flag with a backup |
| notifNoReplyNoBackup | {first} has not answered | {job}, {when}. You can call or remove them. | Flag with no backup |
| notifBackupIn | Backup confirmed | {first} took the spot for {job}. | After a swap |
| notifRemindWorker (to worker) | {place} is waiting | Tap to say you are coming to {job}. | Employer pressed Remind (new employer, K19) |
| notifAttendance24 | Did everyone come? | Mark attendance for {job}. It closes by itself in 2 days. | +24 h |
| notifAttendance48 | Mark attendance | {job} closes by itself tomorrow, with no ratings. | +48 h |
| notifAutoClosedEmployer | Job closed | {job} was closed automatically. Attendance was not marked. | At +72 h, push and row |
| notifEditAccepted | {first} accepted the change | {job}. | |
| notifEditDeclined | {first} left {job} | They did not accept the change. The spot is open. | |
| notifEditExpiredEmployer | No answer from {first} | {job}. Their spot was released. | |
| notifCompReceived | {first} got your payment | Marked received for {job}. | |
| notifCompSettledEmployer | Marked as settled | Rs {amount} for {job} was marked settled after 7 days. | |
| notifOwePosting | You owe Rs {amount} | You cannot post until this is settled. Tap to see who. | Pushed once at creation, then a row only |
| notifJobHeld | Your job is being checked | {job}. We will review it soon. | Existing type `job_held` |
| notifJobReleased | Your job is up | Workers near you can see {job} now. | Needs new type (question 39) |
| notifJobRemoved | Your job was removed | {job} did not meet our rules. Tap for details. | Existing `job_removed`; generic, never the reason code |

### 4.3 Employer approval results (D30 relied on the phone call; now also an alert)

The call stays the main route (D30.7). These make the result appear without the employer having to remember to pull down. The approval card in My Posts (employer_approval_ux 3.2 and 3.4) remains the source of truth. The reason sentence is never in the push or the row; it lives only on the card.

| State | Key prefix | Title | Body | Push? |
|---|---|---|---|---|
| Waiting (sent for checking) | notifApprovalWaiting | We got your details | We will call within one working day. | Row only; the person just did it |
| Approved | notifApprovalApproved | You are approved | You can post jobs now. | Yes |
| Rejected | notifApprovalRejected | We could not approve you | Open the app to see what to fix. | Yes. `Do not name the reason` |
| Re-check started (name, type, address or pin changed) | notifRecheckStarted | Checking your new details | We will call within one working day. Your jobs stay as they are. | Row only |
| Re-check approved | notifRecheckApproved | Your changes are approved | You can post jobs again. | Yes |
| Re-check rejected | notifRecheckRejected | We could not approve your change | Open the app to see your options. Your jobs stay as they are. | Yes |
| Call missed | notifApprovalMissed | We could not reach you | We will try again. Open the app for details. | Yes (matches `approvalMissed`) |
| Taking too long | notifApprovalLate | Still checking | This is taking longer than we said. Open the app. | Row only, optional |
| Hiring paused (suspended) | notifSuspended | Hiring is paused | Your booked workers keep their contact. Open the app. | Yes |

Copy change to make with this slice: add one line under the Waiting card and the re-check card, `approvalWaitingAlertsLine`: "We will also post the result in Alerts." True once 5b ships because the row always exists. The earlier rule "Never write We will tell you in the app" (employer_approval_ux 4) is lifted for exactly this line only. Never promise a push.

### 4.4 Which events are push, which are row only

Row only (no push): approval Waiting, Re-check started, Taking too long, Job closed automatically (worker), Compensation settled by timeout, Job updated (minor), and every event the person caused a moment ago. All others are row plus push. Rows are never created without the matching idempotency key (BACKLOG), so a retry cannot create a second row or push.

## 5. "Still coming?" and same-day rescue

### 5.1 Timeline (all times from job start T, config in app config)

Given the lead time L from acceptance to start:

| L at acceptance | Sent |
|---|---|
| More than 28 h | "Still coming?" at T minus 28 h, nudge at T minus 25 h, flag at T minus 18 h if no answer, then 3 h reminder at T minus 3 h |
| 3 h to 28 h | No "Still coming?". Plain reminder at T minus 3 h with a "Yes, I'm coming" button on K09 (`notifReminderAnswer` if no yes yet, otherwise `notifReminder`) |
| Under 3 h | `notifReminderSoon` at once instead of the 3 h one |
| Worker already tapped Yes (any lead) | No "Still coming?". The 3 h reminder still goes |

Test cases required by BACKLOG: leads of 40 h, 28 h, 27 h 59 m, 12 h and 2 h on a mocked clock; "Yes" before the prompt; flag exactly on the line.

Two timing choices differ slightly from the older UX text and need a nod (founder questions 2 and 3):
- UX_FLOWS 1183 says the nudge goes "about 4 hours" after the prompt, which lands at T minus 24 h, exactly the early/late line. This plan nudges at 3 hours (T minus 25 h) so the nudge still arrives while "cancel before" is true.
- UX_FLOWS 1183 says a worker who already tapped Yes more than 28 h ahead still gets "Still coming?". BACKLOG and D17 say no. This plan follows the BACKLOG (it is the acceptance text; D29 sets "BACKLOG wins").
- BACKLOG calls the flag time "configured"; this plan proposes the default T minus 18 h (10 hours after the prompt), which leaves an employer a full day to swap.

### 5.2 The prompt (K16)

Delivery: push `notifStillComing` plus a row, plus a card at the top of K09 and K08 (Confirmed chip) while an answer is due. Tapping any of them opens the K16 sheet over K09. No action buttons inside the push (accidental taps, background auth risk); the answer is always given in the app, on a screen with the deadline in front of the person.

K16 sheet:
- Title `stillComingTitle`: "Still coming?"
- Job line: "{job}, {when}" and "{place}".
- Primary `stillComingYes`: "Yes, I'm coming" (the same action and server call as S4's "Yes, I'm coming"; it also opens the employer's number if the employer is new).
- Secondary `stillComingNo`: "I cannot come" (opens K13 cancel with early-cancel wording).
- Deadline lines:
  - `stillComingEarly`: "Cancel before {by} to count as early." (`{by}` = T minus 24 h, e.g. "Sat 9 AM"). This is a fact, not a "free to cancel" promise (UX_FLOWS 1184).
  - `stillComingAnswerBy`: "Please answer by {flagTime}. If we do not hear, the employer may use a backup." The second sentence is required because the consequence is real. It is also neutral: no word "penalty", and in truth there is none (D17).
- When alerts are off: add `stillComingAlertsOff` (2.4).
- 200% text: sheet scrolls; buttons are full width and stacked, Yes first in focus order after the title and job line.

After the answer: sheet closes, K09 shows the booking ticket and a snackbar `stillComingThanks` "Thanks. Your answer is saved." The Alerts row stays but no longer prompts.

### 5.3 Unconfirmed flag and the employer

At flag time a worker with no answer gets the flag "No reply" (set server side). The employer gets `notifNoReply` or `notifNoReplyNoBackup`, and E08 shows the row with "No reply" (pill and word, not colour only) and these buttons (UX_FLOWS 1150 to 1157):
- **Remind** (now live): resends `notifRemindWorker`; once per 2 hours per worker (config); disabled label "Reminded 20 min ago" (`remindedAgo`).
- **Swap in backup ({first})**: shown only when a backup exists. Confirmation sheet title "Swap in a backup?" body "{first} moves to standby. {backup} gets the spot." Buttons "Swap" and "Keep {first}". The swapped worker goes to Standby with no penalty and no compensation (S4, D17), gets `notifSwapped`; the first backup gets `notifPromoted` and K17; the employer gets `notifBackupIn`. Not a cancel, no employer tier.
- **Remove** (E14, the tiered flow).
- Late yes: a worker who answers Yes after the flag but before a swap clears the flag. After a swap, a late tap shows "You are on standby for this job. If a spot opens, we will tell you." not an error.

### 5.4 Same-day rescue push

Trigger (BACKLOG, D15, UX_FLOWS 3.8): employer cancels the job, or un-accepts a Confirmed worker, under 24 hours before start. Recipients: each affected Confirmed worker only. Not Backups (they get a neutral cancel notice with no rescue), not pending applicants, not a worker swapped to standby (a swap is not a trigger).

**One push, not two.** The cancel or removal notice and the rescue are the same notification (a worker should not be buzzed twice within a minute about one event; BACKLOG forbids two rescue pushes). N is counted when the push is sent, excluding jobs that clash with the worker's other confirmed jobs and jobs more than 50 km away; the number is a snapshot, so the row text says "{n} jobs are open {day}" and the Jobs tab shows the live list.
- N at least 1: `notifCancelledRescue` or `notifRemovedRescue` (or the Owed rescue pair). Tap opens the Jobs tab, rescue group first.
- N is 0: **no rescue wording and no separate push**. The cancel notice goes out using the plain key, and the in-app row and K09 closed view show the note `rescueNone`: "No jobs are open {day} yet. Check Jobs later." (BACKLOG: in-app note). This replaces the S5a line `rescueLine` for N=0 only. It does not promise a message, because a "new work opened" push is not built (UX_FLOWS open question 7; founder question 5).
- N at least 1 on K09 and K08 closed cards: `rescueLineOpen` "{n, plural, one{1 job is} other{{n} jobs are}} open {day}. They show first in your Jobs tab." with the existing "Find jobs" button.
- Owed cancel (tier 2 and 3): the row also leads with the owed amount, and the K15 owed card sits above the rescue line (UX_FLOWS 3.8 item 4).

**Rescue strip in the feed** (the group and ordering exist from slice 3, "Same-day work for you", `feedRescueHeader`):
- 5b adds a dismiss control: a close button "Hide" on the header with a snackbar "Hidden. Undo" for 6 seconds. Hidden state is per worker per rescue and stored on the server so it stays hidden after a restart.
- End rule: BACKLOG says "until the end of that day (IST)"; UX_FLOWS 3.8 and slice 3 text say "original start plus 6 hours". These disagree. Recommendation: end of the cancelled job's IST day, because the BACKLOG is the acceptance text and a later job the same evening is still useful (founder question 4).
- When the group is empty (all jobs taken), the header disappears; no empty rescue state.
- Employer never sees any rescue text.

## 6. Hidden-sensitive-content variant

Goal: a worker on a bus or a phone left on a table must not leak "Tea stall helper, Sat 9 AM, owed Rs 150" to the lock screen.

Three layers:
1. **Android lock-screen visibility = PRIVATE on every push** (a server-set field in the push). When the person's phone setting is "Hide sensitive content", Android shows its own "Contents hidden" placeholder. This costs nothing and is on by default.
2. **App switch "Show job details in alerts"** (Settings, default On). When Off, the app tells the server (with the device registration) and the server sends the generic text below instead of the real text. The Alerts tab inside the app is unaffected.
3. The generic text is also the fallback when a template placeholder is missing.

| Key | Title | Body |
|---|---|---|
| notifHiddenTitle | Find My Work | (shared) |
| notifHiddenBody | You have a new alert. | Used for every event except the three below |
| notifHiddenAction | Find My Work | Please answer a question about a job. | Still coming?, nudge, re-confirm |
| notifHiddenAccount | Find My Work | You have an update about your account. | Employer approval events |

The hidden text never contains the space name (so it does not reveal that someone hires). The tap still opens the right screen.

Server and client text must come from the same strings: needs backend. Recommendation: a notification templates table or file generated from the ARB keys with a test that fails if the two differ, so the app's row text and the push text cannot drift (and so Malayalam later is a key add, D5).

## 7. Reminders for attendance (D11)

- End plus 24 h and end plus 48 h only (BACKLOG): `notifAttendance24`, `notifAttendance48`. Sent only when attendance is not yet marked; marking stops later ones. Employer only; workers get nothing.
- The +24 h text tells the truth about the clock: auto-close at +72 h with no ratings. Both reminders open E12.
- In-app: the existing "Needs attendance" badge on My Posts cards continues. No third reminder, no reliability pressure on workers.
- At +72 h: the job closes automatically (no reliability effect, no ratings, D11): `notifAutoClosedEmployer` (push and row) for the employer and `notifAutoClosed` (row only) for workers.
- Multi-day or multi-slot jobs: one reminder per job, never per worker.

## 8. Behaviour rules that apply across events

### 8.1 Deduplication
Each event has an idempotency key `(user, space, event type, subject id, version)`. A retry or double scheduler run produces no second row and no second push. Push `tag` equals the key, so a re-delivery replaces the earlier banner. Rescue key includes the cancel event id so a worker cannot receive two for one cancel.

### 8.2 Applicant push collapsing
The first applicant on a job pushes at once. Later applicants within 30 minutes update the same row (title becomes `notifApplicants` "{n} new applicants", row goes unread again, time updates) and do not push again; after the 30 minutes quiet, the next applicant pushes again. Founder question 8.

### 8.3 Order and conflicts
If two events for one person happen within a minute, rows keep real event order. Merge rule: a cancel and its rescue are one notification (5.4).

### 8.4 Shared device
Log out clears the cached list and stops that user's pushes on the device. The next user's token takes over the registration (BACKLOG). The app never shows the previous user's alerts, including from a stale cache.

### 8.5 Foreground, background, killed
Foreground: no banner (1.7). Background and killed: the system shows the push from the server's notification message (more reliable than data-only on cheap phones). Tapping always routes through the Alerts row so read state is correct.

## 9. 200% text and TalkBack basics

200% text:
- Rows grow vertically; no fixed heights. Title wraps to 3 lines before ellipsis, body to 6. Age moves below the body. "New" word stays; dot never clipped.
- "Mark all read" moves under the title when the title and button no longer fit; both remain 48 dp tall.
- Banner (2.4): icon above text, button full width. Sheets (K16, permission, battery, switch-space) scroll, never clip, buttons stacked and full width.
- Day headers do not stick at 200% (they would cover a row).
- Push text itself follows the system font size; the length limits in principle 3 are what keep it from truncating.
- Test: Alerts tab with 4 mixed rows at 200%; K16 sheet at 200%; the permission and battery sheets at 200%; a row with a 30-character job and a long place name.

TalkBack:
- Row label (one node): "Unread. {title}. {body}. {age}." Read rows omit "Unread".
- Tab heading: "Alerts, {count} new" (reuse `alertsBadgeSemantics`).
- Custom action on a row: "Mark as read".
- After "Mark all read": "All alerts marked read".
- New alert while the app is in front: one polite announcement.
- K16: heading, job line, deadline lines, then Yes, then I cannot come. First focus on the heading.
- The "New" word and the unread dot together form one thing for the reader; do not announce the dot separately.
- Every status that is a colour also has a word or a shape (unread, No reply, Standby).
- No sound-only or vibration-only information.

## 10. What the admin site needs

Mandatory: nothing. Approvals, rejections, re-check results, job holds, releases and removals already go through audited admin RPCs, and the backend should write the notification rows inside those same RPCs (needs backend; the existing admin actions only need to emit a row).

Small, recommended additions (each is read-only or a label; none adds a power):
1. On the employer approval page, a line under the Approve and Reject buttons: "The employer gets an alert. Still phone them." so the team keeps the D30 call routine.
2. On the employer detail page, a read-only "Last alerts" list: type, time, and delivered, failed, or no phone registered. If the approval alert failed, the team knows to phone. (Needs a delivery status column; backend decides.)
3. A small dashboard tile "Pushes failed, last 24 h" (count only). Helps the founder see battery or token trouble in the pilot.
4. A runbook note: if a worker flagged "No reply" may not have received the push, phone them before the employer swaps. (Process, not a feature.)

Not needed: composing or sending custom messages, a templates editor, per-user preference editing.

## 11. Out of scope in this slice (matches BACKLOG)

Rating prompts and "I was paid" prompts (slice 6, the +3 day paid reminder uses 5b's scheduler later), saved-search alerts, email or SMS fallback, in-app chat, notification sounds of our own, launcher icon badge counts, a "new work opened" push after an empty rescue. Reliability change notices (warning, restricted, paused) arrive with slice 6.

## 12. Build notes for the mobile builder and finish gate

- New screen state: `AlertsScreen` and `EmployerAlertsScreen` share one list widget (the worker and employer colourways come from the existing theme, D18 and D19). The two screen files already exist as empty states.
- New ARB keys: all those named above, in `app_en.arb`, with `@` placeholder metadata (ICU plurals for `{n}`). Server-side templates generated from them.
- Finish-gate checks: no phone number or address in any key's text (a unit test scans the ARB `notif*` keys); every tap-through target opens the right screen from killed, background and foreground; mark read and mark all read; unread count matches after pull down; permission denied path (banner, K16 line, in-app list); battery sheet shown once; 200% and TalkBack passes per section 9; two-user device test; rescue N at least 1 and N equals 0 on one cancel; one push per cancel.
- Packages: this slice needs, at minimum, `firebase_core` and `firebase_messaging` (D20 pre-approved Firebase for crash reporting; push packages still need explicit approval before download), probably `flutter_local_notifications` for channels and foreground handling, and a way to open the phone's app settings (`app_settings` or `permission_handler`). The builder lists the exact ones; none is installed until the founder approves (D14, D20 pattern). The founder creates the Firebase project.

## Founder questions (each with a recommended default)

1. **When do we ask for push permission?** Default: workers right after their first successful Apply; employers right after "Send for checking"; one second chance after Not now; battery guide once, on the first Confirmed booking, never alongside the permission ask.
2. **Timing of "Still coming?"** Default: prompt at 28 h before start, nudge at 25 h (not 24 h, which is the early/late line), flag "No reply" at 18 h before start, all in config. The older UX text says nudge "about 4 hours"; this changes it to 3 hours.
3. **A worker who already tapped "Yes, I'm coming" more than 28 h ahead: still get "Still coming?"** Default: no (BACKLOG and D17); they still get the 3 h reminder. UX_FLOWS 1183 says the opposite and would be corrected.
4. **How long does the rescue group stay at the top of the feed?** Default: until the end of the cancelled job's IST day (BACKLOG). The UX text says original start plus 6 hours; the choice affects the dismiss rule too.
5. **If no jobs are open for the rescue day, do we promise "We will tell you if new work opens"?** Default: no. Show "No jobs are open {day} yet. Check Jobs later." and build the "new work opened" push only if you ask for it (UX open question 7).
6. **Night time (10 PM to 6 AM IST):** Default: send reminders-class pushes at once on a silent channel, rather than delay them (delay would cut into the early-cancel window). Cancels, promotions and approval results stay audible.
7. **Lock-screen privacy:** Default: all pushes marked private to Android, plus a Settings switch "Show job details in alerts" that is On by default and sends only "You have a new alert" when turned Off. Alternative: make it Off by default.
8. **Applicant push collapsing:** Default: first applicant pushes at once, more within 30 minutes update the same row without a new push.
9. **Extra nudge before a job-change answer expires (12 h):** not in BACKLOG. Default: yes, one nudge at 3 hours left, because a missed answer releases the worker's spot.
10. **Approval alerts:** Default: push for approved, rejected, re-check approved or rejected, missed call and hiring paused; row only for waiting and re-check started; never the reason in the push; add the one line "We will also post the result in Alerts" to the Waiting and re-check cards.
11. **Push for the other space:** Default: the tap shows a "Switch space?" sheet rather than switching silently, and the Me tab shows a dot while the other space has unread alerts.
12. **Which phone will you test on?** Default: keep the battery guide generic; add a brand-specific step later if your test phone is a Xiaomi, Realme, Oppo, Vivo or Samsung.
13. **Packages and Firebase:** Default: approve `firebase_core`, `firebase_messaging`, `flutter_local_notifications` and one small package to open phone settings when the builder lists exact versions; you create the Firebase project (free tier, test phones only, D14).
14. **Admin site additions:** Default: the three small ones in section 10 (approval hint line, read-only "Last alerts" on the employer page, failed-pushes tile); nothing else.
