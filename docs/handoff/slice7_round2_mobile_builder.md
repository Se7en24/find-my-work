# Slice 7 round 2 mobile handoff (delete account, help line, legal rows, paused employer)

## Built
- **Data**: `lib/data/account/` (`AccountApi`: `get_deletion_preview`, `request_account_deletion`, `cancel_account_deletion`, `get_deletion_status`; `SupabaseAccount`), `lib/app/account_providers.dart`. New error codes `reauthRequired` (REAUTH_REQUIRED) and `partyUnavailable` (PARTY_UNAVAILABLE). `Me.accountStatus` / `isClosing`, `PublicConfig.safetyHelp`, `PublicConfig.cancelCapInr` (`limits.cancel_tiers.cap_inr`, so the delete screen cannot disagree with the cancel flow).
- **Delete account** (`features/account/delete_account_screen.dart`, route `/settings/delete`, Me row "Delete account" in the error colour): step 1 what is deleted / what stays / active jobs with one effect line each (worker early, late, withdrawn; employer tier lines and the total, "Finish or cancel my jobs first"), blocked state while compensation is owed ("See what I owe"); step 2 sends a new code to the number on the account (only the last 3 digits are shown), resend after 30 s, 5 wrong codes lock for 10 minutes (client side); step 3 the last question with the purge date. The fresh code is the app's own `signInWithOtp` + `verifyOTP` on the account's number, so the new login token has a fresh `amr` and the server's `assert_fresh_otp(300)` passes. `REAUTH_REQUIRED` at the last step returns to step 2 with "That code has expired". `COMPENSATION_OWED` at the last step reloads step 1 with "Your jobs changed".
- **Closing**: `SessionController.deletionRequested(purgeAt)` clears local data, signs out and shows "Your account is closed" (`/account-closed`, signed-out route) until Done.
- **Grace screen** (`/account-closing`): `get_me.account_status = pending_deletion` routes here instead of the neutral blocked screen. Only "Keep my account" (`cancel_account_deletion`, then `get_me`, then home with "Welcome back...") and "Log out", with the "Jobs and applications we cancelled stay cancelled." line.
- **Help line** (`features/safety/safety_screen.dart`, Me > Safety, route `/settings/safety`): four lines from `get_public_config().safety_help`, each with a "Call {number}" button that only opens the dialler (`tel:`; no permission), plus the tips. Numbers must be digits only (3 to 5) or the line is dropped. The report confirmation has a "Need help right now?" link.
- **Verified flag**: `safetyHelpVisible(help)`: with `verified: true` the block shows everywhere. With `verified: false` a RELEASE build shows nothing (no block, no link); a test build shows it with "Test build only. These numbers have not been checked yet." The founder flips `verified` in `app_config.safety_help` after checking the four numbers.
- **Terms and Privacy**: rows in Me open the existing S23 pages (bundled text, offline). The "Draft text. Not final." strip shows when `AppConfig.showLegalDraftStrip` (default: every non-release build; `--dart-define=SHOW_LEGAL_DRAFT_STRIP=true/false` overrides) and the ARB `legalTextStatus` is `draft`. Version falls back to the public config.
- **Paused other side**: `PARTY_UNAVAILABLE` on a contact button reads "{name} cannot be reached right now. Try again later." (no refresh, nothing is wrong with the booking). `account_notice` events `employer_unavailable` / `employer_available` have neutral alert rows (no suspension, ban, report or name).

## How to run each check
- `cd mobile; flutter analyze; flutter test`
- Release: `flutter build apk --release --dart-define=SUPABASE_URL=https://example.invalid --dart-define=SUPABASE_PUBLISHABLE_KEY=release-check`, then `node scripts/ci/check_release_manifest.js` (manifest rules only; unaffected by legal text).
- Legal guard, separate script on purpose: `node scripts/ci/check_legal_final.js`. Exit 0 final, 1 draft or placeholder text (the expected result today, and it fails the release pipeline), 2 unreadable file or bad status. `--selftest` checks the script itself. To ship the real text: replace `legalTermsText` and `legalPrivacyText` in `mobile/lib/l10n/app_en.arb` and set `legalTextStatus` to `final`.

## Decisions to review
- No Settings hub exists, so Terms, Privacy and Delete account are rows of Me (after Settings) instead of Me > Settings > rows.
- Copy written outside the UX plan (needs a UX or founder read): `delOwedBlock`, `delOwedSee`, `safetyHelpUnchecked`, `safetyHelpNoDial`, the four safety tips, `contactPartyUnavailable`, the four `notifParty*` lines. All avoid "suspended", names and phone numbers; a test enforces it.
- Under-18: no new screen. The existing screens already carry the wording (date of birth refusal, report reasons). A person flagged as a minor lands on the neutral blocked screen on purpose, so they are not told why.
- "Finish or cancel my jobs first" goes to My Posts only for employers with confirmed jobs.
- When the employer is paused, `my_applications` already stops offering the contact buttons, so the worker normally sees "Contact is not available now." and the alert gives the reason; `PARTY_UNAVAILABLE` text shows if the buttons were already on screen.

## Not done
- E15 employer-contact Report link (still needs `worker_id` on the compensation items from the backend).
- `export_my_data` (deferred by D33).
