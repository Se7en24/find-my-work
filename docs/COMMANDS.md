# Commands cheat sheet (Windows PowerShell, project root `C:\Users\LENOVO\Desktop\app`)

Open a terminal and start in the project root:

    cd C:\Users\LENOVO\Desktop\app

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
| Run the 11 database test suites (1,018 tests) | `npx supabase test db` |
| Run the concurrency tests (about 75 s; keep workers at 60 or fewer) | `npm run test:concurrency` |
| Quick concurrency run | `npm run test:concurrency:quick` |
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
| Run all 115 tests | `flutter test` |
| Start the Pixel 8 emulator | `flutter emulators --launch Pixel_8` |
| List running devices | `flutter devices` |
| Run the app on the emulator | `flutter run -d emulator-5554` |
| While it runs: hot reload / restart / quit | press `r` / `R` / `q` |
| Rebuild strings after editing `lib/l10n/app_en.arb` | `flutter gen-l10n` |
| Build a debug APK | `flutter build apk --debug` |

## 3. Safety checks and git
| What | Command |
|---|---|
| Config safety check (gate 8) | `python scripts\ci\gate8.py` |
| No hosted-project commands / unpinned actions | `python scripts\ci\forbid_hosted_commands.py` |
| See what changed | `git status` |
| Push to the private repo (runs GitHub CI) | `git push origin main` |
| See CI results | `gh run list --repo Se7en24/find-my-work --limit 3` |

Notes: the local stack listens on all network interfaces and Studio has no password, so do not run it on public Wi-Fi without a firewall. Never run `supabase config push`, `db push`, `link` or `--linked` (CI blocks them).
