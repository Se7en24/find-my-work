# Deferred: Malayalam support (Find My Work)

Status: DEFERRED by decision D5 (2026-11-21). Nothing in this file is in scope for the pilot. No Malayalam design, build or testing now. This file keeps the material that was removed from UX_FLOWS.md v0.1 so it can be restored when Malayalam is scheduled.

## What stays in the pilot (cheap, keeps the door open)
- All user-facing strings live in ARB files (`app_en.arb`) via `flutter_localizations` / `intl`. No hard-coded text, no concatenated fragments, ICU placeholders and plurals.
- Layouts are flexible (no fixed-height text containers, buttons and chips can wrap to two lines). This is also good for large system font sizes.
- `profiles.locale` is constrained to `'en'` (ARCHITECTURE). Lifting this is a migration, not a redesign.
- Open item outside the app UI: SECURITY_REVIEW M-14 says the privacy notice and consent request may need to be offered in Malayalam as well (DPDP, confirm with counsel). That is a static document, not app UI, and may be needed before a real pilot. Record the language shown in `consents.app_locale`.
- Screening rules for scam text must still cover Malayalam script and Manglish (REALITY_CHECK B-11), even though the UI is English.

## Removed from UX_FLOWS v0.1, to restore later

### D-1 Language pick screen (was S01)
Splash screen with two large buttons, shown in both scripts ("മലയാളം", "English"), as the very first screen. Choice remembered. Changeable later in Me > Language. Device language is only an initial hint; always ask. The language switch applies instantly without restart and persists. Add `Me > Language` and a language row in Settings (was S11). Recommended default when restored: always ask on first launch, Malayalam first, English second.

### D-2 Reading level and copy rules (was section 4.2)
- Plain, conversational Malayalam at about grade 5 to 6 reading level; short sentences; spoken register over literary register.
- Allow common English loanwords written in either script ("OTP", "Apply"), decided by native-speaker review.
- Western digits (0-9) in both languages; time in 12-hour format (optional ml day-part words); dates as "Sat 23 Nov".
- Every string reviewed by a native Malayalam speaker; no machine translation shipped.
- Every copy key must exist in both ml and en.

### D-3 Text expansion and layout (was section 5.1)
- Malayalam strings are commonly 30 to 60% longer than English and taller (stacked conjuncts, vowel signs above and below). No fixed-height text containers; no single-line truncation of titles or buttons without full text on tap; buttons and chips wrap to two lines and grow.
- Line height: Malayalam body 1.6 to 1.7 times font size, headings 1.4 or more; English 1.4. Use a locale-aware `height` in Flutter `TextStyle` (theme extension), never one global value. No letter-spacing changes for Malayalam (breaks conjunct shaping).
- Tab labels: max 2 lines, 12 sp minimum; test the longest translations.
- Test with pseudo-localisation (strings elongated by 50% plus accents) and with real Malayalam in golden tests.
- Dates, times, currency via `intl` with `ml_IN`; keep Western digits.
- Icons that imply direction or text must be localisable. No text baked into images.

### D-4 Fonts (was section 5.2)
- Bundle a Malayalam font with full conjunct (chillu, ligature) support and good low-resolution rendering; recommended Noto Sans Malayalam (400/500/700 static subset). Do not rely on device fallback: low-end Android often shows broken glyphs or tofu.
- Latin: Noto Sans or Inter, same x-height feel; fallback chain Latin then Malayalam so mixed strings render properly.
- Subset (Malayalam block, Basic Latin, punctuation, digits); under 600 KB per weight; at most three weights; no italics for Malayalam; no light weights.
- Verify on low-end Android 8 to 14 and iOS before release.

### D-5 Screen reader language (from section 5.4)
- Set the language tag per text span (ml vs en) so TTS picks the right voice; test with Google TTS Malayalam.
- Job card spoken summaries are generated in the active language.

### D-6 Voice dictation
- Native keyboard dictation supports Malayalam for free-text fields. Re-evaluate the mic button on the job description when Malayalam ships.

### D-7 Testing and review gates removed from the Definition of Done
- Native Malayalam review of all strings.
- Malayalam golden tests and script-length checks.
- Screenshots in both languages for the store listing; English plus Malayalam summary on the launch checklist.

### D-8 Original open question 2
App language default at first launch: always ask on the first screen. Do not auto-pick from device language.

## Restore checklist (when scheduled)
1. Founder decision to lift D5; decide which screens ship first.
2. Add `app_ml.arb`, native-speaker copy pass, font bundle and size budget check.
3. Re-add the language pick screen and Settings row; allow `profiles.locale in ('en','ml')`.
4. Notification text templates server-side per locale.
5. Golden tests at 1.0x, 1.3x and 2.0x font scale in both languages; TalkBack check with Malayalam TTS.
