# Project status (end of day 2026-11-22)

**Find My Work (FMW)**: free hyperlocal micro-job app, Kottayam pilot. Flutter (Android first) + Supabase (local Docker). Decisions: docs/DECISIONS.md (D1 to D18).

## Done
- Product spec, backlog (v0.3), UX flows (v0.3), architecture (v0.3), reviews (reality + security, v0.1 and v0.2).
- Local Supabase stack runs in Docker; all 8 migrations apply and re-apply; seed loads; CI gate query returns zero rows (docs/SLICE0_LOG.md).
- Brand identity (docs/BRAND.md), colour direction D2 chosen (D18), design system + tokens (docs/DESIGN_SYSTEM.md, docs/design_tokens.json, docs/brand/mark_d2.svg), delight catalogue (docs/WHIMSY.md).
- Git repo on `main`: 2 commits (docs; project skeleton).

## Both test agents have finished (verify first tomorrow, do not trust summaries alone)
- Backend Architect (reported): 11 pgTAP suites, 1018 tests, all passing; run with `scripts\local\run_pgtap.ps1` (sources in supabase/tests/src/, generated files in supabase/tests/database/). Found and fixed one real defect: `nearby_jobs` paging (new last column `sort_dist_m`; ARCHITECTURE 5.2 and the future Flutter feed model must use it). It reset the DB once, which wiped concurrency-harness data.
- Test Automation Engineer (reported): concurrency harness in tests/concurrency/ (`npm run test:concurrency`, keep workers at 60 or fewer). No deadlocks. OPEN DEFECT-A: backup queue order uses transaction start time, so overlapping accepts can promote the wrong backup (about 0.5 percent of T1 rounds); fix with a per-job sequence under the job lock. Also add `if not found then raise exception 'NOT_FOUND'` after job selects in unaccept_worker, decide_application, withdraw_application.
- Not tested yet: deletion/purge (functions have no body), storage policies, cancel tiers under concurrency, contact-reveal races, gate8.py file half.
- Tomorrow: run `npx supabase test db` and `npm run test:concurrency` yourself, fix DEFECT-A, re-run, then commit.

## Not committed yet
docs/BRAND.md, docs/DESIGN_SYSTEM.md, docs/design_tokens.json, docs/WHIMSY.md, docs/brand/, docs/STATUS.md, docs/SLICE0_LOG.md, supabase/migrations/, supabase/tests/, tests/.

## Waiting on the founder
1. Approve three downloads for the Flutter shell: Anek Latin font (Google Fonts, OFL), Lucide icon font package (pub.dev, ISC), Dart packages go_router, flutter_riverpod, intl.
2. GitHub: run `gh auth login` (sign in as Se7en24 in the browser), then a PRIVATE repo `find-my-work` is created and pushed.
3. Small confirmations: Kottayam facts in WHIMSY easter eggs EE02/03/05; cut the line "Most jobs get replies within a few hours" until real data; stamp plus kasavu line on the accepted ticket.

## Next steps
1. Verify and commit the test work and the migrations.
2. Mobile App Builder builds the Flutter shell from design_tokens.json (after download approval), run on the Pixel 8 emulator, then UI Finish-Gate Reviewer checks it.
3. Remaining slice 0: local phone login needs a dummy SMS provider block in supabase/local/config.local.toml; CI workflow; crash reporting; dump/restore script; port migration fixes back into docs/sql and ARCHITECTURE.
4. Then slice 1 (login, role, profile).

## Handy commands (PowerShell, from the project root)
- Start local stack: `.\scripts\local\dev_up.ps1`
- Reset DB + seed + gate check: `.\scripts\local\db_reset_local.ps1`
- Stop stack: `npx supabase stop`
- Studio (browser dashboard): http://127.0.0.1:54323
