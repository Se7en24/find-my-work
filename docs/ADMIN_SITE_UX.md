# Admin site UX (v0.1, 2026-11-23)

Brief: DECISIONS D23. Scope v1: sign-in and TOTP, dashboard, employer verification queue, held first-job queue, categories manager, audit log, basic metrics. Later: reports, users, bans.

Audience: one founder-operator, at a desk, 1280 px wide or more, keyboard and mouse. Not a mobile layout. It must still work at 1024 px and not break at 768 px (single column, no horizontal page scroll), but nothing is optimised below that.

Sources reused: `design_tokens.json` (colour, spacing, radii, type, contrast), DESIGN_SYSTEM (focus ring, no shadows), BRAND 2.2 and 2.5 (voice), UX_FLOWS 2.9.5 (held job, what the worker will see), ARCHITECTURE Appendix B and section 7 (admin RPCs, audit), PII_ENCRYPTION (phone is masked, access is logged), PRODUCT_SPEC section 10 (M1 to M12).

Every admin action goes through an audited RPC. The site adds no powers (D23). The service-role key never reaches the browser.

---

## 1. Principles

1. **One queue, one decision, no surprises.** Every screen has one job. The next item is always one key away.
2. **Show what the worker will see.** The founder judges a held job by the exact card a seeker would get, not by a form dump.
3. **PII is masked until the founder asks.** Phone shows as `+91 98xxx xx041`. Reveal is a deliberate click, audited, and says so before and after.
4. **The server decides.** The site never assumes an action worked. It shows the server result (`ok`, `replayed`, a conflict code) and refreshes the row.
5. **Reversible where the server allows it, confirmed where it does not.** Approve cannot be undone by the site (a job goes live and workers may see it). Remove and Reject need a typed reason. See section 5.
6. **Plain, calm, dense.** No decoration, no animation beyond the focus ring, no colour used alone to carry meaning.

---

## 2. Visual system (reuse of tokens)

The admin site is its own surface, so it uses the neutral "seeker" pairing of the tokens, not the employer blue.

| Use | Token | Notes |
|---|---|---|
| Page background | `paper` #F6F7F2 | |
| Panels, table body, inputs, dialogs | `card` #FFFFFF with `hairline` outline | Hairline is decoration only; inputs use `edge` |
| Left rail | `ink` #1B1F24 ground, `paper` text | Graphite rail, so lime reads as the highlight |
| Active nav item | `lime` fill, `ink` text and icon | Lime is a fill only. Never lime text or lime border on light |
| Primary button | `ink` fill, `lime` label, `inkPressed` on press | One primary per region |
| Secondary button | `card` fill, 1.5 `edge` border, `ink` text | |
| Destructive button | `danger` fill, `card` text, icon plus word | Remove, Reject, and confirm buttons in dialogs |
| Selected row | `limeTint` ground plus a 2 px `ink` left bar | The bar keeps it visible without colour |
| Screening hit | `warningTint` ground, `warning` text, alert icon plus the word "Hit" | Highlight only the matched span; never colour alone |
| Chips and status | `successTint`/`success`, `warningTint`/`warning`, `dangerTint`/`danger`, `infoTint`/`info`, each with icon and word | Per token roles |
| Skeletons | `skeleton` blocks, static (no pulse) | Admin has no animation at all (section 6.6) |
| Focus | 2 px `focusRing` ink, 2 px `focusGap` | On the rail (dark ground) the ring is `paper`; ring must be 3:1 against its neighbour |
| Type | Anek Latin, fallbacks per tokens. Desktop scale: page title 24/30 bold, section title 18/24 semibold, table and body 14/20, table header 12/16 bold caps-off, captions 12/16. Numbers use `tnum` | 12 px is the floor. Counts and times are always tabular |
| Spacing | 4 px grid: 8 inside cells, 16 panel padding, 24 between panels | |
| Layout | Rail 224 px; content max 1280 px; table rows 40 px (comfortable) with a 32 px "dense" toggle later | Pointer targets 32 px minimum on desktop, 40 px for primary actions |

Contrast: text 4.5:1 minimum, `muted` only at 14 px and up, UI boundaries 3:1 (`edge`), focus 3:1. `disabledFg` is allowed only next to a visible reason.

Dark mode: not built (D16, D18). The page declares `color-scheme: light`.

---

## 3. Information architecture and navigation

### 3.1 Sitemap

```
/sign-in                      email + password
/sign-in/second-factor        TOTP prompt (aal2)
/enrol                        TOTP enrolment (first sign-in only, or after reset)
/                             Dashboard
/employers                    Employers to verify  (queue)
/employers/:id                (v1.1) one employer, full detail
/jobs/held                    Held jobs (first-job queue)
/jobs/held/:id                one held job (the review pane, deep-linkable)
/categories                   Categories
/audit                        Audit log
/metrics                      Metrics (M1 to M12)
/reports                      later
/users                        later
/signed-out                   after sign out or session end
```

Deep links to `/employers`, `/jobs/held` and `/jobs/held/:id` are stable so the founder can open a row from a notification or the Studio fallback.

### 3.2 Left rail

```
+------------------------+
| Find My Work           |   wordmark, text only
| Admin                  |
|------------------------|
| [#] Dashboard          |
|     Employers to verify|  (7)    count chip, oldest waiting under it only on hover/focus title
|     Held jobs          |  (3)    count chip; warning icon if any job starts within 3 hours
|     Categories         |
|     Audit log          |
|     Metrics            |
|------------------------|
|     Reports            |  disabled, "Later"
|     Users              |  disabled, "Later"
|------------------------|
| anil@...  (admin)      |  email masked to first 2 chars and domain
| Sign out               |
| Session ends in 52 min |  text, updates each minute
+------------------------+
```

Rules:
- Order is fixed. The two queues come first because they hold waiting people.
- Count chips show the server count, with text "7 waiting" in the accessible name. A count of 0 shows no chip.
- Held jobs shows a warning icon plus the accessible text "A job starts soon" when the soonest held job is inside the warning window (section 4.4).
- Reports and Users are present but disabled with the visible word "Later", so the structure is learnt once. They are not links. They are not in the tab order.
- Rail is a `<nav aria-label="Main">` with a skip link "Skip to main content" as the first focusable item on every page.
- Page title (`<h1>`) and the document `<title>` follow "Held jobs - Find My Work Admin". Route change moves focus to the `<h1>`.
- Below 1024 px the rail collapses to a top bar with a "Menu" button (disclosure, not a hamburger icon alone).
- Role: v1 has one role (admin). `get_my_admin_role` is read at sign-in. A signed-in non-admin never sees the rail (section 5.3).

### 3.3 Global header (inside content)

```
Held jobs                                      Updated 2 min ago   [Refresh]
3 waiting. Oldest has waited 5 hours.
```

"Updated" is the time of the last successful read. See stale data (5.6).

---

## 4. Wireframes

Notation: `[Button]`, `( )` radio, `[x]` checkbox, `[_____]` input, `{...}` data, `>>` focus start. Widths are indicative.

### 4.1 Sign-in

```
+--------------------------------------------------------------+
|                                                              |
|                 Find My Work                                 |
|                 Admin sign in                                |
|                                                              |
|     +--------------------------------------------+           |
|     | Email                                      |           |
|     | [_________________________________]       |           |
|     | Password                                   |           |
|     | [_________________________________] [Show] |           |
|     |                                            |           |
|     | [ Sign in ]                                |           |
|     |                                            |           |
|     | This site is for the Find My Work team.    |           |
|     +--------------------------------------------+           |
+--------------------------------------------------------------+
```

- One form, autofocus on Email, `autocomplete="username"` and `current-password` so a password manager works. No "Remember me", no "Forgot password" link in v1 (reset is a founder runbook step; the line below the form says "Locked out? Use the recovery steps in the admin runbook.").
- Failure is one generic message for wrong email, wrong password and unknown account: "That email or password is not right." No hint about which. After 5 failures in 15 minutes the server rate-limits; the message becomes "Too many tries. Wait 15 minutes, then try again." with the sign-in button disabled and the reason visible.
- Submit disables the button and shows "Signing in" (text, no spinner). Enter submits. Double submit is ignored.
- After success the site reads the authenticator assurance level:
  - no verified factor on the account: go to Enrolment (4.2);
  - verified factor, session is aal1: go to the TOTP prompt (4.3);
  - already aal2: go to the dashboard.

### 4.2 TOTP enrolment (first sign-in)

Shown only when the account has no verified factor. The site does not let the user past this page; every other route redirects here (5.4).

```
+--------------------------------------------------------------+
|  Set up your second step                         Step 1 of 2 |
|                                                              |
|  This site needs a code from an authenticator app each time  |
|  you sign in. Use any authenticator app on your phone.       |
|                                                              |
|  1. Scan this picture with the app                           |
|     +----------+                                             |
|     |  QR code |   Cannot scan? Enter this key in the app:   |
|     |          |   JBSW Y3DP EHPK 3PXP   [Copy key]          |
|     +----------+   Account: Find My Work Admin               |
|                    Type: time based (TOTP), 6 digits         |
|                                                              |
|  2. Enter the 6 digit code the app shows                     |
|     [ _ _ _ _ _ _ ]   [ Confirm and finish ]                |
|                                                              |
|  Keep a way back in                                          |
|  - Save the key above in your password manager. It is the    |
|    only recovery copy.                                       |
|  - Do not screenshot it to a shared folder.                  |
|  - If you lose the app and the key, you cannot sign in. Reset|
|    is done by a database owner. See the admin runbook.       |
+--------------------------------------------------------------+
```

- The QR and key come from Supabase `mfa.enroll`. They are held in page memory only: never written to storage, never logged, never put in a URL. Reload before confirming shows a fresh enrolment (the unverified factor is replaced).
- The key is grouped in fours for reading, copied without spaces. "Copy key" announces "Key copied" (live region) and does not use the clipboard on page load.
- Code input: one field with `inputmode="numeric"`, `autocomplete="one-time-code"`, `maxlength=6`, spaces tolerated. Auto-submit is off; the user presses Confirm or Enter (avoids a double submit and a lost-keystroke race).
- Success: go to the dashboard with the line "Second step is on. You are signed in."
- Wrong code: "That code is not right. Wait for a new one and try again." Codes roll every 30 seconds; the message also covers a clock that is off ("If it keeps failing, check the time on your phone.").
- There are no recovery codes from Supabase TOTP. The page says so in the recovery guidance above and the runbook is the stated way back. Open question Q2 (a second device).
- Not an admin (no `admin_roles` row): enrolment is not offered. The user sees 5.3.

### 4.3 TOTP prompt (every sign-in)

```
+--------------------------------------------------------------+
|  Enter your code                                             |
|  Open your authenticator app and enter the 6 digit code for  |
|  Find My Work Admin.                                         |
|                                                              |
|  >> [ _ _ _ _ _ _ ]    [ Continue ]                         |
|                                                              |
|  [Use a different account]                                   |
+--------------------------------------------------------------+
```

- Autofocus on the code field. Enter submits. The button is disabled while the call runs.
- Wrong code: same message as enrolment. After 5 wrong codes the server may lock the factor; message: "Too many tries. Wait a few minutes, then try again."
- "Use a different account" signs out fully and returns to sign-in.
- On success the session is aal2, the role is read with `get_my_admin_role`, and the site opens the page the user first asked for (stored in memory, not in the URL).

### 4.4 Dashboard

```
Dashboard                                         Updated 1 min ago   [Refresh]
Two queues have people waiting.

+- Waiting for you -----------------------------------------------+
| +----------------------------+  +-----------------------------+ |
| | Employers to verify        |  | Held jobs                   | |
| |   7                        |  |   3                         | |
| | Oldest: waiting 1 day 2 h  |  | Oldest: waiting 5 hours     | |
| | Longest wait target: 1 day |  | Soonest start: in 2 hours   | |
| |       [Open queue]         |  |   (warning) Starts soon     | |
| |                            |  |       [Open queue]          | |
| +----------------------------+  +-----------------------------+ |
+-----------------------------------------------------------------+

+- Today ----------------------------------------------------------+
| New employers  4 | Jobs posted  9 | Jobs approved  6 | Removed  1 |
| New seekers   18 | Applications 31| Verified today 3 |            |
| Admin actions today: 10   [Open audit log]                       |
+------------------------------------------------------------------+

+- Needs a look (only when something is wrong) ---------------------+
| (alert) A held job starts in 1 hour 40 minutes: "Cook, Hotel X".   |
|         [Review now]                                               |
+--------------------------------------------------------------------+
```

- Counts and "oldest waiting" are server values, not computed from a page of rows. Times are relative ("1 day 2 hours") with the exact time in the `title` and in the accessible name.
- The "service promise" is "usually within a day" (D23, G19). The longest-wait line shows the promise, and the oldest-wait value turns to `warning` with an alert icon and the word "Over a day" when it passes 24 hours. Both tiles are links as well as buttons; the button is the primary tab stop.
- "Today" uses the Asia/Kolkata day. Each figure is a count with its label first, no trends or sparkline in v1. Labels use the word, not an icon.
- "Needs a look" appears only if a held job starts inside the warning window. It is the only place the dashboard raises an alert.
- Empty: both queues at 0 shows "Nothing is waiting." under each tile and the line is "Nothing is waiting." (no "All clear" or cheer).
- Auto refresh: every 60 seconds the counts re-read quietly and "Updated" changes. No row jumps or focus loss on the dashboard because nothing is editable there.

### 4.5 Employer verification queue

```
Employers to verify                              Updated 3 min ago  [Refresh]
7 waiting. Oldest has waited 1 day 2 hours.

Filter: Joined ( ) Any ( ) Self sign-up ( ) Added with me   Sort: Oldest first
-----------------------------------------------------------------------------
 #  Business              Type       Area        How they joined     Waiting
-----------------------------------------------------------------------------
>1  Hotel Anjali          Restaurant Kottayam    Self sign-up        1 d 2 h
    +91 98xxx xx041  [Reveal]        Assisted: No
    [ Verify ]  [ Reject ]
 2  Raju Workshop         Workshop   Ettumanoor  Sat with founder    18 h
    +91 94xxx xx377  [Reveal]        Assisted: Yes
    [ Verify ]  [ Reject ]
 ...
-----------------------------------------------------------------------------
 Showing 7 of 7                                         [Load more]
```

Row content (no other PII; address text is not shown here):

| Field | Detail |
|---|---|
| Business name | As the employer typed it. Household employers show "Home in {area}" as the worker sees it, plus "Household" in Type |
| Type | restaurant, shop, workshop, household and so on, text not an icon |
| Area | Area name from the area table |
| How they joined | "Self sign-up" or "Added with you". Source of the account, as the server states it |
| Assisted | `assisted_onboarding` flag, shown as "Assisted: Yes / No". Editable in the Verify dialog (the founder sets it when sitting with the employer, per M11) |
| Phone | Masked by default `+91 98xxx xx041`. Button "Reveal number". See below |
| Waiting | Time since they asked, relative with exact time on hover and in the accessible name |
| Jobs held | If the employer has held jobs, a chip "1 job held" linking to Held jobs |

**Reveal number** (audited):
1. Click "Reveal number" (or press `p` on the focused row).
2. A small inline confirm replaces the button: "Show this number? This is recorded in the audit log." with [Show number] [Cancel]. No typed reason (the purpose is fixed: verification), so one click confirms.
3. The number shows in the row for 30 seconds, then masks again. Under it: "Shown. Recorded." The reveal is per row and never cached beyond that.
4. If the reveal call fails the row says "Could not show the number. Nothing was recorded." (the server writes the audit row first or in the same transaction; the site reports the server answer only).
5. The number is never in a URL, the page title, a toast, a `title` attribute or the console. The element carries `autocomplete=off` and the row has a Copy button only while revealed (copying is allowed, reading aloud is the screen-reader risk the founder accepts).

Backend gap: the existing `admin_get_contact` requires a linked report id (ARCHITECTURE 5). Employer verification has no report. This UX needs an audited reveal for the verification purpose (for example `admin_reveal_phone(employer, purpose='verify')`, rate-limited, alert on use). See Q1.

**Verify** opens a dialog (not a page):

```
+- Verify Hotel Anjali -----------------------------------------+
| After you verify:                                              |
|  - Their jobs skip the first-job check.                        |
|  - Workers see the exact address of a business place.          |
|  - Workers get the number when they are accepted.              |
|                                                                |
| [x] I sat with this employer (assisted)      <- sets flag      |
| Note (optional, a short code or a few words, no phone numbers) |
| [____________________________________] 0 / 80                  |
|                                                                |
|                          [Cancel]   [ Verify employer ]        |
+----------------------------------------------------------------+
```

- The checkbox defaults to the value the server returned (No for self sign-up). Note is a short free text, 80 characters, screened client-side for 10-digit runs ("Remove the phone number from the note.") and server-side (never stored in audit as prose beyond a reason code; the note is stored in the verification record, not the audit log, per "codes and ids only"). Q3.
- Verify is not destructive and is reversible only by a database owner in v1, so the dialog states the effects above.

**Reject** opens a dialog with a typed note:

```
+- Reject Hotel Anjali -----------------------------------------+
| They stay unverified. Their first job is still checked.        |
| They are not told why.                                         |
| Note (required, a few words, no phone numbers)                 |
| [____________________________________] 0 / 80                  |
|                      [Cancel]   [ Reject employer ]            |
+----------------------------------------------------------------+
```

Reject is "decline to verify", not a ban. The employer account is not suspended (bans are "later"). The row leaves the queue with a "Rejected" record in the audit log. If the server has no reject RPC in v1, this is Q4.

Row actions use the same pattern as the held queue (5.5): the row shows "Working" while the call runs, then collapses with an Undo bar for Reject only if the server supports reverse (default: no undo, confirmation dialog instead).

### 4.6 Held first-job queue

Two panes: queue list on the left (360 px), review pane on the right. The soonest start is first.

```
Held jobs                                           Updated 1 min ago  [Refresh]
3 waiting. Oldest has waited 5 hours.   Sort: Soonest start (fixed)
+--------------------------------+----------------------------------------------+
| (alert) Starts in 1 h 40 m     | Job as a worker will see it                  |
|  Cook, Hotel Anjali            | +------------------------------------------+ |
|  Kottayam   Hit: phone number  | | Cook                          Rs 900/day | |
|-- selected ------------------- | | Hotel Anjali, Kottayam                   | |
|  Starts in 5 h 10 m            | | Tomorrow 9 AM to 6 PM   2 people needed  | |
|  Helper, Raju Workshop         | | Near Kottayam (about 3 to 5 km)          | |
|  Ettumanoor                    | | "Need cook for a party. Call 98765 ..."  | |
|  Starts in 1 day 4 h           | |            ^^^^^^^^^^^^^^ Hit            | |
|  Waiter, Home in Pala          | +------------------------------------------+ |
|                                | Only you see:                                |
| j / k move, a approve,         |  Employer: Hotel Anjali (New, not verified)  |
| r remove, ? help               |  Phone  +91 98xxx xx041 [Reveal number]      |
|                                |  Posted 5 hours ago   First job: Yes         |
|                                |  Pay check: within normal range              |
|                                |  Screening: 1 hit                            |
|                                |   Hit  Phone number in details (shown above) |
|                                |  Request id ends ...a41c                     |
|                                |                                              |
|                                |  [ Approve ]   [ Remove ]                    |
+--------------------------------+----------------------------------------------+
```

**List item** (one per held job, in this order of lines): time-to-start (with icon and word when under the warning window), title and employer label, area, a hit chip if screening matched ("Hit: phone number"). Selected item has the lime-tint ground and ink left bar and `aria-current="true"`.

**Time-to-start warning:**
- Under 3 hours to start: `warning` chip "Starts in 1 h 40 m" with alert icon.
- Under 1 hour: `danger` chip "Starts in 40 m" with alert icon.
- Started already: the item is shown with a `danger` chip "Started" and Approve is disabled with the reason "This job has already started." (Remove stays available.) This is the JOB_STARTED state (5.5).
- The thresholds are config values on the page (default 3 h and 1 h, Q6). Times recompute each minute without moving focus or reordering the list under the cursor (reorder only on explicit Refresh or after an action).
- A held job needs enough lead for workers to see it: the server enforces lead rules, so a job approved late may still land in JOB_STARTED. The warning exists to prevent that.

**Preview pane:**
- The card is the same job card the seeker sees (UX_FLOWS 2.9.3 and 2.9.5), built from the same server fields, with title, employer label ("Hotel Anjali" or "Home in {area}"), pay line, time, headcount, place line (circle word for approximate), details, and requirement chips. A label above it: "Job as a worker will see it". It is read-only and not interactive; the card is rendered inside a bordered frame so it cannot be mistaken for admin UI.
- Screening hits: the matched text inside the details/title is wrapped in a `warningTint` highlight with `warning` text, and the same matches are listed under "Screening" as "Hit  {rule label}" with a tag name (phone number, link, abusive word, money request). Hit text is shown as written in the job, since the founder must see it. Hits are never colour alone: each has a visible word "Hit" and an icon.
- "Only you see" section: employer trust state (New, Verified, Frozen), masked phone with reveal (same audited pattern as 4.5), posted time, `first job: yes/no`, pay guard-rail status ("within normal range", "below the soft floor", "above the check amount"), and the count of screening hits. The employer's address text and landmark are not shown (the landmark is sealed until a worker is confirmed); the founder reviews the public form only. Q5.
- Request id: last 4 characters, for support only.

**Approve** (key `a` or button): single action, no typed reason, no confirm dialog (high frequency, and the founder looked at the exact card). It is protected by the double-click rules (5.7). On success the item leaves the list and focus moves to the next item. A toast-free message appears in the live region: "Approved. Workers can see this job." Approve cannot be undone by the site; the line under the buttons says "Approve makes the job visible to workers now." so it is not a surprise.

**Remove** (key `r` or button) opens a dialog with the fixed reason codes:

```
+- Remove this job -----------------------------------------------+
| The employer sees "Under review" and is not told why.           |
| Workers who applied are released. No compensation is created.   |
|                                                                 |
| Reason (required)                                               |
|  ( ) Fee asked from the worker        scam_fee                  |
|  ( ) Contact outside the app          off_platform_contact      |
|  ( ) Adult content                    adult                     |
|  ( ) Same as another job              duplicate                 |
|  ( ) Wrong category                   wrong_category            |
|  ( ) Other                            other                     |
|                                                                 |
| Type REMOVE to confirm   [______]    (only when reason = other  |
|                                      needs a 3 to 80 char note) |
|                                                                 |
|                         [Cancel]   [ Remove job ]               |
+-----------------------------------------------------------------+
```

- Radios take keys 1 to 6 in the order shown, so `r`, `1`, Enter removes a scam post in three keystrokes (Enter needs the confirm word only for "other"; see below).
- Confirmation: the destructive confirm is a typed word only when the reason is `other`, which also requires a short note (3 to 80 characters, no phone numbers). For the five fixed codes the choice of a reason is the confirmation, so the common path is fast (Q7: default, typed word for all if the founder prefers).
- The code is sent as the machine value (`scam_fee`...); the label is for the founder. Each code is stored in the audit row's `details`, not free text.
- On success: item leaves the list, line "Removed. Reason: Fee asked from the worker.", focus to next item. The employer sees the generic message (G19). The founder can undo nothing in the UI; the dialog says so.

**Keys inside the page**: see section 6.

### 4.7 Categories manager

```
Categories                                              [ Add category ]
11 categories. Changes show in the app within a few minutes.

 Order  Name (shown)      Slug (fixed)    Status   Used by                 Actions
 ------------------------------------------------------------------------------
 [1 ]   Waiter / server   waiter          Shown    12 jobs, 40 seekers     [Rename] [Hide]
 [2 ]   Cook / helper     cook            Shown     6 jobs, 21 seekers     [Rename] [Hide]
 ...
 [11]   Other             other           Shown     3 jobs,  9 seekers     [Rename]   (cannot hide)
 ------------------------------------------------------------------------------
 Hidden (1)
 [ - ]  Carpentry         carpentry       Hidden    0 jobs,  0 seekers     [Rename] [Show]
                                           [Save order]   [Discard changes]
```

- **Order:** a number input per row (1 to N) is the primary control; a drag handle is an enhancement with a keyboard alternative (the number field and "Move up" / "Move down" buttons). Order saves explicitly with "Save order" (one audited call, so a half-dragged state is never stored). Unsaved changes show "Unsaved order changes" and warn before leaving the page.
- **Add category** opens a dialog: Name shown (required, 2 to 40 characters, unique case-insensitively), Slug (suggested from the name, lowercase letters, digits and hyphens, 2 to 30 characters, editable only here before saving), Admin label (defaults to name), Order (defaults to last). Preview line: "Seekers will see: {name}". Warning under the slug: "The slug cannot be changed after the first job or seeker uses it." Save is `admin_upsert_category`.
- **Rename:** changes `label_en` (the name shown). The slug is immutable once used (any job or seeker row references it); the field is read-only text with the lock line "Fixed. Used by jobs or seekers." For an unused category the slug is still shown read-only in Rename, with "Delete and re-add to change it" not offered in v1 (no delete). Rename shows the old and new name in the confirm line.
- **Hide / Show:** hidden categories are not offered for new jobs or profiles; existing jobs and seekers keep it (`is_active = false`). Hide shows a plain confirm: "Hide Cook / helper? New jobs and profiles cannot use it. 6 existing jobs and 21 seekers keep it." with [Cancel] [Hide category]. Show is one click, no confirm. "Other" cannot be hidden (always available, as the catch-all, D23) and the button is replaced by the text "Always shown".
- **Used by N jobs and M seekers:** counts from the server with the label "Used by 6 jobs and 21 seekers"; zero reads "Not used yet". Counts are not live-updating (stale note applies).
- **Version conflict:** each row carries a version; a stale save returns a conflict (5.5) and the row reloads.
- Not shown: delete. Categories are never deleted, only hidden (keeps old jobs readable).

### 4.8 Audit log

```
Audit log                                              [Export this page: later]
Filters
 Action [Any v]  Admin [Any v]  Target type [Any v]  From [date]  To [date]
 Target id [_____________]                              [Apply]  [Clear]
------------------------------------------------------------------------------
 When (IST)           Admin        Action                 Target        Result
------------------------------------------------------------------------------
 23 Nov 14:02:11      you          Approved job           job ...3f9a   ok
 23 Nov 13:58:40      you          Removed job            job ...77b1   ok   reason: scam_fee
 23 Nov 13:41:02      you          Verified employer      emp ...c20e   ok   assisted: yes
 23 Nov 13:40:55      you          Revealed phone         emp ...c20e   ok   purpose: verify
 23 Nov 12:10:09      you          Changed category       cat waiter    ok   renamed
 23 Nov 12:01:31      system       Sign-in, second step   -             ok
------------------------------------------------------------------------------
 [Newer]  Page 1                                          [Older]
```

What a row shows, and nothing more:
- **When**: time in IST with seconds, `title` has the ISO time.
- **Admin**: "you" for the signed-in admin, otherwise a short admin code (first 6 of the id). No email, no name.
- **Action**: the plain label for the action code (map in the copy table).
- **Target**: type and the last 4 characters of the id, with a link to the item if it still exists. Never a business name, person name, phone, address, pin or free text.
- **Result**: ok or the error code (`JOB_STARTED`, `VERSION_CONFLICT`).
- **Detail**: only coded values from `details` (reason code, assisted yes or no, from and to order numbers, category slug). Unknown keys are not shown. Free text and any value matching a phone pattern are never rendered.
- The log is read-only. No edit, no delete (the database forbids it).
- **Filters:** action type, admin, target type, date range (default last 7 days), exact target id (paste a full id). Filters live in the URL query as codes and dates only (never PII). "Clear" resets.
- **Paging:** cursor (keyset) paging on time then id, 50 rows, "Newer" and "Older" buttons. There is no page number or total count (cursor paging has none); the footer reads "Showing 50 rows from 23 Nov 14:02 back to 23 Nov 09:11." Changing a filter resets the cursor. New entries arriving while reading do not shift the page (the cursor is fixed); "Newer" fetches them.
- Sensitive actions (Revealed phone) have a `warning`-tint row with the word "Sensitive" so reveals are easy to find.

### 4.9 Metrics

```
Metrics                                       Period [Last 28 days v]  Updated ...
Rates need enough data. A tile with too few cases shows "Not enough data yet".

 +--M1 Fill rate-------+ +--M2 Time to first applicant-+ +--M3 Second post rate--+
 | Not enough data yet | | 1.4 h median                | | Not enough data yet   |
 | 8 of 30 jobs        | | Zero applications: 22%      | | 3 of 20 employers     |
 | Target 50% or more  | | 41 of 41 jobs (min 30)      | | Target 40% or more    |
 +---------------------+ +-----------------------------+ +-----------------------+
 +--M4 No-show----------+ +--M5 Attendance marked-----+ +--M6 Late cancel-------+
 ...
 +--M10 Weekly actives--+ +--M11 Unaided first post---+ +--M12 Applications/job-+
```

- One tile per metric M1 to M12 (definitions in PRODUCT_SPEC section 10). Tile = name, value, the sample line ("{n} of {min} needed" until enough, "{n} {unit}" after), the target text, and a status word.
- **Minimum sample rule:** if the case count is under the metric's minimum (M1 30 jobs, M2 30 jobs with an applicant, M3 20 employers, M4 100 marked slots, M5 30 completed jobs, M6 100 slots, M7 50 attended slots, M8 50 slots, M9 15 vacancies, M10 4 weeks, M11 15 employers, M12 30 jobs), the value is not shown. The tile reads "Not enough data yet" and "{n} of {min} jobs". A rate from 3 cases is never displayed, because a bare percent invites decisions it cannot support. A "Show anyway" link is not provided in v1 (Q8).
- **Status word:** "On target", "Below target", "Watch" (for watch metrics), "Informational" (M9, M10, M11). Each pairs an icon with the word; colour is secondary. M4 and M5 use the gating note: "M4, M7, M8 are not decision-grade until M5 is 70% or more" appears under those tiles if M5 is below target.
- M11 shows the note "Informational. Not a gate." M10 shows a small table of the last four weeks by role (seeker, employer), not a chart. M3 splits hand-onboarded and self-signup as two lines.
- Metrics are aggregates without PII (admin_metrics). A tile for a metric whose backend is not built shows "Not available yet" (distinct from "Not enough data yet").
- Period selector: last 7, 28 days, all time. Changing it reloads all tiles together.

---

## 5. States

Rules for every screen: a state is text plus icon, never colour alone. Messages say what happened, what is safe, what to do. Never "Oops", never blame. Loading never blocks reading what is already on screen.

### 5.1 Loading

| Where | Behaviour |
|---|---|
| First load of a page | Skeleton blocks in the shape of the table or tiles, static (no shimmer). `aria-busy="true"` on the region. Page title and filters are already shown |
| Refresh with data on screen | Old data stays. "Refreshing" text beside "Updated"; no skeleton |
| After 8 s | Add line "Still loading. This is taking longer than usual." and keep waiting until the 15 s timeout |
| Action in flight (Approve and so on) | Row shows "Working" and its buttons are disabled; focus stays |

### 5.2 Empty

| Page | Message |
|---|---|
| Employers to verify | "No employers are waiting." with the line "New ones show here when they sign up." |
| Held jobs | "No jobs are held." with "First jobs from new employers show here." |
| Filter with no result | "Nothing matches these filters." with [Clear filters] |
| Audit log (no rows in range) | "No actions in this period." with [Show last 30 days] |
| Metrics tile | "Not enough data yet" plus the count, see 4.9 |
| Categories hidden section | The section is not drawn when none are hidden |

### 5.3 Not authorised (signed in, not an admin)

A user with a valid account but no `admin_roles` row (or an admin removed live: `is_admin()` is checked live on every call) sees a full page, no rail, no data:

```
You do not have access
This account is not set up for the Find My Work admin site.
If this is your account, ask the owner to add it.
[Sign out]
```

Any admin RPC answering "not an admin" mid-session routes here, clears the in-memory page data and does not show the earlier screen behind it. The page never says which admin accounts exist.

### 5.4 No second factor (or aal1)

| Case | Behaviour |
|---|---|
| Admin with no verified factor | Every route redirects to Enrolment (4.2). No data is fetched |
| Admin with a factor but the session is aal1 | Every route redirects to the TOTP prompt (4.3) |
| The server rejects an admin call for aal1 (`aal2` required) | Same redirect, the page the user was on is remembered in memory and restored after the code |
| Session steps down | Same as session expired |

Error copy for the redirect: "Enter your code to continue."

### 5.5 Conflicts, double-click safety, undo

**Server results to handle for each action** (the site never branches on message text; it uses the code):

| Action | Server result | What the founder sees | What the row does |
|---|---|---|---|
| Approve | ok | "Approved. Workers can see this job." | Leaves queue |
| Approve | already approved (idempotent replay or another tab) | "Already approved. Nothing changed." | Leaves queue, no error styling |
| Approve | `JOB_STARTED` | "This job has already started. It cannot be approved. You can remove it." | Row shows "Started"; Approve disabled; Remove stays |
| Approve | `JOB_NOT_FOUND` or not held (removed or cancelled by the employer) | "This job is no longer waiting. It was removed or cancelled." | Leaves queue after the founder presses Close |
| Approve | `INVALID_STATE` | "This job changed while you were looking. The latest version is shown." | Row reloads in place |
| Remove | ok | "Removed. Reason: {label}." | Leaves queue |
| Remove | already removed | "Already removed. Nothing changed." | Leaves queue |
| Remove | `JOB_STARTED` | "This job has already started. Removing it releases workers who were accepted. Remove anyway?" (see below) | Dialog stays, a second explicit confirm |
| Verify or Reject | ok | "Verified {business}." / "Rejected {business}." | Leaves queue |
| Verify | already verified | "Already verified. Nothing changed." | Leaves queue |
| Any | `VERSION_CONFLICT` | "Someone changed this while you were working. The latest version is shown." | Row reloads, dialog closes, no action taken |
| Any | `RATE_LIMITED` | "Too many actions in a short time. Wait a minute, then try again." | Buttons re-enabled after the wait shown |
| Any | `UNAUTHENTICATED` | Session expired (5.8) | Redirect to sign-in with state kept |
| Any | network failure or timeout | "Could not reach the server. Nothing was changed. Check the row, then try again." | Row reloads to confirm the real state before re-enabling |
| Any | unknown code | "That did not work. Nothing was changed. Code: {code}." | Row reloads |

**JOB_STARTED on Remove:** removing a started job affects workers who may be on the way. The dialog adds a plain line "This job has already started. {n} workers are confirmed." and requires the typed word REMOVE regardless of reason code. This is the one case that always needs a typed word for a fixed code.

**Double-click safety:**
1. Every action button is disabled the moment it is pressed, before the call returns, and stays disabled until the call and the row refresh finish. A second Enter, click or keypress for the same item is ignored, not queued.
2. Each action carries one request id created when the dialog opens (Remove, Verify, Reject) or when the row is selected (Approve). A repeat call with the same id returns the first result (`replayed`) and the site shows the first result. Request id is cleared after success.
3. Keys `a` and `r` are ignored while the row's state is "Working".
4. Two tabs: the second tab's action gets "Already {approved|removed}. Nothing changed." (not an error).
5. After a timeout, the site re-reads the row before enabling the button again.

**Undo:**
- Approve: none. The site states it plainly beside the button. (The server has no un-approve in v1.)
- Remove: none in v1; the dialog says so. (If the backend adds `admin_restore_job`, an "Undo" bar for 10 seconds replaces the dialog warning; Q9.)
- Verify: none in v1 (database owner only). The Verify dialog says so.
- Reject: none; the audit log shows the entry.
- Category order, rename, hide, show: reversible by doing the opposite, and the confirm toast contains a link "Undo" for 10 seconds that sends the opposite call. Rename undo restores the old name. The undo is one more audited call, not a rollback.
- Unsaved order changes: "Discard changes" restores the loaded order.

**Confirmation matrix** (typed text means a typed reason or word):

| Action | Confirmation |
|---|---|
| Approve | none; one press |
| Remove (fixed reason) | dialog with required reason code radio |
| Remove (other) | dialog, reason `other`, 3 to 80 character note, typed word REMOVE |
| Remove on a started job | dialog, reason code, typed word REMOVE |
| Reject employer | dialog, required note, typed word not needed |
| Verify employer | dialog with effects shown, one confirm click |
| Reveal phone | inline confirm, one click, audited |
| Hide category | confirm with counts |
| Show, rename, add, order | no confirm (reversible, audited) |
| Sign out | none |

### 5.6 Stale data

- Every page shows "Updated {relative time}" from the last successful read; the exact time is in the `title`.
- A queue page re-reads every 60 seconds while the tab is visible. Changes are applied without moving the selected row or focus: new items are appended or shown behind a line "2 new. [Show]"; removed items stay for the current session as "No longer waiting" (greyed, text) until the founder moves away.
- If the data is older than 5 minutes (failed refreshes), the header turns to a `warning` strip: "This list may be out of date. Last updated 6 minutes ago. [Refresh]" with an alert icon. Action buttons are not disabled (the server is authoritative) but the row is re-read before each action.
- When the tab regains visibility, it refreshes at once.
- Counts in the rail refresh with the same schedule and on every action.

### 5.7 Error (page level)

| Case | Message | Control |
|---|---|---|
| A page cannot load | "This page could not load. Nothing was changed." plus the code | [Try again] |
| Part of a page (one tile) | The tile shows "Could not load." and [Try again] for that tile only |
| Offline | Header strip: "You are offline. The page shows the last data we have." Actions are disabled with the visible reason "You are offline." |
| 500 or unknown | "Something went wrong on our side. Nothing was changed. Code: {code}." |
| Server `PEPPER_MISSING` and similar internal codes | Same generic message; the code is shown for the runbook |

Error text is in a live region (`role="alert"` for blocking, `role="status"` otherwise). Error panels keep the page chrome so the rail still works.

### 5.8 Session expired

- The session has a fixed lifetime (default 8 hours, aal2 re-check every action; Q10). The rail shows "Session ends in 52 min". At 5 minutes left a non-modal strip says "Your session ends in 5 minutes. Save your work." and offers [Stay signed in] which refreshes the session (only if the token can be refreshed; otherwise it asks for the code again).
- When a call returns `UNAUTHENTICATED`: the site stops all further calls, shows a modal dialog "Your session has ended" with [Sign in again], keeps the draft text of any open dialog in memory (not storage), and after sign-in and code returns to the same page with the dialog's text restored. An action that was in flight is not repeated; the row is re-read.
- Sign-out and "Use a different account" clear all in-memory data, including any revealed phone.
- Inactivity: 30 minutes without input signs out (revealed numbers are cleared first), shown as "You were signed out after 30 minutes without use."

---

## 6. Interaction rules

### 6.1 Keyboard shortcuts for queue work

Shortcuts work only on the two queue pages and the audit log, only when focus is not inside a text field, dialog or select, and never with a modifier held (so browser shortcuts are untouched).

| Key | Employers queue | Held jobs | Audit log |
|---|---|---|---|
| `j` / `k` | Next / previous row | Next / previous job | Next / previous row |
| `Enter` | Open row actions | Focus the preview pane | Expand detail |
| `a` | Open Verify dialog | Approve (single press, protected) | n/a |
| `r` | Open Reject dialog | Open Remove dialog | n/a |
| `p` | Reveal phone (inline confirm) | Reveal phone (inline confirm) | n/a |
| `1` to `6` | n/a | Inside Remove dialog: choose reason | n/a |
| `/` | n/a | n/a | Focus the filters |
| `g` then `d` / `e` / `h` / `c` / `l` / `m` | Go to Dashboard, Employers, Held, Categories, Audit log, Metrics (two-key sequence, 1 second) | same | same |
| `?` | Open the shortcut list | same | same |
| `Esc` | Close dialog or cancel inline confirm; focus returns to the opener | same | same |

- Shortcuts are listed on screen at the foot of each queue ("j / k move, a approve, r remove, ? help") so they are discoverable and not hidden.
- The `?` list is a dialog with a table of the keys above, reachable also by a visible button "Keyboard shortcuts" in the header (so it is not keyboard-only).
- `a` in Held jobs does nothing for a started job (Approve disabled) and says why in the live region.
- Single-letter shortcuts can be turned off (checkbox "Turn off letter shortcuts" in the shortcut dialog, stored in `localStorage` with a try/catch fallback) so screen-reader users do not trigger them by typing. This meets the WCAG 2.1.4 requirement.

### 6.2 Focus order and management

1. Skip link, then rail items in order, then page `<h1>` region, then filters, then the table or queue, then the preview pane, then page footer.
2. Route change: focus to the `<h1>` (tabindex -1).
3. Opening a dialog: focus to the first field, or to the Cancel button for a dialog with no fields (so Enter does not confirm a destructive action). Focus is trapped; Esc closes; focus returns to the opener (or to the next row when the opener's row has left the list).
4. After an action removes a row: focus moves to the next row, or the previous if it was last, or to the empty-state heading if the list is now empty. Never to the document body.
5. After a reveal: focus stays on the Reveal button, now labelled "Hide number".
6. Live region announces results ("Approved. Workers can see this job.") in `role="status"`, polite.
7. Order in a dialog: fields, Cancel, then the confirm button last. The destructive confirm is never the default (Enter in a field with a typed-word requirement submits only when the word matches).

### 6.3 Tables and accessibility

- Real `<table>` with `<caption>` (visually hidden if the page title says it), `<th scope="col">`, and `<th scope="row">` on the business or job name cell. No div tables.
- Queue rows: one row is one tab stop in the table (roving tabindex: arrow or `j/k` move). Actions inside the row are real buttons reached by Tab from the row, with accessible names that include the target ("Verify Hotel Anjali", "Reveal number for Hotel Anjali").
- Sort and filter controls are native `<select>` and buttons; sort state is `aria-sort`.
- Time cells use `<time datetime>`; relative text and exact text both present.
- Counts and statuses have text; icons are `aria-hidden` and paired with a word.
- Preview card: a landmark `region` with `aria-label="Job as a worker will see it"`. Highlighted hits use `<mark>` with a visually hidden "Hit:" prefix.
- Dialogs use `role="dialog"` (`alertdialog` for Remove), `aria-modal`, a labelled heading and a described effects paragraph.
- Colour contrast per tokens: all text 4.5:1 or better, 7:1 for primary action labels (lime on ink exceeds it); focus ring 3:1 on both light and rail grounds.
- Zoom to 200 percent: no clipping, no horizontal page scroll below 1024 px (tables scroll inside their own container with `tabindex=0` and a label).
- Language: `lang="en"`. Respect `prefers-reduced-motion` (there is nothing to reduce).
- Targets: 32 px minimum on pointers, 40 px for Approve, Remove, Verify.

### 6.4 Motion

None. No transitions, no fade, no slide, no spinners, no skeleton pulse. Only the focus ring appears (instantly) and hover/pressed state changes colour instantly. Dialogs appear without animation. "Working" is text.

### 6.5 Session and privacy rules the UI enforces

- No admin data in `localStorage`, `sessionStorage`, cookies we set, the URL, the page title, or the console. Only the shortcut-off preference is stored.
- Revealed phones clear after 30 seconds, on tab hide, on dialog open, on sign out.
- The page sets `Referrer-Policy: no-referrer`, `noindex`, and a restrictive CSP (hosting protection is on the before-pilot list, D23).
- Screenshots: a "Hide numbers" switch is not needed because numbers are masked by default.
- Copy to clipboard is only offered for the revealed number and the TOTP key, never automatic.

---

## 7. Copy table

Voice: plain English, grade 5 to 6, 16 words or fewer per sentence, active voice, no "please", no exclamation marks, no emoji, never blame, say what happened, what is safe, what to do. Numbers and names are placeholders in whole sentences. Times are IST, 12-hour ("2:02 PM"), relative where stated. "Rs 900" style for money.

Placeholders: `{n}` number, `{business}`, `{title}`, `{area}`, `{time}`, `{rel}` relative time, `{label}` reason label, `{code}` error code, `{count}`, `{min}`, `{name}`.

### 7.1 Global and navigation

| Key | Text |
|---|---|
| appName | Find My Work Admin |
| skipToMain | Skip to main content |
| navMain | Main |
| navDashboard | Dashboard |
| navEmployers | Employers to verify |
| navHeld | Held jobs |
| navCategories | Categories |
| navAudit | Audit log |
| navMetrics | Metrics |
| navReports | Reports |
| navUsers | Users |
| navLater | Later |
| navWaitingCount | {n} waiting |
| navStartsSoon | A job starts soon |
| signedInAs | Signed in as {name} |
| signOut | Sign out |
| sessionEnds | Session ends in {rel} |
| updated | Updated {rel} |
| refresh | Refresh |
| refreshing | Refreshing |
| close | Close |
| cancel | Cancel |
| tryAgain | Try again |
| working | Working |
| shortcutsOpen | Keyboard shortcuts |
| shortcutsHint | j and k move, a approve, r remove, ? help |
| shortcutsOff | Turn off letter shortcuts |

### 7.2 Sign-in, second step

| Key | Text |
|---|---|
| signInTitle | Admin sign in |
| signInEmail | Email |
| signInPassword | Password |
| signInShow | Show |
| signInHide | Hide |
| signInButton | Sign in |
| signInWorking | Signing in |
| signInFootnote | This site is for the Find My Work team. |
| signInLocked | Locked out? Use the recovery steps in the admin runbook. |
| signInBad | That email or password is not right. |
| signInRate | Too many tries. Wait 15 minutes, then try again. |
| enrolTitle | Set up your second step |
| enrolStep | Step {n} of 2 |
| enrolIntro | This site needs a code from an authenticator app each time you sign in. Use any authenticator app on your phone. |
| enrolScan | Scan this picture with the app |
| enrolManual | Cannot scan? Enter this key in the app |
| enrolType | Type: time based, 6 digits |
| enrolCopyKey | Copy key |
| enrolKeyCopied | Key copied |
| enrolEnter | Enter the 6 digit code the app shows |
| enrolConfirm | Confirm and finish |
| enrolRecoveryTitle | Keep a way back in |
| enrolRecovery1 | Save the key above in your password manager. It is the only recovery copy. |
| enrolRecovery2 | Do not save a screenshot of it in a shared folder. |
| enrolRecovery3 | If you lose the app and the key, you cannot sign in. A database owner has to reset it. |
| enrolDone | Second step is on. You are signed in. |
| codeTitle | Enter your code |
| codeIntro | Open your authenticator app and enter the 6 digit code for Find My Work Admin. |
| codeLabel | 6 digit code |
| codeContinue | Continue |
| codeBad | That code is not right. Wait for a new one and try again. |
| codeClock | If it keeps failing, check the time on your phone. |
| codeRate | Too many tries. Wait a few minutes, then try again. |
| codeOtherAccount | Use a different account |
| codeNeeded | Enter your code to continue. |

### 7.3 Access and session

| Key | Text |
|---|---|
| noAccessTitle | You do not have access |
| noAccessBody | This account is not set up for the Find My Work admin site. |
| noAccessHelp | If this is your account, ask the owner to add it. |
| sessionWarn | Your session ends in 5 minutes. |
| sessionStay | Stay signed in |
| sessionEndedTitle | Your session has ended |
| sessionEndedBody | Nothing was lost on the server. Sign in again to carry on. |
| sessionEndedButton | Sign in again |
| inactiveOut | You were signed out after 30 minutes without use. |
| signedOutTitle | You are signed out |

### 7.4 Dashboard

| Key | Text |
|---|---|
| dashTitle | Dashboard |
| dashWaiting | Waiting for you |
| dashNothing | Nothing is waiting. |
| dashSomeWaiting | {n} waiting. |
| dashOldest | Oldest has waited {rel}. |
| dashSoonest | Soonest start: {rel}. |
| dashPromise | Target: usually within a day. |
| dashOverDay | Over a day |
| dashOpenQueue | Open queue |
| dashToday | Today |
| dashNewEmployers | New employers |
| dashJobsPosted | Jobs posted |
| dashJobsApproved | Jobs approved |
| dashJobsRemoved | Jobs removed |
| dashNewSeekers | New seekers |
| dashApplications | Applications |
| dashVerified | Employers verified |
| dashActions | Admin actions |
| dashNeedsLook | Needs a look |
| dashStartsIn | A held job starts in {rel}: {title}. |
| dashReviewNow | Review now |

### 7.5 Employers queue

| Key | Text |
|---|---|
| empTitle | Employers to verify |
| empSummary | {n} waiting. Oldest has waited {rel}. |
| empEmpty | No employers are waiting. |
| empEmptyHint | New ones show here when they sign up. |
| empColBusiness | Business |
| empColType | Type |
| empColArea | Area |
| empColJoined | How they joined |
| empColPhone | Phone |
| empColWaiting | Waiting |
| empJoinedSelf | Self sign-up |
| empJoinedAssisted | Added with you |
| empAssistedYes | Assisted: Yes |
| empAssistedNo | Assisted: No |
| empJobsHeld | {n} job held |
| empJobsHeldPlural | {n} jobs held |
| phoneMasked | Phone number hidden |
| phoneReveal | Reveal number |
| phoneRevealFor | Reveal number for {business} |
| phoneHide | Hide number |
| phoneConfirm | Show this number? This is recorded in the audit log. |
| phoneShow | Show number |
| phoneShown | Shown. Recorded. |
| phoneCopy | Copy number |
| phoneCopied | Number copied |
| phoneFail | Could not show the number. Nothing was recorded. |
| verifyButton | Verify |
| verifyFor | Verify {business} |
| verifyTitle | Verify {business} |
| verifyEffects | After you verify, their jobs skip the first-job check, workers see the exact address of a business place, and workers get the number when accepted. |
| verifyAssisted | I sat with this employer |
| verifyNote | Note (optional). A few words, no phone numbers. |
| verifyConfirm | Verify employer |
| verifyNoUndo | This cannot be undone on this site. |
| verifyDone | Verified {business}. |
| verifyAlready | Already verified. Nothing changed. |
| rejectButton | Reject |
| rejectFor | Reject {business} |
| rejectTitle | Reject {business} |
| rejectBody | They stay unverified. Their first job is still checked. They are not told why. |
| rejectNote | Note (required). A few words, no phone numbers. |
| rejectConfirm | Reject employer |
| rejectDone | Rejected {business}. |
| noteTooShort | Write at least 3 characters. |
| noteHasNumber | Remove the phone number from the note. |
| noteCount | {n} of 80 |

### 7.6 Held jobs

| Key | Text |
|---|---|
| heldTitle | Held jobs |
| heldSummary | {n} waiting. Oldest has waited {rel}. |
| heldEmpty | No jobs are held. |
| heldEmptyHint | First jobs from new employers show here. |
| heldSort | Sorted by soonest start |
| heldStartsIn | Starts in {rel} |
| heldStarted | Started |
| heldPreviewLabel | Job as a worker will see it |
| heldOnlyYou | Only you see |
| heldEmployerNew | New, not verified |
| heldEmployerVerified | Verified |
| heldFirstJob | First job: {yesno} |
| heldPosted | Posted {rel} ago |
| heldPayOk | Pay is within the normal range. |
| heldPayLow | Pay is below the soft floor. |
| heldPayHigh | Pay is above the amount we ask employers to check. |
| heldHits | Screening: {n} hit |
| heldHitsPlural | Screening: {n} hits |
| heldNoHits | Screening: no hits |
| heldHit | Hit |
| heldHitPhone | Phone number in the details |
| heldHitLink | Link in the details |
| heldHitMoney | Asks for money |
| heldHitWord | Word on the watch list |
| heldRequestId | Request {id} |
| approveButton | Approve |
| approveNote | Approve makes the job visible to workers now. |
| approveDone | Approved. Workers can see this job. |
| approveAlready | Already approved. Nothing changed. |
| approveStarted | This job has already started. It cannot be approved. You can remove it. |
| approveGone | This job is no longer waiting. It was removed or cancelled. |
| removeButton | Remove |
| removeTitle | Remove this job |
| removeBody | The employer sees "Under review" and is not told why. Workers who applied are released. No compensation is created. This cannot be undone on this site. |
| removeReasonLabel | Reason (required) |
| removeReasonNeeded | Choose a reason. |
| reasonScamFee | Fee asked from the worker |
| reasonOffPlatform | Contact outside the app |
| reasonAdult | Adult content |
| reasonDuplicate | Same as another job |
| reasonWrongCategory | Wrong category |
| reasonOther | Other |
| removeNote | Note (required for Other). A few words, no phone numbers. |
| removeTypeWord | Type REMOVE to confirm |
| removeStartedWarn | This job has already started. {n} workers are confirmed. Removing it releases them. |
| removeConfirm | Remove job |
| removeDone | Removed. Reason: {label}. |
| removeAlready | Already removed. Nothing changed. |
| heldNoLongerWaiting | No longer waiting |
| heldNew | {n} new. |
| heldShowNew | Show |

### 7.7 Categories

| Key | Text |
|---|---|
| catTitle | Categories |
| catSummary | {n} categories. Changes show in the app within a few minutes. |
| catAdd | Add category |
| catColOrder | Order |
| catColName | Name shown |
| catColSlug | Slug |
| catColStatus | Status |
| catColUsed | Used by |
| catShown | Shown |
| catHidden | Hidden |
| catAlwaysShown | Always shown |
| catUsed | Used by {jobs} jobs and {seekers} seekers |
| catUsedOne | Used by 1 job and {seekers} seekers |
| catNotUsed | Not used yet |
| catSlugFixed | Fixed. Used by jobs or seekers. |
| catSlugWarn | The slug cannot be changed after the first job or seeker uses it. |
| catAddName | Name shown to workers and employers |
| catAddSlug | Slug (letters, numbers and hyphens) |
| catAddLabel | Admin label |
| catSeekersSee | Seekers will see: {name} |
| catRename | Rename |
| catRenameDone | Renamed to {name}. |
| catHide | Hide |
| catHideConfirm | Hide {name}? New jobs and profiles cannot use it. {jobs} existing jobs and {seekers} seekers keep it. |
| catHideButton | Hide category |
| catHideDone | Hidden: {name}. |
| catShow | Show |
| catShowDone | Shown: {name}. |
| catMoveUp | Move up |
| catMoveDown | Move down |
| catOrderUnsaved | Unsaved order changes |
| catSaveOrder | Save order |
| catDiscard | Discard changes |
| catOrderSaved | Order saved. |
| catUndo | Undo |
| catNameTaken | A category with that name already exists. |
| catSlugTaken | That slug is already used. |
| catSlugBad | Use 2 to 30 letters, numbers and hyphens. |
| catNameBad | Use 2 to 40 characters. |
| catLeave | You have unsaved order changes. Leave this page? |

### 7.8 Audit log

| Key | Text |
|---|---|
| auditTitle | Audit log |
| auditEmpty | No actions in this period. |
| auditShow30 | Show last 30 days |
| auditFilterAction | Action |
| auditFilterAdmin | Admin |
| auditFilterTarget | Target type |
| auditFilterFrom | From |
| auditFilterTo | To |
| auditFilterId | Target id |
| auditApply | Apply |
| auditClear | Clear |
| auditNoMatch | Nothing matches these filters. |
| auditColWhen | When |
| auditColAdmin | Admin |
| auditColAction | Action |
| auditColTarget | Target |
| auditColResult | Result |
| auditColDetail | Detail |
| auditYou | You |
| auditSensitive | Sensitive |
| auditNewer | Newer |
| auditOlder | Older |
| auditRange | Showing {n} rows from {from} back to {to}. |
| actApproveJob | Approved job |
| actRemoveJob | Removed job |
| actVerifyEmployer | Verified employer |
| actRejectEmployer | Rejected employer |
| actRevealPhone | Revealed phone number |
| actUpsertCategory | Changed category |
| actSignIn | Signed in with second step |
| auditDetailReason | Reason: {label} |
| auditDetailAssisted | Assisted: {yesno} |
| auditDetailOrder | Order {from} to {to} |

### 7.9 Metrics

| Key | Text |
|---|---|
| metricsTitle | Metrics |
| metricsIntro | A rate needs enough cases before it means anything. Tiles with too few cases show no figure. |
| metricsPeriod | Period |
| metricsPeriod7 | Last 7 days |
| metricsPeriod28 | Last 28 days |
| metricsPeriodAll | All time |
| metricsNotEnough | Not enough data yet |
| metricsCases | {n} of {min} {unit} |
| metricsEnough | {n} {unit} |
| metricsTarget | Target: {target} |
| metricsOnTarget | On target |
| metricsBelow | Below target |
| metricsWatch | Watch |
| metricsInfo | Informational |
| metricsNotAvailable | Not available yet |
| metricsNotDecisionGrade | Not decision-grade until attendance is marked on 70% of completed jobs. |
| metricsNotAGate | Informational. Not a gate. |
| metricsSplitHand | Added with you |
| metricsSplitSelf | Self sign-up |
| metricsTileFail | Could not load. |
| unitJobs | jobs |
| unitEmployers | employers |
| unitSlots | slots |
| unitVacancies | vacancies |
| unitWeeks | weeks |

### 7.10 States and errors

| Key | Text |
|---|---|
| stateLoading | Loading |
| stateSlow | Still loading. This is taking longer than usual. |
| stateStale | This list may be out of date. Last updated {rel} ago. |
| stateOffline | You are offline. The page shows the last data we have. |
| stateOfflineAction | You are offline. |
| errPage | This page could not load. Nothing was changed. |
| errServer | Something went wrong on our side. Nothing was changed. Code: {code}. |
| errNetwork | Could not reach the server. Nothing was changed. Check the row, then try again. |
| errUnknown | That did not work. Nothing was changed. Code: {code}. |
| errConflict | Someone changed this while you were working. The latest version is shown. |
| errInvalidState | This job changed while you were looking. The latest version is shown. |
| errRate | Too many actions in a short time. Wait a minute, then try again. |
| errNotAdmin | You do not have access. |

---

## 8. Test states the Frontend Developer must cover

Unit and component tests with a mocked Supabase client; end-to-end with Playwright against the local stack and seeded personas (ARCHITECTURE seed: ADMIN with `aal2` simulated, NEW employer, TRUSTED employer, HELD first job).

Auth and access
1. Sign-in: wrong password shows one generic message; five failures show the rate-limit message and a disabled button.
2. Account with no verified factor is redirected to Enrolment from every route; no data call is made before enrolment.
3. Account with factor but aal1 is redirected to the TOTP prompt from every route; the first requested page opens after the code.
4. Enrolment: QR and manual key shown, key not present in storage or URL, wrong code message, success message, unconfirmed factor replaced on reload.
5. Signed-in non-admin sees the "You do not have access" page and no rail or data; an admin whose role is removed mid-session is moved there on the next call.
6. Session expired (`UNAUTHENTICATED`) mid-dialog: modal shown, text restored after sign-in and code, action not repeated.
7. Inactivity sign-out clears revealed numbers and page data.

Queues and actions
8. Each queue: loading skeleton, empty, error with Try again, stale strip after a failed refresh, offline strip with actions disabled.
9. Employers queue row: masked phone; reveal confirm, number shown for 30 seconds then masked again; reveal failure message; audit call made once.
10. Verify with the assisted box on and off; Reject requires a note; a note with a 10-digit run is refused.
11. Held jobs sorted by soonest start; warning chips at under 3 hours and under 1 hour; started job shows "Started" with Approve disabled.
12. Preview card matches the worker card fixture exactly; screening hit text is highlighted with the word "Hit" (not colour alone).
13. Approve: success, already approved (no error styling), `JOB_STARTED`, not found, `VERSION_CONFLICT`, `RATE_LIMITED`, timeout then re-read before re-enable.
14. Remove: each of the six reason codes sends the exact code; no reason blocks submit; `other` needs a note and the typed word; a started job always needs the typed word.
15. Double safety: double click and double `a` send one call; same request id reused on retry; second tab gets "Already approved" without error styling.
16. Row removal moves focus to the next row; last row moves focus to the empty heading.

Categories, audit, metrics
17. Categories: add (slug rules, duplicates), rename, hide with counts, show, "Other" cannot be hidden, slug read-only once used, order numbers and move buttons produce one save call, unsaved-changes warning, undo within 10 seconds.
18. Audit log: filters sent as codes, cursor paging newer and older, stable page while new rows arrive, row shows no name, phone, address or free text (fixture with a phone in `details` is not rendered), "Revealed phone" rows marked Sensitive.
19. Metrics: each of M1 to M12 below its minimum shows "Not enough data yet" and no figure; at the minimum shows the figure; M5 below target shows the decision-grade note on M4, M7, M8; unavailable metric shows "Not available yet".

Accessibility and quality
20. Keyboard only: skip link, `j/k/a/r/p/?`, `g` sequences, letter shortcuts off preference, Esc returns focus to opener, dialog focus trap.
21. Axe has no violations on every page and dialog; tables have captions and scoped headers; 200 percent zoom has no clipping; focus ring visible on rail and content.
22. No motion: no CSS transition or animation present (assert computed styles), no spinner element.
23. No PII or secrets in storage, URL, console or document title during all flows (automated scan of the E2E run).
24. Copy: every visible string comes from the copy table; no string contains "please" or "!"; none longer than 16 words.

---

## 9. Open UX questions (with defaults)

| # | Question | Default |
|---|---|---|
| Q1 | Phone reveal for verification has no backend function (`admin_get_contact` needs a report id) | Add an audited `admin_reveal_phone(employer, purpose)` for verification, rate-limited (for example 30 an hour), written to `audit_log` before the number is returned. Until then the Reveal button is hidden and the founder calls from Studio |
| Q2 | TOTP has no recovery codes and a lost device locks the founder out | Enrol the same key on two devices at set-up and keep the key in a password manager; reset by a database owner per runbook |
| Q3 | Where does a verify or reject note go, given the audit log holds codes and ids only | Store in the verification record (private table), not in `audit_log`; the audit row stores only a boolean "note present" |
| Q4 | Does a reject RPC exist for employers | Add `admin_reject_employer(employer, note)` in S2; if not built, hide Reject and the founder simply leaves the employer in the queue |
| Q5 | Should the founder see the employer's address and landmark when reviewing a held job | No. Review the public card and screening only; the landmark stays sealed. Address text is shown only on the employer detail page (later), with the same reveal and audit pattern |
| Q6 | Time-to-start warning thresholds | Warning under 3 hours, danger under 1 hour; config values |
| Q7 | Typed confirmation for every Remove | Only for `other` and for started jobs, because the fixed reason is itself a deliberate step. Switch to typed word for all if the founder wants more friction |
| Q8 | Show a rate below the minimum sample with a warning | No figure in v1. Revisit if the founder wants to see early numbers |
| Q9 | Undo for Approve and Remove | None in v1. If `admin_restore_job` is built, add a 10 second Undo bar |
| Q10 | Session length and inactivity timeout | 8 hours session, 30 minutes inactivity sign-out, aal2 checked live on every call |
| Q11 | Rail count chips: exact count or capped | Exact, capped at 99+ |
| Q12 | Desktop minimum | 1024 px designed; 768 px works as a single column; no phone layout |
