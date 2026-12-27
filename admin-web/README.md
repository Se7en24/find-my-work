# Find My Work admin website

A small static site (plain TypeScript in strict mode, Vite, hand-written HTML and CSS using the design tokens) for the founder to
approve employers (D30), clear held jobs, follow up on cancel reasons and decide emergency cancellation reviews (both admin role only), manage categories and read the audit log. It adds no powers: every action is an audited
admin RPC that the database enforces (`is_admin()` at `aal2`). Plan: `docs/ADMIN_SITE_PLAN.md`. UX: `docs/ADMIN_SITE_UX.md`.

Packages (exact pins, `package-lock.json` committed, `.npmrc` has `ignore-scripts=true` and `save-exact=true`):
runtime `@supabase/supabase-js` 2.119.0 only; dev only `typescript` 7.0.2, `vite` 8.3.6, `vitest` 5.1.0, `@playwright/test` 1.65.0.
Nothing else may be added without a new founder approval (D24).

## Run it locally

Needs the local Supabase stack (`.\scripts\local\dev_up.ps1`) and Node.

```powershell
cd C:\Users\LENOVO\Desktop\app\admin-web
npm ci                                   # exact versions from the lockfile, no install scripts
$env:PATH = "$env:LOCALAPPDATA\Programs\DockerDesktop\resources\bin;" + $env:PATH
npx supabase status -o env               # API_URL and PUBLISHABLE_KEY (the public key only)
# copy env.example to .env.local and fill in the two values, or set them in the shell:
$env:VITE_SUPABASE_URL = 'http://127.0.0.1:54321'
$env:VITE_SUPABASE_PUBLISHABLE_KEY = '<PUBLISHABLE_KEY>'
$env:VITE_ENV_LABEL = 'LOCAL'
npm run dev                              # http://127.0.0.1:5173 (relaxed dev-only CSP for hot reload)
npm run build; npm run preview           # http://127.0.0.1:4173 with the strict CSP, the policy that is tested
```

Configuration is Vite env only: `VITE_SUPABASE_URL`, `VITE_SUPABASE_PUBLISHABLE_KEY`, `VITE_ENV_LABEL` (shown as a banner on every screen).
Never put a secret or service-role key in any variable: the build refuses (names containing SERVICE, SECRET, PRIVATE or PASSWORD,
service-role JWTs, `sb_secret_` keys) and also scans every emitted file.

## Create the local test admin

```powershell
cd C:\Users\LENOVO\Desktop\app
node scripts\local\create_admin_user.js          # admin@local.test, prints the password and the TOTP key
node scripts\local\create_admin_user.js --code   # the current 6 digit code
```

Sign in on the site with the email and password, then enter the code. A user with an `admin_roles` row but no verified factor is sent to
enrolment (QR code and key come from GoTrue; the key is held in page memory only).

## Test

```powershell
npm run typecheck      # tsc --noEmit, strict
npm test               # vitest unit tests (pure logic, CSP, build guard, source scans, token comparison)
npm run build          # also runs the service-key scan over everything emitted
npm run test:e2e       # Playwright (Chromium) against `vite preview` and the REAL local stack
```

`npm run test:e2e` builds the site against the local stack (keys are read from the running stack by `e2e/serve.mjs`), starts `vite preview`,
creates local test admins, employers and held jobs through the real API (`e2e/fixtures.ts`), computes TOTP codes with `node:crypto`
(same method as `create_admin_user.js --code`), and removes its data afterwards. Chromium lives in `node_modules` (installed with
`$env:PLAYWRIGHT_BROWSERS_PATH='0'; npx playwright install chromium`). The suite takes several minutes because GoTrue must not see the
same code twice in one 30 second step and the phone reveal is timed for real (30 seconds). Local only: the helpers refuse a non-local API.

Screenshots: `$env:SHOTS_DIR='<folder>'; npx playwright test screens.spec.ts`.

## Security notes

- Strict CSP (`default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self' data:; font-src 'self'; connect-src 'self' <Supabase URL>; ...`),
  `Referrer-Policy: no-referrer`, `nosniff`, `Permissions-Policy` off, `COOP same-origin`, `Cache-Control: no-store`. Served by `vite preview`
  and written to `dist/_headers` for static hosts. No inline script or style, no third-party host, font self-hosted (Anek Latin, OFL).
- All text goes onto the page with `textContent` (`src/lib/dom.ts`). A test fails the build if `innerHTML`, `outerHTML`, `insertAdjacentHTML`,
  `eval`, `new Function` or `document.write` appears in `src`.
- `src/api.ts` is the only file that touches supabase-js. It calls Auth/MFA, `get_my_admin_role` and `admin_*` RPCs, never a table; requests use
  `credentials: 'omit'`. A test checks this.
- Session: supabase-js with `sessionStorage` (dies with the tab), no cookies, no IndexedDB; `localStorage` holds only the "letter shortcuts off"
  preference. 15 minutes idle and 8 hours total sign-out (timers in `src/lib/session.ts`), countdown in the last minute. Consequential actions
  (both reveals, verify, reject, approve, remove, every category change, mark a cancel reason reviewed, decide an emergency review) ask for a fresh code when the last TOTP step
  is older than 5 minutes, read from the token's `amr` entry. The server enforces the same rule (`REAUTH_REQUIRED`); if it answers that,
  the site asks for a code and runs the call once more.
- Cancel reasons can reveal a medical or safety matter: the screen is for the admin role only and hides phone-like digit runs in typed job
  titles and names. The list carries no phone number. On "felt unsafe" and emergency rows only, `admin_reveal_safety_phone` shows the
  worker's number (fresh code, audited, 30 a day) through the same component as the employer reveal (`src/ui/phoneReveal.ts`).
- Compensation (`#/compensation`, admin role only): `admin_list_compensation_issues` and `admin_resolve_cancel_review` (ADMIN_RUNBOOK section 9). No phone
  number is returned or revealed. A decision cannot be changed, so it is confirmed in a dialog and needs a fresh code.
- Disputes (`#/disputes`, slice 6): moderators and admins read the open and decided disputes and the marking anomalies list; only the admin role decides
  (`admin_resolve_dispute`: confirm dialog that states the effect, fresh code, audited with the outcome only). No phone number is returned or shown.
- Reports (`#/reports`, slice 7): moderators and admins read the queue (Under 18 first; filters Under 18, founder list, held by reports), open a report and dismiss it or mark it acted on (fresh code; a dismissal can lift a hold, the dialog says so). Reporters show as a masked reference, no phone number.
  User actions (`#/user-actions`, admin only): ban, restore, suspend 1 to 30 days, lift a suspension, each with a confirm dialog stating the effect and a fresh code; the server refuses an admin account and yourself.
- D34: a job report's detail also offers Remove job (fresh code), Pause hiring and Open user actions for the employer; "Act" on a job report keeps the job hidden for good. User actions has "Mark as under 18" (`admin_flag_minor`, starts the 7 day erasure; a ban with reason Under 18 does not). Deletions (`#/deletions`, read only): masked reference, kind, erasure date, why it is held, failed erasures; no name or phone.
- Employer approval (D30, `#/employers` and `#/employers/<id>`, admin and moderator): the address and exact pin are shown only on the approval page.
  Every opening is audited and needs a fresh code, so that page is never polled; after an action it is updated from the server's answer. The pin is
  numbers to copy, never a link to a map service. No ID documents. A number is revealed with a purpose (`verify`, `recheck`, or `follow_up` with a reason).
- Phones are masked by the server; a full number comes only from the two audited reveal functions, is shown for 30 seconds and cleared on hide,
  on opening any dialog, on tab hide and on sign out.
- Errors are shown by code (`src/lib/errors.ts`); raw server messages, hints and details are never rendered or logged.
- Hosting protection (access gateway or IP allow-list) is a before-pilot item (G22); nothing is deployed.

## Not wired yet

The server has them, the site does not use them yet: `admin_metrics`, `admin_reorder_categories` and the other category functions
(`admin_create_category`, `admin_rename_category`, `admin_set_category_active`), audit filters, the area name in the employer list and paging
for the two older queues. The Metrics screen and the category order note say "not available yet on this site".
