# Handoff: PII AppSec review (COMPLETE)

Final doc: docs/PII_SECURITY_NOTES.md (written 2026-11-23 against git main 3a4cd59, clean tree). All earlier TODOs are filled.
Result: 2 High (F-01 Android backup of the saved session, F-02 phone numbers in auth logs and audit rows), 8 Medium, 7 Low, 4 Info. Section 3 of the doc splits "fix now (before slice 2)" from "before a real pilot".

Fix-now list for the next builder: F-01 manifest backup rules, F-03 sanitise `installCrashHandlers` (+ test, kDebugMode around debugPrint), F-04 https-only release URL, F-05 FLAG_SECURE, F-10 validate before cast in `post_job`, F-11 keyboard flags on address/DOB/phone, F-12 post-screen copy and screening rule.
D22 C-items were verified effective on the live DB (seal, display_label, employer policies, grants); the audit guard is only a tripwire (F-07).
No release APK exists, so the release-manifest statements rest on source sets; the doc lists a CI step to prove them.
Nothing was changed outside the two docs; nothing committed.
