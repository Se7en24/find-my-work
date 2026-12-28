# UX Flows: Find My Work (FMW), Stage 1, Kottayam

Version 0.7 | Source: docs/PRODUCT_SPEC.md, docs/DECISIONS.md (D1-D22, authoritative; D19 drives slice 1, D17, D21 and D22 drive slice 2; D12, D22, D23 and D25 drive slice 3), docs/SLICE0_LOG.md (API and PII changes), docs/REALITY_CHECK_v0.2.md, docs/DESIGN_SYSTEM.md, docs/WHIMSY.md, docs/BRAND.md | Status: for review

Conventions: "F##" refers to spec requirement IDs. "Seeker" = worker mode, "Employer" = hiring mode. English only (D5). All user-facing strings live in ARB files (no hard-coded text). ASCII sketches show a 360 dp wide portrait phone. The app name comes from one config token (D10); "Find My Work" below is the current value. Anything tagged **[Deferred]** is out of the pilot per PRODUCT_SPEC section 12 and must not be built; it is kept only as a note for later. The last section maps every screen to the slice that builds it.

## Changelog

**v0.7 (2026-12-09), slice 5a employer lifecycle (aligned to BACKLOG Slice 5a and D28)**
- New section 2.20 (E07, E10, E11, E12, E14, E15, E16, K08 Done, K09, K15, K18): edit a posted job with the 12 hour re-confirm and its limits, the full cancel sheet with tiers and the exact amount per worker, removal at tiers 2 and 3 switched on, compensation (owed, "I paid", "I received it", contact exception B, the posting block with the amount named), attendance, completion and auto-complete, the worker's cancelled, removed, released and Done views, the same-day rescue line (display only) and the "Cancels late" band. Every screen has its loading, empty, error, offline and 200 percent states for both sides.
- Section 19 holds the slice 5a copy. Questions S5a-Q1 to S5a-Q37 have recommended defaults (2.20.15); 19 contradictions between the BACKLOG, the spec and earlier decisions are listed in 2.20.16.
- Replaces the first drafts of 2.14 (E11) and 2.16 (E15, K15) and the S2 and S4 "contact support" and "no edit" lines where they differ.

**v0.6 (2026-11-25), slice 3 the worker's real job feed, filters and job detail (aligned to BACKLOG v0.7 and D26)**
- New section 2.18 (K02, K04, K05, S08 change mode) replaces the first drafts of 2.3, 2.5 and 2.6, which now point to it. Rules come from the BACKLOG slice 3 (acceptance S3-01 to S3-96); where they differ, the BACKLOG wins. Slice 3 is for founder test devices only: Apply is S4 and report and block are S7.
- Feed: area row with "Change area" (area id only, no GPS), count line when the page is not full, chips Today, Tomorrow, Next 7 days (today plus 6 days), Work type, Within {km} km, Filters; fixed server order under day headers; rescue group at the top; 20 per page; pull to refresh; skeletons; last first page cached up to 24 hours, cleared at log out. Jobs starting in under 30 minutes are not listed.
- Filters: day (with Pick a date), categories from `categories.label_en`, pay type with an optional minimum shown only after a type is chosen, distance 5, 10, 25 km or Anywhere in Kottayam. Kept in memory for the session.
- Thin supply is the BACKLOG rule (G29): under 4 jobs in range at the default distance adds one call at 50 km and a "Farther away" section of up to 5; a chosen distance is respected ("Show farther"); 0 jobs anywhere is an honest empty state with no invented jobs and no alert or saved-search action. States T1 to T5 rewritten on that basis.
- Must-never-see table aligned to the closed key lists (feed 23 keys, detail 27). No "Verified" tag anywhere. An exact business point may show, but address text and landmark never before acceptance (G32). The detail shows a 750 m map circle (or one point) with a "Map not available." fallback. Apply shown disabled with "Applying opens soon." (D26).
- New section 17 (copy table and accessibility checks). Section 14 rows K02, K04, K05, S08 and 3.6 updated; open questions 50 to 59 added with defaults.

**v0.5 (2026-11-23), slice 2 employer posts a job**
- Section 2.9 rewritten as the full slice 2 specification: one scrolling form with category smart defaults (all 11 categories), pay type per day, per hour or whole job, date and 30-minute time sheet, pin reuse with "My saved place" or "Another place" (E19), headcount and backup steppers, requirement chips, landmark (sealed, deleted 7 days after the job), draft saved on the phone, preview (E05), success with W08 only on a clear result, the held first-job state (E06, no delight), the minimal posting block (E16), My Posts (E02) on real data with every state, E07 detail, and the edit and cancel entry points by slice. Also a map of every `post_job` and `cancel_job` result to its screen and message (2.9.2), accessibility notes (2.9.8) and a widget-test state list (2.9.9).
- Corrected: the old stepper rule disabled "+" on Workers needed at the cap, which made the "untouched backup drops by one" rule unreachable and trapped a new employer at 4 workers plus 1 backup. New rule in 2.9.1: "+" on Needed stays on while Needed is below the cap and moves an untouched backup; only a touched backup blocks it, with a visible reason.
- Corrected: a household employer is shown to workers as "Home in {area}" (D22 C10), not "first name and one letter". Question 25, the E01 notes and the key employerNameHelperHome are updated. A business pin is shown to workers exact only when the employer is verified or has had a first job cleared; every other case is an approximate circle (D21, D22).
- The pay floor is a client warning only (the server does not enforce it). Time pickers are a 30-minute slot sheet, because the system dial cannot grey out slots.
- New section 16: slice 2 copy table. Section 14 updated (E02, E03, E05, E06, E07, E11 light and E16 minimal in S2). Open questions 35 to 49 added with defaults.

**v0.4 (2026-11-22), slice 1 identity and D19**
- D19 applied: one account, two spaces. Every mention of a top-bar switch pill and of tapping the pill is replaced. The top bar now shows a plain, non-tappable space label; the switch is a deliberate button in the Me tab (S20); the first switch to a space not yet set up runs a short one-time setup (S21). Sections 1.1, 1.2, 1.3, 2.3, 2.4, 3.1, 3.3 and 11.5 updated.
- Section 2.1 rewritten as the full slice 1 specification, with wireframes and every state: S02 Welcome (now a single plain screen, not the deferred intro cards), S03 phone, S04 code (autofill, paste, 60 s resend, lockout, expiry, no network), S17 terms and privacy consent with versions, S05 date of birth with why-we-ask and a confirm sheet, S18 under 18, S06 home space role cards, S07 and S08 area, K01 seeker profile, E01 employer profile with the approximate-location rule, E19 pin picker, S20 and S10 Me and profile, S21 one-time setup, S22 log out and the returning-user login table. Section 2.2 now points to it.
- New screens: S17, S18, S20, S21, S22, S23. The old S05 is split: consent moved to S17 and now comes before the date of birth.
- New section 15: slice 1 copy table (every string key, English, grade 5 to 6, no "please", no exclamation marks) and a slice accessibility test list. 3.7 OTP bullet aligned to S04. Section 14 screen-to-slice table updated. Open questions 22 to 34 added with defaults.
- Counted honestly: a new person reaches the feed in 7 screens (was claimed as 5).

**v0.3 (2026-11-22)**
- D17 reconciled across screens and flows: un-accept (worker no penalty, employer tiers apply under 24 h), unconfirmed swapped-out worker goes to Standby with no penalty, excused cancel once per 30 days (early or late), compensation base is the job minimum pay (hourly: hourly x up to 8 h), compensation contact kept for the pair until settled or 7 days, unanswered "I received it" auto-settles after 7 days, "Still coming?" at about 28 h, posting lead time 120 min new / 60 min trusted, backups default 1 only when needed workers is 3 or more, no photos, household jobs approximate pin only, 750 m circle, 2 km distance bands, ratings open after completion (paid is a trust signal only), employers see only "New" and "Low reliability", emergency employer cancel flagged for review.
- New (D17 new-employer rule): worker taps "Yes, I'm coming" to unlock the employer's number. New screen K19, new employer waiting state E18, differences for trusted employers defined (2.11, 3.2, 3.4, section 8).
- K15/E15 and section 8: compensation contact exception added (contact for that pair stays until settled or 7 days).
- Same-day rescue trigger changed from "under 8 h" to any employer cancel or un-accept under 24 h (3.8). Rescue strip rules and the zero-jobs case clarified.
- Distance bands now 2 km steps (section 6). Categories list aligned to PRODUCT_SPEC section 7 (2.5). OTP expiry 300 s. "I received it" auto-settle 7 days.
- Deferred scope removed or tagged: seeker photos, dark theme and theme setting, repost templates (E04, one-tap repost), intro cards (S02), data saver, offline write queue, saved searches (K11, K12), seeker map (K03), share-job button. See "Deferred items register" (section 13).
- Employer pin picker: new screen E19, first needed in S1 (E01 captures lat/lng), reused in S2 (E03 per-job location). Map provider must be chosen before S1.
- Backups stepper rewritten: default 1 only when N is 3 or more; the steppers prevent combinations over the new-employer cap (no hidden rejection) (2.9).
- Contact window written as one rule plus a short list of exceptions (section 8). Reliability section updated (section 5).
- New section 13 (deferred register) and section 14 (screen-to-slice table). Open questions rewritten (section 12).

**v0.2 (2026-11-21)**
- D5: English only. Removed language-pick screen S01, language switcher, Malayalam reading-level, font, line-height, golden-test and native-review sections. Moved to `docs/DEFERRED_MALAYALAM.md`. Screen IDs S02 onward kept unchanged; S01 is retired.
- App renamed to Find My Work (D10).
- D9: backups added (Needed plus Backups; applicant list Confirmed, Backup, Pending, Rejected; others stay Pending; Standby; "Still coming?"; swap-in-backup; promotion).
- D6/D13: worker cancel flow (K13) with early/late (24 h) warning. D15: E14 un-accept, E11 cancel tiers, E15/K15 compensation, K14 "I was paid", same-day rescue, E16 posting block.
- Reliability states (section 5), approximate location (section 6), auto-complete reminders (7.2), contact window (section 8), visual direction brief (section 11, D16).

**v0.1**: initial draft.

---

## 1. Information architecture

### 1.1 One account, two spaces (D19)
- One account, one phone number, two spaces: "Finding work" (seeker) and "Hiring" (employer). Login is by phone code, so one phone is one identity; the two spaces are never two accounts. The last-used space opens on launch.
- **Home space.** Chosen at sign-up with two big cards, "I want work" and "I'm hiring" (S06, 2.1.7).
- **Top bar.** Shows only a plain, non-tappable label of the current space: lime "Finding work" or blue "Hiring". No chevron, no pressed state, no sheet. It is text, not a button, for touch and for screen readers.
- **The switch.** A deliberate button in the Me tab (S20, 2.1.11). Nowhere else.
- **First switch to a space not yet set up** needs a short one-time setup (S21, 2.1.12): business details to hire, skills and area to work. Date of birth and the verified phone are already on file and never asked again.
- Switching never logs out. Each space has its own bottom bar and its own top-bar label colour.
- **Safety under D19:** a ban or suspension covers both spaces; reliability and record are kept per space; a user cannot apply to their own jobs; the two spaces never show contact details to each other; a new employer gets the normal first-job review the first time they post.
- Possible later, not in the pilot: a gentle "Ready to hire?" prompt for reliable workers.

### 1.2 Seeker bottom tabs (4)
| Tab | Icon | Contents |
|---|---|---|
| Jobs | briefcase | Nearby list feed with distance. Same-day rescue strip when applicable. Filter chips. (No map tab in the pilot, see 2.4.) |
| My Jobs | checklist | Segments: Pending, Confirmed, Standby, Done, Closed |
| Alerts | bell (badge) | Notification centre (pushes and in-app list). Job-alert subscriptions are [Deferred] |
| Me | person | Space switch card (S20), profile, reliability status, settings, help, log out, delete account |

### 1.3 Employer bottom tabs (4, centre action)
| Tab | Icon | Contents |
|---|---|---|
| My Posts | list | Active, Filled, Past; applicant badge per post |
| Post (centre, raised) | plus | Post a job (blank form only; repost from past jobs is [Deferred]) |
| Alerts | bell (badge) | Notification centre |
| Me | person | Space switch card (S20), business profile, "Owed" status, settings, help, log out, delete account |

Labels always visible under icons. Centre Post button carries the employer's primary action.

### 1.4 Screen inventory

**Shared / onboarding**
| ID | Screen | Purpose |
|---|---|---|
| S01 | (retired, D5) | Language pick removed |
| S02 | Welcome | One plain screen (mark, tagline, one button). The multi-card intro stays **[Deferred]** |
| S03 | Phone number entry | +91 and 10 digits; no terms link (consent is S17) |
| S04 | Code entry | 6 boxes, autofill, paste, resend 60 s, lockout (fixed test code locally, D14) |
| S05 | Date of birth | Once only, for everyone; why we ask; confirm sheet. (Was "Age, DOB and terms"; terms moved to S17) |
| S06 | Home space (role cards) | "I want work" or "I'm hiring"; sets the first space (D19) |
| S07 | Location primer (sheet) | Explain why, then OS prompt (approximate only); seeker area |
| S08 | Area picker | Choose area from a bundled list; fallback when location is denied or fails |
| S17 | Terms and Privacy consent | Two unticked boxes, version shown; declined and updated-version states (new) |
| S18 | Under 18 | Polite blocked screen (new) |
| S20 | Me tab: space switch | The only place to switch space (D19) (new) |
| S21 | One-time setup of the other space | Sheet, then K01 or E01 setup variant (new) |
| S22 | Log out dialog | Confirm log out (new) |
| S23 | Terms and Privacy text | Full text page opened from S17 (new) |
| S09 | Notifications | Alerts tab |
| S10 | Profile view/edit (role aware) | See and edit own profile for the current space; date of birth and phone read-only |
| S11 | Settings | Notifications, blocked users, privacy, delete account. Theme and data saver rows are [Deferred] |
| S12 | Report sheet | Pick a reason to report a job or user |
| S13 | Blocked users | Manage blocks |
| S14 | Help / safety tips | Short picture-led guidance |
| S15 | Delete account | Confirm and delete (7-day grace) |
| S16 | Reliability status | Own standing, what affects it, what is limited now |

**Seeker**
| ID | Screen | Purpose |
|---|---|---|
| K01 | Seeker profile setup | Name, area, optional skills and distance. No photo (photos [Deferred]; initials avatar only) |
| K02 | Jobs feed (list) | Nearby jobs, day then nearest; same-day rescue strip |
| K03 | Jobs map | **[Deferred]**. See 2.4 |
| K04 | Filter sheet | Date, category, pay, distance |
| K05 | Job detail | Decide whether to apply; approximate-location treatment |
| K06 | Apply sheet | Confirm application, optional message, number-sharing notice |
| K07 | Employer public profile | Rating, fill stats, late-cancel record. No job history list |
| K08 | My Jobs | Pending, Confirmed, Standby, Done, Closed |
| K09 | Application detail | Status, withdraw/cancel, contact, address, K19 card |
| K10 | Rate employer | Rate after a completed job (paid or not) |
| K11 | Saved searches | **[Deferred]** |
| K12 | Save search sheet | **[Deferred]** |
| K13 | Cancel my attendance | Early/late warning, reason, confirm |
| K14 | "I was paid" prompt | Confirm payment received |
| K15 | Compensation owed to me | "Received" / "Not received" |
| K16 | Still coming? | About 28 h before start |
| K17 | Promoted from Standby | You are in; "I can come" |
| K18 | Re-confirm changed job | After a material edit |
| K19 | Yes, I'm coming (new) | New-employer unlock of both numbers after acceptance |

**Employer**
| ID | Screen | Purpose |
|---|---|---|
| E01 | Employer profile setup | Business or person name, kind, address, pin via E19, home switch (approximate-location rule) |
| E02 | My Posts | Posted jobs by status |
| E03 | Post a job | Create in under 60 seconds; Needed and Backups steppers |
| E04 | Repost picker | **[Deferred]** (repost templates) |
| E05 | Post preview and publish | Final check |
| E06 | Post held for review | Neutral explanation |
| E07 | Employer job detail | Own post, status, edit, cancel |
| E08 | Applicant list | Confirmed / Backup / Pending / Rejected; accept, reject |
| E09 | Applicant profile | Masked until accepted |
| E10 | Edit job | Change details; material edits after acceptance trigger re-confirm |
| E11 | Cancel job sheet | Tier warning with exact owed amount |
| E12 | Mark attendance | Came / no-show per worker, complete job |
| E13 | Rate workers | Rate each worker |
| E14 | Un-accept worker | Reason, consequence, promote backup |
| E15 | Compensation owed | Who to pay, how much, "I paid", status |
| E16 | Posting blocked | Explanation and path to unblock |
| E17 | Confirmation status | "Still coming?" results and swap-in-backup (part of E08) |
| E18 | Waiting for worker confirmation (new) | New-employer state: number locked until the worker taps "Yes, I'm coming" (part of E08) |
| E19 | Location pin picker (new) | One-screen pin picker shared by E01 and E03; nudge buttons and area fallback |

---

## 2. Wireframes (key screens)

### 2.1 Slice 1: identity, onboarding and profiles (S02 to S08, S10, S17 to S23, K01, E01, E19)

Everything in this section is built in slice S1 (section 14). Moments of delight in slice 1 are only W01 (mark on S02, first launch only) and W02 (code accepted on S04). Every other screen, and every error, is plain (WHIMSY section 11).

#### 2.1.0 Flow map and shared rules

```
New user
S02 Welcome -> S03 Phone -> S04 Code -> S17 Terms -> S05 Birth date -> S06 Home space
   -> K01 seeker details (+ area sheet S07 / list S08)   -> K02 Jobs feed
   -> E01 employer details (+ pin E19)                   -> E02 My Posts

Returning user
S02 -> S03 -> S04 -> (first missing step, or straight to the last-used space)

Later, from Me (S20): Switch -> [S21 one-time setup -> K01 or E01 setup variant] -> other space
```

**Onboarding state machine.** After every successful code check the server tells the app the first missing step, in this fixed order: consent (S17), date of birth (S05), under-18 check (S18), home space (S06), home profile (K01 or E01). The app always opens that step. A person who quits half way resumes there after the next login. Each screen saves with its own button, so nothing is ever half saved.

**Why consent comes before date of birth.** The Privacy notice must be shown before we collect more personal data than the phone number. Lawyer to confirm (open question 22).

**Back rules.** S04 back goes to S03 with the number kept. From S17 onward the code has been used and earlier steps are saved, so back never returns to S04 or to a saved step. System back on S17, S05 or S06 opens the dialog "Leave sign up?" (Stay, or Leave, which logs out). A setup variant (S21) uses its own discard dialog (2.1.12).

**Screen count.** A new person reaches the feed in 7 screens: S02, S03, S04, S17, S05, S06, K01. Only three need typing (number, birth date, name); the code normally fills itself. No step counter is shown, because the path differs for returning users.

**No chrome during onboarding.** No bottom bar and no space label until a home space exists (after S06). From K02 or E02 on, the top bar shows the plain space label (2.1.11).

**Shared states (every screen below inherits these unless it says otherwise).**
| State | What the user sees | Rule |
|---|---|---|
| Saving or sending | Primary button shows the loading ring, same width, no layout shift; fields and chips stay visible and are disabled | After 8 s the line "Taking longer than usual." appears under the button |
| Failed save (server) | Inline banner above the button, danger style with icon: "Something went wrong on our side. Your details are still here. Try again." | Input kept. No snackbar for errors |
| No network | Slim banner "No internet" at top plus the inline line "No internet. Your details are still here. Connect and try again." when a button is pressed | Every write needs a connection (3.5). The button stays enabled so the user gets the reason, not a dead control. "Back online" for 2 s after |
| Validation | Message under the field with the circle-alert icon, danger text, never colour only | Shown when the user leaves the field or presses the button, never while still typing (exceptions are stated per screen) |
| Account blocked or suspended | Full-screen explanation with support contact (3.7) | Applies to both spaces (D19) |

**Keyboards.** Phone, code and date fields use the numeric keypad. Name fields use word capitalisation and no autocorrect. All primary buttons are in a sticky bar above the keyboard (the bar rises with the keyboard; content scrolls under it).

**Text scale.** All slice 1 screens must reflow at 200 percent with nothing clipped: buttons and chips wrap to two lines, content scrolls, sticky bars never cover a field that has focus. The only fixed-geometry controls are the code boxes and the three date boxes, which clamp their digits at 1.5x (DESIGN_SYSTEM 5.8) while the labels around them keep growing.

#### 2.1.1 S02 Welcome

```
+--------------------------------+
|                                |
|         [ slip mark ]          |
|         Find My Work           |
|     Work near you. Today.      |
|                                |
|  Find day work near you. Or    |
|  find workers for your shop,   |
|  kitchen or farm.              |
|  For people 18 and older.      |
|                                |
| [ Continue with mobile number ]|
|        Made in Kottayam        |
+--------------------------------+
```
- One plain screen, not the deferred intro cards (those stay [Deferred]). Shown to anyone with no valid saved login, including after log out. A person with a valid saved login never sees it: the app opens the last-used space from cache and refreshes in place.
- One button for new and returning people. The phone number decides which they are, and S03 never says (3.7).
- The mark animates once on the very first launch (W01) and is static every time after.
- States: there are none. No network does not matter here; S03 reports it when a code is requested. While the saved login is being checked the system splash stays up (up to 3 s). After 3 s with a cached login the app opens the cached home; with none, S02 shows.
- Session ended (token revoked or expired): S02 shows with a banner "Your login ended. Enter your number to log in again."
- A11y: focus order is the title (heading), tagline, body text, button. The mark is decorative and excluded. At 200 percent the body wraps to about 8 lines, the button label wraps to two lines and the content scrolls; the mark shrinks to at most 20 percent of the screen height. The sticky button is the only focus target besides the text.

#### 2.1.2 S03 Phone entry

```
+--------------------------------+
| <                              |
| Your mobile number             |
| We send one SMS with a 6-digit |
| code. We do not send ads.      |
|                                |
| Mobile number                  |
| [ +91 | 9 8 7 6 5 4 3 2 1 0 ]  |
| 10 digits                      |
|                                |
| [         Get code           ] |
+--------------------------------+
```
- The `+91` segment is fixed and not editable (DESIGN_SYSTEM 5.7). The field takes 10 digits. The label sits above the field, always visible.
- The Terms and Privacy links are not on this screen. Tapping "Get code" is not consent; consent is S17.
- No phone-number hint picker in the pilot (it needs a Google service and is not needed).

Validation (all done on the phone, repeated on the server):
| Input | Result |
|---|---|
| Letters, spaces, dashes | Not accepted by the keypad filter |
| Paste of `+91 98765 43210`, `098765 43210` or `9876543210` | Normalised: non-digits removed, a leading `91` removed when 12 digits, a leading `0` removed when 11 digits |
| More than 10 digits after normalising | Nothing is cut silently. Error "That is more than 10 digits. Check the number." |
| First digit is 0 to 5 | Error at once, as soon as that first digit is typed: "Mobile numbers start with 6, 7, 8 or 9." Button disabled, the reason is the error line |
| Fewer than 10 digits | Button disabled. The helper "10 digits" is the visible reason and is the field's accessibility hint |
| 10 digits starting 6 to 9 | Button "Get code" enabled |

States:
- Sending: button shows the ring and "Sending code".
- Code requested again within 60 s (for example after "Wrong number?" on S04): error "A code was sent a moment ago. Try again in {time}."
- Rate limit (1 per 60 s, 5 per hour, 10 per day per number, ARCHITECTURE): "Too many codes for this number. Try again in {time}." with a real time (for example "45 minutes").
- SMS provider failure: "We could not send the code. Try again in a minute."
- No network and server error: shared states above. The typed number is kept.
- Never reveals whether the number has an account or is banned.
- Local build: any number in the local test table works with the fixed test code (D14). Not visible to users.
- A11y: focus lands in the field on open and the keypad opens. Reading order: heading, body, field (read as "Mobile number, country code plus 91, 10 digits"), helper, button. Errors are announced as a live region when they appear. At 200 percent the heading wraps and the field stays 56 dp tall with the digits at body size; the sticky button wraps its label.

#### 2.1.3 S04 Code entry

```
+--------------------------------+
| <  Enter the 6-digit code      |
| Sent to +91 98765 43210        |
| [Wrong number?]                |
|                                |
| [ 4 ][ 8 ][ 1 ][  ][  ][  ]    |
| (status line, see table)       |
|                                |
| Resend code in 0:42            |
| [Did not get the code?]        |
| [          Verify          ]   |
+--------------------------------+
```
- Six boxes drive one hidden numeric field (OtpField, DESIGN_SYSTEM 5.8). Typing fills the next box (auto-advance); backspace moves back one box. The first box is active on open and the keypad opens.
- **Autofill.** Android SMS Retriever with the one-time-code hint, no SMS permission. When the SMS arrives the boxes fill by themselves and the code is submitted.
- **Paste.** Pasting any text fills the boxes from the first run of 6 digits found in it ("Your code is 481923" works). Other characters are dropped.
- **Auto-submit.** The sixth digit sends the code. "Verify" is also there as a button for the failure states and for people who want to press it (disabled until 6 digits).
- The number shown is the one that was sent to. "Wrong number?" goes back to S03 with the number kept.
- Timing is kept as end timestamps, not as ticking counters, so the screen is right after the app goes to the background and comes back.

| State | Boxes | Status line (icon + words) | Actions |
|---|---|---|---|
| Waiting | Empty, first active | none | Resend countdown "Resend code in 0:42" (60 s) |
| Typing | Fill left to right | none | Verify enabled at 6 digits |
| Checking | Filled, disabled | Ring + "Checking the code" | none |
| Success (W02) | Fill lime with ink digits, one light haptic, about 440 ms, then next screen | Announced: "Code verified" | none |
| Wrong code | Cleared, red 2 dp border, 2 short shakes (6 dp, 240 ms, none with reduce-motion), no haptic | "That code is not right. Try again." then "4 tries left" | Typing clears the error |
| 5th wrong code (lockout) | Disabled | "Too many wrong codes. Try again in {time}." | Resend hidden. Only "Wrong number?" works. The lockout is kept by the server: reopening the app shows the same screen with the time left. Default length 15 minutes |
| Expired (300 s) | Disabled, grey | "This code ran out. Get a new one." | "Get a new code" button shown at once if the 60 s has passed |
| Resend available | Cleared on tap | Countdown becomes the text button "Get a new code" at 0:00 | After tap: new code sent, old code is dead, countdown restarts, announced "New code sent. Use the newest code." |
| Resend refused (5 per hour, 10 per day) | unchanged | "Too many codes for this number. Try again in {time}." | none |
| Not received after 30 s | unchanged | The link "Did not get the code?" appears | Opens a help sheet: check the number shown, wait up to a minute then ask for a new code, or try later |
| No network when checking | Stay filled | Banner "No internet" + "No internet. Your code is still here. Connect and try again." | "Verify" tries again |
| SMS or server failure | unchanged | "Something went wrong on our side. Your code is still here. Try again." | "Verify" |

- No delight anywhere except W02 on success. Errors have no animation beyond the allowed shake and no haptic.
- Local build: one fixed test code (D14).
- A11y: the six boxes are one text field ("6 digit code, 3 entered"). Autofill and paste both work with TalkBack. Focus order: back, heading, number line, "Wrong number?", code field, status line, countdown or resend, help link, Verify. The countdown is not read every second: it announces once at the start ("You can ask for a new code in 60 seconds") and once at 0:00 ("You can ask for a new code now"). Status lines are live regions. At 200 percent the boxes narrow (never below 44 dp wide) and their digits clamp at 1.5x; everything else wraps; the heading may take three lines.

#### 2.1.4 S17 Terms and Privacy consent (and S23 text viewer)

```
+--------------------------------+
| Before you start               |
| Find My Work helps workers and |
| employers find each other.     |
|  - We are not the employer.    |
|  - You and the employer settle |
|    pay directly.               |
|  - We keep your details to run |
|    the app. The Privacy notice |
|    tells you how.              |
|                                |
| [ ] I accept the Terms of use. |
|     Version 1.0, 22 Nov 2026   |
|     Read the Terms of use      |
| [ ] I agree to the Privacy     |
|     notice.                    |
|     Version 1.0, 22 Nov 2026   |
|     Read the Privacy notice    |
|                                |
| Tick both boxes to continue.   |
| [      Agree and continue    ] |
| Not now                        |
+--------------------------------+
```
- Two separate boxes, never pre-ticked, because agreeing to the Terms and agreeing to how data is used are different things. The whole row is the tap target (48 dp minimum).
- **Version shown.** Each document shows its version and date, read from config (`terms_version`, `privacy_version`). The server stores which versions were accepted, the time and the app build. The local and pilot-test builds show the placeholder text until the lawyer review (BACKLOG); real users must never see placeholders.
- "Read the Terms of use" and "Read the Privacy notice" open S23, a plain scrolling text page with the title, version and date line and no accept button. Back returns to S17 with the boxes as they were. The text is bundled in the app so it opens without internet. If the server says the version is newer than the bundled text when the user agrees, the screen shows "We updated the terms while you read. Read them again." and updates the bundled text copy from the server on the next load.
- Button disabled until both are ticked; the visible reason is "Tick both boxes to continue."
- **Consent declined.** "Not now" shows a plain state on the same screen: title "You need to agree to use the app", body "We cannot make an account without your agreement. We will remove your number from our system." Buttons: "Go back and read" (primary) and "Log out" (text). No illustration, no delight. Default: the unfinished account is deleted within 24 hours (open question 23).
- **Updated documents (returning user).** If a document has a newer version than the one the user accepted, S17 appears at login with only the changed documents, title "We updated our terms", body "Read the new version, then agree to keep using the app." Declining logs the user out with the same declined state.
- Saving errors: shared states.
- S23 states: skeleton while a server copy loads, then text; failure "Could not open this text. Try again." with Retry. A long text is a scrolling page with headings that screen readers can jump between.
- A11y: focus order: heading, intro, three points, Terms checkbox, "Read the Terms of use", Privacy checkbox, "Read the Privacy notice", reason line, button, "Not now". Checkboxes announce "Checkbox, not ticked, I accept the Terms of use, version 1.0". Links are read as links, with the document name. At 200 percent the page scrolls; the button bar stays pinned and wraps to two lines. Text links keep 48 dp height.

#### 2.1.5 S05 Date of birth (once only)

```
+--------------------------------+
| Your date of birth             |
| We ask once, to check that you |
| are 18 or older.               |
|                                |
|  Day     Month     Year        |
| [ DD ]   [ MM ]   [ YYYY ]     |
|                                |
| [i] Why we ask                 |
|  Find My Work is for people 18 |
|  and older. We use your date   |
|  of birth only to check your   |
|  age. Other people never see   |
|  it. You cannot change it later|
|                                |
| [         Continue         ]   |
+--------------------------------+

Confirm sheet
+--------------------------------+
| Is this right?                 |
| 14 March 2001                  |
| You cannot change your date of |
| birth after this.              |
| [      Yes, save it        ]   |
| [        Change it         ]   |
+--------------------------------+
```
- Three numeric boxes (day 2 digits, month 2, year 4). Typing the last digit of a box moves to the next. Backspace on an empty box moves back. No calendar picker: a picker means scrolling through many years on a cheap phone.
- The "Why we ask" note is always visible, not hidden behind a tap, with the info icon and the heading word.
- Asked once, for everyone, in either space. It is never shown again, and S10 shows it only as "Saved. It cannot be changed." (D19: already on file when the other space is set up.)
- **Validation** (on Continue, or when all 8 digits are in):
  | Input | Message |
  |---|---|
  | A box empty | "Enter the day, month and year." |
  | Not a real date (31 Feb, month 13, day 0) | "That date does not exist. Check the day and month." |
  | In the future | "That date has not happened yet. Check the year." |
  | Year more than 100 years ago | "Check the year." |
- **Confirm sheet.** After a valid date, the sheet repeats it with the month spelled out ("14 March 2001") so a swapped day and month is easy to see. "Yes, save it" saves; "Change it" closes the sheet with the boxes as they were. The sheet cannot be dismissed by tapping outside while the save is running.
- On save the server computes the age on the IST date and answers either "18 or older" (go on to S06) or "under 18" (S18). The date is stored either way, so a refused person cannot try again with a different date.
- A genuine typing mistake after saving is corrected only by support in the pilot (open question 24).
- States: saving, failed save, no network: shared states.
- A11y: three labelled fields (Day, Month, Year) in one group named "Date of birth"; each reads its hint ("Day, 2 digits"). Auto-advance is announced by focus moving, not by extra speech. Errors are live regions and name the field when one box is the cause. The confirm sheet announces "Is this right? 14 March 2001" on open and returns focus to Continue on close. At 200 percent the labels wrap above the boxes, the boxes keep their fixed width and clamp digits at 1.5x, and the note wraps below.

#### 2.1.6 S18 Under 18

```
+--------------------------------+
| (i)                            |
| You must be 18 or older        |
| Find My Work is for people 18  |
| and older. We cannot make an   |
| account for you now. You can   |
| use the app once you turn 18.  |
| Log in again then.             |
| [          Log out         ]   |
+--------------------------------+
```
- Calm and polite. Status icon only, no illustration, no blame, no lecture (WHIMSY section 11).
- Back does nothing (no earlier screen can change the answer). The only action is "Log out".
- Logging in again before the 18th birthday shows this screen again. After the birthday the same login goes straight on to the next missing step; nothing is asked twice.
- A11y: the heading takes focus when the screen opens and is announced. At 200 percent the text wraps and scrolls; the button is pinned.

#### 2.1.7 S06 Home space (role cards)

```
+--------------------------------+
| What do you want to do first?  |
| +----------------------------+ |
| | I want work             [v]| |
| | Find jobs near me          | |
| +----------------------------+ |
| +----------------------------+ |
| | I'm hiring                 | |
| | Post a job, free           | |
| +----------------------------+ |
| You can use the other side     |
| later. Open Me and tap the switch button. |
|                                |
| Pick one to continue.          |
| [         Continue         ]   |
+--------------------------------+
```
- The two cards reuse the mode sheet card as built (`_ModeCard` in `mode_sheet.dart`): title in title2, body in body, at least 120 dp tall, the selected card gets the mode fill (lime for work, blue tint for hiring), a 2 dp border and a check. Engineering extracts the card into a shared widget. The mode sheet itself is no longer opened from the top bar (D19), and is not used anywhere in the pilot.
- Neither card is selected on arrival. Tapping selects (a mistaken tap costs nothing); "Continue" confirms. Reason line shown while nothing is picked: "Pick one to continue."
- The card is chosen as the home space and sets the first space the user lands in. Nothing about the choice is permanent: D19 lets the user set up and switch to the other side from Me.
- Copy replaces "You can switch any time." (it said the switch can be done anywhere) with the sentence above, which says where the switch is.
- No stamp or animation on selection beyond the standard chip colour change. The space label then appears in the top bar of the first real screen.
- Save failure and no network: shared states; the selection is kept.
- A11y: the two cards are one single-choice group, announced "Choose where to start, 2 choices", each as "I want work, Find jobs near me, not selected" (selected state on the chosen one). Focus order: heading, card 1, card 2, note, reason line, Continue. At 200 percent card text wraps and the cards grow; they never clip.

#### 2.1.8 S07 Location primer, S08 Area picker (seeker area)

```
S07 sheet (from the Area row in K01)     S08 Area picker
+------------------------------+        +------------------------------+
| Find jobs near you           |        | < Choose your area           |
| We use your location once    |        | Pick the junction nearest    |
| to find your area. We save   |        | you: Collectorate, Baker     |
| the area, not your exact     |        | Junction, Nagampadam or      |
| spot.                        |        | Thirunakkara.                |
| [  Use my location  ]        |        | ( ) Baker Junction           |
| [ Choose my area myself ]    |        | (o) Collectorate             |
+------------------------------+        | ( ) Nagampadam ...           |
                                        | [        Save area        ]  |
                                        +------------------------------+
```
- The app asks for approximate location only. It reads it once, picks the nearest area from the area list, and throws the reading away. It stores the area and the area's centre point, never the position. (D12 spirit; engineering to confirm in ARCHITECTURE.)
- Location results:
  | Result | What happens |
  |---|---|
  | Allowed, found within 10 s | K01 shows the nearest area in the Area row with "Change" |
  | More than 40 km from Kottayam | S08 opens with "You seem to be outside Kottayam. Choose an area." |
  | Denied, or services off | S08 opens with "Choose your area to see jobs near you." No repeated prompts, no pushing to settings |
  | No fix in 10 s | S08 opens with "We could not find your location. Choose your area." |
- While finding: sheet shows the ring and "Finding your area".
- S08 is one single-choice list. The area list is bundled with the app, so S08 always works with no internet. Rows are 56 dp, the chosen row has the check. "Save area" is disabled until one is chosen, with the reason "Choose an area to continue."
- Load failure (only if the list comes from the server): "Could not load the areas. Try again." with Retry.
- No empty state.
- A11y: sheet announces its title on open and returns focus to the Area row on close. S08 is a radio group, "Choose your area, 20 choices". Focus order: heading, helper text, list rows, Save area. At 200 percent rows wrap and grow.

#### 2.1.9 K01 Seeker profile (first setup)

```
+--------------------------------+
| Your details                   |
| Your name                      |
| [ Arun Kumar              ]    |
| Employers see "Arun K." until  |
| they confirm you.              |
| Your area                      |
| [ Thirunakkara          >  ]   |
| We save your area, not your    |
| exact spot.                    |
| Skills        Optional. Pick 5 |
| (Waiter)(Kitchen)(Workshop)    |
| (Vehicle)(Shop)(Delivery)      |
| (Events)(Loading)(Farm)        |
| (Cleaning)(Other)              |
| How far will you go?           |
| (2 km)(5 km)(10 km)(15)(25)    |
| Optional. You can change this. |
|                                |
| [         Continue         ]   |
+--------------------------------+
```
- Required: name and area. Optional: skills and distance. A skip line is not needed because optional fields simply stay empty. The reason line while disabled: "Enter your name and choose your area to continue."
- **Name rules.** 2 to 40 characters, letters, spaces, dots, apostrophes and hyphens, no digits, spaces trimmed. Messages: "Enter your name." (empty), "Use letters only." (digits or symbols), "That name is too long. Use up to 40 letters." (over 40), "This name cannot be used. Enter your own name." (the server's reserved-name and screening rules; no reason is given).
- **Area row.** Opens S07 (location sheet), which ends in S08 if needed. Shows the area name once chosen, with the chevron.
- **Skills.** The same 11 categories as the job categories (2.5), written in worker words: Waiter or catering, Kitchen helper, Workshop helper, Vehicle helper, Shop helper, Delivery, Event work, Loading, Farm work, Cleaning, Other. Multi-select, up to 5. At 5 the other chips are disabled with the visible line "You can pick up to 5." Selected chips carry the check and a thicker border (DESIGN_SYSTEM 5.2).
- **Distance.** Single-select chips 2, 5, 10, 15, 25 km, default 10 km (Q15). Shown as selected from the start so the default is visible.
- **Setup variant (S21).** Title "Set up finding work"; the line "Your number and age are already saved." sits under the title; the button reads "Save and switch"; nothing is prefilled from the other side.
- **Onboarding variant.** Back opens "Leave sign up?" (2.1.0). After Continue the user lands on K02 with the home space label in the top bar.
- States: saving, failed save, no network, name error: shared states. Profile fetch for S10 edit shows skeleton fields while loading.
- A11y: focus order: heading, name field, name helper, Area row, area helper, Skills group, Distance group, reason line, button. Skills read as one group "Skills, optional, pick up to 5, 2 picked" with each chip as a checkbox; Distance reads as "How far will you go, 5 choices, 10 kilometres selected". Chips wrap onto rows (no horizontal scroll) so every chip is reachable by swipe and by switch access. At 200 percent each chip may take two lines; rows wrap; the sticky button wraps.

#### 2.1.10 E01 Employer profile and E19 pin picker

```
E01                                        E19 Pin picker
+--------------------------------+        +------------------------------+
| Your hiring details            |        | < Set your location          |
| Business or your name          |        | +--------------------------+ |
| [ Hotel Anand            ]     |        | |       [ map tiles ]      | |
| Workers see this name on your  |        | |          (pin)           | |
| jobs.                          |        | |                  [+][-]  | |
| What kind of employer are you? |        | +--------------------------+ |
| (Hotel or restaurant)(Caterer) |        | [ Use my current location ]  |
| (Workshop)(Shop)(Farm)         |        | Near Thirunakkara            |
| (Event organiser)(Household)   |        | Move the map so the pin is   |
| (Other)                        |        | on your door.                |
| Address                        |        | Move pin with buttons        |
| [ Main Rd, Thirunakkara  ]     |        | [     Confirm location    ]  |
| Street, building and area.     |        +------------------------------+
| Pin on the map                 |
| [ Pin set near Thirunakkara >] |
| [ ] This place is also my home |
| [i] Workers will see this      |
|  address before they apply.    |
| [i] Your first job is checked  |
|  before workers see it.        |
| [         Continue         ]   |
+--------------------------------+
```
**E01 fields.**
- Business or person name: required, 2 to 60 characters; letters, digits, spaces and `. , & ' -`. Messages: "Enter a name." and "That name is too long. Use up to 60 letters." Same screening and reserved-name rule as K01 ("This name cannot be used. Enter your own name.").
- Employer type: required single choice among Hotel or restaurant, Caterer, Workshop, Shop, Farm, Event organiser, Household, Other. If none is chosen when Continue is pressed: "Pick one."
- Address: required, 5 to 120 characters, two lines, helper "Street, building and area." Error "Enter your address."
- Pin: required, set in E19. The row reads "Set the pin" until done, then "Pin set near {area}". Error "Set the pin to continue."
- Switch "This place is also my home": shown for every type except Household (which is always a home, so the switch is hidden and treated as on). Default off.
- Reason line while disabled: "Fill in the name, kind, address and pin to continue."

**The approximate-location rule (D12, D17), shown to the employer here and obeyed from S2 on.**
| Setting | What workers see before they are confirmed | Note on this screen |
|---|---|---|
| Household, or "This place is also my home" on | A circle on the map and a distance band only. The exact address opens after acceptance | "Workers see only an approximate area until you confirm them. Your exact address stays private." |
| Hotel or restaurant, Workshop, Shop, Farm, with the switch off | The exact address of the premises | "Workers will see this address before they apply." |
| Caterer, Event organiser or Other, with the switch off | The exact address of this base, unless a job sets its own place in E03 | The premises note above plus "Each job can use its own place when you post." |
- The employer's own screens always show the exact pin. The circle's centre is a fixed offset stored per job (S2), so it cannot be found by moving around (D12).
- Household name: workers see "Home in {area}" (or "Private home" with no area), never the person's name or address (D22 C10; supersedes open question 25). The helper is "Workers see Home in {area}, not your name."
- New employer note: "Your first job is checked before workers see it. This usually takes a short while." (D17; founder-verified employers skip it.) Shown once here as an info row; repeated at the first post.
- **Setup variant (S21).** Title "Set up hiring", the intro line "Your number and age are already saved." and the button "Save and switch" (D19).

**E19 Pin picker.** One screen shared with E03 in slice 2.
- A map with a fixed pin in the centre; dragging moves the map. Zoom buttons (+ and -, 48 dp) in addition to pinch. "Use my current location" asks for approximate location, then centres the map there. No address search (BACKLOG G2). A line under the map names the nearest area from the bundled area list: "Near {area}".
- "Move pin with buttons" opens four arrow buttons (north, south, east, west) that move the pin 50 m each, so a screen-reader user, a switch user or anyone who cannot drag can place it. A short link "Choose my area instead" sets the pin to the area's centre through S08.
- "Confirm location" returns the pin to E01. It is always enabled once a pin exists.
| State | What the user sees |
|---|---|
| Tiles loading | Grey map block with "Map is loading" (no spinner on the map); controls usable |
| Tiles failed or no network | "The map did not load. You can choose your area instead." with the S08 list as the fallback; the pin then equals the area centre |
| Finding location | Ring in the button and "Finding your location" |
| Permission denied or location off | "Location is off for this app. Move the map by hand." The map and buttons still work |
| No fix in 10 s | "We could not find your location. Move the map by hand." |
| Fix is rough (worse than about 100 m) | Pin placed, line "Your location is not exact. Move the pin to your door." |
| Pin is more than 40 km from Kottayam | Line "This is outside Kottayam. Find My Work works in Kottayam for now." Confirm still works (open question 26) |
- Saving the E01 form: shared states.
- A11y (E01): focus order: heading, name, name helper, type group, address, address helper, pin row, home switch, info rows, button. The type group is single-choice ("What kind of employer are you, 8 choices"). Info rows are read after the control they explain. At 200 percent chips wrap to many rows and the address field grows to four lines.
- A11y (E19): the map is one element: "Map. The pin is near Thirunakkara." (updated live when it moves). The nudge buttons and "Choose my area instead" give a full non-drag path. Focus order: back, map, zoom in, zoom out, Use my current location, area line, Move pin with buttons, Choose my area instead, Confirm location. At 200 percent the map height shrinks to keep the buttons and Confirm on screen without scrolling the map itself.

#### 2.1.11 S20 Me tab: the space switch, and S10 profile

```
+--------------------------------+
| Finding work            [bell] |   top bar: plain label, not a button
|--------------------------------|
| [mark] Arun K.                 |
|        You are finding work    |
|                                |
| +----------------------------+ |
| | Hiring side                | |
| | Not set up yet. Set up     | |
| | takes about a minute.      | |
| | [  Set up hiring  ]        | |
| +----------------------------+ |
| The two sides are kept apart.  |
| You cannot apply to your own   |
| jobs.                          |
|                                |
| Profile              >         |
| Safety               >         |
| Help                 >         |
| Settings             >         |
| [Log out]                      |
| Jobs  MyJobs  Alerts  [Me]     |
+--------------------------------+
```
**Top bar label (D19).** The top bar of every home tab shows the current space as plain text with a fill (lime "Finding work", blue "Hiring"). It has no chevron, no pressed state and no tap action. TalkBack reads it as plain text ("Finding work"), not as a button. It never opens the mode sheet.

**The switch.** A deliberate button on the Me tab inside the "other side" card. It cannot be reached by accident from any other screen.
| Other side is | Card says | Button | What happens on tap |
|---|---|---|---|
| Set up | "Hiring side. Set up and ready." | "Switch to hiring" (or "Switch to finding work") | The label and bar colours cross-fade (150 ms) and the user lands on the first tab of the other space (Jobs or My Posts). A short snackbar: "You are now hiring." The server is told the last-used space; a failed notice is retried quietly, the switch itself works offline |
| Not set up | "Hiring side. Not set up yet. Set up takes about a minute." | "Set up hiring" (or "Set up finding work") | Opens the one-time setup (2.1.12) |
- No confirmation dialog for a plain switch: it is reversible and nothing is lost.
- Switching is never blocked by reliability limits, a posting block (E16) or open jobs on either side. A ban or suspension covers both spaces (D19) and shows the full-screen explanation instead.
- Active booked jobs, applications, posts and notices stay where they are. Alerts show the current space only.
- Safety rules kept (D19): one phone means one identity; reliability and record are kept per space; a user cannot apply to their own jobs; the two spaces never show contact details to each other; a new employer gets the normal first-job review.
- Not in the pilot: a "Ready to hire?" prompt for reliable workers (D19, later).
- Slice 5b note: a push meant for the other space opens a small sheet "This is about your {space}. Switch to see it." with "Switch" and "Not now". It never switches by itself (open question 27).
- No badge or count for the other side in slice 1; the card shows only set up or not.

**S10 Profile (Me, then Profile).** Shows the current space's profile for edit. Seeker: name, area, skills, distance, the same fields and rules as K01. Employer: name, type, address, pin (E19), home switch, same rules as E01. Read-only rows for both: "Date of birth: Saved. It cannot be changed." and "Mobile number: {number}. Verified." with the line "To change your number, write to support." (number change is not in the pilot). The sticky button "Save changes" is enabled only when something changed. Success: snackbar "Changes saved." States: skeleton while loading, failed save, no network (shared states). Changing the household or premises setting affects only future posts; jobs already posted keep how they were shown.
- A11y (S20, S10): focus order: top bar label, header, card title, card status, switch button, kept-apart note, Profile, Safety, Help, Settings, Log out. The switch button announces its result: "Now hiring. My Posts." At 200 percent the card text wraps, the button label wraps to two lines, and the header row stacks the mark above the name.

#### 2.1.12 S21 One-time setup of the other space

```
Sheet                                 Then a full screen
+------------------------------+     +------------------------------+
| Set up hiring                |     | < Set up hiring              |
| This takes about a minute.   |     | Your number and age are      |
| Your number and age are      |     | already saved.               |
| already saved.               |     | (E01 fields)                 |
| [      Start setup      ]    |     | [   Save and switch   ]      |
| [        Not now        ]    |     +------------------------------+
+------------------------------+
```
- Needed once per space, on the first switch to a space that has no profile. Date of birth and the verified phone are never asked again.
- **To hiring:** E01 setup variant (name, kind, address, pin). **To finding work:** K01 setup variant (name, area, optional skills and distance). Fields start empty; nothing is copied between spaces.
- "Save and switch" saves the profile and the switch in one step. On success the user lands on the first tab of the new space and sees the snackbar "Saved. You are now hiring." (or "Saved. You are now finding work."). No celebration.
- "Not now" closes the sheet and nothing changes. Leaving the setup screen with typed input opens a dialog: "Leave setup?" / "What you typed will not be saved." / "Keep editing" (primary) / "Leave". Leaving returns to Me in the same space.
- If the app is closed mid-setup nothing is saved and the card on Me still says "Not set up yet."
- Failure to save: shared states; the user stays on the form and the space does not change.
- First switch to Hiring also shows the new-employer first-job note (2.1.10).
- A11y: the sheet announces its title on open; Start setup takes focus first; closing returns focus to the card's button. The setup screens follow K01 and E01 notes.

#### 2.1.13 S22 Log out, and returning-user login

```
Dialog
+------------------------------+
| Log out?                     |
| You will need a new code to  |
| log in again. Your profile   |
| and jobs stay saved.         |
| [       Log out       ]      |
| [   Stay logged in    ]      |
+------------------------------+
```
- Log out is the text button at the bottom of Me. It opens this dialog (a dialog is allowed for log out, DESIGN_SYSTEM 5.12). "Stay logged in" is the same size and weight as "Log out" and is the first focus.
- On "Log out": the session ends on this phone, cached lists and profile data on the phone are cleared, and S02 shows. The phone number is not remembered or prefilled on the next login (shared phones are common).
- Log out always works, even with no internet: the phone signs out at once and tells the server later. A failed notice is never shown to the user.
- Nothing is deleted on the server. Jobs, reliability, ratings and both profiles stay.

**Returning-user login.** Same screens: S02, S03, S04. After the code is accepted the server says where to go:
| Account state | Goes to |
|---|---|
| Everything done | The last-used space, first tab. No consent or profile questions |
| No consent, or a newer Terms or Privacy version than accepted | S17 (update variant for a newer version) |
| No date of birth | S05 |
| Under 18 | S18 |
| No home space chosen | S06 |
| Home profile missing | K01 or E01 for the home space |
| Other space not set up | Nothing: it only shows as "Not set up yet" in Me |
| Banned or suspended | Full-screen explanation (3.7), after the code is checked. The number is proven at that point |
| Marked for deletion (7-day grace) | Handled in slice 7 (S15); not reachable in slice 1 |
- Before the code is checked nothing about the number is revealed. A banned, new or returning number gets the same S03 and S04 messages.
- Login on a second phone ends nothing on the first phone in the pilot. Each phone has its own session.
- A11y (S22): the dialog announces its title and body on open; focus starts on "Stay logged in" and returns to the Log out button when closed. At 200 percent the two buttons stack and the dialog scrolls inside the screen.
- A11y (returning flows): every redirect announces the new screen's heading; no screen traps the back button except where this section says so.

### 2.2 Role pick: see S06 in 2.1.7
The old text lived here. The cards, the "I want work" and "I'm hiring" wording and the first-profile step are now specified in 2.1.7, 2.1.9 and 2.1.10.

### 2.3 Nearby jobs feed (K02), list only

Specified in full in 2.18.2 (slice 3), with the thin-supply states in 2.18.4. Short form: header with the space label and bell, area row with "Change", chips (Today, Tomorrow, Next 7 days, Work type, Within {km} km, Filters), day headers, job cards in the server order (same-day rescue first, then IST day, then nearest), 20 per page, a Farther away section when fewer than 4 jobs are in range, pull to refresh, skeletons, cached list with a banner when offline. Restricted or paused workers see greyed cards with the reason (section 5, built in S6). The alert-me bell and saved searches are not in the pilot ([Deferred]).

### 2.4 Map: deferred
The seeker Map tab and K03 are [Deferred] (SPEC section 12). Pilot is list feed with distance only. Notes for later only:
- A List | Map segmented control under the top bar in K02, same filters for both, list fallback when tiles fail, approximate jobs drawn as the stored circle (not a pin).
- The employer pin picker (E19) is **not** deferred: employers need it to set their location. It is first needed in **S1** (E01 captures lat/lng for the employer profile) and reused in **S2** (E03 can set a different location per job, for example a household job). The map provider (or a no-tiles fallback) must therefore be chosen before S1 starts. E19 is one screen: map or coordinate view, "use my current location" button, editable address text, a "Confirm location" button. The provider is a build decision, not a UX one.
- Job detail shows the approximate-area circle as a simple drawn graphic with no map provider needed (section 6).

### 2.5 Filters (K04) (bottom sheet)

Specified in full in 2.18.3 (slice 3): Day (Today, Tomorrow, Next 7 days, Pick a date), Type of work, Pay (type first, then an optional minimum), Distance (5, 10, 25 km, Anywhere in Kottayam; filter radii, separate from the 2 km display bands), applied with "Show jobs". "Save this search" is not shown ([Deferred]). The category list below stays the reference for the first 11; the app reads names from the categories table (D23).

Category list (one list, matches PRODUCT_SPEC section 7; the seed data in docs/sql/06 must match it): catering / waiter, kitchen helper, workshop assistant, automotive helper, shop assistant, delivery, event staff, loading, farm, cleaning, other. Icon set in 4.3 follows the same 11.

### 2.6 Job detail (K05)

Specified in full in 2.18.7 (slice 3). Superseded points from the first draft: the exact street address is not shown before applying (it is sealed, D22 C16, G32); the employer is not labelled "new" or "unverified" and the rating shows "New" only when there are no ratings and no "Verified" tag exists in S3; the flag menu (Report, Block) arrives with S7; the sticky CTA states other than the disabled button arrive with S4. The CTA state list kept for S4: Apply; Applied (opens K09); "Apply as backup" when confirmed spots are full but backups are open; "Spots full" (disabled) with "See similar jobs"; Ended; Job cancelled. Approximate treatment and the 2 km band follow section 6. No job photos in the pilot ([Deferred]).

### 2.7 Apply (K06) (bottom sheet, tap then send)

```
+--------------------------------+
| Apply for Wedding waiter       |
| Sat 23 Nov, 4-10 PM, Rs 800    |
| Message (optional)             |
| (I can reach on time)(I have   |
|  experience)(I have a bike) [__]|
| [i] If the employer confirms   |
|  you, you and the employer     |
|  can see each other's phone    |
|  numbers.                      |
| [   Send application   ]       |
+--------------------------------+
```
- No DOB or profile gate here (S05 already collected it). Time-clash warning if the seeker has a Confirmed job that overlaps.
- Number-sharing notice is always shown at the first apply and as a one-line reminder afterwards ("Your number is shared only after you are confirmed and say you are coming"). The wording is true for both trusted and new employers because the K19 step only delays the reveal.
- After send: "We will tell you when the employer decides" and "See my applications".
- Blocked or ineligible (restricted, paused): the CTA never opens the sheet; see section 5. A blocked user sees the job as unavailable (section 9).
- First apply also shows the one-line "Pay is settled directly with the employer" note with a link to safety tips (S14).

### 2.8 My Jobs (K08)

```
+--------------------------------+
| My Jobs                        |
| (Pending 2)(Confirmed 1)(Standby 1)(Done)(Closed)|
| +----------------------------+ |
| | Wedding waiter   [Pending] | |
| | Sat 23 Nov 4 PM   Rs 800   | |
| | Applied 2 h ago [Withdraw] | |
| +----------------------------+ |
| | Tea stall helper [Confirmed]| |
| | Tomorrow 9 AM  Rs 600      | |
| | [Call][WhatsApp][Directions]| |
| | [Cancel my attendance]     | |
| +----------------------------+ |
| | Hotel Anand job [Confirmed]| |
| | Sat 9 AM  Rs 700           | |
| | [ Yes, I'm coming ]  (K19) | |
| | Number unlocks when you tap| |
| +----------------------------+ |
| | Catering   [Standby #1]    | |
| | You are first backup. If a | |
| | spot opens you get it.     | |
| +----------------------------+ |
+--------------------------------+
```
- Status words (icon + word, never colour alone): Pending (clock), Confirmed (check), Standby (hourglass, with queue position), Done (flag), Closed (neutral dash).
- A Confirmed job with the K19 step still open shows the "Yes, I'm coming" button inline and no Call/WhatsApp buttons (they appear after the tap). Directions and the exact address are available from acceptance.
- Confirmed sorted soonest; today's job on top.
- "Closed" holds: job filled and finished while you were Pending, job ended, job cancelled (no fault), withdrawn, and employer-rejected. Wording is neutral ("Job ended", "Not selected").
- Done shows "Rate" and "I was paid?" until answered; they are independent (rating does not wait for payment).
- Compensation card (K15) appears pinned at the top of My Jobs when owed.

### 2.9 Slice 2: an employer posts a job (E03, E05, E06, E07, E02, E16 minimal, E19 reused)

Built in slice S2 (section 14). The only moment of delight is W08 on a real, published success. The preview, every error, the held screen and the posting block are plain (WHIMSY section 11). Server facts come from `post_job` and `cancel_job` (SLICE0_LOG, PII changes 2026-11-23). The app never branches on error text, only on the `message` code and `hint`.

#### 2.9.0 Flow map and shared rules

```
Post tab / "Post a job"
   |
   v
E03 form (one scrolling page, draft saved on this phone)
   | tap "Preview and post": client checks every field, shows all problems at once
   v
E05 preview (read only, "Edit" goes back with everything kept)
   | tap "Post job" -> post_job
   +--> ok, moderation clear ........ Success (W08) ---> My Posts (E02)
   +--> ok, moderation held ......... E06 held (no delight) ---> My Posts (E02)
   +--> ok:false POLICY ............. back to E03, text fields marked
   +--> error code .................. back to E03 or E05, see 2.9.2
```

- **Entry.** The centre Post tab (1.3) and the "Post your first job" button in an empty My Posts. Both open E03. The tab is the same for new and trusted employers.
- **One page, not a wizard.** E03 is one scrolling form with six groups in a fixed order: What work, When, Pay, How many people, Where, Details. The server needs 12 values; the category fills most of them (2.9.1), so a returning employer posts in about 30 seconds and a new one in under 60 (the old budget stands).
- **When errors show.** Not while typing. A field shows its error when the user leaves it after typing in it, and all errors show when "Preview and post" is tapped. This is the one screen where the primary button is **not** disabled with a reason line (the slice 1 pattern, 2.1.0), because 12 reasons on a long form are noise. Instead a top banner counts the problems ("Fix 2 things to continue"), the page scrolls to the first one, focus moves to it, and each problem has its own message under its field.
- **Writes need a connection (3.5).** Edits on the form and the preview work offline. Only "Post job" needs a connection. Offline: the button shows the inline "No internet" line, the job stays on screen, and nothing is queued.
- **No double posts.** The form creates one request id when it opens and keeps it inside the draft. Every "Post job" tap for the same job sends that same id, so a retry after a timeout cannot make a second job (the server returns the first job with `replayed`). A new id is made only after success, a held result, or when the user chooses "Start over".
- **Counts against the new-employer limits.** A new employer may post 2 jobs a day and have 3 open at once (config). A blocked-by-screening attempt counts toward the daily 2 (the server counts it). The form never shows the remaining count, because the app cannot know it (open question 35); it explains the limit only when the limit is hit.

#### 2.9.1 E03 Post a job

```
E03 (top of page)                        E03 (middle)
+--------------------------------+      +--------------------------------+
| <  Post a job                  |      | Pay                            |
|--------------------------------|      | Rs [ 800        ]              |
| (!) Fix 2 things to continue   |      | (Rs 700)(Rs 800)(Rs 1000)      |
| What work?                     |      | (per day)(per hour)(whole job) |
| [Waiter][Kitchen][Workshop]... |      | [i] One fixed amount. No ranges|
| Pick the closest kind of work. |      |                                |
| We fill in the rest.           |      | How many people                |
| Title                          |      | Workers needed   [-]  3  [+]   |
| [ Waiter / server        ]     |      | Backup workers   [-]  1  [+]   |
| When                           |      | Backups cover no-shows. They   |
| (Today)(Tomorrow)(Pick a date) |      | are told only if needed.       |
| Starts [ 4:00 PM  v]           |      | [people] You can book 5 in     |
| Ends   [ 10:00 PM v]           |      | total. 4 booked.               |
| New employers can post at least|      |                                |
| 2 hours ahead.                 |      | Where                          |
+--------------------------------+      | (My saved place)(Another place)|
                                         | Near Thirunakkara  [Change]    |
E03 (bottom)                             | [i] Workers see an area about  |
+--------------------------------+      | 750 m wide until you confirm   |
| Landmark or directions (opt.)  |      | them.                          |
| [ Opposite the bus stand  ]    |      +--------------------------------+
| Only workers you confirm see   |
| this. We delete the exact place|
| 7 days after the job.          |
| > Details and requirements     |
|   Details [ Help serve guests ]|
|   Do not add phone numbers or  |
|   links. ...                   |
|   Good to know (chips)         |
| [ Preview and post ]           |
+--------------------------------+
```

**Smart defaults.** Choosing a category fills only fields the user has not touched. A touched field is never overwritten, and switching category after touching only changes the untouched ones. One quiet line appears once under the category grid after the first fill: "Filled in from {category}. Change anything." (no animation, announced once). Starter values below are config (a static JSON in the app, later server config), not marketplace data; the founder reviews them before the pilot (open question 46). All pay chips are at or above the floor.

| Category slug | Title suggestion (grey hint, also tap to use) | Start to end | Pay type | Pay chips (Rs) | Details default | Requirement chips shown first |
|---|---|---|---|---|---|---|
| catering_waiter | Waiter / server | 4:00 PM to 10:00 PM | per day | 700, 800, 1000 | Help serve guests at an event. | Neat clothes, Experience needed |
| kitchen_helper | Kitchen helper | 8:00 AM to 4:00 PM | per day | 600, 700, 800 | Help in the kitchen with cutting and cleaning. | Experience needed, Can work late |
| workshop_assistant | Workshop assistant | 9:00 AM to 6:00 PM | per day | 600, 700, 800 | Help in the workshop. | Own tools, Experience needed |
| automotive_helper | Vehicle workshop helper | 9:00 AM to 6:00 PM | per day | 600, 700, 800 | Help with vehicle repair work. | Own tools, Experience needed |
| shop_assistant | Shop assistant | 9:00 AM to 7:00 PM | per day | 500, 600, 700 | Help customers and keep the shop tidy. | Neat clothes |
| delivery | Delivery helper | 10:00 AM to 6:00 PM | per day | 500, 600, 700 | Deliver items in and near Kottayam. | Own transport |
| event_staff | Event helper | 3:00 PM to 10:00 PM | per day | 600, 800, 1000 | Help set up and run an event. | Neat clothes, Can work late |
| loading_unloading | Loading and unloading | 8:00 AM to 2:00 PM | per day | 700, 800, 1000 | Load and unload goods. | Can lift heavy things |
| farm_field | Farm worker | 7:00 AM to 1:00 PM | per day | 600, 700, 800 | Help with work in the field. | Experience needed |
| cleaning | Cleaning helper | 9:00 AM to 1:00 PM | per day | 400, 500, 600 | Clean the place and keep it tidy. | none first |
| other | (empty, hint "Say the job in a few words") | 9:00 AM to 5:00 PM | per day | none (no chips) | empty | none first |

- The date defaults to Tomorrow. Pay is empty for a new employer (chips shown). A returning employer gets their last amount as an extra first chip, per category. The pay type defaults from the table.
- The title suggestion is a hint inside the empty field, plus a tap target that fills it. The title is never filled silently, so the employer always chooses the words.
- The details default is real text in the field (editable, deletable). If the employer clears it, an empty string is sent (the server accepts it).
- **Chosen category is required.** Nothing is pre-selected on a new form. Error: "Pick a kind of work."

**Fields and rules.**

| Field | Rule (client) | Server value |
|---|---|---|
| Category | one of the 11 category slugs (the same slugs as skills, D22) | `category_slug` |
| Title | 3 to 80 characters after trimming. Letters, digits, spaces and common marks. Shown count only past 70 | `title` |
| Date | Today, Tomorrow or a calendar date within 60 days. Today is disabled with a reason when no start slot is left today ("Too late to post for today.") | with times: `start_at`, `end_at` as timestamptz, India time sent with offset |
| Start, End | one date, two times. End at or before start means the job ends the next day, shown as "Ends tomorrow at 2:00 AM". Equal start and end is an error. Never more than 24 hours. Start at least the lead time from now (120 min new, 60 min trusted) and within 60 days | `start_at`, `end_at` |
| Pay | digits only, 1 to 100000, one fixed amount (no ranges, no "Negotiable"). Sent as both min and max | `pay_type`, `pay_min_inr`, `pay_max_inr` (equal) |
| Workers needed | 1 or more, within the cap (2.9.1 steppers) | `needed_count` |
| Backups | 0 or more, within the cap. Always sent explicitly, so what the user sees is what the server stores | `backup_count` |
| Place | saved place (default) or another place, via E19 | `lat`, `lng`, `site_kind`, `area_id` (nearest area) |
| Landmark | optional, up to 200 characters | `address_hint` (sealed, D22) |
| Details | optional, up to 2000 characters | `description` ("" if empty) |
| Requirement chips | zero or more from a fixed list. No gender, age, caste, religion or photo chips, ever (open question 11) | `requirements` (open question 36) |

**Pay type.** Three single-choice chips: "per day", "per hour", "for the whole job" (fixed). Changing the type keeps the amount and re-runs the floor warning.

**Pay below the floor is a warning, never a block.** Floor is Rs 400 a day or Rs 60 an hour (config; the server does not enforce it). When the amount is below it, an inline warning row (info colour, icon plus words, not red) appears under the chips: "This is less than Rs 400 a day. Workers may skip it. You can still post." A whole-job amount has no floor. The warning shows again on the preview and does not stop posting. Above Rs 100000 is an error ("That is too high. Enter up to Rs 100000.").

**Start and end times.**
- A tap on Starts or Ends opens a bottom sheet (E03 time sheet) with a list of 30-minute slots, 48 dp rows, the selected row marked with a check and the word "Selected". Slots before the earliest allowed start are shown but disabled with the word "Too soon" (the reason is on screen, not only grey). The sheet opens scrolled to the current value. A system time dial is not used because it cannot grey out slots and is hard with a screen reader (open question 41).
- Helper under the times: "New employers can post at least 2 hours ahead." Trusted employers see "1 hour". The lead time and the employer tier come from the server (open question 35). Until the app knows the tier it uses the stricter 120 minutes.
- If the user picked a start that later becomes too soon (the form sat open), the field shows "Start time is too soon. The earliest is {time}." with a button "Use {time}". Nothing is submitted with a time that is too soon.
- Ends slots start from the start time, then wrap past midnight with "tomorrow" shown on those rows.

**Steppers (workers needed, backups): no invalid combination, ever.** Uses FmwStepper. Cap is read from config and tier: total of Needed plus Backups is at most 5 for a new employer, 100 for a trusted one. This replaces and corrects the earlier rule 1, which disabled "+" on Needed at the cap and so made rule 2 unreachable (a new employer going from 4 workers with 1 default backup to 5 workers was stuck).
1. Needed starts at 1 (after the category fill, 1; there is no per-category headcount). Backups start at 1 only when Needed is 3 or more and the total fits the cap; otherwise 0. The default is "untouched" until the user taps the Backups stepper.
2. Needed "-": allowed down to 1. If Backups is untouched, the default is recomputed (below 3 workers it goes back to 0, with no note).
3. Needed "+": enabled while Needed is below the cap. If the total would pass the cap: if Backups is untouched, Backups drops by 1 and an info row says "Backups set to {n}: new employers can book {total} people in total" (also announced). If Backups was touched, "+" is **disabled** with the line "Lower backups first to add more workers."
4. Backups "+": enabled while Needed plus Backups is below the cap. At the cap it is disabled and the line says "You have reached the limit of {total} people for new employers." (trusted employers see no such line until 100.)
5. Backups "-": allowed down to 0 (D9.7: backups can be turned off). The first tap marks Backups as touched.
6. The live line "You can book {total} people in total. {booked} booked." is always visible under the steppers. The server also checks the cap, but a normal user never meets that error (2.9.2).
7. Every change is announced as one sentence: "{needed} workers needed. {backups} backups." plus any note.

**Where (reuse of the profile pin and E19).**
- Two choices, single select, "My saved place" (default) and "Another place". Under them: "Near {area}" and a "Change place" button. Saved place uses the pin from the employer profile (E01) with no map shown. "Another place" opens E19 (the same pin picker from slice 1, same states, same nudge buttons and area fallback) for this job only; Confirm returns here.
- After "Another place", one more required choice appears: "What kind of place is it?" with "A business or shop" and "A home or private place". Nothing is selected (error "Pick one."). For "My saved place" the kind comes from the profile: a Household employer, or one who turned on "This place is also my home", is "A home or private place"; the choice is hidden.
- **What workers see (the line under the place; D12, D21, D22).** The pin is exact only when the place is a business **and** the employer is verified or has had a first job cleared. Otherwise workers see an approximate circle of about 750 m and a distance band. The employer's own screens always show the exact pin.

| Place | Employer state | Line shown under the place | Workers see before they are confirmed |
|---|---|---|---|
| Business or shop | verified, or first job cleared | "Workers see this place on the map before they apply." | The exact place |
| Business or shop | new, first job not cleared | "Your first job shows an area. After we check it, a business can show its exact place." | An area of about 750 m and a band |
| A home or private place (also every Household employer) | any | "Workers see only an area until you confirm them. Your exact address stays private." | An area of about 750 m and a band |
- Public name on the job. A Household employer is shown as "Home in {area}" (or "Private home" with no area), never the person's name. The preview shows it (2.9.3). Slice 1 text that promised "first name and one letter" is superseded (D22 C10); see changelog.
- **Landmark.** Optional single line, up to 200 characters, with the helper "Only workers you confirm see this. We delete the exact place 7 days after the job." It is stored sealed. Confirmed workers see the pin and this note. The profile address is not copied into the job today (open question 37).
- The server rejects a pin outside Kottayam (`OUTSIDE_PILOT_AREA`). E19 already warns past 40 km and allows it; here the server is stricter, so the error in 2.9.2 sends the user back to "Change place".

**Details and requirements.** A collapsed section whose closed state shows its summary ("Help serve guests at an event. 2 requirements"). Open: the Details field (multi-line, up to 2000) with the fixed helper "Do not add phone numbers or links. Workers get your contact after you confirm them." and a chip group "Good to know": Experience needed, Own transport, Neat clothes, Can lift heavy things, Own tools, Food provided, Can work late (the category's chips first). The section opens by itself when the server marks the text.

**Draft (device only).**
- Every change is saved to the phone (fields, request id, time of last change). Leaving the form (back or system back) never asks "discard?": it shows the snackbar "Draft saved on this phone." The Post tab then reopens the draft with the line "Your draft is back." and a "Start over" text button.
- A draft older than 7 days is dropped. A saved date that has passed becomes Tomorrow with "Your date had passed. Pick a new date." Log out and delete account clear it (phones are shared, question 30).
- A draft never contains an exact address (the form has none; the landmark is the only free text and it is deleted with the draft).

#### 2.9.2 Server errors: where each one lands

All 12 values are checked on the phone first, so most codes below appear only when the phone's information is stale or the limit is the server's alone. Every message says what happened, what is safe (the job is kept) and what to do. None has delight, a haptic or a shake of the whole page (a field may use the standard border change).

| Server result | Meaning | Where it shows | Message key | Action |
|---|---|---|---|---|
| `START_OUT_OF_RANGE` (PT422), too soon | Start earlier than now plus the lead time | E03 Starts field (back from E05) | postErrLead | "Use {time}" button |
| `START_OUT_OF_RANGE`, too far | Start more than 60 days ahead | E03 date row | postErrHorizon | Pick a date |
| pay below floor | Not a server code. Client warning only | Inline warning on E03 and E05 | postPayWarnDay, postPayWarnHour | None, posting allowed |
| `RATE_LIMITED` (PT429, hint `post_job`) | The daily post limit (2 new, 5 trusted) | Banner on E05, button stays | postErrRate | Close; the draft stays |
| `TOO_MANY_ACTIVE_JOBS` (PT429) | A new employer already has 3 open or filled jobs | Banner on E05 | postErrActive | "See my posts" |
| `POLICY` (HTTP 200, `ok:false`, `moderation:blocked`) | Text rejected by screening | E03: banner plus Title and Details marked, Details section opens | postErrPolicy | Edit the text; counts toward the daily limit |
| held (HTTP 200, `ok:true`, `moderation:held`) | Held for review, not an error | E06 | see 2.9.5 | None needed |
| `NEW_EMPLOYER_LIMIT` hint `slots:5` | Needed plus Backups over the new cap | E03 steppers | postErrNewSlots | Steppers already prevent it |
| `NEW_EMPLOYER_LIMIT` hint `hours` | Longer than 24 hours | E03 times | postErrNewHours | Change the end time |
| `INVALID_COUNTS` hint `needed_count` / `backup_count` | Counts out of range | E03 steppers | postErrCounts | Steppers already prevent it |
| `OUTSIDE_PILOT_AREA` (PT422) | Pin outside the pilot area | E03 Where | postErrArea | "Change place" |
| `EMPLOYER_PROFILE_REQUIRED` (PT412) | No hiring profile | Full-height state on E05 | postErrProfile | "Set up hiring" (S21) |
| `COMPENSATION_OWED` (PT403) | Owed compensation blocks posting (D15) | Full screen E16 (2.9.6) | owedTitle, owedBody | Read how it works |
| `ONBOARDING_REQUIRED`, `CONSENT_OUTDATED` (PT412) | Setup or new terms needed | Route to the slice 1 screen (S17 or onboarding). The draft is kept | none (slice 1 copy) | Continue, then come back |
| `ACCOUNT_INACTIVE` (PT403) | Banned, suspended or being deleted | The full-screen account explanation (3.7) | existing | Contact support |
| `INVALID_PAYLOAD`, `UNKNOWN_FIELD` (PT422) | App bug, never the user's fault | Generic banner, crash report with the code only | commonServerError | Retry |
| 401, session ended | Login expired | Slice 1 session-ended path; the draft is kept | welcomeSessionEnded | Log in |
| No network, timeout, 5xx | The call did not finish | Banner on E05 | commonNoInternetKept or postErrSlow | "Try again" with the same request id |

- Raw database check errors (a 2-letter title, an end before the start) must never reach a user. The phone prevents them; the backend should still map them to codes (open question 43).
- **Timeout.** After 15 seconds with no answer, the button returns and the banner says "We are not sure the job was sent. Tap Post job again. It will not post twice." The second tap uses the same id.
- A screen reader hears the banner as a live region and focus moves to it.

#### 2.9.3 E05 Preview

```
E05
+--------------------------------+
| <  Check your job              |
| This is how workers see it.    |
| +----------------------------+ |
| | [icon] Waiter / server     | |
| | Home in Kottayam           | |   <- employer label, never the real name
| | Sat 23 Nov, 4:00 to 10 PM  | |
| | Rs 800 per day             | |
| | Area near Thirunakkara     | |   <- or "Near ..." when exact
| | 3 workers needed, 1 backup | |
| +----------------------------+ |
| Details: Help serve guests...  |
| Good to know: Neat clothes     |
| [i] Your first job is checked  |
|  before workers see it. This   |
|  usually takes less than a day.|
| [i] Pay is settled directly... |
| [i] You see a worker's number  |
|  after they tap "Yes, I'm..."  |
| [        Post job           ]  |
| [          Edit             ]  |
+--------------------------------+
```
- The card is the same job card the seeker will see (job_card widget), built from the form and `get_me.employer.display_label`. The place line follows the table in 2.9.1: "Area near {area}" with the circle word for approximate, "Near {area}" for exact. Landmark and details are shown below the card as read-only rows (the landmark row says "Only confirmed workers see this").
- The pay warning (below the floor) repeats here as an info row. It does not block.
- **One-time notes on a first post only** (the employer has no job yet): the first-job check, the compensation note, and the number-unlock note. They are plain info rows (never a checkbox or a dialog; the compensation rule is also on the Help page). From the second job on only the notes that still apply stay: a new employer whose earlier job is still under review sees "Jobs from new employers are checked until your first job is cleared."; a trusted employer sees none.
- Number note by tier: new employer "You see a worker's number after they tap 'Yes, I'm coming'."; trusted "You see a worker's number as soon as you confirm them."
- **Stale start.** If the start time is now earlier than the lead time (the user paused on this screen), "Post job" is replaced by the banner "The start time is now too soon." and a "Change time" button that opens E03 at that field.
- "Post job" shows a loading label ("Posting") and is disabled during the call; "Edit" is disabled too. The button label is always "Post job", even for a held first job, because the app cannot be sure a job will be held (screening can hold a trusted employer's job too).

#### 2.9.4 Success: the one moment of delight (W08)

- **Trigger.** Server returns `ok:true` with `moderation:"clear"`. Nothing else plays W08: not held, not blocked, not an error, not a "replayed" answer for a job whose success the user already saw on this device.
- **Screen.** The preview card settles onto the "notice board" with the blue stub dot (W08), the title "Posted." and the line "We will tell you when people apply." Buttons: "See my posts" (primary), and "Post another job" (text button). One `lightImpact`. Reduced motion: the final state at once.
- A first post adds nothing more here. The one-time notes were already read on the preview (a change from WHIMSY W08, which put them on this screen; open question 47).
- Then My Posts (2.9.7) opens with the new job on top. The draft and request id are cleared.
- Announcement: "Job posted." once.

#### 2.9.5 E06 Held first job (no delight)

For a new employer the first job is always held, and every later job is held too until a first job is released. Any employer's job can also be held by the text check. The employer sees the same neutral screen for both and is never told why (never accusatory, and the rules stay private).

```
E06
+--------------------------------+
| (clock)                        |   plain icon, no motion
| We are checking your job       |
| We check the first job of every|
| new employer before workers see|
| it. Your job is saved.         |
| This usually takes less than a |
| day. We will tell you when it  |
| is done.                       |
| You do not need to post it     |
| again.                         |
| [      See my posts        ]   |
+--------------------------------+
```
- **What the employer sees.** The title, a body that says what is happening, how long it may take, that the job is saved, and that reposting is not needed. One button, "See my posts". The job appears in My Posts with the pill "Under review" and in the detail screen (E07) with the banner "Under review. Workers cannot see this job yet."
- **How long.** Copy says "less than a day". Today the review is manual (admin SQL until S8; the founder verifies the first 20 to 30 employers in person, who skip it). The sentence is one string with the time in it so it can change without a code change (open question 38).
- **What the employer can do while waiting.** Open the job. Cancel it (2.9.7). Post another job: it is accepted and also held, and the preview already says so. Edit is not available until slice S5a. Nothing here can speed the check up; there is no "contact us" button on this screen, and Help has the support line.
- **Notifications** (the in-app Alerts list in S2; push delivery arrives in S5b):
  - Held: title "We are checking your job", body "We will tell you when workers can see it."
  - Released: title "Your job is up", body "Workers near you can see it now." (needs a notification type; open question 39)
  - Removed or not allowed (`job_removed`): title "We could not put your job up", body "Open the app to see what to change."
  - Push text carries no job title, no address and no pay.
- **When the job is released.** The pill changes to "Open", the held banner disappears, no animation, no W08 (the employer may not even have the app open). A banner on My Posts, "Your job is up", is allowed until the next visit.
- No haptic, no illustration, no sound on this screen.

#### 2.9.6 E16 Posting blocked (minimal version in S2)

Reached only through the server error `COMPENSATION_OWED`. Compensation cannot exist before slice S5a, so slice S2 builds a small static version; S5a replaces it with the full screen (7.5) and checks it before the form opens.
- Full-height, plain: title "You cannot post right now", body "A worker is owed money for a job you cancelled late. You can post again when they say they got it." One button "How this works" (opens Help). In S5a the button becomes "See who is owed" (E15). No threat language. Existing posts stay visible. The draft is kept.

#### 2.9.7 My Posts (E02) on real data, E07 job detail, edit and cancel

**My Posts (E02).** The app's mock names this screen E07 in its file comment; the ids here are E02 for the list and E07 for one job's detail (1.4). Reads the employer's own jobs. Segments (a chip row, like My Jobs): **Active** (open, and under review), **Filled**, **Past** (ended, expired, cancelled). Each card shows the category icon, title, when, a status pill (icon plus word, never colour alone), and "Confirmed {n} of {total}  {n} waiting" (zero in S2 because applying is slice S4). The mock's waiting-applicants list is removed until S4.

```
E02 (loaded)                       E02 (empty)                  E02 (error with cache)
+--------------------------+      +------------------------+   +---------------------------+
| My Posts                 |      | My Posts               |   | My Posts                  |
| (Active)(Filled)(Past)   |      |                        |   | (!) We could not load your|
| +----------------------+ |      |   [empty icon]         |   | posts. [Retry]            |
| | Waiter / server      | |      | Post your first job    |   | Updated 12 min ago        |
| | Sat 4 PM  [Open]     | |      | It is free. It takes   |   | (cached cards stay)       |
| | Confirmed 0 of 3     | |      | about a minute.        |   +---------------------------+
| +----------------------+ |      | [   Post a job    ]    |
| | Kitchen helper       | |      +------------------------+
| | Sun 8 AM [Under      | |
| |          review]     | |
+--------------------------+
```
| State | What the user sees |
|---|---|
| Loading, first time | Three skeleton cards; segments shown; no blocking spinner |
| Loading with cache | Cached cards with "Updated {time} ago", refreshed in place |
| After 8 s | "Taking longer than usual. Retry" under the skeletons |
| Empty (no jobs at all) | The empty state above with the "Post a job" button |
| Empty segment | "Nothing here yet." and no button |
| Error, no cache | Full state: "We could not load your posts. Retry." with "Retry" |
| Error, with cache | The error banner above the cached cards |
| Just posted | New card on top. No animation beyond W08 on the success screen |
| Held | Pill "Under review". Tap opens E07 |
| Cancelled | Moves to Past with the pill "Cancelled" |
| Offline | "No internet" banner; cached cards readable; Post tab still opens the form |
- Order: soonest start first in Active; most recent first in Past. Pages of 20.
- Needs from the data layer: id, title, category, start, end, status, moderation status, needed, confirmed, backups, waiting count. The employer reads their own jobs; the waiting count is 0 until S4.

**E07 Job detail (own post).** Read only in S2. Shows the same card as the preview, the status pill and banner, "Confirmed 0 of 3, Backups 0 of 1", the place and what workers see (the same line as 2.9.1), the landmark ("Only confirmed workers see this"), and the date posted. Held: banner "Under review. Workers cannot see this job yet."

**Edit and cancel entry points.**
| Action | Slice | In slice S2 |
|---|---|---|
| Edit (E10) | S5a | No edit button. The detail screen says "Need to change something? Cancel this job and post it again." only while the job has no workers |
| Cancel a job with nobody confirmed (E11, light) | **S2** (open question 40) | "Cancel job" button on E07, shown only while Confirmed is 0 and there are no backups. Opens a bottom sheet |
| Cancel with confirmed workers, tiers, owed amounts (E11 full) | S5a | Not shown. If a job has a confirmed worker before S5a ships, the button is hidden and the line says "To cancel this job, contact support." |
| Mark attendance, rate, repost | S5a, S6, deferred | Not shown |
- **Cancel sheet (E11 light).** Title "Cancel this job?", body "Workers will not see it any more. It costs you nothing because no one is confirmed." A required single choice "Why are you cancelling?": I do not need workers now, Bad weather, The place is not available, I found someone else, Medical or family emergency, Another reason. Buttons "Cancel job" (danger) and "Keep job". On success the snackbar "Job cancelled." and the card moves to Past. Errors: `INVALID_STATE` "This job cannot be cancelled now.", `NOT_FOUND` "We could not find this job.", no network as usual. The reason is stored as a code only; no note is asked in S2 (the server screens a note but no longer stores it, C7).
- A cancelled new-employer job stops counting toward the 3 open jobs.

#### 2.9.8 Accessibility (slice 2)

- **E03 focus order:** back, error banner (if any), category group, category helper, title, title helper or error, date group (Today, Tomorrow, Pick a date), Starts, Ends, lead helper, pay field, pay chips, pay type group, pay warning, Workers needed stepper, Backups stepper, cap line and notes, Where group, Change place, kind group (when shown), what-workers-see line, landmark, Details section header, Details field, requirement chips, Preview and post.
- **Groups.** Category, date, pay type and kind are single-choice radio groups ("What work, 11 choices"); requirement chips are a multi-select group. A selected chip is announced "selected", never by colour alone.
- **Steppers.** FmwStepper exposes value, "Increase" and "Decrease" actions (swipe up and down in TalkBack), and states why a button is off ("Workers needed. Plus is off. Lower backups first to add more workers."). Each change is spoken as one sentence (2.9.1 rule 7). Long press repeat stays but never skips the cap. The 48 dp buttons and the 8 dp gap hold at 200 percent.
- **Date and time.** "Pick a date" opens the platform calendar, which is screen-reader friendly and has a typed-date mode; dates outside 60 days are disabled and spoken as unavailable. The time sheet is a list: each row reads "4:00 PM", "4:00 PM, selected" or "4:00 PM, too soon, not available". The sheet title is spoken on open, focus lands on the selected row, and Close returns focus to the Starts or Ends button.
- **200 percent text.** Category chips wrap to many rows. Stepper rows change to a stacked layout (label above, buttons below) once the label would wrap, minimum height 64 dp kept. The pay field grows to its own full-width row with chips below. The error banner sticks to the top of the scroll area, not a fixed bar. Nothing is clipped and nothing scrolls sideways (chips wrap on this screen).
- **Errors.** Each field error is linked to its field and read after the field label. On a failed preview tap focus moves to the first problem and the banner count is spoken ("Fix 2 things to continue."). Warnings (pay) are read as "Note".
- **E05.** Focus order: back, intro, card (one element: all card lines in one sentence), details row, notes, Post job, Edit. The notes are not hidden behind a link.
- **Success and held.** Success announces "Job posted." and focus lands on the title; held announces "We are checking your job." and focus lands on the title. Neither has a timed element.
- **E02.** Cards are one element each with a summary label (title, when, status, counts). Segments are a radio group. The empty state button is first in focus order after the heading.
- **Cancel sheet.** The reason list is a radio group; "Cancel job" is the last element and is disabled until a reason is chosen, with the visible line "Choose a reason to continue."
- Targets 48 dp, contrast per DESIGN_SYSTEM, no information by colour alone (status pills, warnings and errors carry an icon and words).

#### 2.9.9 State list for widget tests (slice 2)

E03: (1) fresh form, nothing selected; (2) each of 11 categories fills the table's defaults; (3) a touched title and a touched time are not overwritten by a later category change; (4) title 2 and 81 characters; (5) pay empty, 0, 100001, below the floor per day and per hour (warning shown, preview still reachable), whole job (no warning); (6) date Today disabled when no slot is left; (7) start inside the lead time (slots disabled, "Too soon" word present), end at or before the start (next-day label, equal is an error); (8) steppers: default 1 only when Needed is 3 or more, cap 5: 4 workers plus 1 default backup then "+" on Needed drops the backup with a note, touched backups then "+" disabled with the "Lower backups first" line, Backups "+" disabled at the cap, trusted cap 100; (9) each Where choice and each of the three exposure lines, the hidden kind choice for a Household employer; (10) E19 returns a pin and the area name updates; (11) landmark at 200 and 201 characters; (12) details section opens on a text error; (13) draft saved on leave, restored with the "Your draft is back." line, "Start over" clears it, a draft with a past date resets to Tomorrow, a draft of 8 days is dropped; (14) error banner counts problems and focus goes to the first; (15) 200 percent text on every state above with no overflow.
E05: (16) preview card shows the display label ("Home in {area}" for a Household employer, the business name otherwise); (17) first-post notes present and absent; new versus trusted number note; (18) stale start replaces the button with the banner; (19) "Post job" sends the same request id on a second tap.
Results: (20) clear result: W08 plays (and does not play in reduced motion beyond the final state), draft cleared; (21) held result: E06 shown and **no** W08, no haptic; (22) POLICY: back on E03 with the fields marked, no W08; (23) each error code row in 2.9.2 maps to its message and place; (24) offline: input kept, no queue; (25) timeout: "not sure" banner, same id on retry; (26) `COMPENSATION_OWED` opens E16 with the draft kept; (27) consent or onboarding outdated routes away and returns with the draft.
E02 and E07: (28) loading, loading with cache, slow, empty, empty segment, error with and without cache, offline; (29) each status pill (Open, Under review, Filled, Cancelled, Ended) with icon plus word; (30) segments put each job in the right place; (31) E07 held banner, cancel button only when no one is confirmed; (32) cancel sheet needs a reason, success moves the card to Past, each cancel error code.
Whole slice: (33) no string in the slice-2 screens is hard-coded (the existing no-hardcoded-strings test); (34) every string in section 16 exists in the strings file; (35) no exclamation mark, no "please" in any slice-2 string.

### 2.10 Applicant list and accept (E08)

```
+--------------------------------+
| < Wedding waiter  Sat 23 Nov   |
| Confirmed 2 of 3   Backups 1 of 1|
| (Confirmed 2)(Backup 1)(Pending 4)(Rejected)|
|--------------------------------|
| Pending:                       |
| +----------------------------+ |
| | Arun K.        Kottayam    | |
| | *4.8 (6)  [New]            | |
| | "I have experience"        | |
| | [ Reject ]    [ Accept ]   | |
| +----------------------------+ |
| (Spots full: Accept disabled,  |
|  "Full. Reject or wait")       |
+--------------------------------+
```
- Pending cards are masked: first name plus initial, area only, rating, reliability label ("New" or "Low reliability" only; no percentage, no other labels, D17), no photo and no number. Full name appears after acceptance. Tap card opens E09 (same masked data before accepting).
- Accept logic (server decides, race-safe): if Confirmed < Needed, the worker becomes Confirmed; else if Backups < Backup limit, the worker becomes Backup; else Accept is disabled with "Spots and backups are full".
- Contact on a Confirmed card depends on the employer's trust level (2.11): **trusted employer** sees Call and WhatsApp at once; **new employer** sees the worker as "Waiting for confirmation" (E18) with no number until the worker taps "Yes, I'm coming". Backup cards show queue order and no contact; "Contact opens if promoted".
- Others stay Pending until the job completes or the employer rejects them. No confirmation sheet about rejecting the rest is shown. When the job completes, remaining Pending applicants move to Closed ("Job ended") quietly.
- "Undo" for accept and reject is a 5 s client-side delay before the call is sent; if the app is killed in that window the decision is lost (snackbar says "Sending in 5 s. Undo"). Not a server undo.
- Counter: "Confirmed 2 of 3". A waiting worker (E18) counts as Confirmed for spots. When Confirmed reaches Needed the job status shows Filled; it stays visible to seekers only for backup slots ("Backup spots left").
- Sort: reliability label then application time; toggle "Newest".
- Notify copy to rejected workers: neutral ("Not selected for Wedding waiter").
- Confirmed cards also show "Un-accept" (E14) and the K16 result (E17).
- No "Share job" button in the pilot ([Deferred]).

### 2.11 New-employer unlock, backups, confirmation status and swap (K19, E18, E17, K16, K17)

**The new-employer rule (D17).** A worker's phone number is shown to an employer only after the worker taps "Yes, I'm coming". Trusted employers (verified by the founder in person, or earned by trust evaluation; config) get the number on acceptance. The rule protects workers from unproven employers. To keep it symmetric, tapping "Yes, I'm coming" unlocks **both** numbers (worker sees the employer's, employer sees the worker's). The exact address, if the job is approximate, unlocks at acceptance for both kinds of employer so the worker can decide (D12). Open question 1 asks whether the worker should see the employer's number earlier.

```
K19 You are confirmed (card on K09, sheet from the push)
+--------------------------------+
| You are confirmed!             |
| Tea stall helper               |
| Tomorrow 9 AM, Rs 600          |
| Address: Main Rd, Thirunakkara |
| [i] Tap below to say you are   |
|  coming. Then you and the      |
|  employer can call each other. |
|  Your number stays private     |
|  until then.                   |
| [  Yes, I'm coming  ]          |
| [  I cannot come    ]  -> K13  |
+--------------------------------+
 after tap: card becomes the booking ticket
 with [Call][WhatsApp][Directions] and
 "Use this number only for this job"
```

```
E18 Employer, new employer (in E08, Confirmed tab)
+--------------------------------+
| Confirmed 3 of 3               |
| 1 said yes   2 waiting         |
| [i] You see a worker's number  |
|  after they tap "Yes, I'm      |
|  coming". [Got it]  (first time)|
|--------------------------------|
| Arun K.   Said yes  ✓          |
|   [Call] [WhatsApp]            |
| Anu M.    Waiting  (hourglass) |
|   Number locked [lock]         |
|   Asked 2 h ago               |
|   [Remind]                     |
| Ravi S.   No reply  !          |
|   [Swap in backup (Divya P.)]  |
|   [Remind]  [Remove]           |
+--------------------------------+

E17 Employer, trusted employer (day before)
+--------------------------------+
| Tomorrow 9 AM: 3 confirmed     |
| Arun K.   Coming  ✓  [Call]    |
| Anu M.    Coming  ✓  [Call]    |
| Ravi S.   No reply  !  [Call]  |
|   [Swap in backup (Divya P.)]  |
|   [Remind]                     |
+--------------------------------+

K16 Still coming?              K17 You are in
+--------------------------+   +--------------------------+
| Tea stall helper         |   | A spot opened!           |
| Tomorrow 9 AM, Rs 600    |   | Tea stall helper         |
| Still coming?            |   | Tomorrow 9 AM, Rs 600    |
| [ Yes, I'm coming ]      |   | Address is now visible.  |
| [ I cannot come ]        |   | [ I can come ] [ I can't]|
| (Cancelling before Sat   |   | ("I can come" also opens |
|  9 AM counts as early)   |   |  the numbers if needed)  |
+--------------------------+   +--------------------------+
```

What each side sees, and where trusted employers differ:

| Moment | Worker | New employer | Trusted employer |
|---|---|---|---|
| Accepted (Confirmed) | K19 card/sheet: address visible, employer number locked, button "Yes, I'm coming". Push "You are confirmed. Tell the employer you are coming." | E18: worker row "Waiting for confirmation", number locked, spot counted, "Remind" button | Worker's number and Call/WhatsApp at once. Worker sees the normal booking ticket and Call/WhatsApp, no K19 step |
| Worker taps "Yes, I'm coming" | Card becomes the booking ticket; both numbers visible | Row turns to "Said yes", Call/WhatsApp appear; push "Arun is coming. Number unlocked." | Not applicable (already visible). K16 still applies later |
| No tap | Reminder push at +4 h (if the job is far enough away), K16 at about 28 h if the job is more than 28 h away, plain 3 h reminder with directions | After the nudge window the row shows "No reply" with Remind, Swap in backup (if a backup exists) and Remove (E14) | Same flag, set from the K16 result (E17) |
| Job starts with no tap | Number stays locked; the worker can still attend and be marked present | Employer cannot call; can mark attendance in E12 | n/a |

Rules:
- **When the K19 step applies:** only when the employer is not trusted at the moment of acceptance. If the employer becomes trusted later, workers already waiting still need the tap (no retroactive unlock).
- **Late acceptance:** accepted when the job is less than 28 h away: no K16 is sent. A new employer's worker gets K19 at once; a trusted employer's worker gets the plain reminder (3 h before start). One rule for both: K16 is sent only when there is at least 28 h of lead time at acceptance.
- **K16 timing and meaning:** K16 goes to each Confirmed worker about 28 h before start (config), so "I cannot come" is still an early cancel, since the early/late line is 24 h. Nudge about 4 hours later if no reply. A worker who tapped "Yes, I'm coming" at K19 more than 28 h ahead still gets K16 (it is the day-before check, D9.4); the tap on K16 or K19 both count as "Coming". Tapping at K19 never re-locks a number; a no-reply on K16 only adds the "No reply" flag.
- "I cannot come" opens the cancel flow (K13) with early-cancel wording, with the deadline shown ("Cancel before Sat 9 AM to count as early"). K16 carries no "free to cancel" promise.
- **Remind** (employer): resends the push. Limited to once per 2 hours per worker (config); button shows "Reminded 20 min ago" when disabled.
- **Swap in backup (D17):** available once a worker is flagged "No reply" (flag time follows the ARCHITECTURE schedule) and a backup exists. The unconfirmed worker moves to **Standby with no penalty** and the notice is neutral ("The employer is covering this spot. You are on standby"). The first Backup is promoted and gets K17. No employer penalty for a swap and it is not a cancel. A swapped-out worker is placed in the queue by their original acceptance time (open question 5). A swap is not the same as Remove (E14): Remove cancels the booking and carries the employer tiers.
- **Promotion (K17, also when a confirmed worker cancels):** push "A spot opened" opens K17. The promoted worker is Confirmed immediately. The address opens at once. For a trusted employer the numbers open at once; for a new employer, tapping "I can come" on K17 is the "Yes, I'm coming" tap and opens the numbers. "I can't" within 2 hours and more than 24 h before start has no penalty; otherwise the normal K13 rules apply. If the promoted worker has a clashing Confirmed job, the system skips them and tries the next backup (invisible to the worker).
- Unused backups: after the job completes, Backups get "Thanks for being on standby" with a small positive reliability credit and no penalty (D9.5). If the employer cancels, Backups are told neutrally and never penalised (D9.6). Standby does not block the worker's calendar.

### 2.12 Worker cancel flow (K13)

```
+--------------------------------+
| Cancel your spot?              |
| Tea stall helper               |
| Tomorrow 9 AM                  |
| [!] More than 24 hours away:   |
|     EARLY cancel. Small drop   |
|     in your reliability.       |
|   - or -                       |
| [!] Less than 24 hours away:   |
|     LATE cancel. Bigger drop.  |
|     The employer may not find  |
|     someone in time.           |
| [i] One cancel in any 30 days  |
|     does not count against you.|
| Why are you cancelling?        |
| ( ) Medical or family emergency|  <- flagged for review
| ( ) I feel unsafe              |  <- flagged for review, offers Report
| ( ) Transport problem          |
| ( ) Got another job            |
| ( ) Other                      |
| [ Keep my spot ]               |
| [ Yes, cancel  ]               |
+--------------------------------+
```
- Entry: K09 and the Confirmed card in K08, until the job starts. After start there is no cancel; absence is marked by the employer (and the worker can dispute, 7.3).
- The warning text switches live at the 24 h line (computed on the server from start time, shown with the exact deadline: "Cancel before Sat 9 AM to count as early"). Exactly 24 h is early.
- **Excused cancel (D17):** the first cancel in any 30 days is excused, early or late, whatever reason is chosen. The sheet says so in the info line, and the confirmation says "This cancel did not affect your reliability" when it applies. This is the single excuse rule; reasons do not create further excuses. Genuine emergencies ("Medical or family emergency", "I feel unsafe") are flagged for review and may be waived on review; the worker is told "We will review this".
- "Job details changed" is not a cancel reason here: if the employer changed pay, place or time, the worker declines in K18, which has no penalty.
- No numbers are shown to the user, only "small" or "bigger" drop.
- After confirm: "Spot cancelled. The employer has been told." The card moves to Closed; the contact section closes (revoked, D8; the compensation exception does not apply to a worker's own cancel). For a late non-excused cancel: "Your reliability will drop. Attend jobs to build it back."
- Standby workers can leave a Standby spot with one tap and no penalty.
- Employer sees: "Arun K. cancelled (late)" and, if a backup exists, who was promoted.

### 2.13 Employer un-accept (E14)

```
+--------------------------------+
| Remove Arun K. from this job?  |
| Reason:                        |
| ( ) Not responding             |
| ( ) Found someone else         |
| ( ) Worker asked to cancel     |
| ( ) Job details changed        |
| ( ) Other                      |
| Arun will be told politely.    |
| Backup Divya P. will be moved  |
| up.                            |
| [!] Under 24 h before start:   |
|     recorded on your profile.  |
|     Under 8 h: you may owe     |
|     Arun Rs 200 (see E11).     |
| [ Keep ]      [ Remove ]       |
+--------------------------------+
```
- Available on Confirmed workers before the job starts. No reliability effect for the worker (D17). Reason is required (chips). Worker notification is neutral and never reveals the reason chosen.
- Employer side (D17): the D15 tiers apply per removed worker when removing under 24 h before start: 8 to 24 h counts on the employer record, no compensation; under 8 h compensation owed (25%, and 50% under 2 h, same cap); 24 h or more is free. An emergency reason is flagged for review instead of auto-counted, and does not block posting until the review decides. The sheet shows the exact amount before the button, as in E11.
- If a backup exists, the first backup is promoted (K17 path). The removed worker's contact is revoked, except that if compensation is owed the exception in section 8 keeps the pair's contact until settled or 7 days.
- A removed worker under 24 h before start receives the same-day rescue push and strip (3.8).
- Not the same as "Swap in backup" (2.11): a swap moves an unconfirmed worker to Standby with no employer cost.

### 2.14 Employer cancel job and late-cancel tiers (E11)

```
+--------------------------------+
| Cancel "Wedding waiter"?       |
| Starts today 4 PM (in 3 h)     |
| 3 confirmed workers will be told|
| Backups are told with no effect|
|                                |
| [!] Cancelling this late:      |
|   You will owe each worker     |
|   Rs 200 (25% of Rs 800).      |
|   Total Rs 600 for 3 workers.  |
|   You pay them directly.       |
|   You cannot post new jobs     |
|   until each worker confirms   |
|   they received it.            |
|   This is also shown on your   |
|   profile.                     |
| Why?                           |
| ( ) Work not needed any more   |
| ( ) Emergency                  |
| ( ) Other                      |
| [ Keep the job ] [ Cancel job ]|
+--------------------------------+
```
Tier table the sheet applies (D15), computed on the server from start time:
| Time to start | What the employer sees | Effect |
|---|---|---|
| 24 h or more | "Free to cancel. Workers will be told." | None |
| 8 to 24 h | "Late cancel. Logged on your profile. No compensation." | Logged on the employer record; rescue push to workers |
| Under 8 h | "You will owe Rs X to each worker." (25% of the compensation base, capped at Rs 300) | Compensation owed, posting blocked until settled |
| Under 2 h | Same with 50%, same cap | Same |
- **Compensation base (D17):** the job's minimum pay. For an hourly job: hourly rate times the job hours, up to 8 hours. Per-worker amount = min(tier percent of the base, cap); the cap is a config value (currently Rs 300). Total = sum over Confirmed workers. Example: Rs 800 job: under 8 h Rs 200 each; under 2 h 50% is Rs 400 so the cap gives Rs 300 each. The sheet shows a per-worker line for each worker and a "Total" line in rupees before the final button. Button label is "Cancel job and owe Rs 600" in these tiers.
- "Emergency" reason: the cancel is recorded and flagged for review instead of being auto-counted; the sheet says "We will review this. You may not have to pay." Posting is not blocked until the review decides (D17).
- The warning appears before the cancel button. The tier line updates live if the screen stays open as time passes.
- Backups are told neutrally and never penalised. Confirmed workers get the same-day rescue push (3.8), which now applies from 24 h downwards, not only under 8 h.
- After confirm: E15 shows "Pay these workers" with status. Repeat late cancels appear on the employer profile (K07, section 7.4).

### 2.15 Mark attendance and rate (E12, E13, K10)

```
E12 Attendance                     E13 Rate worker
+----------------------------+     +----------------------------+
| Wedding waiter - done?     |     | Rate Arun K                |
| Who came?     [All came]   |     |   [*][*][*][*][ ]          |
| Arun K   (Came)(No-show)   |     | (On time)(Hard-working)    |
| Anu M    (Came)(No-show)   |     | (Polite)(Skilled)          |
| [  Complete job  ]         |     | [   Submit   ]  [Skip]     |
+----------------------------+     +----------------------------+
```
- Available from the job's end time. Choices default to unselected; "All came" shortcut. Completion can be corrected for 48 hours.
- After completion, the employer is reminded to confirm they paid: "Have you paid everyone?" is an info line, not a gate. Payment is not verified.
- **Ratings open after the job is completed, whether or not payment has been confirmed (D17; D7 now reads "after a completed job").** "Paid" is a private trust signal only. Ratings stay hidden until both sides rate or 7 days pass (rating window 7 days). Rater identity is never shown to the rated person. An auto-completed job (7.2) has no ratings.
- Low rating (1-2 stars) offers an optional "Report a problem" shortcut.
- Worker side K10 mirrors this with employer tags (On-time pay, Respectful, Clear instructions, Safe place). "On-time pay" can be chosen even if the worker answered "Not yet" to K14; the two are independent.

### 2.16 "I was paid" and compensation received (K14, K15, E15)

```
K14 After completion            K15 Compensation owed to you
+------------------------+     +------------------------------+
| Hotel Anand marked the |     | Hotel Anand cancelled late   |
| job done.              |     | Wedding waiter, Sat 4 PM     |
| Were you paid Rs 800?  |     | They owe you Rs 200.         |
| [ Yes, I was paid ]    |     | They have been told to pay   |
| [ Not yet ]            |     | you directly.                |
| [ Ask me later ]       |     | You can still call them      |
+------------------------+     | until this is settled (up to |
                               | 7 days).                     |
                               | [ Call ] [ WhatsApp ]        |
                               | [ I received it ]            |
E15 Employer: pay your workers | [ Not received yet ]         |
+--------------------------------+---------------------------+
| You owe Rs 600 in total        |
| Arun K.   Rs 200  [I paid]  ...|
| Anu M.    Rs 200  [I paid]  ...|
| Ravi S.   Rs 200  Received ✓   |
| You can still call workers who |
| are owed, until settled (up to |
| 7 days).                       |
| Posting is paused until all    |
| show Received.                 |
+--------------------------------+
```
- K14: shown after the employer completes the job, as a card on K09 and a push. Reminder at completion + 24 h (inside the contact window) and again at 3 days (which only offers Report if the window has closed). "Not yet" opens a help sheet: "Ask the employer. Their number is available until {end time + 48 h}" and a Report link, stating plainly that after that window the number closes (the report flow remains). The answer is recorded but not verified, and never blocks rating.
- **K15 and E15 contact exception (D17):** for a worker who is owed compensation after an employer cancel or un-accept, the worker and employer **keep each other's contact, for that pair only, until the compensation is settled or 7 days pass**, whichever is first. This overrides the normal revoke-on-cancel rule and the end + 48 h close for that pair. K15 and E15 show Call and WhatsApp for each owed pair and the line "You can call until this is settled (up to 7 days)". Other workers and unrelated pairs are unaffected. Block, suspension, deletion and moderation holds still revoke contact (section 8); a blocked pair keeps the compensation record and uses Report.
- K15 is pinned at the top of My Jobs and K09 of the cancelled job. "I received it" settles that worker's line. **If the worker does not respond 7 days after the employer's "I paid", the line auto-settles** (D17). The employer can "Dispute" ("I do not owe this"), which sends it to admin review and does not block posting meanwhile.
- E15: each worker line shows Owed, then "I paid" (employer taps, worker is asked to confirm), then Received.
- Employer sees "Paid confirmed 2 of 3" on a completed job card, visible only to the employer in the pilot.
- E16 (posting blocked): the Post tab and the Post button open a full-height explanation: what happened, how much is owed, to whom, and a button to E15. Plain tone, no threat language. Existing posts stay visible; they are not removed. Emergency-flagged cancels do not block until reviewed.
- Stage 2 note: payments move into the app and compensation is taken automatically; these screens then become status-only.

### 2.17 Notifications (S09)
Rows: icon, one-line title, context line, relative time, unread dot; tap deep-links to the exact screen (applicant list, K09, K13, K14, K15, K19, rating, job). Notification permission is requested in context (after first apply or first post), never on launch. Types: Confirmed (with "Tell the employer you are coming" for new employers), Worker said yes (new employer), Standby, Promoted, Still coming?, Swap, Cancelled by employer (with compensation), Removed by employer, Compensation owed/received, Paid prompt, Reliability status changes (warning, restricted, paused, recovered), Attendance reminders (employer), Job auto-closed, Re-confirm changed job. Job-alert subscriptions are [Deferred].

### 2.18 Slice 3: the worker's real job feed, filters and job detail (K02, K04, K05, S08 change mode)

Built in slice S3 (section 14). This replaces the first drafts of 2.3, 2.5 and 2.6. Rules and proof come from BACKLOG v0.7 (Slice 3, acceptance S3-01 to S3-96) and DECISIONS D26; where this section and the BACKLOG differ, the BACKLOG wins. Server facts come from `nearby_jobs` (rebuilt in S3) and `get_job` (first body in S3). The app never branches on error text, only on codes.

**Slice 3 is for founder test devices only.** Report and block arrive in S7 and Apply in S4, so no build with S3 alone goes to real workers (D26). Delight in this slice is limited to the empty-state drawing W09, pull to refresh (W12) and skeletons (W13). Every error, the offline banner and the unavailable-job screen are plain: a status icon and words, no drawing, no animation (WHIMSY section 11). There is no "Verified" tag anywhere in this slice (G30: off).

#### 2.18.0 Flow map and shared rules

```
Jobs tab (K02)
  |-- header: "Near {area}" [Change area] --> S08 change mode --> back, feed reloads
  |-- chips: Today | Tomorrow | Next 7 days | Work type | Within 10 km | Filters 2 --> K04 sheet
  |-- pull down --> refresh page 1
  |-- scroll to the end --> next page (20 at a time)
  |-- tap a card --> K05 job detail (card data at once, the rest loads under it)
         |-- Apply: shown, disabled, "Applying opens soon." (S4 turns it on)
```

- **Location is the saved area, nothing else (G26, D22 C2).** The app sends the area id and the distance. It never sends coordinates, never asks for an OS location permission and has no GPS. The server finds the middle of the area.
- **One server order, no sort control.** Same-day rescue rows first (only for the worker's own rescue window), then IST day, then nearest (100 m steps), then job id.
- **What is listed (V1).** Open jobs, or full jobs with a free backup place; cleared by review; starting at least 30 minutes from now (a job starting in under 30 minutes is not shown, G31); employer account active; not the worker's own job. A job that fails any of these is simply absent. The detail of such a job gives the same "no longer available" answer for every cause, so a worker cannot tell why.
- **IST days.** "Today", "Tomorrow", the day headers and the date filters use Kottayam days. A phone set to another time zone or a wrong clock cannot show a job the server hides; the phone clock only decides labels such as "Starting soon".
- **Cache and writes.** The last first page for the current filter set is kept on the phone for up to 24 hours and cleared at log out. Nothing here changes data, so nothing needs a queue.
- **Employers are not browsable (D22 C11).** A label on a card or detail opens nothing: no employer page, no "more jobs from this employer". There is no K07 before S6.

#### 2.18.1 What a worker may see, and what must never reach them

Feed row (23 keys, closed list): `job_id, title, category_slug, pay_type, pay_min_inr, pay_max_inr, start_at, end_at, listing_state, spots_left, backup_spots_left, location_exposure, public_radius_m, distance_m, band_lo_km, band_hi_km, area_id, employer_name, employer_rating, employer_rating_count, ist_day, rescue_rank, sort_dist_m`. The feed has no coordinates, no employer id and no photo path. Detail row from `get_job` (27 keys, closed list) adds description, requirements, counts of places and the published point (`lat`, `lng`) and `employer_business_type`. The app keeps only listed keys; an extra key is ignored and never stored.

| Shown to the worker | Source | Where | Rule |
|---|---|---|---|
| Category icon, title | `category_slug`, `title` | Card, detail | Icon from the slug; an unknown new slug gets the generic "dots" icon. The kind's name is `categories.label_en` (ARB text only as fallback) |
| Pay and pay type | `pay_type`, `pay_min_inr` | Card, detail | Largest text. "Rs 800 per day", "per hour", "for the whole job". One fixed amount |
| Day, start, end | `start_at`, `end_at`, `ist_day` | Card, detail | "Sat 23 Nov", "4 PM to 10 PM"; past midnight reads "Ends tomorrow at 2 AM" on detail |
| "Starting soon" | start within 3 hours | Card, detail | Phone clock, label only (S3-96) |
| Employer label | `employer_name` (the label) | Card, detail | A business shows its name. A household shows "Home in {area}" (D22 C10). Never a household's own name |
| Rating | `employer_rating`, count | Card, detail | "4.6 (23)" with a star. Until slice 6 it is null, so the pill "New" shows, with "No ratings yet" on detail. "New" means no ratings; it is not a verification label |
| Employer type | `employer_business_type` | Detail only | A short line under the label for a business ("Workshop"). Empty for a household |
| Places | `listing_state`, `spots_left`, `backup_spots_left` | Card, detail | `open`: "{n} spots left". `standby_open` (full, backups open): "Backup spots" pill and "{n} backup spots left" |
| Place, exact business | `location_exposure` exact, `distance_m` (100 m), `area_id` | Card, detail | "1.2 km, Thirunakkara". Detail map shows one point (the published point). A business point is exact only for a verified employer or after a first job was released (D22), but the screen never says "verified" |
| Place, approximate | `location_exposure` approx, `band_lo_km`, `band_hi_km`, `area_id`, `public_radius_m` 750 | Card, detail | A 2 km band and the area name. Detail map shows a 750 m circle around the published centre, no pin in the middle |
| Requirements, description | `get_job` | Detail | Plain text, links never tappable |

| Never shown (screen, accessibility tree, cache, logs, crash reports) | Why |
|---|---|
| The true point of a job, or any value close to it | D12, S3-40: the published centre is a fixed offset from the true point |
| `sort_dist_m` | Finer than the band. Used in memory as the paging cursor only |
| `lat` and `lng` of an approximate job | Used only to place the circle on the detail map. Not shown as numbers, not cached, not logged. The feed has none |
| A household's real name, the real business name before acceptance | D22 C10: only the label. The real name goes to an accepted worker only (S4) |
| Street address text and landmark note | Sealed (D22 C16). No response carries them. They open for an accepted worker only (S4) |
| Any phone, WhatsApp or contact number of an employer, in any form | Section 8. Released at acceptance (S4) |
| `employer_id`, an employer list, a link to an employer | D22 C11 |
| A "Verified" or "new employer" label, review state, moderation fields | G30 off in S3. Trust is the rating and "New" only |
| Applicant counts, who applied, other workers | Nobody sees the competition. Only places left |
| Photo paths | No photos in the pilot (13) |

#### 2.18.2 K02 Nearby jobs feed

```
K02 (default, jobs loaded)
+--------------------------------+
| Finding work              [bell]|  <- plain label (D19)
| Work near you. Today.           |
| [pin] Near Thirunakkara         |
|        [Change area]            |
| (Today)(Tomorrow)(Next 7 days)  |
| (Work type v)(Within 10 km v)   |
| (Filters 2)                     |  <- one row, scrolls sideways
| 3 jobs                          |  <- count, only when the page is not full
|--------------------------------|
| Today                           |
| +----------------------------+  |
| | [icon] Workshop helper     |  |
| | Rs 800 per day  [Starting  |  |
| |                  soon]     |  |
| | Today 4 PM to 10 PM        |  |
| |- - - - - - - - - - - - - - |  |
| | [pin] 1.2 km, Thirunakkara |  |
| | Raju Motors  *4.6 (23)     |  |
| | 2 spots left               |  |
| +----------------------------+  |
| Tomorrow                        |
| | [icon] Wedding waiter ...  |  |
| | [lock] about 4 to 6 km,    |  |
| |        Nagampadam          |  |
| | Home in Nagampadam [New]   |  |
| +----------------------------+  |
| Farther away                    |  <- only in the thin-supply case (2.18.4)
| Jobs within 50 km. Check the    |
| travel cost before you apply.   |
| [card]                          |
| You have seen all jobs.         |
| Jobs  MyJobs  Alerts  Me        |
+--------------------------------+
```

**Header.** The plain space label and the bell stay as built (D19). The area row reads "Near {area}" with a "Change area" text button (48 dp). Under the chips, a count line "{n} jobs" shows only when the first page is not full (so the number is exact); with a full page there is no count.

**Chips (one row, scrolls sideways, last chip partly visible).**
| Chip | Behaviour |
|---|---|
| Today, Tomorrow, Next 7 days | One choice at a time (tap again to clear). Next 7 days means today through six days ahead, in Kottayam days. "Pick a date" lives in K04 |
| Work type | Opens K04 at "Type of work". Shows the kind's name when one is chosen, or "{name} +{n}" |
| Within {km} km | Opens K04 at "Distance". Always shows the value in force (the profile distance by default). "Anywhere in Kottayam" reads that way |
| Filters {n} | Opens K04. Shows the number of filter groups in use; selected look when above 0 |
The chips and K04 share one state; filters combine with AND, survive pull to refresh and paging, stay in memory for the session and reset at log out. The distance returns to the profile distance each time the app starts. A quick chip reloads the list at once (page 1, skeleton if slow).

**Order and grouping.** The server order is shown as it comes (the app never re-sorts), under plain day headers: "Today", "Tomorrow", then "Sat 28 Nov". Headers are text rows, not sticky. Rescue rows (`rescue_rank` 0) are grouped first under the header "Same-day work for you" (S3-08); the strip's dismiss control, end time rule and push belong to S5b. Within a day the nearest job is first; because the band is the distance rounded down to 2 km on the same value that orders the list, bands never look out of order.

**Job card (the built `JobCard`, with real data).** Top to bottom:
1. Category icon and title (2 lines at most).
2. Pay, the largest text, with the pay type. "Starting soon" chip beside or under it.
3. Day and time.
4. Ticket divider with notches (a fixed flourish, never animated).
5. Place line: exact, "1.2 km, Thirunakkara" (pin icon); approximate, "about 4 to 6 km, Nagampadam" (lock icon). First band "under 2 km", last band "over 24 km".
6. Meta row: employer label (one line), rating or the "New" pill, places. A household shows "Home in {area}". The row wraps on a narrow phone or at large text.
- `standby_open` cards show the "Backup spots" pill and "{n} backup spots left".
- The whole card is one button, at least 120 dp tall. No photo, no contact, no applicant count, no save or hide.

**Paging.** 20 per page (the server allows 50). The next page loads about 5 rows from the end, using the four cursor values of the last row. A footer shows "Loading more jobs" with skeleton lines. A failed page leaves the loaded cards and shows the footer "Could not load more jobs." with "Retry". A page shorter than the limit ends the list with "You have seen all jobs." Repeats are dropped by job id. A job that vanishes between pages is just absent.

**Pull to refresh (W12).** Drag down from the top. Page 1 reloads with the current filters and replaces the list in place when it arrives (no jump, no fake delay); the old list stays meanwhile. A failed refresh keeps the list and shows a calm inline error with "Retry" (2.18.5). A screen reader gets a "Refresh jobs" action. The list also refreshes by itself when the app returns after 5 minutes, only if the list is at the top.

**Loading (W13).** No cache: up to 4 skeleton cards in the card's shape, one slow pulse for the group, none under reduce-motion; after 8 seconds the pulse stops and "Taking longer than usual." with "Retry" shows. A cache younger than 10 minutes paints at once while a quiet refresh runs; an older cache shows a skeleton while loading (and is used if the call fails).

**Offline and saved list.** When the call fails, the cached first page for these filters shows with the banner "Saved list from {time}. You are offline." Cards whose start has passed are dropped when it is read. A cache older than 24 hours is not shown (the offline state shows instead). The cache holds only the closed-world fields, never coordinates, is written only for a complete response, and is cleared at log out and when the account changes. Back online: "Back online" for 2 seconds, then the list refreshes in place.

#### 2.18.3 K04 Filter sheet

```
K04 (bottom sheet, 90 percent height, scrolls)
+--------------------------------+
| Filter jobs                  X |
| Day                            |
| (Any day)(Today)(Tomorrow)     |
| (Next 7 days)(Pick a date)     |
| Next 7 days means today and    |
| the next 6 days.               |
| Type of work                   |
| [Waiter][Kitchen][Workshop]... |
| Pick as many as you like.      |
| Pay                            |
| (Any pay)(Per day)(Per hour)   |
| (Whole job)                    |
|  At least:                     |
| (Any amount)(Rs 500)(Rs 700)   |
| (Rs 1000)                      |
| Distance                       |
| (5 km)(10 km)(25 km)           |
| (Anywhere in Kottayam)         |
| Measured from the middle of    |
| Thirunakkara.                  |
|--------------------------------|
| [Clear all]   [  Show jobs  ]  |
+--------------------------------+
```

- **Apply model.** Choices apply when "Show jobs" is tapped. Closing (X, back, tap outside) discards them without asking. "Clear all" resets the sheet to defaults (any day, all kinds, any pay, the profile distance) and stays open.
- **Day.** Any day, Today, Tomorrow, Next 7 days, or Pick a date. The date picker is the built-in one, one day, within 60 days; the chosen date shows on the chip ("Sat 28 Nov").
- **Type of work.** Chips from the `categories` table (active rows, `label_en`, table order), any-of, with the category icon. A category an admin adds appears after a refresh with no app release; one hidden by an admin is dropped on the next refresh. If the table cannot be read, the 11 bundled names show.
- **Pay.** Pay type is its own choice (Any pay, Per day, Per hour, Whole job). The "At least" row appears only after a type is chosen and compares only within that type (a Rs 90 an hour job is never matched by a Rs 500 a day minimum). Choices per type are config: per day Rs 500, 700, 1000; per hour Rs 60, 100, 150; whole job Rs 1000, 3000, 5000. Changing the type clears the amount. The sheet says so in one line (question 54).
- **Distance.** 5, 10, 25 km or Anywhere in Kottayam (50 km). The default is the profile distance. If the profile distance is not one of these (for example 2 or 15 km) it is shown as one more chip, selected, so the value in force is always visible (question 50). The choice is for this session and does not change the profile.
- **No live count.** The button reads "Show jobs". The Filters chip shows how many groups are in use.
- **States.** Categories loading: skeleton chips for under a second. Offline: the sheet works; "Show jobs" shows the saved list for those filters or the offline state.

#### 2.18.4 Thin supply: a small pilot with few jobs (G29, S3-20 to S3-23)

The pilot will often have fewer than 4 jobs near a worker. The rule is the server's list plus one app rule, not guesswork:

> At the default distance, when fewer than 4 jobs are in range, the app makes one extra call at 50 km and shows up to 5 jobs not already listed under "Farther away", in the same order, with no paging inside that section. With 4 or more in range no extra call is made. If the worker chose a distance, that choice is respected and no extra call is made. With 0 jobs anywhere the screen says so honestly. No job is invented, and no saved-search, alert or share action is offered (they are deferred).

Tone: calm, plain, no "sorry", no hurry, no count of workers. Every state sits inside a scrollable view, so pull to refresh works.

| # | Case | Screen |
|---|---|---|
| T1 | 0 jobs anywhere (nothing in range and nothing at 50 km, or the extra call found none) | Honest empty state with the drawing W09: "No jobs open right now." "Employers add jobs through the week." Buttons "Refresh" (primary) and "Change area" |
| T2 | Default distance, 0 in range, jobs at 50 km | A short block "No jobs close to you right now." then the "Farther away" section with up to 5 cards. No empty drawing, because there is something to read |
| T3 | Default distance, 1 to 3 in range | The count line "{n} jobs" and the cards, then the "Farther away" section (if the extra call found any), then the end marker |
| T4 | A distance the worker chose, 0 in range | "No jobs within {km} km." with "Show farther" (sets Anywhere in Kottayam). The drawing W09. Nothing is shown automatically |
| T5 | Filters hide everything | "No jobs match." with "Clear all". With Today selected, a second button "See the next 7 days". The drawing W09 |

```
T1 0 jobs anywhere                      T2 0 in range, jobs farther away
+--------------------------------+     +--------------------------------+
|  [half-open shutter, W09]      |     | 0 jobs                         |
|  No jobs open right now        |     | No jobs close to you right now |
|  Employers add jobs through    |     | Farther away                   |
|  the week.                     |     | Jobs within 50 km. Check the   |
|  [   Refresh   ] [Change area] |     | travel cost before you apply.  |
+--------------------------------+     | [card] [card]                  |
                                        +--------------------------------+
T4 chosen distance, empty              T5 filters hide everything
+--------------------------------+     +--------------------------------+
|  [half-open shutter, W09]      |     |  [half-open shutter, W09]      |
|  No jobs within 5 km           |     |  No jobs match                 |
|  Jobs may be open farther away.|     |  Try fewer filters.            |
|  [    Show farther    ]        |     |  [Clear all][See the next 7 d.]|
+--------------------------------+     +--------------------------------+
```
- The drawing is at most a third of the screen height, decorative only, and plays its one reveal once per session. T2 and T3 have none.
- "Farther away" cards look exactly like the others: the band or exact distance, the area, nothing extra. The section header states the 50 km limit so the worker knows why the distance is large.
- With filters on and the default distance, the extra call uses the same filters (question 51). With a failed extra call the section is left out and the in-range result stands; no error is shown for it.
- The feed never shows a "Saved" or "Alert me" action, and never says that more jobs are coming.
- Restricted or paused workers see the same states plus their banner (2.18.8). The thin-supply copy never mentions reliability.

#### 2.18.5 Errors and offline (no delight)

| Situation | What the worker sees | Action |
|---|---|---|
| First load fails, no cache | Full-height state: circle-alert icon, "We could not load jobs", "Your area and filters are saved. Try again." | "Retry" |
| First load, no internet, no cache | wifi-off icon, "No internet", "Connect to see jobs near you." | "Retry" |
| Slow (8 s) | Under the skeletons: "Taking longer than usual." | "Retry" |
| Refresh fails, list on screen | Warning banner above the list: "We could not refresh. Your list is still here." | "Retry" in the banner |
| Next page fails | Footer: "Could not load more jobs." | "Retry"; cards stay |
| Offline, with a cache | Info banner "Saved list from {time}. You are offline." | none |
| Session ended (401) | Slice 1 session-ended path; filters kept | Log in |
| Account blocked or suspended | Slice 1 full-screen explanation | support |
| No seeker profile (`SEEKER_PROFILE_REQUIRED`) | The one-time setup sheet S21 for finding work | Set up |
| Area change fails | Inline banner on S08, choice kept (2.1.0 shared states); the old area stays | Save again |
- Raw server text, status codes and table names never reach the screen. Crash and error reports carry the code only, never a title, label or coordinate.
- Banners are live regions and do not push the list while the worker is scrolling.

#### 2.18.6 The worker's area (area only, no GPS) and changing it

- The area was chosen once in K01 (S07, S08). The feed sends the area id and the distance; the server holds the centre. No screen in this slice asks for location.
- **No area saved** (a safety case): the feed shows "Choose your area" with the button "Choose area", which opens S08. After a pick, the area is saved through the profile function (not only on the phone) and the feed loads.
- **Change area.** The "Change area" button opens S08 (2.1.8) full screen in change mode. Differences from onboarding: the title is "Change your area"; the current area is already chosen; "Save area" stays off until a different area is chosen (reason line "Choose a different area to save."); the note "Jobs are measured from the middle of your area. We never use your exact location." sits under the title; "Use my location" is not offered. The same row exists in Me, Profile (S10) and writes the same field.
- **After saving.** The screen closes, the feed reloads from page 1 with a skeleton, and a snackbar says "Area changed to {area}." Filters stay as they were. Cached pages for the old area are dropped.
- **Cancel.** Back returns to the feed with nothing changed and no dialog. **Failure:** the old area stays and the shared states of 2.1.0 apply.
- On K05 the place text says "Distance is from the middle of {area}." so a worker at the edge of the area is not surprised.

#### 2.18.7 K05 Job detail (before applying)

```
K05 (approximate place)                K05 (exact business)
+--------------------------------+    +--------------------------------+
| <                               |    | <                               |
| [icon] Wedding waiter           |    | [icon] Workshop helper          |
| Home in Nagampadam   [New]      |    | Raju Motors   *4.6 (23)         |
|                                 |    | Workshop                        |
| Rs 900 per day                  |    | Rs 800 per day [Starting soon]  |
| Tomorrow 9 AM to 3 PM           |    | Today 4 PM to 10 PM             |
| 6 hours                         |    | 6 hours                         |
|---------------------------------|    |---------------------------------|
| Place                           |    | Place                           |
| +---------------------------+   |    | +---------------------------+   |
| |   [map: circle 750 m,     |   |    | |   [map: one point]        |   |
| |    no pin at the centre]  |   |    | +---------------------------+   |
| +---------------------------+   |    | Near Thirunakkara               |
| Area near Nagampadam            |    | 1.2 km from your area           |
| The place is somewhere in this  |    | Distance is from the middle of  |
| area. about 4 to 6 km from your |    | Thirunakkara.                   |
| area.                           |    | [lock] Landmark and directions  |
| Distance is from the middle of  |    |  after you are confirmed        |
| Nagampadam.                     |    +---------------------------------+
| [lock] Exact address after you  |
|  are confirmed                  |
| This keeps the employer's home  |
| private.                        |
|---------------------------------|
| Places                          |
| 3 workers needed. 1 spot left.  |
| 1 backup spot left.             |
| Good to know                    |
| (Neat clothes)(Experience)      |
| About the job                   |
| Help serve guests at a wedding. |
| Employer                        |
| Home in Nagampadam   New        |
| No ratings yet                  |
| [lock] Phone numbers are shared |
|  after you are confirmed.       |
| Pay is settled directly with    |
| the employer, outside the app.  |
|---------------------------------|
| Applying opens soon.            |
| [   Apply   ] (disabled)        |
+---------------------------------+
```

**Sections in order:** title and employer line; pay and time; Place; Places; Good to know; About the job; Employer; sticky bar.

**Shown before applying.**
- Title, icon, employer label, rating or "New" (with "No ratings yet"), and for a business its type. No "Verified" tag.
- Pay (largest), pay type, day, start and end, length in hours, "Ends tomorrow at {time}" past midnight, "Starting soon".
- **Place, approximate.** The map (OpenStreetMap development tiles, step 8 of the slice) with a circle of the server radius (750 m) around the published centre and no pin in the middle; the OSM attribution is visible. Under it: "Area near {area}", "The place is somewhere in this area.", the 2 km band ("under 2 km" for the first), "Distance is from the middle of {area}.", the lock line "Exact address after you are confirmed" and, on the first view only, "This keeps the employer's home private."
- **Place, exact business.** The map shows one point. Under it: "Near {area}", the distance to 100 m ("1.2 km from your area"), and the lock line "Landmark and directions after you are confirmed". The street address text and the landmark never show before acceptance (G32, D22 C16). For a job under 1 km the egg EE10 adds "Under 1 km. You can walk it."
- **Map fallback.** If tiles fail, or the map step is cut from the slice, the map block is replaced by the line "Map not available." The band, the area name and the lock lines carry the place and never depend on tiles. The map block is the same height for every job, so its size says nothing about the radius.
- **Places.** "{needed} workers needed. {left} spots left." and, when backups exist, "{n} backup spots left." When confirmed places are full and backups are open, one plain sentence: "All places are taken. Backup spots are open. Backups are called if a place opens."
- **Good to know.** Requirement chips (read only). Left out when empty, as is the description.
- **Employer block.** Label, rating or "New", business type for a business. No phone, no name, no link, no record rows (the server returns none in S3).
- **Safety line.** "Pay is settled directly with the employer, outside the app." Plain text; the safety tips link arrives with S4.

**Hidden until accepted (lock rows, never blanks).** Exact address and landmark; the household's real name; every phone number. They are text with a lock icon, not buttons.

**The Apply button in S3: present, disabled, with the reason (D26).** The sticky bar shows "Apply" dimmed, with the line "Applying opens soon." above it. This is better than hiding it because: the screen always shows what it is for and what comes next; the bar, its 56 dp button, the scroll padding and the 200 percent layout are tested once and S4 only turns the button on, so nothing shifts; and a disabled control with a visible reason is the app's existing rule (2.1.0). The cost, a tap that does nothing, is small: the button reads as dimmed to a screen reader and the reason is its hint, and S3 builds go to founder test devices only. Tapping does nothing: no toast, no snackbar. S4 removes the reason line and adds the other CTA states (2.6 list). The BACKLOG line S3-30 ("no apply button") needs the same wording (question 53).

**Card data first.** Opening K05 from the feed shows the card's fields at once and loads the rest from `get_job` below them, with skeleton lines (W13). Back returns to the same place in the feed.

**Report and block.** Not shown in S3 (they do nothing until S7, and S7 must exist before real users, D26).

**States of K05.**
| State | What shows |
|---|---|
| Loading, from a card | Card fields, skeleton for the rest |
| Loading, no card | Full skeleton |
| Loaded, open | As drawn |
| Loaded, backups only | The one-sentence backup explanation; the Apply button is the same disabled button |
| Description or requirements empty | Section left out |
| No longer available (held, removed, cancelled, expired, started, full with no backups, the worker's own job, never existed) | Full-height plain state: info icon, "This job is no longer available", "It may be filled, cancelled or already started.", button "Back to jobs". The same screen for every cause |
| Offline or the call fails | Card fields stay; the rest shows "Connect to see the full details." with "Retry" |
| Slow (8 s) | "Taking longer than usual." with "Retry" |

#### 2.18.8 Hooks for later slices

- **Restricted or paused worker (S6).** The card has a greyed variant with a reason row, built and tested in S3 with a test hook only. S6 sets it (restricted: greyed with "Limited for now. You cannot take jobs that start in 24 hours." on those jobs; paused: a warning banner "Applications are paused until {date}." and Apply disabled). Browsing always works.
- **Rescue strip (S5b).** The header and the order exist in S3; S5b adds the dismiss control, the end rule (original start plus 6 hours) and the push.
- **Apply (S4).** Turns the button on, adds "Applied", "Apply as backup", "Spots full", "Ended", "Job cancelled", K06, the safety tips link, and the real name and exact address after acceptance. Report and block arrive with S7.

#### 2.18.9 Accessibility (slice 3)

**K02 feed.**
- Reading order: top-bar label, bell, heading, area row and "Change area", chips, count line, day header, cards, "Farther away" header and cards, footer.
- Chips are toggle buttons that read their state ("Today, selected"; "Work type, none chosen, opens filters"; "Within 10 km, opens filters"; "Filters 2, opens filters"). Selected chips carry the check as well as colour.
- Day headers and "Farther away" are headings, so a screen reader can jump between them.
- Each card is one element in the order: title, employer label, pay and type ("800 rupees per day"), when, place ("about 4 to 6 kilometres" or "1.2 kilometres", then the area), rating ("rating 4.6, 23 ratings") or "New, no ratings yet", places left, "Starting soon", hint "Opens job details". The lock icon is decorative.
- After a filter change or a refresh the result is announced once, politely: "{count} jobs found.", "More load as you scroll." when another page exists, or "No jobs found."
- "Loading more jobs" and banners are live regions. The skeleton group is one element, "Loading jobs".
- Pull to refresh has the action "Refresh jobs". When the footer cannot load by itself, a "Load more jobs" button is available to screen reader and switch users.
- At 200 percent: cards grow, titles take two lines, the meta row wraps, the chip row still scrolls sideways and "Filters" is reachable by swipe; pay scales down only inside its own box (DS 2.2). Nothing is clipped.
- Thin-supply states: heading, body, then buttons in that order; drawings excluded; counts are words in the sentence.

**K04.** Announces "Filter jobs"; focus starts on the first chip and returns to the chip that opened it. Each group is labelled ("Day, single choice", "Type of work, choose any", "Pay", "Distance"). Chips read their state. The "At least" row is announced when it appears. The built-in date picker is used as is. "Clear all" and "Show jobs" sit in a pinned bar; at 200 percent they stack.

**S08 change mode.** The same radio group as 2.1.8 ("Change your area, 20 choices, Thirunakkara selected"). The reason line is read when the button is off. The result is announced by the snackbar and focus returns to "Change area".

**K05.**
- Focus order: back, title, employer line, pay and time, Place heading, map note, place text, lock line, Places, Good to know, About, Employer, lock line, safety line, reason line, Apply.
- The map is one element read as a sentence: "Map. Area near Nagampadam. The place is somewhere in this area." Panning is allowed but not required for anything.
- Lock rows read "Locked. Exact address after you are confirmed." and are not controls.
- The disabled Apply reads "Apply, dimmed. Applying opens soon."
- Requirements are a list, "Good to know, 2 items".
- At 200 percent the sticky bar (button plus reason line) never covers content; the scroll area has bottom padding for it.
- Motion: none on K05. The skeleton pulse stops under reduce-motion.

**Whole slice.** Section 10 contrast and 48 dp targets apply. Every status has an icon and a word. Reduce-motion turns off the pull line travel, the skeleton pulse and the drawing's reveal.

#### 2.18.10 State list for widget tests (slice 3)

Feed (K02)
1. Loading, no cache: 4 skeleton cards. Cache younger than 10 minutes: paints at once, quiet refresh. Older: skeleton.
2. Loaded 20 rows with a next page: day headers, cards, "Loading more jobs" footer, next page appended, repeats dropped.
3. Last page shorter than 20: "You have seen all jobs." and the count line "{n} jobs"; a full page shows no count.
4. Cards: exact, approximate, `standby_open`, "Starting soon", "New" employer, household label, unknown category slug (generic icon). Band text: "under 2 km", "about 4 to 6 km", "over 24 km".
5. A card and the accessibility tree never contain a coordinate, `sort_dist_m`, a phone, an address, an applicant count, an employer id or a "Verified" tag.
6. The list is shown in the order given by a shuffled fake repository (no client sort).
7. Chips: date chips are one choice; Work type and Within chips open K04 at their group; Filters shows its count; filters survive refresh and paging; log out clears them; the distance returns to the profile distance on a new launch.
8. Pull to refresh success; failure keeps the list and shows the inline Retry.
9. Next page error footer and Retry.
10. Slow load after 8 s with Retry, pulse stopped.
11. Offline with a cache: banner "Saved list from {time}", passed-start cards dropped; cache older than 24 hours not shown; a failed or partial response never cached; cache cleared at log out.
12. Offline, no cache: "No internet" state; back online: "Back online" then refresh.
13. Server error, no cache: "We could not load jobs".
14. T1, T2, T3 (0, 1, 2, 3 in range with jobs at 50 km), T4 ("Show farther"), T5 (with and without Today). With 4 or more in range no extra call is made (fake repository counts calls). A chosen distance makes no extra call.
15. Restricted and paused variants of the card and banner (test hook).
16. Rescue rows sit under "Same-day work for you" before the day headers.
17. No area saved: "Choose your area" opens S08; after a pick the feed loads.
18. No seeker profile: S21 setup sheet.
19. Text scale 2.0 and 360 dp width for all of the above: no clipping, no sideways scroll except the chip row.

Filter sheet (K04)
20. Opens at the requested group; default distance is the profile distance and a non-standard profile distance appears as an extra selected chip.
21. Categories come from the table (an added one appears, a hidden one is dropped).
22. The "At least" row appears only after a pay type is chosen; changing the type clears the amount; the sheet states the rule.
23. "Show jobs" applies once; close discards; "Clear all" resets and stays open; "Pick a date" uses the built-in picker and refuses a date beyond 60 days.
24. At a fake device time of 23:50 and 00:10 IST, and with the device zone set to UTC, the date chips mean the IST day.

Area (S08 change mode)
25. Current area pre-selected, Save area off until another is chosen; success reloads the feed and shows the snackbar; failure keeps the old area and shows the shared banner. The request recorder shows an area id and no coordinates.

Detail (K05)
26. Loading from a card; loading with no card; loaded exact; loaded approximate; backups only; empty description; no requirements.
27. Lock rows present for the right job kind; no real name, street, landmark or phone in the tree.
28. Map: circle with no centre pin for approximate; one point for exact; tiles failing shows "Map not available." and the text still shows.
29. Apply is disabled with the reason line and does nothing when tapped.
30. No longer available (every cause gives the same screen); offline with card data; error; slow.
31. Employer block: rating or "New" with "No ratings yet"; business type only for a business.
32. Text scale 2.0: sticky bar and content do not overlap.

### 2.19 Slice 4: apply, decide, backups, "Yes, I'm coming", cancel, remove and contact (K05 bar, K06, K08, K09, K13, E02 and E07 additions, E08, E14)

Built in slice S4 (section 14). It replaces the first drafts of 2.7, 2.8, 2.10, 2.11, 2.12 and 2.13 where they differ. Rules and proof come from BACKLOG Slice 4 (the acceptance list there wins), PRODUCT_SPEC 5.2, 5.3, 5.8, 5.9 and 6, and DECISIONS D6, D8, D9, D13, D15, D17, D19, D26 and D27. Strings are in section 18. Questions with defaults are in 2.19.12.

**In plain words (for the founder).**
- A worker can apply, withdraw, say "Yes, I'm coming" and cancel. An employer sees a short card for each applicant, accepts or rejects, and extra accepts become backups.
- Phone numbers never appear in a list. They appear only behind the Call and WhatsApp buttons, only while allowed, and a new employer sees a worker's number only after the worker says "Yes, I'm coming".
- There are no push messages in this slice (slice 5b). Both sides see changes when they open the screen, pull down, or wait a minute on it.
- Removing a confirmed worker less than 8 hours before the start would cost the employer money. That part is built in slice 5a, so in this slice the app does not offer it (question S4-Q17).
- Slice 4 is still for founder test devices only. Report, block and the safety tips link do not exist yet (D26).

#### 2.19.0 Flow map and shared rules

```
WORKER
Jobs (K02) -> K05 detail -> [Apply] -> K06 sheet -> "Application sent" -> My Jobs (K08, Pending)
K08 card -> K09 booking
  Pending ... [Withdraw]
  Confirmed . [Yes, I'm coming]   K09: address, contact card, [Cancel my booking] -> K13
  Standby ... [Leave standby]

EMPLOYER (Hiring space)
My Posts (E02) card "3 waiting" -> E07 detail -> [See applicants] -> E08 list
E08: Pending | Confirmed | Backups | Closed
  Pending card:   [Reject] [Accept] (or [Accept as backup])
  Confirmed card: Waiting for {first} | Said yes + [Call][WhatsApp] ; [Remove from job] -> E14
  Backup card:    "Backup #1", no contact
```

- **One account, two spaces (D19).** My Jobs belongs to the worker space and My Posts, E07 and E08 belong to the Hiring space. The top bar stays a plain label. Switching space closes any open sheet and drops unsent input. Data, caches and refresh timers are kept per space. The two spaces never show contact details to each other. A person cannot apply to their own job: the detail shows "This job is no longer available", the same screen as every other hidden cause (no "this is your job" message).
- **Writes need a connection (3.5).** Apply, withdraw, accept, reject, "Yes, I'm coming", cancel and remove are never queued. Offline, the control shows its reason inline and the choice stays on screen. Errors needing action are inline banners, not snackbars (DS 5.12).
- **The server decides.** The app never works out capacity, the early or late line, the remove tier, the excused cancel, the queue position or the contact window. It shows what the server returns. The client only does two guesses, both labelled: the 5 second undo count and the "Contact open until" line, which comes from a server date.
- **No push in S4.** Nothing here relies on a notification. Screens refresh on open, on pull down (W12), on return to the app, and every 60 seconds while K08, K09, E02, E07 or E08 is the screen in view and the app is in front (config `apply.refresh_seconds`, default 60; it stops offline and in the background). A change is announced to a screen reader and marked on the card (a neutral dot and word "Updated"), never with a sound. The bell and Alerts tabs show no mock rows in S4 (question S4-Q26).
- **Phone numbers are fetched on tap, never listed (privacy rule for this slice).** No list, detail, cache, log, crash report, accessibility label or notification holds a phone number. The Call and WhatsApp buttons only appear when the server says contact is open for that application (a yes or no with no number). Tapping a button asks the contact function for the number, opens the phone app or WhatsApp, and forgets the number. Each fetch writes the audit row the server requires. If the phone cannot open, a small sheet shows the number once with a Copy button (2.19.5). Directions work the same way for the address.
- **Every status is an icon plus a word (DS 5.5).** Pending (clock), Confirmed (check), Standby with queue number (hourglass, dashed), Waiting (lock and hourglass, notched), Closed (minus). Rejected, withdrawn, cancelled and removed are all Closed with their own neutral line. No colour carries meaning alone.
- **Delight (WHIMSY).** W03 on Send (K06), W04 once on a first view of a confirmed booking (K09), W05 on "Yes, I'm coming" and its employer mirror (blue), W07 on a promotion seen on K08, W10 on an empty E08, W12 on pull down and W13 skeletons. None on withdraw, cancel, remove, un-accept, errors, the contact card or anything about money. Reduce-motion turns them off.
- **Tone.** Calm and plain. No "please", no "sorry", no exclamation mark except "You are confirmed!" on the W04 ticket (DS 5.21), no blame on a worker or an employer.

#### 2.19.1 What each side may see, and what must never reach them

| Datum | Worker (own application) | Employer (own job) | Rule |
|---|---|---|---|
| Applicant name | n/a | First name and initial, "Arun K.", on every card, also after acceptance (question S4-Q1) | No full name in S4 |
| Applicant rating | n/a | "4.8 (6)" with star; none until slice 6, so the "New" pill | Same rule as feed |
| Applicant reliability | n/a | Pill "New" or "Low reliability" only. A worker in good standing shows no pill (D17) | Never a percentage, a score, a step name or raw cancel or no-show counts (M-07) |
| Completed jobs | n/a | "{n} jobs done" only when n is 1 or more. Always 0 until slice 5a, so hidden | A count of finished work, never of cancels |
| Applicant area, age, photo, date of birth, phone, user id | n/a | Not shown (question S4-Q2) | Never in the tree |
| Applicant note | n/a | Up to 3 fixed phrases the worker ticked (K06) | No free text in S4 (question S4-Q4) |
| Who else applied, how many | Never. Only places left (2.18) | A count of waiting applicants on its own job | No competition view for workers |
| The employer label | "Home in {area}" or the business name until Confirmed | n/a | Standby and Pending see the label only |
| The employer real name (household), street address, landmark | Confirmed only, on K09, until the job end plus 6 hours (SPEC 6.3 A) | n/a | Never to Pending, Standby, Closed |
| Employer phone and WhatsApp | Confirmed only, through the Call and WhatsApp buttons, from acceptance, until the job end plus 48 hours | n/a | Never for Standby, Pending, Rejected, Withdrawn, Closed |
| Worker phone and WhatsApp | n/a | Confirmed only, through the buttons, until the job end plus 48 hours. Trusted employer: from acceptance. New employer: after the worker taps "Yes, I'm coming" | Never for Backup, Pending, Rejected, Withdrawn |
| "Said yes" | The worker's own tap | Shown on the Confirmed card once set | Not shown for Backups |
| The reason a worker gave for cancelling | Own choice only | Never. The employer sees "Cancelled by worker" with no reason and no early or late kind (question S4-Q20) | Reasons go to the founder only |
| The reason an employer gave for removing | Never. The worker sees one neutral line | Own choice | Never reaches the worker |
| Whether an employer is trusted or new | Never shown. No "Verified" tag (G30 stays off) | The employer's own lock line differs by level (2.19.7) | Worker wording is neutral for both |
| Held or removed job after acceptance | "Contact is not available right now." No reason | "Under review" (existing banner) | Contact and address stop for both (C-02) |

Never in the screen, accessibility tree, cache, log, crash report or error text: any phone number outside the one-time fallback sheet, an applicant's id, a worker's reliability score or raw count, a cancel kind shown to an employer, a coordinate, and an applicant list on a phone's disk (question S4-Q27).

#### 2.19.2 K05 sticky bar: every state of the Apply button

The S3 bar (button and a reason line above it) keeps its size and place, so nothing shifts. `get_job` now returns the caller's own application state. The text above the button replaces "Applying opens soon."

| Job and my application | Line above the button | Button |
|---|---|---|
| Open, no application | none | **Apply** (56 dp, enabled) |
| Full, backup places open, no application | "All places are taken. If a place opens, backups are called in order." | **Apply as backup** |
| I have a Pending application | "You applied. Waiting for the employer." with the Pending pill | **Withdraw application** (secondary, serious style) |
| I am Confirmed | "You are confirmed for this job." | **Open my booking** (K09) |
| I am on Standby | "You are on standby, number {n}." | **Open my booking** (K09) |
| Not selected | "Not selected for this job." | none |
| I withdrew or cancelled earlier, job still listed | none | **Apply** (a new application is allowed, S4 AC; question S4-Q7) |
| Applications closed (start within 30 minutes, config `feed.min_minutes_before_start`) | "Applications for this job are closed." | **Apply** dimmed with that reason as its hint; tap does nothing (question S4-Q5) |
| Job started or ended and I have an application | "This job has started." or "This job has ended." | none |
| Job cancelled and I have an application | "This job was cancelled." | none |
| Held, removed, full with no backups, own job, never existed, no application | The S3 full-height "This job is no longer available" (one screen for every cause) | "Back to jobs" |

- The "Spots full" and "See similar jobs" bar in the first draft (2.6) is dropped: a full job with no backup place is not listed and shows the S3 unavailable screen. A worker already on the screen when the job fills sees the bar turn into that screen after the next refresh, or after a failed Apply (2.19.8).
- No applicant count, no "N people applied", no hurry words.
- The bar stays inside the screen's scroll padding at 200 percent. With a line, the button, and a second text button the bar may grow to a third of the screen height and then scrolls its own content.

#### 2.19.3 K06 Apply sheet, send, and withdraw

```
K06 (bottom sheet, opens from Apply or Apply as backup)
+--------------------------------+
| Apply for Wedding waiter      X |
| Sat 23 Nov, 9 AM to 3 PM        |
| Rs 900 per day                  |
| about 4 to 6 km, Nagampadam     |
| (if backup) All places are taken|
|  now. You apply as a backup.    |
| Tell the employer (optional)    |
| (I can reach on time)           |
| (I have experience) (I have a   |
|  bike)                          |
| [i] Your phone number is shared |
|  only if the employer confirms  |
|  you.                           |
| [i] Pay is settled directly     |
|  with the employer.  (first time)|
| (!) You already have a job at   |
|  this time. (only if true)      |
| [    Send application    ]      |
| [        Not now          ]     |
+--------------------------------+

After Send (the same sheet, W03 slip tear once)
+--------------------------------+
| [check] Application sent        |
| We will show the answer in My   |
| Jobs. Pull down there to check. |
| [  See my jobs  ] [Back to jobs]|
+--------------------------------+
```

- **Opening.** Tapping Apply opens the sheet at once; it makes no network call. The summary lines come from the job already on screen. The sheet is not dismissable by scrim tap once a note is ticked; Close and "Not now" always work (DS 5.11). Focus starts on the sheet title.
- **Note chips.** Three fixed phrases, any of them, none required: "I can reach on time", "I have experience", "I have a bike". They are sent as codes. There is no free text (S4-Q4). The employer sees the phrases on the applicant card.
- **Number notice.** One line, always: "Your phone number is shared only if the employer confirms you." (true for new and trusted employers, and says nothing about which one). The "Pay is settled directly" line shows on the first application only (a flag kept on the phone, per user). The safety tips link is not shown because S14 does not exist yet.
- **Time clash.** If My Jobs is already loaded and holds a Confirmed booking that overlaps this job, a warning line shows and Send stays enabled: "You already have a job at this time. If both employers confirm you, only one can stay." The server settles a real clash at acceptance (SEEKER_UNAVAILABLE). Without a loaded list there is no warning.
- **Send.** The button shows the loading ring in place (same width). One request id is made when the sheet opens, so a retry cannot create two applications; the unique rule also protects. After 8 seconds "Taking longer than usual." shows under the button. On success the sheet shows the sent state and K05's bar and the K08 list update in place.
- **Already applied** (a second device or a retried request): treated as success, with the line "You already applied to this job." and the Pending state.
- **Failure.** Inline banner above the buttons with the input kept; the code table is in 2.19.8.
- **Withdraw.** From K05, K08 or K09. A small sheet: title "Withdraw your application?", body "You can apply again if there is still room.", buttons "Withdraw" (serious) and "Keep application". No reason is asked. On success a snackbar says "Application withdrawn." and the card moves to Closed with "You withdrew." There is no penalty and no event. A standby worker sees "Leave standby?" instead (2.19.6).

#### 2.19.4 K08 My Jobs

```
K08 (loaded)
+--------------------------------+
| My Jobs                         |
| (Confirmed 1)(Pending 2)        |
| (Standby 1)(Closed)             |
|--------------------------------|
| +----------------------------+ |
| | [icon] Tea stall helper    | |
| | Rs 600 per day             | |
| | Tomorrow 9 AM to 3 PM      | |
|(  - - - - - - - - - - - - - -  )|  <- notch
| | [check Confirmed]          | |
| | Tap to tell the employer   | |
| | you are coming.            | |
| | [   Yes, I'm coming   ]    | |
| +----------------------------+ |
| | Wedding waiter             | |
| |(  - - - - - - - - - - - - )| |
| | [clock Pending] Applied    | |
| | 2 hours ago. [Withdraw]    | |
| +----------------------------+ |
| Jobs  MyJobs  Alerts  Me        |
+--------------------------------+
```

- **Cards.** The built `JobCard` silhouette with the ticket notch (DS 5.3): the top part is the job (icon, title, pay, day and time, place line as in the feed), the lower part, the stub under the notch, carries the status pill, one line and at most one button. The status is never the only thing on the top part, so a card reads the same at 200 percent. The whole card is one button that opens K09 (for Pending too: K09 shows the application).
- **Chips (one row, scrolls sideways).** Confirmed, Pending, Standby, Closed, each with a count in words ("Confirmed 1"). One choice at a time. The screen opens on the first chip that has cards in this order: Confirmed, Pending, Standby, Closed. A "Done" chip appears with slice 5a (nothing can be completed before it; question S4-Q28).
- **Order.** Confirmed: soonest start first, today on top. Pending: newest application first. Standby: soonest start first. Closed: most recent change first, 20 per page, paged like the feed.
- **Card by state (stub text).**

| State | Pill | Stub line | Button on the card |
|---|---|---|---|
| Pending | Pending | "Applied {time}." If the job is now full: "All places are taken now. You may be added as a backup." | "Withdraw" (secondary) |
| Confirmed, not said yes | Confirmed | "Tap to tell the employer you are coming." | **"Yes, I'm coming"** (primary, full width) |
| Confirmed, said yes | Confirmed | "You told the employer you are coming." | none |
| Confirmed, moved up from standby | Confirmed | "A place opened and you moved up." plus the lines above | as above |
| Standby | Standby #{n} | "You are first in line." or "You are number {n} in line. If a place opens, you move up." | "Leave standby" (text button) |
| Standby, put back by the employer (flag from S5b, fixture only in S4) | Standby #{n} | "The employer is covering this spot. You are on standby." | "Leave standby" |
| Closed, not selected | Closed | "Not selected." | none |
| Closed, withdrew | Closed | "You withdrew." | none |
| Closed, left standby | Closed | "You left standby." | none |
| Closed, I cancelled | Closed | "You cancelled this booking." | none |
| Closed, removed by the employer | Closed | "The employer removed you from this job. This does not affect your reliability." | none |
| Closed, job cancelled | Closed | "This job was cancelled." | none |
| Closed, job ended while Pending or Standby | Closed | "Job ended." | none |

- **W07.** If a refresh shows a Standby card became Confirmed while the screen is open, the Standby pill morphs to Confirmed once and the stub shows "A place opened and you moved up." There is no K17 sheet in S4 (it arrives with push in S5b); the card carries the line until the worker taps "Yes, I'm coming" or opens K09.
- **States.**

| State | What the worker sees |
|---|---|
| Loading, first time | Three skeleton cards in the card shape and the chip row; no blocking spinner; after 8 seconds "Taking longer than usual." with "Retry" |
| Loaded, nothing at all | Empty state with W11: "No jobs yet", "Jobs you apply for show here.", button "Find jobs" (goes to the Jobs tab) |
| Empty chip | "Nothing in {chip} right now." no button |
| Error, no cache | Full state: circle-alert, "We could not load your jobs", "Try again.", "Retry" |
| Error, with the saved list | Banner "We could not refresh. Your list is still here." with "Retry" |
| Offline, with the saved list | Info banner "Saved list from {time}. You are offline." Buttons that write say "No internet" when tapped |
| Offline, no saved list | wifi-off, "No internet", "Connect to see your jobs." |
| Updated while open | The changed card shows the neutral dot and word "Updated" until the worker opens it |
| 200 percent text | Chips scroll sideways; the stub text wraps; "Yes, I'm coming" stays one full-width 56 dp button; the pill sits above the line; nothing clips |

- **Saved list.** The last list is kept on the phone for up to 24 hours and cleared at log out and when the account changes. It holds status words, job fields as in the feed, and no phone, no address text, no landmark and no real name (question S4-Q27).
- **A K08 card for a job that is gone** (held or removed after the application) is not hidden; the worker keeps their own history. A held job shows its card as is, with no reason, and any contact buttons disappear (2.19.5).

#### 2.19.5 K09 Booking: status, "Yes, I'm coming", address, contact card

K09 is the full page of one application. It is the only place with the address, the employer's real name, the contact card and "Cancel my booking". The list card stays short on purpose (a cancel on the list is too easy to hit at 200 percent text; question S4-Q9).

```
K09 Confirmed (W04 on the first view)
+--------------------------------+
| <  My booking                   |
|================================|  <- 8 dp lime ticket bar (DS 5.21)
| You are confirmed!              |
| Tea stall helper                |
| Rs 600 per day                  |
| Tomorrow 9 AM to 3 PM           |
|(  - - - - - - - - - - - - - -  )|
| Employer                        |
| Hotel Anand (name, real name   |
|  for a household)               |
| Address                         |
| Main Road, Thirunakkara         |
| Near the bus stand              |
| [Directions]                    |
| ===== kasavu line =====         |
| [ Yes, I'm coming ]             |
|  Tap to tell the employer you   |
|  are coming. Some employers see |
|  your number only after you tap.|
| Contact                         |
| [Call Hotel Anand][WhatsApp]    |
| You can call until Mon 9 PM.    |
| Use this number only for this   |
| job.                            |
| [ Cancel my booking ]           |
| Pay is settled directly with    |
| the employer, outside the app.  |
+--------------------------------+
```

- **Header block** by state. Confirmed: lime ticket bar, "You are confirmed!" (once, W04 stamp on the first view of this application only), status pill, then job fields. Pending: plain card, pill, "Applied {time}. Waiting for the employer.", "Withdraw application". Standby: dashed pill, queue line, "Contact opens if a place opens for you.", "Leave standby". Closed: pill and the neutral line from 2.19.4, the job fields, nothing else (no address, no contact).
- **"Yes, I'm coming".** One tap, no confirm, no undo (SPEC 6.2). The button is the primary action while it is available. The loading ring shows in place. On success: the button is replaced by the line "You told the employer you are coming." with a check and the time, and W05 plays once. A second tap, or a second device, is a no-op that shows the same result. It is offered to workers of trusted and new employers alike, and the words never say which kind the employer is. If the booking was cancelled, removed or closed meanwhile, the call fails with a state error and the screen refreshes into the Closed state with the neutral line, no alarm.
- **Employer details (Confirmed).** The employer's real name for a household (the label until now said "Home in {area}"), the business name for a business. Both come only from the Confirmed response.
- **Address.** The exact address text and the landmark from `get_job_location`, shown to a Confirmed worker from acceptance until the job end plus 6 hours (SPEC 6.3 A; question S4-Q13). "Directions" opens the maps app at the exact point. After the window the block reads "Address hidden." and a private job returns to the circle. A held job hides the block.
- **Contact card.** Buttons "Call {name}" and "WhatsApp {name}" (48 dp pills, icon and word, DS 5.15; no Copy button in S4). They show only when the server says contact is open. Below them: "You can call until {day time}." (the job end plus 48 hours) and "Use this number only for this job." in the info style. Tapping a button fetches the number (loading ring on that button), opens the phone app or WhatsApp, and discards the number.

| Contact card state | What shows |
|---|---|
| Open | Buttons, deadline line, "Use this number only for this job." |
| Loading the number (after a tap) | Ring on the tapped button, the other button stays enabled |
| Phone app cannot open | A small sheet: "We could not open the phone app. The number is {number}." with "Copy number" and "Close". This is the only place a number is ever written out |
| Contact denied at fetch (window closed, cancelled, held) | Inline line "Contact is not available now." and the card refreshes; no reason |
| Contact closed (past the job end plus 48 hours) | "Contact closed. Phone numbers are shared only until 48 hours after the job." No buttons |
| Not allowed (Pending, Standby, Closed) | No contact section at all |
| Offline at tap | "No internet. Connect and try again." under the buttons |
| Slow (8 s) | "Taking longer than usual." with "Retry" under the buttons |
| Held job | "Contact is not available right now." No buttons, no reason |

- **K09 states.** Loading: the job fields from the list card at once, skeleton for the address and contact. Offline: the job fields and the status stay, the address and contact show "Connect to see the address and contact details." with "Retry". Error: "We could not load this booking. Try again." Application not found: the S3 unavailable screen. A cached copy of the address or a number never exists.
- **200 percent.** The buttons stack, each full width; the contact deadline line wraps; the sticky actions never cover the address.

#### 2.19.6 K13 Cancel my booking, and leaving standby

```
K13 (bottom sheet, from K09)
+--------------------------------+
| Cancel your booking?           X|
| Tea stall helper                |
| Tomorrow 9 AM                   |
| [!] More than 24 hours away.    |
|     This is an early cancel.    |
|     Your reliability drops a    |
|     little.                     |
|   - or -                        |
| [!] Less than 24 hours away.    |
|     This is a late cancel. Your |
|     reliability drops more. The |
|     employer may not find       |
|     someone in time.            |
| Cancel before Sat 9 AM to count |
| as early.                       |
| [i] Your first cancel in any 30 |
|     days does not count against |
|     you.   (or "This is that    |
|     cancel.")                   |
| Why are you cancelling?         |
| ( ) Medical or family emergency |
| ( ) I feel unsafe               |
| ( ) Transport problem           |
| ( ) Got another job             |
| ( ) Other                       |
| [   Keep my booking   ]         |
| [   Cancel booking    ] (serious)|
+--------------------------------+
```

- **What the server gives the sheet** (a read before the sheet opens, so the words are never guessed): the kind (early or late), the deadline for early, and whether this cancel would be excused. If the read fails the sheet shows the plain warning "If you cancel less than 24 hours before the start, it counts as a late cancel." and still works.
- The warning switches by the server's kind. Exactly 24 hours is early. The deadline line is a plain sentence, never a ticking clock (DS 5.20, BRAND rule 10).
- The excused line has two forms: the general "Your first cancel in any 30 days does not count against you." and, when the server says this one is excused, "This is your first cancel in 30 days. It will not count against you."
- A reason is required (one tap). "Medical or family emergency" and "I feel unsafe" add one line when chosen: "We will review this." They are flagged for the founder. There is no Report link in S4 (slice 7).
- The sheet is not dismissable by scrim tap; Close, system back and "Keep my booking" work. The write in flight blocks dismissal.
- **After confirm.** The sheet closes on K09 in its Closed state, with one snackbar:
  - excused: "Booking cancelled. The employer has been told. This cancel did not affect your reliability."
  - early, counted: "Booking cancelled. The employer has been told. Your reliability drops a little."
  - late, counted: "Booking cancelled. The employer has been told. Your reliability will drop. Attend jobs to build it back."
  - emergency reason: "Booking cancelled. The employer has been told. We will review this."
  Contact and address close at once (K09 shows none). The reliability effect itself is built in slice 6; in S4 the wording is shown and the event is recorded (S4-Q16).
- **Re-apply.** After a cancel the job, if still listed, shows Apply again on K05 (S4 AC). The earlier cancel stays recorded.
- **Leave standby.** A sheet "Leave standby?" with "You will leave the waiting list. This does not affect your reliability." and buttons "Leave standby" and "Stay on standby". After: "You left standby." in Closed.
- **Errors in K13.** No internet: inline "No internet. Your booking is not cancelled. Connect and try again." Already cancelled or removed: "This booking is already closed." and the screen refreshes. Anything else: the shared server-error line. The input is kept.

#### 2.19.7 The employer side

**E02 My Posts and E07, what changes.** The cards now show real counts: "Confirmed {n} of {total}" and "{n} waiting" (pending applicants; zero is not shown). A card with waiting applicants carries the word "Waiting" in text, not only a number. Order and chips as in 2.9.7. E07 gains, under the counts line:
- a primary button **"See applicants"** with the pending count ("See applicants, 3 waiting"); with no applicants the button reads "See applicants" and opens the empty list;
- when the job is Under review the button is not shown (nobody can apply to a held job);
- "Cancel job" stays as built, only while nobody is confirmed and no backup exists. With waiting applicants the sheet adds the line "{count} people have applied. They will see that the job was cancelled." Pending applicants then show the Closed line "This job was cancelled." (S4-Q33). With a confirmed worker the text "To cancel this job, contact support." stays until slice 5a.

```
E08 Applicants (Hiring space; blue accent)
+--------------------------------+
| < Wedding waiter                |
| Sat 23 Nov, 4 PM to 10 PM       |
| Confirmed 2 of 3. Backups 1 of 1|
| (Pending 4)(Confirmed 2)        |
| (Backups 1)(Closed 1)           |
|--------------------------------|
| Pending                         |
| +-+------------------------+    |
| |A| Arun K.      [New]     |    |
| | | *4.8 (6)               |    |
| | | I have a bike          |    |
| | | Applied 2 hours ago    |    |
| | | [lock] Number opens    |    |
| | | after you accept and   |    |
| | | they say they are      |    |
| | | coming.                |    |
| | | [   Accept   ]         |    |
| | | [   Reject   ]         |    |
| +-+------------------------+    |
+--------------------------------+
```

**E08 header and chips.** Title is the job title with its date. Under it the counts line ("Confirmed 2 of 3. Backups 1 of 1.") and, when all confirmed places are taken and backups remain, "All places are taken. Backups are open." Chips: Pending, Confirmed, Backups, Closed, each with a count in words. It opens on Pending if there are any, else Confirmed. Order in Pending is oldest application first (the fairest rule; there is nothing else to sort by in S4, since every worker is "New"; question S4-Q23).

**Pending applicant card** (the built `ApplicantCard`: no notch, avatar column, 4 dp edge bar, DS 5.4):
1. Initial in the sage circle, "Arun K." (title3), the "New" or "Low reliability" pill.
2. Rating "4.8 (6)" or nothing (the "New" pill carries it), "{n} jobs done" only when n is 1 or more.
3. The ticked phrases, one per line, as plain text (no quotes).
4. "Applied {time}."
5. The lock row, by the employer's own level: a new employer reads "Number opens after you accept and they say they are coming."; a trusted employer reads "Number opens when you accept." The words "new", "trusted" and "verified" are never used (question S4-Q31).
6. **Accept** (primary, blue) and **Reject** (secondary), stacked, full width (as built). The card is one group for a screen reader; there is no E09 profile page in S4, because the card already shows everything an employer may see.

**Accept** (the server decides and is race-safe):
| Situation | Accept button | Result |
|---|---|---|
| Confirmed places left | "Accept" | The worker becomes Confirmed |
| Confirmed places full, backup places left | "Accept as backup" and, under it, one line "All places are taken. This worker becomes a backup." | The worker becomes a backup, ordered by acceptance time |
| Everything full | Disabled, reason "Spots and backups are full." under the buttons | Nothing; "Reject" still works |
| Another employer device took the last place | Tap succeeds on screen, server refuses | Banner "Places changed while you were deciding. We updated the list." and the card returns to Pending |

- **Undo (DS 5.12, 5.4).** Accept and Reject do not call at once: the card shows "Accepting Arun K." or "Rejecting Arun K.", the snackbar says "Sending in 5 seconds." with "Undo", and the lime line drains. After 5 seconds the call is sent. If the employer leaves the screen or sends the app to the background inside the 5 seconds, the call is sent at once (it is not dropped). An app that is killed in that window loses the decision (SPEC risk accepted, S4-Q22). While a decision is waiting, its place counts against the remaining places on screen, so a second tap cannot ask for a place that does not exist.
- **After Accept.** The snackbar reads, by the result and the employer's level: "Arun K. is confirmed. You see their number after they say they are coming." (new), "Arun K. is confirmed. You can call them now." (trusted), "Arun K. is a backup. If a confirmed worker cancels, they take the place." (backup). The card moves to its chip.
- **After Reject.** "Arun K. was not selected." No reason is asked, and the worker is told only "Not selected." Reject is final for that job (S4-Q7).
- Other pending applicants stay Pending until rejected or the job ends. There is no sheet about the rest.

**Confirmed card.**
```
+-+------------------------------+
|A| Arun K.   [Confirmed]        |
| | [hourglass lock Waiting]     |
| | Waiting for Arun to confirm. |
| | You see their number after   |
| | they say they are coming.    |
| | [ Remove from job ]          |
+-+------------------------------+

after the worker says yes (or for a trusted employer from acceptance)
|A| Arun K.   [Confirmed] Said yes|
| | [Call Arun]  [WhatsApp Arun] |
| | You can call until Mon 9 PM. |
| | Use this number only for     |
| | this job.                    |
| | [ Remove from job ]          |
```
- New employer, worker has not tapped Yes: the notched "Waiting" pill and **"Waiting for {first} to confirm."**, a lock line, no Call or WhatsApp, no number anywhere (E18). There is no "Remind" button in S4 (a reminder needs push, slice 5b).
- After the tap: a "Said yes" mark (check and word) with the W05 unlock in blue, then the contact buttons. This appears on the employer's next refresh, never with a sound.
- Trusted employer: contact buttons from acceptance. "Said yes" shows when the worker taps; with no tap there is no "No reply" flag in S4 (that flag is the S5b prompt).
- Employer contact states are exactly the table in 2.19.5 (open, loading, cannot open the phone app, denied, closed, held, offline, slow). A held job shows "Under review" and no buttons.
- **Swap in backup.** The button "Swap in {backup name}" exists in the card only when the server marks the worker "unconfirmed" and a backup exists. The S5b prompt sets that mark, so in S4 it never shows on real data and is tested with a fake flag. Confirm sheet: "Swap in {backup name}?", body "{name} moves to standby. No cost to you and no effect on their reliability. {backup name} takes the place.", buttons "Swap" and "Keep {name}". Not offered with no backup.

**Backups chip.** Header text, always shown on this chip: "Backups wait in order. If a confirmed worker cancels, the first backup takes the place. Backups cannot see your phone number." Each card: "Backup #{n}" (dashed pill), name, the phrases, "Contact opens if a place opens." No actions in S4 (S4-Q21). A first-time line on E08 for jobs that have backup places: "Backups are on for this job. How backups work" opening a short sheet with the same text and "Got it". Turning backups off is on the post form (S2), not here.

**Closed chip (employer).** Neutral rows without actions: "Arun K., not selected", "Anu M., cancelled" (a worker who cancelled; no early or late word, no reason), "Ravi S., you removed them". A removed or cancelled worker's contact is gone (the compensation exception B arrives in S5a). When a confirmed worker cancels, E02, E07 and E08 show the new count, "Anu M. cancelled." on the Closed chip and, if a backup took the place, "{backup first} moved up." as an "Updated" line on the Confirmed chip; with no backup the job reopens (the Open pill).

**E14 Remove a confirmed worker (un-accept).**
```
E14 (bottom sheet, from "Remove from job")
+--------------------------------+
| Remove Arun K. from this job?  X|
| [tier text: see table]          |
| Why?                            |
| ( ) Not responding              |
| ( ) Found someone else          |
| ( ) Worker asked to cancel      |
| ( ) Job details changed         |
| ( ) Emergency                   |
| ( ) Other                       |
| Arun will be told. They are not |
| blamed and their reliability is |
| not affected.                   |
| Divya P. moves up to take the   |
| place. (or: No backup waits...) |
| [   Keep Arun K.   ]            |
| [   Remove  ] (serious)         |
+--------------------------------+
```
The tier is computed on the server from the start time, as the sheet opens, and again if the sheet stays open past a line (the text updates and a short line says "This changed because time passed."). Boundaries: exactly 24 hours is tier 0, exactly 8 hours is tier 1, exactly 2 hours is tier 2.

| Tier | Time to start | What the employer reads in the sheet | Button |
|---|---|---|---|
| 0 | 24 hours or more | "Free to remove. Arun K. will be told. No cost to you." | "Remove Arun K." |
| 1 | 8 to under 24 hours | "This is under 24 hours before the start. It is recorded on your profile. You do not pay Arun K." | "Remove Arun K." |
| 2 | 2 to under 8 hours | "This is under 8 hours before the start. It is recorded on your profile. You may owe Arun K. Rs {amount}, a quarter of the pay, up to Rs {cap}. You pay them directly. You cannot post new jobs until they say they received it." | "Remove and owe Rs {amount}" |
| 3 | under 2 hours | Same as tier 2, with "half of the pay, up to Rs {cap}" | "Remove and owe Rs {amount}" |

- **S4 reality.** Tiers 0 and 1 are live. Tiers 2 and 3 are built but switched off by a config flag until slice 5a (it adds the money record, the posting block, the contact exception and the rescue push). While the flag is off, the sheet for a tier 2 or 3 worker shows instead: "It is too close to the start to remove Arun K. here. Contact support." with only "Close", and nothing is recorded (question S4-Q17). The flag is the only change in S5a for this sheet; the wording above is final.
- **Reasons.** A reason is required. They are stored as codes and never shown to the worker, who only reads "The employer removed you from this job. This does not affect your reliability." "Emergency" adds "We will review this. You may not have to pay." (live with the tiers in S5a).
- **After confirm.** Snackbar "Arun K. removed. Divya P. moved up." or "Arun K. removed. The place is open again." The Confirmed count drops, Arun K. moves to Closed, the backup becomes a Confirmed card (Waiting or contact by the same rules) and the worker's contact ends at once.
- **Errors.** Time passed and the tier changed: the sheet reloads with the new text and the button is not sent. Already cancelled by the worker: "Arun K. already cancelled." The job started: "This job has started. You cannot remove workers now."

#### 2.19.8 Errors, codes and offline (all plain; no delight)

The app branches on codes, never on text. Code names marked "proposed" are for the Backend Architect to confirm; a code the app does not know shows the shared "Something went wrong on our side." line.

| Where | Code or case | What the user sees |
|---|---|---|
| Apply | No internet | Inline in the sheet: "No internet. Your application was not sent. Connect and try again." |
| Apply | `ALREADY_APPLIED` (proposed) | Treated as success with "You already applied to this job." |
| Apply | `JOB_NOT_FOUND`, own job, blocked | The sheet closes and the S3 unavailable screen shows |
| Apply | Job just filled, no backup places (`JOB_FULL`, proposed) | Banner "This job just filled up." and "Back to jobs" |
| Apply | Start passed or inside the cut-off (`APPLICATIONS_CLOSED`, proposed) | Banner "Applications for this job are closed." |
| Apply | `SEEKER_PROFILE_REQUIRED` | The one-time setup sheet S21 |
| Apply | Restricted or paused (slice 6 hook) | The sheet from section 5 when S6 exists; nothing in S4 |
| Apply | 401 | The slice 1 session-ended path |
| Apply | Server error | Banner "Something went wrong on our side. Your application was not sent. Try again." Input kept |
| Withdraw, Leave standby | State changed | Banner "This application has already changed." and the card refreshes |
| Yes, I'm coming | No internet | On the card: "No internet. Not sent. Connect and try again." |
| Yes, I'm coming | State changed (cancelled, removed, closed) | The screen refreshes into the Closed state with its neutral line |
| Cancel booking | See 2.19.6 | |
| Accept | Full (`JOB_FULL` or capacity code) | "Places changed while you were deciding. We updated the list." |
| Accept | `SEEKER_UNAVAILABLE` | "Arun K. cannot take this job right now. Choose someone else." The card stays Pending |
| Accept | Held, removed or started job | "You cannot accept for this job now." and the screen refreshes |
| Accept, Reject | The worker withdrew | "This application is no longer there." and the card leaves the list |
| Accept, Reject | No internet | Banner "No internet. Your choice was not sent. Connect and try again." The card returns to Pending |
| Remove | See 2.19.7 | |
| Contact fetch | See the 2.19.5 table | |
| Applicant or booking list | First load fails | Full state as in the other lists, with "Retry" |
| Any | Raw server text, table names, ids | Never on screen. Crash and error reports carry the code only, never a name, a note, a number or a time |

**Offline summary.** Reads work only from the saved My Jobs list (24 hours, no phone, no address). E02, E07 and E08 show "No internet. Connect to see your applicants." with "Retry" when nothing is loaded; applicant names are not kept on the phone. Every write refuses with its inline line and keeps the screen.

#### 2.19.9 Hooks for later slices

- **Slice 5a.** Tiers 2 and 3 of E14 switch on; the "Owed" and "Received" screens, the compensation exception and the posting block arrive; "Cancel job" with confirmed workers; the "Done" chip; "Rate" and "I was paid".
- **Slice 5b.** Push and the in-app Alerts rows; K16 "Still coming?", K17 sheet, the "Swap in backup" flag, the Remind button, same-day rescue. S4 builds the screens that those events open (K09, E08) and the neutral "Updated" mark that polling uses.
- **Slice 6.** Reliability words for restricted and paused workers on Apply, the rating shown on applicant cards and "{n} jobs done".
- **Slice 7.** Report on K05, K09 and the applicant card, block, and the safety tips link. Until they exist no S4 build goes to real users (D26).
- **G30.** The "Verified" tag stays off in S4. If the founder turns it on at the finish gate, it goes in the employer block of K05 only, and the wording above does not change.

#### 2.19.10 Accessibility (slice 4)

- **K05 bar.** The line above the button and the button read as one group: "Applied. Waiting for the employer. Withdraw application, button." A dimmed Apply reads "Apply, dimmed. Applications for this job are closed."
- **K06.** Announced "Apply for {title}". Focus starts on the title and returns to the Apply button on close. The three phrases are toggle buttons that read "I have a bike, not selected". The clash line is a live region. The sent state moves focus to "Application sent".
- **K08.** Chips read their state and count ("Confirmed, 1, selected"). Each card is one stop: title, pay and type, when, place, status word, stub line, then its button as its own action ("Yes, I'm coming, tells the employer you will be there"). After a refresh that changes cards, one polite announcement: "My jobs updated." and, for a status change, "{title} is now confirmed." The "Updated" dot also has the word.
- **K09.** Focus order: back, status, title, pay and time, employer, address, Directions, Yes button, contact buttons, deadline line, Cancel, pay note. Buttons are labelled "Call Hotel Anand", "WhatsApp Hotel Anand". The W04 stamp is announced once as "Confirmed". The locked line reads "Locked. Address after you are confirmed." in the states where it shows.
- **K13 and E14.** Sheets announce their title; the tier or kind text is read before the choices; the choices are one radio group named "Why are you cancelling" or "Why are you removing"; the serious button is last. The deadline sentence is read in full.
- **E08.** Chips read their state and count. Each applicant card is one group in this order: name, "New" or "Low reliability", rating ("rating 4.8, 6 ratings") or none, jobs done, phrases, applied time, lock line, Accept, Reject. Nothing in it ever includes a number, an id or an area. The undo snackbar is a live region ("Accepting Arun K. Sending in 5 seconds. Undo."); the drained line is visual only, and under reduce-motion it is static. A change after a refresh is announced once: "Applicants updated."
- **Status is never colour alone.** Every pill has its icon and word; the notched Waiting pill, the dashed Standby and the plain Closed differ in shape too (DS 5.5).
- **200 percent.** All sheets scroll with their buttons pinned; buttons wrap to two lines or stack full width; the pill and the stub line stack; the chip rows still scroll sideways; nothing is clipped, nothing scrolls sideways except chip rows. Touch targets are 48 dp or more.
- **Motion.** Reduce-motion turns off W03, W04, W05, W07, the undo line and the skeleton pulse. The lock icon still swaps for the check.
- **Cache and tree search.** A tree search of K08, K09, E07 and E08 finds no phone number, no area for an applicant, no id and no coordinate.

#### 2.19.11 State list for widget tests (slice 4)

K05 bar
1. Every row of the 2.19.2 table: Apply, Apply as backup, Pending (with Withdraw), Confirmed, Standby, Not selected, withdrew then Apply again, closed inside 30 minutes, started, cancelled, no longer available. The sheet and bar keep their size between states.
2. A dimmed Apply does nothing when tapped and reads its reason.

K06 and withdraw
3. Sheet content for open and for backup jobs; the first-time pay line shows once; the time clash line only when a loaded Confirmed booking overlaps; Send stays enabled with a clash.
4. Send sends one request with one request id even when tapped twice; success shows the sent state and updates K05 and K08; no free text field exists.
5. Failures: no internet (input kept), `ALREADY_APPLIED` as success, unavailable (sheet closes, unavailable screen), full, closed, profile required (S21), 401, server error, slow after 8 seconds.
6. Withdraw sheet: confirm moves the card to Closed "You withdrew."; failure keeps the card; re-apply works.

K08
7. Chips with counts, opening chip rule, order inside each chip, paging of Closed.
8. Each row of the 2.19.4 stub table renders with its pill, line and button; no phone, address, landmark or real name in the tree.
9. States: loading, empty (W11 and "Find jobs"), empty chip, error without cache, error with the saved list, offline with and without a saved list, "Updated" dot, a refresh that changes a status, W07 morph (and its absence under reduce-motion).
10. The saved list is dropped at 24 hours and at log out and when the user changes; it holds no number or address.
11. Space switch: another account or space shows none of the previous list.

K09 and Yes
12. Confirmed before and after Yes: the button, the line, W05; a second tap is a no-op; a state error refreshes into Closed.
13. Address block: shown with the window, "Address hidden." after, absent in Pending, Standby, Closed and when held.
14. Contact card: every row of the 2.19.5 table. A tap fetches once, opens the launcher, and nothing keeps the number; the fallback sheet shows the number only when launching fails; nothing in the tree before the tap contains a digit string.
15. Backup promoted to Confirmed shows the Yes button and Cancel; a Standby shows neither.
16. A held job hides contact and address for the worker with no reason shown.

K13 and standby
17. Early and late text from the server kind; the deadline line; the excused line in both forms; read failure falls back to the plain warning.
18. Reason is required; the two flagged reasons add "We will review this."; the sheet is not dismissable by scrim; after confirm each snackbar variant shows and contact closes.
19. Leave standby sheet and result; errors keep the sheet.

Employer
20. E02 and E07: counts and "waiting"; "See applicants" with and without applicants; absent for a held post; Cancel job with waiting applicants adds its line.
21. E08: header and counts, chip counts, opening chip, order (oldest first), empty state with W10.
22. Applicant card: first name and initial, "New" or "Low reliability", rating or none, jobs done hidden at 0, phrases, applied time; the tree has no phone, photo, area, id, raw count or reliability number. A fixture that tries to add such a key is ignored.
23. Lock line by the employer's own level; the words "new", "trusted" and "verified" never appear.
24. Accept: confirmed, as backup, disabled when everything is full, losing a race, `SEEKER_UNAVAILABLE`, held or started job, a withdrawn worker, no internet. Undo works; leaving the screen or backgrounding sends at once; the pending decision counts against the places.
25. Reject: undo, result line, and the worker is gone from Pending.
26. Confirmed card for a new employer (Waiting, no buttons) and after Yes (Said yes, buttons); for a trusted employer (buttons at once); a Backup card has no contact; Closed rows; the number is never in the tree.
27. Swap in backup shows only with the flag and a backup, and never in a default build.
28. E14: tier 0, 1, 2, 3 text at 24h00m, 8h00m and 2h00m on a fake clock, one second either side; the tier text updates while the sheet is open; reason required; tiers 2 and 3 switched off show the "contact support" state; success lines with and without a backup; errors.
29. A worker's cancel shows on the employer's next refresh as "cancelled" with no kind and no reason, and a promoted backup appears on the Confirmed chip.

Cross-cutting
30. Polling: one call per 60 seconds while visible and in front; none offline, in the background or on another tab; an immediate refresh when the app returns.
31. Space and role rules: an own-job detail shows the unavailable screen; switching space closes an open sheet; no mock rows remain in Alerts, K08 or E08 (a test fails if `Applicant` or `AlertItem` placeholders are referenced from a screen).
32. Text scale 2.0 and 360 dp for every screen above: no clipping, no sideways scroll except chip rows, pinned buttons never cover content.
33. No hard-coded strings and no exclamation mark or "please" in any slice 4 string except the one "You are confirmed!" in section 18.

#### 2.19.12 Gaps and questions, each with a recommended default (the founder can approve them in one go, like D27)

A. Privacy and contents
- **S4-Q1** Employer sees a confirmed worker's full name after acceptance (2.10 and section 9) or only first name and initial (BACKLOG and the privacy rule). Default: first name and initial throughout S4; no full name is released.
- **S4-Q2** Show the applicant's area on the card (2.10 and DS 5.4 do; the BACKLOG list does not). Default: no. In a small pilot, name plus area identifies a person and does not help the hiring choice.
- **S4-Q3** "Reliability band": D17 allows only "New" and "Low reliability"; the BACKLOG says "band". Default: the two pills. "Completed count" shows as "{n} jobs done" and is hidden at 0 (always 0 until slice 5a).
- **S4-Q4** Application message. SPEC F11 says "optional short message"; the BACKLOG has no message AC and free text could carry a phone number. Default: three fixed phrases, no free text, stored as codes.
- **S4-Q27** Caching. Default: My Jobs is saved on the phone for 24 hours (no phone, address or real name); applicant lists, names, addresses and numbers are never saved to disk.

B. Apply
- **S4-Q5** Apply cut-off. BACKLOG: "start has passed". G31: the feed hides jobs under 30 minutes and "S4 uses the same rule". Default: Apply closes 30 minutes before the start (the config value), and the server enforces it with `APPLICATIONS_CLOSED`.
- **S4-Q6** Applying while already Confirmed on an overlapping job. Default: allowed with the warning line; the server refuses only at acceptance (SEEKER_UNAVAILABLE).
- **S4-Q7** After the employer rejects, may the worker apply again? The BACKLOG only allows it after a withdraw. Default: no; Reject is final and K05 says "Not selected for this job."
- **S4-Q8** Leave standby is in 2.12 but not in the BACKLOG ACs. Default: a standby worker can leave with no penalty, through the same RPC as Withdraw (the Backend Architect to confirm).

C. Worker booking
- **S4-Q9** Where the actions live. Default: the list card carries only the status and "Yes, I'm coming" or "Withdraw"/"Leave standby"; Cancel, address and contact are on K09 (2.8 put Cancel and contact buttons on the card, too easy to hit at 200 percent).
- **S4-Q10** The number is fetched on tap, never shown or stored; a fallback sheet writes it out once if the phone app cannot open. Default: yes. Each tap writes an audit row, and the employer reveal cap counts distinct workers per day, so repeated taps on one worker are one.
- **S4-Q11** Opening calls, WhatsApp and maps needs a new package, `url_launcher` (official, small), and Android `queries` entries. The app has none today. Default: approve it. Without it, the buttons become "Show number" and the fallback sheet.
- **S4-Q12** "You can call until {day time}" is shown from a server date (job end plus 48 hours). Default: yes.
- **S4-Q13** Address text and landmark window is the job end plus 6 hours for private jobs (SPEC 6.3 A). Default: the same window for business jobs too, so there is one rule on screen.
- **S4-Q14** "Yes, I'm coming" wording must be true for trusted and new employers. The SPEC and BACKLOG say the worker already sees the employer's contact at acceptance; only the worker's number waits for the tap. Default: the neutral line "Some employers see your number only after you tap." and no trust status shown to the worker.
- **S4-Q15** The cancel sheet needs a server read (kind, deadline, excused). Default: add it to the cancel RPC family; without it the plain warning shows.
- **S4-Q16** Reliability effects arrive in slice 6, but the cancel wording says "drops". Default: show the final wording now (S4 is for test devices only) and record the event.
- **S4-Q37** Cancel needs a reason? Default: one tap, required ("Other" exists). The two emergency reasons are flagged for the founder (viewed in SQL until S8).

D. Employer decisions
- **S4-Q17** Removing a worker under 8 hours before start has money effects that slice 5a builds; the BACKLOG says S4 only records the tier. Default: tiers 0 and 1 are live, tiers 2 and 3 are switched off by config in S4 with "Contact support", and 5a flips the flag. The sheet shows the final amount wording (the server returns the amount).
- **S4-Q18** Remove reasons. Default: Not responding, Found someone else, Worker asked to cancel, Job details changed, Emergency, Other (2.13 plus Emergency), stored as codes, never shown to the worker.
- **S4-Q19** Worker-side neutral line after removal. Default: "The employer removed you from this job. This does not affect your reliability."
- **S4-Q20** 2.12 shows the employer "cancelled (late)". Default: no kind and no reason, only "cancelled", to keep the reliability rules out of the employer's view.
- **S4-Q21** Employer actions on Backups (remove one) and turning Backups off after posting. Default: none in S4; Backups are set on the post form; editing is slice 5a.
- **S4-Q22** Accept and Reject keep the 5 second client undo (DS 5.12) with "send at once if the screen is left", and a kill in the 5 seconds loses the decision. Default: accept that.
- **S4-Q23** E08 order. 2.10 sorts by reliability label then time with a "Newest" toggle. Default: oldest application first and no toggle, because every worker is "New" in S4.
- **S4-Q31** Lock line on a pending card depends on the employer's own level (the app has it from `get_me`). Default: yes, with neutral words.
- **S4-Q33** An employer may cancel a job that has waiting applicants (cancel_job from S2). Default: allowed, with the extra line, and the applicants see "This job was cancelled."
- **S4-Q34** Employer "Remind" and "No reply" flag. Default: not built in S4 (slice 5b).

E. Updates and surfaces
- **S4-Q24** A promoted backup gets no K17 sheet in S4 (no push). Default: the card line "A place opened and you moved up." and W07 when seen live.
- **S4-Q25** Polling every 60 seconds in the foreground on K08, K09, E02, E07 and E08. Default: yes, config `apply.refresh_seconds`.
- **S4-Q26** Alerts tabs still hold mock rows. Default: remove them; both spaces show "No alerts yet." until slice 5b.
- **S4-Q28** My Jobs chips are Confirmed, Pending, Standby, Closed; "Done" arrives with 5a. Default: yes.
- **S4-Q29** Standby shows its queue number to the worker only. Default: yes ("You are number 2 in line"); it may change on refresh.
- **S4-Q30** A confirmed worker on a job the founder later holds sees "Contact is not available right now." with no reason. Default: yes.
- **S4-Q32** "Verified" tag (G30) stays off in S4. Default: off.
- **S4-Q35** The safety tips link and Report do not exist in S4. Default: omit both and keep slice 4 to founder test devices (D26).
- **S4-Q36** Own job opened by link: the S3 unavailable screen, no "this is your job" message. Default: yes (D19, no leak).

### 2.20 Slice 5a: employer lifecycle, edit, cancel with tiers, compensation, attendance and completion (E07, E10, E11, E12, E14, E15, E16, K08 Done, K09, K15, K18)

Built in slice S5a (section 14). It finishes what slice 4 left switched off: edit, full cancel, removal at tiers 2 and 3, the "Done" chip, the "Owed" screens and the re-confirm screen. Rules and proof come from BACKLOG Slice 5a (the acceptance list there wins), PRODUCT_SPEC 5.3, 5.8, 5.9, 6 and 10, ARCHITECTURE 4.4 to 4.8, and DECISIONS D6, D8, D9, D11, D13, D15, D17, D19, D26, D27 and D28. Strings are in section 19. Questions with defaults are in 2.20.15 and the contradictions found are in 2.20.16.

**In plain words (for the founder).**
- **Edit.** An employer can change a posted job until it starts. If workers are already confirmed, changing the date, time, pay or place asks each of them to say yes again within 12 hours (or before the start, if that comes first). A worker who says no, or does not answer, is released with no penalty and the next backup moves up. The employer cannot lower the pay or move the place more than 2 km once someone is confirmed.
- **Cancel.** The cancel sheet shows the cost before the button. 24 hours or more before the start: free. 8 to 24 hours: logged on the employer's profile, no money. Under 8 hours: the employer owes each confirmed worker a quarter of the day's pay, up to Rs 300. Under 2 hours: half, same cap. Removing one confirmed worker uses the same tiers (slice 4 switched this off, slice 5a switches it on).
- **Paying.** No money moves in the app. The employer pays the worker directly. The worker taps "I received it". The employer cannot post new jobs while any amount is unsettled, and the screen names the amount. The two can call each other until it is settled or 7 days pass. A genuine emergency goes to the founder for review and does not block posting meanwhile.
- **After the job.** From the end time the employer marks each confirmed worker "Came" or "No-show" and marks the job completed. Mistakes can be changed for 48 hours. If the employer does nothing, the job closes by itself 72 hours after the end, with nobody marked and no effect on anyone.
- **Worker side.** A worker sees a changed job and answers it, sees "Released, no penalty", sees "Owed, to be paid directly by employer" with "I received it", sees cancelled and removed jobs in plain words, and sees finished jobs under a "Done" chip.
- **Not in this slice.** Push messages and the Alerts list (slice 5b), the "Still coming?" prompt (5b), ratings, "I was paid" and the reliability effects (slice 6), report and block (slice 7). The same-day rescue appears only as one line on the worker's cancelled job; sending it is slice 5b.
- Slice 5a is still for founder test devices only (D26). A worker who is asked to re-confirm learns of it only by opening the app until push exists, so the 12 hour limit is harsh in real life (question S5a-Q32).

#### 2.20.0 Flow map and shared rules

```
EMPLOYER (Hiring space)
My Posts (E02) [attention strip: "You owe Rs 600" | "Wedding waiter needs attendance"]
  card -> E07 detail (actions depend on the job's moment, table 2.20.2)
    before start:  [See applicants] [Edit job -> E10 -> review sheet -> saved]
                   [Cancel job -> E11 tier sheet -> E15 if money is owed]
    E08 Confirmed card: [Remove from job -> E14, tiers 0 to 3 now live]
    after end:     [Mark who came -> E12 -> Mark job completed] ; 48 h to change
    72 h after end, nothing marked: closed by itself
  Post tab -> (money owed?) -> E16 "You cannot post right now" -> E15 | else E03

WORKER (Finding work space)
My Jobs (K08) [strip "Owed to you" (K15)] chips: Confirmed | Pending | Standby | Done | Closed
  Confirmed card "The employer changed this job" -> K18 -> Accept the changes | I cannot come
  Closed card: cancelled | removed | released after a change  -> K09 (closed view)
  Done card: present | not there | closed automatically       -> K09 (done view)
```

- **Same rules as 2.19.** The server decides every rule shown here (tier, amount, deadline, material edit, who is owed, auto-close). The app shows what comes back. The two client-side things are the Edit form floors that come from counts already on screen (workers confirmed, backups waiting), labelled as hints with the server as judge, and the "changed" tags in the Edit form, which only compare what the user typed with what was loaded.
- **Writes need a connection (3.5).** Edit, cancel, remove, re-confirm, "I paid", "I received it", mark attendance and complete are never queued. Offline, the control keeps its place and shows its inline reason. Errors needing action are inline banners (DS 5.12).
- **Never send a cost the user has not seen.** The cancel and remove buttons stay off until the server's cost read has loaded (2.20.5). If it fails the sheet shows "We could not load the cost of cancelling. Try again." with Retry and the button off.
- **No push in S5a.** Every event is written by the server, but nothing is delivered and the Alerts tabs stay "No alerts yet". Screens refresh on open, pull down, return to the app and every 60 seconds while in view (as 2.19.0). A changed card gets the neutral "Updated" dot and word. Because workers learn of a re-confirm only by opening the app, My Jobs shows a small dot on its tab and a line on the card while an answer is due (2.20.4).
- **Plain zone (WHIMSY 11).** Edit, cancel, removal, compensation, attendance and completion are no-delight zones. No illustration, no animation beyond the platform default and a 120 ms fade, no haptic, no sound, no stamp, no exclamation mark. The only motion is W12 pull to refresh and W13 skeletons already built. Buttons say exactly what happens; serious ones use the serious style (DS 5.1); numbers (hours, rupees, who, when) come before any explanation and are visible without scrolling at 130 percent text.
- **Tone.** What happened, what it means in hours or rupees, what you can do (WHIMSY 11.3). No blame for either side. Money language is concrete ("You owe Rs 200"), never legal.
- **Space rules (D19).** E07, E10 to E16 belong to the Hiring space and K08, K09, K15, K18 to the Finding work space. Switching space closes any open sheet and drops unsent input. A tree search never finds the other space's data. The two spaces never show contact details to each other.
- **Amounts.** Always "Rs 200" through MoneyText (DS 5.19), whole rupees. Owed amounts use the warning colour with the rupee icon and the word "Owed", never colour alone.
- **Times.** IST, 12-hour, "Sat 9 PM" for deadlines. A deadline is a sentence, never a ticking clock (DS 5.20). Every deadline date comes from the server.

#### 2.20.1 What each side may see, and what must never reach them

| Datum | Worker | Employer | Rule |
|---|---|---|---|
| Cancel tier, hours to start | Never. The worker reads "The employer cancelled this job." | Sees the tier text on their own cancel and remove sheets | The words "late", "tier" and hours are never shown to the worker about the employer |
| Reason the employer gave (cancel or removal) | Never | Own choice only | Stored as a code, founder only (as 2.19.1) |
| Emergency flag | One neutral line "We are checking this cancel." and no amount until upheld | "We will review this." | The worker never learns the reason, only that a check exists |
| Compensation amount | Own amount only, on K15 and K09 | Per worker and total, own jobs only | Never another worker's amount to a worker |
| Compensation status | Owed, employer says paid, received, closed automatically, under review | Owed, waiting for worker, received, closed automatically, under review | Status words only; no payment is verified (SPEC D3) |
| Employer cancel record | Only the pill "Cancels late" on the employer card of K05 when the band applies | Own band line on E15 and Me | Never a count, a date, a job name or a tier to workers |
| Attendance mark | Own mark only ("present", "not there") | Marks of own job's confirmed workers | Never a no-show count; never another worker's mark to a worker |
| What changed in an edit | Fields changed on a job they are booked on, old and new values for pay, day and time; the new address only, never the old address text | Own edit; the state of each worker's answer ("Waiting", "Accepted", "Released") | A released worker's reason (declined or no answer) is not shown to the employer |
| Worker phone / employer phone | Only behind the Call and WhatsApp buttons, only while the server says contact is open (window, or exception B for an owed pair) | Same, with the new-employer gate (a worker who never tapped "Yes, I'm coming" stays locked, also for an owed pair) | No number in any list, cache, label, log or `my_compensation` row; one audit row per tap |
| Rescue flag | A line saying jobs for that day show first (display only) | Never | Backups get none; a swap creates none |
| Who else was owed, who applied | Never | Own jobs only | As 2.19.1 |

Never in the screen, accessibility tree, cache, log, crash report or error text: any phone number outside the one-time fallback sheet, an id, a coordinate, the old address of a changed job, another worker's amount or mark, a cancel tier number, an employer incident count, a reliability number, or the words "new employer", "trusted" and "Verified". The compensation list is not kept on the phone's disk (names and amounts of other people); only My Jobs keeps its 24 hour saved list, with status words and no amounts of other people.

#### 2.20.2 E02 and E07: what the employer sees at each moment of a job

**E02 My Posts.** Chips stay Active, Filled, Past. New: an **attention strip** above the chips, shown only when needed, one row per item, at most two rows then "{count} more" (a tap opens the first of them): "You owe Rs 600. Posting is paused." (to E15) and "{title} needs attendance." (to E12). Cards gain pills: "Needs attendance" on an ended, uncompleted job (in Past), "Done" on a completed job, "Closed" with the line "Closed automatically." on an auto-closed job, "Cancelled" as before, and a line "You owe Rs {amount}" on a cancelled job that left money owed. Order in Past: most recent first, with "Needs attendance" jobs on top.

**E07 buttons by the job's moment** (the server states the moment; the app never compares clocks):

| Moment | Banner or line | Buttons |
|---|---|---|
| Under review (held) | "Under review. Workers cannot see this job yet." | Cancel post (no workers). No Edit (SPEC F30; question S5a-Q7) |
| Open or filled, before start, nobody confirmed | Counts line | See applicants; **Edit job**; Cancel job (light sheet, 2.20.5) |
| Open or filled, before start, someone confirmed | Counts line; the re-confirm banner while answers are due (2.20.4) | See applicants; **Edit job**; **Cancel job** (tier sheet). The S4 line "To cancel this job, contact support." is gone |
| Started, not ended | "This job has started." | See applicants only (Confirmed list with contact). No Edit, no Cancel |
| Ended, not completed | "Needs attendance. The job has ended. Mark who came by {when}. After that it closes by itself and nobody is marked." | **Mark who came** (E12) |
| Completed (marked) | "Done" pill; "You can change attendance until {when}." while the window is open; "Attendance is closed." after | See attendance (E12, with Change while open) |
| Closed automatically | "Closed automatically. Attendance was not marked." | See applicants (read only). No marking |
| Cancelled by the employer | "Cancelled" pill; "You owe Rs {total}. See who is owed." when money is owed | See who is owed (E15) |
| Ended with nobody confirmed | The existing "This job has ended" line | none |

Edit and Cancel are two buttons of equal weight under the counts line, Edit first; Cancel uses the serious style. At 200 percent they stack full width.

#### 2.20.3 E10 Edit job

E10 is the E03 form in edit mode (same fields, steppers, time sheet, E19 pin picker). There is no preview screen and no draft saved on the phone. Leaving with unsaved changes asks "Discard your changes?".

```
E10 (loaded, one change made)
+--------------------------------+
| <  Edit job                    |
| Wedding waiter                 |
| Pay                  [Changed] |
| [ Rs 700 ] per day             |
| You can raise the pay. You     |
| cannot lower it because workers|
| are confirmed.                 |
| Day and time                   |
| [ Sat 23 Nov ] [4 PM] to [10 PM]|
| Place   [lock]                 |
| ...                            |
| Workers needed  [-] 3 [+]      |
| You cannot go below 2. That    |
| many workers are confirmed.    |
|--------------------------------|
| [   Review changes   ] (pinned)|
+--------------------------------+
```

- **What can change.** Title, description, requirements, pay amount, day and times, place (pin and landmark), Workers needed, Backups. **Locked:** category and pay type once anyone has applied, shown with a lock and "Locked because workers have applied. To change it, cancel the job and post again." (question S5a-Q6). A job under review cannot be edited at all (S5a-Q7).
- **Floors, from counts on screen.** Workers needed cannot go below the confirmed count; Backups cannot go below the backups waiting. The stepper shows why a button is off, as 2.9.8. The server has the last word (`INVALID_COUNTS`).
- **Pay.** With a confirmed or backup worker the amount field cannot go below its loaded value; the hint reads "You can raise the pay." A lower value is refused by the server with `PAY_REDUCTION_BLOCKED` (proposed). The soft pay-floor and high-pay prompts of 2.9.1 still apply to the new amount.
- **Place.** With a confirmed worker, the pin picker shows the old pin and the line "You can move the place up to {km} km." The server refuses a longer move with `LOCATION_MOVE_BLOCKED` (proposed). The pilot-area rule still applies.
- **Time.** The lead time and 60 day horizon of posting apply to the new start (`START_OUT_OF_RANGE`). With someone confirmed and under 24 hours to the start, day and time fields are locked: "Date and time cannot change within 24 hours of the start." (question S5a-Q2). Other fields stay open.
- **Text.** Title, description, requirements and the landmark are screened again exactly as in posting. A blocked text returns the `POLICY` style result: "This text cannot be published. Change it and try again." without naming the rule.
- **"Changed" tag.** A field whose value differs from the loaded one shows the dot and the word "Changed". Review changes is off until something changed ("Nothing changed yet.").
- **Review sheet** (opens on Review changes; one server read, `get_edit_preview`, proposed; if it does not exist the app marks day, time, pay and place as material from the BACKLOG list and the server result wins):

```
+--------------------------------+
| Save these changes?           X|
| Pay        Rs 600 -> Rs 700    |
| Time       4 PM -> 5 PM        |
|            (Workers answer again)|
| 2 confirmed workers must say   |
| yes again within 12 hours, or  |
| before the job starts if that  |
| is sooner. Answers are due     |
| Sat 9 PM.                      |
| Anyone who says no, or does not|
| answer, is released. This does |
| not affect their reliability.  |
| The next backup takes the place.|
| Backups are told. They do not  |
| need to answer.                |
| [  Keep editing  ] [ Save changes ]|
+--------------------------------+
```

| Case in the sheet | Consequence text |
|---|---|
| Only text, headcount up, or no confirmed or backup worker yet | "Workers will see the new details. Nobody is asked to answer again." (with no one accepted: "Nobody has been accepted yet, so nobody needs to answer.") |
| A material field changed (day, time, pay or place) and {n} confirmed | The re-confirm text above with the count (one name when one worker), the deadline from the server and the release line |
| Backups exist | "Backups are told about the change. They do not need to answer." |
| Waiting applicants exist | "People who applied will see the new details and can withdraw." (S5a-Q5) |

- **After Save.** The sheet closes, E07 shows the new values and, when answers are due, the banner (2.20.4). Snackbar: "Job updated." or "Job updated. Confirmed workers were asked to answer by {when}."
- **Version check.** The form carries the job's version. A stale save returns `VERSION_CONFLICT`: banner "This job was changed somewhere else. We loaded the latest. Your changes are kept. Check them and save again." The form reloads the latest values, keeps what the user typed in the fields they touched, and the review sheet is not sent.
- **Errors, one place.** The error table is 2.20.11. Field errors put the focus on the field and mark it; sheet errors stay in the sheet with the input kept.

| State | What the employer sees |
|---|---|
| Opening | The form fills at once from the loaded job (no network call to open) |
| Loading the review read | Ring in place on "Review changes"; after 8 seconds "Taking longer than usual." |
| Saving | Ring in place on "Save changes"; the sheet cannot be dismissed while sending |
| Offline | Opening works; the Save and Review controls say "No internet. Your changes are not saved. Connect and try again." and keep the input |
| Error | The code lines of 2.20.11; unknown code: "Something went wrong on our side. Your changes are not saved. Try again." |
| 200 percent | The form scrolls with the Review button pinned; the sheet scrolls with its two buttons pinned and stacked; the diff rows wrap |

#### 2.20.4 K18 Re-confirm a changed job (worker) and the employer's view of it

**How the worker finds it (no push in S5a).** A Confirmed card whose job changed moves to the top of the Confirmed chip and its stub reads "The employer changed this job. Choose by {when}." (or "Choose before it starts." when the start is the earlier limit), with the button **"Review changes"**. The My Jobs tab shows a small dot and its spoken label says "My Jobs, {count} needs your answer". The chip reads "Confirmed 2" with no change. A Standby or Pending card for a changed job gets only the "Updated" dot and the line "The employer changed this job." (no answer needed).

```
K18 (full page from the card or from K09)
+--------------------------------+
| <  Job changed                 |
| Tea stall helper               |
| The employer changed this job. |
| Choose by Sat 9 PM.            |
|--------------------------------|
| What changed                   |
| Pay    was Rs 600 per day      |
|        now Rs 700 per day      |
| Time   was 9 AM to 3 PM        |
|        now 10 AM to 4 PM       |
| Place  The place changed. The  |
|        new address is below.   |
| Address                        |
| Main Road, Thirunakkara        |
| [Directions]                   |
|--------------------------------|
| [   Accept the changes   ]     |
| You stay on this job with the  |
| new details.                   |
| [   I cannot come   ] (serious)|
| You leave this job. This does  |
| not affect your reliability.   |
+--------------------------------+
```

- **Only what changed** is listed: pay, day, time, place, in that order. A text-only edit does not create K18 (nobody is asked). The place row shows no old address and no distance. The new address block follows the K09 rules (exact text and landmark for a Confirmed worker).
- **Accept the changes** is one tap, no sheet. The card then says "You accepted the changes." and K18's buttons go. It also counts as "Yes, I'm coming": one answer, so the new-employer number lock cannot come back after an edit (S5a-Q37). While an answer is due, the card shows "Review changes" and no separate "Yes, I'm coming" button.
- **I cannot come** opens a small sheet: "Leave this job?" "The employer is told that you cannot come. This does not affect your reliability." buttons "Leave this job" (serious) and "Go back". No reason is asked. After it the card moves to Closed with "You left this job after it changed. This does not affect your reliability." and the contact and address close at once.
- **No answer.** At the deadline the server releases the worker with no penalty. The card shows "You were released because you did not answer in time. This does not affect your reliability." If the app cannot tell the two apart it shows "You were released from this job after it changed. This does not affect your reliability." (backend gap, 2.20.11).
- **Time clash.** If the worker now has another Confirmed job at the new time, Accept is off with "You have another job at the new time. You can only choose I cannot come." The employer is never told why (S5a-Q8).
- **A promoted backup** sees the current details on its own K09 and, if the job is under a re-confirm already, no extra step: the promotion screen is the answer point (slice 5b adds K17 as a sheet).
- **States.** Loading: job fields at once, skeleton for the diff. Offline: "Connect to see what changed." with Retry, answer buttons off with "No internet." Error: "We could not load the changes. Try again." Answered elsewhere: "This change was already answered." and the screen refreshes into the new state. Deadline passed while open: the screen refreshes into the released state with "The time to answer has passed. You were released from this job. This does not affect your reliability."
- **Employer's view.** On E07 the banner "{count} workers still need to accept your change. Answers are due {when}." (counts drop as workers answer, on refresh). On E08 the Confirmed card of that worker gains the line "Asked to accept the change. Answer due {when}." with the hourglass icon, then "Accepted the change." with a check once answered. A worker who said no or did not answer moves to Closed as "{name}, released after the change" (no reason, no difference between the two). If a backup took the place, "{backup} moved up." as in 2.19.7. Contact for the others is unchanged.

#### 2.20.5 E11 Cancel job (full, with tiers)

The S2 light sheet becomes the full sheet. With nobody confirmed it is unchanged ("It costs you nothing because no one is confirmed."): the BACKLOG tiers apply to Confirmed workers only (S5a-Q10). The cost comes from one read before the sheet shows (`get_job_cancel_preview`, proposed): tier, hours to start, the confirmed workers with their amounts, the total, the cap, the base, the backup count, the waiting count, and whether emergency review is still available.

```
E11 tier 2 (3 confirmed, Rs 800 day)
+--------------------------------+
| Cancel Wedding waiter?        X|
| Starts today 4 PM              |
| 3 confirmed workers will be    |
| told. 1 backup is told. It does|
| not affect the backup.         |
| [!] This is under 8 hours      |
| before the start. You will owe |
| each confirmed worker Rs 200, a|
| quarter of the pay, up to Rs   |
| 300. You pay them directly.    |
| You cannot post new jobs until |
| each worker says they received |
| it. Repeated late cancels show |
| as "Cancels late" on your      |
| profile.                       |
| Arun K.    Rs 200              |
| Anu M.     Rs 200              |
| Ravi S.    Rs 200              |
| Total Rs 600 for 3 workers     |
| Why are you cancelling?        |
| ( ) I do not need workers now  |
| ( ) Bad weather                |
| ( ) The place is not available |
| ( ) I found someone else       |
| ( ) Medical or family emergency|
| ( ) Another reason             |
| [   Keep the job   ]           |
| [ Cancel job and owe Rs 600 ]  |
+--------------------------------+
```

| Tier | Time to start (server) | Text above the reasons | Button | Effect |
|---|---|---|---|---|
| 0 | 24 hours or more | "Free to cancel. Workers will be told. No cost to you." | "Cancel job" | None |
| 1 | 8 to under 24 hours | "This is under 24 hours before the start. It is logged on your profile. You do not pay the workers." and the record line | "Cancel job" | A late cancel is logged; each confirmed worker is flagged for the same-day rescue line |
| 2 | 2 to under 8 hours | The tier 2 text with the exact amount, the list and the total | "Cancel job and owe Rs {total}" | Compensation owed (25% of the base, capped); posting paused until settled; contact exception B; rescue flag |
| 3 | under 2 hours | The same with "half of the pay" | same | Same with 50%, same cap |

- **Boundaries.** Exactly 24 hours is tier 0, exactly 8 hours is tier 1, exactly 2 hours is tier 2 (BACKLOG, ARCHITECTURE 4.4). Examples the tests use: pay Rs 600 gives Rs 150 under 8 hours and Rs 300 under 2 hours; pay Rs 2000 gives Rs 300 (the cap); an hourly Rs 100 job of 10 hours has base Rs 800 and gives Rs 200 and Rs 300.
- **Base.** The amount is the job's minimum pay; for an hourly job, the hourly rate times the job hours up to 8. An hourly job adds the line "For hourly jobs the pay counts up to 8 hours."
- **Per worker.** One row per confirmed worker with first name and initial and the amount. Up to 3 rows show; more collapse behind "Show all {count} workers". The total is always visible. Backups, waiting applicants and workers on standby are never in the list and never owed.
- **Emergency.** Choosing "Medical or family emergency" in tier 2 or 3 replaces the money lines with "We will review this. You may not have to pay. Until we decide, you can still post jobs." and the button reads "Cancel job". The amount that may be owed stays visible in one line ("If we decide you owe it: Rs 200 each, Rs 600 in total."). In tiers 0 and 1 the reason is stored and nothing else changes. If the server says the emergency reviews for this employer are used up (`emergency_available: false`), the choice shows "Emergency reviews are used up for now. The normal amount applies." and the sheet behaves as without the emergency (S5a-Q12).
- **Live tier.** The tier is read when the sheet opens and again when it stays open past a line; the text updates with "This changed because time passed." and the button is not sent. A server refusal with a different tier reloads the sheet.
- **Pending applicants and backups.** The S4 line stays for waiting applicants ("{count} people have applied. They will see that the job was cancelled."). Backups: "{count} backups are told. It does not affect them."
- **After confirm.** Tier 0 and 1: snackbar "Job cancelled." (tier 1 adds "It is logged on your profile."), the card moves to Past. Tier 2 and 3, not under review: the app opens E15 with the top line "Job cancelled. You owe Rs 600." Under review: snackbar "Job cancelled. We will review this." and the card shows "Cancelled, under review".
- **Errors.** Job started: "This job has started. You cannot cancel it now." (also hides the button on the next refresh). Already cancelled or wrong state: "This job cannot be cancelled now." and refresh. Tier changed: reload as above. Offline: "No internet. Your job is not cancelled. Connect and try again." Anything else: the shared server line. The reason and the tier are never put in a log or a report; only the code.
- The sheet is not dismissable by scrim tap once a reason is chosen; Close, back and "Keep the job" work; a write in flight blocks dismissal.

#### 2.20.6 E14 tiers 2 and 3 go live, and what the worker then sees

**E14.** The S4 sheet (2.19.7) is unchanged except that tiers 2 and 3 are no longer switched off: `get_remove_preview.available` becomes true and the "Contact support" state is removed (copy `removeTierOff` is deleted). The sheet shows the exact amount returned by the server and the button "Remove and owe Rs {amount}". Reason "Emergency" now works as in E11: "We will review this. You may not have to pay." and the button "Remove {name}". After confirm: tier 2 and 3: snackbar "{name} removed. You owe Rs {amount}." with the action "See who is owed" (E15); emergency: "{name} removed. We will review this." Tier 1 and 0 are as in S4. Removing one worker changes only that worker's tier line; the others are untouched. "Swap in backup" is unchanged (no cost, no incident text, no rescue flag).

**What the worker reads on K08 and K09 after an employer action.** The server flags the worker; the screen only picks the line:

| What happened | Pill | K08 stub line | K09 closed view adds |
|---|---|---|---|
| Job cancelled, 24 hours or more (or a Backup or Pending worker at any time) | Closed | "This job was cancelled." (S4) for backups and pending; for a booked worker "The employer cancelled this job. This does not affect your reliability." | Nothing else |
| Job cancelled, 8 to under 24 hours, booked worker | Closed | "The employer cancelled this job. This does not affect your reliability." | The rescue line (2.20.9) |
| Job cancelled, under 8 hours, booked worker, not under review | Owed Rs {amount} | "The employer cancelled this job. Owed, to be paid directly by employer." | The Owed card (K15, 2.20.7) and the rescue line |
| Job cancelled, emergency under review | Closed | "The employer cancelled this job. We are checking it." | The line "We are checking this cancel. If something is owed to you, it shows here." and the rescue line |
| Removed, 24 hours or more | Closed | "The employer removed you from this job. This does not affect your reliability." (S4) | Nothing else |
| Removed, 8 to under 24 hours | Closed | same | The rescue line |
| Removed, under 8 hours | Owed Rs {amount} | "The employer removed you from this job. Owed, to be paid directly by employer." | The Owed card and the rescue line |
| Released after a changed job (said no or no answer) | Closed | The three lines of 2.20.4 | Nothing else |
| Swapped to Standby (S5b flag) | Standby | unchanged | unchanged |

K09 closed view: the title "Job cancelled" or "Removed from this job" or "Released from this job", the job fields, the lines above, the Owed card when owed, no address and no contact section except the Owed card's own Call and WhatsApp (exception B). The worker's reliability is never mentioned as lowered. The reason the employer chose is never shown.

#### 2.20.7 Compensation: E15, E16, K15, contact exception B

**The record's life (one table, all words from the server).** `owed` then, optionally, `employer says paid`, then `received` (worker taps) or `closed automatically` (server, 2.20.15 question S5a-Q14); `under review` for an emergency until the founder decides (then owed or not owed). While `owed` or `employer says paid`, posting is blocked and the pair keeps contact. A not-owed record (waived, voided after review) disappears from both screens.

**E15 Pay your workers (employer).**

```
E15 (loaded)
+--------------------------------+
| <  Pay your workers            |
| You owe Rs 600 in total.       |
| You pay each worker directly.  |
| They tell us when they receive |
| it.                            |
| Posting is paused until every  |
| worker shows Received.         |
|--------------------------------|
| Wedding waiter, Sat 4 PM       |
| +----------------------------+ |
| | Arun K.    [Owed Rs 200]   | |
| | [Call Arun K.][WhatsApp]   | |
| | You can call until Mon 9 PM.| |
| | If Arun does not answer by | |
| | Fri 4 PM, this closes by   | |
| | itself.                    | |
| | [   I paid   ]             | |
| +----------------------------+ |
| | Anu M.   [clock Pending]   | |
| | Waiting for Anu to confirm.| |
| +----------------------------+ |
| | Ravi S.  [Received]        | |
| +----------------------------+ |
+--------------------------------+
```

- **Rows** are grouped by job (title and date). Each row: first name and initial, the status pill, then by state:
  - Owed: Call and WhatsApp when contact is open (the shared contact buttons, `get_contact` with `via: compensation`), "You can call until {when}.", the auto-close line, **"I paid"**.
  - Employer says paid: "Waiting for {first} to confirm." and the auto-close line. "I paid" is gone.
  - Received: pill "Received" with a check. Closed automatically: pill "Received" and the line "Closed automatically on {when}."
  - Under review: "We are checking this cancel. It does not stop you posting." No amount is added to the total.
- **Contact locked case.** If the worker never tapped "Yes, I'm coming" and the employer is new, the server keeps the number locked: the row shows "{first} has not shared their number. They can call you." and no buttons (the gate holds, S5a-Q17).
- **I paid** opens a small sheet: "Did you pay {name} Rs {amount}?" "We will ask {first} to confirm." Buttons "Yes, I paid" and "Not yet". We do not check payments. The tap changes the row to "Waiting for {first} to confirm." and asks the worker to confirm.
- **Header** shows the total of Owed and Employer-says-paid rows, in rupees. Under it the employer's record line when the band applies: "Workers see "Cancels late" on your jobs." (2.20.10).
- **States.** Loading: three skeleton rows. Empty (nothing owed, reached from Me): "You owe nothing right now." "Amounts you owe after a late cancel show here." Error: "We could not load what you owe." with Retry. Offline: "No internet. Connect to see what you owe." with Retry; no list is kept on the phone. A row for a worker blocked or removed meanwhile loses its buttons and keeps its amount. At 200 percent rows stack, the contact buttons go full width, nothing clips.
- **Entry points.** The attention strip on E02, the E07 banner, the post-cancel result, the snackbar action after a removal, E16 and the Me tab row "Owed" (the S1 Me row now opens E15; with nothing owed it shows the empty state).

**E16 Posting blocked (full).** The Post tab and the Post button check first (`my_compensation`, or the last known state if the network fails; if it fails the form opens and the server's `COMPENSATION_OWED` brings E16 with the draft kept, as in S2).

```
E16
+--------------------------------+
| You cannot post right now      |
| You owe Rs 600 in total to 3   |
| workers for jobs you cancelled |
| late. You can post again when  |
| each one says they received it.|
| Arun K.   Rs 200               |
| Anu M.    Rs 200               |
| Ravi S.   Rs 200               |
| Your existing posts stay as    |
| they are. Your draft is saved. |
| [   See who is owed   ]        |
+--------------------------------+
```

The amount is named (BACKLOG). The list shows up to three rows, then "{count} more". No threat words, no deadline. An emergency cancel under review never blocks, so a user in that state sees the form. A block lifts on the next load after the last row is received, closed automatically or cleared by review.

**K15 Owed to you (worker).** A card group titled "Owed to you" is pinned above the chip row of My Jobs while any record is owed, and the same card sits on the K09 of the cancelled or removed job. One card per record:

```
K15
+--------------------------------+
| Owed to you                    |
| Hotel Anand cancelled Wedding  |
| waiter, Sat 4 PM.              |
| [Owed Rs 200]                  |
| Owed, to be paid directly by   |
| employer                       |
| (Hotel Anand says they paid you.)|
| [Call Hotel Anand][WhatsApp]   |
| You can call until Fri 4 PM.   |
| If you do not answer by Fri    |
| 4 PM, this closes by itself.   |
| [   I received it   ]          |
+--------------------------------+
```

- **I received it** opens a small sheet: "Did you get Rs 200?" "Say yes only if you have the money. We do not check payments." buttons "Yes, I received it" and "Not yet". After yes the card shows "Settled. You told us you received Rs 200." with a check and moves into the job's K09 history after the next refresh. There is no "Not received yet" button (S5a-Q34): the card stays as it is until the worker taps yes, so the line "Owed, to be paid directly by employer" and the contact buttons are the help.
- **Employer says paid.** The extra line "{employer} says they paid you." shows above the button. The worker may tap "I received it" at any time, with or without that line.
- **Closed automatically.** "This was closed automatically on {when}." with a check. Nothing else is offered in S5a (Report is slice 7).
- **Under review.** No card; the K09 line "We are checking this cancel. If something is owed to you, it shows here."
- **Contact buttons** are the shared contact buttons: shown only when the server says contact is open for this record, a tap fetches the number once, opens the phone or WhatsApp and forgets it; the fallback sheet and every row of the 2.19.5 table apply. After settlement or 7 days: "Contact closed." The pair is the only pair: Backups and workers who are not owed never see this card.
- **States.** The owed strip loads with My Jobs: skeleton, error and offline as K08. Offline with a saved list, the strip shows the worker's own amount and status word from the saved list (no phone, own money only, kept 24 hours, cleared at log out); offline with nothing saved it reads "Connect to see what is owed to you." The Call, WhatsApp and I received it buttons need a connection and say "No internet" when tapped.

**Exception B in the UI (SPEC 6.3).** Contact for an owed pair is offered only on E15 and K15, never on E08 or K09's normal contact card (the booking is closed). It ends when the record is settled, closed automatically, or 7 days after it was created, whichever is first (day 6 allowed, day 7 closed). A worker not owed and a Backup never see it. A job cancelled with no money owed revokes contact at once, as in S4.

#### 2.20.8 Attendance, completion and auto-complete (E12, E07, K08 Done, K09)

**E12 Who came? (employer).** Reached from E07 "Mark who came" or the attention strip. Available from the job's end time (the server decides; before it the screen says "This job has not ended yet. You can mark who came after {when}.").

```
E12 (before completing)
+--------------------------------+
| <  Who came?                   |
| Wedding waiter, Sat 4 PM       |
| [   All came   ]               |
| Arun K.   (Came) (No-show)     |
| Anu M.    (Came) (No-show)     |
| Ravi S.   (Came) (No-show)     |
| A no-show is recorded for the  |
| worker. You can change your    |
| answer for 48 hours.           |
|--------------------------------|
| 2 came, 1 no-show.             |
| [  Mark job completed  ] (pinned)|
+--------------------------------+
```

- **Who is listed.** Confirmed workers only, in the order of acceptance. Backups are never listed and never marked. Both choices start unselected (never defaulted); "All came" sets every row to Came. Each row is a two-choice radio group with equal-weight choices (word and check or minus icon; never colour alone).
- **Complete.** "Mark job completed" is off until every worker has a choice ("Choose for every worker to finish."). One submit sends all marks and completes the job in one call (`complete_job`); there is no partial save (S5a-Q27). With at least one no-show a small sheet asks "Mark {name} as no-show?" "This is recorded for {first}. You can change it until {when}." buttons "Mark no-show" and "Go back"; with several no-shows the sheet lists their names. With everyone "Came" there is no sheet. A completion with one no-show succeeds (E-02).
- **Result.** E07 turns to Completed: "Done" pill and "Job completed. You can change attendance until {when}." Unused Backups are released with no penalty (the credit is slice 6). No rating, "I was paid" or reliability text appears in this slice (slice 6).
- **Correction for 48 hours.** After completion E12 opens in "completed" mode: each row shows its mark and a **Change** button while the window is open, with "You can change this until {when}." A change opens a small sheet "Change {name} to {mark}?" with "Change to {mark}" and "Go back" and uses the single-worker call (`mark_attendance`). After the window the rows are read only and the line reads "Attendance is closed." (the window is 48 hours after completion, S5a-Q22).
- **Marking before the end** is refused: the control is not shown, and a deep link shows the not-ended line.
- **States.** Loading: skeleton rows. Error: "We could not load the workers. Try again." with Retry. Offline: "No internet. Connect to mark who came." with the choices still usable on screen and Complete off with "No internet." (marks already chosen stay while the screen is open). 200 percent: the two choices stack under the name, full width, 48 dp each; the pinned button never covers a row.

**If the employer does nothing (D11).** From the end time the card and E07 show "Needs attendance" and the banner with the auto-close date. The server writes reminder events at end + 24 hours and + 48 hours; in S5a they show only as this banner (delivery is slice 5b). At end + 72 hours the job closes by itself: no worker is marked, no reliability effect, no ratings later, excluded from the no-show rate and counted as auto-completed. A job completed one second before the 72 hour mark is a normal completion. E07 then reads "Closed automatically. Attendance was not marked." and there is no way to mark afterwards (S5a-Q23). A job that ended with nobody confirmed is closed by the server with no attendance step.

**Worker side.**
- **Done chip (K08).** The chip row becomes Confirmed, Pending, Standby, Done, Closed. "Done" holds every job that finished while the worker was Confirmed: marked present, marked no-show, or closed automatically. Order: most recent end first, 20 per page. The screen still opens on the first chip with cards in the order Confirmed, Pending, Standby, Done, Closed. Empty chip: "Nothing in Done right now." Counts in words ("Done 2").

| State | Pill | Stub line | Button |
|---|---|---|---|
| Marked present | Done | "The employer marked you as present." | none |
| Marked no-show | Done | "The employer marked you as not there." | none (the dispute button is slice 6) |
| Closed automatically | Done | "This job was closed automatically." | none |
| Backup, job started or finished without a place for them | Closed | "You were not needed for this job. This does not affect your reliability." | none |
| Confirmed, job ended, not yet marked | Confirmed | "The job has ended. The employer has not marked attendance yet." | none |

- **K09 Done view.** Title "Job finished", the pill, the line, the job fields and the employer name. Contact and address follow the S4 windows (open until end + 48 hours and end + 6 hours; for a no-show none). The pay note stays: "Pay is settled directly with the employer, outside the app." No rating or "Were you paid" controls yet. A mark changed during the 48 hour window shows on the next refresh with the "Updated" dot; no announcement beyond the live region.
- The worker's own no-show shows no count and no reliability wording in this slice.

#### 2.20.9 Same-day rescue flag (display only) and employer-cancel effects on the feed

When a job is cancelled, or a worker is removed, under 24 hours before the start, the server flags each affected Confirmed worker for the rescue day. In S5a the app shows one line on that worker's K09 closed view and, shortened, on the K08 Closed card: "If jobs are open {day}, they show first in your Jobs tab." with a button "Find jobs" (goes to the Jobs tab). `{day}` is "today", "tomorrow" or "Sat 23 Nov". No push is sent, nothing promises a message ("We will tell you" is slice 5b wording and is not used). Backups, pending applicants, a worker who was swapped to standby and a worker who left a changed job get no line. The feed already ranks the rescue jobs first (slice 3 built the "Same-day work for you" group), so on a test device the group may appear in S5a; the dismiss control, the end rule and the push are slice 5b (BACKLOG 5b). The employer never sees any rescue text.

#### 2.20.10 The employer record band ("Cancels late")

Late cancels (tier 1 or above, including removals under 24 hours; emergency cancels under review do not count until upheld) change a band on the employer profile. BACKLOG rule: 2 late cancels in 30 days shows "Cancels late" (config). It is shown in two places only: a pill "Cancels late" in the employer block of the worker's job detail K05 (word only, no count, no date, no job), and a line on the employer's own E15 and Me row "Your record" ("Workers see "Cancels late" on your jobs."). The band clears when the rule no longer holds. There is no employer public profile in the pilot (D22 C11). Where UX 7.4 and K07 say "Late cancels (90 days): N", the BACKLOG wording replaces it (2.20.16, item 7).

#### 2.20.11 Errors, codes, offline and what the app needs from the server

The app branches on codes, never on text. Names marked "proposed" are for the Backend Architect to confirm. An unknown code shows "Something went wrong on our side."

| Where | Code or case | What the user sees |
|---|---|---|
| Edit | `VERSION_CONFLICT` | Banner "This job was changed somewhere else. We loaded the latest. Your changes are kept. Check them and save again." |
| Edit | `PAY_REDUCTION_BLOCKED` (proposed) | "You cannot lower the pay because workers are confirmed." on the pay field |
| Edit | `LOCATION_MOVE_BLOCKED` (proposed) | "You cannot move the place more than {km} km because workers are confirmed." on the place |
| Edit | `INVALID_COUNTS` or `NEEDED_BELOW_CONFIRMED` (proposed) | "Workers needed cannot be lower than the {count} confirmed." on the stepper |
| Edit | `TIME_LOCKED` (proposed) | "Date and time cannot change within 24 hours of the start." |
| Edit | `JOB_STARTED`, `INVALID_STATE` | "This job has started. You cannot edit it now." and the screen refreshes into the new moment |
| Edit | `START_OUT_OF_RANGE` | The posting message of 2.9.2 on the time field |
| Edit | `POLICY` style result | "This text cannot be published. Change it and try again." on the text field |
| Edit | `JOB_UNDER_REVIEW` | "You cannot edit a job while it is under review." |
| Edit | No internet / server error | Inline "No internet. Your changes are not saved. Connect and try again." / "Something went wrong on our side. Your changes are not saved. Try again." |
| Re-confirm | `EDIT_NOT_PENDING` (proposed) | "This change was already answered." and refresh |
| Re-confirm | Deadline passed | "The time to answer has passed. You were released from this job. This does not affect your reliability." |
| Re-confirm | `SEEKER_UNAVAILABLE` on Accept (clash) | "You have another job at the new time. You can only choose I cannot come." |
| Re-confirm | No internet | "No internet. Your answer was not sent. Connect and try again." |
| Cancel job | `INVALID_STATE`, `JOB_STARTED` | "This job cannot be cancelled now." / "This job has started. You cannot cancel it now." and refresh |
| Cancel job | Preview fails | "We could not load the cost of cancelling. Try again." Retry; button off |
| Cancel job | Tier changed since the read | Sheet reloads with the new text and "This changed because time passed."; nothing is sent |
| Cancel job, Remove | No internet | "No internet. Your job is not cancelled. Connect and try again." (cancel) or the 2.19.6 line (remove) |
| Remove | `REMOVAL_UNAVAILABLE` | Not shown in S5a (the flag is on). A server that still answers it shows "It is too close to the start to remove {name} here. Contact support." |
| Compensation | `INVALID_STATE` on I paid or I received it | "This amount has already changed." and refresh |
| Compensation | Contact fetch denied or expired | The 2.19.5 contact rows |
| Posting | `COMPENSATION_OWED` | E16 with the draft kept |
| Attendance | `NOT_ENDED` | "This job has not ended yet. You can mark who came after {when}." |
| Attendance | `ATTENDANCE_INCOMPLETE` | "Choose for every confirmed worker." |
| Attendance | Window closed (`CORRECTION_WINDOW_CLOSED`, proposed) | "The time to change attendance has passed." and the rows go read only |
| Attendance | Already completed | "This job is already completed." and refresh |
| Any | Raw server text, ids, tables, tier numbers | Never on screen. Reports carry the code only |

**Offline summary.** Reads work only from the saved My Jobs list (24 hours; job fields, status words and the worker's own owed amount, no phone, no address). Everything on E07, E08, E12, E15 and K18 needs a connection to load. Every write refuses inline and keeps the screen and the input.

**What the app needs from the server (proposed names, for the Backend Architect).** The rules exist in the baseline or in ARCHITECTURE; these are the reads and fields the screens need.
1. `edit_job(id, patch, version)` and `respond_job_edit(application, accept)`: bodies are written in S5a. `get_edit_preview(id, patch)` (or a dry-run flag on `edit_job`): material or not, confirmed count to re-confirm, the answer deadline, and a blocked code, so the app never decides what is material.
2. `get_job_cancel_preview(job_id)`: tier, hours to start, confirmed workers with first name and initial and amount, total, cap, base, backups and waiting counts, `emergency_available`. (`get_remove_preview` exists for one worker.)
3. `my_compensation()` (ARCHITECTURE 4.4 lists it): for the employer and for the worker: record id, application id (for the contact call), job title and start, other party's display name, amount, status, created time, `auto_settle_at` and `contact_expires_at`, `contact_allowed`. No phone.
4. `my_applications`: add the pending edit (changed fields with old and new values for pay, day and time; the deadline), the release cause (`declined`, `no_answer`, `job_edited`), the rescue day and a flag, the attendance mark and whether the job was closed automatically, and the Done bucket. The existing `compensation_status` and `compensation_inr` stay.
5. `list_applicants`: keep marked workers (came or no-show) in the Confirmed chip of a completed job, not in Closed; add the attendance mark, the re-confirm state (`waiting`, `accepted`) and the answer deadline, and a flag for "released after change" on Closed rows.
6. `get_job`: add `employer_cancels_late` (a yes or no).
7. `jobs` (owner read): the moment (`phase`: before start, in progress, needs attendance, completed, closed automatically), the re-confirm count and deadline, `version`, and `auto_complete_at`.

#### 2.20.12 Hooks for later slices

- **Slice 5b.** Push and the Alerts rows for every event written here (job edited, job cancelled, removed, compensation owed and received, attendance reminders), "Still coming?", K17, the "Swap in backup" flag, same-day rescue delivery and its dismiss rule. S5a builds the screens those events open (K18, K09, E15, E12) and the "Updated" dot polling uses.
- **Slice 6.** Rating and "I was paid" on Done jobs, the reliability effect and words of a no-show, the dispute button on a no-show, "{n} jobs done" on applicant cards, and the unused-backup credit.
- **Slice 7.** Report on K09, K15 and E15 (the only route for a worker who is never paid and for a no-show disagreement), block, safety tips.
- **Slice 8 and the founder view.** Emergency-cancel review, the list of auto-settled records and the unsettled-compensation view (SQL views until the admin site grows them).

#### 2.20.13 Accessibility (slice 5a)

- **E07.** The banner and the buttons read as one group: "Needs attendance. The job has ended. Mark who came by Sat 9 PM. Mark who came, button." Edit and Cancel are separate stops; Cancel reads "Cancel job, opens the cost".
- **E10.** Changed fields announce "Changed" after their value. Locked fields read why they are locked. The review sheet announces its title, then the consequence text, then the buttons; the diff reads "Pay, was Rs 600, now Rs 700, workers answer again".
- **K18.** Focus order: back, the deadline sentence, each changed field read as "Pay, was Rs 600 per day, now Rs 700 per day", the address block, Accept, I cannot come. The deadline sentence is read in full. The decline sheet is a normal sheet with the serious button last.
- **E11.** The sheet announces its title, the tier text with the exact amount, the list of workers, the total, then the reasons as one radio group named "Why are you cancelling", then the buttons. The button's spoken label includes the total ("Cancel job and owe 600 rupees"). Amounts are read as rupees (MoneyText semantics).
- **E12.** Each worker is a radio group named by the worker ("Arun K., came, selected"). The summary line is a live region. The pinned button states why it is off.
- **E15 and K15.** Each record is one group: name, status word, amount in rupees, the deadline sentences, then its own actions. The number is never read out; the fallback sheet writes it out visually only, as in S4.
- **Status is never colour alone.** Owed (rupee icon, warning shape), Received (check), Done (flag, square corners), Waiting (clock), under review (info icon) all carry icon, word and shape.
- **Live regions.** After a refresh that changes cards: one polite "My jobs updated." or "Applicants updated." plus, for a re-confirm due, "{title}: your answer is needed."
- **200 percent.** Every sheet scrolls with its buttons pinned and stacked; two-choice rows stack; the worker rows of E11, E15 and E12 wrap; nothing clips; nothing scrolls sideways except chip rows; touch targets are 48 dp or more; the cost, the tier text and the button label are visible without scrolling at 130 percent on a 360 dp phone.
- **Motion.** Nothing in this slice animates beyond W12 and W13 (off under reduce-motion). No haptic, no sound.
- **Tree search.** A search of E07, E10, E11, E12, E15, E16, K08, K09, K15 and K18 finds no phone number, id, coordinate, tier number, old address, other worker's amount, and the words "new employer", "trusted" and "Verified".

#### 2.20.14 State list for widget tests (slice 5a)

E07 and E02
1. E07 for every row of the 2.20.2 table (held, open with nobody, open with confirmed, started, needs attendance, completed in window, completed after window, closed automatically, cancelled free, cancelled owing, ended with nobody confirmed): the right banner and buttons, and no other.
2. Edit and Cancel are both present before the start with a confirmed worker; neither after the start; no Edit when held; the S4 "contact support" line no longer exists.
3. E02 attention strip: owe row, attendance row, two-row limit with "{count} more", absent when nothing applies; pills "Needs attendance", "Done", "Closed" (automatic), cancelled with "You owe Rs {amount}"; order of Past.

E10
4. Form prefilled with no network call; "Changed" tag appears only on edited fields; Review is off until a change; leaving with changes asks to discard.
5. Locks: category and pay type locked once anyone applied; day and time locked under 24 hours with a confirmed worker; each lock reads its reason.
6. Floors: Needed cannot go below confirmed, Backups not below waiting; the reason shows; pay field cannot go below the loaded amount with a confirmed worker.
7. Review sheet text for: text-only edit, nobody accepted, material edit with one and with several confirmed workers, backups present, waiting applicants present; deadline text from the server value; the sheet cannot be dismissed while sending.
8. Save result snackbars; E07 shows new values; the re-confirm banner and its count; counts drop on refresh.
9. Each error row of 2.20.11 for Edit lands in the right place and keeps the input, including `VERSION_CONFLICT` (latest loaded, typed values kept) and offline.

K18 and the employer's view
10. K08 card for a changed job: top of Confirmed, stub line with deadline or "before it starts", "Review changes" button, tab dot and spoken label; Standby and Pending cards get only the "Updated" dot and line.
11. K18 shows only the changed fields in order; a text-only edit creates no K18; no old address text; the new address block follows K09 rules.
12. Accept: one tap, no sheet, card line "You accepted the changes."; it counts as "Yes, I'm coming" (no second button, the employer's contact state does not re-lock); a clash disables Accept with its reason.
13. I cannot come: sheet, result line in Closed, contact and address close; second device and expired deadline refresh into the right released line (declined, no answer, fallback).
14. K18 states: loading, offline, error, answered elsewhere, deadline passes while open.
15. E08 Confirmed card lines: waiting with deadline, accepted; Closed row "released after the change" with no reason; backup moved up.

E11
16. Tier 0, 1, 2, 3 text and button on a fake clock at 24h00m00s, 8h00m00s, 2h00m00s and one second either side; the tier updates while the sheet is open and the button is not sent.
17. Amounts: pay Rs 600 gives 150 and 300, Rs 2000 gives 300, hourly Rs 100 over 10 hours gives 200 and 300; per-worker rows, the collapse at more than 3 workers, the total; backups and waiting lines.
18. Emergency: in tier 2 and 3 the money lines are replaced and the button reads "Cancel job"; the "used up" variant; in tiers 0 and 1 nothing changes.
19. No confirmed worker: the light sheet text and no tier text. Preview failure: button off, Retry.
20. After confirm for each tier and for emergency: snackbar or E15 opens; the card moves to Past with its line. Each error row.

E14
21. Tier 2 and 3 now show the amount and "Remove and owe Rs {amount}" (no "Contact support"); emergency variant; success snackbars with "See who is owed"; a worker's tier line is independent of the others.

Compensation
22. E15 rows for owed, employer says paid, received, closed automatically, under review; header total counts only owed and employer-says-paid; the auto-close sentence uses the server date.
23. I paid sheet: Yes sends and moves the row; Not yet changes nothing; offline refuses inline.
24. Contact buttons on E15 and K15 only when the server says open; day 6 shows them, day 7 and after settlement do not; a new-employer worker who never tapped Yes shows the locked line; the number is never in the tree.
25. E16: opens from the Post tab before the form when money is owed, names the total and lists rows; draft kept; a server `COMPENSATION_OWED` on submit opens it; an emergency under review does not block; the block lifts after the last row settles.
26. K15 card and K09: owed line, employer-says-paid line, I received it sheet (Yes and Not yet), settled state, closed automatically; no "Not received yet" button; under review shows only the neutral line; Backups and workers not owed see nothing.
27. States for E15, E16 and the owed strip: loading, empty, error, offline, 200 percent.

Attendance
28. E12 before the end: not reachable; the deep link shows the not-ended line.
29. E12 after the end: unselected choices, "All came", Complete off until all chosen, summary line, no-show sheet (one and several names), success; Backups are absent; `ATTENDANCE_INCOMPLETE` fallback.
30. Correction: Change sheet and result in the window; read only after it; "Attendance is closed."
31. Auto-close: E07 "Closed automatically" at end + 72 hours; no marking offered afterwards; one second before 72 hours still allows a normal completion (clock mocked at +24 hours, +48 hours, +72 hours); banner with the auto-close date at +24 and +48.

Worker side
32. K08 chips Confirmed, Pending, Standby, Done, Closed with counts and the opening rule; Done order and paging; empty Done.
33. Every stub in the 2.20.6 and 2.20.8 tables renders its pill, line and button; the Owed strip at the top; the rescue line only for booked workers cancelled or removed under 24 hours, and never for Backups, pending, swapped or released-after-change workers.
34. K09 closed views (cancelled, removed, released) and Done views (present, not there, automatic); the reason and the tier are never shown; no "late" or hours about the employer.
35. K05 employer block shows the "Cancels late" pill only when the flag is set, with no count; nothing in the tree.

Cross-cutting
36. Polling as 2.19.11 for E07, E12, E15, K08, K09, K15 and K18; a change announces once.
37. Space switch closes sheets and drops input; Hiring screens never appear in the worker space and the reverse; the saved My Jobs list is cleared at log out and changes of user.
38. A tree search of the screens in 2.20.13 finds no phone number, id, coordinate, tier number, old address, other worker's amount, mark or count; a fixture that adds such a key is ignored.
39. Text scale 2.0 and 360 dp for every screen and sheet above: no clipping, no sideways scroll except chip rows, pinned buttons never cover content, the cost and button label visible at 1.3.
40. No hard-coded strings; none of the section 19 strings contains "please", "sorry" or an exclamation mark; no delight widget is built on any 5a screen.

#### 2.20.15 Gaps and questions, each with a recommended default (the founder can approve them in one go, like D27 and D28)

A. Edit
- **S5a-Q1** What counts as a material edit. BACKLOG and ARCHITECTURE 4.8: any change to date, time, pay or place, so even a pay rise asks workers again. Default: follow the BACKLOG. Alternative worth considering: a pay rise only tells workers and does not ask (a worker could lose a raise by not answering in 12 hours); it needs one backend rule change.
- **S5a-Q2** Edits close to the start. The BACKLOG is silent and ARCHITECTURE N-13 leaves "treat as a cancel" or "lock edits under 24 hours" open. Default: with someone confirmed, date and time cannot change in the last 24 hours before the start (other fields still can). No hidden tier maths.
- **S5a-Q3** "12 hours, or before start if sooner": before which start. Default: the earlier of 12 hours after the edit and the earlier of the old and new start. The server gives the exact time.
- **S5a-Q4** Backups when a job is edited. Default: they are told, may leave standby, and are not asked to re-confirm; a promoted backup sees the current details.
- **S5a-Q5** People who applied but are not accepted. UX 3.7 says Keep or Withdraw; the BACKLOG covers accepted workers only. Default: no forced answer; the card shows "Updated" and the line "The employer changed this job." and they can withdraw as usual.
- **S5a-Q6** Locked fields. Default: category and pay type locked once anyone has applied (cancel and repost to change); Needed floor is the confirmed count; Backups floor is the backups waiting.
- **S5a-Q7** Edit while under review. SPEC F30 says no edit. Default: no edit; the owner can cancel the post and post again.
- **S5a-Q8** A confirmed worker who clashes with the new time. Default: the edit is not blocked and the employer is not told why; the worker's Accept is off and "I cannot come" releases them.
- **S5a-Q9** A limit on edits per job. Default: none in S5a; add a cap (for example 2 material edits once someone is confirmed) if the pilot shows abuse.

B. Cancel, removal and money
- **S5a-Q10** A late cancel with no confirmed worker. The BACKLOG tiers do not say. The code only counts a tier when someone is confirmed. Default: same; nobody confirmed means free and nothing logged.
- **S5a-Q11** Where the per-worker amount shows. Default: on the cancel and remove sheets (a row per worker and a total) and on E15 and E16.
- **S5a-Q12** Emergency reviews. D17 says flagged for review and posting is not blocked; ARCHITECTURE adds that after 2 emergency claims in 90 days further claims are ordinary. Default: keep both; the sheet tells the employer when reviews are used up.
- **S5a-Q13** What a worker sees for a cancel under review. Default: the neutral line plus "We are checking this cancel. If something is owed to you, it shows here." No amount, no reason.
- **S5a-Q14** When "I received it" auto-settles. BACKLOG: 7 days after the record is created. ARCHITECTURE, the baseline code and UX 2.16: 7 days after the employer taps "I paid". Default: the BACKLOG rule (7 days from creation, the same day the pair contact ends); the baseline needs a one-line change. The app shows the server's date either way.
- **S5a-Q15** The employer's "I paid" step. Not in the BACKLOG; the function exists. Default: keep it; the worker can tap "I received it" with or without it.
- **S5a-Q16** "Dispute" for the employer (UX 2.16) and "Forgive this amount" for the worker (the baseline has a waive call). Default: neither is shown in S5a; the founder handles both by hand.
- **S5a-Q17** Compensation contact for a new employer whose worker never tapped "Yes, I'm coming". The code keeps the number locked for the employer; the worker can still call. Default: keep the lock and show "{first} has not shared their number. They can call you."
- **S5a-Q18** The "Cancels late" band. BACKLOG: 2 late cancels in 30 days. UX 7.4: "Late cancels (90 days): N". Default: the BACKLOG rule, word only, shown on the worker's job detail employer block and the employer's own screens, never a count.
- **S5a-Q19** The posting block check. Default: the Post tab checks before the form opens and falls back on the server's error when the network fails; the draft is kept either way.
- **S5a-Q20** Cap and base wording. Default: the cap (Rs 300) and the base come from config and the server; the text says "a quarter" and "half of the pay, up to Rs {cap}" as in 2.19.7.

C. Attendance and completion
- **S5a-Q21** Completing needs every confirmed worker marked; no default answer. Default: yes, with an "All came" shortcut.
- **S5a-Q22** The 48 hour correction window starts at completion (ARCHITECTURE and UX 7.1); the BACKLOG does not say from when. Default: from completion.
- **S5a-Q23** Marking after the 72 hour auto-close. Default: not possible, to keep "no effect for anyone" simple.
- **S5a-Q24** Where a no-show shows to the worker. Default: the Done chip with the plain line "The employer marked you as not there." The dispute button comes in slice 6.
- **S5a-Q25** The no-show confirm sheet. Default: shown when at least one no-show is chosen; not for all-came.
- **S5a-Q26** A job that ends with nobody confirmed. Default: closed by the server, no attendance step, shown as ended in Past.
- **S5a-Q27** Partial marking. Default: none; one submit marks everyone and completes (matches `complete_job`).

D. Worker surfaces and the no-push gap
- **S5a-Q28** My Jobs chips: Confirmed, Pending, Standby, Done, Closed. Default: yes; Done holds present, no-show and closed-automatically jobs, Closed holds the rest.
- **S5a-Q29** Two release lines (declined and no answer) with one fallback. Default: yes.
- **S5a-Q30** Rescue wording in S5a. Default: "If jobs are open {day}, they show first in your Jobs tab." No promise of a message.
- **S5a-Q31** A dot on the My Jobs tab and the owed strip above the chips. Default: yes, because there is no push yet.
- **S5a-Q32** No push in S5a: the 12 hour re-confirm and the 7 day settle depend on workers opening the app. Default: accept for founder test devices only; slice 5b must ship before any real worker (as D26).
- **S5a-Q33** Alerts tabs stay "No alerts yet" in S5a. Default: yes.
- **S5a-Q34** K15 has no "Not received yet" button. Default: none; the card stays until the worker taps "I received it".
- **S5a-Q35** Backups who were never promoted. One line, whenever the server releases them: "You were not needed for this job. This does not affect your reliability." Default: yes; the small credit is slice 6.
- **S5a-Q36** The employer's removal reasons. UX lists six chips; the backend preview lists `not_responding`, `found_other_worker`, `worker_asked`, `schedule_change`, `emergency`, `other` while ARCHITECTURE names `unconfirmed`, `found_other_worker`, `schedule_change`, `worker_concern`, `other`. Default: the app shows the six chips of 2.19.7 and the Backend Architect maps them to codes.
- **S5a-Q37** "Accept the changes" also counts as "Yes, I'm coming". Default: yes. One question, one answer; it also stops a new employer's number lock coming back after an edit (the baseline resets the tap when reminders are rescheduled, backend gap note). While an answer is due, the card shows "Review changes" and no second button.

#### 2.20.16 Contradictions found between the BACKLOG, the spec and earlier decisions

1. **Auto-settle clock.** BACKLOG (and its day 6 and day 7 test): 7 days after the record is created. ARCHITECTURE 4.4, the baseline function and UX 2.16: 7 days after the employer's "I paid". SPEC F42 and D17: "does not answer within 7 days" (unclear start). See S5a-Q14.
2. **Un-accept at tiers 2 and 3.** BACKLOG Slice 4 says S4 only records the tier and S5a builds the money. The baseline already writes the compensation rows (config `cancel_tiers.unaccept_compensation`); slice 4 only switched the removal off (`remove_tiers_2_3_enabled`) and showed "Contact support". S5a flips that flag and adds the rest. (Backend gap doc, item E2.)
3. **Swap of an unconfirmed worker.** BACKLOG: no employer-record count. The baseline logs an incident for a swap under 2 hours (N-14). Default for the screens: the swap sheet says "No cost to you"; the Backend Architect and founder decide whether the incident stays.
4. **Re-confirm deadline and late edits.** BACKLOG: "12 hours or before start if sooner" without saying which start, and no rule for edits near the start. ARCHITECTURE N-13 leaves a choice open. See S5a-Q2 and S5a-Q3.
5. **Pay rise needs re-confirmation.** BACKLOG and ARCHITECTURE 4.8 list pay as material without saying that a rise counts. See S5a-Q1.
6. **Applicants on edit.** UX 3.7 gives pending applicants "Keep or Withdraw"; the BACKLOG covers only accepted workers. See S5a-Q5.
7. **Late-cancel band.** BACKLOG: "2 late cancels in 30 days shows Cancels late". UX 7.4 and K07: "Late cancels (90 days): N". ARCHITECTURE refresh window 180 days (UX open question 9). Default: the BACKLOG rule.
8. **Emergency abuse limit.** BACKLOG and D17 say an emergency cancel is flagged and not counted until reviewed; ARCHITECTURE 4.4 adds that after 2 emergency claims in 90 days further claims are treated as ordinary. Not in the BACKLOG tests.
9. **Late cancel with nobody confirmed.** BACKLOG tiers are silent; the code and UX 2.9.7 charge nothing and log nothing. See S5a-Q10.
10. **Compensation contact and the new-employer gate.** SPEC 6.3 B says the pair "keeps" contact; the baseline also applies the new-employer gate inside exception B, so a new employer cannot reach a worker who never tapped "Yes, I'm coming". See S5a-Q17.
11. **Correction window start.** BACKLOG: "corrected for 48 hours" without a start; ARCHITECTURE and UX 7.1: 48 hours after completion. See S5a-Q22.
12. **Rescue "display only" versus the feed.** BACKLOG 5a flags the worker and leaves delivery to 5b, but slice 3 already ranks rescue jobs first and `cancel_job` already writes the rescue window, so the ordering may appear on a test device in S5a. The BACKLOG 5b line "until the end of that day those jobs rank first" is therefore partly built already.
13. **Screens with no backend support.** UX 2.16 has a "Not received yet" button and an employer "Dispute"; neither has a BACKLOG criterion or a function. The baseline has a worker "waive" that no UX screen mentions. See S5a-Q16 and S5a-Q34.
14. **Old text now wrong.** UX 2.9.7 and the S2 copy (`jobDetailNoEdit`, `jobDetailCancelSupport`) say edit does not exist and cancelling with a confirmed worker needs support; 2.19.7 says the same for removal at tiers 2 and 3. Section 19 removes those lines. UX 2.14 (the first E11 draft) and 2.16 are superseded by this section where they differ.
15. **My Jobs chips.** SPEC F13 lists Pending, Accepted, Completed, Rejected or Withdrawn; ARCHITECTURE 2.3 and UX use other sets. Already settled for slice 4 by S4-Q28; this section only adds Done.
16. **"Late" for an employer un-accept in the old UX 2.13.** It says "Under 8 h: you may owe Arun Rs 200 (see E11)". It matches the tiers now; the amount comes from the server, never a fixed example.
17. **Unused backups.** BACKLOG: released at completion (credit in slice 6). The baseline `release_unused_backups` runs at the start of the job. The backup's card line is written to fit both: "You were not needed for this job."
18. **Attendance wording.** BACKLOG: mark each worker, then mark the job Completed. The baseline and UX E12 do it in one `complete_job` call with the whole list; `mark_attendance` is only for the 48 hour correction. See S5a-Q27.
19. **Compensation base for part hours.** BACKLOG: hourly rate times job hours up to 8. The baseline rounds partial hours up first. The sheets show the server's amount, so the screens do not depend on it.

---

## 3. Core user flows

### 3.1 Seeker: sign up to first application
1. Open app; Welcome (S02), phone (S03), SMS, code auto-fill (S04). (The multi-card intro stays deferred; S02 is one plain screen.)
2. Terms and Privacy consent (S17), then date of birth (S05), see 2.1.4 and 2.1.5.
3. Pick the home space "I want work" (S06). The top bar will show the plain label "Finding work" (D19).
4. Seeker details (K01): name and area (the area row opens the location primer S07; denied or failed leads to the area picker S08). Skills and distance are optional ("Add later").
5. Lands on feed (K02) in 7 screens from install (S02, S03, S04, S17, S05, S06, K01); only three need typing. To hire later: Me, then "Set up hiring" (S20, S21).
6. Browse, filter, open job (K05), Apply (K06), Send. Notification permission asked with a reason.
7. Application appears under My Jobs > Pending.
8. Profile completion nudge (skills) is a non-blocking card. No gate before apply. No photo step (deferred).

### 3.2 Seeker: apply to accepted to completed
1. Apply, Pending. A Pending application stays Pending until the employer decides or the job completes (never silently rejected because spots filled).
2. Employer accepts: either Confirmed or Standby.
   - **Confirmed, trusted employer:** push "You are confirmed", address and contact visible at once (Call/WhatsApp/Directions).
   - **Confirmed, new employer:** push "You are confirmed. Tell the employer you are coming." The address is visible, the number is locked. The worker opens K19 and taps "Yes, I'm coming"; numbers then open for both sides (2.11).
   - **Standby:** push "You are on standby #1", no contact, approximate area only; calendar not blocked.
3. About 28 h before start (only if there was at least 28 h of lead time when accepted): "Still coming?" (K16). Confirmed workers answer Yes or open K13.
4. 3 hours before start: reminder with directions.
5. If promoted from Standby at any time: K17. If swapped out while unconfirmed: moved to Standby, no penalty.
6. Job completes: rate prompt (K10) and "I was paid" prompt (K14), independent of each other; rating does not wait for payment.
7. Done. Ratings visible after both submit or after 7 days.
8. If the job auto-completes (7.2): "This job was closed automatically" with no rating, no reliability effect, plus a "Report a problem" link.

### 3.3 Employer: sign up to first post
S02 to S06 (home space "I'm hiring"), employer profile (E01: business or person name, type, address text, pin via E19, with the approximate-location rule for household jobs), empty My Posts with "Post your first job", E03, preview (E05), post. An unverified employer's first post is always held for review (E06); employers the founder has verified skip review (D17). A clear post ends on "Posted. We will tell you when people apply." (W08). The one-time notes on the first-job check, late-cancel compensation and the worker-number unlock are on the preview (2.9.3).

### 3.4 Employer: hire to close
1. Push "Arun applied". Open E08.
2. Accept the needed number, then optionally backups.
   - Trusted employer: contact for Confirmed workers appears at once (Call, WhatsApp).
   - New employer: each Confirmed worker shows "Waiting for confirmation" (E18). The employer can Remind. The number appears when the worker taps "Yes, I'm coming"; the employer is pushed.
3. Job status becomes Filled when Confirmed reaches Needed. Remaining applicants remain Pending (not auto-rejected). Employer may reject them any time, or leave them.
4. Day before: E17 confirmation status; swap in backup if needed (worker goes to Standby, no penalty).
5. If anyone cancels: spot reopens or backup is promoted automatically; employer is told.
6. On job day: edits after acceptance are allowed but material changes (time, place, pay) trigger worker re-confirm (K18); pay reductions and location moves over 2 km are not allowed after acceptance.
7. After end time: "Mark attendance" (E12), then E13. Reminders if skipped (7.2).
8. Past. (One-tap Repost is [Deferred]; the employer starts a new post from E03.)

### 3.5 Loading behavior for slow data
- Skeleton cards, never a blocking spinner. Show cached data first (read-only, labelled "Updated 10 min ago"), refresh in place. Cache: last feed page, My Jobs, My Posts, own profile and categories for read.
- **Offline write queue is [Deferred].** Every action that changes data needs a connection: apply, withdraw, post, accept, reject, cancel, un-accept, "Yes, I'm coming". Without one the control shows "Connect to the internet to do this" and the user's input is kept on screen (a post draft is kept locally on the device, nothing is queued or sent later).
- Seeker photos and job photos are not shown in the pilot ([Deferred]); category icons only. A "data saver" setting is [Deferred].
- Pages of 20; footer "Loading more" then end-of-list marker. After 8 s show "Taking longer than usual. Retry" under skeletons; never an empty screen.
- Writes: show a pending marker while the call runs; if failed, return to the prior state with "Could not send. Retry".
- Targets: feed under 2 s on 4G; first skeleton paint under 500 ms.

### 3.6 Empty states
| Screen | Message | Action |
|---|---|---|
| Feed, no jobs nearby | "No jobs open right now" (T1) or "No jobs close to you right now" with a Farther away section (T2). Rules in 2.18.4 | "Refresh", "Change area" or "Show farther" |
| Feed, filters too narrow | "No jobs match" (T5) | "Clear all", and "See the next 7 days" with Today on |
| My Jobs segment | "Nothing here yet" (segment specific) | "Find jobs" |
| Standby, empty | "Backups are told when a spot opens" | none |
| My Posts empty | "Post your first job. It is free. It takes about a minute." | "Post a job" |
| Applicants empty | "No applicants yet. Most jobs get replies within a few hours" | "Edit pay" |
| Alerts empty | "Nothing new yet" | none |
| Location denied | "Choose your area to see jobs" | Area picker |

### 3.7 Error states
Principle: say what happened, what is safe, what to do, in one or two short lines, keeping the user's input.
- **No network:** slim banner "No internet", cached content stays readable. All writes need connection (3.5). "Back online" for 2 s.
- **Code (OTP):** every state is specified in 2.1.3 (S04): wrong code with tries left, lockout after 5 wrong codes, expiry after 300 s, resend countdown 60 s and the 1 per minute, 5 per hour, 10 per day limits, not received after 30 s opens the help sheet, no network, provider failure "We could not send the code. Try again in a minute." Never reveals whether a number is registered or banned before the code is checked.
- **Job filled while applying:** if both confirmed and backup spots are full, sheet "Sorry, spots are full" with "See similar jobs"; no application created.
- **Applicant withdrew (employer side):** card collapses to "Withdrawn"; Accept on a just-withdrawn applicant says "Arun withdrew this application" and does nothing.
- **Confirmed worker leaves:** not via Withdraw; they use "Cancel my attendance" (K13).
- **Job edited after apply:** pending applicants get "Job time changed. Still interested?" (Keep or Withdraw, no penalty). Confirmed workers get K18.
- **Job held or removed by moderation:** employer sees neutral "Under review". Contact sections for that job freeze for both sides; workers see "This job is under review".
- **Job cancelled by employer:** worker sees "Cancelled by the employer. No effect on your reliability." plus K15 if compensation is owed.
- **Worker taps "Yes, I'm coming" after the spot was removed:** "This spot is no longer yours. We are sorry." with the rescue strip link (3.8).
- **Server error:** "Something went wrong on our side. Retry".
- **Location permission off after use:** banner with link; feed still works by saved area.
- **Account suspended:** full-screen explanation with support contact.
- **Contact buttons:** if no dialer or WhatsApp, fall back to copy number with a toast.
- **Blocked:** never shown (section 9).

### 3.8 Same-day rescue (D15, D17)
**Trigger:** any employer cancel of the job, or any employer un-accept of a Confirmed worker, with less than 24 h to start. (An employer cancel at 24 h or more does not trigger rescue. A swap to Standby is not a trigger because the worker was not removed from the job.)
1. Instant push to each affected worker: "Hotel Anand cancelled today's job. {N} jobs still open today near you." Tapping opens the feed with the rescue strip. For an un-accept, the wording is "You were removed from {job}. {N} jobs still open today near you."
2. **If N is 0:** no separate rescue push. The cancel or removal notification itself ends with "We will tell you if new work opens today." (open question 7 asks whether a push when new work later opens is wanted).
3. Feed placement: a "Same-day work for you" strip pinned above the normal feed, listing open jobs starting today (or within the next 12 hours if late evening), ranked nearest and soonest, excluding anything that clashes with the worker's other Confirmed jobs. The strip lasts until the original job's start time plus 6 hours, then disappears. A dismiss control hides it.
4. Compensation card K15 (if owed) sits above the strip.
5. Backups get a neutral notice but no rescue strip.

---

## 4. Design principles for this audience

### 4.1 Touch and layout
- 48 x 48 dp minimum targets (44 pt iOS), primary buttons 56 dp tall at the bottom, at least 8 dp between targets. Thumb-zone primary actions, sticky bottom CTAs, bottom sheets over full dialogs.
- One main action per screen. Body 16 sp, secondary 14 sp, never below 12 sp. Single column, 16 dp gutters, horizontal scroll only for chip rows.

### 4.2 Language and reading level (English only, D5)
- Plain conversational English at about grade 5 to 6. Sentences under 10 words, active verbs, no jargon ("Apply", not "Submit application"; "Pay", not "Remuneration"). Many first-time users read English as a second language: avoid idioms.
- Rupee amounts as "Rs 800". 12-hour time with AM/PM. Dates as "Sat 23 Nov". Western digits.
- Every user-facing string comes from ARB files, with ICU placeholders and plurals; never concatenate fragments. All Malayalam material is in `docs/DEFERRED_MALAYALAM.md`.
- Layouts stay flexible: no fixed-height text containers, buttons and chips may wrap to two lines.
- Penalty and money language is concrete and calm ("You owe Rs 200"), never legalistic.

### 4.3 Iconography over text
- Distinct, high-contrast category icons (waiter, kitchen, wrench, car, shop, bike, event, boxes, plant, broom, dots) in chips, cards, filters. Consistent meta icons (calendar, clock, pin, people, rupee).
- Icons paired with labels in critical places. Status uses icon + word: clock Pending, check Confirmed, hourglass Standby, flag Done, dash Closed; "Waiting" (hourglass with lock) for E18.

### 4.4 Minimal typing
- Chips, steppers, sliders, pickers, quick-reply phrases. Numeric keypad for numbers. Smart defaults. Only name mandatory at the start. Pin picker (E19) for addresses.

### 4.5 Trust cues
- Ratings as star number plus count ("4.6 (23)"); "New" when no ratings exist.
- Reliability labels only (section 5); never a raw score to other users.
- No "phone-verified" badge.
- "Pay is settled directly with the employer, outside the app" at first apply and first post, with a link to safety tips.
- Persistent report menu on job and profile screens; block from profile. Blocking is silent (section 9).
- No unverified claims. Seeker photos are [Deferred]: every seeker uses an initials avatar.

### 4.6 Contact reveal and number sharing
See section 8 for the single contact rule. In short: no number appears in any screen, accessibility tree or API response before acceptance; the apply sheet tells workers their number is shared once they are confirmed and say they are coming; for new employers the number opens at "Yes, I'm coming" (K19); reveal shows Call, WhatsApp, Copy; first reveal shows "Use this number only for this job"; Report is one tap away.

---

## 5. Reliability states and what each user sees (D13, D17)

Applies to seekers. Thresholds act only after at least 3 scored events; old events count half after 90 days; no permanent ban from score alone.

| State | Trigger | Worker sees | Employer sees on the applicant | Limits |
|---|---|---|---|---|
| New | fewer than 3 scored events | "New" label on own profile and S16: "Complete a few jobs to build your reliability." | "New" | None |
| Good standing | 0.60 or higher | "Good standing" on S16 | No tag (D17: employers see only "New" and "Low reliability") | None |
| Warning | below 0.60 | Banner on My Jobs and Me: "Your reliability is low. Employers can see a Low reliability tag. Go to jobs you accept to improve it." with link to S16 | "Low reliability" tag | None |
| Restricted | below 0.45 | Banner: "Limited for now. You can have 1 active booking, and cannot take jobs starting within 24 hours." Ineligible job cards are greyed with the reason; Apply opens an explanatory sheet | "Low reliability" tag | 1 active booking; no jobs starting in 24 h |
| Paused | below 0.30 | Full-width banner: "Applications are paused until Sat 30 Nov." Apply disabled everywhere; browsing still works; existing Confirmed jobs stay | "Low reliability" tag | 7-day application pause |

S16 Reliability status (Me tab row "My reliability"):
- A simple five-step meter (labelled steps, no number): New, Good, Low, Limited, Paused.
- "What helps": attend jobs, cancel early (24 h or more), answer "Still coming?" and "Yes, I'm coming".
- "What hurts": no-shows, late cancels (under 24 h), early cancels (small).
- **"No effect":** excused cancels (the first cancel in 30 days), emergency cancels that review waives, employer-caused cancels, being un-accepted, being swapped out to Standby (no penalty), declining a changed job (K18), and standby that was never used.
- "Older events count less after 90 days" so people see recovery is possible. A "Dispute a no-show" link (7.3). Language is supportive, never shaming.
- Transitions send a push: warning reached, restricted, paused, recovered. When the pause ends: "You can apply again."
- Employer reliability: not a score. Employers see their own "Owed" status (E16), a late-cancel count on their profile, and repeat late cancels on K07 and K05 as "Late cancels (90 days): N". Emergency-flagged cancels are not counted until reviewed. Un-accepts under 24 h count on the employer record (D17).

---

## 6. Approximate location (D12, D17)

- Which jobs: business premises (workshop, restaurant, shop) may show the exact address and "Open in Maps" before applying. Private or home-based jobs, including household jobs (allowed, approximate pin only, D17), show approximate area only.
- Approximate display:
  - **Distance band, 2 km steps:** "under 2 km", "about 2 to 4 km", "about 4 to 6 km", "about 6 to 8 km", and so on, up to the seeker radius limit (25 km), where the last band reads "over 24 km". Bands are computed from the fixed offset centre, so they do not change as the worker moves in small steps. The server returns the band; the client does not compute bands.
  - **Circle:** radius 750 m around the fixed offset centre. In the pilot it is a simple drawn circle graphic with the area name (no map provider needed); the circle centre is a fixed offset stored per job, so it cannot be triangulated by moving around.
  - Area name (Kottayam neighbourhood) is always shown.
- Feed cards show the band; sorting still uses the actual distance on the server.
- After acceptance (Confirmed or promoted from Standby): exact address text, "Open in Maps" and "Directions" appear in K09, for new and trusted employers alike (the K19 gate affects only phone numbers). Standby workers still see the circle only.
- Copy: "Exact address after you are confirmed" with a lock icon, plus a one-line reason on first view ("This keeps the employer's home private").
- On revoke (cancel, un-accept, block, job removed) the exact address collapses back to the circle.
- Employer view: E05 preview shows how the post appears; the employer's own screens always show the exact pin.

---

## 7. Lifecycle rules shown in the UI

### 7.1 Time lines (one table)
| Moment | Rule |
|---|---|
| Posting | Start at least 120 min away (new employers) or 60 min away (trusted); within 60 days |
| Acceptance | Trusted employer: numbers open at once. New employer: numbers open when the worker taps "Yes, I'm coming" (K19). Address opens at acceptance |
| About 28 h before start | "Still coming?" to Confirmed workers (K16), if there was at least 28 h lead time at acceptance |
| 24 h before start | Line between early and late worker cancel; employer late-cancel tiers start (24 h, 8 h, 2 h); same-day rescue starts for employer cancel / un-accept under 24 h |
| 3 h before start | Reminder with directions |
| From end time | Employer can mark attendance and complete |
| End + 24 h and +48 h | Employer reminders if unmarked (7.2) |
| End + 48 h | Contact window closes (exceptions in section 8); completion can still be corrected for 48 h after completion |
| End + 72 h | Auto-complete if unmarked (no ratings, no reliability effect) |
| Completion + 24 h and +3 days | "I was paid" reminders (first inside the window) |
| Completion + 7 days | Ratings become visible if one side has not rated; rating window closes |
| Compensation: 7 days | Pair contact for owed compensation ends 7 days after the cancel at the latest; "I received it" unanswered 7 days after "I paid" auto-settles |

### 7.2 Attendance never marked: auto-complete (D11)
- Employer gets a push and an in-app card on the job at end + 24 h, then again at end + 48 h: "Did everyone come? Mark attendance."
- At end + 72 h, if still unmarked, the job auto-completes. No reliability effect for anyone, no ratings. The employer sees "Closed automatically. Attendance was not marked." and workers see "This job was closed automatically." Workers keep a Report link. No "I was paid" prompt in this case, but workers can still report non-payment.
- Employer cards in My Posts show a small "Needs attendance" badge from the end time until done.

### 7.3 Disputing attendance (worker)
- If an employer marks a worker "No-show" they were not at fault for, K09 shows "I was there. Dispute this." One tap, optional reason chips; records a flag, freezes the reliability effect and sends it to admin. The worker sees "We are looking at this." Pilot requirement (SECURITY_REVIEW M-09).

### 7.4 Employer late-cancel tiers
See 2.14 for the sheet and tier table. Repeat late cancels (24 h tier and above, including un-accepts under 24 h) are shown as "Late cancels (90 days): N" on K07 and K05 (record window to be aligned with ARCHITECTURE, open question 9).

### 7.5 Posting block until settled (D15)
- Block starts when compensation is owed and ends when every affected worker confirms "Received" (or auto-settles 7 days after "I paid" with no worker reply, or a reviewer clears a dispute).
- E16 explains: what happened, who is owed what, how to pay (directly, by any method they agree), and that workers will confirm. States the rule, no deadline threats.
- Block applies to posting, not to existing jobs, applicants, ratings or messages. Emergency-flagged cancels do not block until the review decides.

---

## 8. Contact window: one rule, three exceptions (D8, D17)

**Rule.** Contact opens when a worker is Confirmed and the reveal rule below is met; it closes at **job end time + 48 hours**; both sides see the other's number. Backups have no contact until promoted. After the close the section reads "Contact closed". The same 48 h wording appears on every screen.

**Opening (reveal rule):**
- Trusted employer: at acceptance (or promotion from Standby).
- New employer: when the worker taps "Yes, I'm coming" (K19; on K17 the "I can come" tap). Until then the number is locked on both sides. The exact address opens at acceptance regardless.

**Revoked immediately (before the window ends):** job cancelled by employer, worker cancels attendance, employer un-accepts, either side blocks the other, the job is held or removed by moderation, either account suspended or deleted. Exceptions below can override only the first and third, never block, suspension, deletion or moderation.

**Exceptions to the normal close and revoke:**
1. **Compensation exception (D17):** while compensation is owed from an employer cancel or un-accept, the worker and employer of that pair keep contact with each other only, until the compensation is settled or 7 days pass, whichever comes first. Surfaces: K15, E15.
2. **New-employer gate:** the reveal waits for "Yes, I'm coming" as above (this delays opening, it does not shorten the window).
3. **Exact address** may end earlier than the phone window if ARCHITECTURE keeps its own address window (currently the SQL ends it at end + 6 h); UX shows "Address hidden" when it closes. Open question 8 asks whether to align to 48 h.

Not-paid note: because the window closes at end + 48 h, an unpaid worker's route after that is Report, not calling. The first "I was paid" reminder goes out at completion + 24 h so it lands inside the window.

---

## 9. Safety UX rules

- Never leak block status. A blocked user applying or viewing a job sees the same state as a closed job ("This job is no longer available"); no "you are blocked" message anywhere.
- Before acceptance, applicants appear to employers as masked cards (first name and initial, area, rating, reliability label; no contact). After acceptance: full name; the phone number follows the reveal rule (section 8), so a new employer sees it only after "Yes, I'm coming". No photos exist in the pilot.
- Before acceptance, workers see approximate location for private jobs and no employer phone.
- Ratings never reveal who rated; only star, tag and date appear on profiles.
- Employer ratings and reliability events are shown to workers only as outcomes ("No-show recorded"), with the dispute link (7.3).
- "You and the employer see each other's number" is shown before the worker sends the first application, again at acceptance, and at K19.
- After a material edit by the employer (time, place, pay) a Confirmed worker can accept or decline without penalty (K18). Pay reductions and location moves over 2 km are not allowed after acceptance.
- Reports: one tap from job, profile, and the contact section. Reporting never reveals the reporter.
- Moderation: held or removed jobs freeze contact reveal (both ways); the employer sees a neutral "Under review".

---

## 10. Accessibility, device and data requirements (engineering must follow)

### 10.1 Layout and fonts
- Flexible layouts: no fixed-height text containers; buttons and chips can wrap to two lines; labels wrap rather than truncate.
- One Latin font family (the UI Designer chooses). At most three weights. No light weights. Support system font scale up to 200%; test at 1.3x and 2.0x.

### 10.2 Contrast and colour
- WCAG 2.1 AA minimum, aim higher for primary text since phones are used outdoors. **Light theme only in the pilot; the dark theme and the Light / Dark / System setting are [Deferred].** Define colours as tokens so a dark set can be added later. Never colour alone; focus indicators at least 3:1.

### 10.3 Screen readers
- TalkBack and VoiceOver on all screens; semantic label, role and state on every control. Job cards read as one ordered summary ("Wedding waiter, 800 rupees per day, today 4 PM to 10 PM, about 4 to 6 kilometres, rating 4.6, 2 spots left"). Actions inside cards stay separately focusable.
- Logical focus order; sheets announce on open and return focus on close. OTP boxes behave as one field.
- Live announcements for status changes (promoted, cancelled, unlocked, error banners, stepper auto-adjust in E03).
- Reduce-motion respected; bold-text setting respected. No audio-only feedback.
- Because the Map is deferred, the list is the only way to reach jobs, so it is fully accessible.

### 10.4 Low-end device and data constraints
- Target low-end Android (Android 8 and up for the pilot, API 26), slow 3G/4G data, first-time smartphone app users.
- Animations are opacity and translate only; skip on low-RAM devices. Install size under 25 MB (confirm with engineering).
- Push reliability: first-run prompt explaining battery-optimisation settings (important on cheap Android devices) so "Still coming?", K19 and rescue pushes arrive (ARCH R8). Shown once after first apply or accept, with a "Not now" and a link in Settings.
- Offline: cached read access for core lists only. The write queue is [Deferred] (3.5).

---

## 11. Visual direction brief (for the UI Designer; D16)

Purpose: the UI must feel distinctly designed for its job and audience, not a generic AI-template app. The UI Designer picks colour, type and shape; this brief sets intent, not values. No colours are specified here. Pilot is light theme only.

### 11.1 Product personality
Find My Work is a fair, steady, practical helper in a busy town: the person who knows who needs work today and tells you straight. Warm, plain-spoken and local rather than corporate; confident, not cute; respectful of people whose time and money are tight. It should feel trustworthy first (money, safety, a stranger's address) and friendly second. Rupees, times and places are the main characters of the interface; the app stays out of their way.

### 11.2 Three reference qualities
1. **A well-run notice board and ticket**: bold, scannable, one clear fact first (what, how much, when). The job card reads like a ticket or a work slip: strong hierarchy, deliberate alignment, nothing decorative.
2. **Transit and wayfinding signage**: large, high-contrast, glanceable in sunlight; icons carry meaning; status is always icon + word + position, never a subtle tint.
3. **A local shopkeeper's hand-lettered honesty**: slightly human, specific, confident wording and one or two moments of local character (Kottayam neighbourhood names, rupee amounts treated with care, a warm confirmation). Character comes from content and details, not decoration.

### 11.3 Anti-goals (what generic AI-template UI looks like; do not)
- A purple or blue-to-purple gradient hero, glassmorphism cards, neon glows, floating blobs, abstract "AI sparkle" art.
- Stock illustration of smiling people at laptops; generic emoji as icons; one emoji per heading.
- Every element in the same rounded white card on a grey background with the same shadow; no hierarchy between a job and a settings row.
- Identical card layouts for everything; centred hero text with a gradient button; mass of three-column feature grids; identical pill buttons for every action.
- Oversized empty margins, tiny low-contrast grey text, thin light fonts, placeholder-style "Lorem" copy, generic "Welcome back!" greetings.
- Spinners where a skeleton fits; confetti for everything; every state celebrated equally (a cancel and an acceptance should not feel the same).
- Dark patterns: guilt copy for cancelling, fake urgency, shaming the low-reliability user.
- Default Material or Cupertino widgets left untouched everywhere; the app should be recognisably itself in a screenshot with the logo removed.

### 11.4 Key hero moments (design these first, with care)
1. **Apply:** from feed card to job detail to Send. The pay, time and place must lead; the number-sharing note must feel reassuring, not legal. The Send moment should feel light and decisive; the success state says plainly what happens next.
2. **Accepted (and promoted from Standby):** the emotional high point. A clear "You are confirmed" with the job as a ticket (time, place, employer), contact actions arriving, and a gentle sense of arrival. For new employers the same screen (K19) carries the "Yes, I'm coming" action and the ticket completes after the tap: design the locked-to-unlocked change as a small, satisfying moment, not a hurdle. Standby is a hopeful but distinct state (you are number 1). The promotion moment ("A spot opened, you are in") is a smaller version of the same.
3. **Posting a job:** quick and almost physical: tap work type, confirm pay, confirm time, done. The preview and the post success are the payoff. The Needed and Backups steppers must be self-explanatory, including the live "people booked" line and the cap message.
Other moments to give distinct tone (not celebration): cancel with a late warning (serious, calm, exact numbers), compensation owed (neutral, businesslike), reliability warning (supportive), employer waiting for a worker (E18, calm, with a clear next action).

### 11.5 Components needing custom design (not default widgets)
- **Job card** (list feed) with pay-first hierarchy; variants for exact, approximate and rescue.
- **Status chip system**: Pending, Confirmed, Standby (with queue position), Done, Closed, Waiting (locked), Low reliability, New. Icon + word + shape, distinct without colour.
- **Applicant card** with masked and unmasked states, backup order, confirmation status and the locked-number state.
- **Approximate-area circle graphic** and the distance-band label, plus the lock affordance for "unlocks when confirmed" and "unlocks when you say you are coming".
- **Ticket/"booking" view** for a Confirmed job (time, place, employer, contact actions, K19 action).
- **Late-cancel warning sheet** with the tier table and exact rupee amounts for employers and the early/late cancel sheet for workers, showing a live time line.
- **Reliability meter** (S16): five labelled steps, supportive tone, no numbers.
- **Post-a-job form controls**: category grid, rupee amount input with hint chips, steppers for Needed/Backups with cap line, time pickers sized for thumbs.
- **Location pin picker** (E19).
- **Space label** (plain, non-tappable, lime "Finding work" or blue "Hiring", D19), the **space switch card** in the Me tab (S20), and the bottom bar with the raised Post button.
- **Empty and error states**, with a consistent illustration language (not stock art).
- **OTP boxes and phone field**, **skeleton cards**, **same-day rescue strip**, **compensation list rows**, **rating star and tag input**.

### 11.6 Finish gate
Before each slice ships, a design review checks the slice's screens against 11.3 (anti-goals) and 11.2 (qualities), with screenshots on a low-end Android emulator at 1.0x and 1.3x font scale in the light theme (dark theme [Deferred], D16).

---

## 12. Open UX questions with recommended defaults

**Resolved by D17 (no longer open):** un-accept consequences; excused cancel once per 30 days; compensation base; compensation contact exception; auto-settle after 7 days; new-employer "Yes, I'm coming"; "Still coming?" at about 28 h; swapped-out worker to Standby with no penalty; posting lead time 120/60 min; backups default only when N is 3 or more; no photos; household jobs approximate only; 750 m circle and 2 km bands; ratings after completion; employer labels "New" and "Low reliability" only; emergency cancel flagged, not blocking.

| # | Question | Recommended default |
|---|---|---|
| 1 | New-employer gate: should the worker see the employer's number at acceptance (before "Yes")? | No. Unlock both together at "Yes, I'm coming", so a worker cannot call and leak their own number first. Address shows at acceptance. Founder to confirm |
| 2 | Does a worker who tapped "Yes" at K19 more than 28 h ahead still get K16? | Yes, it is the day-before check (D9.4); a no-reply on K16 adds the "No reply" flag but never re-locks a number |
| 3 | A worker accepted by a new employer less than 28 h before start | Gets K19 at once, no K16; the flag and swap logic use the K19 reply (nudge at +4 h) |
| 4 | When does "Swap in backup" become available to the employer? | When the worker is flagged "No reply" and a backup exists (flag time follows ARCHITECTURE). Do we allow it earlier for a waiting new-employer worker? |
| 5 | Queue position of a swapped-out worker on Standby | Back in the queue by original acceptance time, behind existing backups already promoted ahead of them. Needs a backend state |
| 6 | How many total people may a new employer book (N plus B)? | Current config is 5 in total. Stepper UI reads this from config. SPEC F30 says "Needed at most 5": align SPEC or counting rule |
| 7 | Rescue strip when N = 0 | No separate push; the cancel notice says "We will tell you if new work opens today". Do we later push when new same-day work appears? |
| 8 | Exact address window | UX defaults to the contact window (end + 48 h); SQL currently ends it at end + 6 h. Align |
| 9 | Late-cancel record window shown on K05/K07 | UX says 90 days; ARCHITECTURE refresh uses 180. Align (default 90) |
| 10 | Pay display | Fixed amount only; no ranges; no "Negotiable" |
| 11 | Gender or age filters in jobs | Not offered (legal risk); lawyer review before the real pilot |
| 12 | Invite specific seekers | Out of Stage 1 |
| 13 | Notification permission timing | In context after first apply or first post; battery-optimisation primer on Android after first accept |
| 14 | WhatsApp share of a job | [Deferred] in the pilot (no share button). Plain-text share may return later |
| 15 | Seeker radius default | 10 km, adjustable 2 to 25 km |
| 16 | Support channel | In-app Help with a WhatsApp support number plus FAQ cards |
| 17 | Employer Remind limits | Once per 2 hours per worker, config |
| 18 | Does a worker who never said "Yes" at job start still count as expected on E12? | Yes, the employer marks Came or No-show as normal |
| 19 | Promoted worker free decline window | 2 hours and only if more than 24 h before start; after that the normal cancel flow applies |
| 20 | Do we show "One cancel in 30 days is excused" in K13 before the cancel? | Yes, supportive and honest; revisit if it increases cancels |
| 21 | Should paid reminders go at completion + 24 h? | Yes, inside the contact window; the +3 day reminder then only offers Report |
| 22 | Slice 1: consent before the date of birth? | Yes, consent (S17) first, so the Privacy notice is shown before more personal data is asked. Lawyer to confirm at the DPDP review |
| 23 | Slice 1: what happens to a person who declines the terms? | Signed out; the unfinished account and number are removed within 24 hours; screen says so (S17). Lawyer to confirm |
| 24 | Slice 1: date of birth typed wrongly and already saved | Cannot be changed in the app (D19, F3). Support may correct it after checking an ID. Out of app |
| 25 | Slice 1: how does a household employer appear to workers? | **Superseded by D22 C10:** "Home in {area}" or "Private home"; the real name only to an accepted worker. Not the first name |
| 26 | Slice 1: a pin more than 40 km from Kottayam | Warn and allow; the launch area is Kottayam (D1) but blocking could stop a real nearby job. Revisit after the pilot |
| 27 | Slice 5b: a push for the other space | Opens a sheet "This is about your {space}. Switch to see it." with Switch and Not now. Never switches by itself (D19: the switch is deliberate) |
| 28 | Slice 1: lockout after 5 wrong codes | 15 minutes, kept by the server. The provider and hosted auth settings may decide the real number |
| 29 | Slice 1: a person who is under 18 now | Date and phone kept so they cannot retry with a different date; login works automatically after the 18th birthday. Lawyer to confirm retention |
| 30 | Slice 1: remember the phone number after log out? | No. Phones are often shared; nothing is prefilled |
| 31 | Slice 1: crash reports (D20) and analytics consent | Not asked as a separate box. Crash reports carry no names, numbers or exact places and are named in the Privacy notice; analytics stay off and opt-in later |
| 32 | Slice 1: changing the phone number | Not in the pilot. S10 says to write to support |
| 33 | Slice 1: after a plain switch, where does the user land? | The first tab of the new space (Jobs or My Posts), with the label colour change and a one-line snackbar |
| 34 | Slice 1: a badge on Me when the other side has news | No. The Me card only says set up or not set up; notices stay with their own space |
| 35 | Slice 2: how does the app know the employer tier (new or trusted), the posts left today and the lead time? | `get_me.employer` should return the tier (not returned today). Until then the app assumes the stricter new-employer lead (120 min) and cap (5), and never shows "posts left". Backend to add the tier, and a lead or horizon hint to `START_OUT_OF_RANGE` |
| 36 | Slice 2: how are requirement chips stored? | `requirements` is one text field. The app sends the chosen English phrases joined by "; " and the seeker screen splits on "; ". Backend confirms the text is screened |
| 37 | Slice 2: the profile address is sealed and not returned to the app, and `post_job` does not copy it, so a confirmed worker would get only the pin and the landmark | Backend copies the profile address into the job's sealed hint when the landmark is empty. Without it, the landmark is the only text a confirmed worker sees |
| 38 | Slice 2: how long does a first-job check take? | Copy says "less than a day", in one string. Founder to confirm what he can keep to while review is manual |
| 39 | Slice 2: a notification when a held job is released | Backend adds a type (for example `job_published`). Today only `job_held` and `job_removed` exist. Until then My Posts shows the changed pill and nothing is pushed |
| 40 | Slice 2: cancel a job when nobody is confirmed | Yes, in S2 (light E11, reason required, no fee text). A mistyped job otherwise holds one of the 3 open slots of a new employer with no way out. Edit stays in S5a |
| 41 | Slice 2: time picker | A list of 30-minute slots in a sheet. Finer times (for example 6:15) are not offered in the pilot |
| 42 | Slice 2: should the server enforce the pay floor? | No for the pilot: warn only (Rs 400 a day, Rs 60 an hour). The server stores any amount from Rs 1 to Rs 100000 |
| 43 | Slice 2: database check errors | A 2-letter title, an end before the start, or a pay above Rs 100000 would reach the user as a raw 23514 error. The phone prevents all three; backend to map them to stable codes anyway |
| 44 | Slice 2: does a text-blocked post count toward the 2 posts a day for a new employer? | Today yes (the count is kept when the call returns `POLICY`). Suggest the backend does not count a blocked post. Default now: it counts and the copy does not mention it |
| 45 | Slice 2: a second job while the first is still under review | Allowed, and also held (the server holds every job until one is released). The preview says so |
| 46 | Slice 2: starter pay chips and times per category | The values in 2.9.1 are placeholders from config. Founder to review before the pilot; none is below the floor |
| 47 | Slice 2: where do the one-time notes (first-job check, compensation, number unlock) appear? | On the preview, before posting, as plain rows. WHIMSY W08 puts them on the success screen; the success screen now shows only "Posted. We will tell you when people apply." |
| 48 | Slice 2: a job's location exposure after posting | `post_job` should return `location_exposure` so the app does not infer it for the preview and E07. Until then it is inferred from the employer's `location_exposure`, the place kind and the employer type |
| 49 | Slice 2: the landmark text | `address_hint` is not screened for phone numbers or links today. Backend to screen it, since a confirmed worker sees it and it is free text |
| 50 | Slice 3: the distance chips are 5, 10, 25 km and Anywhere in Kottayam (BACKLOG), but the profile distance can be 2 or 15 km (K01) | The value in force always shows. A profile distance outside the four is shown as one extra selected chip. The 2 and 15 km chips of the first draft are dropped |
| 51 | Slice 3: does the "Farther away" call keep the active filters? | Yes, same filters at 50 km, only at the default distance and only when fewer than 4 jobs are in range. The BACKLOG does not say; backend and PM to confirm |
| 52 | Slice 3: how does the app know "No jobs match" while the unfiltered feed has jobs (S3-23)? | It does not make a call to find out. The screen says "No jobs match" with "Clear all" whenever filters leave nothing; clearing may then show T1. PM to confirm no extra call is wanted |
| 53 | Slice 3: the BACKLOG acceptance S3-30 says "no apply button in S3"; D26 says a disabled "Applying opens soon" button | D26 wins: the button is shown disabled with the reason. The BACKLOG line needs the same wording |
| 54 | Slice 3: minimum pay amounts per pay type | Config, not in the BACKLOG: per day Rs 500, 700, 1000; per hour Rs 60, 100, 150; whole job Rs 1000, 3000, 5000. Founder to review with the pay chips of 2.9.1 |
| 55 | Slice 3: show the area name on an approximate job's card | Yes ("about 4 to 6 km, Nagampadam"). The area is public by D12 and section 6; the BACKLOG only requires the band |
| 56 | Slice 3: the rescue strip in S3 versus S5b | S3 groups rescue rows under "Same-day work for you" at the top (S3-08). The dismiss control, the end time rule and the push are S5b |
| 57 | Slice 3: the detail map circle (step 8) may be cut | Then the map block shows "Map not available." and the band, the area name and the lock lines carry the place. No drawn substitute graphic |
| 58 | Slice 3: where the business type is shown on the detail | A short line under the employer label, using the E01 type names, only for a business (`employer_business_type`; null for a household) |
| 59 | Slice 3: a cache under 10 minutes paints at once; an older cache shows a skeleton | As in the BACKLOG. An older cache is still used if the call then fails, up to 24 hours |

---

## 13. Deferred items register

Everything below is not built in the pilot (PRODUCT_SPEC section 12, D17). If an item appears elsewhere in this file it is tagged [Deferred].

| Item | UX ids / places | Pilot behaviour instead |
|---|---|---|
| Photos (seeker and job) | K01 photo, E09, 2.6, 2.10, 4.5 | Initials avatar; category icons only |
| Dark theme and theme setting | S11 row, 10.2, 11.6 | Light only; colours as tokens |
| Repost templates / one-tap repost | E04, 1.3, 3.4 step 8 | Blank E03 each time (last pay value remembered) |
| Intro cards (multi-card value intro) | 3.1 | S02 is one plain Welcome screen with one button; the cards are not built |
| Offline write queue | 3.5, 3.7, 10.4 | Cached reads only; writes need connection |
| Saved searches and job alerts | K11, K12, K04, 2.3 | Not shown |
| Seeker map | K03, 2.4 | List with distance bands |
| Data saver setting | S11, 3.5 | Not shown |
| Share-job button | 2.10, 3.3, 3.6 | Not shown |
| Malayalam | all | `docs/DEFERRED_MALAYALAM.md` |
| Employer pin picker | **not deferred** | E19, first needed in S1 (E01), reused in S2 (E03) |

---

## 14. Screen-to-slice table

Slice names follow BACKLOG v0.2 as read in REALITY_CHECK_v0.2 (S0 bootstrap and design foundation; S1 onboarding and profiles; S2 post a job; S3 feed and job detail; S4 apply, accept, backups, worker cancel, un-accept, contact and location; S5a employer cancel, complete, attendance, edit, compensation; S5b notifications, reminders, "Still coming?", rescue; S6 ratings, paid, reliability; S7 safety, reports, blocks, deletion; S8 admin and metrics). The BACKLOG is being revised in parallel; confirm the table against it and update both together.

| Screen | Name | Slice | Notes |
|---|---|---|---|
| S01 | Language pick | none | Retired (D5) |
| S02 | Welcome | S1 | One plain screen (the multi-card intro stays [Deferred]). Spec 2.1.1 |
| S03 | Phone entry | S1 | +91, 10 digits. Spec 2.1.2 |
| S04 | Code entry | S1 | Test code locally (D14). Spec 2.1.3 |
| S05 | Date of birth | S1 | Once only, confirm sheet. Spec 2.1.5. Terms moved out to S17 |
| S06 | Home space (role cards) | S1 | D19. Spec 2.1.7. Reuses the mode sheet card |
| S07 | Location primer (sheet) | S1 | Spec 2.1.8 |
| S08 | Area picker | S1 | Bundled area list. Spec 2.1.8. S3 adds change mode (current area chosen, "Change your area"), reached from the feed area row and from S10. Spec 2.18.6 |
| S17 | Terms and Privacy consent | S1 | Versions shown, declined and updated states. Spec 2.1.4 |
| S18 | Under 18 | S1 | Spec 2.1.6 |
| S20 | Me tab: space switch | S1 | Switch button and top-bar label rules (D19). Spec 2.1.11. The "Ready to hire?" prompt is later |
| S21 | One-time setup of the other space | S1 | Sheet plus K01 or E01 setup variant. Spec 2.1.12 |
| S22 | Log out dialog | S1 | Spec 2.1.13 |
| S23 | Terms and Privacy text | S1 | Bundled text; real legal text after lawyer review (BACKLOG) |
| S09 | Notifications (Alerts tab) | S5b | Empty state shell can ship earlier |
| S10 | Profile view/edit | S1 | Both spaces; read-only date of birth and phone. Spec 2.1.11. Reliability row added in S6 |
| S11 | Settings | S1 | Shell in S1 (the Me tab row only; no logic in slice 1); notification toggles S5b; blocked users and delete rows S7 |
| S12 | Report sheet | S7 | Report links shown earlier go to a stub until S7 |
| S13 | Blocked users | S7 | |
| S14 | Help / safety tips | S4 | Static content; first apply links to it |
| S15 | Delete account | S7 | |
| S16 | Reliability status | S6 | |
| K01 | Seeker profile setup | S1 | Name, area, optional skills and distance; setup variant for S21. No photo. Spec 2.1.9 |
| K02 | Jobs feed | S3 | Real feed from `nearby_jobs`: count line, chips, paging, pull to refresh, skeletons, 24 hour offline cache, thin-supply rule (Farther away) and states T1 to T5. Rescue group and order in S3; dismiss, end rule and push in S5b. Spec 2.18.2 and 2.18.4 |
| K03 | Jobs map | none | [Deferred] |
| K04 | Filter sheet | S3 | Day (Today, Tomorrow, Next 7 days, Pick a date), type of work from the categories table, pay type then optional minimum, distance (5, 10, 25 km, Anywhere in Kottayam). Applies on "Show jobs", no live count. Spec 2.18.3 |
| K05 | Job detail | S3 | Before-applying view on `get_job`: pay, time, place (map circle or exact point, with a text fallback), places, requirements, employer label, rating or New and business type, lock rows. No Verified tag. For founder test devices only. Apply button present and disabled with "Applying opens soon" until S4, which turns it on and adds the other CTA states. Report and block menu arrives with S7. Spec 2.18.7 |
| K06 | Apply sheet | S4 | |
| K07 | Employer public profile | S6 | Rating and fill stats; late-cancel count from S5a |
| K08 | My Jobs | S4 | Done chip and the owed strip (K15) in S5a, spec 2.20.7 and 2.20.8; rating and "I was paid" on Done jobs in S6 |
| K09 | Application detail | S4 | Contains the K19 card and cancel entry |
| K10 | Rate employer | S6 | |
| K11 | Saved searches | none | [Deferred] |
| K12 | Save search sheet | none | [Deferred] |
| K13 | Cancel my attendance | S4 | |
| K14 | "I was paid" prompt | S6 | |
| K15 | Compensation owed to me | S5a | Contact exception built here. Spec 2.20.7 |
| K16 | Still coming? | S5b | |
| K17 | Promoted from Standby | S4 | Push delivery in S5b |
| K18 | Re-confirm changed job | S5a | 12 hour answer, accept or leave with no penalty. Spec 2.20.4 |
| K19 | Yes, I'm coming | S4 | Needed for S4 contact acceptance criteria with new employers |
| E01 | Employer profile setup | S1 | Uses E19; approximate-location rule; setup variant for S21. Spec 2.1.10 |
| E02 | My Posts | S2 | Real data: loading, cache, empty, error, segments Active, Filled, Past. Applicant counts stay 0 until S4. Spec 2.9.7. (The app file comment calls this screen E07; E07 is the job detail) |
| E03 | Post a job | S2 | Smart defaults, steppers and cap rules, 30-minute time sheet, per-job location via E19, draft on the phone. Spec 2.9.1 |
| E04 | Repost picker | none | [Deferred] |
| E05 | Post preview and publish | S2 | Includes the success state with W08 (clear result only). Spec 2.9.3 and 2.9.4 |
| E06 | Post held for review | S2 | No delight. Approval via admin SQL until S8. Spec 2.9.5 |
| E07 | Employer job detail | S2 | Read only in S2, plus Cancel for a job with nobody confirmed (light E11). Edit (E10) and full cancel (E11) in S5a. Spec 2.9.7 and 2.20.2 |
| E08 | Applicant list | S4 | |
| E09 | Applicant profile | S4 | |
| E10 | Edit job | S5a | Spec 2.20.3 |
| E11 | Cancel job sheet | S2 light, S5a full | S2: reason only, for a job with nobody confirmed. S5a: tiers and owed amounts. Spec 2.20.5 |
| E12 | Mark attendance | S5a | Complete, 48 hour correction, auto-close. Spec 2.20.8 |
| E13 | Rate workers | S6 | |
| E14 | Un-accept worker | S4 | Tiers 2 and 3 and compensation go live in S5a. Spec 2.20.6 |
| E15 | Compensation owed | S5a | Contact exception, auto-settle. Spec 2.20.7 |
| E16 | Posting blocked | S2 minimal, S5a full | S2: static screen reached only by the `COMPENSATION_OWED` error. S5a: full screen with owed amounts, checked before the form opens. Spec 2.9.6 and 2.20.7 |
| E17 | Confirmation status | S5b | Remind, swap to Standby |
| E18 | Waiting for worker confirmation | S4 | Part of E08 (new-employer state) |
| E19 | Location pin picker | S1 | Reused unchanged in S2 for "Another place" (E03). Nudge buttons and area fallback. Spec 2.1.10 |

Every screen above maps to exactly one in-scope slice or is marked none with its deferral. Where a screen's states are completed by a later slice, the first slice builds it and the note says which slice finishes the state.

## 15. Slice 1 copy table (English, D5)

Rules applied to every string: grade 5 to 6, sentences of 16 words or fewer, active voice, "code" never "OTP", no "please", no exclamation marks (the two allowed ones are Confirmed and Promoted, which are not in slice 1), no emoji, no "Welcome", "Oops" or "Let's get started" (BRAND 2.5). Every string is a whole sentence in the strings file with placeholders, never joined from pieces. Voice per BRAND 2.2 and 2.3: onboarding is light and brisk; every error says what happened, what is safe and what to do, in plain words, and has no delight (WHIMSY 11). Keys marked **existing** are already in `mobile/lib/l10n` and keep their text unless "change" is stated. Placeholders: `{phone}` formatted as "+91 98765 43210", `{time}` a plain time left such as "0:40", "15 minutes" or "2 hours", `{area}` an area name, `{date}` such as "14 March 2001", `{version}` such as "1.0".

### 15.1 Common

| Key | English | Notes |
|---|---|---|
| commonContinue | Continue | Primary button on most onboarding screens |
| commonTryAgain | Try again | |
| commonRetry | Retry | Under skeletons and failed loads |
| commonClose | Close | |
| commonNoInternet | No internet | Slim banner heading |
| commonBackOnline | Back online | 2 s banner |
| commonNoInternetKept | No internet. Your details are still here. Connect and try again. | BRAND sample 20 |
| commonServerError | Something went wrong on our side. Your details are still here. Try again. | |
| commonSlow | Taking longer than usual. | After 8 s |
| commonSaving | Saving | Button loading text |
| commonLoading | Loading | existing |
| topBarBack | Back | existing |
| commonMasked | Employers see "{name}" until they confirm you. | Name helper; `{name}` is first name plus initial, computed |

### 15.2 S02 Welcome

| Key | English | Notes |
|---|---|---|
| welcomeTagline | Work near you. Today. | WHIMSY W01 |
| welcomeBody | Find day work near you. Or find workers for your shop, kitchen or farm. | |
| welcomeAge | For people 18 and older. | |
| welcomeCta | Continue with mobile number | |
| welcomeMade | Made in Kottayam | |
| welcomeSessionEnded | Your login ended. Enter your number to log in again. | Banner when a saved login stops working |

### 15.3 S03 Phone

| Key | English | Notes |
|---|---|---|
| phoneTitle | Your mobile number | |
| phoneBody | We send one SMS with a 6-digit code. We do not send ads. | |
| phoneLabel | Mobile number | |
| phoneHelper | 10 digits | The visible reason the button is off |
| phoneSemantics | Mobile number, country code plus 91, 10 digits | Accessibility label |
| phoneCta | Get code | |
| phoneSending | Sending code | |
| phoneErrStart | Mobile numbers start with 6, 7, 8 or 9. | Shown at the first digit |
| phoneErrLong | That is more than 10 digits. Check the number. | After paste |
| phoneErrWait | A code was sent a moment ago. Try again in {time}. | |
| phoneErrLimit | Too many codes for this number. Try again in {time}. | |
| phoneErrSms | We could not send the code. Try again in a minute. | |

### 15.4 S04 Code

| Key | English | Notes |
|---|---|---|
| otpTitle | Enter the 6-digit code | |
| otpSentTo | Sent to {phone} | |
| otpWrongNumber | Wrong number? | Text button |
| otpSemantics | (existing, "6 digit code, {count} entered") | existing |
| otpError | That code is not right. Try again. | existing |
| otpTriesLeft | {count, plural, =1{1 try left} other{{count} tries left}} | Shown under the error |
| otpChecking | Checking the code | |
| otpVerified | Code verified | Spoken only |
| otpExpired | This code ran out. Get a new one. | |
| otpLocked | Too many wrong codes. Try again in {time}. | |
| otpResendIn | Resend code in {time} | |
| otpResend | Get a new code | |
| otpResendA11yStart | You can ask for a new code in 60 seconds. | Spoken only |
| otpResendA11yReady | You can ask for a new code now. | Spoken only |
| otpResent | New code sent. Use the newest code. | |
| otpNotReceived | Did not get the code? | Link and help sheet title |
| otpHelpCheck | Check that {phone} is your number. | |
| otpHelpWait | Codes can take up to a minute. Wait, then ask for a new one. | |
| otpHelpLater | Still nothing? Try again later. | |
| otpVerify | Verify | |
| otpOffline | No internet. Your code is still here. Connect and try again. | |
| otpServerError | Something went wrong on our side. Your code is still here. Try again. | |

### 15.5 S17 Terms and Privacy, S23 text viewer

| Key | English | Notes |
|---|---|---|
| consentTitle | Before you start | |
| consentIntro | {appName} helps workers and employers find each other. | |
| consentPoint1 | We are not the employer. | |
| consentPoint2 | You and the employer settle pay directly. | D3 |
| consentPoint3 | We keep your details to run the app. The Privacy notice tells you how. | |
| consentTermsCheck | I accept the Terms of use. | Not pre-ticked |
| consentPrivacyCheck | I agree to the Privacy notice. | Not pre-ticked |
| consentVersion | Version {version}, {date} | Under each check |
| consentReadTerms | Read the Terms of use | |
| consentReadPrivacy | Read the Privacy notice | |
| consentTickBoth | Tick both boxes to continue. | Visible reason |
| consentCta | Agree and continue | |
| consentDecline | Not now | |
| consentUpdatedTitle | We updated our terms | Returning user, newer version |
| consentUpdatedBody | Read the new version, then agree to keep using the app. | |
| consentStale | We updated the terms while you read. Read them again. | |
| consentDeclinedTitle | You need to agree to use the app | |
| consentDeclinedBody | We cannot make an account without your agreement. We will remove your number from our system. | Subject to open question 23 |
| consentDeclinedBack | Go back and read | |
| legalLoadError | Could not open this text. Try again. | |
| legalVersionLine | Version {version}, {date} | Top of S23 |

### 15.6 S05 Date of birth, S18 Under 18

| Key | English | Notes |
|---|---|---|
| dobTitle | Your date of birth | |
| dobIntro | We ask once, to check that you are 18 or older. | |
| dobDay / dobMonth / dobYear | Day / Month / Year | Labels above the boxes |
| dobHintDay / dobHintMonth / dobHintYear | DD / MM / YYYY | Hints inside the boxes |
| dobWhyTitle | Why we ask | Info note heading |
| dobWhyBody | Find My Work is for people 18 and older. We use your date of birth only to check your age. Other people never see it. You cannot change it later. | `{appName}` placeholder |
| dobCta | Continue | |
| dobErrIncomplete | Enter the day, month and year. | |
| dobErrDate | That date does not exist. Check the day and month. | |
| dobErrFuture | That date has not happened yet. Check the year. | |
| dobErrYear | Check the year. | |
| dobConfirmTitle | Is this right? | |
| dobConfirmDate | {date} | Month spelled out |
| dobConfirmBody | You cannot change your date of birth after this. | |
| dobConfirmYes | Yes, save it | |
| dobConfirmNo | Change it | |
| under18Title | You must be 18 or older | |
| under18Body | Find My Work is for people 18 and older. We cannot make an account for you now. You can use the app once you turn 18. Log in again then. | |
| under18Cta | Log out | |

### 15.7 S06 Home space (role cards), top-bar label

| Key | English | Notes |
|---|---|---|
| spaceTitle | What do you want to do first? | |
| modeSeekerTitle | I want work | existing |
| modeSeekerBody | Find jobs near me | existing |
| modeEmployerTitle | I'm hiring | existing |
| modeEmployerBody | Post a job, free | existing |
| spaceNote | You can use the other side later. Open Me and tap the switch button. | **Replaces** modeSwitchNote ("You can switch any time.") |
| spacePick | Pick one to continue. | Visible reason |
| spaceGroupSemantics | Choose where to start, 2 choices | Spoken only |
| modeSeeker | Finding work | existing; top-bar label text |
| modeEmployer | Hiring | existing; top-bar label text |
| spaceLabelSemantics | Current side: {space} | Top-bar label is read as text, not as a button |
| onboardingLeaveTitle | Leave sign up? | Dialog on back from S17, S05, S06 |
| onboardingLeaveBody | You can finish later. You will need a new code to log in. | |
| onboardingLeaveStay | Stay | |
| onboardingLeaveGo | Leave | |

### 15.8 S07 and S08 Area

| Key | English | Notes |
|---|---|---|
| areaPrimerTitle | Find jobs near you | |
| areaPrimerBody | We use your location once to find your area. We save the area, not your exact spot. | |
| areaPrimerUse | Use my location | |
| areaPrimerChoose | Choose my area myself | |
| areaFinding | Finding your area | |
| areaFailed | We could not find your location. Choose your area. | |
| areaFar | You seem to be outside Kottayam. Choose an area. | |
| areaDenied | Choose your area to see jobs near you. | |
| areaPickerTitle | Choose your area | |
| areaPickerHelper | Pick the junction nearest you: Collectorate, Baker Junction, Nagampadam or Thirunakkara. | WHIMSY EE05 |
| areaPickerNeed | Choose an area to continue. | Visible reason |
| areaSave | Save area | |
| areaLoadError | Could not load the areas. Try again. | Only if the list is served |
| areaGroupSemantics | Choose your area, {count} choices | Spoken only |

### 15.9 K01 Seeker profile

| Key | English | Notes |
|---|---|---|
| seekerProfileTitle | Your details | |
| seekerNameLabel | Your name | |
| seekerNameHelper | Employers see "{name}" until they confirm you. | Uses commonMasked |
| seekerNameErrEmpty | Enter your name. | |
| seekerNameErrChars | Use letters only. | |
| seekerNameErrLong | That name is too long. Use up to 40 letters. | |
| seekerNameErrReserved | This name cannot be used. Enter your own name. | |
| seekerAreaLabel | Your area | |
| seekerAreaNone | Choose your area | |
| seekerAreaHelper | We save your area, not your exact spot. | |
| seekerSkillsLabel | Skills | |
| seekerSkillsHelper | Optional. Pick up to 5. | |
| seekerSkillsMax | You can pick up to 5. | Visible when 5 are picked |
| seekerSkillsSemantics | Skills, optional, pick up to 5, {count} picked | Spoken only |
| skillWaiter / skillKitchen / skillWorkshop / skillVehicle / skillShop / skillDelivery / skillEvent / skillLoading / skillFarm / skillCleaning / skillOther | Waiter or catering / Kitchen helper / Workshop helper / Vehicle helper / Shop helper / Delivery / Event work / Loading / Farm work / Cleaning / Other | The 11 categories of 2.5 in worker words |
| seekerRadiusLabel | How far will you go? | |
| seekerRadiusHelper | Optional. You can change this later. | |
| seekerRadiusKm | {km} km | Chips 2, 5, 10, 15, 25 |
| seekerNeed | Enter your name and choose your area to continue. | Visible reason |

### 15.10 E01 Employer profile, E19 Pin picker

| Key | English | Notes |
|---|---|---|
| employerProfileTitle | Your hiring details | |
| employerNameLabel | Business or your name | |
| employerNameHelper | Workers see this name on your jobs. | |
| employerNameHelperHome | Workers see "Home in {area}", not your name. | Household or "my home" on. Changed in v0.5 (D22 C10); `{area}` is the chosen area |
| employerNameErrEmpty | Enter a name. | |
| employerNameErrLong | That name is too long. Use up to 60 letters. | |
| employerTypeLabel | What kind of employer are you? | |
| employerTypeHotel / Caterer / Workshop / Shop / Farm / Events / Household / Other | Hotel or restaurant / Caterer / Workshop / Shop / Farm / Event organiser / Household / Other | |
| employerTypeNeed | Pick one. | |
| employerAddressLabel | Address | |
| employerAddressHelper | Street, building and area. | |
| employerAddressErr | Enter your address. | |
| employerPinLabel | Pin on the map | |
| employerPinNone | Set the pin | |
| employerPinSet | Pin set near {area} | |
| employerPinErr | Set the pin to continue. | |
| employerHomeSwitch | This place is also my home | |
| employerNotePremises | Workers will see this address before they apply. | |
| employerNoteHome | Workers see only an approximate area until you confirm them. Your exact address stays private. | D12 |
| employerNoteEachJob | Each job can use its own place when you post. | Caterer, Event organiser, Other |
| employerNoteReview | Your first job is checked before workers see it. This usually takes a short while. | D17 |
| employerNeed | Fill in the name, kind, address and pin to continue. | Visible reason |
| pinTitle | Set your location | |
| pinHelp | Move the map so the pin is on your door. | |
| pinUseMine | Use my current location | |
| pinNear | Near {area} | |
| pinConfirm | Confirm location | |
| pinLoading | Map is loading | |
| pinTilesFail | The map did not load. You can choose your area instead. | |
| pinChooseArea | Choose my area instead | |
| pinFinding | Finding your location | |
| pinPermission | Location is off for this app. Move the map by hand. | |
| pinGpsFail | We could not find your location. Move the map by hand. | |
| pinInexact | Your location is not exact. Move the pin to your door. | |
| pinFar | This is outside Kottayam. Find My Work works in Kottayam for now. | |
| pinNudge | Move pin with buttons | |
| pinMoveNorth / pinMoveSouth / pinMoveEast / pinMoveWest | Move north / Move south / Move east / Move west | Each moves 50 m |
| pinZoomIn / pinZoomOut | Zoom in / Zoom out | |
| pinSemantics | Map. The pin is near {area}. | Live |

### 15.11 S20 Me, S21 Setup, S22 Log out, S10 Profile

| Key | English | Notes |
|---|---|---|
| meYouAreFinding | You are finding work | existing |
| meYouAreHiring | You are hiring | existing |
| meSwitchToHiring | Switch to hiring | existing; button when Hiring is set up |
| meSwitchToFinding | Switch to finding work | existing; button when Finding work is set up |
| meSetupHiring | Set up hiring | Button when Hiring is not set up |
| meSetupFinding | Set up finding work | Button when Finding work is not set up |
| spaceCardHiring | Hiring side | Card title |
| spaceCardFinding | Finding work side | Card title |
| spaceCardNotSet | Not set up yet. Set up takes about a minute. | |
| spaceCardReady | Set up and ready. | |
| spaceKeptApart | The two sides are kept apart. You cannot apply to your own jobs. | |
| spaceNowHiring | You are now hiring. | Snackbar after a plain switch |
| spaceNowFinding | You are now finding work. | Snackbar after a plain switch |
| spaceSwitchedA11y | Now {space}. {firstTab}. | Spoken only |
| setupTitleHiring | Set up hiring | Sheet and screen title |
| setupTitleFinding | Set up finding work | |
| setupIntro | This takes about a minute. Your number and age are already saved. | |
| setupSavedLine | Your number and age are already saved. | Line at the top of the setup screens |
| setupStart | Start setup | |
| setupLater | Not now | |
| setupSave | Save and switch | Button on the setup screens |
| setupSavedHiring | Saved. You are now hiring. | Snackbar |
| setupSavedFinding | Saved. You are now finding work. | Snackbar |
| setupLeaveTitle | Leave setup? | Dialog |
| setupLeaveBody | What you typed will not be saved. | |
| setupLeaveStay | Keep editing | |
| setupLeaveGo | Leave | |
| meLogout | Log out | existing; text button |
| logoutTitle | Log out? | Dialog |
| logoutBody | You will need a new code to log in again. Your profile and jobs stay saved. | |
| logoutConfirm | Log out | |
| logoutStay | Stay logged in | |
| profileDobRow | Date of birth | S10 read-only |
| profileDobValue | Saved. It cannot be changed. | |
| profilePhoneRow | Mobile number | S10 read-only |
| profilePhoneValue | {phone}. Verified. | |
| profilePhoneHelp | To change your number, write to support. | |
| profileSave | Save changes | |
| profileSaved | Changes saved. | Snackbar |

Notes for engineering: `modeSwitchNote` is retired (replaced by `spaceNote`); `modeSheetTitle` is no longer used by any screen. The strings above must be added to the ARB file, with `{appName}` read from the single config token (D10).

### 15.12 Accessibility checks that apply to the whole slice

These repeat the per-screen notes (2.1.1 to 2.1.13) as a test list for the slice finish gate (D16):
1. At 1.0x, 1.3x and 2.0x text scale, every S1 screen: no clipped text, no overlapping controls, the primary button visible, no horizontal scrolling.
2. TalkBack walkthrough of the full new-user path S02 to K02 and the full employer path S02 to E02, finishing every screen with only swipe and double tap, including E19 with the nudge buttons and no drag.
3. The code field accepts the SMS Retriever fill and a paste, and both are announced; TalkBack never reads the digits as six separate fields.
4. Every error and every disabled primary button has its reason as visible text, not colour and not dimming alone.
5. The top-bar space label reads as text, never as a button, and has no touch target.
6. Reduce-motion on: W01 and W02 become instant, the shake on a wrong code is dropped, nothing else changes.
7. Grayscale screenshot: selected cards, chips and radio rows are told apart by the check and the border, not by colour.

---

Next steps: UI Designer step from section 11 (tokens and components), then a usability test with 5 seekers and 5 employers in Kottayam on low-end Android phones before the post-a-job, K19 and cancel flows are locked.

---

## 16. Slice 2 copy table (English, D5)

Same rules as section 15: grade 5 to 6, 16 words or fewer, active voice, no "please", no exclamation marks, no emoji, whole sentences with placeholders, never joined from pieces. Voice per BRAND 2.2 and 2.3: the form is brisk and businesslike; every error says what happened, what is safe and what to do; the held and error screens have no delight (WHIMSY 11). Keys marked **existing** are in `mobile/lib/l10n/app_en.arb`. Placeholders: `{lead}` a plain time ("2 hours", "1 hour"), `{time}` a clock time ("4:00 PM"), `{area}` an area name, `{total}`, `{booked}`, `{count}`, `{n}` numbers, `{floor}` and `{max}` rupee amounts without the "Rs", `{category}` the category name, `{date}` such as "Sat 23 Nov", `{radius}` metres (750).

### 16.1 E03 form

| Key | English | Notes |
|---|---|---|
| postTitle | Post a job | existing |
| postWhatWork | What work? | existing |
| postCategoryHelper | Pick the closest kind of work. We fill in the rest. | |
| postFilledFrom | Filled in from {category}. Change anything. | Once, after the first fill |
| postCategoryErr | Pick a kind of work. | |
| postJobTitle | Title | existing |
| postJobTitleHint | Waiter / server | existing; the hint changes with the category (table in 2.9.1, keys postTitleHint_<slug>) |
| postTitleHint_catering_waiter / kitchen_helper / workshop_assistant / automotive_helper / shop_assistant / delivery / event_staff / loading_unloading / farm_field / cleaning / other | Waiter / server; Kitchen helper; Workshop assistant; Vehicle workshop helper; Shop assistant; Delivery helper; Event helper; Loading and unloading; Farm worker; Cleaning helper; Say the job in a few words | One key per category |
| postTitleErrShort | Enter a title with at least 3 letters. | |
| postTitleErrLong | That title is too long. Use up to 80 letters. | |
| postWhen | When | existing |
| timeToday / timeTomorrow | Today / Tomorrow | existing |
| postDatePick | Pick a date | |
| postDateHelper | You can post up to 60 days ahead. | |
| postTodayLate | Too late to post for today. | Reason under the disabled Today chip |
| postStarts | Starts | |
| postEnds | Ends | |
| postStartSheet | Start time | |
| postEndSheet | End time | |
| postSlotSelected | Selected | |
| postSlotTooSoon | Too soon | Word on a disabled slot |
| postSlotTomorrow | {time} tomorrow | Row after midnight |
| postLeadHelper | New employers can post at least {lead} ahead. | Trusted employers get the same string with their lead time |
| postEndsNextDay | Ends tomorrow at {time} | |
| postEndErr | Pick an end time after the start time. | |
| postStartErrSoon | Start time is too soon. The earliest is {time}. | |
| postUseEarliest | Use {time} | Button |
| postStartErrFar | That is too far ahead. Pick a date within 60 days. | |
| postPay | Pay | existing |
| postPayHintChip | Rs {amount} | existing |
| postPayHelper | One fixed amount. No ranges. | |
| postPayTypeLabel | Pay is | |
| postPayDay | per day | |
| postPayHour | per hour | |
| postPayFixed | for the whole job | |
| postPayErrEmpty | Enter the pay. | |
| postPayErrMax | That is too high. Enter up to Rs {max}. | |
| postPayWarnDay | This is less than Rs {floor} a day. Workers may skip it. You can still post. | Warning, not an error |
| postPayWarnHour | This is less than Rs {floor} an hour. Workers may skip it. You can still post. | Warning |
| postWorkersNeeded | Workers needed | existing |
| postBackups | Backup workers | existing |
| postBackupsNote | Backups cover no-shows. They are told only if needed. | existing |
| postCapLine | You can book {total} people in total. {booked} booked. | existing |
| postCapReached | You have reached the limit of {total} people for new employers | existing; add a final full stop in the file |
| postBackupsAutoNote | Backups set to {n}: new employers can book {total} people in total | existing; add a full stop |
| postBackupsLowerFirst | Lower backups first to add more workers. | When Needed plus is off |
| postCountsAnnounce | {needed} workers needed. {backups} backups. | Spoken only |
| stepperIncrease / stepperDecrease | More {label} / Fewer {label} | existing |
| postWhere | Where | |
| postWhereSaved | My saved place | |
| postWhereOther | Another place | |
| postWhereNear | Near {area} | |
| postWhereChange | Change place | |
| postKindLabel | What kind of place is it? | |
| postKindBusiness | A business or shop | |
| postKindHome | A home or private place | |
| postKindErr | Pick one. | |
| postExpoExact | Workers see this place on the map before they apply. | |
| postExpoFirst | Your first job shows an area. After we check it, a business can show its exact place. | |
| postExpoApprox | Workers see only an area until you confirm them. Your exact address stays private. | Same as employerNoteHome |
| postHintLabel | Landmark or directions (optional) | |
| postHintHelper | Only workers you confirm see this. We delete the exact place 7 days after the job. | |
| postHintErrLong | Use up to 200 letters. | |
| postDetails | Details and requirements | Section header |
| postDetailsSummary | {count, plural, =0{No requirements} =1{1 requirement} other{{count} requirements}} | Closed summary line after the text |
| postDescLabel | Details | |
| postDescHelper | Do not add phone numbers or links. Workers get your contact after you confirm them. | Always shown |
| postDescErrLong | That is too long. Use up to 2000 letters. | |
| postReqLabel | Good to know | Chip group |
| postReqExperience | Experience needed | |
| postReqTransport | Own transport | |
| postReqNeat | Neat clothes | |
| postReqLift | Can lift heavy things | |
| postReqTools | Own tools | |
| postReqFood | Food provided | |
| postReqLate | Can work late | |
| postFixCount | {count, plural, =1{Fix 1 thing to continue} other{Fix {count} things to continue}} | Top banner |
| postPreview | Preview and post | existing |
| postDraftBack | Your draft is back. | |
| postDraftStartOver | Start over | |
| postDraftSaved | Draft saved on this phone. | Snackbar |
| postDraftDateGone | Your date had passed. Pick a new date. | |

### 16.2 E05 Preview, success, held

| Key | English | Notes |
|---|---|---|
| previewTitle | Check your job | |
| previewIntro | This is how workers see it. | |
| previewAreaLine | Area near {area} | Approximate place |
| previewNearLine | Near {area} | Exact place |
| previewNeeded | {count, plural, =1{1 worker needed} other{{count} workers needed}} | |
| previewBackups | {count, plural, =0{No backups} =1{1 backup} other{{count} backups}} | |
| previewLandmarkNote | Only confirmed workers see this. | Under the landmark row |
| previewNoteFirst | Your first job is checked before workers see it. This usually takes less than a day. | Same text as heldUsually plus the lead-in; first post only |
| previewNoteStillChecked | Jobs from new employers are checked until your first job is cleared. | Second job while the first is under review |
| previewNoteComp | Pay is settled directly with workers. If you cancel late, you may owe them compensation. | First post only |
| previewNoteNumberNew | You see a worker's number after they tap "Yes, I'm coming". | New employer |
| previewNoteNumberTrusted | You see a worker's number as soon as you confirm them. | Trusted employer |
| previewStale | The start time is now too soon. | Replaces the button |
| previewChangeTime | Change time | |
| previewPost | Post job | |
| previewPosting | Posting | |
| previewEdit | Edit | |
| postedTitle | Posted. | W08 |
| postedBody | We will tell you when people apply. | W08 |
| postedSeePosts | See my posts | |
| postedAnother | Post another job | |
| postedSpoken | Job posted. | Spoken only |
| heldTitle | We are checking your job | E06, no delight |
| heldBody | We check the first job of every new employer before workers see it. Your job is saved. | |
| heldUsually | This usually takes less than a day. We will tell you when it is done. | Time lives in this one string |
| heldNoRepost | You do not need to post it again. | |
| heldSeePosts | See my posts | |
| heldBanner | Under review. Workers cannot see this job yet. | E07 banner |
| notifHeldTitle | We are checking your job | Push and Alerts row |
| notifHeldBody | We will tell you when workers can see it. | |
| notifReleasedTitle | Your job is up | Needs a type (open question 39) |
| notifReleasedBody | Workers near you can see it now. | |
| notifRemovedTitle | We could not put your job up | job_removed |
| notifRemovedBody | Open the app to see what to change. | |
| postsReleasedBanner | Your job is up. | My Posts, until the next visit |

### 16.3 Errors (2.9.2)

| Key | English | Notes |
|---|---|---|
| postErrLead | Start time is too soon. New employers can post at least {lead} ahead. The earliest is {time}. | START_OUT_OF_RANGE |
| postErrHorizon | That is too far ahead. Pick a date within 60 days. | START_OUT_OF_RANGE, far |
| postErrRate | You have reached today's limit for new jobs. Try again tomorrow. Your job is saved here. | RATE_LIMITED |
| postErrActive | You have {count} open jobs. Cancel one to post another. | TOO_MANY_ACTIVE_JOBS |
| postErrPolicy | We cannot post this job as written. Change the title or details and try again. | POLICY |
| postErrMarked | Check this text. | Under a marked field |
| postErrNewSlots | New employers can book {total} people in total. Lower the numbers. | NEW_EMPLOYER_LIMIT slots |
| postErrNewHours | New employers can post jobs up to {hours} hours long. Shorten the time. | NEW_EMPLOYER_LIMIT hours |
| postErrCounts | Check the number of workers and backups. | INVALID_COUNTS |
| postErrArea | This place is outside Kottayam. Find My Work works in Kottayam for now. Choose another place. | OUTSIDE_PILOT_AREA |
| postErrProfile | Finish your hiring details first. | EMPLOYER_PROFILE_REQUIRED |
| postErrProfileCta | Set up hiring | |
| postErrSlow | We are not sure the job was sent. Tap Post job again. It will not post twice. | Timeout |
| commonNoInternetKept | No internet. Your details are still here. Connect and try again. | existing, offline and network failure |
| commonServerError | Something went wrong on our side. Your details are still here. Try again. | existing, INVALID_PAYLOAD and 5xx |
| owedTitle | You cannot post right now | E16 minimal |
| owedBody | A worker is owed money for a job you cancelled late. You can post again when they say they got it. | |
| owedCta | How this works | S5a: "See who is owed" |

### 16.4 My Posts, job detail, cancel

| Key | English | Notes |
|---|---|---|
| navMyPosts | My Posts | existing |
| myPostsSegActive / Filled / Past | Active / Filled / Past | |
| myPostsEmptyTitle | Post your first job | |
| myPostsEmptyBody | It is free. It takes about a minute. | |
| myPostsEmptyCta | Post a job | |
| myPostsEmptySeg | Nothing here yet. | |
| myPostsLoadError | We could not load your posts. Retry. | Button "Retry" is commonRetry |
| myPostsUpdated | Updated {time} ago | |
| statusOpen | Open | Pill |
| statusHeld | Under review | Pill |
| statusFilled | Filled | Pill |
| statusCancelled | Cancelled | Pill |
| statusEnded | Ended | Pill |
| postsConfirmedOf | Confirmed {done} of {total} | existing |
| postsPendingCount | {count} waiting | existing |
| jobDetailNoEdit | Need to change something? Cancel this job and post it again. | While no workers |
| jobDetailCancelSupport | To cancel this job, contact support. | Confirmed workers, before S5a |
| jobDetailPosted | Posted {date} | |
| cancelButton | Cancel job | Danger |
| cancelTitle | Cancel this job? | |
| cancelBody | Workers will not see it any more. It costs you nothing because no one is confirmed. | |
| cancelReasonLabel | Why are you cancelling? | |
| cancelReasonNone | I do not need workers now | no_longer_needed |
| cancelReasonWeather | Bad weather | weather |
| cancelReasonVenue | The place is not available | venue_unavailable |
| cancelReasonElsewhere | I found someone else | found_worker_elsewhere |
| cancelReasonEmergency | Medical or family emergency | emergency |
| cancelReasonOther | Another reason | other |
| cancelNeedReason | Choose a reason to continue. | Visible reason while off |
| cancelKeep | Keep job | |
| cancelDone | Job cancelled. | Snackbar |
| cancelErrState | This job cannot be cancelled now. | INVALID_STATE |
| cancelErrNotFound | We could not find this job. | NOT_FOUND |

### 16.5 Slice 2 accessibility checks (in addition to 2.9.8)

1. Every stepper change is spoken once as one sentence, including the note that moved a backup.
2. A disabled "+" always has its reason as visible text, not only a grey button.
3. Pay warnings and status pills carry an icon and a word.
4. Success, held and error banners are live regions; none has a timed element; none plays a haptic except the W08 `lightImpact`.
5. At 200 percent no screen in 2.9 clips, overlaps or scrolls sideways.

## 17. Slice 3 copy table (English, D5)

Rules as in sections 15 and 16: grade 5 to 6, sentences of 16 words or fewer, active voice, no "please", no exclamation marks, no emoji, no "Oops" or "Sorry", every string a whole sentence with placeholders, never joined from pieces. Errors say what happened, what is safe and what to do, and have no delight. Placeholders: `{area}` an area name, `{time}` a time ago such as "10 minutes ago", `{count}` a number, `{km}` kilometres, `{amount}` rupees, `{name}` a category name, `{date}` such as "Sat 28 Nov". **existing** means the key is already in `mobile/lib/l10n/app_en.arb`. Category names come from `categories.label_en`; the existing `category*` keys remain only as the fallback (S3-91).

### 17.1 Feed header, chips, cards

| Key | English | Notes |
|---|---|---|
| jobsHeader | Work near you. Today. | existing |
| feedAreaNear | Near {area} | Area row |
| feedAreaChange | Change area | Button |
| feedCount | {count, plural, =1{1 job} other{{count} jobs}} | Count line, only when the page is not full |
| filterToday | Today | existing |
| filterTomorrow | Tomorrow | |
| filterNext7 | Next 7 days | **change**: replaces the existing `filterThisWeek` ("This week") |
| feedChipWorkType | Work type | |
| feedChipWorkTypeMany | {name} +{count} | |
| feedChipDistance | Within {km} km | |
| feedChipDistanceAny | Anywhere in Kottayam | |
| feedChipFilters | Filters {count} | Shown as "Filters" with no number when 0 |
| feedRescueHeader | Same-day work for you | Rescue group header |
| feedDayToday / feedDayTomorrow | Today / Tomorrow | Day headers; may reuse the format helper |
| jobDistanceKm | {km} km | existing |
| jobDistanceBand | about {low} to {high} km | existing |
| jobDistanceBandUnder | under {high} km | First band; spoken: "under {high} kilometres" |
| jobDistanceBandOver | over {low} km | Last band; spoken: "over {low} kilometres" |
| feedPlaceLine | {distance}, {area} | |
| jobSpotsLeft | {count, plural, =1{1 spot left} other{{count} spots left}} | existing |
| jobBackupSpotsLeft | {count, plural, =1{1 backup spot left} other{{count} backup spots left}} | |
| jobBackupPill | Backup spots | |
| jobStartingSoon | Starting soon | existing |
| statusNew | New | existing |
| feedNewSpoken | New, no ratings yet | |
| feedEmployerFallback | Employer | Only if the label is missing |
| feedCardHint | Opens job details | Accessibility hint |
| snackDetailLater | (remove) | The mock-only snackbar goes with the mock feed |
| emptyFeedTitle, emptyFeedBody | (remove) | Replaced by 17.3 |

### 17.2 Loading, paging, refresh, offline, errors

| Key | English | Notes |
|---|---|---|
| feedLoading | Loading jobs | One spoken label for the skeleton group |
| feedLoadingMore | Loading more jobs | Footer |
| feedMoreError | Could not load more jobs. | Footer, with commonRetry |
| feedLoadMoreButton | Load more jobs | Screen reader and switch path |
| feedEnd | You have seen all jobs. | End marker |
| feedOfflineCached | Saved list from {time}. You are offline. | Info banner |
| feedRefreshFailed | We could not refresh. Your list is still here. | Warning banner, with commonRetry |
| feedOfflineTitle | No internet | No cache |
| feedOfflineBody | Connect to see jobs near you. | |
| feedErrorTitle | We could not load jobs | |
| feedErrorBody | Your area and filters are saved. Try again. | |
| commonSlow | Taking longer than usual. | existing |
| commonRetry | Retry | existing |
| commonBackOnline | Back online | 2 s |
| feedResultsNone | No jobs found. | Live announcement |
| feedResultsCount | {count, plural, =1{1 job found.} other{{count} jobs found.}} | Live announcement |
| feedResultsMore | {count} jobs found. More load as you scroll. | Live announcement |
| feedRefreshAction | Refresh jobs | Screen reader action |
| feedNoAreaTitle | Choose your area | No saved area |
| feedNoAreaBody | Pick the town nearest you to see jobs. | |
| feedNoAreaCta | Choose area | Opens S08 |

### 17.3 Thin supply (T1 to T5)

| Key | English | Notes |
|---|---|---|
| thinNoneTitle | No jobs open right now | T1 |
| thinNoneBody | Employers add jobs through the week. | T1 |
| thinNoneRefresh | Refresh | T1 primary |
| thinNoneArea | Change area | T1 secondary (may reuse feedAreaChange) |
| thinCloseTitle | No jobs close to you right now | T2 |
| feedFartherTitle | Farther away | Section header (T2, T3) |
| feedFartherNote | Jobs within 50 km. Check the travel cost before you apply. | Under the header |
| thinRangeTitle | No jobs within {km} km | T4 |
| thinRangeBody | Jobs may be open farther away. | T4 |
| thinRangeCta | Show farther | T4; sets Anywhere in Kottayam |
| thinFilteredTitle | No jobs match | T5 |
| thinFilteredBody | Try fewer filters. | T5 |
| thinFilteredClear | Clear all | T5 |
| thinFilteredWeek | See the next 7 days | T5 with Today on |

### 17.4 Filter sheet (K04)

| Key | English | Notes |
|---|---|---|
| filterTitle | Filter jobs | |
| filterClose | Close filters | Accessibility label of the X |
| filterDayTitle | Day | |
| filterDayAny | Any day | |
| filterDayPick | Pick a date | Opens the built-in picker |
| filterDayNext7Helper | Next 7 days means today and the next 6 days. | |
| filterWorkTitle | Type of work | |
| filterWorkHelper | Pick as many as you like. | |
| filterPayTitle | Pay | |
| filterPayAny | Any pay | |
| filterPayDay | Per day | |
| filterPayHour | Per hour | |
| filterPayJob | Whole job | |
| filterPayMinTitle | At least | |
| filterPayMinAny | Any amount | |
| filterPayMinChip | Rs {amount} | |
| filterPayHelper | Pick how the job pays first. The amount compares only with that kind of pay. | |
| filterDistTitle | Distance | |
| filterDistChip | {km} km | |
| filterDistHelper | Measured from the middle of {area}. | |
| filterApply | Show jobs | Primary |
| filterClear | Clear all | Text button |
| filterCountSpoken | {count, plural, =0{No filters on} =1{1 filter on} other{{count} filters on}} | |

### 17.5 Change area (S08 change mode)

| Key | English | Notes |
|---|---|---|
| areaChangeTitle | Change your area | |
| areaChangeBody | Jobs are measured from the middle of your area. We never use your exact location. | |
| areaChangeNeed | Choose a different area to save. | Visible reason while off |
| areaChangeDone | Area changed to {area}. | Snackbar |
| areaSave | Save area | existing |
| commonServerError, commonNoInternetKept | (existing) | Shared failure lines |

### 17.6 Job detail (K05)

| Key | English | Notes |
|---|---|---|
| workerJobDuration | {hours, plural, =1{1 hour} other{{hours} hours}} | |
| workerJobEndsNext | Ends tomorrow at {time} | |
| workerJobPlaceTitle | Place | |
| workerJobPlaceExact | Near {area} | |
| workerJobPlaceExactDistance | {distance} from your area | |
| workerJobPlaceApprox | Area near {area} | |
| workerJobPlaceApproxBody | The place is somewhere in this area. | |
| workerJobPlaceApproxSpoken | Map. Area near {area}. The place is somewhere in this area. | Map label |
| workerJobDistanceFrom | Distance is from the middle of {area}. | |
| workerJobLockApprox | Exact address after you are confirmed | |
| workerJobLockApproxWhy | This keeps the employer's home private. | First view only |
| workerJobLockExact | Landmark and directions after you are confirmed | |
| workerJobLockedSpoken | Locked. {text} | |
| workerJobMapUnavailable | Map not available. | Tiles failed |
| workerJobWalk | Under 1 km. You can walk it. | EE10, exact jobs under 1 km |
| workerJobPlacesTitle | Places | |
| workerJobPlaces | {needed} workers needed. {left, plural, =1{1 spot left.} other{{left} spots left.}} | |
| workerJobBackups | {count, plural, =1{1 backup spot left.} other{{count} backup spots left.}} | |
| workerJobStandby | All places are taken. Backup spots are open. Backups are called if a place opens. | Backups-only job |
| workerJobGoodToKnow | Good to know | |
| workerJobAbout | About the job | |
| workerJobShowMore / workerJobShowLess | Show more / Show less | After 8 lines |
| workerJobEmployer | Employer | |
| workerJobEmployerType | {type} | Business type, non-household only; names as in E01 |
| workerJobNoRatings | No ratings yet | |
| workerJobPhoneLocked | Phone numbers are shared after you are confirmed. | Lock row |
| workerJobPayNote | Pay is settled directly with the employer, outside the app. | |
| workerJobApply | Apply | Button |
| workerJobApplyReason | Applying opens soon. | S3 only; removed in S4 |
| workerJobUnavailableTitle | This job is no longer available | |
| workerJobUnavailableBody | It may be filled, cancelled or already started. | |
| workerJobBack | Back to jobs | |
| workerJobOffline | Connect to see the full details. | Under the card fields, with commonRetry |
| workerJobLoadError | We could not load this job. Try again. | |

### 17.7 Slice 3 accessibility checks (in addition to 2.18.9)

1. TalkBack walk of K02 with 3 cards, a filter change and a refresh: each card is one stop, day headers and "Farther away" can be jumped, the result count is announced once.
2. Walk K04 and S08 change mode with swipe and double tap only; every chip reads its state.
3. Walk K05 for one exact and one approximate job: the map is read as a sentence, lock rows read "Locked", the disabled Apply reads its reason.
4. At 200 percent text, run T1 to T5 and K05: nothing clips and nothing scrolls sideways except the chip row.
5. With animations off, the skeleton does not pulse, the pull line does not travel and the drawing does not move.
6. Search the accessibility tree of K02 and K05 for a coordinate, a phone number, a street, a landmark, a household's real name and the word "Verified": none may be present.

## 18. Slice 4 copy table (English, D5)

Rules as in sections 15 to 17: grade 5 to 6, sentences of 16 words or fewer, active voice, no "please", no exclamation marks (one exception, `bookingConfirmedTitle`, DS 5.21), no emoji, no "Oops" or "Sorry", every string a whole sentence with placeholders. Errors say what happened, what is safe and what to do, and have no delight. Placeholders: `{name}` first name and initial ("Arun K."), `{first}` first name only, `{title}` job title, `{time}` a time ago, `{when}` such as "Mon 9 PM", `{count}`, `{n}` a queue number, `{amount}` and `{cap}` rupees, `{backup}` a backup's name, `{number}` a phone number (only in `contactFallbackBody`). **existing** means the key is already in `mobile/lib/l10n/app_en.arb`. Until the Backend Architect confirms them, error codes named here are proposals (2.19.8).

### 18.1 K05 bar and K06 Apply sheet

| Key | English | Notes |
|---|---|---|
| workerJobApply | Apply | existing |
| workerJobApplyBackup | Apply as backup | |
| workerJobApplyReason | (remove) | "Applying opens soon." goes |
| workerJobBackupLine | All places are taken. If a place opens, backups are called in order. | Above Apply as backup |
| workerJobAppliedLine | You applied. Waiting for the employer. | Pending |
| workerJobWithdraw | Withdraw application | |
| workerJobConfirmedLine | You are confirmed for this job. | |
| workerJobStandbyLine | You are on standby, number {n}. | |
| workerJobOpenBooking | Open my booking | |
| workerJobNotSelected | Not selected for this job. | |
| workerJobClosedLine | Applications for this job are closed. | Also the dimmed button hint |
| workerJobStartedLine | This job has started. | |
| workerJobEndedLine | This job has ended. | |
| workerJobCancelledLine | This job was cancelled. | |
| applyTitle | Apply for {title} | |
| applyBackupNote | All places are taken now. You apply as a backup. | |
| applyNoteTitle | Tell the employer (optional) | |
| applyNoteReach | I can reach on time | Chip |
| applyNoteExperience | I have experience | Chip |
| applyNoteBike | I have a bike | Chip |
| applyNumberNote | Your phone number is shared only if the employer confirms you. | Always |
| applyPayNote | Pay is settled directly with the employer, outside the app. | First apply only |
| applyClash | You already have a job at this time. If both employers confirm you, only one can stay. | Only when true |
| applySend | Send application | Primary |
| applyNotNow | Not now | Text button |
| applySentTitle | Application sent | |
| applySentBody | We will show the answer in My Jobs. Pull down there to check. | |
| applySeeJobs | See my jobs | |
| applyBackToJobs | Back to jobs | |
| applyAlready | You already applied to this job. | |
| applyErrOffline | No internet. Your application was not sent. Connect and try again. | |
| applyErrFull | This job just filled up. | `JOB_FULL` |
| applyErrClosed | Applications for this job are closed. | `APPLICATIONS_CLOSED` |
| applyErrServer | Something went wrong on our side. Your application was not sent. Try again. | |
| withdrawTitle | Withdraw your application? | |
| withdrawBody | You can apply again if there is still room. | |
| withdrawConfirm | Withdraw | Serious button |
| withdrawKeep | Keep application | |
| withdrawDone | Application withdrawn. | Snackbar |
| applicationChanged | This application has already changed. | |

### 18.2 K08 My Jobs

| Key | English | Notes |
|---|---|---|
| navMyJobs | My Jobs | existing |
| myJobsChipConfirmed | Confirmed {count} | Count omitted at 0 |
| myJobsChipPending | Pending {count} | |
| myJobsChipStandby | Standby {count} | |
| myJobsChipClosed | Closed | |
| myJobsEmptyTitle | No jobs yet | Replaces the S3 "empty until slice 4" text |
| myJobsEmptyBody | Jobs you apply for show here. | |
| myJobsEmptyCta | Find jobs | |
| myJobsEmptyChip | Nothing in {chip} right now. | |
| myJobsLoadError | We could not load your jobs | |
| myJobsLoadErrorBody | Try again. | |
| myJobsOfflineTitle | No internet | |
| myJobsOfflineBody | Connect to see your jobs. | |
| myJobsSaved | Saved list from {time}. You are offline. | |
| myJobsRefreshFailed | We could not refresh. Your list is still here. | |
| myJobsUpdated | Updated | The neutral dot's word |
| myJobsUpdatedSpoken | My jobs updated. | Live announcement |
| myJobsNowConfirmed | {title} is now confirmed. | Live announcement |
| stubPending | Applied {time}. | |
| stubPendingFull | All places are taken now. You may be added as a backup. | Pending and the job is now full |
| stubConfirmedAsk | Tap to tell the employer you are coming. | |
| stubConfirmedDone | You told the employer you are coming. | |
| stubPromoted | A place opened and you moved up. | |
| stubStandbyFirst | You are first in line. | |
| stubStandbyN | You are number {n} in line. If a place opens, you move up. | |
| stubStandbySwapped | The employer is covering this spot. You are on standby. | S5b flag |
| stubNotSelected | Not selected. | |
| stubWithdrew | You withdrew. | |
| stubLeftStandby | You left standby. | |
| stubICancelled | You cancelled this booking. | |
| stubRemoved | The employer removed you from this job. This does not affect your reliability. | |
| stubJobCancelled | This job was cancelled. | |
| stubJobEnded | Job ended. | |
| statusStandbyN | Standby #{n} | Pill |
| leaveStandby | Leave standby | Text button |

### 18.3 K09 Booking, "Yes, I'm coming", address, contact

| Key | English | Notes |
|---|---|---|
| bookingTitle | My booking | Top bar |
| bookingConfirmedTitle | You are confirmed! | The single exclamation (DS 5.21) |
| bookingPendingLine | Applied {time}. Waiting for the employer. | |
| bookingStandbyContact | Contact opens if a place opens for you. | |
| bookingComingButton | Yes, I'm coming | Primary; same label on K08 |
| bookingComingHelp | Tap to tell the employer you are coming. Some employers see your number only after you tap. | Under the button |
| bookingComingHint | Tells the employer you will be there. | Accessibility hint |
| bookingComingDone | You told the employer you are coming. | With the time |
| bookingComingOffline | No internet. Not sent. Connect and try again. | |
| bookingEmployer | Employer | |
| bookingAddress | Address | |
| bookingDirections | Directions | |
| bookingAddressHidden | Address hidden. | After the window |
| bookingAddressLocked | Locked. Address after you are confirmed. | Spoken only |
| bookingContact | Contact | |
| contactCall | Call {first} | Button; uses the employer's first word of the label |
| contactWhatsApp | WhatsApp {first} | Button |
| contactUntil | You can call until {when}. | |
| contactUseNote | Use this number only for this job. | |
| contactClosed | Contact closed. Phone numbers are shared only until 48 hours after the job. | |
| contactDenied | Contact is not available now. | Fetch denied |
| contactHeld | Contact is not available right now. | Held job, no reason |
| contactOffline | No internet. Connect and try again. | |
| contactLoadError | We could not load the contact details. Try again. | |
| contactFallbackTitle | Number | Sheet title |
| contactFallbackBody | We could not open the phone app. The number is {number}. | The only place a number is written |
| contactFallbackCopy | Copy number | |
| contactFallbackClose | Close | |
| bookingOffline | Connect to see the address and contact details. | |
| bookingLoadError | We could not load this booking. Try again. | |
| bookingPayNote | Pay is settled directly with the employer, outside the app. | |

### 18.4 K13 Cancel my booking, leaving standby

| Key | English | Notes |
|---|---|---|
| cancelBookingButton | Cancel my booking | |
| cancelBkTitle | Cancel your booking? | |
| cancelBkEarly | More than 24 hours away. This is an early cancel. Your reliability drops a little. | |
| cancelBkLate | Less than 24 hours away. This is a late cancel. Your reliability drops more. The employer may not find someone in time. | |
| cancelBkPlain | If you cancel less than 24 hours before the start, it counts as a late cancel. | Fallback when the read fails |
| cancelBkDeadline | Cancel before {when} to count as early. | |
| cancelBkExcusedGeneral | Your first cancel in any 30 days does not count against you. | |
| cancelBkExcusedThis | This is your first cancel in 30 days. It will not count against you. | |
| cancelBkReason | Why are you cancelling? | |
| cancelBkReasonEmergency | Medical or family emergency | Flagged |
| cancelBkReasonUnsafe | I feel unsafe | Flagged |
| cancelBkReasonTransport | Transport problem | |
| cancelBkReasonJob | Got another job | |
| cancelBkReasonOther | Other | |
| cancelBkReview | We will review this. | Under the two flagged reasons |
| cancelBkNeedReason | Choose a reason to continue. | Visible reason while off |
| cancelBkKeep | Keep my booking | |
| cancelBkConfirm | Cancel booking | Serious |
| cancelBkDoneExcused | Booking cancelled. The employer has been told. This cancel did not affect your reliability. | Snackbar |
| cancelBkDoneEarly | Booking cancelled. The employer has been told. Your reliability drops a little. | |
| cancelBkDoneLate | Booking cancelled. The employer has been told. Your reliability will drop. Attend jobs to build it back. | |
| cancelBkDoneReview | Booking cancelled. The employer has been told. We will review this. | |
| cancelBkOffline | No internet. Your booking is not cancelled. Connect and try again. | |
| cancelBkClosed | This booking is already closed. | |
| leaveStandbyTitle | Leave standby? | |
| leaveStandbyBody | You will leave the waiting list. This does not affect your reliability. | |
| leaveStandbyConfirm | Leave standby | |
| leaveStandbyStay | Stay on standby | |

### 18.5 Employer: My Posts, E07, E08

| Key | English | Notes |
|---|---|---|
| postsWaiting | {count} waiting | Card and E07 |
| postsSeeApplicants | See applicants | E07 button |
| postsSeeApplicantsWaiting | See applicants, {count} waiting | |
| postsCancelApplied | {count, plural, =1{1 person has applied. They will see that the job was cancelled.} other{{count} people have applied. They will see that the job was cancelled.}} | Added to the cancel sheet |
| applicantsCounts | Confirmed {confirmed} of {needed}. Backups {backups} of {limit}. | Header |
| applicantsFullBackupsOpen | All places are taken. Backups are open. | |
| applicantsChipPending | Pending {count} | |
| applicantsChipConfirmed | Confirmed {count} | |
| applicantsChipBackups | Backups {count} | |
| applicantsChipClosed | Closed | |
| applicantsEmptyTitle | No applicants yet | W10 |
| applicantsEmptyBody | Workers who apply show here. | |
| applicantsEmptyChip | Nothing in {chip} right now. | |
| applicantsLoadError | We could not load your applicants | |
| applicantsOffline | No internet. Connect to see your applicants. | |
| applicantsUpdatedSpoken | Applicants updated. | Live announcement |
| applicantJobsDone | {count, plural, =1{1 job done} other{{count} jobs done}} | Hidden at 0 |
| applicantApplied | Applied {time}. | |
| applicantLockNew | Number opens after you accept and they say they are coming. | New employer |
| applicantLockTrusted | Number opens when you accept. | Trusted employer |
| applicantAccept | Accept | existing |
| applicantAcceptBackup | Accept as backup | |
| applicantAcceptBackupNote | All places are taken. This worker becomes a backup. | |
| applicantReject | Reject | existing |
| applicantFull | Spots and backups are full. | Disabled reason |
| applicantAccepting | Accepting {name} | |
| applicantRejecting | Rejecting {name} | |
| applicantSending | Sending in 5 seconds. | Snackbar |
| applicantUndo | Undo | |
| applicantAcceptedNew | {name} is confirmed. You see their number after they say they are coming. | Snackbar |
| applicantAcceptedTrusted | {name} is confirmed. You can call them now. | Snackbar |
| applicantAcceptedBackup | {name} is a backup. If a confirmed worker cancels, they take the place. | Snackbar |
| applicantRejected | {name} was not selected. | Snackbar |
| applicantErrFull | Places changed while you were deciding. We updated the list. | |
| applicantErrUnavailable | {name} cannot take this job right now. Choose someone else. | `SEEKER_UNAVAILABLE` |
| applicantErrJob | You cannot accept for this job now. | Held, removed, started |
| applicantErrGone | This application is no longer there. | |
| applicantErrOffline | No internet. Your choice was not sent. Connect and try again. | |
| applicantWaiting | Waiting for {first} to confirm. | E18 |
| applicantWaitingHelp | You see their number after they say they are coming. | |
| applicantSaidYes | Said yes | |
| applicantBackupNumber | Backup #{n} | Pill |
| applicantBackupContact | Contact opens if a place opens. | |
| backupsHeader | Backups wait in order. If a confirmed worker cancels, the first backup takes the place. Backups cannot see your phone number. | Backups chip |
| backupsOn | Backups are on for this job. | First-time line |
| backupsHow | How backups work | Link |
| backupsGotIt | Got it | |
| closedNotSelected | {name}, not selected | |
| closedCancelled | {name}, cancelled | No kind, no reason |
| closedRemoved | {name}, you removed them | |
| workerCancelledNote | {name} cancelled. | Updated line |
| backupMovedUp | {backup} moved up. | Updated line |
| swapButton | Swap in {backup} | S5b flag |
| swapTitle | Swap in {backup}? | |
| swapBody | {name} moves to standby. No cost to you and no effect on their reliability. {backup} takes the place. | |
| swapConfirm | Swap | |
| swapKeep | Keep {name} | |

### 18.6 E14 Remove a worker

| Key | English | Notes |
|---|---|---|
| removeButton | Remove from job | |
| removeTitle | Remove {name} from this job? | |
| removeTier0 | Free to remove. {name} will be told. No cost to you. | 24 hours or more |
| removeTier1 | This is under 24 hours before the start. It is recorded on your profile. You do not pay {name}. | 8 to under 24 hours |
| removeTier2 | This is under 8 hours before the start. It is recorded on your profile. You may owe {name} Rs {amount}, a quarter of the pay, up to Rs {cap}. You pay them directly. You cannot post new jobs until they say they received it. | 2 to under 8 hours; live in S5a |
| removeTier3 | This is under 2 hours before the start. It is recorded on your profile. You may owe {name} Rs {amount}, half of the pay, up to Rs {cap}. You pay them directly. You cannot post new jobs until they say they received it. | Live in S5a |
| removeTierOff | It is too close to the start to remove {name} here. Contact support. | Tiers 2 and 3 while the S5a flag is off |
| removeTierChanged | This changed because time passed. | |
| removeWhy | Why? | |
| removeReasonNotResponding | Not responding | |
| removeReasonElsewhere | Found someone else | |
| removeReasonAsked | Worker asked to cancel | |
| removeReasonChanged | Job details changed | |
| removeReasonEmergency | Emergency | |
| removeReasonOther | Other | |
| removeEmergencyNote | We will review this. You may not have to pay. | S5a |
| removeToldNote | {first} will be told. They are not blamed and their reliability is not affected. | |
| removeBackupNote | {backup} moves up to take the place. | |
| removeNoBackup | Nobody is on standby. The place opens again for new workers. | |
| removeNeedReason | Choose a reason to continue. | |
| removeConfirm | Remove {name} | Tiers 0 and 1 |
| removeConfirmOwe | Remove and owe Rs {amount} | Tiers 2 and 3 |
| removeKeep | Keep {name} | |
| removeDoneBackup | {name} removed. {backup} moved up. | Snackbar |
| removeDoneOpen | {name} removed. The place is open again. | Snackbar |
| removeErrCancelled | {name} already cancelled. | |
| removeErrStarted | This job has started. You cannot remove workers now. | |

### 18.7 Alerts and shared

| Key | English | Notes |
|---|---|---|
| alertsEmptyTitle | No alerts yet | Both spaces, replaces the mock rows (S4-Q26) |
| commonNoInternetKept | (existing) | Shared failure line |
| commonServerError | Something went wrong on our side. | existing |
| commonRetry, commonSlow | (existing) | |
| commonClose | Close | |

### 18.8 Slice 4 accessibility checks (in addition to 2.19.10)

1. TalkBack walk of K05 in each bar state: the line and the button read as one group and the dimmed Apply reads its reason.
2. Walk K06 with swipe and double tap: toggle phrases read their state, the sent state takes focus.
3. Walk K08 with three cards (Pending, Confirmed before Yes, Standby): each card is one stop, the Yes button is its own action, a refresh announces once.
4. Walk K09 as Confirmed before and after Yes: the contact buttons read the employer's name and the deadline line is read.
5. Walk K13 and E14 at tier 0 and tier 1: the tier or kind text is read before the choices.
6. Walk E08 with a Pending, a Confirmed (Waiting) and a Backup card: no number, id or area is read, the undo snackbar is announced.
7. At 200 percent text run K05 bar, K06, K08, K09, K13, E07, E08 and E14: nothing clips and nothing scrolls sideways except chip rows.
8. With animations off, none of W03, W04, W05, W07 or the undo line moves.
9. Search the accessibility tree of K08, K09, E07 and E08 for a phone number, an applicant area, an id, a coordinate and the words "new employer", "trusted" and "Verified": none may be present.


---

## 19. Slice 5a copy table (English, D5)

Rules as in sections 15 to 18: grade 5 to 6, sentences of 16 words or fewer, active voice, no "please", no exclamation marks, no emoji, no "Oops" or "Sorry", every string a whole sentence with placeholders. These are no-delight screens (WHIMSY 11): errors say what happened, what is safe and what to do. Placeholders: `{name}` first name and initial ("Arun K."), `{first}` first name only, `{title}` job title, `{when}` such as "Sat 9 PM", `{day}` "today", "tomorrow" or "Sat 23 Nov", `{count}`, `{amount}`, `{total}`, `{cap}`, `{base}` and `{old}`, `{new}` rupees or formatted values, `{hours}` and `{km}` config values, `{employer}` the employer label, `{backup}` a backup's name, `{mark}` "Came" or "No-show". **existing** means the key is already in `mobile/lib/l10n/app_en.arb`. **removed** means the key is deleted. Error codes named here are proposals until the Backend Architect confirms them (2.20.11).

### 19.1 E02 attention strip and E07 (own post)

| Key | English | Notes |
|---|---|---|
| attnOwe | You owe Rs {total}. Posting is paused. | E02 strip, opens E15 |
| attnMark | {title} needs attendance. | E02 strip, opens E12 |
| attnMore | {count} more | After two rows |
| pillNeedsAttendance | Needs attendance | Pill on ended, uncompleted job |
| pillDone | Done | Pill, completed job |
| pillAutoClosed | Closed automatically. | Card line on an auto-closed job |
| cardOwe | You owe Rs {amount} | Card line on a cancelled job with money owed |
| editButton | Edit job | E07 |
| cancelJobButton | Cancel job | existing |
| e07SeeAttendance | See attendance | |
| e07MarkAttendance | Mark who came | |
| e07Started | This job has started. | |
| e07NeedsAttendanceBody | The job has ended. Mark who came by {when}. After that it closes by itself and nobody is marked. | |
| e07Completed | Job completed. You can change attendance until {when}. | |
| e07AttendanceClosed | Attendance is closed. | |
| e07AutoClosed | Closed automatically. Attendance was not marked. | |
| e07ChangePending | {count, plural, =1{1 worker still needs to accept your change. Answer due {when}.} other{{count} workers still need to accept your change. Answer due {when}.}} | Banner |
| e07CancelledOwe | You cancelled this job. You owe Rs {total} in total. | |
| e07CancelledFree | You cancelled this job. | |
| e07CancelledReview | You cancelled this job. We are checking it. | |
| e07SeeOwed | See who is owed | Button |
| e07HeldNoEdit | You cannot edit a job while it is under review. | |
| jobDetailNoEdit | (removed) | S2 line |
| jobDetailCancelSupport | (removed) | S2 line |

### 19.2 E10 Edit job

| Key | English | Notes |
|---|---|---|
| editTitle | Edit job | |
| editChanged | Changed | The tag and its spoken word |
| editNothingChanged | Nothing changed yet. | Shown by the off Review button |
| editReview | Review changes | |
| editLockedApplied | Locked because workers have applied. To change it, cancel the job and post again. | Category, pay type |
| editLockedTime | Date and time cannot change within 24 hours of the start. | |
| editNeededFloor | You cannot go below {count}. That many workers are confirmed. | |
| editBackupFloor | You cannot go below {count}. That many backups are waiting. | |
| editPayRaiseOnly | You can raise the pay. You cannot lower it because workers are confirmed. | |
| editPlaceLimit | You can move the place up to {km} km. Workers are confirmed. | |
| editDiscardTitle | Discard your changes? | |
| editDiscardBody | Your changes are not saved. | |
| editDiscard | Discard | |
| editKeep | Keep editing | |
| editFieldTitle | Title | Diff labels |
| editFieldDescription | Description | |
| editFieldRequirements | Requirements | |
| editFieldPay | Pay | |
| editFieldDay | Day | |
| editFieldTime | Time | |
| editFieldPlace | Place | Shows "Changed", never the old address |
| editFieldNeeded | Workers needed | |
| editFieldBackups | Backups | |
| editDiffRow | {field}, was {old}, now {new} | Spoken form |
| editMaterialTag | Workers answer again | Beside a material field |
| editSheetTitle | Save these changes? | |
| editSheetPlain | Workers will see the new details. Nobody is asked to answer again. | |
| editSheetNobody | Nobody has been accepted yet, so nobody needs to answer. | |
| editSheetReconfirm | {count, plural, =1{{name} must say yes again within {hours} hours, or before the job starts if that is sooner.} other{{count} confirmed workers must say yes again within {hours} hours, or before the job starts if that is sooner.}} | |
| editSheetDue | Answers are due {when}. | |
| editSheetReleased | Anyone who says no, or does not answer, is released. This does not affect their reliability. The next backup takes the place. | |
| editSheetBackups | Backups are told about the change. They do not need to answer. | |
| editSheetApplied | People who applied will see the new details and can withdraw. | |
| editSave | Save changes | |
| editSaved | Job updated. | Snackbar |
| editSavedAsk | Job updated. Confirmed workers were asked to answer by {when}. | Snackbar |
| editErrConflict | This job was changed somewhere else. We loaded the latest. Your changes are kept. Check them and save again. | `VERSION_CONFLICT` |
| editErrPayLower | You cannot lower the pay because workers are confirmed. | `PAY_REDUCTION_BLOCKED` |
| editErrPlace | You cannot move the place more than {km} km because workers are confirmed. | `LOCATION_MOVE_BLOCKED` |
| editErrNeeded | Workers needed cannot be lower than the {count} confirmed. | |
| editErrTimeLocked | Date and time cannot change within 24 hours of the start. | `TIME_LOCKED` |
| editErrStarted | This job has started. You cannot edit it now. | |
| editErrText | This text cannot be published. Change it and try again. | POLICY style result |
| editErrOffline | No internet. Your changes are not saved. Connect and try again. | |
| editErrServer | Something went wrong on our side. Your changes are not saved. Try again. | |

### 19.3 K18 Re-confirm, K08 stubs, E08 lines

| Key | English | Notes |
|---|---|---|
| reconfirmTitle | Job changed | |
| reconfirmLine | The employer changed this job. Choose by {when}. | |
| reconfirmLineStart | The employer changed this job. Choose before it starts. | When the start is the earlier limit |
| reconfirmWhat | What changed | |
| reconfirmPay | Pay was {old}. Now {new}. | Formatted pay with type |
| reconfirmDay | Day was {old}. Now {new}. | |
| reconfirmTime | Time was {old}. Now {new}. | |
| reconfirmPlace | The place changed. The new address is below. | No old address |
| reconfirmAccept | Accept the changes | Primary |
| reconfirmAcceptHelp | You stay on this job with the new details. This also tells the employer you are coming. | |
| reconfirmDecline | I cannot come | Serious |
| reconfirmDeclineHelp | You leave this job. This does not affect your reliability. | |
| reconfirmClash | You have another job at the new time. You can only choose I cannot come. | Accept off |
| reconfirmDeclineTitle | Leave this job? | Sheet |
| reconfirmDeclineBody | The employer is told that you cannot come. This does not affect your reliability. | |
| reconfirmDeclineConfirm | Leave this job | Serious |
| reconfirmDeclineKeep | Go back | |
| reconfirmDoneAccept | You accepted the changes. | Snackbar and card line |
| reconfirmDoneDecline | You left the job. This did not affect your reliability. | Snackbar |
| reconfirmErrOffline | No internet. Your answer was not sent. Connect and try again. | |
| reconfirmErrGone | This change was already answered. | |
| reconfirmErrExpired | The time to answer has passed. You were released from this job. This does not affect your reliability. | |
| reconfirmLoadError | We could not load the changes. Try again. | |
| reconfirmOffline | Connect to see what changed. | |
| reconfirmButton | Review changes | Card button |
| myJobsNeedsAnswer | {count, plural, =1{My Jobs, 1 needs your answer} other{My Jobs, {count} need your answer}} | Spoken tab label |
| myJobsAnswerNeeded | {title}: your answer is needed. | Live announcement |
| stubChanged | The employer changed this job. Choose by {when}. | Confirmed card, button above |
| stubChangedStart | The employer changed this job. Choose before it starts. | |
| stubChangedAccepted | You accepted the changes. | |
| stubChangedInfo | The employer changed this job. | Standby and Pending cards |
| stubReleasedDeclined | You left this job after it changed. This does not affect your reliability. | Closed |
| stubReleasedNoAnswer | You were released because you did not answer in time. This does not affect your reliability. | Closed |
| stubReleasedChanged | You were released from this job after it changed. This does not affect your reliability. | Fallback |
| applicantWaitingChange | Asked to accept the change. Answer due {when}. | E08 Confirmed card |
| applicantAcceptedChange | Accepted the change. | |
| closedReleasedChange | {name}, released after the change | E08 Closed, no reason |

### 19.4 E11 Cancel job (full) and E14 additions

| Key | English | Notes |
|---|---|---|
| cancelJobTitle | Cancel {title}? | |
| cancelJobStarts | Starts {when} | |
| cancelJobTold | {count, plural, =1{1 confirmed worker will be told.} other{{count} confirmed workers will be told.}} | |
| cancelJobBackups | {count, plural, =1{1 backup is told. It does not affect them.} other{{count} backups are told. It does not affect them.}} | |
| cancelTier0 | Free to cancel. Workers will be told. No cost to you. | |
| cancelTier1 | This is under 24 hours before the start. It is logged on your profile. You do not pay the workers. | |
| cancelTier2 | This is under 8 hours before the start. You will owe each confirmed worker Rs {amount}, a quarter of the pay, up to Rs {cap}. You pay them directly. You cannot post new jobs until each worker says they received it. | |
| cancelTier3 | This is under 2 hours before the start. You will owe each confirmed worker Rs {amount}, half of the pay, up to Rs {cap}. You pay them directly. You cannot post new jobs until each worker says they received it. | |
| cancelRecord | Repeated late cancels show as "Cancels late" on your profile. | Tiers 1 to 3 |
| cancelBaseHourly | For hourly jobs the pay counts up to 8 hours. | Hourly jobs only |
| cancelPerWorker | {name} Rs {amount} | Row |
| cancelShowAll | Show all {count} workers | |
| cancelTotal | {count, plural, =1{Total Rs {total} for 1 worker} other{Total Rs {total} for {count} workers}} | |
| cancelWhy | Why are you cancelling? | |
| cancelReasonNotNeeded | I do not need workers now | existing |
| cancelReasonWeather | Bad weather | existing |
| cancelReasonVenue | The place is not available | existing |
| cancelReasonElsewhere | I found someone else | existing |
| cancelReasonEmergency | Medical or family emergency | existing; flagged |
| cancelReasonOther | Another reason | existing |
| cancelEmergencyNote | We will review this. You may not have to pay. Until we decide, you can still post jobs. | Tiers 2 and 3 |
| cancelEmergencyIf | If we decide you owe it: Rs {amount} each, Rs {total} in total. | |
| cancelEmergencyUsed | Emergency reviews are used up for now. The normal amount applies. | `emergency_available` false |
| cancelNeedReason | Choose a reason to continue. | |
| cancelKeep | Keep the job | |
| cancelConfirmFree | Cancel job | Tiers 0 and 1, emergency |
| cancelConfirmOwe | Cancel job and owe Rs {total} | Tiers 2 and 3 |
| cancelChanged | This changed because time passed. | |
| cancelDoneFree | Job cancelled. | Snackbar, tier 0 |
| cancelDoneLate | Job cancelled. It is logged on your profile. | Tier 1 |
| cancelDoneOwe | Job cancelled. You owe Rs {total}. | E15 top line |
| cancelDoneReview | Job cancelled. We will review this. | |
| cancelErrStarted | This job has started. You cannot cancel it now. | |
| cancelErrState | This job cannot be cancelled now. | existing |
| cancelErrOffline | No internet. Your job is not cancelled. Connect and try again. | |
| cancelErrLoad | We could not load the cost of cancelling. Try again. | Preview failed |
| removeTierOff | (removed) | S4 key, tiers 2 and 3 are live |
| removeDoneOwe | {name} removed. You owe Rs {amount}. | Snackbar |
| removeSeeOwed | See who is owed | Snackbar action |
| removeDoneReview | {name} removed. We will review this. | Emergency |

### 19.5 E15, E16 and K15 (compensation)

| Key | English | Notes |
|---|---|---|
| compEmployerTitle | Pay your workers | E15 |
| compEmployerTotal | You owe Rs {total} in total. | |
| compEmployerNote | You pay each worker directly. They tell us when they receive it. | |
| compPostingPaused | Posting is paused until every worker shows Received. | |
| compRecordLine | Workers see "Cancels late" on your jobs. | Only when the band applies |
| pillCancelsLate | Cancels late | Pill, K05 employer block and Me row |
| statusOwed | Owed Rs {amount} | existing |
| compRowJob | {title}, {when} | Group heading |
| compIPaid | I paid | |
| compIPaidTitle | Did you pay {name} Rs {amount}? | Sheet |
| compIPaidBody | We will ask {first} to confirm. We do not check payments. | |
| compIPaidYes | Yes, I paid | |
| compIPaidNo | Not yet | |
| compWaitingWorker | Waiting for {first} to confirm. | |
| compAutoNote | If {first} does not answer by {when}, this closes by itself. | |
| compReceived | Received | Pill |
| compAutoClosed | Closed automatically on {when}. | |
| compReview | We are checking this cancel. It does not stop you posting. | |
| compNumberLocked | {first} has not shared their number. They can call you. | |
| compContactClosed | Contact closed. | |
| compEmptyTitle | You owe nothing right now. | |
| compEmptyBody | Amounts you owe after a late cancel show here. | |
| compLoadError | We could not load what you owe. | |
| compOffline | No internet. Connect to see what you owe. | |
| compErrState | This amount has already changed. | |
| compErrOffline | No internet. Not sent. Connect and try again. | |
| owedTitle | You cannot post right now | existing (E16) |
| owedBody | {count, plural, =1{You owe Rs {total} to 1 worker for a job you cancelled late. You can post again when they say they received it.} other{You owe Rs {total} in total to {count} workers for jobs you cancelled late. You can post again when each one says they received it.}} | Replaces the S2 text |
| owedMore | {count} more | After three rows |
| owedExisting | Your existing posts stay as they are. Your draft is saved. | |
| owedCta | See who is owed | existing key, new text |
| compWorkerHeader | Owed to you | K15 |
| compWorkerCancelled | {employer} cancelled {title}, {when}. | |
| compWorkerRemoved | {employer} removed you from {title}, {when}. | |
| compOwedLine | Owed, to be paid directly by employer | The BACKLOG wording |
| compEmployerSaysPaid | {employer} says they paid you. | |
| compReceivedButton | I received it | |
| compReceivedTitle | Did you get Rs {amount}? | Sheet |
| compReceivedBody | Say yes only if you have the money. We do not check payments. | |
| compReceivedYes | Yes, I received it | |
| compReceivedNo | Not yet | |
| compReceivedDone | Settled. You told us you received Rs {amount}. | |
| compWorkerAuto | If you do not answer by {when}, this closes by itself. | |
| compWorkerAutoClosed | This was closed automatically on {when}. | |
| compWorkerReview | We are checking this cancel. If something is owed to you, it shows here. | |
| compWorkerOffline | Connect to see what is owed to you. | Strip, offline, nothing saved |

### 19.6 Worker closed and Done views (K08, K09)

| Key | English | Notes |
|---|---|---|
| bookingCancelledTitle | Job cancelled | K09 |
| bookingRemovedTitle | Removed from this job | |
| bookingReleasedTitle | Released from this job | |
| bookingDoneTitle | Job finished | |
| stubCancelledBooked | The employer cancelled this job. This does not affect your reliability. | Booked worker |
| stubCancelledOwed | The employer cancelled this job. Owed, to be paid directly by employer. | |
| stubRemovedOwed | The employer removed you from this job. Owed, to be paid directly by employer. | |
| stubCancelledReview | The employer cancelled this job. We are checking it. | |
| rescueLine | If jobs are open {day}, they show first in your Jobs tab. | Display only |
| rescueButton | Find jobs | Same text as myJobsEmptyCta |
| myJobsChipDone | Done {count} | Count omitted at 0 |
| myJobsEmptyDone | Nothing in Done right now. | |
| statusDone | Done | Pill |
| stubDonePresent | The employer marked you as present. | |
| stubDoneNoShow | The employer marked you as not there. | |
| stubDoneAuto | This job was closed automatically. | |
| stubBackupReleased | You were not needed for this job. This does not affect your reliability. | Backup, one line whenever the release happens |
| stubAwaitingMark | The job has ended. The employer has not marked attendance yet. | Confirmed card, no button |
| stubJobCancelled | This job was cancelled. | existing, Backup and Pending |

### 19.7 E12 Attendance

| Key | English | Notes |
|---|---|---|
| attTitle | Who came? | |
| attJob | {title}, {when} | |
| attAllCame | All came | |
| attCame | Came | Choice and word |
| attNoShow | No-show | |
| attNote | A no-show is recorded for the worker. You can change your answer for 48 hours. | |
| attSummary | {came} came, {noshow} no-show. | Live region |
| attNeedAll | Choose for every worker to finish. | Reason the button is off |
| attComplete | Mark job completed | |
| attNoShowTitle | Mark {name} as no-show? | Sheet, one worker |
| attNoShowTitleMany | Mark {count} workers as no-show? | |
| attNoShowBody | This is recorded for {first}. You can change it until {when}. | |
| attNoShowBodyMany | This is recorded for each of them. You can change it until {when}. | |
| attNoShowConfirm | Mark no-show | |
| attNoShowKeep | Go back | |
| attDone | Job completed. You can change attendance until {when}. | |
| attCorrectUntil | You can change this until {when}. | |
| attClosed | Attendance is closed. | |
| attChange | Change | |
| attChangeTitle | Change {name} to {mark}? | |
| attChangeConfirm | Change to {mark} | |
| attErrNotEnded | This job has not ended yet. You can mark who came after {when}. | |
| attErrIncomplete | Choose for every confirmed worker. | |
| attErrClosed | The time to change attendance has passed. | |
| attErrDone | This job is already completed. | |
| attErrOffline | No internet. Not saved. Connect and try again. | |
| attOffline | No internet. Connect to mark who came. | |
| attLoadError | We could not load the workers. Try again. | |

### 19.8 Slice 5a accessibility checks (in addition to 2.20.13)

1. TalkBack walk of E07 in four moments (open with a confirmed worker, needs attendance, completed, cancelled owing): the banner and the button read as one group, Edit and Cancel are separate stops.
2. Walk E10 with one change and the review sheet: "Changed" is spoken, the locks say why, the consequence text is read before the buttons.
3. Walk K08 with a changed Confirmed card, then K18: the tab label says an answer is needed, the diff reads old and new, the deadline sentence is read in full, the decline sheet's serious button is last.
4. Walk E11 at tier 2 with three workers: the amount, the list and the total are read before the reasons; the button label includes the total; at 200 percent the list and buttons stay on screen.
5. Walk E15 and K15 with an owed, an employer-says-paid and a received record: each record is one group; no number is read; the fallback sheet is never opened by a screen reader without a visible number.
6. Walk E12 with three workers: each row is a radio group, the summary is announced, the pinned button says why it is off.
7. At 200 percent text run E07, E10, E11, E12, E15, E16, K08, K09, K15 and K18: nothing clips, nothing scrolls sideways except chip rows, the cost and the button label are visible at 1.3.
8. With animations off, nothing moves on any 5a screen (W12 pull to refresh and W13 skeletons are off too).
9. Search the accessibility tree of the screens above for a phone number, an id, a coordinate, a tier number, an old address, another worker's amount, and the words "new employer", "trusted" and "Verified": none may be present.
