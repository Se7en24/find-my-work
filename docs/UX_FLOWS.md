# UX Flows: Find My Work (FMW), Stage 1, Kottayam

Version 0.4 | Source: docs/PRODUCT_SPEC.md, docs/DECISIONS.md (D1-D20, authoritative; D19 drives slice 1), docs/REALITY_CHECK_v0.2.md, docs/DESIGN_SYSTEM.md, docs/WHIMSY.md, docs/BRAND.md | Status: for review

Conventions: "F##" refers to spec requirement IDs. "Seeker" = worker mode, "Employer" = hiring mode. English only (D5). All user-facing strings live in ARB files (no hard-coded text). ASCII sketches show a 360 dp wide portrait phone. The app name comes from one config token (D10); "Find My Work" below is the current value. Anything tagged **[Deferred]** is out of the pilot per PRODUCT_SPEC section 12 and must not be built; it is kept only as a note for later. The last section maps every screen to the slice that builds it.

## Changelog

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
- Household name: workers see the first name and one letter of the last name ("Arun K."), not the full name, with the helper "Workers see your first name and one letter of your last name." (open question 25).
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

```
+--------------------------------+
| Finding work       Kottayam [bell]|
| (Today)(Tomorrow)(This week)(Date) [Filters 2]|
|--------------------------------|
| SAME-DAY WORK FOR YOU   (rescue)|   <- only after an employer cancel / un-accept under 24 h, 3.8
| +----------------------------+ |
| | Wedding waiter  Rs 800     | |
| | Today 4 PM  about 4 to 6 km| |
| +----------------------------+ |
|--------------------------------|
| +----------------------------+ |
| | [cat icon] Workshop helper | |
| |  Rs 800 / day              | |
| |  Today 4 PM - 10 PM        | |
| |  1.2 km  Thirunakkara      | |
| |  *4.6 (23)   2 spots left  | |
| +----------------------------+ |
| Jobs  MyJobs  Alerts  Me       |
+--------------------------------+
```
- Card hierarchy: category icon + title, pay (largest, bold), date/time, distance + area, employer rating + spots left. Business premises with an exact address show "1.2 km"; approximate jobs show a 2 km band ("about 4 to 6 km"), see section 6.
- "Starting soon" badge if start is within 3 hours. Filled jobs not shown. Jobs with spots full but backups open show "Backup spots left" (applying joins the Pending pool; see 3.2).
- Order: IST day, then nearest (ARCHITECTURE rule). Page size 20. Pull to refresh.
- Restricted/paused users: ineligible cards stay visible but greyed with the reason (section 5).
- Alert-me bell and saved searches are not in the pilot ([Deferred]).

### 2.4 Map: deferred
The seeker Map tab and K03 are [Deferred] (SPEC section 12). Pilot is list feed with distance only. Notes for later only:
- A List | Map segmented control under the top bar in K02, same filters for both, list fallback when tiles fail, approximate jobs drawn as the stored circle (not a pin).
- The employer pin picker (E19) is **not** deferred: employers need it to set their location. It is first needed in **S1** (E01 captures lat/lng for the employer profile) and reused in **S2** (E03 can set a different location per job, for example a household job). The map provider (or a no-tiles fallback) must therefore be chosen before S1 starts. E19 is one screen: map or coordinate view, "use my current location" button, editable address text, a "Confirm location" button. The provider is a build decision, not a UX one.
- Job detail shows the approximate-area circle as a simple drawn graphic with no map provider needed (section 6).

### 2.5 Filters (K04) (bottom sheet)
Date chips, category icon grid (11), pay range (applied to the job's stated pay amount, all pay types), distance chips (2, 5, 10, 25 km; these are filter radii, separate from the 2 km display bands), "Show N jobs" live count. Chips and grid, no typing. "Save this search" toggle is not shown ([Deferred]).

Category list (one list, matches PRODUCT_SPEC section 7; the seed data in docs/sql/06 must match it): catering / waiter, kitchen helper, workshop assistant, automotive helper, shop assistant, delivery, event staff, loading, farm, cleaning, other. Icon set in 4.3 follows the same 11.

### 2.6 Job detail (K05)

```
+--------------------------------+
| <                       [flag] |
| Wedding waiter                 |
| Rs 800 per day                 |
| +----------------------------+ |
| | Sat 23 Nov                 | |
| | 4 PM - 10 PM               | |
| | [pin] Thirunakkara area    | |
| |   [ circle graphic ]       | |
| |   about 4 to 6 km away     | |
| |   Exact address after you  | |
| |   are confirmed [lock]     | |
| | 5 needed, 2 left, 1 backup | |
| +----------------------------+ |
| About the job ...              |
| Employer                       |
| Hotel Anand  *4.6 (23)         |
| 19 jobs posted, 94% fill       |
| Late cancels (90 days): 1      |
| Phone number: shared once      |
| you are confirmed [lock]       |
|--------------------------------|
| [        Apply        ]  sticky|
+--------------------------------+
```
- Sticky CTA states: Apply; Applied (opens K09); "Apply as backup" when confirmed spots are full but backups are open; "Spots full" (disabled) when both are full, with "See similar jobs"; Ended; Job cancelled.
- Business premises with exact address show the street address and "Open in Maps" before applying (D12). Private or home-based jobs (household jobs are allowed, approximate pin only, D17) show only the circle and band.
- No "phone-verified" badge. The employer block shows rating, fill stats and late-cancel count only. Repeated late cancels are visible here (D15). The employer is never labelled "new" or "unverified" to workers; the number-sharing note (K19) is explained at acceptance.
- No job photos in the pilot ([Deferred]); category icon only.
- Flag menu: Report, Block. Blocking is silent (section 9).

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

### 2.9 Post a job (E03), under 60 seconds

```
+--------------------------------+
| <  Post a job                  |
| What work?  [icon grid of 11]  |
| Title  [Waiter / server     ]  |
| When (Today)(Tomorrow)(Pick)   |
| Start [9:00 AM]  End [5:00 PM] |
| Pay [Rs 800 ] (per day)(per hour)(fixed)|
| Workers needed   [-]  3  [+]   |
| Backup workers   [-]  1  [+]   |  <- visible, not buried
|   "Backups cover no-shows.     |
|    They are told only if needed"|
|   "You can book 5 people in    |
|    total. 4 booked."           |
| Where  [pin] My shop, Kottayam |
|        [Change location] (E19) |
| > Details & requirements       |
| [        Preview and post    ] |
+--------------------------------+
```
- Defaults: date tomorrow; times by category; pay empty for new employers with hint chips ("Rs 700", "Rs 800", "Rs 1000") from static config; last value for returning employers.
- **Backups default (D17):** Backups start at 1 only when Workers needed is 3 or more; for 1 or 2 workers it starts at 0. Employer can set 0 to turn backups off (D9.7). Workers needed is at least 1.
- **No hidden rejection (steppers prevent invalid combinations):** new employers have a total cap on Needed plus Backups (config, currently 5 per the new-employer limits). The cap is shown as a live line under the steppers ("You can book 5 people in total. 4 booked."). Rules: (1) the + on either stepper is disabled when Needed + Backups equals the cap, with the helper text "You have reached the limit of 5 people for new employers"; (2) if the employer raises Workers needed and the untouched default backup would break the cap, Backups drops by 1 with a visible inline note ("Backups set to 0: new employers can book 5 people in total") and a screen-reader announcement; once the employer has touched the Backups stepper, nothing changes it automatically. Trusted employers see a higher cap from config and the same behaviour. The server still enforces the cap, but a normal user never meets its error.
- Start time must be at least the lead time from now (120 minutes for new employers, 60 minutes for trusted employers) and within 60 days. The time picker greys out earlier slots and the helper text says why ("New employers can post at least 2 hours ahead"). Past or too-soon times are never submitted.
- Warn (do not block) if pay is below the configured floor (Rs 60/hour, Rs 400/day). Pay is a fixed amount; no ranges, no "Negotiable".
- Location: employer profile pin by default (set with E19 in E01). "Change location" opens E19 for this job only; this is where a household or home-based job sets its own pin. For household or home-based work the employer sees "Seekers will see an approximate area until you confirm them" (D12). Household jobs are allowed with approximate pin only (D17).
- Preview (E05) shows the post as seekers see it, including the approximate area. Reminder at first post: "Pay is settled directly with workers. If you cancel late, you may owe them compensation" (D3, D15), linking to the plain rules. New employers also see: "You see a worker's number after they tap 'Yes, I'm coming'. Verified employers see it at once." (2.11).
- Posting blocked state: E16 replaces the Post button (section 7.5).
- Draft auto-saved locally (the draft is on the device only; it is not a write queue). Rate limit reached: friendly message with when you can post again. Held posts go to E06: "We are checking your post. This usually takes a short while." never accusatory. The first post of an unverified employer is always reviewed (D17); the founder verifies the first 20 to 30 employers in person so their posts skip review.
- Timing budget: about 30 s returning, under 60 s new.
- No photo upload ([Deferred]).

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
S02 to S06 (home space "I'm hiring"), employer profile (E01: business or person name, type, address text, pin via E19, with the approximate-location rule for household jobs), empty My Posts with "Post your first job", E03, post. An unverified employer's first post is always held for review (E06); employers the founder has verified skip review (D17). After post: "We will tell you when people apply". First post of a new employer shows the one-time notes on lead time, late-cancel compensation, and the worker-number unlock (2.9).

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
| Feed, no jobs nearby | "No jobs near you right now" | "Widen distance to 25 km" |
| Feed, filters too narrow | "No jobs match these filters" | "Clear filters" |
| My Jobs segment | "Nothing here yet" (segment specific) | "Find jobs" |
| Standby, empty | "Backups are told when a spot opens" | none |
| My Posts empty | "Post your first job. It is free" | "Post a job" |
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
| 25 | Slice 1: how does a household employer appear to workers? | First name plus one letter of the last name ("Arun K."), not the full name or the home address, until confirmed |
| 26 | Slice 1: a pin more than 40 km from Kottayam | Warn and allow; the launch area is Kottayam (D1) but blocking could stop a real nearby job. Revisit after the pilot |
| 27 | Slice 5b: a push for the other space | Opens a sheet "This is about your {space}. Switch to see it." with Switch and Not now. Never switches by itself (D19: the switch is deliberate) |
| 28 | Slice 1: lockout after 5 wrong codes | 15 minutes, kept by the server. The provider and hosted auth settings may decide the real number |
| 29 | Slice 1: a person who is under 18 now | Date and phone kept so they cannot retry with a different date; login works automatically after the 18th birthday. Lawyer to confirm retention |
| 30 | Slice 1: remember the phone number after log out? | No. Phones are often shared; nothing is prefilled |
| 31 | Slice 1: crash reports (D20) and analytics consent | Not asked as a separate box. Crash reports carry no names, numbers or exact places and are named in the Privacy notice; analytics stay off and opt-in later |
| 32 | Slice 1: changing the phone number | Not in the pilot. S10 says to write to support |
| 33 | Slice 1: after a plain switch, where does the user land? | The first tab of the new space (Jobs or My Posts), with the label colour change and a one-line snackbar |
| 34 | Slice 1: a badge on Me when the other side has news | No. The Me card only says set up or not set up; notices stay with their own space |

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
| S08 | Area picker | S1 | Bundled area list. Spec 2.1.8 |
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
| K02 | Jobs feed | S3 | Rescue strip added in S5b |
| K03 | Jobs map | none | [Deferred] |
| K04 | Filter sheet | S3 | |
| K05 | Job detail | S3 | CTA states added in S4; employer block shows fill stats, ratings added in S6 |
| K06 | Apply sheet | S4 | |
| K07 | Employer public profile | S6 | Rating and fill stats; late-cancel count from S5a |
| K08 | My Jobs | S4 | Done segment actions in S6; compensation card in S5a |
| K09 | Application detail | S4 | Contains the K19 card and cancel entry |
| K10 | Rate employer | S6 | |
| K11 | Saved searches | none | [Deferred] |
| K12 | Save search sheet | none | [Deferred] |
| K13 | Cancel my attendance | S4 | |
| K14 | "I was paid" prompt | S6 | |
| K15 | Compensation owed to me | S5a | Contact exception built here |
| K16 | Still coming? | S5b | |
| K17 | Promoted from Standby | S4 | Push delivery in S5b |
| K18 | Re-confirm changed job | S5a | |
| K19 | Yes, I'm coming | S4 | Needed for S4 contact acceptance criteria with new employers |
| E01 | Employer profile setup | S1 | Uses E19; approximate-location rule; setup variant for S21. Spec 2.1.10 |
| E02 | My Posts | S2 | |
| E03 | Post a job | S2 | Steppers and cap rules; per-job location via E19 |
| E04 | Repost picker | none | [Deferred] |
| E05 | Post preview and publish | S2 | |
| E06 | Post held for review | S2 | Approval via admin SQL until S8 |
| E07 | Employer job detail | S2 | Edit and cancel entries wired in S5a |
| E08 | Applicant list | S4 | |
| E09 | Applicant profile | S4 | |
| E10 | Edit job | S5a | |
| E11 | Cancel job sheet | S5a | |
| E12 | Mark attendance | S5a | |
| E13 | Rate workers | S6 | |
| E14 | Un-accept worker | S4 | Tiers and compensation (S5a) apply when under 24 h |
| E15 | Compensation owed | S5a | Contact exception, auto-settle after 7 days |
| E16 | Posting blocked | S5a | |
| E17 | Confirmation status | S5b | Remind, swap to Standby |
| E18 | Waiting for worker confirmation | S4 | Part of E08 (new-employer state) |
| E19 | Location pin picker | S1 | Reused in S2 (E03). Nudge buttons and area fallback. Spec 2.1.10 |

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
| employerNameHelperHome | Workers see your first name and one letter of your last name. | Household or "my home" on |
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
