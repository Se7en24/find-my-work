# Admin web: status (v1 slice plus the cancel reasons screen)

Nothing from the 2026-12-08 work is committed.
Re-run: `npm run typecheck`, `npm test` (50 vitest tests), `npm run build`, `npm run test:e2e` (35 Playwright tests, about 11 minutes, needs the local stack and Docker on PATH).
See `README.md` for run, create-admin, test and security notes.

Added 2026-12-08:
- Cancel reasons screen (`#/cancel-reasons`, admin role only), dashboard tile, dashboard "today" counts from `admin_dashboard_counts`.
- Every category change now asks for a fresh code; any write answered with `REAUTH_REQUIRED` asks for a code and retries once.
- Screenshots: `docs/screens/admin-cancel-reasons/` (`$env:SHOTS_DIR='../docs/screens/admin-cancel-reasons'; npx playwright test cancel-reasons.spec.ts`).

Not done / not verified:
- Not wired: `admin_metrics`, `admin_reorder_categories` and the other new category functions, audit filters (still client-side on loaded rows), queue paging for employers and held jobs. The Metrics screen and category order note still say the server function does not exist.
- Cancel reasons: no way to reach the worker from the site (no audited reveal exists, ADMIN_RUNBOOK section 8); no keyboard shortcuts or rail count for this screen.
- Phone reveal inside the held-job pane (key `p` there only points to the employer queue); undo for category changes.
- A real server-issued `REAUTH_REQUIRED` was not provoked in the browser (the tests return the documented answer by interception).
- axe accessibility scan, 200 percent zoom and real screen-reader testing were not run. Hosted Supabase behaviour is unverified. Browser: Chromium only.
- Vitest 5.1.0 runs on Node 25.2.1 although it declares support for 22/24/26 (EBADENGINE warning only).
