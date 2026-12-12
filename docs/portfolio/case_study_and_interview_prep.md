# Find My Work: case study and interview prep

Written 2026-12-13 for the founder's own use (resume, portfolio, interviews). Numbers are from this repository at that date; re-check them before quoting. Keep this file private.

---

## Part 1. Case study (shareable version)

### Find My Work: a hyperlocal micro-job platform

**What it is.** A free app for a single town (Kottayam, Kerala) that connects people who need casual or same-week work (event staff, kitchen helpers, loaders) with local businesses and households that need them. Workers see nearby jobs and apply. Employers post a job in about a minute, accept workers, and pay them directly in cash or UPI. The app does not handle money.

**The problem.** Casual hiring runs on WhatsApp groups and phone calls. The pain is trust: workers do not turn up, employers cancel late, strangers share phone numbers, and nobody has a record. I designed the product around that trust gap rather than around features.

**My role.** Product owner, designer of the rules, and director of the engineering work. I wrote the specifications and decisions, directed specialist AI coding agents to build each slice, and verified every result myself (clean database rebuilds, test runs, device screenshots) before accepting it. I did not hand-write most of the code; I owned the requirements, the review and the acceptance.

**What exists**
- Android-first mobile app (Flutter) for two roles in one account: worker and employer.
- Backend on Supabase (PostgreSQL with PostGIS), where the business rules live in database functions.
- Admin web console (TypeScript) with two-factor sign-in, for the team to approve employers, review held jobs, and decide money disputes.
- A public marketing website with animations.

**Key design decisions**
1. **Trust before growth.** Employers are approved by a phone call before they can post (my own decision, recorded as D30). An approved employer who changes shop name or location is checked again.
2. **Rules in the database, not the app.** Every write goes through a database function that checks who is asking and what state things are in. The app cannot skip a rule because the rule is not in the app.
3. **Privacy by default.** Phone numbers are never in lists; a worker's number shows only after both sides are confirmed and only briefly; exact business locations are hidden until an employer is trusted; admin views of numbers are audited and rate-limited.
4. **Honest money rules.** Late employer cancellations owe compensation by tier (24h / 8h / 2h, 25% to 50% of pay, capped at Rs 300). The app records and shows what is owed; it never moves money, and the worker confirms "I received it".
5. **Backups against no-shows.** Standby workers are promoted automatically when a confirmed worker cancels.

**How it was verified**
- 22 database test suites with about 2,500 checks (row-level security, privacy leaks, money tiers, time travel for deadlines).
- About 700 API contract tests, about 800 mobile tests, 62 admin unit tests and 57 browser tests.
- A concurrency test that fires many parallel requests and checks for deadlocks and double bookings.
- Automated gates that block hosted-service commands in the local build and scan for leaks of phone numbers or coordinates.

**Status.** Working prototype, tested locally. Not launched. Next steps are notifications, ratings and reliability, safety (report and block, account deletion), then real SMS login and hosting.

**What I learned.** Directing AI agents is mostly about writing clear acceptance criteria and then not trusting the first answer. Several times an agent reported "all green" and a clean rebuild showed otherwise, or a test passed only because earlier data was left in the database. Independent verification found real bugs (for example, a money-review query that also settled a different record on the same job).

---

## Part 2. How the system works (learn this)

### The pieces
- **Mobile app:** Flutter (Dart). Riverpod for state, go_router for navigation. It talks to the backend through the Supabase client. All text is in one English resource file (ARB) so a Malayalam version can be added later.
- **Backend:** Supabase = PostgreSQL + Auth + REST. Tables are never written directly by the app. The app calls named functions (RPCs).
- **Admin site:** plain TypeScript + Vite, no framework. Uses the same backend but only with an admin sign-in that needs a TOTP code (aal2).
- **Website:** Vite static pages, GSAP animations, hosted on Vercel.

### Why rules live in the database
- One source of truth: mobile, admin and tests all hit the same functions.
- Functions are `SECURITY DEFINER` with a pinned `search_path`: they run with the owner's rights but only after checking the caller, which prevents a common injection route.
- Row-level security (RLS) and column grants mean even a stolen app key cannot read other people's data.
- Tests can exercise the real rules directly, including with a fake clock (`app_private.clock()`).

### Core flows (be able to draw these)
1. **Sign up:** phone number, OTP code, age check, consent, choose worker or employer. Locally a fixed test OTP is used; real SMS needs a telecom-registered provider (not yet).
2. **Employer approval:** employer fills business details, sees a "waiting" screen, an admin calls them, checks the shop exists, approves. Until then they can draft but not post.
3. **Post a job:** the server screens the text (phone numbers in the description are held for review), applies pay guard rails, and decides if it goes live.
4. **Worker feed:** nearby jobs by distance and day, with exact locations hidden for untrusted employers. Cursor paging, about 2 second budget.
5. **Apply, accept, confirm:** worker applies, employer accepts (or puts on standby), worker taps "Yes, I'm coming". A phone number is revealed only at that point, for a limited window.
6. **Cancel and compensation:** either side can cancel; the server works out the tier and exact amounts; the employer sees the cost before confirming; the worker later taps "I received it".
7. **Attendance and completion:** employer marks Came / No-show, completes the job; if they forget, it auto-completes after 72 hours with no penalty.

### How "launching" works (honest answer: it is not launched)
- Today everything runs locally in Docker (`scripts/local/dev_up.ps1`).
- To go live: create a hosted Supabase project and apply the migrations in `supabase/migrations/` in order; configure Auth (real SMS via a registered provider, admin TOTP); build the Android release (`flutter build appbundle`), sign it, and upload to Google Play; host the admin site behind access protection; point a domain at the website.
- Release checks already exist: a manifest check (no cleartext traffic, backup disabled, only the main activity exported) and gates that forbid hosted commands in local scripts.

---

## Part 3. Likely interview questions and honest answers

### The big one: "Did you write this yourself?"
Say: "I designed and specified it and directed AI coding agents to implement it, then verified each piece myself. I did not hand-write most of the code. What I own is the product decisions, the rules, the acceptance criteria and the verification." Then show evidence: DECISIONS.md, the test counts, a bug you found. Do not claim hand-coding; it will not survive one follow-up.

Follow-ups and answers:
- **"How do you know the AI's code is correct?"** I never accepted an agent's own report. After each slice I reset the database from scratch, re-ran every test suite, and looked at screenshots from a real emulator. This caught real problems: tests passing only on leftover data, an admin list that did not redraw when a title changed, and a bug where one money review also decided another record.
- **"What did the AI get wrong?"** Give two or three concrete examples from Part 4. Specific mistakes are more convincing than praise.
- **"Could you maintain it without AI?"** Honest answer: I can read, run and debug it, and I understand the architecture; I am faster with AI tools, and I am improving my hands-on skills (say what you are doing about it).
- **"What would you do differently?"** Smaller slices sooner; real-device testing earlier; talk to real employers before building the money rules.
- **"Why use AI this way?"** To build a product-sized system alone, which would otherwise take a team. The skill is specification, review and testing.

### Product questions
- **Who is it for and why would they switch from WhatsApp?** Reliability and records: backups, compensation for late cancels, checked employers.
- **How does it make money?** It is free now. Later: employer subscriptions or boosted posts, local sponsors. Not ads, not per-hire fees (pay is settled directly, so people would bypass it).
- **What is the biggest risk?** Cold start and habit, not technology. The plan is to test with 20 to 30 checked employers.
- **How do you stop fake employers?** Phone-call approval, re-check on changes, first-job limits, text screening, audited admin actions.

### Technical questions
- **Why Postgres functions instead of an API server?** Fewer moving parts for one person, one security model, rules testable in one place. Trade-off: SQL is harder to read and scale-out is limited; fine for a pilot.
- **How do you prevent users reading each other's data?** RLS, column grants, no direct table writes, and tests that scan every response for leaked phone numbers and coordinates.
- **How do you handle two people accepting the same slot?** Row locking inside the database function, plus a concurrency test with parallel requests checking for double bookings and deadlocks.
- **How do you test time-based rules (24h, 8h, 72h)?** A controllable clock function in the database so tests can move time.
- **How do you keep the app fast?** Cursor paging, indexes, PostGIS distance queries, performance scripts with measured budgets.
- **Security and privacy?** Phone numbers hashed or masked, admin two-factor with a fresh code (5 minutes) for sensitive actions, audit log, retention limits, no third-party scripts on the admin site, release manifest checks.
- **What is state management in Flutter and why Riverpod?** Providers hold app state and rebuild only the widgets that depend on it; Riverpod makes dependencies explicit and testable (fakes replace the backend in tests).
- **How would you scale it?** Hosted Postgres with read replicas, caching feed pages, background workers for notifications; but I would not do that before real demand.

---

## Part 4. Real problems found (use as stories)

1. **Own jobs showing in own feed:** a user switching roles could see their own job as a worker. Found during verification, fixed and tested.
2. **Leftover-data false passes:** an agent reported test failures that were really data left behind; a clean rebuild passed. Later the reverse: a test passed only on a used database and failed on a clean one (an admin list skipped redrawing when only a title changed).
3. **Money review bug:** a whole-job emergency review also matched an earlier removal's compensation record on the same job, inflating totals and deciding the wrong record. A test reproduced it first; then it was fixed in a new migration.
4. **Verification that meant too much:** "verified" originally meant "met in person" and unlocked exact pins and number reveals. Reusing it for phone approval would have silently dropped protections, so approval was made a separate state.
5. **Loophole found by reading:** an approved employer could change name and location and stay approved. Decision: any such change triggers a re-check.

---

## Part 5. Your study list before interviews

You do not need to memorise code; you need to explain choices. In order:
1. Read `docs/DECISIONS.md` (the why), then `docs/PRODUCT_SPEC.md` summary.
2. Run the whole thing once: `scripts/local/dev_up.ps1`, `admin_web.ps1`, `run_app.ps1` (see docs/COMMANDS.md). Click through both roles.
3. Open one RPC in `supabase/migrations/` (for example `post_job` or `get_cancel_preview`) and trace: who may call it, what it checks, what it returns.
4. Open one pgTAP test and one API test; see what "a rule is tested" looks like.
5. Open one Flutter screen (for example `mobile/lib/features/employer/cancel_job_sheet.dart`) and find where it calls the backend.
6. Learn these terms well enough to explain in a sentence: RLS, RPC, SECURITY DEFINER, migration, PostGIS, JWT, TOTP, idempotency, race condition, deadlock, state management, widget test.
7. Practise a 30-second pitch, a 2-minute walkthrough, and a live demo of the cancel flow showing exact amounts.

### 30-second pitch
"Find My Work is a free app for one town that matches casual workers with local employers. I built it around trust: employers are approved by phone, workers get backups and compensation if a job is cancelled late, and phone numbers are protected. It has a Flutter app, a Supabase backend with the rules enforced in the database, an admin console and a website, with about 4,000 automated tests. I designed it and directed AI agents to build it, and I verified each part myself."

### Things not to say
- That you hand-coded it.
- That it has users, revenue or a launch.
- Anything about code you cannot explain; say "I would have to check, but the design intent is..." instead.
