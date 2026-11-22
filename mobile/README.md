# Find My Work (mobile)

Flutter app shell for Find My Work (FMW). Mock data only, no network. Android first.

## Run

```
flutter pub get
flutter run -d emulator-5554      # or: flutter run -d <id from `flutter devices`>
```

Start the Pixel_8 emulator first with `flutter emulators --launch Pixel_8`.
The debug component gallery is under Me > "Component gallery (debug)".

## Test and check

```
flutter analyze
flutter test
```

Tests cover shell navigation and mode switch, 2.0x text scale (no overflow),
token drift against `../docs/design_tokens.json` and contrast ratios, the
bundled variable font (wght axis, tabular figures), components, and a scan that
fails on hard-coded user-visible strings in `lib/features` and `lib/widgets`.

## Strings (l10n)

English only, ARB based. Edit `lib/l10n/app_en.arb`, then:

```
flutter gen-l10n
```

To add a string: add a key to `app_en.arb` (with `@key` placeholders metadata if it
takes arguments), run `flutter gen-l10n`, and use `AppLocalizations.of(context).yourKey`
(usually `final l = AppLocalizations.of(context);`). Never write a literal in a widget;
`test/no_hardcoded_strings_test.dart` fails if you do, and also fails on unused keys.
The app name comes from `lib/core/app_config.dart` (one token).

## Structure

```
lib/
  app/       app widget, router (go_router, two tab shells), Riverpod providers
  core/      tokens, typography, theme (ThemeData + FmwMode extension), icons, format
  data/      models and mock data (data, not UI chrome; replaced in slice 2)
  features/  shell, seeker, employer, me, gallery (debug)
  widgets/   design-system components (button, chip, job card, status pill, ...)
  l10n/      ARB and generated localizations
```

Design source of truth: `../docs/DESIGN_SYSTEM.md` and `../docs/design_tokens.json`.
Colours in `lib/core/tokens.dart` are hand-mapped; `test/tokens_test.dart` guards drift.
