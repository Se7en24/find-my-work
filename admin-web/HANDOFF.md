# Admin web: status (v1 slice plus the cancel reasons screen)

Re-run: `npm run typecheck`, `npm test` (65 vitest tests), `npm run build`, `npm run test:e2e` (64 Playwright tests, about 17 minutes, needs the local stack and Docker on PATH).
See `README.md` for run, create-admin, test and security notes.

Added 2026-12-20, disputes (slice 6 round 1, not committed):
- Disputes page (`#/disputes`): open queue oldest first, "Show decided", dispute detail with the facts the server returns, Uphold and Reject (admin role only, confirm dialog with the effect, fresh code), marking anomalies list (list only), dashboard tile from `open_count` (one extra small list call; `admin_dashboard_counts` is unchanged), audit labels (`resolve_dispute`, target "booking").
- Screenshots: `docs/screens/admin-disputes/` (`$env:SHOTS_DIR='../docs/screens/admin-disputes'; npx playwright test disputes.spec.ts`).
- Gaps: the marking anomaly thresholds (10 slots, 40 percent) are not reachable in a browser test, so that list is tested with the documented answer; the note is not shown back anywhere (the server keeps no readable note); no employer drill-down from an anomaly row (no list or search of employers).

Added 2026-12-10, employer approval gate (D30, not committed):
- "Employers to approve" queue (new, changed, could not reach, not approved), approval page with what changed, call checklist, call tries, approve, not approved,
  hiring pause, "met in person", dashboard counts, audit labels. A held job of an unapproved employer cannot be approved.
- Browser fixtures run with the gate on: `makeEmployer` is waiting, `approveEmployer` approves by SQL, `postHeldJob` posts clear and holds by SQL.
- Screenshots: `docs/screens/admin-approval/` (`$env:SHOTS_DIR='../docs/screens/admin-approval'; npx playwright test approval.spec.ts`).
- Backend gaps: no list or search of approved employers (pause and follow-up start from the audit log, a held job or a pasted ID); the history carries no note;
  dashboard "today" counts no approvals.
- Differs from employer_approval_ux.md: the pin is copied, not linked to a map; no keyboard key approves or rejects.

Added 2026-12-10, compensation (committed, f805c7c):
- Compensation screen (`#/compensation`, admin role only): emergency reviews to decide and records closed automatically; dashboard count and nav entry.
- Audit log words the category actions, the slice 5a actions and their targets. Metrics and category order notes no longer say the server function does not exist.
- Screenshots: `docs/screens/admin-compensation/` (`$env:SHOTS_DIR='../docs/screens/admin-compensation'; npx playwright test compensation.spec.ts`).
- Backend gaps seen while building it (the review scope bug is fixed by 20261202000500): a whole-job review names no worker; a waived review sends no message; no audited way to reach either party to check the emergency.

Added 2026-12-08:
- Cancel reasons screen (`#/cancel-reasons`, admin role only), dashboard tile, dashboard "today" counts from `admin_dashboard_counts`.
- Every category change now asks for a fresh code; any write answered with `REAUTH_REQUIRED` asks for a code and retries once.
- Safety follow-up reveal on felt unsafe and emergency rows (`admin_reveal_safety_phone`); the reveal component moved to `src/ui/phoneReveal.ts` and is shared with the employer queue; `reveal_safety_phone` is marked sensitive in the audit log.
- Screenshots: `docs/screens/admin-cancel-reasons/` (`$env:SHOTS_DIR='../docs/screens/admin-cancel-reasons'; npx playwright test cancel-reasons.spec.ts`).

Not done / not verified:
- Not wired: `admin_metrics`, `admin_reorder_categories` and the other new category functions, audit filters (still client-side on loaded rows), queue paging for held jobs.
- Cancel reasons: no audited way to see the EMPLOYER's number for a safety matter (ADMIN_RUNBOOK section 8); no keyboard shortcuts or rail count for this screen.
- Phone reveal inside the held-job pane (key `p` there only points to the employer queue); undo for category changes.
- A real server-issued `REAUTH_REQUIRED` was not provoked in the browser (the tests return the documented answer by interception).
- axe accessibility scan, 200 percent zoom and real screen-reader testing were not run. Hosted Supabase behaviour is unverified. Browser: Chromium only.
- Vitest 5.1.0 runs on Node 25.2.1 although it declares support for 22/24/26 (EBADENGINE warning only).
