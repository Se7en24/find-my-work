# Design System: Find My Work (FMW)

Version 0.1 | 2026-11-22 | Owner: UI Designer | Readers: Flutter engineers, UI Finish-Gate Reviewer, founder
Sources: DECISIONS.md (D16, D18), BRAND.md (everything except its palette, superseded by D18), UX_FLOWS.md (sections 2, 4, 5, 10, 11), brand/mark_d2.svg.
Machine-readable twin: `docs/design_tokens.json` (generate ThemeData from it; never copy hex values by hand).
Motion and delight: `docs/WHIMSY.md` (written in parallel by the Whimsy Injector). This file sets the motion budget and rules only; it does not define celebration or character moments.

Scope: Android first (API 26+), light theme only, English only, low-end hardware, slow data. Pilot colours are tokens so a dark set can be added later (section 8).

---

## 0. The idea in one paragraph

**Graphite ink on warm paper. Lime marks "you are here". Rupees, times and places are the largest things on screen.** Structure comes from type size, weight, 1.5 dp borders and the ticket shape, not from shadows, gradients or coloured cards. Seeker mode marks state with signal lime; employer mode swaps the marker to employer blue. Everything else (graphite, paper, card, muted, hairline, sage) is shared, so the app is one product in two modes.

Hard rules inherited from D18, stated once:
1. Lime (`#C9F23F`) is a fill or a label-on-graphite colour. It is never text and never a border on paper or card (1.2:1).
2. Graphite is for text and the main button. It is not a page background (dark mode deferred).
3. No gradients. No pure black text, no pure white page.
4. Colour never carries status alone: icon + word + shape.

---

## 1. Tokens: colour

### 1.1 Core palette (D18, unchanged)

| Token | Hex | Role |
|---|---|---|
| `ink` | `#1B1F24` | Text, icons, graphite surfaces, seeker main button fill |
| `paper` | `#F6F7F2` | App background |
| `card` | `#FFFFFF` | Cards, sheets, dialogs, inputs |
| `lime` | `#C9F23F` | Seeker accent fill; label on graphite |
| `limeTint` | `#EAF6BF` | Seeker soft ground |
| `limeDeep` | `#3E5400` | Seeker text/icon on `limeTint`, `paper`, `card` |
| `blue` | `#2459D6` | Employer accent; white label on it |
| `blueTint` | `#E3EBFC` | Employer soft ground |
| `muted` | `#586069` | Captions, hints, meta |
| `hairline` | `#DDE1D6` | Decorative dividers and card outlines only |
| `sage` | `#ECF0E4` | Neutral chip, settings groups, skeleton ground |

### 1.2 Added tokens (D18 left these undefined)

| Token | Hex | Why it exists |
|---|---|---|
| `ink2` | `#3D454E` | Secondary body text (9.0:1 on paper). `muted` is too light for deadlines and amounts |
| `edge` | `#7A828A` | **Control boundary.** `hairline` is 1.2:1 and cannot outline an input. `edge` gives 3.4:1 or more on paper, card and sage |
| `inkPressed` | `#2E353D` | Pressed graphite button |
| `limePressed` | `#B9DB2C` | Pressed lime fill |
| `bluePressed` | `#1D49B0` | Pressed employer fill |
| `blueDeep` | `#1B45A8` | Employer text on `blueTint` (7.1:1; plain `blue` on tint is 5.05) |
| `sagePressed` | `#E0E6D4` | Pressed neutral chip |
| `skeleton` | `#E8EBE1` | Loading blocks, flat (no shimmer gradient) |

### 1.3 Semantic set (new)

Each semantic colour has a **text/icon** colour and a **tint** ground. Tints are quiet: the meaning is carried by the icon and the word.

| Token | Hex | Used for | Always paired with |
|---|---|---|---|
| `success` / `successTint` | `#1E6B35` / `#E1F0E3` | Confirmed, Received, Said yes | check icon, word |
| `warning` / `warningTint` | `#8A4B00` / `#FBEBCB` | Late cancel, Owed, Low reliability, restricted banner | alert-triangle icon, word |
| `danger` / `dangerTint` | `#B3261E` / `#FBE4E1` | Errors, destructive confirm, validation | alert-circle icon, message |
| `info` / `infoTint` | `#3A4650` / `#E8EDF0` | Notes, number-sharing notice, tips | info icon, heading word "Note" |
| `disabledBg` / `disabledFg` | `#E6E8E0` / `#7C838B` | Disabled controls | state text where it matters (see below) |
| `focusRing` / `focusGap` | `#1B1F24` / `#F6F7F2` | Keyboard, switch-access and TalkBack focus | 2 dp ring, 2 dp gap |
| `scrim` | `#1B1F24` at 60% | Behind bottom sheets and dialogs | |
| `scrimLight` | `#1B1F24` at 32% | Transient overlays | |
| `pressOverlayOnLight` | `#1B1F24` at 8% | Pressed state on paper, card, tints | |
| `pressOverlayOnInk` | `#F6F7F2` at 12% | Pressed state on graphite | |

Decisions behind them:
- **Info is neutral slate, not blue.** BRAND.md warned that info = employer accent invites confusion. Employer blue now means only "employer mode".
- **Warning brown `#8A4B00` is far from lime and from employer blue**, so a late-cancel sheet is never confused with a mode marker. It is still never shown beside `limeDeep` text in the same component.
- **Disabled is exempt from AA by WCAG 1.4.3** (3.1 to 3.6:1 here, intentionally visibly dim). To stay honest, any disabled control that blocks the user's goal also states why in 14 sp text on the screen ("Spots full", "Posting is paused"), and exposes the reason as its Semantics hint. Disabled is never the only signal.
- **Focus ring is graphite**, not lime, because lime is invisible on paper. It sits 2 dp outside the control with a 2 dp paper gap, so it reads on lime, blue, graphite and tinted controls alike (>= 12:1 on paper).
- **Pressed states** use a distinct fill (above) for solid buttons and an overlay for flat items. Overlays are plain colour with alpha, no ripple painting beyond a single circle-less fill (see 5.0).

### 1.4 Contrast table (computed)

**Formula (WCAG 2.x).** For each sRGB channel c in 0..1: `lin = c/12.92` if `c <= 0.03928`, else `((c + 0.055)/1.055)^2.4`. Relative luminance `L = 0.2126 R + 0.7152 G + 0.0722 B`. Ratio = `(L_lighter + 0.05) / (L_darker + 0.05)`. Computed by script on the exact hex values in `design_tokens.json`; values rounded to two decimals. Targets: normal text 4.5 minimum, aim for 7 on anything primary (pay, time, deadlines, button labels); large text and UI boundaries 3.0; focus indicator 3.0.

**Text and icons on their grounds (every pair the components use)**

| Foreground on background | Used for | Ratio | Result |
|---|---|---|---|
| `ink` on `paper` | Body, titles | 15.38 | AAA |
| `ink` on `card` | Card text, inputs | 16.56 | AAA |
| `ink` on `sage` | Neutral chip text | 14.31 | AAA |
| `ink` on `lime` | Selected chip, nav icon, lime fill content | 12.82 | AAA |
| `ink` on `limePressed` | Pressed lime | 10.43 | AAA |
| `ink` on `limeTint` | Rescue strip text | 14.54 | AAA |
| `ink` on `blueTint` | Employer tinted text | 13.84 | AAA |
| `ink` on `warningTint` | Notice body text | 14.07 | AAA |
| `ink` on `dangerTint` | Error body text | 13.63 | AAA |
| `ink` on `disabledBg` | Disabled field value (kept) | 13.39 | AAA |
| `ink2` on `paper` | Secondary text | 9.03 | AAA |
| `ink2` on `card` | Secondary text on cards | 9.72 | AAA |
| `muted` on `paper` | Captions, hints (14 sp and up; never amounts or deadlines) | 5.92 | AA |
| `muted` on `card` | Same on cards | 6.38 | AA |
| `muted` on `sage` | Meta in grouped rows | 5.51 | AA |
| `muted` on `limeTint` | Meta in rescue strip | 5.60 | AA |
| `lime` on `ink` | **Main button label (seeker), nav label on graphite, mark** | 12.82 | AAA |
| `lime` on `inkPressed` | Pressed main button label | 9.60 | AAA |
| `card` on `ink` | White icon/label on graphite | 16.56 | AAA |
| `paper` on `ink` | Snackbar text | 15.38 | AAA |
| `limeDeep` on `limeTint` | Seeker tinted text, circle label | 7.45 | AAA |
| `limeDeep` on `paper` | Seeker link/text accent | 7.89 | AAA |
| `limeDeep` on `card` | Seeker text accent on card | 8.49 | AAA |
| `limeDeep` on `sage` | Seeker text on grouped row | 7.34 | AAA |
| `card` on `blue` | **Employer main button label, active nav icon** | 6.04 | AA (not AAA, see note) |
| `card` on `bluePressed` | Pressed employer button | 7.98 | AAA |
| `blue` on `paper` | Employer links, text accent | 5.61 | AA |
| `blue` on `card` | Employer text on card | 6.04 | AA |
| `blueDeep` on `blueTint` | Employer tinted text | 7.13 | AAA |
| `blue` on `blueTint` | Do not use for small text | 5.05 | AA, avoid |
| `success` on `card` / `paper` | Status text and icon | 6.54 / 6.08 | AA |
| `success` on `successTint` | Confirmed chip | 5.54 | AA |
| `warning` on `card` / `paper` | Status text and icon | 6.80 / 6.32 | AA |
| `warning` on `warningTint` | Owed / Low reliability chip | 5.78 | AA |
| `danger` on `card` / `paper` | Error text and icon | 6.54 / 6.07 | AA |
| `danger` on `dangerTint` | Error banner | 5.38 | AA |
| `card` on `danger` | Destructive button label | 6.54 | AA |
| `info` on `card` / `paper` | Note text | 9.67 / 8.98 | AAA |
| `info` on `infoTint` | Note banner | 8.20 | AAA |

Note on `card` on `blue` = 6.04 (AA, below the 7 aim): employer button labels are 16 sp Semibold with 56 dp height, and the pressed state reaches 7.98. Do not shrink blue-button labels below 16 sp, and do not use blue fills for small text. D18 chose `#2459D6`; deepening it to reach 7.0 is a one-line token change (`#1F4DBF` gives about 7.5) if outdoor testing says it is needed. Recommended check on the 720p LCD test phone at 30% brightness.

**Boundaries and non-text (3:1 needed)**

| Element | Colour on ground | Ratio | Result |
|---|---|---|---|
| Control border `edge` on `paper` | Input, unselected chip, outlined button | 3.62 | Pass |
| `edge` on `card` | Input on card | 3.90 | Pass |
| `edge` on `sage` | Chip in grouped row | 3.37 | Pass |
| Focus ring `ink` on `paper` / `card` | Focus | 15.38 / 16.56 | Pass |
| Selected border `ink` 2 dp on `lime` | Selected chip | 12.82 | Pass |
| `limeDeep` dashed stroke on `limeTint` | Approx-area circle | 7.45 | Pass |
| Star outline `edge` on `card` | Empty rating star | 3.90 | Pass |
| Disabled `disabledFg` on `disabledBg` | Disabled label | 3.10 | Exempt, see 1.3 |

**Known fails: never use**

| Pair | Ratio | Rule |
|---|---|---|
| `lime` on `paper` | 1.20 | Never text, icon, border or divider on paper |
| `lime` on `card` | 1.29 | Same |
| `hairline` on `paper` / `card` | 1.23 / 1.33 | Decorative dividers and card outlines only. Never the only boundary of an input, button or chip |
| `blue` on `ink` | 2.74 | No blue on graphite. Employer main button is blue fill, not graphite |
| `lime` on `blue` | 4.68 | Not used. Employer mode never puts lime next to blue fills |
| `disabledFg` on `paper` | 3.56 | Disabled only |

**Grayscale rule.** Every status is distinguishable with all hue removed: icon glyph + word + container shape (5.3). Reviewer test: desaturate the screenshot; Pending, Confirmed, Standby, Waiting, Done, Closed, New and Low reliability must still be told apart without reading colour. Tints differ by 1 to 8% luminance and are treated as decoration only.

### 1.5 Seeker mode and employer mode

The accent switches; the identity does not. Mode is signalled in **four places only** (BRAND 4.1 #4, restated for D18):

| Place | Seeker | Employer |
|---|---|---|
| Active bottom-nav marker (pill behind icon) | `lime` pill, `ink` icon, `ink` bold label | `blue` pill, `card` icon, `ink` bold label |
| Main button (one per screen) | `ink` fill, `lime` label | `blue` fill, `card` label |
| Mode pill / mode label in the top bar | `lime` fill, `ink` text, "Finding work" | `blue` fill, `card` text, "Hiring" |
| Selected chip / selected state | `lime` fill, 2 dp `ink` border, check icon | `blueTint` fill, 2 dp `blue` border, check icon |

Everything else is shared: `paper` ground, `card` surfaces, `ink` type, `muted`, `edge`, status chips and the mark. Soft grounds: seeker `limeTint`, employer `blueTint`, each used on at most one strip per screen (rescue strip, E18 waiting summary, approx circle). Seeker screens contain no blue fills and employer screens contain no lime fills (the mark tile is the single exception because it is a logo).

Why blue is not graphite-with-blue-label: `blue` on `ink` is 2.74. So the employer's main button is a blue fill with a white label. The seeker's graphite-with-lime button and the employer's blue button have the same size, radius, type and placement, so the pair reads as one component in two colourways.

**Mode switch transition.** Accent colours change instantly with a 150 ms cross-fade of the top bar and nav marker only. No page-wide colour sweep.

**Serious moments are mode-neutral.** Late-cancel sheets (K13, E11), compensation (K15, E15, E16) and reliability screens use the graphite button in both modes (labelled "Cancel job and owe Rs 600" etc.), `warning` for the notice, and no illustration. This keeps seriousness out of the accent system (BRAND 4.4 watch-out 2). In employer mode the graphite button uses `card` label (16.56:1); in seeker mode the usual `lime` label.

---

## 2. Typography

### 2.1 Family

**Primary: Anek Latin** (Ek Type, SIL Open Font Licence 1.1, free to bundle, Latin, designed in India with sturdy figures). **Fallback chain:** Mukta (same foundry, OFL, shipped as static weights) then Roboto (Android system) then `sans-serif`. Avoid Poppins, Inter, Montserrat, Space Grotesk as identity (BRAND 3.2).

**Weights: 400, 600, 700 only.** Three weights, no light (UX 10.1). Bundle static instances (Regular, SemiBold, Bold), not the variable file, to avoid variable-axis cost on old Skia builds. Budget: under 120 KB total woff-less TTF after subsetting to Basic Latin + Latin-1 punctuation + digits + the characters `Rs` needs (no rupee sign; copy uses "Rs", BRAND 2.2).

**I could not install or open the font files in this session, so these are verification gates, not facts. Run them before slice S0 closes** (fonttools):

| Gate | Check | If it fails |
|---|---|---|
| G1 Licence | OFL 1.1 text ships in `assets/licences/` and the app's open-source licences screen | Stop |
| G2 Tabular figures | `ttx -t GSUB` shows a `tnum` feature, or digits 0-9 have equal advance width (`fc-query`/fonttools) | Use Mukta if it has it; else use a fixed-advance rule: set pay, times and OTP in Roboto with `tnum` (Roboto has it) and keep Anek for words |
| G3 Glyph coverage | Digits, `: . , / - + % ( ) # &`, en dash, ellipsis, apostrophes, `Rs` present at 400/600/700 | Fallback chain covers; note which glyph |
| G4 Rendering | Screenshot on Android 8 emulator and the real low-end phone: 12 sp caption, 16 sp body, 32 sp pay at 100% and 130% scale | Switch to Mukta |
| G5 Size | Subsetted TTFs total under 120 KB; APK delta recorded | Drop SemiBold, use Bold + Regular |
| G6 Vertical metrics | Line boxes do not clip descenders at the line heights in 2.2 (Anek has a tall ascent) | Set `TextHeightBehavior` and adjust line heights by +2 |

Decision rule: pass G1-G5 with Anek Latin, otherwise Mukta, otherwise Roboto (no bundling, zero size). The identity does not depend on the typeface alone; it depends on the numeric styles and the ticket shape.

**Rupees.** Write `Rs 800`. No rupee sign until a bundled-font test passes on Android 8 and 9 (BRAND 8 #7). In display, "Rs" is set smaller (60% of the number size, weight 600, `ink2`) with a 2 dp gap, baseline-aligned; the number carries tabular figures. TalkBack reads "800 rupees".

### 2.2 Type scale

Sizes in sp; line height in sp; letter spacing in sp (Flutter `letterSpacing` in logical px at 1.0x). Tuned for grade 5-6 reading: a 16 sp body with 24 sp leading and slight positive tracking; short lines (16 dp margins on 360 dp gives about 38 characters, so lines wrap fast and sentences stay short per BRAND 2.2).

| Style | Size | Weight | Line | Tracking | Tabular | Use |
|---|---|---|---|---|---|---|
| `displayPay` | 32 | 700 | 36 | -0.2 | yes | Pay in job detail and ticket |
| `title1` | 24 | 700 | 30 | -0.1 | | Screen titles in large areas, empty-state title |
| `title2` | 20 | 600 | 26 | 0 | | Sheet and dialog titles, section heads |
| `title3` | 18 | 600 | 24 | 0 | | Card titles (job title), top bar title |
| `payCard` | 24 | 700 | 28 | -0.1 | yes | **Pay on job cards: largest text on the card (BRAND rule 1)** |
| `body` | 16 | 400 | 24 | +0.1 | | Default text |
| `bodyStrong` | 16 | 600 | 24 | +0.1 | | Emphasis inside body, values |
| `timeValue` | 16 | 600 | 24 | +0.1 | yes | Times, dates, counts ("Sat 23 Nov", "4 PM") |
| `secondary` | 14 | 400 | 20 | +0.15 | | Meta, helper, hints |
| `secondaryStrong` | 14 | 600 | 20 | +0.15 | | Status pill text, chip text, tab labels |
| `label` | 16 | 600 | 20 | +0.1 | | Button labels |
| `labelSmall` | 14 | 600 | 18 | +0.1 | | Text buttons, nav labels |
| `caption` | 12 | 600 | 16 | +0.3 | | Smallest allowed. Non-essential metadata only |
| `overline` | 12 | 700 | 16 | +0.8 | | ALL CAPS only for "SAME-DAY WORK FOR YOU" style strip labels |
| `otp` | 24 | 700 | 28 | 0 | yes | OTP digits, phone digits |

Rules:
- **Floor:** nothing below 12 sp; body is never below 14 sp; 12 sp is for metadata only and is never grey on tint below 4.5:1.
- **Pay is the largest text on any job surface** and always bold with tabular figures. Time is semi-bold with tabular figures. Place is regular.
- **Hierarchy rule:** every screen has three visible levels: primary fact (pay or title, 18-32 sp, 600/700), supporting facts (16 sp), meta (14 sp muted).
- **Text scale:** honour system scale up to 2.0. Clamp with `MediaQuery.textScaler.clamp(maxScaleFactor: 2.0)`. Test at 1.0, 1.3 and 2.0. No fixed-height text containers; buttons, chips and pills wrap to two lines (min height only). The pay figure may drop to `body`-relative size only at scale 2.0 if it would exceed card width (use `FittedBox(scaleDown)` on the pay row alone, never on titles).
- **Bold text** (Android "bold text" setting): weights map 400 to 600 and 600 to 700; 700 stays.
- Sentence case everywhere; no italics; no underline except text links (underline plus `limeDeep`/`blue`).
- `liga` off; `tnum` on for tabular styles via `FontFeature.tabularFigures()`.
- Max line length for paragraphs: whatever fits; text beyond 3 lines in a card is truncated with "More" only in the About section of K05 (never on money, time, place or consequences).

---

## 3. Spacing, radii, elevation, sizing, grid

### 3.1 Spacing (4 dp base)

`4, 8, 12, 16, 20, 24, 32, 40, 48, 64` = tokens `1,2,3,4,5,6,8,10,12,16`. Use 8 and 12 inside components, 16 for screen margins and card padding, 24 between sections, 12 between list items. Never odd values (6, 10, 14).

### 3.2 Radii

| Token | dp | Used on |
|---|---|---|
| `xs` | 4 | Status pill (square variants), skeleton text lines, tags |
| `sm` | 8 | Chips (filter), inputs, snackbar, list tile press area |
| `md` | 12 | Buttons, cards, OTP boxes |
| `lg` | 16 | Ticket (booking) card, dialogs |
| `sheetTop` | 20 | Bottom sheet top corners |
| `pill` | 999 | Mode pill, Confirmed pill, nav marker pill |
| `ticketNotch` | 8 radius semicircle | Job card and booking ticket notch (5.4, 5.17) |

Distinctiveness comes from the **notch**: job card and booking ticket have a semicircular notch cut into the left and right edges at the divider line between "pay/time" and "meta", echoing the mark's slip. Everything else is plain rounded rectangles. Do not round everything to the same radius.

### 3.3 Elevation: flat first

| Level | Treatment | Used for |
|---|---|---|
| 0 | Flat on paper | Page, rows, text |
| 1 | `card` + 1 dp `hairline` outline | Job card, applicant card, tiles |
| 2 | `card` + 1 dp `hairline` + `scrim` behind | Bottom sheet, dialog, menu |
| Post button | 56 dp graphite/blue square + 4 dp `paper` ring + shadow `0 2 4 ink 16%` | The only shadow in the app |

No `elevation`/`BoxShadow` elsewhere (cheap GPUs pay for blur). Set `elevation: 0` and `surfaceTintColor: transparent` on all Material components. Borders over shadows throughout.

### 3.4 Sizing

| Item | Size |
|---|---|
| Minimum tap target | 48 x 48 dp, at least 8 dp between targets |
| Primary button | 56 dp tall, full width in sheets and sticky bars |
| Secondary button | 48 dp tall |
| Text button | 48 dp tall hit area |
| Chip | 36 dp visual, 48 dp hit area (extra 6 dp padding above and below that does not paint) |
| Status pill | 28 dp tall (display only, not a tap target) |
| Input | 56 dp tall |
| OTP box | 48 wide x 56 tall, 8 dp gap |
| Top bar | 56 dp |
| Bottom nav | 64 dp + system inset |
| Post button | 56 x 56, raised 16 dp above the nav top edge |
| List tile | 56 dp one-line, 72 dp two-line |
| Icon | 24 dp UI, 28 dp on cards, 32 dp category tiles |
| Avatar (initials) | 40 dp |
| Stepper buttons | 48 x 48 |
| Stars | 28 dp glyph, 48 dp hit |

### 3.5 Grid and margins

Reference width 360 dp, portrait. Single column. Screen margin **16 dp** (24 dp from 600 dp wide). Gutter 12 dp. Content max width 560 dp, centred, for large phones, tablets and landscape. Bottom CTAs sit in a sticky bar: 16 dp padding, 56 dp button, `paper` background, 1 dp `hairline` top border, respects bottom inset. Chip rows scroll horizontally with a 16 dp lead and the last chip partly visible (hint to scroll). Section gap 24 dp. Safe area respected on all four sides.

---

## 4. Iconography and brand marks

### 4.1 Icon rules

24 dp grid, 2 dp stroke, round caps and joins, outline style, one filled variant only for the active bottom-nav icon. At least 24 dp in UI, 28 dp on cards. Never emoji. One lock glyph, always the same (BRAND 6.3). Icons are `ink` by default; `muted` for meta rows; status colours only inside status components.

**Source: Lucide** (ISC licence, permissive; 24 dp grid, 2 px stroke, round caps, which is exactly this spec; about 1,500 icons, all consistent). Do not mix libraries. Bundling for low-end: pick the icons below, generate **one icon font** (TTF, around 8 to 15 KB for ~60 glyphs) and expose them through a `FmwIcons` class of `IconData`. That is one font, one draw path, no SVG parsing at runtime, no `flutter_svg` dependency for UI icons. For the five illustrations and the approx-area circle use `CustomPainter` or tiny vector assets. Keep ISC licence text in `assets/licences/`. Names below are Lucide names; verify each exists in the pinned release, and where one is missing draw it custom on the same grid (record in `docs/brand/icons/`).

Where Lucide has no filled variant for the active nav icon, draw the active state as the same outline inside the lime or blue pill (the pill is the "filled" signal), so no extra icon set is needed.

### 4.2 The ~40 icons FMW needs (plus status extras)

**Navigation and actions (14)**
`briefcase` (Jobs), `list-checks` (My Jobs, My Posts), `bell` (Alerts), `user` (Me), `plus` (Post), `chevron-left` (back), `chevron-right` (row), `x` (close), `check` (selected), `search`, `sliders-horizontal` (filters), `flag` (report, Done), `phone` (Call), `message-circle` (WhatsApp, with the word, not the brand logo), `navigation` (Directions), `copy`, `refresh-cw` (retry), `ellipsis` (more)

**Meta (9)**
`calendar`, `clock`, `map-pin`, `users` (people needed), `indian-rupee` (pay row only; word still reads "Rs"), `star`, `lock`, `info`

**Status (9)**
`clock` (Pending), `check` / `badge-check` (Confirmed), `hourglass` (Standby), `hourglass` + `lock` composite (Waiting), `flag` (Done), `minus` (Closed), `user-plus` (New), `triangle-alert` (warning, Low reliability), `circle-alert` (error), `info` (note)

**Job categories, 11 (UX 2.5 order)**
catering/waiter `utensils`, kitchen helper `chef-hat`, workshop assistant `wrench`, automotive helper `car`, shop assistant `store`, delivery `bike`, event staff `tent`, loading `package`, farm `sprout`, cleaning `spray-can`, other `ellipsis`

**Settings and misc (6)**
`settings`, `shield-check` (safety, not a verification badge), `circle-help`, `log-out`, `trash-2`, `wifi-off`

Total about 45 glyphs including the shared ones. Custom-drawn extras (same grid): `ticket-notch` (job slip, for My Jobs empty state and tickets), `lock-hourglass` (Waiting).

### 4.3 App icon (derived from `docs/brand/mark_d2.svg`)

D18 changes the mark: the old cream slip with a turmeric dot becomes a **lime slip on a graphite tile**, with graphite dot, perforation and bars. Reason: the old dot colour on the new light slip would be lime on cream (1.2:1). The new mark has lime on graphite at 12.8:1 and graphite dot on lime at 12.8:1, and it is the same graphite + lime pairing as the seeker main button.

| Spec | Value |
|---|---|
| Launcher | Android adaptive icon, 108 dp canvas |
| Background layer | Solid `#1B1F24` (no gradient) |
| Foreground layer | The slip with dot and bars, scaled to 80% of its mark size (about 45 x 35 dp) and centred; its diagonal is about 57 dp, inside the 66 dp safe circle so round, squircle and teardrop masks all keep it |
| 64 dp and below | Drop the dotted perforation line; keep the notched lime slip, the graphite dot and **one** bar |
| Monochrome (Android 13 themed icon) | Slip silhouette with notches, dot and bars knocked out |
| Name text or "FMW" inside icon | Never. Launcher label is "Find My Work" |
| Effects | No shadow, gradient, or gloss baked in |
| Checks | Render at 48, 36 px and in grayscale; the slip must read as a notched ticket |

**Notification small icon (Android requires alpha-only).** Draw separately, not by cropping the tile. 24 dp artboard, white on transparent, notches kept, no dot (BRAND 3.4). Starting geometry (verify visually, adjust by eye):

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path fill="#fff" fill-rule="evenodd"
    d="M5.5 5h13A1.5 1.5 0 0 1 20 6.5v11a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 17.5v-11A1.5 1.5 0 0 1 5.5 5zM8 5a1.5 1.5 0 0 0 3 0zM8 19a1.5 1.5 0 0 1 3 0zM13 9h4.5v1.5H13zM13 12.5h3V14h-3z"/>
</svg>
```
Notification accent colour (Android `color`): `ink` `#1B1F24`. Do not use lime (invisible on the light shade).

**Splash.** Graphite is allowed as a full-screen splash ground because it is the logo moment, not a page. Mark centred, lime slip on a graphite field, tagline "Work near you." in `body` `paper` text below, "Made in Kottayam" 12 sp `muted`-on-ink is not allowed (`muted` on `ink` fails); use `paper` at 70% (about 9:1). Android 12 splash: background `#1B1F24`, icon = mark foreground.

**Mark variants.** Full-colour tile (above); one-colour all-`ink` and all-`paper` stamps; slip-only (no tile) in lime-on-graphite inside the app bar of the splash/phone entry; employer variant in-app only: dot becomes `blue` on lime (4.68:1, in-app decoration only, never the launcher icon).

---

## 5. Components

Conventions for every component below:
- **States**: default, pressed, focused, disabled, loading, error (where meaningful).
- **Pressed**: solid buttons change fill (token named); flat items get `pressOverlayOnLight`. No ripple spreading beyond the item's bounds; use `InkWell` with `splashFactory: NoSplash.splashFactory` and a flat `highlightColor` overlay (ripples repaint per frame on cheap GPUs). Press delay 0.
- **Focused**: 2 dp `focusRing` outline, 2 dp `focusGap`, around the control's bounds, shown for keyboard, switch access and TalkBack focus.
- **Flutter note**: "Theme" = configure through `ThemeData`/component theme; "Custom" = write a widget; "Theme + wrap" = theme the base and wrap it.
- All tokens named below exist in `design_tokens.json`.

### 5.0 Global Material 3 configuration (theme once)

`useMaterial3: true`, `colorScheme` built from tokens (not `fromSeed`), `surfaceTintColor: Colors.transparent` everywhere, `elevation: 0`, `splashFactory: NoSplash.splashFactory`, `visualDensity: VisualDensity.standard`, `materialTapTargetSize: MaterialTapTargetSize.padded`, `pageTransitionsTheme` = `FadeForwardsPageTransitionsBuilder` or a plain fade (no zoom). Theme extension `FmwTokens` carries `accent`, `accentTint`, `accentText`, `onAccent`, status colours and the type styles that Material does not name. Mode switches by swapping an `FmwMode` extension, not by rebuilding the whole ThemeData.

### 5.1 Buttons

| | Primary | Secondary | Text |
|---|---|---|---|
| Structure | Label (`label`) + optional leading 24 dp icon, centred | Same, outlined | Label (`labelSmall`) with underline off, optional icon |
| Size | 56 tall, full width in sheets; min 120 wide inline; radius `md` 12 | 48 tall, radius 12 | 48 hit, no container |
| Seeker colours | `ink` fill, `lime` label | `card` fill, 1.5 dp `edge` border, `ink` label | `limeDeep` label |
| Employer colours | `blue` fill, `card` label | same as seeker | `blue` label |
| Pressed | `inkPressed` / `bluePressed` fill | `pressOverlayOnLight`, border `ink` | `pressOverlayOnLight` |
| Focused | 2 dp ring + 2 dp gap | same | same |
| Disabled | `disabledBg` fill, `disabledFg` label, no border change; reason line under or in Semantics | border `hairline`, label `disabledFg` | label `disabledFg` |
| Loading | Label replaced by 20 dp ring spinner, same width, `onPress` null; **no layout shift**; spinner colour `lime` (seeker) or `card` (employer). 8 s: show "Taking longer than usual" below | same, `ink` spinner | n/a |
| Error | Button unchanged; error text above it in `danger` with icon | n/a | n/a |
| Destructive | Graphite button as above with a plain label ("Yes, cancel"); `danger` is for validation and errors, not to make cancel scary | | |

One primary button per screen. Sticky bottom bar on K05, K06 and forms. A 2-button pair stacks vertically (primary on top), 8 dp gap; never two filled accent buttons side by side.
Flutter: Theme `FilledButton` (primary), `OutlinedButton` (secondary), `TextButton` (text); one custom `FmwButton` wrapper adds loading and the mode colourway. Shape `RoundedRectangleBorder(12)`.

### 5.2 Chips

**Filter chip** (date, category, distance, quick-reply). 36 dp visual (hit 48), radius 8, padding 12 horizontal, `secondaryStrong`.
- Default: `card` fill, 1.5 dp `edge` border, `ink` text.
- Selected (seeker): `lime` fill, 2 dp `ink` border, leading `check` 16 dp, `ink` text. Selected (employer): `blueTint` fill, 2 dp `blue` border, check, `ink` text. Selection is carried by the check + thicker border + fill, never fill alone.
- Pressed: `sagePressed` (default) / `limePressed`. Focused: ring. Disabled: `disabledBg`, `disabledFg`, border `hairline`.
- Loading/error: n/a (filter count updates inline).
Flutter: Theme `FilterChip` with `showCheckmark: true`, `side` per state; custom only for the hint-chip variant in E03 (adds Rs label).

**Status chips** are a different component: see 5.5 (status pill).

### 5.3 Job card (hero component; custom)

```
+------------------------------------+
| [cat 28]  Workshop helper     [chip]| <- row 1: title3 (18/600, max 2 lines), optional starting soon chip
|                                    |
|  Rs 800 / day                      | <- payCard 24/700 tabular, "Rs" 14/600 ink2, "/ day" secondary muted
|  Today 4 PM - 10 PM                | <- timeValue 16/600 tabular (icon clock 24 muted)
| (-) - - - - - - - - - - - - - -(-) | <- 1 dp dashed hairline, with 8 dp notches at both edges
|  1.2 km  Thirunakkara   *4.6 (23)  | <- secondary 14, icons 24 muted. approx: "about 4 to 6 km"
|  2 spots left                      | <- secondaryStrong 14 ink
+------------------------------------+
```
- Surface: `card`, 1 dp `hairline` border, radius 12, padding 16, the left and right notches (radius 8 semicircles, `paper` colour) at the dashed line. Whole card is one tap target (min height 120 dp); inside it no secondary taps.
- Hierarchy (BRAND 1): pay is the largest, then title, then time, then place/meta. **Pay is in the first two lines.** Title may wrap to 2 lines; pay and time never truncate.
- Variants: **exact** (street/area, "1.2 km"), **approximate** (lock 16 dp + "about 4 to 6 km", no street), **rescue** (inside the strip, card sits on `limeTint` with 1.5 dp `limeDeep` left bar, "Same day" label via overline), **greyed** (restricted/paused: pay and title in `muted`, a `warning` row "Starts within 24 hours. Not open to you right now" with icon; still readable at 5.9:1, not `disabledFg`), **Starting soon** badge when under 3 h (clock-fast icon + word).
- States: pressed = `pressOverlayOnLight` over the card; focused = ring; loading = skeleton (5.13); error = n/a (card is data).
- Semantics (one summary, UX 10.3): "Wedding waiter, 800 rupees per day, today 4 PM to 10 PM, about 4 to 6 kilometres, rating 4.6, 2 spots left." `excludeSemantics` on children.
- Flutter: **Custom** `JobCard` using `CustomPainter` for the notched outline (path with two arcs; no clipping layers), `InkWell` on top. List with `ListView.builder` + `itemExtent` unknown, so `addAutomaticKeepAlives: false`.

### 5.4 Applicant card (employer; custom)

Different silhouette from the job card so the two never look the same (BRAND rule 5): **no notch, left-aligned avatar column, rule on the left edge**.

```
+-+----------------------------------+
|A| Arun K.            [New]         | <- avatar 40 initials (sage fill, ink text bodyStrong) ; name title3
| | Kottayam   *4.8 (6)              | <- secondary
| | "I have experience"              | <- body, quoted chip text 
| | [ Reject ]        [ Accept ]     | <- secondary + primary(48, employer blue)
+-+----------------------------------+
```
- Surface `card`, 1 dp `hairline` border, radius 12, 4 dp left bar in `edge` (Pending) or `success` (Confirmed, with the Confirmed pill carrying the meaning) or none.
- Masked: first name + initial only, area, rating, label ("New" or "Low reliability" only), no number. Unmasked after accept; locked-number row shows `lock` + "Number opens when they say yes" (`info` style row).
- States: Pending, Confirmed (with E18 states: Waiting, Said yes, No reply), Backup (`Backup #1` dashed pill), Rejected (collapsed, `muted`).
- Pressed overlay; disabled Accept shows the reason line "Spots and backups are full".
- Accept/Reject: 5 s undo snackbar (5.12).
- Flutter: Custom `ApplicantCard`, uses 5.1 buttons.

### 5.5 Status pill (hero component; custom)

28 dp tall (min), `secondaryStrong` 14/600, 8 dp horizontal padding, icon 16 dp + 4 dp gap + word. Every status has **icon + word + container shape**; colour is third.

| Status | Icon | Word | Shape and border | Fill / text |
|---|---|---|---|---|
| Pending | `clock` | "Pending" | Rounded rect radius 4, solid 1.5 dp `edge` border | `card` / `ink` |
| Confirmed | `check` | "Confirmed" | Full pill (radius 14), no border | `successTint` / `success` |
| Standby | `hourglass` | "Standby #1" | Rounded rect radius 4, **dashed** 1.5 dp `edge` border | `card` / `ink` |
| Waiting | `lock` + `hourglass` | "Waiting" | **Notched** (cut left/right middle semicircles, as the ticket) | `infoTint` / `info` |
| Done | `flag` | "Done" | Square corners (radius 0), no border | `sage` / `ink` |
| Closed | `minus` | "Closed" | Rounded rect radius 4, 1 dp `hairline` border | transparent / `muted` |
| New | `user-plus` | "New" | Rounded rect radius 4, solid `edge` border | `card` / `ink` |
| Low reliability (employer view of applicants only) | `triangle-alert` | "Low reliability" | Rounded rect radius 4, 2 dp left bar `warning` | `warningTint` / `warning` |
| Owed | `indian-rupee` | "Owed Rs 200" | Same as Low reliability | `warningTint` / `warning` |
| Received | `check` | "Received" | Same as Confirmed | `successTint` / `success` |

Pressed/focused/disabled: not interactive; if a pill is tappable (filter by status) wrap it in a 48 dp target. Loading: skeleton 28 x 72 block. Error: n/a.
Grayscale test: the eight core statuses differ in glyph, word and outline (solid / pill / dashed / notched / square / hairline), so desaturation loses nothing.
Flutter: Custom `StatusPill` widget with `CustomPainter` or `ShapeDecoration` (`StadiumBorder`, `RoundedRectangleBorder`, `ContinuousRectangleBorder`; the dashed and notched variants use a small custom `ShapeBorder`). Never a stock `Chip`.

### 5.6 Stepper (needed / backups; custom)

```
Workers needed        [ - ]   3   [ + ]
Backup workers        [ - ]   1   [ + ]
You can book 5 people in total. 4 booked.   <- live line, secondaryStrong, with users icon
```
- Row height 64; label `body`; value `title2` 20/600 tabular centred in a 56 dp wide box; buttons 48 x 48, radius 12, 1.5 dp `edge` border, `card` fill, icons `ink`.
- Pressed: `sagePressed`. Disabled (+ at cap, - at min): `disabledBg` fill, `disabledFg` icon, border `hairline`, and the helper "You have reached the limit of 5 people for new employers" appears in `info` style (reason on screen, not just dim).
- Auto-adjust (UX 2.9): the Backups value changes with the inline note ("Backups set to 0: new employers can book 5 people in total") and a polite live-region announcement.
- Long press repeats at 400 ms, then every 120 ms. Haptic tick on change (light).
- Loading/error: n/a (local). Focused: ring around each button.
- Flutter: Custom `FmwStepper` (two `IconButton.outlined`-like widgets plus `Semantics(value, increasedValue, decreasedValue)`).

### 5.7 Text field (including pay)

- 56 dp tall, `card` fill, 1.5 dp `edge` border (3.9:1 on card), radius 8, padding 16, `body` text, label above the field (`secondaryStrong` `ink2`, always visible, not a floating label) and helper below (`secondary` `muted`). Placeholders are hints only, `muted`.
- Focused: border 2 dp `ink` + ring not needed (the border is the indicator, 16.6:1).
- Error: border 2 dp `danger`, trailing `circle-alert` icon, message below in `danger` with the icon (not colour alone), keeps input text.
- Disabled: `disabledBg` fill, `disabledFg` text, border `hairline`.
- Loading (validating): trailing 20 dp spinner; field stays editable.
- Rupee input: prefix "Rs" (`ink2` 600) inside the field, `inputType: number`, `digitsOnly`, `timeValue`-style tabular digits at `title2` size 20; hint chips ("Rs 700", "Rs 800", "Rs 1000") below as filter chips with the same 36 dp style.
- Numeric keypad for numbers; fixed `+91` prefix is a non-editable 48 dp segment on the left, separated by a 1 dp `edge` line.
- Flutter: Theme `InputDecorationTheme` (`filled: true`, `border`/`focusedBorder`/`errorBorder` with the widths above) with `FmwField` wrapper for the label-above layout.

### 5.8 OTP input

6 separate boxes, each 48 x 56, 8 dp gap (6 x 48 + 5 x 8 = 328; fits 360 - 32 = 328 exactly; below 360 dp reduce to 44 wide). They act as **one field** for accessibility (one `Semantics` text field, "6 digit code, 3 entered").
- Default: `card` fill, 1.5 dp `edge`, `otp` style. Active box: 2 dp `ink` border and an `ink` caret. Filled: border `edge`, digit `ink`.
- Error: 2 dp `danger` borders, short horizontal shake 8 dp, 200 ms (skipped on reduce-motion; message "That code is not right. Try again." with icon below). Attempts left in `secondary`.
- Loading (verifying): boxes stay filled, a 20 dp spinner replaces the helper text.
- Disabled (expired): `disabledBg`, message "This code ran out. Get a new one." plus a Resend button.
- Resend countdown in `timeValue`: "Resend in 0:42", becomes a text button at 0:00.
- Auto-fill: SMS Retriever; auto-submit on the sixth digit; paste fills all boxes.
- Flutter: Custom `OtpField`: one hidden `TextField` (`maxLength: 6`, numeric) driving six painted boxes (one `AutofillGroup`), not six `TextField`s (focus juggling is fragile on low-end).

### 5.9 Bottom navigation

**Seeker, 4 tabs: Jobs, My Jobs, Alerts, Me.** **Employer, 4 tabs: My Posts, Post (raised centre), Alerts, Me.** Labels always visible, `labelSmall` 14/600 (never hidden at any text scale; wraps to a second line at 2.0, bar grows to fit).
- Bar: 64 dp + inset, `card` fill, 1 dp `hairline` top border. Items 48+ dp tall each.
- Active: a 56 x 32 pill behind the 24 dp icon. Seeker: `lime` pill, `ink` icon, label `ink` bold (700). Employer: `blue` pill, `card` icon, label `ink` bold. Inactive: icon `ink2`, label `ink2` 600, no pill. Active state is also carried by the pill shape and bold label, not just colour.
- Pressed: `pressOverlayOnLight` over the item. Focused: ring around the whole item.
- Badge (Alerts): 8 dp `danger` dot is **not** used; use a number pill 18 dp tall `ink` fill + `card` text (count 1-9, "9+"), with Semantics "3 new alerts", so it passes grayscale.
- **Raised centre Post (employer):** 56 x 56, radius 16 square-ish (ticket-like, not a circle FAB), `blue` fill, `card` `plus` icon 28 dp, rising 16 dp above the bar top edge, with a 4 dp `paper` ring cut out of the bar behind it and the single `0 2 4 ink 16%` shadow. Label "Post" under it in `labelSmall` (bold) inside the bar. Pressed `bluePressed`. When posting is blocked (E16) the button becomes `disabledBg`/`disabledFg` and still opens E16.
- Flutter: Custom `FmwBottomBar` (Row of `InkResponse`s plus `Stack` for the raised item); not `NavigationBar` because of the raised centre and the pill geometry. Fallback: seeker bar can use themed `NavigationBar` (indicatorColor lime, 56 x 32 indicator shape) if time-boxed; employer needs custom.

### 5.10 Top bar

- 56 dp, `paper` fill (flat, no scroll elevation; 1 dp `hairline` bottom border appears only after the content scrolls under it), title `title3`, leading 48 dp back target (`chevron-left`).
- **Home-tab variant:** left = mode pill (`secondaryStrong`, 36 dp tall, radius full, seeker `lime` + `ink` "Finding work" + `chevron-down`; employer `blue` + `card` "Hiring"), right = area ("Kottayam", `secondary`) and bell on feed. Tapping the pill opens the mode sheet (two large cards, check on active).
- Wordmark appears only on splash, phone entry and store assets (BRAND 3.2); the mode label replaces it on tabs.
- Pressed overlay on the pill; focused ring; disabled n/a; loading: 2 dp top progress line in `ink` under the bar (determinate not needed), never an overlay spinner.
- Flutter: Theme `AppBar` (`scrolledUnderElevation: 0`, `centerTitle: false`, `toolbarHeight: 56`) + custom `ModePill` in `title`/`leading`.

### 5.11 Bottom sheet

- Surface `card`, radius 20 top corners, 1 dp `hairline` top border, no shadow, `scrim` 60% behind. Drag handle 32 x 4 dp `edge` (decorative, not a control), 12 dp from top. Padding 16 sides, 24 top below handle.
- Title `title2`; content; sticky action bar at the bottom (primary 56 dp, optional text button under it) inside the safe area. Maximum height 90% of screen; scrolls inside; actions stay pinned.
- Dismiss: scrim tap, swipe down, system back, and an explicit Close/"Keep my spot" button on consequence sheets (K13, E11, E14). **A consequence sheet is not dismissable by scrim tap** when it holds a form with unsent input.
- Announce on open (Semantics `scopesRoute`, `namesRoute`) and return focus to the opener on close.
- Loading: primary button loading state; sheet cannot be dismissed while a write is in flight. Error: inline message above actions; input kept.
- Motion: 240 ms translateY + scrim opacity (6).
- Flutter: Theme `BottomSheetThemeData` (`backgroundColor: card`, `shape`, `elevation: 0`, `modalBarrierColor: scrim`, `showDragHandle: false` with custom handle) via `showModalBottomSheet(isScrollControlled: true, useSafeArea: true)`.

### 5.12 Dialog, snackbar

**Dialog** (rare; prefer sheets). Width = screen - 48, max 360, `card`, radius 16, 1 dp `hairline`, padding 24; title `title2`, body `body` ink2; actions stacked or right-aligned, primary 48 dp. Used only for: logout, delete account final confirm, discard draft. Scrim. Not used for cancel flows (sheets).
Flutter: Theme `DialogThemeData`; `AlertDialog` with theme.

**Snackbar.** Floating, `ink` fill, `paper` text (`body`, 15.4:1), radius 8, min height 48, margin 16, 1 dp none; action text in `lime` (12.8:1 on ink), 48 dp hit. Auto-dismiss 4 s; the 5 s "Undo" for accept/reject (UX 2.10) uses 5 s and an on-bar 2 dp `lime` progress line draining left to right (cut when reduce-motion). Success/neutral only; errors that need action are inline banners, not snackbars. Announced as a live region. Never stacks: new replaces old.
Flutter: Theme `SnackBarThemeData` (`behavior: floating`, `backgroundColor: ink`, `actionTextColor: lime`, `elevation: 0`).

**Inline banner** (offline, restricted, paused, rescue): 48+ dp, radius 8, tint ground + icon 24 + `body`, optional text button. Offline "No internet" uses `infoTint`/`info` with `wifi-off`; paused/restricted use `warningTint`/`warning` with `triangle-alert`; error uses `dangerTint`/`danger` with `circle-alert`. Each banner has a heading word. Custom `FmwBanner`.

### 5.13 Skeleton loaders

Flat `skeleton` blocks (no gradient shimmer) with radius 4. Layouts mirror the final card: title bar (60% width, 18 dp), pay block (35%, 24 dp), two meta bars. Show **at least 5 skeleton cards** per feed page. Pulse opacity 1.0 to 0.6 and back, 1200 ms, `easeInOut`, driven by **one** shared `AnimationController` for all blocks; pulse stops (static `skeleton`) on reduce-motion or when `PlatformDispatcher.views` reports low RAM class (`ActivityManager.isLowRamDevice`). First skeleton paint under 500 ms (UX 3.5). After 8 s show "Taking longer than usual. Retry" under the skeletons.
Flutter: Custom `SkeletonBox` using `FadeTransition`; no `shimmer` package (gradient shader per frame).

### 5.14 Empty state

Layout: centred column, 24 dp margins, optional illustration 96 to 120 dp wide (max one third of screen height, BRAND 6.2), `title1` or `title2` headline (grade-5 sentence), `body` `ink2` one-line explanation, one primary or secondary action. Illustration: flat vector, at most three colours (ink outline 2 dp, one mode accent or tint, one tint), `ink` and `limeTint` in seeker, `ink` and `blueTint` in employer. **No illustration on cancel, compensation or reliability screens.** Error variants use an object slightly out of place, never a broken one. Static (one 240 ms fade-in, none on reduce-motion). Strings per UX 3.6.
Flutter: Custom `EmptyState(title, body, action, illustration)`; illustration as `CustomPainter` or tiny vector asset under 20 KB.

### 5.15 List tiles

Two kinds, deliberately different from cards:
- **Settings / info row** (S10, S11, S16): no card, flat on `paper`, 56 dp (72 dp two-line), 24 dp leading icon `ink2`, `body` title, optional `secondary` `muted` subtitle, trailing `chevron-right` or value; rows separated by 1 dp `hairline` indent 56 dp. Grouped rows sit on a `sage` surface with radius 12 for visual grouping.
- **Notification row** (S09): 72 dp, 40 dp leading circle (`sage`, icon `ink`), title `bodyStrong`, context `secondary`, time `caption` right-aligned, unread = 8 dp `ink` dot **and** bold title **and** trailing "New" text for TalkBack (not colour only).
- **Contact row** (Call, WhatsApp, Directions, Copy): four 48 dp pill buttons in a row under the ticket; icon + label.
States: pressed overlay, focused ring, disabled `disabledFg`, loading skeleton, error row with `circle-alert`.
Flutter: Theme `ListTileThemeData` for settings rows; custom for notification and contact rows.

### 5.16 Rating

- **Display:** `star` icon 16 dp filled `ink`, number `bodyStrong`, count `secondary` muted: "4.6 (23)". "New" when no ratings (status pill, 5.5). Never a bare coloured star.
- **Input (K10, E13):** five stars, each 48 dp hit with a 28 dp glyph, filled = `ink`, empty = 2 dp `edge` outline; selected count also written as a word under the row ("4 of 5, Good"), 14 sp. Pressed overlay; focused ring; keyboard left/right changes value; Semantics `slider` with `value`/`increasedValue`. Tag chips below (5.2). Submit primary + Skip text button.
- No fractional stars, no colour. Stars fill with a 100 ms scale-less opacity step; no bounce here (see WHIMSY.md for any celebration).
Flutter: Custom `RatingBar` (five `Icon`s, no package).

### 5.17 Reliability five-step indicator (S16; seeker mode)

A horizontal track with five labelled stops: **New, Good, Low, Limited, Paused**, equal spacing, 2 dp `edge` track line, 12 dp `card` nodes with 2 dp `edge` border. **Current step:** 24 dp node filled `lime` with 2 dp `ink` border and a `check`, label bold `ink`, plus a line under the track "You are here: Good" (`bodyStrong`) so it works without colour. Other labels `secondary` `ink2`. Labels wrap to two lines; at 360 dp each column is 62 dp, so labels use `secondaryStrong` 14 sp and break "Limited" as needed (min width never below text).
- No red, no amber, no numbers, no shaming: steps 3 to 5 use the same neutral nodes as 1 and 2 (BRAND 4.1, UX 5). Only the current marker differs.
- Below: supportive text per state (UX section 5): "What helps", "What hurts", "No effect" lists, each with a bold word and icon (check, minus, info).
- Pressed: n/a (informational); focused: Semantics reads "Reliability: step 2 of 5, Good standing. Steps: New, Good, Low, Limited, Paused."
- Flutter: Custom `ReliabilityMeter` (Row of columns with a painted line).

### 5.18 Map circle and distance band (custom; no map provider)

A 120 dp tall panel (full width, radius 12, `limeTint` ground in seeker mode, `blueTint` for employer's own approximate preview), 1 dp `hairline` border.
- A 750 m circle graphic (diameter 88 dp, **not to scale, not a measurement**) centred, 1.5 dp **dashed** `limeDeep` (seeker) stroke, fill `lime` at 25% alpha over the tint. **No centre pin** (the centre is a fixed offset, not the address; a pin would mislead).
- 2 or 3 pale hairline arcs behind it suggest streets; they are decorative and randomised only by a fixed per-job seed so they do not move.
- Label under: area name `bodyStrong`; band `secondary` "about 4 to 6 km away"; a lock row "Exact address after you are confirmed" with `lock` 16 dp (UX 6). On first view add the one-line reason.
- States: before accept = circle; after accept = ticket address + "Open in Maps" button and the circle collapses; revoked = back to circle. Disabled/loading: skeleton panel. Error: n/a.
- Semantics: "Approximate area near Thirunakkara, about 4 to 6 kilometres away. Exact address after you are confirmed."
- Flutter: Custom `ApproxAreaCircle` (`CustomPainter`, `PathDashPainter` or a pre-dashed path). No images.

### 5.19 Money display (Rs)

`MoneyText(amount, size)`; amounts are integers in rupees. Rendering: "Rs" (60% of number size, weight 600, `ink2`) + 2 dp gap + number (weight 700, tabular, thousands grouped Indian style `12,500`). Period words in `secondary` muted: "/ day", "/ hour", "fixed". Never "Negotiable" (UX 12 #10). In a list, right-align amounts so digits column up. Owed amounts use `warning` text with `indian-rupee` icon and the word "Owed". Received uses `success` with check and "Received". Semantics: "800 rupees per day". Flutter: Custom `Text.rich` widget.

### 5.20 Time and date display

12-hour with a non-breaking space before AM/PM; no leading zero on hour: "4 PM", "9:30 AM". Dates "Sat 23 Nov" (IST); relative words where useful: "Today 4 PM", "Tomorrow 9 AM", "in 3 hours". `timeValue` style (tabular, 600). Ranges: "4 PM - 10 PM" (hyphen with spaces), same AM/PM written on both ends. Countdown to an action deadline is stated as a deadline, not a ticking clock ("Cancel before Sat 9 AM to count as early"). No live countdown on any apply screen (BRAND rule 10). A leading `calendar` or `clock` icon 24 dp `muted` is allowed in meta rows; the text carries the value. Semantics: "Saturday 23 November, 4 PM to 10 PM".
Flutter: `FmwDateFormat` helper from `intl` with `'EEE d MMM'` and `'h:mm a'` normalised; all in one file so Malayalam later is a locale change.

### 5.21 Ticket (booking view) for Confirmed

The emotional hero (UX 11.4 #2). `card` with an 8 dp **top bar** (the "ticket header": seeker `lime`, employer `blue`; a 1.5 dp `ink` line under the lime bar so it has a boundary on paper), radius 16, notches at the divider, a kasavu line (thin double rule with short centred dash, 1 dp `ink` + 2 dp `limeDeep` seeker / `blue` employer, one per screen) above the contact buttons. Contents: "You are confirmed!" (the one allowed exclamation), job title `title2`, `displayPay`, time, address with lock/open states, employer, contact buttons row, "Use this number only for this job" note (`info`). K19: the locked-to-unlocked change = the `lock` icon swaps to `check` while the contact buttons fade in (200 ms opacity), per WHIMSY.md. Flutter: Custom `TicketCard` reusing the notched painter from 5.3.

---

## 6. Motion

Principles (compatible with low-end devices; celebration and character live in `docs/WHIMSY.md`, do not duplicate):
1. **Motion explains change; it is never decoration.** Allowed uses: sheet in/out, screen transitions, tab and mode switch, snackbar, selection feedback, skeleton, the ticket lock-to-unlock moment, field error shake.
2. **Opacity and translate only** (UX 10.4). No scale bounces, no blur, no layout-animating properties (width/height), no shaders, no Lottie in core flows.
3. **One thing at a time.** At most one animated element per interaction, except staggered list entry which is off by default.
4. **Short.** Nothing over 300 ms except the 1200 ms skeleton pulse and the 5 s undo timer. Press feedback appears within one frame.
5. **Serious moments stay quiet.** Late-cancel, compensation and reliability screens use the base fade only. Acceptance gets the ticket reveal. No equal celebration for all states (BRAND rule 8).
6. **Reduce motion** (`MediaQuery.disableAnimations` or platform setting) and **low-RAM devices**: all durations become 0 except a 100 ms opacity fade where a change would otherwise be jarring; skeleton pulse static; shake becomes a border colour change; snackbar progress line static.
7. Never animate during scroll in lists (no entrance animations on cards); only on first load of a screen.

| Token | ms | Used for |
|---|---|---|
| `instant` | 0 | Reduce-motion, press fill |
| `press` | 100 | Pressed fill/overlay |
| `fast` | 150 | Chip select, mode-switch cross-fade, nav marker, fades |
| `base` | 200 | Contact buttons appear, error message in, snackbar |
| `sheet` | 240 | Bottom sheet translateY + scrim fade, dialog fade |
| `reveal` | 300 | Ticket confirmed reveal, page enter |
| `skeletonPulse` | 1200 | Loop, one controller |

| Curve | cubic-bezier | Use |
|---|---|---|
| `standard` | 0.2, 0, 0, 1 | Entering and moving elements |
| `decelerate` | 0, 0, 0.2, 1 | Sheets and snackbars sliding in |
| `accelerate` | 0.4, 0, 1, 1 | Exits (sheet down, snackbar out), exits take 75% of the enter duration |

Screen transitions: forward = 200 ms fade + 16 dp translateX from the right; back = reverse. No hero animations on cards.
Performance budget: no frame over 16 ms on the target 2 GB phone during transitions; verify with `flutter run --profile` and the DevTools performance overlay on a real low-end device.

---

## 7. "Not generic" checklist (finish-gate, runnable on a screenshot)

Run on screenshots at 1.0x and 1.3x font scale, on the Android 8 emulator, light theme. Each item is pass/fail; a screen set needs 12 of 12. Derived from BRAND.md section 7 and 5, UX 11.3 and D16.

| # | Check | How to verify on a screenshot | Source |
|---|---|---|---|
| 1 | **Pay first and largest.** On every job surface, the Rs figure is the largest text, bold, within the first two lines, ahead of title when scanning | Measure font heights; pay >= title size | BRAND rule 1 |
| 2 | **Status is icon + word + shape.** Desaturate the screenshot: every status chip is still distinguishable and none is only a coloured dot or tint | Greyscale filter, then read | BRAND rule 2 |
| 3 | **Palette discipline.** Only token colours; no lime text or lime border on paper/card; no gradients; no pure black text; no pure white page | Eyedropper 5 samples; check against tokens | D18, BRAND rule 3 |
| 4 | **Mode accent only in four places** (nav marker, main button, mode pill, selected state). No seeker screen contains a blue fill; no employer screen contains a lime fill (logo excepted) | Visual scan | BRAND rule 4 |
| 5 | **Three-level hierarchy, different components.** Each screen shows primary fact, supporting facts and meta with distinct size or weight; the job card, applicant card and a settings row are visibly different shapes (notch vs left bar vs flat row) | Compare the three screenshots side by side | BRAND rule 5 |
| 6 | **Type floor and weights.** Body 16 sp, nothing under 12 sp (caption only for metadata), only 400/600/700, no light or thin; no truncation or overlap at 1.3x | Text-style audit | BRAND rule 6 |
| 7 | **Flat, bordered, quiet.** No drop shadows except the Post button, no glass, no glow, no blobs; surfaces separated by 1 dp borders and spacing, not shadow stacks | Zoom edges | UX 11.3, D16 |
| 8 | **Rupee, time and place are the heroes.** Squinting at the screenshot, you read the pay and the time before anything decorative; accent colour covers well under 15% of the screen area | Squint test; estimate coverage | UX 11.1 |
| 9 | **Strip the logo test.** Without the logo the screen is still recognisably FMW: notched ticket cards, graphite-and-lime (or blue) accent, tabular Rs, mode pill | Cover the logo and ask a reviewer to name the app family | BRAND rule 9, UX 11.5 |
| 10 | **Serious moments are serious.** Late-cancel, compensation and reliability screens have exact hours and rupees on screen, no illustration, a graphite main button, and no celebratory motion; acceptance shows the ticket and a different tone | Compare K13/E11 with K19 | BRAND rule 8 |
| 11 | **Honest and complete.** Every consequence (24 h line, cap line, number-sharing note, owed amount) is on screen next to its button without scrolling at 1.3x; no countdown timer on an apply screen; no fake urgency words | Read the screen top to bottom | BRAND rule 10 |
| 12 | **Reachable and sized.** Primary buttons 56 dp, other targets 48 dp with 8 dp gaps, main action in the bottom third, focus ring visible on every control, contrast of any text sampled at 4.5:1 or higher (7 on pay and time) | Overlay a 48 dp grid; tap-target audit; contrast tool | UX 4.1, 10.2 |

Also reject on sight: emoji used as icons, stock illustration, more than one Kerala cue per screen, any cue on apply/cancel/compensation screens, copy from the avoid list (BRAND 2.5), default unthemed Material look (purple-tinted M3 surfaces, ripple, rounded FAB).

---

## 8. Dark mode (deferred, D16/D18)

Not built, no theme setting. To make a later dark set cheap, **all colours are referenced by semantic token, never by hex or `Colors.*`, and no component hard-codes lime/blue/paper.** The following token families must exist in the dark set (each with its own contrast table):

| Group | Tokens that need a dark value |
|---|---|
| Ground | `paper`, `card`, `sage`, `sagePressed`, `skeleton`, `disabledBg` |
| Text | `ink`, `ink2`, `muted`, `disabledFg` (the roles flip: light text on dark ground) |
| Lines | `hairline`, `edge`, `focusRing`, `focusGap` |
| Accent (seeker) | `lime`, `limePressed`, `limeTint`, `limeDeep` (lime becomes a stronger candidate for text on dark ground; verify separately) |
| Accent (employer) | `blue`, `bluePressed`, `blueTint`, `blueDeep` (blue on dark fails; employer needs a lighter blue for text and fills, about `#7FA2FF`, with dark label) |
| Button | `inkPressed`, main button fill/label (the graphite button inverts; seeker becomes lime fill with ink label) |
| Status | `success`, `warning`, `danger`, `info` and their tints (all need lighter text colours and darker tints) |
| Overlays | `scrim`, `scrimLight`, `pressOverlayOnLight`, `pressOverlayOnInk` (swap roles) |
| Illustration | Per-illustration palette variants (3 colours each) |
| Brand | Mark tile/slip variants (the graphite tile on a dark ground needs a hairline in `paper` at 30% or a lime ring) |

Also needed before shipping dark: AMOLED black option decision (D18 says graphite, not pure black), image/asset review (no raster assets with baked-in light backgrounds), a theme setting row in S11 with Light/Dark/System, and golden-image tests per theme. Implementation hook: `FmwTokens` is a `ThemeExtension<FmwTokens>` with `lerp`, so two token sets can be added without touching components.

---

## 9. Open items and risks for the founder / engineering

1. **Font gates G1 to G6 (2.1)** are unverified; Anek Latin is the first choice, Mukta then Roboto the fallbacks.
2. **Employer blue label contrast is 6.04:1.** Passes AA, below the 7 aim. Option `#1F4DBF` for about 7.5:1 if outdoor testing on the 720p phone at 30% brightness shows weak legibility. Change in one token.
3. **Lucide icon names** (`tent`, `spray-can`, `chef-hat`, `indian-rupee`) must be checked against the pinned release.
4. **Notification and monochrome launcher icon** need drawing by eye on the 24 dp grid; the geometry above is a starting point.
5. **The notched card painter** (5.3) must be profiled on the lowest phone; fallback is a plain rounded card with a dashed divider and no notches.
6. **Skeleton "low-RAM" detection** needs a tiny platform channel (`ActivityManager.isLowRamDevice`).
7. **`mark_d2.svg` replaces the cream-slip/turmeric-dot concept** with a lime slip and graphite dot because lime-on-cream dot is 1.2:1. BRAND 3.3 colour words are updated by this file; `docs/brand/mark.svg` is untouched.

---

## Appendix A: Token map to Flutter (for the generator)

| JSON path | Flutter target |
|---|---|
| `colors.light.*` | `FmwTokens` ThemeExtension fields; `ColorScheme`: `primary = ink`, `onPrimary = lime`, `secondary = lime`, `onSecondary = ink`, `surface = card`, `onSurface = ink`, `surfaceContainerLowest = paper`, `outline = edge`, `outlineVariant = hairline`, `error = danger`, `onError = card`, `scrim = ink` |
| `modes.seeker / employer` | `FmwMode` ThemeExtension resolved from the active mode |
| `typography.scale.*` | `TextTheme` mapping: displayPay -> displayMedium, title1 -> headlineMedium, title2 -> titleLarge, title3 -> titleMedium, body -> bodyLarge, secondary -> bodyMedium, label -> labelLarge, labelSmall -> labelMedium, caption -> labelSmall; payCard, timeValue, otp, overline, bodyStrong, secondaryStrong in `FmwTokens` |
| `spacing`, `radii`, `sizes` | `FmwSpacing`, `FmwRadii`, `FmwSizes` constant classes |
| `motion` | `FmwMotion` constants and `Curves` via `Cubic(a, b, c, d)` |
