# Admin web: status (build complete for the v1 slice that the existing backend supports)

Nothing is committed. All plan steps 0 to 10 that the EXISTING backend allows are done; dashboard "today" figures, metrics and category reorder are honest "Not available yet" screens.
Re-run: `npm run typecheck`, `npm test` (46 vitest tests), `npm run build`, `npm run test:e2e` (28 Playwright tests, about 6.5 minutes, needs the local stack and Docker on PATH).
See `README.md` for run, create-admin, test and security notes.

Not done / not verified:
- Server-side freshness (`REAUTH_REQUIRED`), `admin_dashboard_counts`, `admin_metrics`, `admin_reorder_categories`: backend missing (signatures in the build report).
- Phone reveal inside the held-job pane (key `p` there only points to the employer queue); undo for category changes; audit filters are client-side on loaded rows.
- axe accessibility scan, 200 percent zoom and real screen-reader testing were not run. Hosted Supabase behaviour is unverified. Browser: Chromium only.
- Vitest 5.1.0 runs on Node 25.2.1 although it declares support for 22/24/26 (EBADENGINE warning only).
