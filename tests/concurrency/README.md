# Concurrency tests (ARCHITECTURE section 9: T1 to T6, T14)

Plain Node + `pg` harness. Real parallel Postgres connections against the LOCAL Supabase stack (no mocks, no browser).

## Run

```
npm run test:concurrency            # full: T1 x200, T2 x60, T3 x100, T4 x100, T5 x60, T6 soak 45 s with 40 workers (~75 s)
npm run test:concurrency:quick      # about 10 % of the rounds, 10 s soak
npm run test:concurrency:cleanup    # purge every harness-owned row and user (only needed after a killed run)
node tests/concurrency/run.js --tests t1,t3 --repeat 50 --seed 42 --soak-secs 60 --workers 60 --keep-users
node tests/concurrency/negative-control.js   # proves the invariant checker fails on corrupted data
```

Exit code 0 = all pass, 1 = a violation, 2 = harness error. A JSON report goes to `tests/concurrency/results/` (git-ignore it).
The seed is printed; rerun with `--seed` for the same shapes (N, B, K, orderings). Real interleavings are never identical, so a failure is also described in the report with its round number and violations.

Environment overrides: `PGHOST PGPORT PGDATABASE PGPASSWORD ADMIN_USER ACTOR_USER` (defaults: 127.0.0.1:54322, `supabase_admin` for setup/checks, `postgres` for actors).

## How it impersonates users

Every actor call is its own transaction on its own connection, like PostgREST:
`begin; set local role authenticated; select set_config('request.jwt.claims', '{"sub":"<uid>","role":"authenticated",...}', true)`, then `select public.<rpc>(...)`, then `commit`.
For "simultaneous" tests all transactions are opened and impersonated first, then the RPC statements are released together, so the race happens inside Postgres, not in setup.
Only the public RPCs are used for the behaviour under test: `apply_to_job`, `decide_application`, `withdraw_application`, `unaccept_worker`, `cancel_job` (promotion runs through `promote_next_backup` inside them).

## Data and cleanup

- Own users: 3 employers (`fc000000-0000-4000-8000-e...`) and 64 seekers (`fc000000-0000-4000-8000-5...`), fully onboarded like the seed personas. Seed personas (`00000000-...`) are never touched.
- Own jobs and applications, committed, fresh ids per round. Jobs and (for T1/T3/T4/T5) the pending applications are inserted directly with the service role (as the seed does) so the race under test is the only race.
- After every round the harness purges its rows (jobs, applications, notifications, rate events, reliability events, audit rows, reputation rows ...) with a superuser statement that only matches harness-owned ids. At the end it deletes the harness users too and compares row counts of every `public`/`app_private` table and `auth.users/identities` with the start ("seed pollution check" must print `none`).
- The purge runs with `session_replication_role = replica` (superuser) so FK order and append-only guard triggers do not matter. It is for local databases only.

## What each test asserts

| Test | Scenario | Pass condition |
|---|---|---|
| T1 | N+B+K parallel accepts on one job from the same employer (N 1-5, B 0-3, K 1-8, random) | exactly N `confirmed`, B `backup`, K `JOB_FULL`; job `filled`, counters N/B, K still pending, distinct `backup_at`; invariants |
| T2 | one seeker applies 4-10 times in parallel (fresh, re-apply after withdrawal, and across two jobs) | exactly one success, the rest `ALREADY_APPLIED`, one row; two different jobs both succeed |
| T3 | N confirmed + B backups accepted serially, M confirmed workers withdraw in parallel (half outside the free-withdraw window, so reliability events and advisory locks are exercised) | exactly min(M,B) backups promoted, the first ones in acceptance (`backup_at`) order, each once; counters and job status correct |
| T4 | confirmed worker withdraws while the employer accepts two pending applicants (with and without a standby slot) | withdrawn worker; at most one holder of the single slot; counters equal rows; no lost slot |
| T5 | two employers accept the same seekers on overlapping jobs; parallel and opposite-order serial variants | every seeker has exactly one accepted booking, the other attempt `SEEKER_UNAVAILABLE`, never a raw 23P01/40P01 |
| T6 | 40 (configurable) workers, random apply/accept/reject/withdraw/unaccept/cancel on a hot set of ~10 overlapping jobs and 64 seekers for 45 s, invariants checked every 5 s and at the end | zero client deadlocks, `pg_stat_database.deadlocks` delta 0, zero raw (non-PT) errors, invariants hold |
| T14 | `app_private.reconcile_counters()` after every round | 0 mismatches |

Invariants (one SQL statement = one snapshot, safe while writers run): I1 `confirmed_count` equals real `accepted` rows, I2 `backup_filled` equals real `backup` rows, I3 no job over capacity (rows or counters), I4 `status = filled` iff full, I5 no seeker has overlapping booked periods, I6 cancelled jobs hold nobody and have zero counters, I7 accepted rows carry a period.

## Reading failures

An application-level rejection is a SQLSTATE `PT4xx`. Anything else reaching the client (23xxx, 40P01, XX000 ...) is reported as a raw error and fails the round. Deadlocks are counted twice: from client errors and from `pg_stat_database.deadlocks` (so a deadlock swallowed by an exception handler still shows up; note this counter is database-wide, so another session deadlocking during the run would also count).

## Limits

- `max_connections` is 100 locally; the pool is `max(24, workers)`, keep `--workers` at 60 or less.
- The test clock (`app.test_now`) is not used; jobs start 72 h or more in the future so cancel tiers stay 0 and no compensation rows are created. Tier 2/3 cancel races are not covered.
- The harness bypasses `post_job` (inserts jobs directly) and seeds pending applications directly for T1/T3/T4/T5; `apply_to_job` is exercised in T2 and T6.
- 50-session, 5-minute T15 from the architecture is not run; T6 is the 30-60 s version.

## Known finding the suite reports

T1 fails (rarely, about 0.5 % of rounds with B=3) with `DEFECT-A: distinct backup_at ... (queue order not strict)`: `backup_at` is the transaction start time, not the lock-acquisition order. Deterministic repro: `node tests/concurrency/repro-backup-order.js`. Until the SQL is fixed, `--tolerate-backup-at` downgrades it to a warning counter so the other checks can gate CI. Details in `docs/SLICE0_LOG.md`.
