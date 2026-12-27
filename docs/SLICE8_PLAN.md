# Slice 8 plan: metrics, the last founder lists, restore drill

Status: APPROVED 2026-12-27 (D35). Source: BACKLOG "Slice 8".

## Already built (checked in the code, 2026-12-27)

- Ban, restore, suspend, mark as under 18 (S7, D34).
- Queues on the admin site: held posts, employer checks, reports, deletions, disputes, emergency cancels, compensation reviews and auto-settled records.
- `admin_metrics()` on the server computes M1 to M12 with sample size, decision-grade and attendance-dependent flags.
- `db_dump.ps1` and `db_restore_test.ps1` (last recorded result 2026-11-22, on a much older schema).

## Left to build

1. **Metrics page.** The admin site shows "not available" because `getMetrics()` never calls the server. Connect it: value or raw counts, sample size, decision-grade yes/no, attendance note, period filter (all, 28 days, 7 days). CSV download of the same totals only (no names, ids or phone numbers).
2. **Unpaid compensation list.** Employers with compensation still owed: employer label, job, amount, days waiting. Read only, admin role, no phone numbers.
3. **Phone number harvest warning.** Employers who opened many workers' numbers but had few of them attend. Read only, admin role, no phone numbers.
4. **Restore drill and deletion replay.** A script that, after restoring an older backup, erases again every account in the deletion list, so deleted people do not come back. The list must be saved from the newest database before restoring. Then run the dump and restore drill on the final schema and record the result in BACKUP_RESTORE.md.
5. **Checks.** Database, API and browser tests for 1 to 3, a test for 4, and a security review of the new admin functions.

## Proposed defaults

| # | Question | Default |
|---|---|---|
| 1 | The backlog asks for saved views in Supabase Studio. | Put them on the admin site instead. No Studio views. |
| 2 | When to warn about number harvesting. | In the last 30 days: 15 or more different workers' numbers opened, and fewer than a third of those workers attended. Warning only, no automatic action. |
| 3 | M9 (backup workers' usefulness) has no reliable data source. | Keep it as "no data". It is informational only. |
| 4 | Second admin or moderator. | Not in this slice. |

## Not in this slice

Real push notifications (5b-2), the public account-deletion web page, hosted backups and hosting setup, user search, bulk actions, job editing. These are tracked in STATUS.md and BACKLOG "Before real pilot".

## Result (2026-12-27)

Built. Database tests 3399, API, concurrency, gates and 74 admin unit tests pass. Browser tests: one full run found a percentage shown with too few cases; fixed, and the affected files rerun clean (all 77 tests passed across the two runs). Independent security review: 1 high, 4 medium, 6 low. Fixed: the high, the replay and warning-window mediums, and the low items on flag history, record rewriting and preview. Left as a known limit: the warning relies on attendance the employer marks.
