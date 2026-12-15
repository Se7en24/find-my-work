# Commands cheat sheet (Windows PowerShell, project root `C:\Users\LENOVO\Desktop\app`)

Open a terminal and start in the project root:

    cd C:\Users\LENOVO\Desktop\app

## Quick start: what to open and where
| What you want | Command (from the project root) | Then open |
|---|---|---|
| 1. Start the database (always first) | `.scriptslocaldev_up.ps1` | |
| 2. Admin website (browser) | `.scriptslocaladmin_web.ps1` | http://127.0.0.1:5173 |
| 3. Phone app (emulator) | `flutter emulators --launch Pixel_8`, then `.scriptslocalun_app.ps1` | the Pixel 8 window |
| 4. Database tables (Studio) | nothing extra | http://127.0.0.1:54323 |

The phone app has **no browser version**: it is Android (iPhone later). The only browser pages are the admin website and Studio.
Everything here runs on this computer only; nothing is hosted on the internet.

### Signing in to the admin website
    node scriptslocalcreate_admin_user.js          # creates admin@local.test and prints its password (do this after every database reset)
    node scriptslocalcreate_admin_user.js --code   # prints the current 6 digit code
Enter the email and password on the site, then the code. It asks for a new code before sensitive actions if the last one is over 5 minutes old.

### Signing in to the phone app (test numbers, code 123456)
`+919999900011` to `16` are seeded users; `41` to `45` are free for trying sign-up.

## 0. Every time after a PC restart
Docker Desktop must be running before anything database-related. Start it from the Start menu, wait for "Engine running", or:

    Start-Process "$env:LOCALAPPDATA\Programs\DockerDesktop\Docker Desktop.exe"

If PowerShell blocks a `.ps1` script, run it like this instead (example):

    powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\local\dev_up.ps1

## 1. The database (Supabase in Docker)
| What | Command |
|---|---|
| Start the local stack (with the test OTP 123456) | `.\scripts\local\dev_up.ps1` |
| Reset the database, re-apply migrations, load seed, run safety gates | `.\scripts\local\db_reset_local.ps1` |
| Run all database test suites | `npx supabase test db` |
| Run the API tests | `npm run test:api` |
| Run the concurrency tests (about 75 s; keep workers at 60 or fewer) | `npm run test:concurrency` |
| Quick concurrency run | `npm run test:concurrency:quick` |
| Pretend FCM server by hand (the API test starts its own in docker) | `node scripts/local/fake_fcm.js --port 9099` |
| Serve the push function by hand (env file in `supabase/.temp`, never committed) | `npx supabase functions serve push-dispatcher --env-file supabase/.temp/push_fn.env` |
| Back up the local database | `.\scripts\local\db_dump.ps1` |
| Prove a backup restores (scratch DB, compares row counts) | `.\scripts\local\db_restore_test.ps1` |
| Stop the stack (data is kept) | `npx supabase stop` |
| Studio (browse tables) | open http://127.0.0.1:54323 |
| Test login phones | +919999900011 etc., code `123456` (local only) |

## 2. The app (Flutter, in the `mobile` folder)
    cd mobile

| What | Command |
|---|---|
| Install packages | `flutter pub get` |
| Check code quality | `flutter analyze` |
| Run all tests | `flutter test` |
| Start the Pixel 8 emulator | `flutter emulators --launch Pixel_8` |
| List running devices | `flutter devices` |
| Run the app on the emulator | from the project root: `.scriptslocalun_app.ps1` (add `-Screenshots` to allow screenshots) |
| While it runs: hot reload / restart / quit | press `r` / `R` / `q` |
| Rebuild strings after editing `lib/l10n/app_en.arb` | `flutter gen-l10n` |
| Build a debug APK | `flutter build apk --debug` |

## 2b. Admin website tests (in the `admin-web` folder)
| What | Command |
|---|---|
| Type check | `npm run typecheck` |
| Unit tests | `npm test` |
| Build | `npm run build` |
| Browser tests (about 12 minutes, needs the database running) | `npm run test:e2e` |

## 3. Safety checks and git
| What | Command |
|---|---|
| Config safety check (gate 8) | `python scripts\ci\gate8.py` |
| No hosted-project commands / unpinned actions | `python scripts\ci\forbid_hosted_commands.py` |
| See what changed | `git status` |
| Push the work branch (GitHub CI runs only on `main` or a pull request) | `git push origin docs/slice2-admin-site-plans` |
| See CI results | `gh run list --repo Se7en24/find-my-work --limit 3` |

## 4. Emulator troubleshooting (seen on 2026-11-22)
| Problem | Cause | Fix |
|---|---|---|
| `flutter emulators --launch Pixel_8` says "exited with code 1 during startup" | Pixel_8 is already running (Android will not start the same virtual phone twice) | Check with `adb devices` (or `%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe devices`). If `emulator-5554` is listed, it is already running. |
| Emulator is running but there is no pop-up window | It was started by Android Studio in embedded mode (`-qt-hide-window`), so the phone lives inside Android Studio's "Running Devices" panel | Either look in that panel, or stop it (`adb -s emulator-5554 emu kill`) and start a normal window: `& "$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe" -avd Pixel_8`. To stop Studio doing it: Settings > Tools > Emulator > untick "Launch in the Running Devices tool window". |
| Emulator window is black, or the app shows a black screen, after restarting it | A saved quick-boot snapshot from a differently launched emulator was restored with a mismatched graphics state | Cold boot with no snapshot: `& "$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe" -avd Pixel_8 -no-snapshot-load`. Then `flutter run -d emulator-5554`. |
| Many `Fatal signal 6 ... android.hardwar` lines in the phone log | Harmless noise in this Android image (they also appear on a clean boot) | Ignore. |

Notes: the local stack listens on all network interfaces and Studio has no password, so do not run it on public Wi-Fi without a firewall. Never run `supabase config push`, `db push`, `link` or `--linked` (CI blocks them).
