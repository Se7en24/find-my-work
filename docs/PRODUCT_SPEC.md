# Product Spec: Find My Work (FMW), hyperlocal micro-job app

Version 0.6 | Launch area: Kottayam, Kerala | Platforms: Android first, iPhone after the app works (one Flutter codebase) | UI language: English only for the pilot

Authority order: DECISIONS.md (D1 to D25) wins over this file. This file wins over UX_FLOWS.md and ARCHITECTURE.md on product behaviour (ARCHITECTURE.md "Canonical parameters" table holds the numeric values; this file states the rules). Slices and acceptance criteria live in BACKLOG.md. Founder decision points are listed in BACKLOG.md "Founder gates".

## Changelog

### v0.6 (2026-11-25), slice 3 planning (the worker's real feed) and D23 wording
- F7, F9, F10 made exact for slice 3: the feed is real data (the mock is removed), its single order (rescue boost, IST day, nearest), what a card and the detail show, what they never show, the filters (date chips, category chips from the database table, pay type with an optional minimum, distance), thin-supply behaviour for 0 to 3 jobs, offline cache and the 2-second budget with how it is measured. "This week" becomes "Next 7 days"; the pay filter is a pay type, not a range across types.
- 5.11 clarified: for exact business premises the exact POINT and a 100 m distance may show, but the address TEXT and landmark note stay sealed until acceptance (D22 C16); the household label and the approximate circle are restated for the feed and the detail; the seeker's location input is the saved area only, no GPS in the pilot build (new deferred row in section 12 with what adding it needs).
- Section 7: the category list is the seeded starting set; it lives in the database and the admin can add categories without an app release (D23). Section 9: how the feed budget is measured. Section 13: new item 10 (seeker GPS).
- Authority line updated to D1 to D25.

### v0.5 (2026-11-23), slice 2 planning and D22 wording
- F16 rewritten for the real post form: one pay amount and type, pay floor warning and high-side guard, category from the same slug list as seeker skills, place chosen as "my business place" or "a different place", private places need an address note, no photo, no repost.
- F30, F31, F32 made exact: what "held" means for the employer, the founder's verify and approve/remove procedure (Supabase Studio plus audited functions, no admin app), what screening looks at, what is never public (address, household name, exact pin). Employers are not browsable.
- D22 wording applied: F4 (skills are category slugs, languages a fixed list, no bio, no stored seeker location, area only), F5 (address text is stored sealed), 5.11 (household label "Home in <area>", exact pin only for a verified employer or after the first job is released, exact job address deleted 7 days after the job), section 9 (personal data bullet: phone in three places, location minimised).
- 5.7 gains the exact founder procedure and its honest limit (claims snippet locally, real second-factor sign-in before the pilot).

### v0.4 (2026-11-22)
- D19 applied: F2 rewritten (one account, two separate spaces; home space chosen at sign-up with two role cards; plain top-bar label; deliberate switch in the Me tab; one-time setup on first switch). New section 5.13 "Spaces" holds the rules; F1, F3, F4, F5 clarified. D20 noted in 9 (Crashlytics, later). Pin picker (F5) is a separable last step of slice 1; open question 3 updated (OSM public tiles for development only).
- Proof requirements for slice 1 live in BACKLOG.md (each AC names its test layer).

### v0.3 (2026-11-22)
- Reconciled every D17 ruling (REALITY_CHECK_v0.2 section 3 contradictions). Rating gate: ratings open after job completion; "I was paid" is only a trust signal (F23, F40). Posting lead time 120 min new / 60 min trusted (F16). Backups default 1 only when N is 3 or more and N + B must respect the new-employer cap (F30, F47). Employers see only "New" and "Low reliability" (F24). Compensation base is the job minimum pay, hourly pay x up to 8 hours, cap Rs 300; unanswered "I received it" auto-settles after 7 days (F42). No photos in the pilot. Distance bands 2 km, circle radius 750 m. "Still coming?" about 28 h before start. Excused cancellation once per 30 days (5.10). Un-accept rules approved (5.9). Founder decisions 1 to 4 and 6 closed.
- Section 6 rewritten: one contact window plus an explicit, complete list of three exceptions, and the new "Yes, I'm coming" surface (a new employer sees a worker's number only after the worker taps it).
- Founder is named as the person who creates verified employers and approves held posts before S8, through audited admin functions in Supabase Studio (5.7). Map provider decision moved to before S1 (13).
- M10 and M11 given real data capture (section 10); M11 is informational only.
- Un-accept section 5.9 is now approved (D17).
- BACKLOG estimate republished as a 90 to 140 working-day range.

### v0.2 (2026-11-21)

- Propagated D3 (direct payment, "I was paid"), D5 (English only), D6 (worker cancel), D7 (mutual ratings), D8 (48h contact window, one definition), D9 (backups), D10 (name: Find My Work / FMW), D11 (attendance never marked), D12 (approximate location), D13 (reliability ladder), D14 (local-first), D15 (employer late-cancel tiers, same-day rescue), D16 (Android first, design quality).
- F6 changed: no language switcher. Strings in ARB files so Malayalam can be added later.
- F8 (seeker map tab), F15 (saved searches), F17 (repost and templates), F34 to F38 (admin SPA) moved to Deferred (section 12).
- F19 rewritten for backups; F20/F21 for D11/D15; new F39 to F46 (worker cancel, un-accept, I was paid, reliability ladder, employer cancel tiers, same-day rescue, approximate location, auto-complete).
- Section 10 rewritten: every pilot metric now has a formula, denominator and minimum sample size, and is marked if it depends on employers marking attendance.
- Non-code launch items (entity, DLT, store accounts, lawyer, iOS CI) moved out of the build path into BACKLOG "Before real pilot (deferred per D14)".
- Added rule: no real outside user uses the app before the report, block and account-deletion slice (S7) and minimal admin (S8) are done.
- Contradictions removed (C-01 to C-13 of REALITY_CHECK): one contact window, one rating window (7 days), 24h early/late split, DOB collected once at onboarding for everyone, OTP resend 60s, feed page size 20.

### v0.1 (2026-11-21)
Initial draft.

---

## 1. Problem
Small employers in Kerala (caterers, workshops, restaurants, shops) need short-notice staff. Today they pay for Meta ads or rely on WhatsApp groups and word of mouth. Young people and others wanting temporary or part-time work have no single place to see what is open near them today or this week.

## 2. Product vision
A free, location-first job board for micro jobs and temporary work. Seekers open FMW and see what is available nearby. Employers post in about a minute, at no cost, and get staff without paying for ads. Trust (reliability, ratings, backups) is what makes it better than a WhatsApp group.

The app name is a single config/theme token (D10) and must stay replaceable in code.

## 3. Users
| Persona | Example | Core need |
|---|---|---|
| Seeker | 19-year-old wanting weekend catering for pocket money | Find nearby paid work for a specific day, fast |
| Employer | Workshop owner short of one helper | Fill a role quickly, with a backup if someone drops out |
| Admin | Product owner (only admin in pilot, plus one named backup) | Keep the platform clean and safe |

## 4. Scope by stage

### Stage 1 (Kottayam pilot)
Matching, trust and attendance. Pay is settled directly between employer and worker. The app records but does not verify payment (D3).

### Stage 2
Chat, in-app UPI payments with escrow (late-cancel compensation taken automatically), multi-district expansion, Malayalam UI, seeker map tab, admin web app.

### Stage 3
Featured posts, agency accounts, subscriptions.

## 5. Stage 1 functional requirements

Legend: [Now] built in Stage 1 slices. [Deferred] not built until the trigger in section 12.

### 5.1 Accounts and onboarding
- F1 [Now]. Phone number (+91) and SMS OTP login. During the local phase this uses fixed test OTP numbers (D14). OTP resend after 60 seconds; a real code expires after 300 seconds. One phone number is one account (one identity), which is what makes ban and record rules hold (D19).
- F2 [Now, rewritten by D19]. **One account, two separate spaces.** At first sign-up the user picks a home space with two big cards, "I want work" or "I'm hiring". The top bar shows only a plain, non-tappable label of the current space. The deliberate switch is a button in the Me tab. The first switch to a space not yet set up needs a short one-time setup; later switches are instant. Full rules in 5.13.
- F3 [Now]. Age gate: 18 or older, and date of birth collected once at onboarding for everyone. DOB cannot be edited afterwards (audited admin correction only). Terms and privacy consent (version and timestamp) is part of the same onboarding.
- F4 [Now, wording changed by D22 C2, C5]. Seeker profile (the Finding work space): name, skills (picked from the job category list, stored as category slugs), languages (a fixed list), preferred radius, and a town-level area picked from the Kottayam area list. No free-text bio and no stored seeker coordinates (the area and its centre are all that is used). DOB is on the account, not asked again. Seeker photo is [Deferred] (see 12).
- F5 [Now, wording changed by D22 C10, C16]. Employer profile (the Hiring space): business or person name, business type (including private/home-based), address text (stored sealed, never shown back to other users) and map pin. Other users see a household employer only as "Home in <area>"; the real name is shown to an accepted worker only. The pin picker is a separable last step of slice 1 (OpenStreetMap via flutter_map; see 13, item 3).
- F6 [Now, revised]. English only (D5). No language picker, no language switcher. Every user-facing string lives in ARB files so Malayalam can be added without rework. Screening of job text must still catch Malayalam and Manglish scam wording even though the UI is English.

### 5.2 Seeker features
- F7 [Now]. Nearby jobs feed on real data. **Order (one, fixed, server side):** same-day rescue jobs first for the affected worker (F44, trusted employers only), then IST day (soonest day first), then nearest (published point, 100 m steps). Page size 20, loaded as you scroll, pull to refresh. **Listed:** jobs that are open (or filled with a free standby place, shown as "open for standby"), cleared by moderation, starting at least 30 minutes ahead, within the worker's distance, of an active employer, and not the worker's own. Held, removed, cancelled, expired and started jobs are never listed and look the same as a job that never existed. **A card shows:** title, category, pay and pay type, day and time, distance (a 2 km band for approximate places, 100 m steps for exact premises), places left and standby places left, the employer label and rating ("New" until ratings exist). **Thin supply (a pilot with 0 to 3 jobs):** a count when the page is not full; with fewer than 4 jobs in range at the default distance a "Farther away" section adds up to 5 more at the widest distance; a distance the worker chose is respected ("Show farther" is offered); with 0 jobs anywhere an honest empty state with Refresh and Change area (no invented jobs, no saved-search or alert prompt). **Offline:** the last first page is shown, labelled with when it was saved, for up to 24 hours, and cleared at logout. **Location input:** the worker's saved area only (5.11); the feed never asks for GPS.
- F8 [Deferred]. Seeker map tab. Employers still get a pin picker.
- F9 [Now]. Filters, combined with AND, with one "Clear all": date (Today, Tomorrow, Next 7 days, pick a date; days are IST), category (chips read from the database category table, any of several), pay (per day, per hour or whole job, plus an optional minimum amount that applies only to the chosen type), distance (5, 10, 25 km, anywhere in Kottayam; default is the worker's saved distance). There is no sort selector.
- F10 [Now]. Job detail (worker view): description, requirements if any, pay and pay type, schedule (IST), places left and standby places left, the location treatment (5.11: a distance band and a 750 m map circle for approximate places, the exact point on the map and the distance for exact premises; never the street address text, never the exact point of a private place), and an employer card inside the detail (label, business type for non-household employers, rating or "New"). No phone number, no address text, no list of other applicants, no "verified" tag in the first build. A job that is no longer available shows one calm message. Applying arrives in the next slice (F11); there is no employer profile page or employer list in the pilot (D22 C11).
- F11 [Now]. Apply with an optional short message (open sheet, then Send).
- F12 [Now]. Withdraw a pending application with no penalty.
- F13 [Now]. "My jobs": Pending, Accepted (with a Standby chip for backups), Completed, Rejected/Withdrawn.
- F14 [Now]. Employer contact (call and WhatsApp) revealed to an accepted, confirmed (non-backup) worker only, during the contact window (D8, section 6).
- F48 [Now]. "Yes, I'm coming" button on the accepted booking (section 6.2). One tap, no undo; it is also the answer to the "Still coming?" prompt (F26).
- F15 [Deferred]. Saved searches and alerts.
- F39 [Now]. Worker cancel after acceptance (D6). See 5.8.
- F40 [Now]. "I was paid" confirmation (D3). See 5.4.

### 5.3 Employer features
- F16 [Now]. Post a job from the Hiring space: title, category (the same list as seeker skills), description, optional requirements, pay, date, start and end time, place, Needed (N), Backups (B).
  - **Time.** Start must be at least 120 minutes ahead for a new employer and 60 minutes ahead for a trusted employer, and within 60 days; end after start; a new employer's job is at most 24 hours. Times are IST.
  - **Pay.** One fixed amount plus a type (per day, per hour, fixed total); no ranges, no "negotiable". The amount is the compensation base (F42). A soft warning (never a block) shows below Rs 400 per day or Rs 60 per hour ("fewer people may apply") and is also flagged for the founder; a "check the amount" prompt shows above Rs 2 000 per day or Rs 400 per hour; above Rs 50 000 is refused.
  - **Headcount.** Needed (N) and Backups (B) with the D17 defaults in F47; a new employer's N + B is at most 5.
  - **Place.** "My business place" (the server reuses the employer's saved pin and address; the app never reads them back) or "A different place" (pin picker plus an address note). A private place (a home, or any site that is not the employer's business premises) always needs a pin and an address note. The address note is stored sealed, is never returned by any API and never appears in a notification; it is shown only to a Confirmed worker after acceptance and is deleted 7 days after the job (5.11).
  - **After publishing** the employer sees the post in My Posts as Live (open) or Under review (held, see F30). No photo (Deferred), no repost or template (F17), no edit in the first slice (F20 arrives later); a post nobody has taken can be cancelled by its owner (recommended for slice 2, founder gate G17 in BACKLOG).
- F17 [Deferred]. Job templates and repost.
- F18 [Now]. Applicant list: name (first name plus initial until accepted), reliability band, rating, completed-job count. No raw cancel or no-show counts.
- F19 [Now, rewritten by D9]. Accept or reject. Accepts up to N become Confirmed. Further accepts up to B become Backups in order of acceptance time. A filled job stays open for standby applicants while backup places remain. Remaining pending applicants stay pending until the employer rejects them or the job ends.
- F20 [Now]. Edit a job; cancel a job. Cancel follows the D15 tiers (F42). Material edits after acceptance require each accepted worker to re-confirm (worker who declines is released with no penalty).
- F21 [Now]. After the job ends: mark Completed, mark each Confirmed worker Attended or No-show, 48h correction window. If never marked, D11 applies (F46).
- F22 [Now]. Worker contact revealed to the employer only for Confirmed workers (never Backups), within the window, and for a new (unproven) employer only after the worker taps "Yes, I'm coming" (section 6.2).
- F41 [Now]. Un-accept: employer removes an accepted worker. Rules in section 5.9 (approved, D17).
- F47 [Now]. Employer can turn Backups off per job. Default (D17): B = 1 only when N is 3 or more AND N + B fits the employer's posting cap (a new employer's cap is 5 workers in total, so N = 5 defaults to B = 0 and N = 4 to B = 1); otherwise 0. Shown on the post form.

### 5.4 Payment record, ratings and reliability
- F23 [Now]. Mutual ratings (D7 as amended by D17): employer rates worker and worker rates employer, 1 to 5 stars plus an optional fixed tag, **after the job is completed** (not gated on payment). Ratings are hidden until both submit or 7 days pass. Rating window is 7 days from completion. Auto-completed jobs (D11) have no ratings; a No-show slot cannot be rated.
- F24 [Now]. Reliability score from attendance, completions, cancellations and no-shows, and the ladder in 5.10 (D13). Employers see only two labels (D17): "New" (under 3 scored events) and "Low reliability" (under 0.60); nothing is shown otherwise, never raw counts. More labels only after thresholds are defined.
- F25 [Now]. See F23 for visibility.
- F40 [Now]. "I was paid" (D3). After the employer marks the job Completed, each attended worker gets a prompt: "Did [employer] pay you?" with Yes or Not yet. The app records the answer, does not verify it, and states this on screen. **It is a trust signal only (D17): it never opens or blocks ratings.** It feeds the employer's "paid confirmed" band and metric M7. After the contact window closes the only route for an unpaid worker is Report (S7); the prompt says so.
- Rating gate (D17): ratings open at job completion (marked or confirmed by the employer, not auto-completed). There is no payment condition and no "day 3" rule.

### 5.5 Notifications
- F26 [Now]. Push for: application received, accepted, rejected, promoted from standby, job cancelled or edited, un-accepted, reminder 3 hours before start (replaced by an immediate reminder if accepted less than 3 hours before start), "Still coming?" about 28 hours before start (D9.4, D17; sent only to accepted workers who have not already tapped "Yes, I'm coming"; if the job is accepted less than 28 hours before start there is no prompt, the worker gets the Yes button and a plain reminder instead), employer attendance reminders at end +24h and +48h (D11), "I was paid" prompt and reminder at +3 days, rate-your-job, same-day rescue (F44), employer compensation owed and received.
- F27 [Now]. In-app notification centre, works with push permission denied.
- Saved-search match push is [Deferred] with F15.

### 5.6 Trust and safety
- F28 [Now]. Report a job or user with a reason.
- F29 [Now]. Block a user. The blocked party must not learn of it (error looks the same as a closed job).
- F30 [Now]. Phone-verified employer before posting. Posting limits from one table (ARCH): new employer 2 per rolling day, normal 5 per day, max 3 active jobs (a held job counts), new employers Needed plus Backups at most 5 in total, new-employer duration at most 24h. Minimum lead time 120 minutes (new) / 60 minutes (trusted). The first job of an unverified employer is always reviewed (held), and so is every later job of that employer until the founder approves one. The founder verifies the first 20 to 30 employers in person (D17) so their posts skip review; only the founder can do this, through the audited admin function in 5.7.
  - **What the employer sees while a post is held:** the post in My Posts with the chip "Under review" and the text "We check every new employer's first post, usually within a day. You will see it go live in My Posts." No edit, no applicants, nothing a seeker can act on. If the start time passes before review, the post expires and the employer is told to post again. A removed post shows "Not published" with no reason code. A held or removed post is invisible to every other user.
- F31 [Now]. Automatic keyword screening of job title, description, requirements and the address note, and of profile text (phone numbers in any digit form, links, fee and scam wording in English, Manglish and Malayalam). A block returns "cannot be published" without naming the rule; a hold goes to the founder queue (5.7); a pay below the floor or above the guard adds a flag to that queue. The founder reviews text, never a sealed address.
- F32 [Now]. Contact details never public. Neither is the exact job address: other users see only a distance band and a 750 m circle for private places; a household employer is shown only as "Home in <area>"; employers cannot be browsed or listed, a seeker sees an employer only through that employer's open job or their own application (D22 C10, C11).
- F33 [Now]. Terms and privacy accepted at signup with version and timestamp. In-app account deletion with 7-day grace.
- Captcha on OTP is [Deferred] (accepted abuse risk; per-phone limits, +91 only, daily SMS budget alert).

### 5.7 Admin
- F34 to F38 [Deferred as a web app]. In the pilot the founder uses Supabase Studio plus saved SQL views (pilot metrics, held queue, reports queue) and admin functions, each writing to the audit log. Build the admin web app when a second moderator exists. Founder is the only admin and names a backup (open decision).
- **Who does what before S8 (D17):** the founder, and only the founder, (a) creates verified employers (`admin_verify_employer`, called in Supabase Studio after meeting the employer in person; sets the employer to verified so their posts skip first-post review and get the "trusted" lead time and "gets the number on acceptance" behaviour), and (b) approves or removes held posts (`admin_approve_job`, `admin_remove_job`). These two functions are built in S2, not S8, are audited (who, what, when, reason), and are callable only by the allow-listed admin account. S8 adds ban/restore, the SQL views and the metrics.
- **Exact procedure (slice 2, no admin app).** The founder works in Supabase Studio (SQL editor). Reading is saved read-only queries (employers waiting for verification, held jobs with the soonest start first, recent audit rows). Acting is one audited function call per action from a documented snippet in `docs/ADMIN_RUNBOOK.md`: `admin_verify_employer(employer, assisted_onboarding, note)` after meeting the employer, `admin_approve_job(job)` or `admin_remove_job(job, reason_code)` for a held post. Four functions in all (with `get_my_admin_role`). The founder never edits tables by hand and never reads a sealed address. **Honest limit:** in the local phase the snippet sets the admin sign-in claims by hand (test data only); a real second-factor admin sign-in is a before-pilot item.

### 5.8 Cancellations, backups and rescue
- F39 Worker cancel (D6). A Confirmed worker can cancel from "My jobs". Kind is recorded as early (24h or more before start) or late (under 24h). Late cancels lower reliability more. The first cancel in any 30 days is excused, early or late (D17, see 5.10). If a backup exists the first backup is promoted automatically (D9.3); otherwise the spot reopens and the job returns to the feed. Contact is revoked immediately. Employer is told.
- F42 Employer cancel tiers (D15), measured from job start:
  - 24h or more: nothing recorded against the employer.
  - 8h to under 24h: logged on the employer record, no compensation.
  - Under 8h: compensation owed to each affected Confirmed worker, 25% of the compensation base, capped at Rs 300. **Base (D17):** the job's minimum pay; for hourly jobs, hourly rate x job hours up to 8 hours.
  - Under 2h: 50% of the same base, same cap.
  - Stage 1 has no money in the app: the amount is recorded, the employer pays the worker directly, the worker taps "I received it", and the employer cannot post new jobs until all owed amounts are settled. A worker who does not answer within 7 days: the record auto-settles (D17). Repeat late cancels show on the employer profile as a band.
  - Genuine emergency (D17): the employer picks a reason; the cancel is flagged for founder review; posting is not blocked until the review decides.
  - While compensation is owed the employer and that worker keep each other's contact (section 6.3, exception B).
  - Backups are never penalised or compensated when the employer cancels.
- F44 Same-day rescue (D15, D17). Trigger: **any employer job cancel, or any un-accept, under 24h before start**. The affected Confirmed worker gets an immediate push listing open jobs for the same day (if there are none, an in-app note only, no push), and those jobs rank first in their feed until the end of that day (IST).
- F45 Backups (D9): placement, auto-promotion, "Still coming?" about 28 hours before start with unconfirmed flag and employer swap (the swapped-out worker goes to Standby with no penalty and no compensation), release of unused backups with a small positive reliability credit and no penalty. Backups do not see employer contact until promoted.

- F46 Auto-complete (D11). Employer is reminded at job end +24h and +48h. If attendance is still unmarked at +72h the job auto-completes with no reliability effect, no paid prompt and no ratings; it counts as auto-completed in metric M5.

### 5.9 Un-accept (approved, D17)
Employer can un-accept a Confirmed worker at any time. The worker is never penalised.
- 24h or more before start: allowed, worker is notified, no compensation, counted on the employer record, promotion of the first backup follows.
- Under 24h before start: counts on the employer record and the F42 tiers apply to that worker only (8h to under 24h: logged, no money; under 8h: 25%; under 2h: 50%; same base and cap). F44 rescue applies to that worker.
- A worker who was flagged unconfirmed after the "Still coming?" prompt can be swapped out by the employer when a backup exists: the worker goes to Standby (a backup place behind existing backups), no penalty, no compensation, not counted against the employer.
- Contact is revoked on un-accept, except the compensation exception (section 6.3, B) when compensation is owed.

### 5.10 Reliability ladder (D13)
- Score built from attended, completed, early cancel, late cancel, no-show (weights in app config; formula per ARCH). A neutral start applies.
- Thresholds apply only after at least 3 scored events; below that the band is "New".
- 0.60 and above: normal.
- Below 0.60: warning shown to the worker and a "low reliability" tag shown to employers.
- Below 0.45: restricted. The worker may hold 1 active booking and cannot apply to jobs starting within 24h.
- Below 0.30: applications paused for 7 days.
- Events older than 90 days count half. No permanent ban from score alone.
- Excused cancellation (D17): the first worker cancel in any rolling 30 days, early or late, is excused (no score effect). Genuine emergencies are flagged for founder review instead of being auto-counted. A swapped-out unconfirmed worker (5.9) has no event at all.
- Employers see only "New" and "Low reliability" (F24). The full ladder messages are for the worker.
- Backup release credit is small and positive. Backups are never penalised for employer cancel. D11 auto-completed jobs have no effect.

### 5.11 Location privacy (D12)
- Private or home-based jobs show an approximate circle (radius 750 m) and a distance band in uniform 2 km steps ("about 4 to 6 km away"). The circle centre is a fixed offset per place (one centre for every post at the same place), never re-randomised. Household jobs are allowed with the approximate pin only (D17). A household employer is shown to everyone as "Home in <area>"; the real name is shown to an accepted worker only (D22 C10).
- Business premises (workshop, restaurant, shop) may show the exact POINT on the map and a distance in 100 m steps, but only for an employer the founder has verified or whose first job the founder has released; until then their pin is shown as the approximate circle (D22 C10). The address TEXT and the landmark note are stored sealed and are never shown before acceptance, not even for exact premises (D22 C16). Jobs an employer posted before being verified keep the approximate circle they were published with.
- What the worker sees before acceptance (feed and detail): the employer label ("Home in <area>" for a household, the business name otherwise), the distance band or distance, the circle or the point, and nothing else about where the work is. The household real name, the exact point of a private place, the landmark text and every phone number appear only after acceptance (slice 4) and never in a feed, detail, cache, log or error.
- Exact address and address hint unlock on acceptance for Confirmed workers only, from acceptance until job end + 6 hours (exception A in section 6.3). The address note is stored sealed, and the exact point and note are deleted 7 days after the job is completed or cancelled unless a dispute or compensation is open (D22 C4, C16); the employer enters the address for each private job (or reuses the saved profile place).
- Seeker location is not stored: only the town-level area (and its centre) is used; a point sent at sign-up only picks the nearest area (D22 C2). The feed uses the saved area; the worker changes it with the same area picker used at sign-up. The pilot build has no GPS, no location package and no OS location permission (Deferred, section 12).

### 5.12 Backup of data (operations)
- Local phase: documented dump and restore script, tested once per slice from S1.
- Before real pilot: automated daily backups with a stated retention (14 days) and a deletion-ledger replay on every restore (see BACKLOG "Before real pilot").

### 5.13 Spaces: one account, two profiles (D19)
- **Sign-up path.** Welcome, phone, OTP (resend 60 s, expiry 300 s), age and DOB, terms and privacy consent, role cards, profile for the chosen space, Home. Quitting midway resumes at the first unfinished step.
- **Returning user.** Logging out and in goes straight to the last space; no role cards, age or consent screens (consent only again if the terms version changed).
- **Top bar.** A plain label of the current space (lime "Finding work", blue "Hiring"). It is text, not a control. The only switch is a button in the Me tab.
- **Switch.** First switch to a space that is not set up: short one-time setup (to hire: business details; to work: skills and area). DOB and verified phone are already on file and are not asked again. Backing out leaves the user where they were. Later switches are instant.
- **Safety stays as designed.** One account status: a ban or suspension applies to both spaces. Reliability and record are kept per space. A user cannot apply to their own jobs. The two spaces never reveal contact details to each other. A person who first hires through the switch is a new employer with the normal first-job review (no trust carried over from the worker record).
- **Possible later (not built):** a gentle "Ready to hire?" prompt for reliable workers.

## 6. Contact: one window, three exceptions, and "Yes, I'm coming" (D8, D17)

### 6.1 The window
A worker's and an employer's contact details are visible to each other only while: application status is Confirmed (not Standby), the job is not cancelled and has `moderation_status = clear`, neither user is blocked or inactive, and now is before `job.end_at + 48 hours`. Revoked immediately on job cancel, worker cancel, un-accept, block, suspension or deletion. The three exceptions in 6.3 are the only departures; there is no other window anywhere in the product.

### 6.2 "Yes, I'm coming" surface (D17)
- **Who sees what.** The employer's contact is shown to the Confirmed worker from acceptance. A worker's number is shown to the employer as follows: for a **trusted** (verified) employer, on acceptance; for a **new** (unproven) employer, only after the worker taps "Yes, I'm coming". Until then the employer's card says "Waiting for [first name] to confirm" and offers no call or WhatsApp action.
- **Where the worker taps.** Accepting an application sends the worker a notification ("You're booked for [job]. Tap to confirm you're coming"). The accepted booking card in My jobs and the booking detail screen show a primary button "Yes, I'm coming" next to "Cancel my booking". One tap, no extra screen, no undo (a worker who changes their mind uses Cancel, which follows the early/late rules).
- **One tap, two uses.** The same tap answers the "Still coming?" prompt (about 28 h before start, F26). A worker who already tapped Yes is not prompted again. A worker who was accepted under 28 h before start gets no prompt, only this button and a plain reminder.
- **Backups.** A Backup has no Yes button and no reveal. On promotion they become Confirmed and see the button.
- **Trusted employer.** For a trusted employer the button still exists (it records attendance intent and feeds the unconfirmed flag) but does not gate anything.
- **Provable behaviour** (acceptance tests in BACKLOG S4): new employer before tap sees no number; after tap sees it; trusted employer sees it at acceptance; cancel, un-accept or job cancel after tap revokes it (subject to 6.3).

### 6.3 The three exceptions (complete list)
- **A. Exact address of a private job** unlocks on acceptance for the Confirmed worker and ends at job end + 6 hours (not 48 hours; the address has no use after the job).
- **B. Compensation pair.** When an employer cancel or un-accept leaves compensation owed, the employer and that affected worker keep each other's contact until the compensation is settled or 7 days after the record is created, whichever comes first. Applies to that pair only; Backups are never in it.
- **C. New-employer gate.** A worker's number is withheld from a new employer until the worker taps "Yes, I'm coming" (6.2).

## 7. Job categories (initial)
Catering and waiter, kitchen helper, workshop assistant, automotive helper, shop assistant, delivery, event staff, loading and unloading, farm and field work, cleaning, other.
This is the seeded starting set. The list lives in the database table `categories` (slug, display name, order, active); the admin can add, rename and hide categories without an app release (D23). The post form, the seeker skills and the feed category chips all read the same table (the display name comes from the table, with the app text only as a fallback). "Other" always exists.

## 8. Key flows
1. **Seeker finds work:** open app, see nearby jobs, filter to today, open detail, apply, get accepted (or standby), tap "Yes, I'm coming", answer "Still coming?" if asked, call employer, work, answer "I was paid", rate.
2. **Employer hires:** post job with N and backups, review applicants, accept, job shows Filled with standby open, mark attendance after the day, rate, pay worker directly.
3. **Worker drops out:** worker cancels, first backup promoted, employer informed. If no backup the spot reopens.
4. **Employer cancels late:** tier calculated, compensation recorded, affected workers get rescue list, employer settles before posting again.

## 9. Non-functional requirements
- Reference device: one named low-end Android phone (2 GB RAM) and the Android emulator; reference network: throttled 4G (about 1.6 Mbps down, 150 ms RTT). Feed first page of 20 items under 2 seconds p75 on that profile with 1,000 jobs (measured as: server time under 150 ms p95 at 1,000 jobs, proved in CI; first page on screen within 2 seconds over 20 cold opens on the emulator under a documented throttle; re-measured on the physical phone at milestone M1; a cached first page paints at once). Post form: p95 frame time under 32 ms at 200% font scale.
- Access control in the database (row-level security and RPC-only writes), not only in the app. CI fails on: table without RLS, public function executable by anon, direct write grants on application tables.
- Personal data minimised. Seeker location is not stored (area only). Job addresses are stored sealed and deleted 7 days after the job. The phone number lives in the auth system (users, identities and the auth audit log, which purge must all clear) and is only revealed through the contact function (D22).
- Automated tests on core flows and security rules; T1 to T6 concurrency tests run for real in CI from S0. T14 stays. T7 to T13 and T15 deferred.
- Accessibility: readable text, contrast 4.5:1, 48dp tap targets, screen-reader labels.
- Crash reporting on from day one through the CrashReporter interface (local logger now; Firebase Crashlytics later with push, D20). No phone numbers, names, messages or exact locations in reports; the vendor is named in the privacy notice (data processed outside India). Product analytics opt-in; server-side data is the source of truth for section 10.
- Design quality (D16): a dedicated visual design pass in S0 (theme tokens, type scale, spacing, components) and a finish-gate review before each slice ships. Not generic template output. Dark theme is Deferred.

## 10. Pilot success metrics
Definitions are computed server-side from the database. "Pilot week" counts from the first real (non-seed, non-founder) job. Jobs excluded everywhere: held or removed by moderation, test accounts, jobs cancelled by the employer 24h or more before start.

| # | Metric | Formula | Denominator | Min sample to be decision-grade | Depends on attendance marking? | Go threshold (week 8) |
|---|---|---|---|---|---|---|
| M1 | Fill rate | jobs with confirmed_count = needed_count at start time / eligible jobs | jobs published whose start time has passed | 30 jobs | No | 50% or more |
| M2 | Time to first applicant | median of (first application time minus publish time), hours | jobs with at least one application. Also report share of jobs with zero applications | 30 jobs with an applicant | No | median under 2 h; zero-application share under 30% |
| M3 | Second-post rate | employers who publish a second job within 14 days after their first job's start / employers whose first job started 14 or more days ago | employers, report hand-onboarded and self-signup separately | 20 employers | No | 40% or more |
| M4 | No-show rate | worker slots marked no-show / worker slots marked attended or no-show | slots on jobs where the employer marked attendance (not auto-completed) | 100 marked slots | Yes | under 15% |
| M5 | Attendance-marked rate | completed jobs where employer marked attendance before auto-complete / all completed jobs (marked plus auto-completed) | completed jobs | 30 completed jobs | Yes (defines it) | 70% or more; if lower, M4, M7, M8 are not decision-grade |
| M6 | Late-cancel rate (worker) | worker cancels under 24h before start / all slots that were Confirmed | Confirmed slots | 100 slots | No | under 10% (watch) |
| M7 | Paid-confirmed rate | slots with worker "I was paid = yes" / slots marked attended | attended slots | 50 attended slots | Yes | 70% or more (watch, not a gate) |
| M8 | Rating completion | slots where both sides rated within 7 days / attended slots | attended slots | 50 slots | Yes | 40% or more (watch) |
| M9 | Backup utility | backups promoted / worker cancels or un-accepts that left a vacancy on jobs with backups | vacancies on jobs with B above 0 | 15 vacancies | No | informational |
| M10 | Weekly actives | distinct users with at least one row in `activity_days` in the 7 days, split by role (seeker: opened the feed; employer: posted, viewed applicants or decided). Data capture: a minimal `activity_days(user_id, day, role)` table, one row per user per day, written by the feed, post and applicant RPCs (S2, S3, S4). No content, no location, no feed-fetch log | n/a | 4 consecutive weeks | No | informational: trend up |
| M11 | Unaided first post | employers whose first post was submitted with `assisted_onboarding = false` / employers who submitted a first post. Data capture: the founder sets `assisted_onboarding` when running `admin_verify_employer` (5.7) after sitting with the employer; self-signup employers default to unassisted. Step drop-off is not computed from the database; it is read from opt-in analytics (informational only, may be incomplete) | employers | 15 employers | No | informational, not a go/no-go gate. A rate under 60% is a prompt for the founder to consider moving Malayalam up |
| M12 | Applications per job | applications / jobs published, first 7 days after publish | jobs | 30 jobs | No | 5 or more in week 1 (watch) |

Decision rule when the sample is too small: report raw counts (for example "4 of 9 employers"), do not report a percentage as pass or fail, and extend the pilot by two weeks or add employers instead of judging. Go/expand requires M1, M2, M3 and M4 each decision-grade and at threshold, or a documented founder exception. M4 is only valid when M5 is at or above 70%.

## 11. Risks and mitigations
| Risk | Mitigation |
|---|---|
| Cold start: no jobs, no workers | Hand-onboard 20 to 30 employers before the pilot, 30 to 50 real jobs, 200 seekers via colleges and ITIs |
| No-shows | Reliability ladder, backups, day-before confirm, reminders |
| Employers never mark attendance | Reminders at +24h and +48h, auto-complete at +72h with no effect (D11), M5 tracks it; no-show metric not trusted if M5 under 70% |
| Employer late cancel hurts workers | D15 tiers, compensation record, posting block, same-day rescue |
| Fake or scam jobs | Phone verification, screening, first-post review, reports, contact only after accept, harvest limits |
| Underage users | 18+ gate, immutable DOB, report reason |
| Pay disputes (direct pay) | Pay shown on post, "I was paid" record, ratings, report flow. Escrow in Stage 2 |
| Founder is sole moderator and support | Named backup, stated hours (9am to 9pm IST), first-post review off for hand-onboarded cohort |
| English-only may hurt adoption (D5) | M11 (informational) and founder observation during onboarding; strings in ARB files keep Malayalam cheap |
| Legal and compliance | Deferred per D14 but lead-time work is listed in BACKLOG; no real outside users before it is done |

## 12. Deferred (not Stage 1 build)
| Item | Why deferred | Trigger to revisit |
|---|---|---|
| Admin web app (F34 to F38) | One admin; Supabase Studio, SQL views and 3 admin functions are enough | Second moderator, or over 30 held items per week |
| Seeker map tab and clustering (F8) | Map SDK cost; distance band covers "near me" | Week-4 feedback asks for it |
| Seeker GPS ("Use my current location") | Areas are town-sized so a precise point adds little; needs a location package, an OS permission, a Play data-safety line and a privacy-notice change (D22 C2 keeps location out of storage). Adding it needs one founder decision: package approval, coarse permission only, point rounded and never stored, hosted check that request logs do not record bodies | Pilot feedback that picking an area is a real annoyance, or seekers outside every listed area |
| Saved searches and alerts (F15) | Retention lever, not needed to prove matching | Week-2 repeat posting under 40% |
| Repost and templates (F17) | Same | Same |
| Seeker photos, job photos | Need server re-encode, storage policies and moderation (security review H-01, M-16) | Pipeline built; founder decision |
| Dark theme, intro cards, data-saver toggle, offline write queue | Not needed to learn | After pilot |
| Tests T7 to T13, T15 | Per-RPC tests cover most | After launch |
| Captcha on OTP | Accepted risk | Abuse seen |
| Share-to-WhatsApp deep link, export-my-data, number-recycling prompt | Cost over value | After pilot |
| Malayalam UI | D5 | Pilot signal M11 or founder call |
| In-app payments, chat, multi-district | Stage 2 | Pilot go |
| Employer invites to specific seekers | Privacy work | Stage 2 |
| iPhone build | D16: Android first | Android stable (after S6) and Apple account exists |

Out of scope for Stage 1: in-app payments, in-app chat, CV uploads, background checks, long-term recruiting, multi-city.

## 13. Open questions and founder decisions
Closed by D17: un-accept rules, backups default, rating gate, photos (none), lead times, compensation base, labels. Full gate list with owners and timing: BACKLOG.md "Founder gates".
1. Reliability weights (ARCH config): approve the fixture table in S6. Needed before S6.
2. Attendance default is set by D11 (no effect, no ratings). Confirm no further nudge to workers.
3. **Map for the employer pin picker: decide before S1 step 6 (the last, separable step of slice 1); founder must approve the packages `flutter_map` and `latlong2`.** Recommendation: an OpenStreetMap-based map (Flutter `flutter_map`, OSM data); pin picker only, no address search. Development uses OSM public tiles (development only: low volume, attribution, identifying user agent); a production tile provider and key are chosen at "Before real pilot". Why: no card or billing account needed, no per-request cost at 20 to 30 employers, no Google/Play-signing key coupling, and the employer types the address text anyway. Caveat: OSM's own public tile server may not be used for production traffic, so the pilot needs a free-tier tile provider (check its limits); revisit only if the seeker map tab (F8) is un-deferred.
4. Named backup admin and support hours.
5. App name for DLT and store: "Find My Work" per D10; confirm it is final enough to register.
6. Pay: fixed amount only plus type (working default). Minimum pay warning at Rs 60 per hour or Rs 400 per day, warn not block.
7. Employer invites: no (default). Employer verification: phone only for self-signup; founder in-person verification for hand-onboarded employers (D17). Default radius 10 km.
8. Founder to confirm: the employer's number is shown to a Confirmed worker on acceptance even for a new employer (only the worker's number is gated, 6.2). Default as written.
9. Founder to confirm: the 7-day auto-settle (D17) lets a non-paying employer clear a compensation block by silence; accepted for the pilot, worker can use Report, and the founder view lists auto-settled records.
10. Seeker location (slice 3, BACKLOG gate G26): the feed uses the saved area only, with no GPS in the pilot build. Default as written; the list of what adding GPS needs is in BACKLOG slice 3. Also open with defaults: a "Farther away" section when fewer than 4 jobs are in range (G29) and whether to show a "verified" tag on jobs (G30, default off).
