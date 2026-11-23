# Project status (2026-11-23)

**Find My Work (FMW)**: free hyperlocal micro-job app, Kottayam pilot. Flutter (Android first) + Supabase (local Docker). Decisions: docs/DECISIONS.md (D1 to D22). Commands: docs/COMMANDS.md. Private repo: github.com/Se7en24/find-my-work.

## Done and verified (by the main session, not just agent reports)
- **Slice 0 complete**, incl. GitHub Actions CI (first run passed: database 3m20s, mobile 1m50s).
- **Slice 1 complete** (identity, D19): sign-up path (welcome, phone, code, consent, date of birth, under-18, role cards, area, seeker and employer profiles), routing from `get_me`, Me tab with the one-time setup and switch, logout, employer map pin picker (OpenStreetMap, development tiles only). Founder approved the design (gate G12) on 2026-11-23.
  - Flutter: analyzer clean, 241 tests pass. Verified on the emulator against the local stack (agent run plus a main-session login test after the PII migrations).
  - Database: 13 pgTAP suites (1281 tests) pass, API contract test 72 of 72, gates clean.
- **PII work (D21, D22):** C2 to C14 and C16 applied (C1 not done: date of birth is kept; C15 skipped). docs/PII_ENCRYPTION.md is the reference. Phone numbers also live in auth.identities and every auth.audit_log_entries row: purge_user must delete them (slice 7).

## Not done / known gaps
- Feed, posting, applying are still mock data (slices 2 to 4). Home screens show demo job cards.
- Not built in slice 1: S07 location primer and "use my current location" (no GPS package approved), the "this place is also my home" switch (no server field), S10 Profile edit screen.
- Quitting mid sign-up resumes at the date of birth step (server creates the home space in one call).
- Not verified on device: lockout after 5 wrong codes, expired and offline states, animation feel, TalkBack, skill/area chip order after the last fix.
- AppSec leak review (docs/PII_SECURITY_NOTES.md) is a DRAFT with TODO sections; its handoff note is docs/handoff/pii_appsec.md. Finish it against the real app code.
- Local only: real SMS, DLT, legal entity, store accounts, Firebase/Crashlytics (D20), key management and backup encryption (D21) are all before-pilot items.

## Waiting on the founder
- Push to GitHub (runs CI) when ready.
- Small defaults to confirm: seeker skills/radius required at home onboarding too; exact-address window 6 h vs 48 h; UX Q22 to Q34 defaults (docs/UX_FLOWS.md section 12).

## Next steps
1. Finish the AppSec leak review against the real app code, then fix its findings.
2. Docs that still say "mode pill": DESIGN_SYSTEM 1.5 and 5.10, WHIMSY M4, PRODUCT_SPEC F2.
3. Slice 2: employer posts a job (post form, preview, screening, first-job hold).

## How to run (see docs/COMMANDS.md for everything)
- Docker Desktop first, then `.\scripts\local\dev_up.ps1`.
- App: `cd mobile; flutter run -d emulator-5554 --dart-define=SUPABASE_PUBLISHABLE_KEY=<from npx supabase status>` (never commit the key).
- Test phones: +919999900011 to 16 (seeded users), 31 to 35 (API tests), 41 to 45 (manual sign-up). Fixed code 123456, local only.
- Emulator problems (no window / black screen): docs/COMMANDS.md section 4 and `scripts\local\show_emulator.ps1`.
