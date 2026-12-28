# Slice 6 UX plan: payment record, ratings, reliability ladder

Status: PLAN ONLY (2026-12-20). Nothing here is built. Written for the founder to approve and for the mobile builder and backend architect to build from. A backend gap analysis is written separately; where this plan needs something from the server it says "needs backend" so the gap note can pick it up.

Sources read: BACKLOG "Slice 6" (acceptance), DECISIONS D3, D7, D13, D17, D22 (C15), D28, D29, D30, D31, UX_FLOWS 2.15, 2.16, 2.17, 2.19 (rating and pill rules), 2.20.8 to 2.20.10, sections 5, 7.2, 7.3, 8, slice5a and slice5b handoff notes, slice5b_ux.md, the existing ARB voice, DESIGN_SYSTEM (stars, pills, greyed card).

## 0. Principles

1. **FMW records, it does not verify.** The paid answer is a note, not proof. Wording says "We keep a note of your answer. We do not check payments." Never "confirmed by FMW", never "Verified", never a badge, check mark seal or shield anywhere in this slice (a test scans every new ARB key for "verif").
2. **Three things stay independent (D17).** Paid answer, rating, and reliability never block each other. A worker who answered "Not yet", or never answered, can still rate. A worker who rated can still answer paid later.
3. **No rating for a slot with no real attendance.** No-show, auto-completed (D11), backup never used, removed or cancelled: no paid prompt, no rating either way.
4. **Hidden until revealed, and aggregates move only at reveal.** If an average changed when someone rated, the other side could tell. So averages, counts and the rating line on any card count only revealed ratings (see 3.4).
5. **Employers and third parties never see raw numbers.** Only the words in 5. A worker never sees a score or count either, only a step name and what helps (S16).
6. **Supportive tone, no shaming.** "Your reliability is low", then what to do. No red for a state; use the existing `warning` colour with an icon and the word (never colour alone).
7. **No delight on these screens.** No animation, haptic or confetti on paid, rating (beyond the 100 ms star fill from the design system), dispute or reliability screens. Same rule as slice 5a money screens.
8. **Writes need a connection.** Paid answer, rating, dispute are never queued. Offline, the control keeps its place and shows "No internet. Connect to send." inline (same as 5a).
9. **One text, two places.** Alert row text equals push text (slice 5b rule). Titles 38 characters or fewer, bodies 120 or fewer, no phone, address, name, reason or score. A job title and an employer label are allowed (D31 item 6). Worker first names stay out of worker-space text; employer-space text may use "first name and initial".

## 1. Surface map (what exists today, what slice 6 adds)

| Surface | Today (5a, 5b) | Slice 6 adds |
|---|---|---|
| K08 My Jobs, Done chip card | Pill Done and a stub line | Small answer line: "Answer: were you paid?" or "You said paid" ; "Rate {place}" link; "Under review" pill for a disputed no-show |
| K09 Done view (worker) | "Job finished", pay note, no controls | The paid card, the rate card, the dispute button on a no-show, answered states |
| E07 completed (employer) | "Job completed. You can change attendance until..." | "Paid confirmed 2 of 3" line and info sheet, "Rate your workers" list with per-worker status |
| E12 attendance | Came / No-show | Unchanged. Correction window rules interact with rating (3.9) |
| K05 job detail, employer block | rating or "New", "Cancels late" pill | Real rating, pill explanation sheet, optional paid-confirmed band (4.3) |
| Feed card meta row | rating or "New" pill | Real rating (revealed only) |
| E08 applicant card, E09 | rating or nothing, "New" or "Low reliability" pill, "{n} jobs done" | Real values. Rating from first revealed rating |
| Me tab | Settings, owed row, "Your record" line | "My reliability" row (S16) for workers; employer rating line on own Me |
| My Jobs, Jobs tab | no banner | Reliability banners (restricted, paused) |
| K06 apply | works | Restricted and paused blocks with sheets, greyed cards |
| Alerts | 37 types | About 14 new types (7) |
| Admin site | Employer queue, held jobs, categories, audit, "Last alerts" | Read-only Disputes page, workers limited list, tiles (9) |

## 2. The paid prompt, "Did {employer} pay you?" (K14)

### 2.1 When it appears

- Trigger: the employer completes the job (`complete_job`) and the worker's slot is marked Came. One prompt per Came worker. None for No-show, auto-completed, backups, removed or cancelled slots.
- Where: a card at the top of K09 (Done view) and a one-line state on the K08 Done card; one Alert row and one push at once (7.1). The Done chip count already exists; no new tab badge, the Alerts badge carries it.
- Until answered the card stays. Silence is allowed and has no consequence. After a Yes, the card turns into a quiet line.

### 2.2 The card (worker, K09 Done view)

```
+--------------------------------------------+
| (i)  Did Hotel Anand pay you?              |
|      Wedding waiter, Sat 12 Dec.           |
|                                            |
|  We keep a note of your answer.            |
|  We do not check payments.                 |
|                                            |
|  [ Yes, I was paid ]   [ Not yet ]         |
+--------------------------------------------+
```

- Title `paidTitle`: "Did {place} pay you?" ({place} = the display label workers already see; a household shows "Home in {area}"). Title wraps to 2 lines at 200%.
- Body `paidJobLine`: "{job}, {when}."
- Honesty line `paidNote`: "We keep a note of your answer. We do not check payments." Same type size as the body, directly above the buttons. Never a footnote or grey fine print.
- Buttons: `paidYes` "Yes, I was paid" (primary), `paidNotYet` "Not yet" (secondary). 48 dp, full width each at 200%, stacked. No "Ask me later" (the card just stays).
- The amount is not asked in the question. Pay may be hourly or part paid and "Yes" must not be read as a verdict on an exact figure. The pay line stays in the job fields above the card.
- Tapping Yes records at once with no confirm sheet (low stakes, easy to read). The card becomes: "You said you were paid. Thank you." (`paidAnsweredYes`), with a text button "Change answer" shown only while the answer can be changed (2.5).
- No celebration. Nothing is said to the employer in real time.

### 2.3 "Not yet" (sheet)

Opens a small bottom sheet after recording the answer.

- Title `paidNotYetTitle`: "Not paid yet?"
- Contact still open (before end + 48 h, same window as K09 contact): body `paidNotYetOpen`: "Ask {place} for your pay. You can call them until {when}." with the shared Call and WhatsApp buttons (existing `ContactButtons`, number fetched only on tap).
- Contact closed (after the window): body `paidNotYetClosed`: "The call window has closed. If you are still not paid, you can report it." with the button `paidReport` "Report this" that opens the slice 7 Report flow with the reason Unpaid preselected. **Until slice 7 exists the button is not shown**; the line then reads `paidNotYetClosedSoon` "The call window has closed. A way to report this is coming." (founder test devices only; remove the line when S7 lands).
- Footer on both: `paidNote` again. Button `paidNotYetClose` "Close".
- The card then reads: "You said not yet." (`paidAnsweredNotYet`) with the buttons `paidYesNow` "I was paid now" and, if contact is closed and S7 exists, "Report this".

### 2.4 Reminder timing (all config, all in the schedule tick)

| Moment | What | Notes |
|---|---|---|
| Completion (T) | Row and push "Did {place} pay you?" | Only Came workers, never auto-completed |
| T + 24 h, still unanswered | Row and push `paidReminder` | Stays inside the call window only when the employer completed early. When the window is already closed the card shows the Report line instead of the call line (2.3). Needs backend: reminder time is min(T + 24 h, end + 46 h) so it lands inside the window when it can; never earlier than T + 2 h |
| "Not yet" tapped at N, still not Yes | Row and push `paidRepeat` at N + 3 days | One repeat only |
| Unanswered at T + 3 days | Nothing more | Card stays. No third reminder, ever |
| Any Yes | All pending reminders cancel | Server checks the answer at send time (never a stale push) |

Total maximum after completion: the first prompt, one +24 h reminder if silent, one +3 day repeat if "Not yet". A push is never sent for a slot already answered Yes.

### 2.5 Changing the answer

- Not yet becomes Yes at any time, no limit (the person was paid later). The server keeps the first answer time and the latest answer.
- Yes does not become Not yet (it would turn a note into a dispute tool). Founder question 5.
- No deadline for answering. The paid answer feeds the employer band and M7 only (D17).

### 2.6 Employer side: the paid-confirmed band

- On a completed job in E07 and in the My Posts Done card: line `paidConfirmedLine` "Paid confirmed {n} of {total}" where total = Came workers. A small info icon opens a sheet `paidConfirmedInfoTitle` "What is this?" body `paidConfirmedInfo` "Workers tell us when you paid them. We keep a note of their answers. We do not check payments. Workers who have not answered are not counted." The employer never sees who answered, and never sees "Not yet" answers or how many.
- Info line after completion (not a gate): `paidEmployerHint` "Have you paid everyone? Pay directly, as agreed." Shown once on E07 after completing; no alert for it.
- Workers see the band in 4.3, never counts.

## 3. Ratings, both sides (K10 worker rates employer, E13 employer rates worker)

### 3.1 Who can rate whom

- Slot condition: job Completed by the employer (not auto-completed), slot marked Came, within 7 days of completion. Worker rates the employer once per slot. Employer rates each Came worker once per slot. No ratings for No-show or auto-completed slots. Rating of one worker's slot is independent of the others.
- Rating is open from completion, whatever the paid answer is. Window = completion + 7 days exactly (day 7 accepted, one second later rejected). The date and time shown is the server's (`rating_closes_at`), "Sat 19 Dec, 6 PM".
- Attendance correction (employer can change within 48 h): see 3.9.

### 3.2 Entry points

| Who | Where | Control |
|---|---|---|
| Worker | K09 Done view, below the paid card | Card `rateCardTitle` "Rate {place}", body "Rating closes {when}.", button `rateOpen` "Rate" |
| Worker | K08 Done card | Text line "Not rated yet", tap opens K09 |
| Employer | E07 completed, section "Rate your workers" | One row per Came worker: name and initial, state ("Rate", "You rated 4 stars", "Closed") |
| Both | Alerts row at completion (row only), nudge push on day 5 | See 7 |

The employer's rating list shows rows for Came workers only. Marked No-show workers are not listed. Row order: not yet rated first.

### 3.3 The rating sheet

Full-height bottom sheet (not a dialog), one subject at a time.

```
Rate Arun K.                        [x]
Wedding waiter, Sat 12 Dec

  [*] [*] [*] [*] [ ]
  4 of 5, Good

  Tag (optional, pick one)
  ( On time ) ( Hard-working )
  ( Polite )  ( Skilled )

  Your rating is private until Arun K.
  has rated you, or until Sat 19 Dec.
  You cannot change it after you send it.

  [        Send rating        ]
  Not now
```

- Stars: five, 28 dp glyph, 48 dp hit, filled ink, empty edge outline (DESIGN_SYSTEM). The chosen value is also written as a word under the row (`rateWord1` to `rateWord5`: "Poor", "Fair", "Okay", "Good", "Great"; "4 of 5, Good" is the spoken form `rateValue`). No half stars.
- Nothing is pre-selected. Send is off until a star is chosen.
- Tags: optional, **one at most** (matches the BACKLOG "an optional fixed tag"; question 6). Worker rating the employer: `tagPay` "On-time pay", `tagRespect` "Respectful", `tagClear` "Clear instructions", `tagSafe` "Safe place". Employer rating the worker: `tagOnTime` "On time", `tagHardWorking` "Hard-working", `tagPolite` "Polite", `tagSkilled` "Skilled". Tags are positive only, offered at 4 and 5 stars, so a tag is never a hidden complaint. At 1 to 3 stars the tag area is replaced by one line, and at 1 or 2 stars by the optional report shortcut below.
- At 1 or 2 stars: a calm text row `rateProblem` "Something went wrong? You can report a problem." with a text button "Report" (opens S7 Report once it exists; hidden until then, line also hidden). Not required, does not change the rating.
- Privacy line `ratePrivate`: "Your rating is private until {name} has rated you, or until {when}." For the worker rating an employer {name} is the employer label. "You cannot change it after you send it." `rateFinal`.
- Buttons: `rateSend` "Send rating" (primary), `rateNotNow` "Not now" (text; leaves the slot open until the window ends; nothing is stored).
- Employer flow with several workers: after Send, the sheet shows `rateNext` "Next worker" and closes if none remain; a progress line "2 of 3" (`rateProgress`). Skipping is allowed per worker.
- Sent state, shown in the same sheet for 1.5 s then the sheet closes with a snackbar `rateSent` "Rating sent. It stays private until {when} or until they rate you." Row on the list changes to "You rated 4 stars".
- No free text anywhere. No photo.

### 3.4 What each side sees, before and after (the whole rule)

| Moment | Rater (A) sees | Rated person (B) sees | Third parties (profile, card, detail, applicant list) |
|---|---|---|---|
| A has rated, B has not, window open | "You rated {n} stars. Private until {B} rates you or {date}." Cannot edit | Nothing. No hint that A rated, no "someone rated you". Only "Rating closes {date}" on their own rating card | Nothing. Averages and counts unchanged |
| Both rated | Own rating, and now what B gave A: "{B} rated you {n} stars, {tag}" on the job card | Own rating, and what A gave B in the same form | Averages and counts include both, from this moment |
| One rated, window ends (day 7) | Own rating, still "Closed. {B} did not rate" shown plainly as "Rating closed" (no reproach) | Sees A's stars and tag on the job card at that moment, with the alert "You have a new rating" | Counted from this moment |
| Nobody rated, window ends | "Rating closed" on the card | "Rating closed" on the card | Nothing |
| No-show, auto-completed, no rating possible | No rating card at all | None | None |

Rules behind the table:
- Two submissions at nearly the same time both reveal (serialised on the server; the second submit triggers the reveal, no race).
- The counterpart sees the other side's stars and tag **only on the shared job card**, not on a list. A third party sees only the average and the count (and the top tag, if built). There is no list of individual ratings in the pilot, so a third party can never tell who rated or which job (security H-02). The date shown anywhere is never finer than the month.
- Rater identity is already known to the counterpart from the single shared job; the app does not hide it there, but it never shows it elsewhere.
- Averages, counts, the "New" rating state and the top tag change only at reveal. Pre-reveal, a rating changes nothing visible to anyone but its author.
- This is the D22 C15 question again (one rating makes the rater guessable from the average). The BACKLOG says ratings show from the first rating with the count visible; this plan keeps that and removes the other leaks (no list, no exact time, no job). Question 3.

### 3.5 Where ratings and "New" appear

| Surface | Employer rating (worker's view) | Worker rating (employer's view) |
|---|---|---|
| Feed card meta row | Star icon 16 dp, "4.6 (23)"; no ratings: the existing pill "New" (means no ratings, not a verification label) | n/a |
| K05 job detail, employer block | "4.6 (23)" or "New" with the line "No ratings yet" | n/a |
| E08 applicant card | n/a | "4.8 (6)" or nothing (pills carry reliability, 5) |
| E09 applicant detail | n/a | "4.8 (6)" and "{n} jobs done" (hidden at 0) |
| Own Me tab | Employer: "Your rating 4.6 (23)" or "No ratings yet" | Worker: "Your rating 4.8 (6)" or "No ratings yet" |
| S16 My reliability | n/a | Rating line under the step meter, same format |

- Format: star icon filled ink 16 dp, number `bodyStrong`, count muted: "4.6 (23)", one decimal, a comma-free count. Never a bare coloured star, never five-star graphics on cards.
- Screen reader: "Rating 4.6 from 23 ratings" and "New, no ratings yet" (`ratingSemantics`, `ratingNoneSemantics`).
- "New" on the **worker** applicant card is the reliability pill (5); the rating slot shows nothing when there is no rating, so there is never a second "New" on that card.
- An employer rating that was based on ratings from workers who were later deleted stays (anonymised, per BACKLOG S7).

### 3.6 Reminders for rating

- Completion: row only for both sides (the person usually sees the card).
- Day 5 (2 days before close), only if the person has not rated and the slot is still open: row and push `notifRateNudge`. Employer: one push per job, not per worker ("Rate your workers").
- Day 7: nothing (the close is silent).
- Rating reveal: alert to the rated person only (3.4).

### 3.7 Empty, error, offline, closed (rating)

| State | Behaviour |
|---|---|
| Window closed while the sheet is open | Inline `rateClosed` "The time to rate has passed." Send off, Close button. The list refreshes |
| Already rated (second phone, double tap) | Inline `rateAlready` "You already rated this job." The card refreshes into the sent state |
| Not ratable (server says no, for example a mark was corrected) | `rateNotAvailable` "This job cannot be rated." Controls disappear on refresh |
| Offline | Send off with `noInternetSend` "No internet. Connect to send." The star choice stays on screen while the sheet is open |
| Server error | `rateError` "We could not send your rating. Try again." Retry button; the choice stays |
| No Came workers (employer) | The "Rate your workers" section is not shown |
| Nothing rateable yet (window not open, e.g. job not completed) | No card |

### 3.8 Low ratings and reports

A 1 or 2 star rating offers the Report shortcut only (3.3). No rating is ever deleted by the app. Admin removal of an abusive rating is outside this slice.

### 3.9 Attendance correction and rating (needs backend decision)

The employer can change a mark for 48 h after completion. A rating can open at once (BACKLOG). Cases and the default:

- Came changed to No-show after the worker rated the employer: the worker's rating of the employer stays (they did rate); the employer's rating of that worker (if any) is removed and the employer sees "Rating removed because the attendance changed." Reliability: the no-show event replaces the attended event.
- No-show changed to Came: the slot becomes ratable for 7 days from the correction (`rating_closes_at` moves) and the paid prompt is sent then.
- A disputed no-show upheld: same as No-show changed to Came, 7 days from the decision (8.3). Question 8.

## 4. Employer view: ratings, paid band, "Cancels late"

### 4.1 What an employer sees about a worker

Only: first name and initial, the rating "4.8 (6)" if any, "{n} jobs done" if above 0, and one pill: "New" (fewer than 3 scored events) or "Low reliability" (below 0.60). A worker in good standing shows no pill. Never a percentage, a step name ("Limited", "Paused"), the 0.45 and 0.30 thresholds, cancel counts, no-show counts or pause dates. A restricted or paused worker looks the same as "Low reliability" to employers.

### 4.2 Employer own record

- Own rating on Me: "Your rating 4.6 (23)" or "No ratings yet".
- Own band line (5a, kept): "Workers see "Cancels late" on your jobs." plus the paid-confirmed state "Paid confirmed {n} of {total}" per job only (2.6).
- E15 (owed) stays the only place with amounts.

### 4.3 What a worker sees about an employer

- Rating or "New" (3.5).
- Pill **"Cancels late"** in the K05 employer block, as in 5a. Slice 6 adds: tap the pill opens a sheet `cancelsLateTitle` "Cancels late" body `cancelsLateBody` "This employer has cancelled jobs close to the start time recently. If that happens to you, you may be owed money. See the job rules." (no count, no date, no job). The server now sets the flag from two sources (BACKLOG): repeated late cancels (5a rule, 2 in 30 days) **or** compensation unpaid past its due time. The app only reads the flag; wording does not say which. It clears when the rule stops holding.
- Not on the feed card (kept off cards to avoid clutter; K05 is before Apply). Question 10.
- Optional **paid-confirmed band** on K05, off by default (question 4). If on: the employer block shows `payBandMost` "Paid confirmed by most workers" or `payBandSome` "Paid confirmed by some workers". Shown only when at least 5 slots have an answer across the employer's jobs (config); under 5 nothing shows. Never a count, never a negative band, never "Not paid" wording, and unanswered slots are not counted as unpaid. The band is a trust signal only (D17) and is computed server-side.

## 5. The worker's reliability experience

### 5.1 States and words (D13)

Event scoring is the server's. The app shows steps, never a number. Thresholds apply after 3 scored events; older events count half after 90 days; no permanent ban.

| Step | Score | Worker sees | Employer sees | Limits |
|---|---|---|---|---|
| New | under 3 events | "New" on S16: "Complete a few jobs to build your reliability." | pill "New" | none |
| Good standing | 0.60 or more | "Good standing" | no pill | none |
| Low | under 0.60 | banner (5.2) | pill "Low reliability" | none |
| Limited | under 0.45 | banner and greyed cards | pill "Low reliability" | 1 active booking; no jobs starting within 24 h |
| Paused | under 0.30 | full-width banner with end date | pill "Low reliability" | applications paused 7 days |

"Active booking" for the limit counts Confirmed future bookings and applications still waiting for an answer (one at a time), so two applications cannot both be accepted. Standby does not count (D9). Needs backend: confirm. Question 9.

### 5.2 Banners (My Jobs top, Jobs tab top, Me)

One banner at a time, the most serious. Icon plus words, never colour alone. Banner has a "See details" text button to S16.

- Low: `reliabLowBanner` "Your reliability is low. Employers can see a Low reliability tag. Go to jobs you accept to improve it."
- Limited: `reliabLimitedBanner` "Limited for now. You can have 1 active booking, and cannot take jobs starting within 24 hours."
- Paused: `reliabPausedBanner` "Applications are paused until {date}. You can still look at jobs and go to jobs you have already booked." {date} is the server's end, "Sat 30 Dec" (day and date, time omitted; the pause lifts at that moment and the end-of-pause alert says "You can apply again").
- Banners can be closed per session only; they return next open. They never show to employers.
- Never show a score, count, the date of an old event, or the reason ("because you cancelled late"). The "what hurts" list on S16 explains in general terms.

### 5.3 S16 My reliability (Me row "My reliability", workers only)

```
My reliability

 New   Good   Low   Limited   Paused
  o     o     o      o         o       <- current step filled, labelled

 Where you stand: Good standing
 (one plain sentence for the step)

 Your rating: 4.8 (6)

 What helps
  . Go to jobs you accept
  . Cancel early (24 hours or more before)
  . Answer "Still coming?" and "Yes, I am coming"
 What hurts
  . Not turning up
  . Cancelling under 24 hours before
  . Cancelling early (a little)
 No effect
  . Your first cancel in 30 days
  . The employer cancelling or removing you
  . Being moved to standby
  . Standby you did not use
  . Declining a changed job
  . A no-show you are disputing

 Older events count less after 90 days.
 [ I was marked no-show by mistake ]   <- only when a recent no-show exists (8)
```

- Step meter: five labelled steps in a row, a stacked vertical list at 200% (never five small dots). The current step has a filled marker plus the word "You are here" in the label (`reliabMeterHere`). Pill words "New", "Good", "Low", "Limited", "Paused".
- Sentence per step (`reliabNewBody`, `reliabGoodBody`, `reliabLowBody`, `reliabLimitedBody`, `reliabPausedBody`): short, supportive: Good: "You are in good standing. Keep going to jobs you accept." Low: "Employers can see a Low reliability tag. Going to jobs you accept raises it over time." Limited: "For now you can have 1 active booking, and not jobs starting within 24 hours." Paused: "You cannot apply until {date}. Your booked jobs stay."
- Recovery sentence (all non-good steps): `reliabRecover` "Each job you attend helps. Older events count less after 90 days." 
- The "I was marked no-show by mistake" link appears only when a recent no-show exists and is still disputable (8.1), and opens the dispute sheet for that job (list of up to 3 if more).
- No numbers anywhere, including the screen reader tree. Test: the tree has no digit run except the date and the rating.
- Empty/loading/error: skeleton for steps; error `reliabError` "We could not load this. Try again." Retry; offline shows the last copy with "Could not refresh."

### 5.4 Apply behaviour (K06 and the Jobs feed)

- **Limited**: feed cards the worker cannot take show greyed (DESIGN_SYSTEM greyed variant, text stays readable): second booking or a start within 24 h. Row inside the card: `reliabCardLimit1` "You have 1 booking already. Limited for now." or `reliabCardLimit24` "Starts within 24 hours. Not open to you right now." Tapping the card opens detail as usual; the Apply button opens a sheet `reliabApplySheetTitle` "Not open to you right now" with the same line and a button "See my reliability".
- **Paused**: Apply is disabled on every card and on K05 with the button text "Applications paused until {date}". Sheet from the disabled button explains. Browsing works.
- Server codes (needs backend; the app reads codes only): `RELIABILITY_ACTIVE_LIMIT`, `RELIABILITY_START_LIMIT`, `APPLICATIONS_PAUSED` with `hint` = end time as epoch seconds. If the app and server disagree (limits changed meanwhile), the app shows the sheet, never a raw error.
- Existing Confirmed jobs, standby places and Alerts are unaffected. Cancelling one's own booking in Limited is allowed and carries the usual penalty text.

### 5.5 Transitions (alerts and the cancel moment)

- Step changes write an Alert row and a push (7). Wording is calm and short.
- When a cancel sheet confirms and the server says the step changed, the cancelled-booking view shows one extra line `reliabCancelChanged` "Your reliability changed. See My reliability." with a button. If it did not change, nothing extra. Existing tails stay ("This did not affect your reliability." for an excused cancel).
- A pause that ends: the banner goes by itself on refresh; alert "You can apply again".

## 6. Dispute a no-show (worker) and the frozen state

### 6.1 Entry

- On K09 Done view when the slot is marked No-show: button `disputeOpen` "I was there. Dispute this." (the 5a stub line says "The employer marked you as not there.").
- Also from the S16 link (5.3) and the Done card in K08 ("Not there", tap).
- Allowed for 7 days from completion (question 7) and once per slot. Not after it is resolved.

### 6.2 Sheet

Title `disputeTitle` "Dispute this mark". Body `disputeBody` "If the employer marked you as not there by mistake, tell us. We will look at it. Until then it does not affect your reliability." Optional reason chips, pick one (fixed codes, no free text): `disputeReasonThere` "I was there on time", `disputeReasonSent` "The employer sent me away", `disputeReasonWrong` "Wrong person marked", `disputeReasonOther` "Something else". Buttons `disputeSend` "Send dispute" (serious style, not red), `disputeCancel` "Go back". Final confirmation line: "You can only dispute once." (`disputeOnce`).

### 6.3 Frozen state (what the worker sees)

- Pill on the card and in K09: `statusUnderReview` "Under review" (icon and word) replacing "Done"? No: keep "Done" and add the "Under review" pill next to it so the job stays in Done.
- Line `disputeSent` "We are looking at this. This mark does not affect your reliability while we look."
- The reliability effect of the no-show is **frozen**: not counted in the score, not shown in banners or pills while frozen. The employer sees only a normal mark.
- The employer is **not told** about the dispute in the app (avoids retaliation). The founder queue shows both (9). Question 7.
- Rating stays closed for that slot while frozen (3.9).

### 6.4 Resolution wording

- Upheld: row "Your dispute was accepted" body "{job}. You are marked as present." The slot becomes Came; the paid prompt and rating open (3.9); the event is replaced.
- Rejected: row "We reviewed your dispute" body "{job}. The mark stands. Tap for details." The card shows `disputeRejected` "We reviewed this. The mark stands." The penalty applies again from then, recomputed.
- Never a reason, never what the employer said, never the employer's name beyond the existing place label. Needs backend and admin: a resolve function (9, gap).

## 7. Notifications and Alerts rows

Reuse everything from slice 5b: rows written in the same transaction as the event with an idempotency key; titles and bodies identical in row and push; `notif<Event>Title` and `notif<Event>Body` ARB pairs; channels `bookings`, `reminders`, `hiring`, `account` (no new channel); deep link table; the "Show job details" switch; the other-space sheet; row text built from the server payload (`job_title`, `start_at`, `amount_inr`). Placeholders: `{place}`, `{job}` (28 characters at most), `{when}`, `{date}`, `{first}` (employer space only).

### 7.1 Worker space

| Event / key prefix | Title | Body | Push | Channel | Opens |
|---|---|---|---|---|---|
| notifPaidAsk | Did {place} pay you? | {job}. Tap to answer. | yes | reminders | K09, paid card |
| notifPaidReminder | Were you paid? | {job}. Tap to answer. | yes (unanswered, T+24 h) | reminders | K09 |
| notifPaidRepeat | Have you been paid yet? | {job}. Tap to update your answer. | yes (N+3 days after Not yet) | reminders | K09 |
| notifRateAsk (row only) | Rate {place} | {job}. Rating closes {date}. | no | reminders | K09 rating sheet |
| notifRateNudge | Rate {place} | {job}. Rating closes {date}. | yes (day 5, not yet rated) | reminders | rating sheet |
| notifRatingIn | You have a new rating | Tap to see your rating. | yes | bookings | K09 (job card rating) or Me |
| notifReliabLow | Your reliability is low | Employers can see a Low reliability tag. Tap to see how to improve. | yes | account | S16 |
| notifReliabLimited | Your bookings are limited | You can have 1 active booking for now. Tap to see why. | yes | account | S16 |
| notifReliabPaused | Applications are paused | You can apply again on {date}. | yes | account | S16 |
| notifReliabBack | You can apply again | Your pause has ended. Tap to see where you stand. | yes | account | Jobs tab |
| notifReliabGood | Your reliability is back to normal | Tap to see where you stand. | yes | account | S16 |
| notifDisputeUpheld | Your dispute was accepted | {job}. You are marked as present. | yes | bookings | K09 |
| notifDisputeRejected | We reviewed your dispute | {job}. The mark stands. Tap for details. | yes | bookings | K09 |

Notes:
- The paid ask is the only push at completion. The rating ask at completion is a row only (one push per event, never two at once).
- "Rating in" carries no stars and no job name (so lock screens and logs never say who rated what).
- A worker never gets an alert that an employer answered or was marked; the dispute resolution rows use only the job title.

### 7.2 Employer space

| Event | Title | Body | Push | Channel | Opens |
|---|---|---|---|---|---|
| notifRateAskEmployer (row only) | Rate your workers | {job}. Rating closes {date}. | no | reminders | E07, rating list |
| notifRateNudgeEmployer | Rate your workers | {job}. Rating closes {date}. | yes (day 5, any Came worker unrated; one per job) | reminders | E07 |
| notifRatingInEmployer | You have a new rating | Tap to see your rating. | yes | hiring | E07 (job card) or Me |
| notifCancelsLateOn (row only) | Workers can see Cancels late | This follows late cancels or unpaid compensation. Tap for details. | no | account | Me, Your record |
| notifCancelsLateOff (row only) | Cancels late is cleared | Workers no longer see it. | no | account | Me |

No alert for a worker's paid answer, "Not yet", dispute, low rating, or the worker's reliability step. Employers get no alert about anything a worker answered about them privately.

### 7.3 Rules and checks

- No phone, address, name, reason, score, step name (for employers), stars. The 5b privacy scan runs over all new keys (no 6-digit runs, no "+91", no "@", no "verif", no "!").
- Keys are English only in `app_en.arb`, grouped `notifPaid*`, `notifRate*`, `notifRating*`, `notifReliab*`, `notifDispute*`, `notifCancelsLate*` (keep out of the old `notif*` order so the plan's table is the source).
- Tap targets and deep links follow 5b table 1.5; if the target is gone, the existing snackbar `alertTargetGone`.
- The Alerts "unread" and badge rules are unchanged. Row-only types never push. Retention is the existing 90 days.
- Push permission and battery guide logic: unchanged. If alerts are off, the K09 card is still the truth.

## 8. States for every new screen

| Screen | Loading | Empty | Error | Offline | Other |
|---|---|---|---|---|---|
| Paid card (K09) | Card skeleton line | None (card only when Came and completed) | "We could not send your answer. Try again." (`paidError`) inline, buttons stay | Buttons off, "No internet. Connect to send." | Already answered elsewhere: refresh into the answered line |
| Rating sheet | Spinner on Send only | n/a | `rateError` with Retry | Send off | Closed, already rated, not ratable (3.7) |
| E07 rating list | Skeleton rows | Section hidden (no Came workers) | "We could not load your workers. Try again." | Last copy; rating rows are read-only | A worker row for a corrected attendance shows "Rating removed because the attendance changed." |
| S16 | Skeleton steps | n/a | `reliabError` | Last copy with `alertsRefreshFailed` style line | |
| Dispute sheet | Spinner on Send | n/a | "We could not send this. Try again." (`disputeError`) | Send off | `DISPUTE_CLOSED`: "The time to dispute has passed." |
| Banners | none | none | none (silent; stale until refresh) | Last known state | |
| Employer paid band line | none | Hidden until at least one worker has answered | none | Last copy | |

All lists refresh on open, on return, on pull down and on the 60 s tick (`VisibleRefresh`), like 5a/5b. Stale banners are corrected by the server on the next call (the server judges every action; the app never trusts its own cached step).

## 9. Accessibility (slice basics: 48 dp, 4.5:1, 200% text, TalkBack)

- **Paid card:** one grouped node, spoken as: "Question. Did Hotel Anand pay you? Wedding waiter, Saturday 12 December. We keep a note of your answer. We do not check payments." then two buttons "Yes, I was paid" and "Not yet". After an answer the live region says "Answer saved."
- **Rating sheet:** star row is one slider (value 1 to 5, spoken "4 of 5, Good", increase and decrease actions) and each star remains a 48 dp tap target. Tag chips are toggle buttons with "selected" state; only one can be on. Focus order: title, stars, tags, privacy line, Send, Not now. Focus returns to the originating row after closing. Send disabled state is announced ("Choose a rating first").
- **Rating line on cards:** "Rating 4.6 from 23 ratings", "New, no ratings yet". No star glyph read out.
- **Reliability banner:** a live region on appearance only (not on every refresh); the date spoken in full ("until Saturday 30 December").
- **S16 meter:** a list of five rows with "Current step: Good" marked, not a slider; no value out loud beyond the step name.
- **Greyed feed cards** keep their text at 5.9:1 (existing rule); the reason line is read in the card summary.
- **Dispute:** reason chips are radio buttons; the final sheet repeats "You can only dispute once" before the button.
- **200% text:** buttons stack full width, stars stay 48 dp and wrap onto one row (never two), tags wrap, the meter becomes a vertical list, the banner icon sits above the words with a full-width button; the sheet scrolls and the Send button is pinned without covering a row (same as the 5a attendance screen).
- **No colour-only states:** "Under review", "Low", "Limited", "Paused" are always icon plus word. Contrast 4.5:1 for all new text.
- **Locale:** English only; every string is an ARB key. App name from the config token.

## 10. Admin site and founder views

Principle (D23): the browser calls audited admin RPCs, no service key, TOTP for consequential actions, no phone numbers.

Needed in slice 6 (backend, read-only plus one action):
1. **Dispute queue (new page, read-only list plus one action):** columns: dispute id, job title, worker first name and initial, employer label, job end, marked no-show time, reason code, age, state (open, upheld, rejected). Filter open first, oldest first. Action "Resolve" with Uphold or Reject and a reason code, audited, fresh TOTP within 5 minutes (D24 G24). Without this the penalty stays frozen forever. If this is not ready, the SQL fallback is a documented function; the worker's frozen state then has no end, which is a founder risk (question 11).
2. **Employer marking anomalies:** employers with a no-show marking rate above config, shown in the same page (security M-09) as a read-only tab. No action.
3. **Workers limited or paused:** read-only list with step name, pause end date and event count, for support ("why can't I apply?"). Counts and score are allowed here, admin only. No override button in slice 6 (appeals are out of scope; a restore function is a later add).
4. **Unpaid reports:** a read-only view of "Not yet" answers older than the call window, per employer, with the paid-confirmed ratio; flags an employer with many. Counts only for admins; no phone numbers.
5. **Dashboard tiles:** open disputes (red if over 3 days old), workers paused now. Ratings: no moderation page.
6. **Metrics:** M7 (paid confirmed) and a rating participation rate as new rows in the founder views, each with sample size and "decision-grade yes/no" and an "attendance-dependent" flag (BACKLOG S8).
7. **Last alerts list (5b)** already exists; the new alert types appear there without extra work. Admin sees alert text only, no payload secrets.

Not in slice 6: rating deletion, reliability override, public review text, appeals workflow.

## 11. Build order (recommendation)

Two rounds, like 5a, so a problem in one half does not block the other:
- **Round 1:** paid prompt, rating sheets and reveal, aggregates on cards, dispute and frozen state, Done card changes, alerts for these events, dispute queue and resolve action in admin, employer paid band.
- **Round 2:** reliability ladder UI (S16, banners, greyed cards, apply blocks), the ladder transition alerts, "Cancels late" extra source and the explanation sheet, admin lists 3 and 4.
Reason: round 1 needs no scoring changes (events are already recorded), round 2 carries the fixture-table risk (BACKLOG calls this the acceptance test) and the apply gating.

## 12. Doc changes to make with the build

- UX_FLOWS 2.15: ratings window, tags (one tag, positive only), reveal table in 3.4; remove "rater identity never shown" from the per-job card (identity is shown only on the shared job).
- UX_FLOWS 2.16: K14 reminders (one +24 h, one +3 d after Not yet), no "Ask me later", the honesty line in the card.
- UX_FLOWS 2.19/applicant card: the "New" rating pill rule (3.5).
- UX_FLOWS 5: "Active booking" definition; the wording of the 5.2 banners; employer "Late cancels (90 days): N" stays removed (2.20.16 item 7).
- BACKLOG S6: add the dispute resolve function and the band wording; note the order of rounds.
- DECISIONS: a new D32 after founder approval; D7 wording ("after a completed and paid job") is superseded by D17 and should be marked so.

## 13. Founder questions (each with a recommended default)

1. **Wording of the paid card.** Question "Did {employer} pay you?", honesty line "We keep a note of your answer. We do not check payments.", buttons "Yes, I was paid" and "Not yet" (no "Ask me later"). Default: as written.
2. **Reminders.** One +24 h reminder if silent, one repeat 3 days after "Not yet", then nothing more. Default: yes; a silent worker is never chased a third time.
3. **What the rated person sees after reveal.** Default: the stars and tag on the shared job card only; third parties see only the average and count, no list of individual ratings, month-only dates. This re-opens C15 (skipped before): with one rating the average equals the rating. Default keeps the BACKLOG "show from the first rating".
4. **Show the "Paid confirmed" band to workers on the employer block?** Default: off for the pilot (the employer sees "Paid confirmed 2 of 3" on their own jobs only); switch on with a config flag after 5 answered slots exist, with the two words "most" and "some", never a negative band.
5. **Can a Yes answer be changed back to Not yet?** Default: no. Not yet can become Yes at any time.
6. **Tags.** Default: one optional tag, positive only, shown only at 4 and 5 stars, four per side (lists in 3.3). The alternative is up to 3 tags.
7. **Dispute rules.** Allowed for 7 days from completion, once per slot, fixed reason chips, employer not told, rating stays closed while frozen. Default: all of this.
8. **Attendance corrections vs ratings.** Came to No-show: the employer's rating of that worker is removed, the worker's rating of the employer stays. No-show to Came (or an upheld dispute): a fresh 7-day rating window from that moment. Default: yes.
9. **"1 active booking" in Limited.** Default: Confirmed future bookings plus one waiting application count; Standby does not. Alternative: Confirmed only (risk: two applications can both be accepted).
10. **"Cancels late" on feed cards.** Default: K05 only (as built in 5a), with a new explanation sheet. Alternative: also a small pill on the feed card.
11. **Dispute resolution before slice 8.** Default: build the Resolve action with the dispute page in slice 6 (admin site); a slice 6 without it leaves every dispute frozen with no ending. Alternative: SQL function only, founder runs it.
12. **Report from the paid card and low ratings.** Default: the Report buttons are hidden until slice 7 exists and the card says "A way to report this is coming." (test devices only). Slice 6 must not go to real users before slice 7 anyway.
13. **Two rounds.** Default: round 1 = paid, ratings, dispute, alerts, admin dispute page; round 2 = reliability ladder screens and apply gating, with a separate go-ahead to start round 2.
14. **Reliability visibility to the worker.** Default: five named steps, no number, no history list, a plain "what helps / what hurts / no effect" list, the "Under review" word for a disputed no-show.
