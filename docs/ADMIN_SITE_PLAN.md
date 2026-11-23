# Admin site plan (slice "SA"): Find My Work admin website

Version 0.1 (2026-11-23). Author: Product Manager. Status: plan for founder review, no code. Brief: DECISIONS D23 (admin website, categories add-anytime). Also applied: D14 (local first), D17 (founder verifies the first 20 to 30 employers), D21 and D22 (PII), ARCHITECTURE 3.11 (admin plane: `admin_roles`, `is_admin()` at `aal2`, `audit_log`), BACKLOG v0.6 slices 2 and 8, PII_SECURITY_NOTES, PII_ENCRYPTION, SLICE0_LOG.
Source of truth for the slice entry, gates and changelog is BACKLOG.md (v0.6). This file is the detail.

Proof layer tags used on every acceptance criterion (anything untagged is not accepted):
- [P] pgTAP database test (`scripts\local\run_pgtap.ps1`, new suite `160_admin_site` plus extensions to 060 and 070).
- [A] API contract test: a Node script in `tests/api/` that calls the real local GoTrue and PostgREST as a real admin (password plus a real computed TOTP code).
- [U] unit test of the site's own code (Vitest, pure functions and the data layer with a fake client).
- [B] browser UI test (Playwright driving a real Chromium against the local stack). Needs founder approval (gate G23). If not approved, every [B] falls back to [M] with a short screen recording.
- [M] manual, only where no automated layer can prove it; each [M] says why.

---

## 1. Goals, users, scope

**Problem.** The founder is the only reviewer (D17: verify the first 20 to 30 employers in person, approve or remove every held first post, daily). The plan in BACKLOG v0.5 made that a Supabase Studio SQL snippet with hand-written admin claims, which does not prove a second factor, is easy to get wrong, and cannot be handed to a moderator. Cost of not solving it: a mistyped snippet on a real pilot day, no real `aal2` path, no way to add a moderator without giving them database access.

**Goal.** One small, boring, locked-down website where an allow-listed admin signs in with email, password and TOTP, and does the daily review work with every action going through an audited admin RPC. The site adds no new powers: it is a screen over functions the database already enforces.

**Success measures (checked at the finish gate and after two weeks of pilot use).**
| Goal | Metric | Target |
|---|---|---|
| Daily review is quick | Founder time to verify one employer or clear one held post, from queue to done | under 60 seconds after sign-in |
| Safe by construction | Security acceptance criteria SA-20 to SA-44 with their proof layers | 100 percent green |
| No Studio dependence | Studio snippets used for admin actions after the site is live | 0 (fallback only) |
| Nothing leaks | Full phone numbers, sealed addresses or exact points in any admin response without an audited reveal | 0 |

**Users.**
- Founder (admin role), the only user in v1.
- Later: named moderators (role `moderator`, fewer powers). The role column already exists; v1 shows the role and hides actions the role may not call, but the server decides.
- Not users: employers, seekers, anyone without a row in `app_private.admin_roles`.

**v1 (in this slice).**
1. Sign-in: email and password, then TOTP enrolment (first time) or verification, giving an `aal2` session.
2. Dashboard: counts of the work waiting (employers to verify, held jobs, held jobs starting within 24 hours, jobs flagged for pay).
3. Employer verification queue and the verify action (with the "assisted onboarding" flag, M11).
4. Held first-job queue with Approve and Remove (fixed reason codes).
5. Categories manager: add, rename (display label), reorder, hide and show, through `admin_upsert_category` (D23).
6. Audit log viewer (read only).
7. Basic metrics M1 to M12 as aggregates with sample size and no PII (PRODUCT_SPEC section 10). Honest note: most metrics need data from S4 to S6; until then the page shows "no data", never zero (same rule as S8).
8. Masked phone by default with an audited reveal; session timeout and re-authentication for consequential actions.

**Later (not v1, each needs its own acceptance criteria).** Reports queue (needs S7), user search, ban and restore, minor quarantine (S7 and S8 functions), compensation, dispute and emergency-cancel review queues (S5a, S6), bulk actions, a second moderator with a narrower role, alerts, CSV export of anything other than the aggregate metrics.

**Non-goals.** No employer or seeker facing page; no change to the Flutter app; no service-role key anywhere in the site; no direct table reads or writes; no editing of sealed addresses, DOB or phones; no un-verify (a mistake is fixed by a new audited call; un-verify belongs to S8 with ban and restore); no password reset by email in v1 (the founder resets through the Auth dashboard or the local script); no third-party analytics, fonts, CDNs or captcha scripts; no server of our own (static files only).

---

## 2. Architecture in one page

- Folder `admin-web/` at the repo top level, independent of `mobile/` and `supabase/`. TypeScript (strict), Vite, `@supabase/supabase-js`, no UI framework. About 8 screens as small modules with a tiny hash router (`#/queue/employers`) so the host needs no rewrite rules. Output is a static `dist/` (HTML, one JS bundle, one CSS file).
- Config at build time: `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` (the public anon/publishable key only), `VITE_ENV_LABEL` (LOCAL or PRODUCTION, shown as a banner on every screen so the founder never mixes them up). The build fails if any variable name or value looks like a service role key (JWT whose `role` claim is `service_role`).
- Data layer: one file `src/api.ts`, the ONLY place that touches supabase-js. It exposes typed functions that call `supabase.rpc('<name>')` for the admin RPC catalogue and `get_my_admin_role`, and the Auth methods (`signInWithPassword`, `mfa.*`, `signOut`). A unit test fails the build if any other supabase-js method (for example `.from(`, `.storage`) appears.
- Session: supabase-js with `persistSession: true` but a custom storage object backed by `sessionStorage` (dies with the tab), `autoRefreshToken: true`, `detectSessionInUrl: false`. No cookies, no localStorage.
- Rendering: all data is put on the page with `textContent` through a tiny `el()` helper. `innerHTML`, `outerHTML`, `insertAdjacentHTML`, `eval`, `new Function` and `document.write` are banned by a source scan test. Job titles and business names are user-supplied text; a script tag in a title must be inert.
- Design: reuse the D18 tokens from `docs/DESIGN_SYSTEM.md` (ink, paper, card, hairline, lime and blue accents) as CSS custom properties in `src/styles/tokens.css`; system font stack (no web fonts); desktop first (1280 px), usable at 768 px; a persistent environment banner; a unit test compares the token hex values with the Flutter theme tokens so they cannot drift.
- Hosting: any static host. Before a real pilot it must sit behind an access gateway or IP allow-list (section 5, gate G22). Nothing is deployed in the local phase; `npm run dev` and `npm run preview` on localhost against the local Supabase stack.

---

## 3. Security requirements (acceptance criteria)

### 3.1 Sign-in, factors and session
- SA-01 Given an allow-listed admin with no verified TOTP factor, when they sign in with the correct email and password, then they see the enrolment page (QR code from GoTrue plus the text secret) and, after entering a correct 6-digit code, the session becomes `aal2` and they land on the dashboard. [A] [B]
- SA-02 Given a wrong password, an unknown email or a disabled account, then the same message "Email or password is not right" appears, no raw server text is shown, and a rate-limit response shows "Too many attempts. Wait a few minutes." [A] [B]
- SA-03 Given an enrolled admin, when they sign in, then a code page opens; a wrong code shows "That code is not right"; after 5 wrong codes in a row the page locks for 60 seconds (client) and server rate limits are honoured. [A] [B]
- SA-04 Given a session at `aal1` (password only, no TOTP step), then every admin RPC fails with PT403 and writes nothing, and the site never requests or renders admin data at `aal1`. [P] [A] [U]
- SA-05 Given a signed-in user who is not in `admin_roles` (even with a valid TOTP factor), then `get_my_admin_role()` returns nothing, the site shows "This account is not an admin account", signs out and has requested nothing else. [A] [B]
- SA-06 Given a JWT with `user_metadata.role = admin` or a revoked admin, then all admin functions are refused (regression of the S2 tests, now also through the site's data layer). [P] [A]
- SA-07 Given 15 minutes without a click or key press, then the site signs out locally, clears all data from the page and shows the sign-in page; given 8 hours since sign-in, the same. A visible countdown appears in the last minute. [U] (fake clock) [B] (Playwright clock)
- SA-08 Fresh re-authentication: given a consequential action (verify employer, approve job, remove job, reveal phone, hide or show a category), when the last TOTP verification in this session is older than 5 minutes, then the site first asks for a new code (challenge and verify, which issues a new `aal2` token), and the server also refuses with `REAUTH_REQUIRED` if the token's `amr` timestamp is older than 5 minutes, so a modified site cannot skip it. [P] [A] [B]
- SA-09 Given Sign out, then the Auth session is ended, `sessionStorage` is empty, the page holds no queue data, and the browser Back button shows only the sign-in page. [B]
- SA-10 Given a signed-in session, then nothing is written to cookies, `localStorage` or IndexedDB; only `sessionStorage` holds the session. [B]
- SA-11 Given an admin who lost their authenticator, then a documented procedure (local: script `scripts/admin/reset_admin_factor.js`; hosted: Auth dashboard) removes the factor and the next sign-in re-enrols; it is never available from the site. A second TOTP factor on another device is recommended at enrolment. [A] (local script) [M] (hosted, before pilot)

### 3.2 Secrets, build and supply chain
- SA-20 Given the repo, `admin-web/` and the built `dist/`, then no service role key, no JWT with `role: service_role`, and no string `service_role` appears; the build fails if a service key is placed in an environment variable. [U] (scan of source and dist) [A] (script run in CI)
- SA-21 Given the built site served by `npm run preview`, then every response carries this policy (hosts replicate it in a `_headers` file, tested by reading that file): `Content-Security-Policy: default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self' data:; font-src 'self'; connect-src 'self' <the Supabase URL>; base-uri 'none'; form-action 'self'; frame-ancestors 'none'; object-src 'none'`, plus `Referrer-Policy: no-referrer`, `X-Content-Type-Options: nosniff`, `Permissions-Policy` with everything off, `Cross-Origin-Opener-Policy: same-origin`, `Cache-Control: no-store` for the HTML. No inline script or style exists, and walking every screen produces zero `securitypolicyviolation` events. [B] [U] (header file parse)
- SA-22 Given any screen, then the network log shows requests only to the site's own origin and the configured Supabase URL; no third-party script, font, image, analytics or captcha. [B]
- SA-23 Given the source, then no use of the banned HTML-string APIs; given a job title, business name or description containing `<img src=x onerror=alert(1)>` and `"><script>`, then it appears as literal text and nothing runs. [U] (scan) [B] (sentinel rows through the real queue)
- SA-24 Given dependencies, then versions are pinned exactly (no `^` or `~`), `package-lock.json` is committed, installs use `npm ci` with `ignore-scripts=true` in `.npmrc`, `npm audit --omit=dev` reports no high or critical findings at the finish gate, and the plan lists every production package (section 5, gate G21). Updating a package is a reviewed change, never silent. [U] (script that parses `package.json` and the lockfile) [M] (audit result recorded in the slice notes)
- SA-25 Given the data layer, then the only server calls are Auth endpoints, `get_my_admin_role` and RPCs named `admin_*`; there is no table read or write. [U] (static check of `api.ts`) [B] (network log assertion)

### 3.3 Server-side guarantees (the site cannot weaken them)
- SA-26 Given API requests, then they carry the bearer token and no cookies (`credentials: 'omit'`); the Auth allowed redirect list holds only the admin origin; note: hosted Supabase answers CORS for any origin, so CORS is not a control here, the controls are the bearer token, `aal2` and the allow-list. [A] [M] (record the hosted settings before pilot)
- SA-27 Given any error from the server, then the site shows a stable message by code and never the raw message, details or hint text; the browser console prints nothing with response bodies. [U] (error table) [B] (console capture contains no sentinel and no digits of a test phone)
- SA-28 Rate limits: given an admin makes more than 120 admin RPC calls in a minute, then further calls return `RATE_LIMITED`; given more than 20 phone reveals in an hour, then `RATE_LIMITED`. Auth sign-in and TOTP verify limits are set in the local and hosted Auth config and written in the runbook. [P] [A]
- SA-29 Given any admin write function (verify, approve, remove, upsert or reorder category, reveal), then exactly one append-only `audit_log` row is written with actor, action code and ids only; given any list or read function, no row is written (reads are not audited, except reveal). Audit details contain no prose, no phone, no label text. [P]
- SA-30 Given the local test admin script `scripts/admin/create_local_admin.js`, then it creates an email user, the `admin_roles` row and a verified TOTP factor, writes the credentials and the TOTP secret to a git-ignored file under `.local/`, refuses to run unless the target URL is local (`127.0.0.1` or `localhost`) and `app.env = 'local'`, and the test helper computes valid TOTP codes (RFC 6238, no package). [A]
- SA-31 Given CI gates 1 to 9 and the RPC catalogue, then every new admin function is in the catalogue as written, executable only through it, `SECURITY DEFINER` with explicit `search_path`, starts with the `is_admin()` check, and gates return no row. [P] (extend suites 060 and 070)

### 3.4 PII (D21, D22)
- SA-40 Given any list, detail, audit or metrics response, then phone numbers arrive already masked by the server (country code and the last 3 digits only, for example `+91 ••••• ••041`); the site never receives a full number except from the reveal function. Household employers show only the display label (D22 C10). [P] [A] (sentinel phone scan of every admin response) [B]
- SA-41 Given Reveal on an employer, when the admin confirms (after fresh TOTP, SA-08) and picks a reason code (`verify_in_person`, `reported_abuse`, `other`), then `admin_reveal_phone` returns the full number (and for a household the real name) once, the site shows it for 30 seconds then hides and clears it from memory, and one audit row records admin, reason and target. Reveal is rate-limited (SA-28). [P] [A] [B]
- SA-42 Given any admin function, then it never returns a sealed address note, `job_private` content, exact job points or the stored date of birth (the founder cannot read a sealed address either, D21; the S2 scope stays). [P] [A] (sentinel scan)
- SA-43 Given the metrics page, then rows are aggregates only (value, numerator, denominator, sample size, decision-grade flag): no user ids, no phones, no free text. [P]
- SA-44 Given the page title, URL, local storage and console, then no phone, name or address ever appears (the title is static; ids in URLs are opaque uuids only on detail routes). [B]

---

## 4. Stories and functional acceptance criteria

Stories.
1. As the founder I sign in once a day with a second factor and see what is waiting.
2. As the founder I verify an employer I met in person, in under a minute.
3. As the founder I approve or remove a held first post with a reason, before its start time passes.
4. As the founder I add or hide a job category without an app release.
5. As the founder I can see what every admin did, and the pilot numbers, without ever seeing a full phone number by accident.
6. As a future moderator I get the same site with fewer buttons, enforced by the server.

### Dashboard
- SA-50 Given I am at `aal2` as an admin, then the dashboard shows four counts from one call (`admin_dashboard_counts`): employers waiting for verification, held jobs, held jobs starting within 24 hours (highlighted: they will expire), and jobs flagged for pay (`low` or `high`); each count links to its queue. The role and session time left are shown. [P] (counts equal fixtures) [B]
- SA-51 Given the call fails or is slow, then the dashboard shows an error state with Retry and a loading state; counts are never shown as 0 on failure. [U] [B]

### Employer verification queue
- SA-60 Given unverified employers, then the queue lists them oldest sign-up first: display label, business type, area name, signed-up time, masked phone, whether a pin is set, number of held jobs, and an "assisted" checkbox default off. Verified, deleted or banned employers never appear. [P] [A] [B]
- SA-61 Given I click Verify (and pass fresh TOTP, SA-08, and a confirmation showing the label and last 3 phone digits), then `admin_verify_employer` runs with the assisted flag and optional note (at most 64 characters, no run of 8 or more digits, validated on both sides), the row leaves the queue, a success message names the label, and one audit row exists. [P] [A] [B]
- SA-62 Given a second click or a second tab verifying the same employer, then the result is a calm "Already verified" and the queue refreshes; no double audit side effect beyond what S2-61 defines. [P] [B]
- SA-63 Given an empty queue, then a calm empty state ("No employers waiting"); given 200 employers, then the list pages 50 at a time with keyset paging. [B] [P]
- SA-64 Given a household employer, then only "Home in <area>" is shown; the real name is visible only through Reveal (SA-41). [P] [B]

### Held first-job queue
- SA-70 Given held jobs, then the queue lists them soonest start first with: title, description, requirements, category label, pay with pay flag, start and end in IST, needed and backups, screening score and matched rule codes (codes, not the matched text of a phone), employer label, employer verification state, masked phone, `first_job_cleared` state. No address of any kind. [P] [A] [B]
- SA-71 Given Approve (fresh TOTP, SA-08), then `admin_approve_job` runs, the job leaves the queue, and the message is "Live for workers". Given the start time has passed, then the server returns `JOB_STARTED`, the site says "Start time passed, this post has expired" and nothing changes. [P] [A] [B]
- SA-72 Given Remove, then I must choose one reason code from the fixed list (`scam_fee`, `off_platform_contact`, `adult`, `duplicate`, `wrong_category`, `other`), there is no free text field, and `admin_remove_job` runs; the employer sees only the generic message (G19). [P] [A] [B]
- SA-73 Given two admins or two tabs acting on the same job, then the second gets `INVALID_STATE`, the site says "Already handled by someone else", and the queue refreshes. [P] [B]
- SA-74 Given a held job starting within 24 hours, then it is marked "Expires soon" and sorted first. [B]
- SA-75 Given a job whose text contains script-like markup, then it shows as plain text (SA-23). [B]

### Categories manager
- SA-80 Given the manager, then it lists every category (including hidden), with slug, display label (`label_en`), admin label, order, active flag and the number of active jobs and seekers using it (counts only). [P] [B]
- SA-81 Given Add, with a slug (lowercase letters, digits and underscore, 2 to 32 characters, unique, not changeable later) and a display label (1 to 40 characters, screened like other free text: no phone numbers or links), then `admin_upsert_category` creates it active at the end of the order; a bad slug or duplicate shows a field message; the app shows it on its next category fetch with no app release. [P] [A] [B]
- SA-82 Given Rename, then only the display label changes; the slug never changes, so existing jobs and seeker skills stay valid. [P] [B]
- SA-83 Given Reorder, then the new order is saved atomically in one call (`admin_reorder_categories` with the full slug list; a list that is not exactly the current set is refused) and the app list follows `sort_order`. [P] [A] [B]
- SA-84 Given Hide, then `is_active = false`: new posts and new seeker skills cannot use it (`INVALID_CATEGORY`), existing jobs and skills are untouched and still display; Show reverses it. "Other" cannot be hidden (`CATEGORY_PROTECTED`). Hiding asks fresh TOTP (SA-08). [P] [A] [B]
- SA-85 Given any category change, then one audit row with action code and slug only exists. [P]

### Audit log viewer
- SA-90 Given the viewer, then rows show time (IST), admin (email shown as the admin's short name), action label, target kind and a short id, newest first, 50 per page with keyset paging, and filters for action and date range. [P] [A] [B]
- SA-91 Given a row's details, then only allow-listed keys are rendered (ids, codes, booleans); anything else is hidden. Nothing in the viewer is editable or deletable (the table blocks UPDATE, DELETE and TRUNCATE). [P] [U] [B]

### Metrics
- SA-95 Given the metrics page, then it lists M1 to M12 with value, numerator, denominator, sample size, the "attendance-dependent" marker and the decision-grade yes or no flag using PRODUCT_SPEC section 10 minimums; a metric without data says "no data", never 0; M10 reads `activity_days` and M11 reads `assisted_onboarding`. [P] [B]
- SA-96 Given the CSV button, then the file is built in the browser from the same aggregate rows and contains no phone, id or free text. [U] [B]

### Quality
- SA-99 Given every screen, then it has loading, empty, error and "session expired" states, works by keyboard alone with visible focus, meets 4.5:1 contrast, is readable at 1280 and 768 px width and at 200 percent browser zoom, uses only the shared tokens, and shows the environment banner. [B] (automated checks for focus order, labels, zoom) [M] (founder finish gate F8)

---

## 5. Backend: what exists, what is needed

**Being built in slice 2 by the Backend Architect (the site depends on them, names to be confirmed in step 1):** `get_my_admin_role`, `admin_verify_employer(p_employer, p_assisted_onboarding, p_note)`, `admin_approve_job(p_job)`, `admin_remove_job(p_job, p_reason)`, `admin_upsert_category` (D23, with the `label_en` column), and the `admin_list_*` family. The site needs these list shapes (all return masked phones, labels only, keyset paging, no addresses): `admin_list_pending_employers`, `admin_list_held_jobs`, `admin_list_categories`, `admin_list_audit`.

**Needed in addition (new work in this slice; step 2).** Written pgTAP first.
| Function or change | Why | Notes |
|---|---|---|
| `admin_dashboard_counts()` | SA-50 | counts only, one call |
| `admin_metrics()` | SA-95 | aggregate rows for M1 to M12 over the S8 views (S8 owns the final definitions; until then returns rows with `no_data`); no ids |
| `admin_reveal_phone(p_user, p_reason_code)` | SA-41 | the only way to a full phone or household real name; audited; rate limited; requires fresh `aal2` |
| `admin_reorder_categories(p_slugs text[])` | SA-83 | atomic order change |
| `app_private.is_admin_fresh(max_age_seconds)` | SA-08 | reads the `amr` timestamp of the JWT; used by verify, approve, remove, reveal, category hide; raises `REAUTH_REQUIRED`. The S2 admin functions should include it from the start; if they ship without it, a hardening migration adds it |
| Per-admin rate limit on `admin_*` | SA-28 | reuse the existing rate event mechanism |
| Optional `admin_note_signin()` | audit the admin sign-in | useful for the audit viewer; low priority, can slip to later |
| Seed and local overlay | SA-30 | local `config.local.toml`: `[auth.mfa.totp] enroll_enabled = true, verify_enabled = true`, email provider on, email sign-up off (CI gate 8 must stay green); seed admin persona gets an email identity through the script, not the seed |

Not needed: a service-role Edge Function (no `admin-user-action` exists in the pilot, ARCHITECTURE 3.11); ban and restore (S8).

---

## 6. Ordered steps

0. **Spike and verify (0.5 day, report before building).** On the local stack: TOTP enrol, challenge and verify through GoTrue with the supabase-js version to be pinned; confirm the JWT carries an `amr` entry with a timestamp and that it survives a token refresh; confirm email and password sign-in works with email sign-up off; confirm the local config keys; confirm `is_admin()` at `aal2` through the real flow (not claims); preflight CORS from `http://localhost:<port>`; confirm the dev server and `preview` can serve the CSP of SA-21 (HMR needs a relaxed dev-only policy, the policy under test is the preview one). Anything that fails is estimated and reported, not absorbed.
1. **API contract (0.25 day, inside step 2).** One page agreed with the Backend Architect: exact names, parameters, columns and error codes of every RPC in section 5, so S2 delivers the shapes the site needs and nothing is rebuilt.
2. **Backend and pgTAP first.** Suite `160_admin_site`, then the migration with the functions of section 5. Gates and the whole pgTAP run stay green.
3. **Local admin script and config** (SA-30, SA-11 local).
4. **Scaffold `admin-web/`:** Vite, TypeScript strict, tokens, banner, `api.ts`, `el()`, router, `_headers` and preview headers, source-scan tests (banned APIs, service key, data-layer allow-list, dependency pinning), CI job (`npm ci`, typecheck, unit tests, build, dist scan).
5. **Auth screens and session:** sign-in, enrolment, TOTP, not-an-admin, idle timeout, re-auth modal, sign-out (SA-01 to SA-11).
6. **Dashboard and employer queue** (SA-50 to SA-64, SA-40, SA-41).
7. **Held job queue** (SA-70 to SA-75).
8. **Categories manager** (SA-80 to SA-85).
9. **Audit viewer and metrics** (SA-90 to SA-96).
10. **Browser tests and hardening:** Playwright suite for the [B] criteria, an adversarial review by an agent that did not write the code (Application Security Engineer), `npm audit`, the runbook `docs/ADMIN_SITE_RUNBOOK.md` (create admin, enrol, reset factor, daily routine, fallback to the Studio runbook), BACKLOG and DECISIONS updates, founder finish gate F8.

**Sequencing with slice 2.** Slice 2 backend (the four admin functions and `admin_list_*`) goes first. Steps 0 to 5 of this slice can run in parallel with the S2 app screens (different people, different folders). Steps 6 to 9 need the S2 admin functions merged. The Studio runbook (`docs/ADMIN_RUNBOOK.md`) stays as the fallback until step 10 passes (D23).

---

## 7. Estimate and risks

**Estimate: 9 to 13 working days** (founder review waiting time not included; same convention as BACKLOG).
| Step | Days |
|---|---|
| 0 Spike | 0.5 |
| 1 to 2 Backend additions plus pgTAP | 1.5 to 2 |
| 3 Local script and config | 0.5 |
| 4 Scaffold and guard tests | 0.5 to 1 |
| 5 Auth and session | 1 to 1.5 |
| 6 and 7 Dashboard and both queues | 1.5 to 2 |
| 8 Categories | 0.5 to 1 |
| 9 Audit and metrics | 1 to 1.5 |
| 10 Browser tests, security review, runbook, gate | 2.5 to 3 (split: 1 to 1.5 tests, 1.5 review and gate) |
Confidence: medium. The estimate is not discounted for the faster-than-planned S1 actuals; revisit at the velocity checkpoint. Without Playwright (gate G23 declined): minus about 1 day of automation, plus about 0.5 day of manual recordings, and every [B] row becomes [M].

**Risks.**
| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| TOTP flow with local GoTrue behaves differently than hosted (config keys, `amr` timestamp, rate limits, MFA enrolment rules) | Medium | High (SA-08 and SA-01 depend on it) | Step 0 spike on day 1; keep the hosted check as a "Before real pilot" item; script and runbook state the exact config |
| Window between creating an admin and enrolling TOTP: someone with the password alone could enrol their own factor | Low (needs the initial password) | High | Create and enrol in one sitting; long random initial password; email sign-up off; the script enrols immediately; hosted: founder does it from the Auth dashboard and completes enrolment at once; admin_roles row is added only after enrolment succeeds |
| Session handling: tokens live in JS-readable storage (any XSS steals the session) | Low | High | Strict CSP, no third-party script, no HTML-string APIs, sessionStorage, short idle timeout, short JWT life (1800 s), fresh TOTP for consequential actions enforced on the server |
| Captcha on the admin password path (ARCHITECTURE 3.11) needs a third-party script, which contradicts SA-22 | Medium | Medium | Replace captcha by the access gateway or IP allow-list plus Auth rate limits (decision G22); record as a change to 3.11 |
| Hosted CORS is wildcard and cannot be narrowed | Certain | Low | Not a control; bearer token plus `aal2` plus allow-list are; stated in SA-26 |
| Design drift from the app tokens | Medium | Low | Token comparison test; reuse D18 values |
| Metrics page ships nearly empty (data arrives in S4 to S6) | Certain | Low | Page shows "no data" honestly; S8 finishes the views; it is not a launch blocker for this slice |
| npm supply chain (install scripts, a malicious update) | Low | High | Exact pins, lockfile, `ignore-scripts`, `npm ci`, audit at the gate, one runtime package only |
| Scope creep into reports, user search, bans | High | Medium | Written "Later" list; each addition needs a changelog entry |
| Single admin lost his authenticator | Low | Medium | Second factor at enrolment; local script; hosted procedure; named backup admin (gate G3) |

---

## 8. Founder decisions and approvals (defaults apply if silent, except the three marked "Needs founder")

| Gate | Decision | Default | Needs founder? |
|---|---|---|---|
| G20 | Install the **Frontend Developer** agent (needed to build the site; not installed today). Also use the existing Application Security Engineer for the review in step 10 | Install | Yes (approval). Without it the site waits |
| G21 | Approve npm packages (below), before any download | As listed | Yes (approval before first `npm install`) |
| G22 | Hosting protection for the admin site before a real pilot | Static host with an access gateway in front (identity login, your email only), or, simplest, no public hosting at all until a second moderator exists: run `npm run preview` on the founder's own laptop against the hosted project. Public hosting without a gateway or IP allow-list is not allowed | Yes, choose before "pilot minus 3 weeks" |
| G23 | Approve Playwright (browser test tool and its Chromium download, a dev dependency only) for the [B] tests | Approve | Yes (approval) |
| G24 | Session rules: idle sign-out 15 minutes, absolute 8 hours, fresh TOTP within 5 minutes for verify, approve, remove, reveal and category hide | As written | No (defaults apply), confirm only if different |
| G25 | Who is an admin: founder only in v1; a named backup admin and moderator role later (links to G3) | Founder only | No |

**npm packages (exact list for approval; versions are pinned at install and recorded in the lockfile, nothing else may be added without a new approval).**
Runtime (goes into the shipped site):
1. `@supabase/supabase-js`: the official client for Auth, MFA and RPC calls. Same vendor as the backend. It brings its own small set of `@supabase/*` sub-packages (auth-js, postgrest-js, realtime-js, storage-js, functions-js) as transitive dependencies; the full tree is listed and counted in the slice notes. Realtime and storage code is bundled but unused.
Development only (never shipped):
2. `typescript`: strict type checking.
3. `vite`: dev server and static build.
4. `vitest`: unit tests (shares Vite's config, no extra framework).
5. `@playwright/test`: browser UI tests (gate G23); downloads a Chromium test browser.
Deliberately not used: any UI or router framework (React, Vue, Svelte), any CSS framework, any TOTP or QR package (GoTrue returns the QR as SVG and the secret; test codes are computed with the Node standard `crypto`), any date, lodash or HTTP library, any web font or icon CDN.
Install rules: exact versions, `.npmrc` with `save-exact=true` and `ignore-scripts=true`, `npm ci` in CI, lockfile committed, audit at the gate.
No package install, no download and no deployment happens before the founder answers G20, G21 and G23.

**Before real pilot additions** (carried into BACKLOG "Before real pilot"): access gateway or IP allow-list and TLS with HSTS on the admin host (G22); hosted Auth settings (MFA TOTP on, email sign-up off, session inactivity and time-box if the plan supports them, rate limits, redirect URL list) and a recorded check; production admin accounts created and enrolled by the founder with a second authenticator, `admin_roles` rows added by the founder only; an adversarial security pass of the deployed site; the Auth log retention and who can read it (admin emails are PII, PII_SECURITY_NOTES F-02); captcha decision closed (see risks).
