# Release signing and the release build (for the founder)

Every Android app that real people install must be signed with one private key. Whoever holds that key is the only one who can ever send an update. **If you lose the key you cannot update the app for the people who already installed it.** If someone else gets the key they can publish a fake update. So: create it once, back it up, never put it in git.

The build scripts never create a key and never use the debug key for a release.

## 1. Create the key (once, on your own computer)

You need Java (it comes with Android Studio). Open PowerShell and choose a folder that is **not** inside the project, for example `C:\Users\<you>\fmw-keys`.

```
mkdir C:\Users\<you>\fmw-keys
keytool -genkeypair -v -keystore C:\Users\<you>\fmw-keys\fmw-release.jks -alias fmw -keyalg RSA -keysize 2048 -validity 10000
```

`keytool` asks for a password (the store password), your name and organisation, and a second password (the key password; you may press Enter to reuse the first). Choose a long password and put it in your password manager now.

## 2. Back it up (do this before anything else)

1. Copy `fmw-release.jks` to at least two other places that are not this computer, for example a USB stick kept at home and an encrypted cloud folder.
2. Store both passwords and the alias (`fmw`) in your password manager, with a note saying what they are for.
3. Check the copy opens: `keytool -list -keystore <path to the copy>` and enter the password.

Do not email the key file, do not put it in the project folder, do not paste the passwords in chat.

## 3. Tell the build where the key is

Create the file `mobile\android\key.properties` (git ignores it) with these four lines, using your own values:

```
storeFile=C:\\Users\\<you>\\fmw-keys\\fmw-release.jks
storePassword=<store password>
keyAlias=fmw
keyPassword=<key password>
```

(Write the path with double backslashes, or use forward slashes.) The release script refuses to run if this file is missing, if the key file is missing, or if the key file is inside the project folder.

## 4. Build a release

1. Put the real text into the Terms and the Privacy notice (`mobile/lib/l10n/app_en.arb`, keys `legalTermsText` and `legalPrivacyText`) and set `legalTextStatus` to `final`. Until then the release script stops at step 1 on purpose.
2. In the checks, the help line numbers must be verified in the database (`safety_help.verified = true`), or the app shows no help line.
3. In PowerShell:

```
$env:FMW_SUPABASE_URL = 'https://<your-project>.supabase.co'
$env:FMW_SUPABASE_PUBLISHABLE_KEY = '<publishable key>'
powershell -File scripts\release\build_release.ps1
```

The script runs, in order: the legal-text check, the key check, `flutter analyze` and `flutter test`, the release build (it stops if the key is missing), the manifest check, and a check that the finished APK is not signed with the debug key. At the end it prints the APK path and its SHA-256. Hand out only an APK made this way.

## What runs automatically in CI (no key needed)

- Every push and pull request: the legal check's self-test, and a release build with the manifest check. While the legal text is still a draft the legal check only prints a warning.
- When a version tag (`v...`) is pushed, or the workflow is started by hand with "release checks": the legal check is strict and fails while the text is a draft.
- CI never signs anything and holds no key.

## Google Play note

When you publish on Google Play you can let Google hold the app signing key (Play App Signing) and keep only an upload key yourself. That is safer if you ever lose the key. The steps above still apply to the key you keep.
