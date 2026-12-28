# Slice 4 app side: handoff note (Mobile App Builder)

Apply, My Jobs, the booking screen, the employer's applicants, and contact reveal. Built on the committed slice 4 backend (6dc6cb5). Nothing was committed.

## What is built

**Package.** `url_launcher: 6.3.3` pinned exactly (publisher flutter.dev, latest release; already in the lock file through supabase_flutter). Android `<queries>`: DIAL tel, VIEW https, VIEW geo. iOS `LSApplicationQueriesSchemes`: tel, https, whatsapp, maps. No CALL_PHONE or any other permission.

**Data** (`mobile/lib/data/work/`): allow-list models for `my_applications`, `list_applicants`, the two previews, `get_contact` and `get_job_location`; `WorkApi` and `SupabaseWork`; `FileMyJobsCache` (job fields and status words, 24 h, one user, cleared at log out) and `FileSeenFlags`. `get_job` now reads `job_status`, `under_review`, `applications_open`, `my_application`. The stable error codes are mapped in `api_error.dart`. `core/launcher.dart` opens the dialler, `wa.me` and maps.

**State** (`app/work_providers.dart`): My Jobs controller (per bucket in server order, Closed paged 20, "Updated" marks, saved list), applicants controller (never on disk), `DecisionQueue` (5 s undo that outlives the screen and flushes on leave or background), waiting counts. `widgets/visible_refresh.dart` is the refresh rule (open, return, every 60 s while in view; off on another tab, under another screen, in the background, offline).

**Screens**
- K05 bar (`features/seeker/apply_bar.dart`): every state of 2.19.2, driven by `applications_open` and `my_application`.
- K06 (`apply_sheet.dart`), withdraw and leave standby sheets.
- K08 My Jobs (`my_jobs_screen.dart`, `booking_card.dart`).
- K09 booking (`booking_screen.dart`) and K13 cancel (`cancel_booking_sheet.dart`).
- E02 "{n} waiting", E07 "See applicants" and the cancel line, E08 (`features/employer/applicants_screen.dart`), E14 and swap (`remove_sheet.dart`).
- Contact (`features/work/contact_buttons.dart`): `get_contact` is called only from a Call or WhatsApp tap; the number lives in a local variable only. If the phone cannot open the app, one secure sheet writes the number with "Copy number"; the digits are left out of the screen reader tree.
- Alerts (both spaces): "No alerts yet", no badge. `mock_data.dart`, `alert_row.dart`, the placeholder `Applicant` and `AlertItem` models are deleted.
- Secure window: K09 while the booking is accepted, E08, and the number sheet.

## Verified
- flutter analyze clean; flutter test 593 passed (447 before this slice, some updated for the new behaviour).
- scripts/ci/check_release_manifest.js PASS on a release build (only INTERNET permission). The release build was made before the last small Dart fixes; no manifest file changed after it.
- Emulator (emulator-5554, local stack), both sides: apply, accept, backup, reject, Call (dialler opens, no call placed), WhatsApp (not installed: the wa.me link opened the browser), Directions (Google Maps), new-employer Waiting, "Yes, I'm coming", cancel with automatic backup promotion, remove at tier 1, 200 percent text. Screenshots in docs/screens/slice4/. Screenshots 01 to 13 were taken before the last copy and screen reader fixes.
- On the device the saved list file holds job fields only (searched for numbers, address text, coordinates, real name). Android puts it in code_cache, which an app update clears.
- Not seen on the device: the number fallback sheet (needs a phone with no dialler), tiers 0, 2 and 3 of removal, the swap button (needs the slice 5b flag), offline states. These are covered by tests.

## Fixed along the way (found on the device)
- Screen readers heard job times swapped on every card since an earlier slice (the whenSemantics placeholders were declared as day, to, from).
- A single button could merge into the text beside it for screen readers; FmwButton is now always its own node.
- "1 workers needed", "Home in Kottayam, Kottayam", and a double full stop after a name in the tier 1 remove text.

## Local test data
The emulator walk used a temporary script outside the repo: two "S4 Demo" jobs and a temporary household space on test phone 919999900013 (the seeded household 919999900001 cannot post: COMPENSATION_OWED). All of it was removed afterwards.

## Backend gaps found (not changed: the backend is finished)
1. **Resolved (backend b634059): the cancel reason is now sent.** K13 passes `p_reason` (`emergency`, `unsafe`, `transport`, `other_job`, `other`) with a booking cancel only; withdraw and leave standby send none. It lives only in the sheet's memory: not in app state, the saved list, logs or reports. Checked on the emulator: an "unsafe" cancel created one unreviewed row in `app_private.cancel_reasons` (then removed). 599 tests pass.
2. **`my_applications` cannot tell "left standby" from "cancelled booking" from "withdrew"** (all `withdrawn`). The app shows the exact line only for an action done on this phone in this session; otherwise "You withdrew."
3. **No request id on `apply_to_job`** (UX 2.19.3 mentions one). The app allows one send at a time and treats `ALREADY_APPLIED` as success.
4. **No batch count of waiting applicants** for My Posts: one `list_applicants` call per live post (up to 20), also on the 60 s refresh.
5. `list_applicants` gives no `contact_expires_at`; the employer's "You can call until" is job end plus 48 hours, computed in the app (a label only).

## Deviations from UX 2.19
- Delight: W03 slip tear, W04 stamp and W11 art are not built; W05 is the line or mark replacing the button; W07 is a short pill cross-fade (off under reduce motion); W10 is the existing placeholder ticket shape.
- Copy added where section 18 has none: `applyErrAgain` (ALREADY_WITHDRAWN, APPLY_LIMIT), `applyErrTooMany`, `cancelBkFree` (preview kind `free`), `contactFallbackSpoken`, `contactFallbackCopied`, `myJobsMore`, plain chip names.
- Contact buttons carry the whole employer name ("Call Hotel Anand", as in 2.19.10), not its first word (the note in 18.3).
- The K06 sheet blocks back and outside tap while a phrase is ticked; Close and "Not now" work.
- The Apply bar may scroll its own content at large text (up to 45% of the screen).
- Employer failures of a decision that was flushed after leaving E08 are not shown (the screen is gone).
- Screen reader focus moves (K06 "Application sent", focus return) were not done beyond live regions.

## Not done
- Restricted and paused worker states (slice 6): the three server codes map to the generic line.
- No TalkBack walk (18.8) and no iOS build.
