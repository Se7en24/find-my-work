# Backup and restore (D9, local phase)

Scope: the LOCAL Supabase stack only. Hosted Supabase backups are a separate thing that must be configured before a real pilot (see "Limits").

## Dump

```powershell
scripts\local\db_dump.ps1            # writes backups\fmw_postgres_<yyyyMMdd_HHmmss>.dump
```

`pg_dump -Fc` (compressed custom format) of the whole `postgres` database, run as `supabase_admin` inside the `supabase_db_app` container (no Windows Postgres client needed), copied out with `docker cp`, then verified by listing the archive. It prints size, number of archive entries and SHA-256. `backups\` is gitignored: a dump contains personal data (phone hashes, DOBs, locations), never commit or share one.

## Restore test (proves the dump is usable)

```powershell
scripts\local\db_restore_test.ps1                         # newest dump in backups\
scripts\local\db_restore_test.ps1 -Dump backups\<file>    # a specific one
```

It creates an empty scratch database `fmw_restore_scratch` (from `template0`, checked to hold zero relations), restores the dump into it, counts rows in every table of `public` and `app_private` plus `auth.users` and `auth.identities` (and, informationally, `vault.secrets`, `storage.*`, `cron.job`), prints a match/mismatch table, and drops the scratch database even on failure. Exit code 0 means: pg_restore exited 0 with no error or warning, and every required table matches. The counts are compared with the live database, so run it while nothing writes (stop the concurrency harness first), otherwise a legitimate difference can show up.

Result on the seeded database (2026-11-22): 43 required tables (16 public, 25 app_private, auth.users, auth.identities), 284 rows in source and 284 restored, 0 mismatches, 0 restore errors. (The same script reported `FAILED` with every table `MISSING` when the restore step was broken, so it can fail.)

Restoring over the live `postgres` database is deliberately not scripted. For a real recovery on the local stack, run `supabase db reset` (fresh schema from migrations) or create a new database and use the same two `pg_restore` commands the script runs (list filtered to drop pg_cron, then `-L`).

## What is restored

Everything in the `postgres` database except pg_cron: all schemas (`public`, `app_private`, `auth`, `storage`, `vault`, `extensions`, ...), table data, sequences positions, functions and triggers, RLS policies, grants (ACLs), enums, indexes, event triggers, and the extensions postgis, pgcrypto, btree_gist, uuid-ossp, pg_net, pg_stat_statements and supabase_vault (re-created by the dump). Ownership is preserved (`supabase_admin` / `postgres`, restored as superuser).

## What is NOT restored, and why

- **pg_cron** (extension, `cron` schema, the 16 job rows, run history). pg_cron can only exist in the database named by `cron.database_name` (`postgres`), so it cannot be created in a scratch database. The script leaves it out of the restore list. The jobs are created by migration `20261121000500_cron_auth.sql`, so after restoring into a fresh stack run the migrations (or restore into the `postgres` database itself, where pg_cron exists).
- **Roles and their passwords** (`anon`, `authenticated`, `service_role`, `supabase_admin`, ...). `pg_dump` of one database does not carry roles. They exist because the stack creates them; restoring into a stack that was started by `supabase start` is the supported case. A brand-new Postgres cluster needs the roles first.
- **Vault key material**: `vault.secrets` rows (the two peppers) are restored and counted, but decryption depends on the server-side root key of the Postgres instance. A restore into a different instance may keep the rows but not be able to decrypt them (not tested). The pepper values must also be kept in the team password manager.
- **Storage files** (object bytes live in the storage container volume, not in Postgres; there are none yet). **Auth configuration** (`config.toml`), **Edge Function code** and secrets are in git or the CLI, not in the dump.
- **Cluster settings**: database-level settings such as `alter database postgres set app.env = 'local'` are not part of a single-database dump. Re-apply with `scripts\local\db_reset_local.ps1`'s step, or restore with `pg_dumpall --globals-only` when it matters.
- **Row counts are not a full checksum.** They detect missing tables and rows, not changed values.

## Limits

- Local only. The dump is on the same disk as the database volume; it is not a backup against losing the laptop. Copy dumps off the machine (encrypted) if the local data ever matters.
- **Hosted Supabase backups are separate**: before a real pilot, configure and test them in the hosted project (daily backups and the PITR add-on need a paid plan; check the plan's retention, and do a restore drill into a new project). Nothing in this document covers that.
- A dump contains personal data. Treat it as production data once real users exist (retention, encryption, access).
