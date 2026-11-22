# PII inventory and encryption decisions (D21 scoped review)

Author: Privacy Engineer. Date: 2026-11-23. Basis: migrations through `20261122000100_identity_spaces.sql`, `supabase/local/seed_local.sql`, DECISIONS D8/D12/D14/D19/D20/D21, ARCHITECTURE sections 2.4, 3.5, 3.9, 6, PRODUCT_SPEC and BACKLOG (slices 1 to 7), and read-only queries against the running local stack. Companion: `docs/PII_SECURITY_NOTES.md` (AppSec, findings P-01 to P-11; referenced here, not repeated).
Not legal advice. DPDP mapping is an engineering reading; counsel confirms (D21 defers that). Nothing was changed in the repo by this review except this file.

## 0. Summary of what matters most

1. The phone number exists in **three** places, not "single copy" as ARCHITECTURE 6.2 says: `auth.users.phone`, `auth.identities.identity_data->>'phone'`, and `auth.audit_log_entries.payload->>'actor_username'` (verified locally: 65 of 65 audit rows). Deleting the `auth.users` row does not remove the audit rows (no FK). The purge design must cover all three.
2. Date of birth is stored forever but used once (age gate). Drop it now (section 3, C1).
3. Exact household points live in **three** private places (`employer_private`, `job_private`, `place_centres.exact`) and `job_private` has no retention shorter than the account. Shorten and de-duplicate now (C3, C4).
4. `purge_user` and the full `apply_retention` do not exist yet, and `audit_log` has a DELETE-blocking trigger that will make a 24-month retention impossible as designed (C6).
5. Field-level encryption is justified for very few fields (street address text, maybe exact points). For most fields, minimising beats encrypting. A key kept in the same database does not stop a SQL-level attacker; it stops dumps, backups, replicas, Studio browsing and read-only analyst access.

Honesty notes: I could not verify hosted Supabase behaviour (Vault/pgsodium status, auth log retention, Crashlytics retention, PostgREST body logging). Those are marked UNVERIFIED and belong to the pre-pilot list (section 5).

## 1. PII inventory (real schema)

"Reach" = who can read it today and through what. All `app_private.*` tables have RLS on, no policy, no grant for `authenticated`: only SECURITY DEFINER functions and the owner can read them. `authenticated` has column-level SELECT only (03_security.sql). Retention column: "written" = implemented in `apply_retention` today; "designed" = ARCHITECTURE 6.4 only, no code.

### 1.1 Identity and account

| Table.column | What / why we hold it | Reach today | Retention |
|---|---|---|---|
| `auth.users.phone` (also `email` null, `raw_*_meta_data`) | Login identity, SMS, contact reveal. Must stay readable | `get_contact` (SECURITY DEFINER) returns it to the other party of an accepted application inside the window; `handle_phone_confirmed`, `complete_onboarding`, `get_me` read it internally; admin/Studio | Until account purge, then row deleted (designed) |
| `auth.identities.identity_data` (phone, sub) | GoTrue copy of the phone | Not reachable by clients (auth schema) | Cascades with `auth.users` delete |
| `auth.audit_log_entries.payload` (`actor_username`=phone, `ip_address`) | GoTrue event log | Admin/Studio only | **Not covered**: no FK, no retention. Must be pruned (AppSec P-01) |
| `auth.sessions` (`ip`, `user_agent`), `auth.refresh_tokens` | Session state | Not clients | Cascades with user delete |
| `public.profiles.display_name` | Real or chosen name, shown to the user, shown to the other party after acceptance | Own row via RLS (`profiles_own`); counterpart name only through RPCs (list_applicants spec-only, masked) | Tombstoned at purge (designed) |
| `profiles.active_mode, account_status, onboarded_at, locale, photo_path` | App state; `photo_path` dormant (photos deferred) | Own row (column grants) | Tombstone keeps id and status |
| `profiles.suspended_until, deletion_requested_at, created_at, updated_at` | Operations; `created_at` feeds trust (account age) | Not granted to clients | Tombstone |
| `app_private.profile_private.date_of_birth` | Age gate at sign-up | None (no client path; `get_me` omits it) | **Forever** (until purge). Used once |
| `profile_private.age_confirmed_at, age_gate_failures, age_gate_failed_at` | Age-gate state, cooldown | None | Account life |
| `profile_private.approx_location` | Seeker coarse point (1.1 km grid by trigger), used only in `find_rescue_jobs` with fallback to the area centroid | None | Account life |
| `profile_private.last_seen_at` | Never written anywhere (grep) | None | n/a: no purpose |
| `public.consents` (user_id, doc_type, doc_version, granted, app_locale, created_at) | DPDP consent proof, no IP or device stored | Own rows (`consents_own`) | 12 months after deletion (designed, counsel) |

### 1.2 Seeker space

| Column | What / why | Reach | Retention |
|---|---|---|---|
| `seeker_profiles.skills text[]` (<=12 x <=40 chars, **free text**) | Matching, shown to employers (masked applicant card) | Own row; employers via `list_applicants` (spec-only) | Account life |
| `seeker_profiles.languages text[]` (free text) | Same | Same | Account life |
| `seeker_profiles.bio` (<=280, free text) | **No read path or UI uses it** (grep: only error mapping). Collected with no purpose | Own row | Account life |
| `seeker_profiles.home_area_id`, `radius_km` | Coarse area (town) and travel radius | Own row | Account life |

### 1.3 Employer space

| Column | What / why | Reach | Retention |
|---|---|---|---|
| `employer_profiles.business_name` | Storefront name; for `household` it is a person's name (seed: "Sunil Home Help") | **Any authenticated user, any employer row** (`employer_public` policy; AppSec P-05) | Account life |
| `employer_profiles.business_type, area_id` | Type and town | Same | Account life |
| `employer_profiles.public_location, public_radius_m, location_exposure` | Published point: exact for business premises, deterministic offset centre for household | Same (all authenticated) | Account life |
| `employer_profiles.photo_path, verification_level, verified_at, rating_*, jobs_completed` | Photo dormant; verification; aggregates | Granted columns except `verified_at` | Account life |
| `app_private.employer_private.location` (exact) + `address_text` (<=200, free text) | True business or home point and address | `write_employer_profile` only; owner view planned (spec) | Account life |
| `app_private.place_centres.exact`, `centre`, `owner_id` | Exact point to published centre map (reuse within 50 m). Third copy of the exact household point | None | Deleted by `owner_id` at purge (designed); otherwise forever |
| `app_private.employer_trust`, `employer_incidents` | Trust state; late-cancel tiers, `emergency_claimed` boolean | None (profile page shows aggregates, spec) | Incidents 24 months (designed, not coded) |

### 1.4 Jobs, applications, money (slices 2 to 5, tables exist)

| Column | What / why | Reach | Retention |
|---|---|---|---|
| `jobs.title, description, requirements` (free text) | Job content, public to eligible users | Public listing to any authenticated user; screened for phone numbers and links | Blank after 24 months (designed) |
| `jobs.public_location/radius/exposure/area_id` | Published point (see 1.3) | Same | Same |
| `jobs.cancel_reason_code` (includes `emergency_medical`, `emergency_family`) and `cancel_reason` (<=300, free text) | Cancellation reason. Medical/family emergency is health-adjacent data | **Granted to authenticated**, visible to the owner and applicants of that job | Same as job |
| `app_private.job_private.location` (exact) + `address_hint` (<=200) | Exact worksite, released by `get_job_location` to an accepted worker until `end_at`+6 h | `get_job_location` (accepted/attended seeker, own application), owner view (spec) | **Until the job row is deleted (24 months+)**, far longer than the 6 h release |
| `jobs.employer_id`, `applications.seeker_id`, `applications.message` (<=280, free text) | Who applied to what, with an optional note | Seeker (own) and owning employer, direct table SELECT (message granted) | Message nulled at purge; blank at 24 months (designed) |
| `applications` timestamps (confirmed_at, paid_confirmed_at, attendance_marked_at, disputed_at ...) | Behavioural record | Granted columns, to the two parties | 24 months |
| `compensation_records` (amount, worker, employer, status) | D15 owed amounts (not verified, no bank data) | Two parties | 24 months after settlement (designed) |
| `app_private.reliability_events`, `public.reputation` | Scoring ledger and aggregates (profiling) | None direct; band via `get_public_profile` (spec) | 24 months (designed); carry into identity_flags |

### 1.5 Social, safety, operations

| Column | What / why | Reach | Retention |
|---|---|---|---|
| `public.ratings` (stars, `tag_slug` from a fixed list, rater, ratee, created_at, application_id) | Mutual rating. **There is no free-text review**, which is the right call | No client SELECT; `get_ratings` (spec) returns stars, tag, created_at, direction | 24 months after job end (designed) |
| `public.reports.details` (<=500, free text), `reporter_id`, `target_*`, `reason`; `resolution_note`, `reviewed_by` | Safety reports; free text can hold names, phones, allegations | Reporter sees own (incl. details); staff only for note | 24 months after resolution (designed) |
| `public.blocks` | Who blocked whom | Blocker only | Account life; must be deleted explicitly at purge (profile is tombstoned, cascade never fires) |
| `public.notifications` (type, `payload` jsonb, dedupe_key, push_error text) | Inbox and push outbox. Payload keys seen in code and locally: ids, counts, tier, dates only | Own rows (payload granted; dedupe_key, push_* not) | 90 days (written) |
| `app_private.device_tokens` (FCM token, platform, app_version) | Push delivery (slice 5b) | None | Prune 60 days (written); delete on logout (designed) |
| `app_private.contact_reveals` (viewer, subject, application, via, ts) | Reveal cap and worker's "who got my number" list | None; `list_my_contact_reveals` spec-only | 12 months (written) |
| `app_private.identity_flags` (phone_hmac, kind, carry jsonb counts, expires_at) | Ban, age-gate fail, reliability carry, comp owed, keyed by HMAC(pepper, E.164) | None | Expired rows deleted (written). Ban 24 months, carry 12 months: must be set at creation by purge (not coded) |
| `app_private.sms_counters`, `rate_events` | Hook counters (HMAC), action counters | None | 30 days (written) |
| `app_private.otp_challenges` | Plan B only, empty | None | n/a |
| `app_private.audit_log` (actor_id, action, target_id text, details jsonb) | Admin and system trail; convention "codes and ids only", not enforced | None | **24 months designed but a trigger forbids DELETE and TRUNCATE** |
| `app_private.deletion_ledger` (user_id, requested_at, purged_at) | Replay list after a restore | None | Must outlive backups (section 4) |
| `app_private.rescue_windows` (user_id, day, source_job) | Feed boost | None | Not in `apply_retention`: add (expires_at already stored) |
| `public.saved_searches.center` (exact point), radius, name | Feature deferred, flag off | Own rows (granted) | n/a: no data, table exists |
| `app_private.admin_roles` | Staff accounts | None | n/a |

### 1.6 Data held by third parties or outside the DB

| Data | Where | Note |
|---|---|---|
| Phone, OTP message | SMS provider (DLT, deferred) | Processor register; message logs retention unknown |
| FCM token, device info, push content | Google FCM (outside India) | Push bodies: no phone, no address (BACKLOG S5b) |
| Crash stack, device model, Firebase installation id | Firebase Crashlytics (D20, outside India) | Retention at Firebase UNVERIFIED (I believe about 90 days, confirm). No per-user erase path |
| Map tiles requested by the app | OpenStreetMap public server (dev default `Env.mapTileUrl`) | **Leaks PII**: IP address plus tile coordinates around the employer's home pin (pin picker, S1 step 6) and around every job circle a seeker opens. Fine for dev, not for pilot |
| Session token and phone on the phone | SharedPreferences (AppSec P-02) | Backup exposure |
| Local dumps `backups/` | Developer disk | Test data only today (AppSec P-08) |

Planned later, not in schema yet: `device_tokens` use (5b), photos (deferred, face images plus EXIF), analytics events (opt-in, off), `export_my_data` output (a bundle of everything above, becomes a PII file), admin SQL views (S8).

## 2. Per-field decisions

Legend: KEEP, MINIMISE, HASH (HMAC with secret pepper), ENCRYPT (field level), NEVER (do not store). "Stops" = the threat the choice defends. "Does not stop" is stated where it matters, because a key or pepper held in the same database (Vault) does not stop an attacker who can run SQL as a privileged role or call the decrypting function.

| Field | Decision | Reason, and what it stops / does not stop |
|---|---|---|
| `auth.users.phone` | KEEP plaintext (also `identity_data`) | Needed for SMS and reveal, so it cannot be hashed or encrypted usefully (SMS provider needs the plain number; GoTrue queries it). Protection is access control: only `get_contact` and GoTrue read it. **Action**: purge the copies in `identity_data` and `audit_log_entries` (4.2); keep the number out of every log. Encrypting it would stop nothing a DB reader cannot undo and would break GoTrue |
| Phone in flags/counters (`identity_flags.phone_hmac`, `sms_counters`) | HASH (already) | Stops: a leak of those tables alone, or of hook logs, exposes no numbers. **Does not stop**: anyone holding the pepper and the table. Indian mobile space is about 10^9; with the pepper, enumerating it takes minutes on a laptop. So this is pseudonymisation (still personal data under DPDP), not anonymisation. Survives account deletion by design, so disclose in the notice (ban, age-gate fail, carry). Add `pepper_v smallint` now so rotation is possible later (C8). Rotation cannot re-hash numbers of deleted users: flags simply expire on their short horizons (max 24 months) |
| `profile_private.date_of_birth` | MINIMISE to nothing | Age gate needs `dob <= today - 18y` once. Keep `age_confirmed_at` plus the `age_declaration` consent row (the evidence of what was declared). Drop the column, the immutability trigger branch and the admin DOB-fix path. A birth year would add re-identification surface (year + area + gender-like data) for no use. Stops: DOB breach, DPDP storage-limitation finding. Caveat: counsel may want proof of how age was assessed; consent row is the proof (OQ-2). Failed attempts already store no DOB |
| `profile_private.age_gate_*` | KEEP | Operational, no PII beyond a counter and a timestamp |
| `profile_private.approx_location` | MINIMISE to nothing (derive from `areas.centroid`) | `find_rescue_jobs` already `coalesce`s to the area centroid and takes `greatest(15 km, radius_km)`. A 1.1 km cell centre is still a home-area location. Drop the column and the guard trigger branch; stop sending lat/lng from the seeker onboarding. Stops: location history/profiling, one less location field in dumps |
| `profile_private.last_seen_at` | NEVER (drop) | Never written, no purpose |
| `profiles.display_name` | KEEP | Needed for worker-employer trust after acceptance. Already masked before acceptance. No encryption (needed in lists, searches by admin) |
| `seeker_profiles.skills`, `languages` | MINIMISE to controlled vocabulary | Free text carries phone numbers, names, jokes. Use category slugs for skills (table `categories` exists) and a fixed language list. Stops: stray PII in text, screening cost |
| `seeker_profiles.bio` | NEVER (drop column and `p_bio`) | No read path, no UX. Highest chance of unexpected PII in free text. Re-add with a purpose later |
| `seeker_profiles.home_area_id, radius_km` | KEEP | Town-level only; this is the minimum for matching |
| `employer_profiles.business_name` (household) | MINIMISE | For `household`, shown name should be a label such as "Home in Ettumanoor" or first name only; allow full name only for business types. Stops: scraping of private persons' names tied to a locality by any phone-verified account |
| `employer_profiles.public_location` (business, exact) | KEEP only for verified premises | D12 allows exact for business premises, but self-declared type lets a home-based business publish a home pin (AppSec P-05). Default new employers to the offset circle until admin verification (D17 plan: founder verifies the first 20 to 30 in person) |
| `employer_private.location`, `address_text`; `job_private.location`, `address_hint` | ENCRYPT `address_text` / `address_hint` (before pilot); exact points MINIMISE first, ENCRYPT optional | Address text is free text of the highest value to an attacker (a home), is only ever read by `get_job_location` and the owner view, and is never searched, sorted or filtered: so it is the one field class where field encryption costs little. **Stops**: stolen dumps/backups, `backups/` files, read-only replicas, Studio browsing and screenshots, an analyst role with table SELECT but no EXECUTE on the decrypt function. **Does not stop**: a SQL-level attacker who can call the decrypt function or read the Vault key. Stronger (but heavier, deferred by D21): key held outside the database (KMS) and decrypt in an Edge Function. Exact points are used for geo queries? Only `get_job_location` and `place_centre` use them, so they can be sealed too, but PostGIS indexing on `place_centres.exact` blocks that table; do C3 first |
| `place_centres.exact` | MINIMISE | Store the snapped cell point (0.00025 deg, about 27 m) instead of the true point and raise `place_reuse_m` from 50 to about 75 (snap adds up to about 20 m). The deterministic offset already starts from the snapped point, so the published centre is unchanged. Stops: a third exact copy of a home |
| `jobs.cancel_reason_code` `emergency_medical` / `emergency_family`, `cancel_reason` | MINIMISE | Collapse to a single `emergency` code (the review flag only needs "claimed"); drop `cancel_reason` from the client grant, or drop the column (employer note is not needed by the worker; screening comment N-16 shows it was a risk). Stops: health inference visible to applicants |
| `jobs.description/title/requirements` | KEEP | Public by design; screening for phones and links exists. Blank at retention |
| `applications.message` | KEEP, shorten life | Used for the decision. Blank 30 days after the application reaches a terminal state (not 24 months) |
| `ratings` (stars, fixed tag) | KEEP; NEVER add free-text reviews in the pilot | Free-text reviews are the PII/defamation sink. In `get_ratings`, return `created_at` as a month, not a timestamp, and withhold rows until at least 3 exist: a timestamp lets a ratee identify which employer/job rated them |
| `reports.details`, `resolution_note` | KEEP, shorten life | Needed to moderate. Blank both 90 days after resolution; keep reason, status, ids for 24 months. Keep `details` limit at 300, show a hint "do not paste phone numbers or addresses". Staff view only |
| `notifications.payload` | KEEP ids only, enforce | Enforce a key allow-list in `enqueue_notification` (job_id, application_id, record_id, n, count, day, tier, auto, event, has_backup, until). Push body text rendered server side, no names, phones or addresses; job titles allowed only if the founder accepts lock-screen exposure (OQ-5) |
| `notifications.push_error` | MINIMISE | Free text from FCM may echo the token. Store a code (max 40 chars) only |
| `device_tokens.token` | KEEP plaintext | Must be readable by the dispatcher; an online identifier. Stops nothing by hashing it. Delete on logout, prune at 60 days, never log it, delete at purge |
| `contact_reveals` | KEEP, shorten | Rows are about who saw whose number; useful for harassment reports, which arrive within weeks. 12 months is more than the purpose needs. Default 6 months (OQ-4). No phone stored: correct |
| `consents` | KEEP | Legal proof. Do not add IP or device. 12 months after deletion (counsel) |
| `audit_log` | KEEP, enforce | `details` "codes and ids only" is a comment, not a control: add a CHECK/trigger that rejects string values over 64 characters or containing 8+ digits. Partition by month so the 24-month retention can DROP a partition despite the append-only trigger (C6). `actor_id`/`target_id` UUIDs stay (pseudonymous after tombstone) |
| `identity_flags.carry` | KEEP | Aggregate counts only |
| `reliability_events`, `reputation`, `employer_incidents`, `compensation_records` | KEEP | Needed for D13/D15; ids and enums only. Retention per 4.1 |
| `saved_searches.center` | NEVER (drop table until the feature is built) | Exact point of a person's search area; feature deferred and off. Re-create with grid snapping |
| `profiles.photo_path`, buckets, photo `incoming/` | KEEP dormant, do not enable | Faces and EXIF are sensitive; re-encode function is a launch gate (ARCHITECTURE 3.8) |
| Crash reports (Crashlytics, D20) | MINIMISE | Send exception class, `ApiError` code and stack only; never `error.toString()` of unknown exceptions (they echo inputs, AppSec P-03/P-04). **Set no user id** in the pilot, or at most a random per-install id that the server never stores: then there is nothing to link, and nothing to delete when someone asks for erasure (Crashlytics has no practical per-user erase). Custom keys: none. Record cross-border in the privacy notice |
| Analytics | NEVER by default | Opt-in only (`analytics_optin` consent exists), no profile UUID, no phone, no coordinates, no job ids with text. Not built; keep it that way until a question needs it |
| Map tiles | MINIMISE | Cap pin-picker zoom at 16 or 17 (tile requests at zoom 18 name a building); use a tile provider with a DPA for the pilot, or self-host tiles; never send the user's id in tile requests |
| Session on device | see AppSec P-02 | Not repeated here |

Why most fields are not encrypted: encryption protects data at rest from people who cannot run queries as a privileged role. For searchable or displayed fields (name, area, skills, phone for reveal) it is either impossible without breaking the feature or pointless because the decrypt path sits next to the data. The effective controls for those are minimisation, retention and access logging.

## 3. Minimisation changes to make now (for the Backend Architect)

Ordered by cost of changing later. "Now" = before real users, while only test data exists, so a migration is a table edit and not a data fix. Each item is one migration or function edit plus a pgTAP assertion.

| # | Change | Cost now | Cost later | Status (2026-11-23) |
|---|---|---|---|---|
| C1 | **Drop `profile_private.date_of_birth`.** In `complete_onboarding`, validate `p_dob` (range, >= 18) and discard; remove the DOB branch of `profile_private_guard` (`DOB_IMMUTABLE`, `app.admin_dob_fix`). Keep `age_confirmed_at` and `age_declaration` consent as the evidence. Keep the RPC parameter so the app is unchanged | Minutes, no data | DOB already collected for real people; erasure under DPDP storage limitation; backups hold it | **skipped** (not approved, D22): the stored date of birth stays as it is; DOB immutability trigger and admin correction path unchanged |
| C2 | **Drop `profile_private.approx_location` and `last_seen_at`.** Make `find_rescue_jobs` use `areas.centroid` only; drop the lat/lng branch of the seeker part of `complete_onboarding`/`setup_space` (keep the validation of "in pilot area" only if an area is not given) | Small | Location history exists | **done** 2026-11-23 (migration 20261123000100, 0200): columns dropped, `find_rescue_jobs` uses `areas.centroid`; a seeker point is validated and only picks the nearest area when no area id is sent |
| C3 | **`place_centres.exact` stores the snapped cell point**, not the true point; set `location.place_reuse_m` to 75. Update `place_centre()` to insert `v_snap` and compare against it; the published centre does not change | Small, pgTAP "20 posts, one centre" still holds | Rows hold exact homes; rewrite after launch | **done** (0100, 0200): `place_centres.exact` = snapped point, `place_reuse_m` = 75, one-centre tests green |
| C4 | **Short life for exact worksite data.** Extend `apply_retention`: null `job_private.address_hint` and delete the `job_private` row for jobs ended more than 7 days ago with no open dispute or compensation record, and for cancelled jobs after 7 days. Keep `employer_private` (profile-level) until account purge | Small | Exact home addresses for 24 months of jobs | **done** (0300): `apply_retention` deletes `job_private` (point and sealed hint) 7 days after a completed or cancelled job unless a dispute or compensation is open; `employer_private` kept until purge |
| C5 | **Drop `seeker_profiles.bio`** (and `p_bio`, `INVALID_BIO` handling stays harmless); make skills and languages controlled: skills = `categories.slug` array (check against table in `write_seeker_profile`), languages = fixed list | Small, one app-side picker | Free-text PII already stored, screening misses | **done** (0100, 0200, 0500): bio column dropped (the argument is still accepted and discarded), skills = active `categories.slug`, languages = `app_config.languages` (also in `get_public_config`) |
| C6 | **`audit_log`: partition by month; add a content guard.** Declarative partitions on `created_at` (the row trigger stays; retention drops whole partitions, which is not blocked by the row trigger and does not need a purge bypass). Add a trigger/CHECK on `details`: reject any string value longer than 64 characters or with 8 or more consecutive digits. Define the `app.purge` rule for `target_id` rows of a purged user: keep (pseudonymous) | Medium, empty table | Cannot partition a populated table without a rewrite; 24-month promise unkeepable otherwise | **done** (0100, 0300, 0600): monthly partitions + default partition, retention drops partitions older than 24 months, CHECK on details (string over 64 chars, 8+ digits after removing separators, uuids exempt), DELETE/UPDATE/TRUNCATE protection kept per partition |
| C7 | **Cancel reasons.** Replace `emergency_medical` and `emergency_family` with one `emergency` code in `cancel_job` and `unaccept_worker` (and the rating/review flag logic); remove `cancel_reason` from the column grant (or drop the column). Update UX_FLOWS 957 so the sheet label stays "Medical or family emergency" but only the code `emergency` is stored | Small | Health-adjacent values in real rows | **done** (0100, 0200): one code `emergency`; `jobs.cancel_reason` column dropped (the note is still screened by `cancel_job`, not stored). UX_FLOWS 957 text is for the Product Manager |
| C8 | **Pepper version columns.** Add `pepper_v smallint not null default 1` to `identity_flags` and `sms_counters`; `phone_hmac(p_e164, p_v default 1)` reads secret `phone_pepper` or `phone_pepper_v2`. Key management itself stays deferred (D21) | Small | Rotation impossible without a flag-by-flag lookup | **done** (0100, 0200): `pepper_v` on `identity_flags` and `sms_counters`, `phone_hmac(p_e164, p_v int default 1)` (v>1 reads `phone_pepper_v<v>`); rotation procedure still deferred (D21) |
| C9 | **`enqueue_notification` key allow-list** (reject unknown keys with a code) and `push_error` replaced by `push_error_code text check (char_length <= 40)` | Small | Free text creeping into payloads | **done** (0100, 0200): payload key allow-list (the designed list plus kind, replaced_by_application_id, compensation_inr, under_review, reason that the code already used), scalar values, strings at most 64; `push_error_code` (max 40) replaces `push_error` |
| C10 | **Household display name.** `employer_profiles.business_name` for `household` is stored as entered but a generated `display_label` ("Home in <area>") is the only value returned by feeds and `get_job`; the real name is shown to an accepted worker only. Plus: `location_exposure` forced to `approx` while `verification_level <> 'verified'` and `employer_trust.first_job_cleared_at is null` | Medium (feed shapes, policy) | Public scraping of private persons | **done** (0100, 0200, 0300, 0400): `display_label` (trigger-maintained), `business_name` no longer selectable, feeds use the label, `get_job_location` returns the real name to an accepted worker only, exact pin only if verified or first job released (existing rows re-published as approximate) |
| C11 | **Narrow `employer_public` and `jobs_select` policies** with `app_private.caller_onboarded()` and "has an open job or a relationship" (AppSec P-05). Tell the app that the employer list is not browsable | Small | Open scrape surface | **done** (0300): `employer_public` needs an onboarded caller and an open/filled clear job or an own application; `jobs_select` public branch needs an onboarded caller. Employer lists are not browsable |
| C12 | **Drop `saved_searches`** (and its grant, catalogue rows stay spec-only deferred) until the feature is built | Trivial | Exact search centres collected | **done** (0100): `saved_searches` dropped (the deferred RPC names stay spec-only in the catalogue) |
| C13 | **Reports**: set `details` max to 300; add `app_private.apply_retention` rule blanking `details` and `resolution_note` 90 days after `resolved_at` | Small | Allegation text kept 24 months | **done** (0100, 0300): details max 300; details and resolution_note blanked 90 days after `resolved_at` |
| C14 | **`applications.message`**: blank 30 days after the application reaches a terminal state and the job has ended | Small | Free text kept 24 months | **done** (0300): note blanked 30 days after a terminal state when the job ended more than 30 days ago (state age = `updated_at`) |
| C15 | **`get_ratings` (spec, S6)**: return month, not a timestamp; withhold individual rows until the ratee has 3 ratings | Zero (spec only) | Re-identification of raters | **skipped**: spec-only for slice 6, waits for the founder yes (D22) |
| C16 | **Sealing hooks, no key yet.** Add `app_private.seal(text) returns bytea` and `unseal(bytea) returns text` as thin functions (v0: pgcrypto with a Vault secret for local/dev; the interface stays when the real key design arrives). Store `address_text` and `address_hint` in `*_enc bytea` columns with a `key_id` smallint. Only `get_job_location`, the owner view and the writers call them | Medium | Plaintext addresses in backups for as long as the move is postponed | **partial** (0100, 0200): `seal`/`unseal` (pgcrypto, Vault secret `address_seal_key`, `key_id`), `address_text_enc` and `address_hint_enc` in place, plain columns dropped, only the writers (`write_employer_profile`, `post_job`) and `get_job_location` use them. Real key management and the owner view stay deferred (D21); exact points are not sealed |

Not needed now: encrypting names, skills, area, ratings, reliability data; hashing device tokens; salting phone hashes beyond the pepper.

Implementation record: migrations `20261123000100` to `20261123000600` (new files; applied non-destructively with `supabase migration up`), pgTAP suite `140_pii_changes`, notes in `docs/SLICE0_LOG.md` section "PII changes 2026-11-23". Items kept for later: see the log (deferred list).

## 4. Retention and deletion check

### 4.1 Retention: designed versus written

Written in `apply_retention` today: notifications 90 days, rate_events and sms_counters 30 days, device_tokens 60 days, contact_reveals 12 months, expired identity_flags. Everything else in ARCHITECTURE 6.4 is design text only.

Gaps found:
- `audit_log`: DELETE and TRUNCATE are blocked by triggers, so the 24-month rule cannot run (fix C6).
- `rescue_windows`: has `expires_at`, never pruned.
- `job_private`/`employer_private`/`place_centres`: no age-based rule (C3, C4).
- `auth.audit_log_entries` (phone in `actor_username`, IP) and `auth.sessions`/`flow_state`/`one_time_tokens`: no rule (AppSec P-01).
- `employer_incidents`, `compensation_records`, `reliability_events`, `ratings`, `reports`: designed, not coded; `reliability_events` DELETE needs `app.purge = on` (set by `purge_user`, not yet written).
- `identity_flags` expiry: purge must set `expires_at` (ban 24 months, carry 12 months); an unset `expires_at` means forever.

### 4.2 What `purge_user(U)` must cover (it has no body yet; `account-purge` Edge Function and the completeness test are also unwritten)

Per ARCHITECTURE 6.5 plus the findings here:

| Store | Action |
|---|---|
| `auth.users`, `auth.identities`, `sessions`, `refresh_tokens`, `one_time_tokens`, `flow_state` | Deleted with the user (verify cascade on the installed GoTrue) |
| `auth.audit_log_entries` where `payload->>'actor_id'` = U or `actor_username` = phone, plus `ip_address` | **Explicit delete (not covered by any cascade)** |
| `profiles` | Tombstone: `display_name` = "Deleted user", `photo_path` null, status `deleted`; id stays (ratings, applications point at it) |
| `profile_private`, `seeker_profiles`, `employer_profiles`, `employer_private`, `employer_trust` | Delete |
| `place_centres` | Delete by `owner_id` (and rows with `owner_id` null cannot be linked; none should exist) |
| `jobs` of U (employer) | Blank title, description, requirements, `cancel_reason`, `address_hint` and delete `job_private`; keep skeleton (dates, pay, counts) for others' history |
| `applications` of U (seeker) | Null `message`; keep skeleton |
| `notifications`, `device_tokens`, `saved_searches`, `blocks` (both directions), `rescue_windows`, `rate_events`, `reputation_dirty` | Delete (blocks do not cascade because the profile is not deleted) |
| `reliability_events`, `reputation`, `employer_incidents` | Delete U's rows with `app.purge=on`; fold aggregates into `identity_flags.reliability_carry` (counts only, 12 months) |
| `ratings` where U is ratee | Delete. Where U is rater: keep stars and tag, rater is the tombstone (reputation integrity of the other party) |
| `compensation_records` | Deletion is **blocked** while owed (ARCHITECTURE 3.9). After settlement keep 24 months with party ids pointing to the tombstone |
| `reports` | Delete reports about U only if resolved and not upheld; keep upheld ones (safety) with the tombstone; `reporter_id` = U: keep (pseudonymous) |
| `contact_reveals` | Delete where U is viewer or subject, except rows referenced by an open report |
| `consents` | Keep 12 months (counsel), then delete |
| `identity_flags` | Write ban/carry with `expires_at`; HMAC keyed by the pepper version in force |
| `audit_log` | Keep rows (pseudonymous ids; legal/accountability purpose) until partition drop |
| `deletion_ledger` | Insert U's id, `requested_at`, `purged_at` |
| Storage | Delete by folder prefix (photos, when enabled) |
| Third parties | SMS provider message logs; Firebase (FCM token deletion on logout; Crashlytics has no practical per-user erase, which is why no user id is attached); tile provider logs |

### 4.3 Backups and the deletion ledger

- Hosted backup design is deferred (D21). Constraint to carry: backups cannot be edited, so "delete" in a backup means "does not come back". The ledger therefore must **outlive the oldest backup it protects** (backups 14 days, PITR 7 days per ARCHITECTURE 6.4; keep ledger rows at least 90 days, and at least as long as any retained dump). After any restore, replay the ledger before the app reopens (already the rule).
- The ledger holds only `user_id` and two timestamps. After the tombstone, the UUID is not linkable to a person, so keeping it 12 months is low risk.
- Local dumps: today contain only seed data. The dump script must refuse a non-local database (AppSec P-08). The ledger replay on restore is not scripted; add to `db_restore_test.ps1` when `purge_user` exists.
- Gap: the `export_my_data` bundle (spec-only) is itself a PII file; it must be generated on demand, delivered in-app, not stored, not emailed.

### 4.4 Tests to add with `purge_user`
A completeness test that lists every column of type uuid named `user_id`, `*_id` referencing profiles, or `owner_id`, `actor_id`, `viewer_id`, `subject_id`, `blocker_id` across `public`, `app_private`, `auth` and fails when a table has no purge rule; a post-purge scan for the phone (all formats), the UUID, and the display name across all text/jsonb columns in the database, including `auth.audit_log_entries`.

## 5. Must be done before a real pilot (deferred by D21 and D14; list only)

1. Key management and rotation: Vault/KMS decision, pepper creation and rotation procedure, `seal`/`unseal` real key, access to keys.
2. Backup encryption and a tested restore drill with ledger replay; hosted backup retention; encryption of local dumps if they ever hold real data.
3. Breach-response plan and DPB notification procedure.
4. Counsel: confirm encryption/masking/access-logging as "reasonable safeguards", DOB handling (C1), age-gate method, retention figures, consent withdrawal, cross-border (FCM, Crashlytics, tile provider, SMS vendor), legal basis for identity_flags retention, Malayalam notice.
5. Log retention and masking for GoTrue, Edge Functions, Postgres, API gateway; auth audit log retention (AppSec P-01).
6. Verify hosted facts I could not check: whether encryption at rest is on in the chosen plan, Vault/pgsodium status in the chosen project version, PostgREST request-body logging, Crashlytics data retention and region, FCM payload retention.
7. Production tile source with a data processing agreement or self-hosting.
8. Processor register (Supabase, SMS, Firebase, tiles) with retention and deletion handling; grievance officer.
9. Written `purge_user`, `account-purge`, full `apply_retention`, completeness test (4.4).
10. App hardening items from AppSec: P-02 session storage and backup flags, P-03 crash scrubber with test, P-09 keyboard and FLAG_SECURE.
11. Install the Security Architect and Secrets and Credential Hygiene agents when needed (founder approval).

## 6. Open questions (founder or counsel) with recommended defaults

| # | Question | Recommended default |
|---|---|---|
| OQ-1 | Do we need to retain the user's date of birth at all (for example to prove age on request)? | No. Store nothing; the `age_declaration` consent row and `age_confirmed_at` are the record. Counsel to confirm |
| OQ-2 | Is a self-declared age check enough for DPDP "child" rules, or is verifiable age needed for 18 to 20 year olds? | Self-declaration for the pilot (as designed, R5); counsel decides before pilot |
| OQ-3 | May the rescue and feed features use area-level location only (town centroid plus radius) with no stored seeker coordinates? | Yes (C2) |
| OQ-4 | Retention for `contact_reveals` (12 months now) | 6 months, longer only for rows tied to an open report |
| OQ-5 | May push notifications show job titles on the lock screen? | No: generic text ("Update on a job you applied to") and the app shows details after opening. Google processes push bodies outside India |
| OQ-6 | Should household employers be shown by label only ("Home in Ettumanoor") until a worker is accepted? | Yes (C10) |
| OQ-7 | Should exact business pins be shown only for admin-verified employers? | Yes for the pilot (founder verifies the first 20 to 30 in person anyway) |
| OQ-8 | Keep the exact household address after the job? | Delete 7 days after job end unless a dispute or compensation is open (C4); the employer re-enters it per job |
| OQ-9 | Is the ban/carry flag (pseudonymous phone HMAC kept after deletion) acceptable under DPDP and must the user be told? | Yes with disclosure in the notice; ban 24 months, carry 12 months, counsel to confirm the basis (fraud and safety) |
| OQ-10 | Crashlytics user id | None in the pilot (nothing to erase later); revisit if debugging needs it |
| OQ-11 | Do we ever allow free-text ratings or photos? | Not in the pilot (D17); each needs its own review (text screening, re-encode, face data) |
| OQ-12 | Employer `address_text`: required at signup (BACKLOG S1 step 3) or optional? | Optional at profile level; required per job only when `site_kind` is private. Less stored, same function |
