# Slice 6 round 2 app side: handoff note (Mobile App Builder)

My reliability, banners, blocked job cards and Apply sheets, the "Cancels late" explanation, Alerts rows for the reliability steps. Built on the committed round 2 backend (D32 #4, SLICE0_LOG "Slice 6 round 2 backend"). The employer paid band is NOT built (not in the pilot). No package added; nothing in `supabase/`, `admin-web/`, `tests/`; nothing committed or reset.

## What is built
- **Data**: `get_my_standing` (`Standing`, `StandingStep` new/good/low/limited/paused; limits as yes or no, rating average and count, fixed explain codes, up to 3 disputable No-shows; no score, count or threshold exists in the model). `blocked_reason` on feed rows and `get_job` (`BlockedReason`: the three server codes, anything else reads as null), `employer_late_reason` (`LateReason`). The apply codes `RESTRICTED_SHORT_NOTICE`, `RESTRICTED_ONE_BOOKING`, `APPLICATIONS_PAUSED` already existed; the pause hint (epoch seconds) is read.
- **My reliability** (`features/reliability/`, `/my-reliability`, Me row in the worker space only): five named steps with "you are here" (vertical list at large text, a list of rows for a screen reader), the step sentence (pause end date for Paused), recovery line, rating line, what helps / hurts / no effect from the server codes (unknown codes dropped), "Older events count less after 90 days.", and up to three No-shows linking to the existing dispute sheet. Reloads on every open; error shows Retry.
- **Banners** (Low, Limited, Paused with the date) on Jobs, My Jobs and Me: "See details", closed for the session only, nothing for Good or New or a failed load. The shell refreshes the standing each minute (worker space only).
- **Greyed cards and Apply**: a blocked row shows its line (1 booking, under 24 hours, paused until {date}); on the detail, Apply opens "Not open to you right now" or "Applications are paused" with "See my reliability" (the paused button reads the date). If the server blocks the send itself, the Apply sheet closes and the same sheet opens, never a raw error.
- **"Cancels late"** on job detail is a 48 dp tap target opening a sheet for late cancels, unsettled pay, or both.
- **Employers** still see only New and Low reliability (a test asserts no step word reaches an employer screen).
- **Alerts** (in-app only): `reliability_step` kinds low, limited, good, back, and the pause row "Applications are paused / You can apply again on {date}"; a tap opens My reliability (the Jobs tab for "You can apply again").

## Verified
- `flutter analyze`: no issues. `flutter test`: **1084 passed** (1032 before; new `slice6r2_data_test` 9 and `slice6r2_test` 43; two older tests adapted because the Me list grew a row: logout scrolls, the gallery test uses a taller screen). Release build and `node scripts/ci/check_release_manifest.js`: PASS.
- Emulator walk on the freshly reset database, screens `docs/screens/slice6/r2-01` to `r2-24`: New with disputable No-show and dispute sheet (01, 02), Good (03), Low with banners on Jobs, My Jobs, Me (04 to 07), Low at 200% (08, 09), Cancels late for unsettled pay, late cancels and both (10 to 12), Alerts rows (13), Limited with banner and greyed short-notice card (14, 15, 18), one-booking greyed card and sheet (17, 19), short-notice sheet (16), Limited at 200% (20), Paused with end date, greyed cards, paused sheet and Me banner (21 to 24). Steps came from the seeded workers (011 New, 012 Good, 013 Limited, 014 Paused) and a temporary Low on 012; the one-booking state came from a real Apply by 013.

## Deviations and gaps
1. The "Cancels late" bodies for unsettled pay and for both are new copy in the plan's voice (the plan only wrote the late-cancel text). Please approve.
2. The "Your reliability changed" line after a cancel (UX 5.5) is not built: the server does not say a step changed at cancel time; the alert row covers it.
3. A banner or greyed card can lag a step change until the next refresh (one minute or a screen open); the server judges every apply and the plain sheet covers the difference.
4. The Cancels late shots used the seeded open employer (002) with the owed record and incidents moved to it for the walk, and restored afterwards.

## Test data and cleanup
Added: 11 notifications (5 seeded rows, others from the flows), 1 application (013 applying to the kitchen job), 1 employer incident, device tokens from the fake push gateway, 6 rate events; temporary edits to worker 012's reliability, the owed record's employer and age, the open job 1 start time. All removed or restored. After cleaning: notifications 6 (the reset-time rows, unread), applications 8, incidents 1, device tokens 0, rate events 13, reliability events 13. No `db reset`. The emulator is signed in as worker 919999900014.
