# Slice 7 mobile handoff (report and block)

## Built (app side, round 1 plus person ids)
- Safety data layer: `lib/data/safety/` (`SafetyApi`, `SupabaseSafety`), `lib/app/safety_providers.dart`. Flags come from `get_public_config().features.reports/blocks` (default off).
- UI in `lib/features/safety/`: top-bar overflow menu (no swipe, no long-press), report sheet, block sheet (employer cost shown before confirm via `removePreview`), Blocked people list (`/settings/blocked`, from Me).
- Slice 6 report entry points: paid "Not yet" after the window (Report this, Did not pay preselected), 1-2 star rating Report line, K09 "Report a problem" link, applicant card menu.
- Person ids: `employer_id` (get_job, my_applications) and `worker_id` (list_applicants) are parsed as optional. Person items are hidden when null. They are not in any `toCacheJson`, so never stored on the phone.

## Not built
- E15 (owed screen) employer-contact Report link: `my_compensation` items carry no `worker_id` (only `list_applicants` does). Needs a backend `worker_id` on compensation items, then a small `PersonSafetyMenu` in `_Row`.
- Round 2 backend screens (delete account, under-18 flow, safety help line): skipped on instruction.

## Tests
- `test/slice7_data_test.dart` (11), `test/slice7_test.dart` (45).

## Emulator walk
Screenshots in `docs/screens/slice7/` (23). Cleanup: reports 0, blocks restored to the 1 seeded block, applications 1-5 restored, device tokens 0, rate events 13, employer incidents 1, compensation 1.
Note: one seeded notification (id c3ef3bfb...) was removed by the block flow and not restored; notifications 7 vs 8 baseline.
