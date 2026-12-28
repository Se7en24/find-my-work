# Employer approval gate, app side: handoff note (Mobile App Builder)

D30 on the app. Backend eee4932. Nothing was committed. Screenshots: `docs/screens/approval/`.

## What is built
- **Data:** `EmployerApproval` (from `get_me.employer.approval`), `ApprovalConfig` (`get_public_config.approval`: team number, hours, days), `HiringDetails`, and four calls on `IdentityApi`: `getMyHiringDetails`, `updateHiringDetails` (`upsert_employer_profile`), `requestEmployerReview`, `withdrawEmployerChange`. New codes `HIRING_PAUSED`, `EMPLOYER_NOT_APPROVED`, `REVIEW_NOT_ALLOWED`. `my_applications.was_booked` replaces the guess in the app (slice 5a gap 1 closed).
- **Gate:** `app/hiring.dart` turns the server flags (`can_post`, `hiring_paused`, `required`, `state`) into one of open, waiting, rejected, recheck, recheckRejected, paused. Nothing else decides.
- **Screens** (`features/employer/approval/`): status card on My Posts (all states, one fixed sentence per reason code, "Fix details", "Use my old details", one-time "You are approved" card with "Open my draft"), the one-time waiting screen after sign-up, and Hiring details (Me tab row with a status word). The warning "Posting will pause" appears before anything is sent, only while approved and only for a checked change (name, kind, pin more than 100 m, address; case and spaces ignored).
- **Post tab:** the form opens for a draft with an info row, the button reads "Preview", and "Post job" is off with its reason. Approval comes before money owed. A refused post (stale screen) keeps the draft, re-reads the status and shows the card. While paused, Accept is off and Reject works.
- **Draft on the phone:** one draft, 7 days, per user, cleared at log out (`data/employer/draft_store.dart`, `features/employer/post/draft_codec.dart`). A passed date becomes Tomorrow. Runs of 8 or more digits are removed from title, details and landmark before saving. The pin and landmark of "Another place" are saved because the draft needs them.
- **"Call us"** shows only when `team_phone` is set; the number is handed to the dialler and never written on a button or label. The status card re-reads the config each time it refreshes, so a number added later appears without a restart.
- No "Verified" anywhere (a test scans the copy). Workers see no change from approval.

## Verified
- `flutter analyze` clean; `flutter test` 820 passed (750 before; 70 new in `approval_test.dart` and `approval_data_test.dart`).
- `flutter build apk --release` then `scripts/ci/check_release_manifest.js`: PASS.
- Emulator walk on the local stack with the gate on: sign-up as a new employer to the waiting screen; waiting card with and without a team number (late, and "we called but could not reach you"); Post tab draft and a preview with Post off; approval (done in SQL) then the approved card with "Open my draft" and a post that works; rejected with its reason, "Fix details" and "Send again"; edit details with the warning before saving, re-check, change rejected, "Use my old details"; hiring paused (Accept off, Reject worked, Post tab banner); 200 percent text on the waiting card, the warning and the change-rejected card; worker lines on a job cancelled more than 24 h ahead (booked: "does not affect your reliability"; backup: "This job was cancelled.").

## Found and fixed during the walk
- After "Save", the edit screen stayed open: it waited for the status refresh before closing and the router dropped the pop. It now closes first and refreshes after (a test asserts it).
- "Call us" did not appear after the team number was set, because the config was read once. It is now re-read with the card.

## Limits and notes
- The draft file lives in the app's code cache (no storage package). Android clears that folder on an app update, which wiped the draft during the walk. The same applies to the saved "seen" marks (the one-time approved card can show again after an update).
- The waiting card shows the employer's own number, as the UX says. My Posts is not a secure window; the waiting screen and Hiring details are.
- The warning is worked out in the app only to warn early; the server decides what pauses.
- "Send again" with no edit calls `request_employer_review`; with an edit it saves the details. After a final refusal Save only writes the details.
- Approval was done in SQL for the walk (state, reason, change request, hiring pause and team number rows), not through the admin RPCs.
- Not built: the "cannot change place during a re-check" line (needs job editing, round 2); a "Call us" on the suspended-account screen (D30 #9 makes suspend a hiring pause).
- The approved card appears again after "Use my old details" until it is closed.

## Local test data
One new employer (919999900041) and its job, two applications on it, and one "AP Demo" job with two applications were created; approval states, a staged change, a pause and a team number were set with SQL. All removed afterwards, including the account, its sessions, approval rows, the notifications created since the sign-up and all `rate_events`; reputation of the two test workers and the seeded employer was recomputed. Counts after: users 9, jobs 6, applications 8, employer profiles 2, approval rows 2, change requests 0, notifications 1, incidents 1, compensation records 1 (the seeded one). The team number is back to null.
