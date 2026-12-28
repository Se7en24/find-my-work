# PII Security Notes (final review, slice 1 code)

Reviewer: Application Security. Looked at: 2026-11-23 (morning IST), git main at 3a4cd59, clean working tree. The first pass (2026-11-22, HEAD 1b47122) was a draft; this file replaces it.
Scope: where PII can leak or be over-exposed TODAY in code and tooling (D21). Read-only: nothing was changed, no commit. Evidence is from source, from read-only queries on the running local stack, from `docker logs`, and from `adb` on emulator-5554 (package dump, window flags, logcat, shared_prefs listing with values hidden). No release APK exists in `mobile/build` (only debug), so release-build statements come from the manifest source sets and are marked.
Companion: docs/PII_ENCRYPTION.md (field decisions, change list C1 to C16, D22).

## 1. Summary

| Severity | Count | Ids |
|---|---|---|
| High | 2 | F-01, F-02 |
| Medium | 8 | F-03, F-04, F-05, F-06, F-07, F-08, F-09, F-10 |
| Low | 7 | F-11 to F-17 |
| Info | 4 | F-18 to F-21 |

Top 3: (1) F-01 Android Auto Backup copies the saved login (refresh token and phone) off the phone; (2) F-02 GoTrue logs and `auth.audit_log_entries` hold the full phone number on every login request; (3) F-03 the global crash handlers still pass raw exception text to the reporter (and soon to Crashlytics).

D22 effectiveness (C items): verified working on the live DB, with two caveats (F-07 audit guard is only a tripwire; F-10 raw cast errors in `post_job` remain). Section 4.

## 2. Findings, ranked

"Now" = fix before slice 2 starts. "Pilot" = fix before a real pilot.

### High

**F-01 Saved login is included in Android backup. (Now)**
- Where: `mobile/android/app/src/main/AndroidManifest.xml` (no `android:allowBackup`, no `dataExtractionRules`, no `fullBackupContent`); `mobile/lib/main.dart` `Supabase.initialize(...)` with no `authOptions`.
- Evidence: `dumpsys package` on the emulator shows flags `ALLOW_BACKUP`; Auto-restore is enabled; supabase_flutter 2.18.3 `SharedPreferencesLocalStorage` writes the whole session (access token, refresh token, user object including phone) as ONE plain string under key `sb-<host>-auth-token` in `FlutterSharedPreferences.xml` (read in the package source `supabase.dart` lines 138 to 143). Hosted key will be `sb-<project-ref>-auth-token`. (The file was empty on the emulator because the user was signed out; values were not read.)
- Exposure: Google Auto Backup (cloud, device-to-device transfer) and `adb backup` copy the file. Anyone with the backup, or the user's next phone, gets a live session. Refresh tokens do not expire (F-08), so the copy stays valid. Also leaks the phone number.
- Fix (small, now): in the manifest set `android:allowBackup="false"` and add `android:dataExtractionRules="@xml/data_extraction_rules"` (Android 12+ reads this file; keep both) with `<cloud-backup><exclude domain="sharedpref" path="."/></cloud-backup>` and the same under `<device-transfer>` (Android 12+ uses this file). Later (before pilot, needs package approval): custom `LocalStorage` on flutter_secure_storage (Keystore-backed; Keystore keys are not backed up, so a restored blob is unreadable). Same on iOS: set the shared prefs file `NSURLIsExcludedFromBackupKey` or use Keychain with `ThisDeviceOnly`.

**F-02 Phone numbers are in the auth logs and in `auth.audit_log_entries`. (Pilot; High on hosted, observed locally)**
- Where: GoTrue (supabase_auth_app) request log and audit events; table `auth.audit_log_entries`; also `auth.identities.identity_data`, `auth.users.phone`, `auth.sessions` (ip, user_agent: 2 of 2 rows populated).
- Evidence: 196 log lines with a phone in the local auth container; every /otp, /verify and /token line carries `actor_username` = full phone; `user_deleted` events carry `user_phone`; 65 of 65 audit rows contain a phone (confirmed again by query). DB logs held 0 phone matches. The local analytics store (`_supabase`) has 0 stored log events (the vector container is not shipping, it is restarting/stopped), so nothing is persisted there today.
- Exposure: any person or tool with log access (hosted Supabase logs UI, a log drain, support staff, a future SIEM) sees which phone logged in when and from which IP. `purge_user` does not exist yet and must delete these rows (already in D22).
- Fix: before the pilot decide log retention and who may read Auth logs; do not attach a third-party log drain without masking `actor_username` and `user_phone`; add `auth.audit_log_entries` (delete older than 30 days, and by user at purge), `auth.sessions` and `auth.refresh_tokens` to `apply_retention` and `purge_user`; document that hosted Supabase log retention is plan-fixed.

### Medium

**F-03 Global crash handlers record raw exceptions. (Now)**
- Where: `mobile/lib/core/crash_reporter.dart` `installCrashHandlers` (calls `reporter.recordError(details.exception, ...)` and `PlatformDispatcher.onError` with the raw object); `LogCrashReporter.recordError` stores `error.toString()` and `debugPrint`s it.
- Evidence: the new `safe_report.dart` (`reportCaught`, `SanitizedError`) is sound but is used only by screens and controllers for errors they catch. Uncaught errors still bypass it. `FlutterError` text includes widget descriptions that can carry displayed strings; `PostgrestException.toString()` includes `message`, `details`, `hint` and PostgREST echoes bad input (for example `invalid input syntax for type date: "<dob>"`). Today every Supabase call in `supabase_backend.dart` is wrapped by `mapSupabaseError`, so the real exposure is small; it becomes real the day Crashlytics (D20) is wired, because the vendor hook would be installed on these same raw paths.
- Fix: sanitise inside `installCrashHandlers` itself (send `runtimeType`, `ApiError` code, stack; never `toString()` of unknown objects), keep `reportCaught` as the rule for everything else, and add a test that throws a `PostgrestException(message: 'invalid input syntax ... "1990-01-01"')`, a `FormatException('+919999900041')` and a widget error with a Text of a phone, and asserts none of the digits reach the reporter. In `LogCrashReporter` use `if (kDebugMode) debugPrint(...)`: `debugPrint` also prints in release builds to logcat. With Crashlytics: no custom keys with user data, user id = the pseudonymous uuid at most, collection off until consent.

**F-04 Release build can be pointed at plain http; the default URL is http. (Now)**
- Where: `mobile/lib/core/env.dart` `supabaseUrl` default `http://10.0.2.2:54321`; `main.dart` accepts any URL.
- Cleartext: `usesCleartextTraffic="true"` exists ONLY in `android/app/src/debug/AndroidManifest.xml`. The main and profile manifests do not set it, and targetSdk is 36 (default false). The merged DEBUG manifest has it; there is no release merged manifest on disk. By Gradle source-set rules the release variant does not include the debug overlay, so a release APK refuses http (fails closed). Not yet proven on an artifact: add a CI step that builds release and greps the merged manifest (see section 6).
- Risk: a release built without `--dart-define=SUPABASE_URL` silently targets 10.0.2.2 (fails closed because of cleartext policy, but is a footgun); a mistaken `http://` hosted URL would only fail, not leak. A debug build with a LAN IP sends OTPs and tokens in clear on the local network.
- Fix: in `main.dart` `if (kReleaseMode && !Env.supabaseUrl.startsWith('https://')) show ConfigErrorApp`. Remove the default URL from release (`defaultValue` only when `kDebugMode`).

**F-05 No FLAG_SECURE: PII appears in screenshots and the recents list. (Now)**
- Where: `MainActivity.kt` is a plain `FlutterActivity`; no secure-window plugin.
- Evidence: `dumpsys window` for the app window shows no `SECURE` flag.
- Exposure: Recents thumbnails, screen recording, assistant screen capture and shoulder-surfers see the full phone on the OTP screen (`l.otpSentTo(phone)`), DOB entry, the household address field and the map pin; slice 4 adds the counterparty phone (contact reveal).
- Fix: set `window.setFlags(FLAG_SECURE)` in `MainActivity.onCreate` for the pilot (simplest, native Kotlin only, no package), or toggle through a MethodChannel only on phone, code, DOB, address, pin and contact screens. iOS later: blur view in `applicationWillResignActive`.

**F-06 Map tiles leak IP and viewed area to a third party; tiles are cached on the phone. (Pilot)**
- Where: `mobile/lib/features/map/pin_picker_screen.dart` (`TileLayer`, zoom 8 to 18, start 15), `env.dart` `mapTileUrl` default `https://tile.openstreetmap.org/{z}/{x}/{y}.png`.
- Exposure: the tile server sees the phone IP and the exact tiles requested. At zoom 18 a tile is about 150 m wide at this latitude, so a household owner placing a pin reveals their home to roughly 150 m together with the IP. The user-agent is the fixed package id (`flutter_map (com.findmywork.find_my_work)`), so requests are attributable to this app. OSM policy allows development use only. On the emulator `cache/fm_cache` already holds 17 tile files (the flutter_map built-in cache = a local history of areas viewed; the cache dir is excluded from Auto Backup, so this is a device-local issue only).
- Fix: before the pilot use a paid or self-hosted tile source with a no-logging contract (processor outside India: privacy notice); clamp `maxZoom` to 16 for a household pin; delete `fm_cache` on logout; consider not sending the user-agent app id (use a generic string). Tile requests carry no account identifier or token (sound).

**F-07 The audit guard is a tripwire, not a content filter. (Pilot)**
- Where: `app_private.audit_details_ok` (0100, replaced in 0600), CHECK `audit_details_codes_only`.
- Evidence (live probes): refused: `98765 43210`, `+91-98765-43210`, `9876543210`, number `9876543210`. Accepted: `98765/43210`, `98765_43210`, `98765,43210`, Arabic-Indic digits, `Anu Kumar`, `anu@example.com`, `12 Temple Road Kottayam`.
- Impact: the claim "details are codes and ids only" is enforced only for plain digit runs. No code path writes free text today (only ids, tier, reason codes), so this is defence in depth.
- Fix: make it an allow-list of keys per `action` (as C9 does for notifications) and restrict values to ids, small integers and enum codes; add the separators `/ _ ,` and the digit mapping used by `screen_text`.

**F-08 Sessions never expire and logout can leave the server session alive. (Pilot)**
- Where: `supabase/config.toml` (`[auth.sessions]` timebox and inactivity_timeout are commented out; `jwt_expiry` 1800 with rotation on); `supabase_backend.dart` `signOut` swallows a failed server call.
- Exposure: a stolen, backed-up (F-01) or lost-phone refresh token works until revoked; an offline logout only clears local storage.
- Fix: set `[auth.sessions] inactivity_timeout` (for example 30 days) and a timebox in the hosted project; on `signOut` failure keep a retry flag and revoke on next start; offer "sign out everywhere" in Me (scope `global`) before the pilot.

**F-09 Exact pins of home-based businesses are released by moderator action, with no home check. (Pilot)**
- Where: `app_private.may_expose_exact`, `refresh_employer_exposure`, `post_job` (exact only when `site_kind = business_premises`, non-household type, and verified or first job released).
- Evidence: D22 C10 verified: before release the profile and jobs show the per-place approximate centre (backfill 0400 converted old rows; live test below). After release, `business_type` and `site_kind` remain self-declared.
- Exposure: a home-based caterer, farm or workshop that declares `business_premises` has its exact home pin shown to every onboarded user who can see an open job.
- Fix: add "is this a private home?" to the moderator checklist and the verify-in-person flow; store the answer (`employer_trust.premises_checked`) and require it in `may_expose_exact`; owners can always choose approximate.

**F-10 Raw cast and constraint errors still echo input (post_job). (Now, before the slice 2 post screen)**
- Where: `public.post_job` casts `(p_job ->> 'start_at')::timestamptz`, `lat`, `lng`, `pay_*`, `site_kind` before validating.
- Exposure: PostgREST returns `message`/`details` with the offending value and the DB log keeps it (`log_min_error_statement=error`). Values are the caller's own, so cross-user leakage is not possible, but they reach logs and, if the app ever shows `e.message`, the UI. The app is safe today (`errorMessage` shows fixed copy; `ApiError` keeps code and hint only).
- Fix: validate with regex or `try cast` helper and raise `INVALID_PAYLOAD` with a field hint; add a pgTAP test that no error message contains the submitted value.

### Low

**F-11 Keyboard learning on the address and DOB fields. (Now)** `FmwTextField(plainText: true)` (autocorrect and suggestions off) is used only for the display name and business name (`seeker_form.dart:159`, `employer_form.dart:182`). The employer address field (`employer_form.dart:213`), the DOB boxes (`dob_screen.dart:319`, raw `TextField`) and the phone field do not set `enableSuggestions: false`, `autocorrect: false`, `enableIMEPersonalizedLearning: false`. Gboard can learn a home address. Fix: set all three on address, DOB, phone and the OTP driver field.

**F-12 Free text in job titles and descriptions can name a home. (Now, post screen)** Screening catches phones and links, not house names or street addresses; a household job description is shown to every onboarded user. Fix: UX copy ("do not write the address or your name"), a screening rule for `house no`, `near`, `opposite`, plus pin approximate always for households (already).

**F-13 `get_contact` returns the phone twice (`phone_e164` and `whatsapp_url`). (Slice 4)** Return the number only; the app builds the `wa.me` URL when the user taps; never log or copy it; mark the contact screen secure (F-05).

**F-14 `debugPrint` of crash records in release builds. (Now)** See F-03: wrap in `kDebugMode`. Logcat check (emulator, debug build, one full sign-up session): only `supabase.auth: INFO: Signing out user` came from the app; no phone, token or name from the app. The only digits in logcat were `adbd ... input text <digits>`, produced by the test automation itself, not by the app.

**F-15 Tooling guards. (Pilot)** `tests/concurrency/lib.js` takes `PGHOST` from the environment, connects as `supabase_admin` with the default password and has no non-local refusal (it writes and purges fake users); `scripts/local/db_dump.ps1` has no guard that the target is local and dumps `auth.refresh_tokens`, `auth.sessions` and `auth.audit_log_entries` in clear (today only fake data); an interrupted `dev_up.ps1` leaves `supabase/config.toml.committed` (not gitignored). Fix: refuse unless host is 127.0.0.1 and `app_config.runtime.env = local`; exclude auth token tables from dumps; gitignore the `.committed` file.

**F-16 Not PII but noted:** release build is signed with the debug key (`build.gradle.kts`); fix before any store or tester build. The androidx `ProfileInstallReceiver` is exported (standard library component, guarded by the DUMP permission).

**F-17 Client-side OTP lockout is in memory only.** `LoginFlow.wrongTries` and `lockedUntil` reset on app restart; the real brute-force defence is GoTrue's attempt limit (H-06, launch gate on hosted). Do not describe the client lock as a control.

### Info

- **F-18** All 22 commits carry a personal gmail address as author and committer. The repo is private (`gh`: PRIVATE). Use the GitHub noreply address before it is ever made public.
- **F-19 (accepted, D22)** `profile_private.date_of_birth` is kept (C1 not approved). `employer_private.location` and the household pin remain exact; `place_centres.exact` now holds the snapped cell point (about 27 m grid), which is still the home to within about 20 m: C3 reduces precision only slightly. Treat both as location PII for retention, dump handling and `purge_user`. The address text is sealed (C16); the points are not.
- **F-20** Seed and test phones (91999990xxxx, 9199998xxxxx in the harness) are fictional but number-shaped and could belong to real subscribers; local test OTP means no SMS is ever sent. `98765 43210` is the usual placeholder in screening tests.
- **F-21** `Supabase.initialize` debug logger prints INFO and above in debug builds only (`kDebugMode`); observed content is harmless. No `debug:` override is set; keep it that way.

## 3. Fix now (before slice 2) versus before a real pilot

| Fix now (small) | Before a real pilot |
|---|---|
| F-01 backup rules (manifest + one xml file) | F-02 log retention, masking, auth tables in retention/purge |
| F-03 sanitise global crash handlers + test (and F-14) | F-06 tile provider, zoom cap, cache clear |
| F-04 https-only in release | F-07 audit allow-list |
| F-05 FLAG_SECURE | F-08 session timebox, global sign-out |
| F-10 validate before cast in `post_job` | F-09 moderator home check |
| F-11 keyboard flags | F-15 tooling guards, F-16 signing, F-17 launch gate H-06 |
| F-12 post-screen copy and screening rule | F-13 at slice 4; F-19 purge_user + key management (D21) |

## 4. D22 C-items: are they effective? (checked on the live database)

- C16 seal/unseal: `seal_key` reads Vault secret `address_seal_key` and raises `SEAL_KEY_MISSING` (fails closed, never NULL or plaintext); `seal`, `unseal`, `seal_key` are revoked from public, anon, authenticated. All 21 `employer_private.address_text_enc` rows start with the PGP header (`c30d`); the plaintext columns are dropped. Key id column exists for rotation (no re-seal function yet). Operational note: migration 0100 creates the local key only when plaintext addresses exist; the seed creates it, so a fresh reset works. On a hosted project the secret must exist BEFORE the first employer onboarding, otherwise `complete_onboarding`/`setup_space`/`post_job` fail with PT500 (safe but an outage). The key sits in the same database as the data (Vault root key is outside the dump): this protects dumps, not a DB administrator (D21 defers real key management).
- C10 display label: `nearby_jobs` returns `display_label` in column `employer_name`; `business_name` is no longer SELECTable (live: `permission denied`), `get_me` returns both to the owner, `get_job_location` returns the real name to an accepted worker only (D22). No other feed shape exists yet; `get_job`, `my_applications`, `list_applicants` (spec-only) must read `display_label`.
- C11: with the seeded onboarded seeker `employer_profiles` shows 1 row (the one with an open job), `jobs` 4; a user with no profile sees 0 employers, 0 jobs, 0 `nearby_jobs` rows. Employer lists are not browsable.
- C2/C5/C7/C9/C12/C13/C14: columns dropped (`approx_location`, `bio`, `cancel_reason`, `saved_searches`, `push_error`); grants no longer list them; `ci_gate_violations()` returns 0 rows; payload key allow-list in `enqueue_notification` rejects unknown keys.
- C6 audit guard: works for digit runs, partial for other shapes (F-07). Partitions and the append-only triggers are present.

## 5. Checked and found sound

- Column grants equal the intent (live query): no write privilege; `reputation`, `ratings` unreadable; `profile_private`, `employer_private`, `job_private`, `place_centres`, `contact_reveals`, `audit_log`, `identity_flags`, `device_tokens` unreadable; anon has no table or function privilege.
- `get_me`, `complete_onboarding`, `setup_space`, `update_profile`, `accept_terms` return flags and codes only: no DOB, phone, coordinates (also asserted in `tests/api/identity.test.js`). Error codes for foreign ids are uniform (NOT_FOUND, NOT_ACCEPTED); no existence oracle found. Sign-up by OTP does not reveal whether a phone already has an account.
- Notification payloads: ids, counts, codes, amounts only, now enforced by allow-list. `audit_log.details`: codes and ids in all current call sites.
- App error handling: `mapSupabaseError` reduces every Supabase error to an `ApiError` with code and hint; screens show fixed copy; no server message is displayed; `reportCaught` reduces unknown errors to the type name.
- App storage: no use of SharedPreferences, clipboard, files or `Clipboard` by app code (grep); the DOB, phone and chosen mode live only in Riverpod memory and are cleared on logout (`_endLogin`). The OTP field exposes only a digit count to accessibility (`otpSemantics`), disables selection, uses `oneTimeCode` autofill; the app never reads or writes the clipboard.
- Android surface (merged debug manifest and sources): one exported activity (MainActivity launcher), no custom intent filters, no deep links, no content providers exported, one permission (INTERNET), no network security config that trusts user CAs (default for targetSdk 36 is system CAs only). `app_links` (a transitive plugin) adds no intent filter. External apps can only start the launcher activity; router redirects enforce the session.
- Secrets and history (22 commits, all files): no JWT, `sb_` key, private key, token, password or real phone number found; no `.env`, key, keystore, dump, `google-services` or APK ever tracked; `backups/` and `local.properties` are gitignored; only local defaults appear (`postgres:postgres@127.0.0.1`, the `local-only-*` peppers and seal key in `seed_local.sql`, marked for gate 8). The publishable key has no default and is passed by `--dart-define`; the local default Supabase keys are public defaults.
- Backups: `backups/` holds two plain pg_dump files of the whole local DB (auth.users with fake phones, `profile_private` DOB, `employer_private`, `job_private`, `place_centres`, `identity_flags`, auth tokens and sessions, Vault schema, cron). Contents are seed and test data only (all auth.users phones are in the fake range, no emails, fake names). Desktop is not OneDrive-redirected. The dumps are not encrypted.
- Seeds and fixtures: fake names, fake phones, DOB 1995-01-01, local peppers; guarded by `app.env`, the psql confirmation variable and gate 8.
- CI (`.github/workflows/ci.yml`): no secrets, no hosted commands (forbid scan), actions pinned to SHAs, `contents: read`; logs show local container output on failure (fake data); `npx supabase start` prints the local default keys (public defaults). `tests/api` prints response bodies only when a check fails and refuses non-local URLs; the concurrency harness prints counts.
- Auth logging locally: DB logs contain no phone; `log_statement=none`, `log_parameter_max_length_on_error=0`, `pgaudit.log=none`.
- Cleartext is debug-only by source (F-04), and `networkSecurityConfig` is absent.

## 6. Dependencies pulled by supabase_flutter (115 entries in pubspec.lock, about 73 of them pulled in by the package; direct: go_router, flutter_riverpod, intl, lucide_icons_flutter, supabase_flutter, flutter_map, latlong2)

Notable transitive packages and purpose (from names and package sources, not code-audited):
- `supabase`, `gotrue` (auth, JWT parsing with `dart_jsonwebtoken`, `pointycastle`, `crypto`), `postgrest`, `storage_client`, `functions_client`, `realtime_client` (+ `web_socket_channel`): the Supabase client modules. Realtime is not used by the app yet; it opens a websocket only when subscribed.
- `shared_preferences` (+ android, foundation, linux, windows, web): where the session is stored (F-01).
- `app_links`: deep-link plumbing for OAuth redirects; no intent filter is declared, so inert.
- `url_launcher`: used by supabase for OAuth flows; will also be the app's route to `tel:`/WhatsApp (slice 4).
- `path_provider`: cache and files location (also used by flutter_map tile cache).
- `http`, `http_parser`, `web`, `mime`, `uuid`, `logging`, `jni`, `jni_flutter`, `objective_c` (FFI for newer plugins), `passkeys_platform_interface` (interface only; no passkey plugin installed), `yet_another_json_isolate`.
- flutter_map side: `proj4dart`, `mgrs_dart`, `wkt_parser`, `dart_earcut`, `dart_polylabel2`, `simple_sparse_list`, `latlong2` (geo maths, no network).
- No analytics, advertising, crash or push SDK is present yet. Adding Firebase (D20) is the next third-party data processor; each new package needs approval.
Recommendation: add `flutter pub deps --no-dev` and `dart pub outdated` to CI, and review `pubspec.lock` in PRs.

## 7. Suggested verification steps (small)

1. CI step: `flutter build apk --release --dart-define=SUPABASE_URL=https://example.invalid --dart-define=SUPABASE_PUBLISHABLE_KEY=x`, then assert the merged release manifest has no `usesCleartextTraffic="true"` and `allowBackup="false"` (apkanalyzer manifest print).
2. pgTAP: no error message of a failing `post_job`/`complete_onboarding` call contains the submitted value (F-10); audit guard probes (F-07).
3. Flutter test: crash handlers never forward raw `toString()` (F-03).
4. Device check after F-01: `adb shell bmgr backupnow com.findmywork.find_my_work` then confirm the sharedpref domain is absent in the transport (or `dumpsys package` no `ALLOW_BACKUP`).
