# Handoff: PII AppSec review (paused)

Draft doc: docs/PII_SECURITY_NOTES.md (11 provisional findings P-01..P-11, sound list, TODO list). Nothing else edited, nothing committed, no DB changes.

## Area status
| Area | Status |
|---|---|
| RPC/API responses and error bodies (get_me, complete_onboarding, setup_space, update_profile) | done (P-03/P-04) |
| PostgREST column grants vs inventory | done (live query), sound; P-05 on policies |
| audit_log, notifications, contact_reveals | done, sound |
| DB logs, GoTrue/auth logs | done locally (P-01); hosted behaviour TODO |
| Crash reporting hook, debugPrint | done (P-03) |
| Flutter session storage, backup, recents, clipboard/IME | done by source reading (P-02, P-09); not run on a device |
| dart-define keys, git history and tree secret search | done, clean |
| backups/ dumps, seeds, test fixtures | done (P-08, P-11) |
| npm/CI logs | mostly done (no secrets printed); concurrency test output not read |
| Manifest, exports, cleartext | done from source; release merged manifest not built/inspected |
| Final severity counts, top 3, 10-line reply | not started |

## Files inspected (looked 2026-11-22 14:12 to 14:25 IST; HEAD 1b47122)
docs/DECISIONS.md, docs/SECURITY_REVIEW_v0.2.md, all supabase/migrations/*.sql, supabase/config.toml, supabase/local/*, scripts/ci/*, scripts/local/*, .github/workflows/ci.yml, .gitignore, tests/api/identity.test.js, mobile/android manifests (main and debug as modified, profile), build.gradle.kts, MainActivity.kt, mobile/lib/core/{env,app_config,crash_reporter}.dart, main.dart, lib/data/identity/* (untracked, written 14:16-14:19, may have changed), widgets otp_field and fmw_text_field, pubspec.yaml and lock, supabase_flutter 2.18.3 source in the pub cache. Live checks: docker logs (all supabase_* containers), pg_settings, auth tables, grants, ci_gate_violations, dump TOC listing (table names only).
Not read: supabase/tests/*, tests/concurrency/*, docs other than the two above, ios files beyond Info.plist grep.

## Findings in the draft doc already
All of P-01 to P-11. Not yet written down anywhere else: Supabase debug logger prints INFO+ records in debug builds (verify no PII), `config.toml.committed` leftover risk, debug-key release signing.

## Next 5 actions
1. Read hosted-relevant items: Logflare/_supabase analytics tables and the vector restart loop for stored log contents (read-only).
2. Skim supabase/tests and tests/concurrency output for printed PII; confirm CI logs nothing sensitive.
3. Re-read mobile/lib/data/identity/* and any new Supabase.initialize / main.dart changes; update P-02 with the actual storage chosen.
4. Verify the release manifest (flutter build apk --release is a build, ask first) or inspect build/ merged manifests already present for usesCleartextTraffic and allowBackup.
5. Finalise severity counts, order the top 3 (P-01, P-02, P-05 or P-03), remove TODOs, send the 10-line summary.
