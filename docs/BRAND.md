# Brand: Find My Work (FMW)

Version 0.1 | 2026-11-22 | Owner: Brand | Readers: founder, UI Designer, UI Finish-Gate Reviewer, copy writers
Sources: PRODUCT_SPEC.md (sections 1 to 3), UX_FLOWS.md (sections 1, 2, 11), DECISIONS.md (D5, D10, D16, D17).
Status: direction for review. Colour values here are candidates, not final tokens. The UI Designer turns the chosen direction into tokens (UX_FLOWS 11). The app name stays one config token (D10), so nothing in the app may hard-code "Find My Work"; this document uses it freely.

---

## 1. Positioning and emotional job

### 1.1 Positioning (one paragraph)
For young people in Kottayam who want paid work for a particular day, and for small employers who are one helper short, Find My Work is the free local board that shows what is open near you today or this week, with the pay, time and place stated up front. Unlike a WhatsApp group, nothing scrolls away and nobody asks "still available?"; unlike a job portal, it is built for a Saturday catering shift, not a career. Trust is the product: reliability, ratings, backups and a plain rule for what happens when plans change are what make it better than word of mouth.

### 1.2 The emotional job
The app is not "finding a job." It is **turning an uncertain day into a planned one, fairly.**

- **Seeker, 19, finds work for Saturday.** Feeling to create: *relief and quiet pride.* "I have somewhere to be, I know what I will earn, and nobody made me beg for it." It is the first time the phone has produced money for them. The accepted screen is a ticket they can show a parent: time, place, rupees. Not confetti; a steady "you are in."
- **Workshop owner, helper booked.** Feeling to create: *a held breath let out.* "One thing off my list. If he drops out I have a backup." It is the relief of a problem solved by a reliable system, not of being impressed. Calm, businesslike, specific.

Feelings we avoid: hustle, FOMO, "limited spots!" urgency, gamified streaks, shame for people who cancel or have low reliability.

### 1.3 What the brand is not
Not a career platform, not a gig-economy "hustle" brand, not a fintech, not a tech-startup "AI" product. It is a notice board with a conscience.

---

## 2. Personality, voice and microcopy

### 2.1 Five traits (is / is not)

| # | Trait | It is | It is not |
|---|---|---|---|
| 1 | **Straight** | Says the number first: "Rs 800, today 4 PM, 1.2 km." Admits bad news plainly and early. | Vague ("competitive pay"), euphemistic, hiding a rule in terms. |
| 2 | **Steady** | Calm under change. A cancel and an acceptance get different tones, both even. | Excitable, shouting, exclamation marks on everything, countdown pressure. |
| 3 | **Local** | Knows Thirunakkara from Nagampadam. Uses neighbourhood names, Rs, "today", "this Saturday". | Folksy theatre: forced Malayalam words, "Namaskaram!" banners, tourist-board Kerala. |
| 4 | **Fair** | Treats worker and employer as equals; names consequences with exact rupees and hours; never blames. | Siding with one party, guilt copy, shaming low reliability, legalese. |
| 5 | **Useful** | One clear next action per screen. Respects tight time, data and attention. | Chatty, cute, mascot-led, decorative, "Welcome back!" |

Character test: if the app were a person, it is the **elder cousin who runs a shop near the bus stand**: knows who needs help today, tells you straight, remembers if you showed up, never makes you feel small.

### 2.2 Voice rules
- **Reading level:** grade 5 to 6. Short words, one idea per sentence, average 8 to 10 words, hard cap 16. Active voice. Present or near-future tense.
- **English only for now (D5)**, but write so a later Malayalam translation is easy: no idioms, no jokes that need English wordplay, no sentences built from fragments glued in code. Full sentences per string; no string made by joining pieces. Numbers, times and names are variables inside whole sentences (ARB placeholders).
- **Lead with the fact:** pay, time, place, then the explanation.
- **Rupees:** write "Rs 800", not "800 rupees" or a long form; one style everywhere. Use the rupee sign only if the bundled font is verified to carry it on Android 8 and older.
- **Times:** "Sat 4 PM", "Tomorrow 9 AM", "in 3 hours". Never 24-hour clock, never "ASAP".
- **Distance:** exact premises "1.2 km"; approximate "about 4 to 6 km". Never invent precision.
- **Punctuation:** one exclamation mark allowed on Confirmed and Promoted only. No emoji in strings. No ALL CAPS except the tiny strip label "SAME-DAY WORK FOR YOU" style labels (and even those only in label type).
- **Address the user as "you".** Employers refer to workers by first name and initial ("Arun K."). Never "users", "candidates", "talent", "gig workers", "partners".
- **Say "job" and "worker", "employer" and "hiring"** consistently. Do not mix with "gig", "task", "shift" (except where an employer's own title says it).

### 2.3 Tone by moment

| Moment | Tone | Notes |
|---|---|---|
| Browsing, applying | Light, brisk | Reassuring on the number-sharing note. |
| Accepted, promoted | Warm, steady, one exclamation | The emotional high; a small arrival, not a party. |
| Waiting, standby | Hopeful but honest | "You are number 1" not "Good luck!" |
| Cancel, late cancel | Serious, calm, exact | Hours and rupees, no scolding. |
| Compensation owed | Neutral, businesslike | Amount, who, how. No threat language. |
| Reliability warning | Supportive | Describe the path back, never a number or a label that stings. |
| Errors | Plain and kind | What happened, what is safe, what to do. Never blame the user, never "Oops". |
| Empty states | Helpful, a little local | One action. No cute apology. |

### 2.4 Sample strings (20)
All checked to roughly grade 5 to 6. Placeholders in braces. These are starting points for the ARB file, not final copy; the founder can edit freely.

**Applying**
1. Apply button: `Apply`
2. Number-sharing note (K06): `Your number is shared only after you are confirmed and say you are coming.`
3. After send: `Sent. We will tell you when {employer} decides.`

**Accepted and waiting**
4. Confirmed, new employer (K19 title and body): `You are confirmed!` / `Tap below to say you are coming. Then you and {employer} can call each other.`
5. Confirmed, trusted employer: `You are confirmed. Be there {day} at {time}.`
6. After "Yes, I'm coming": `Good. {employer}'s number is open now. Use it only for this job.`
7. Standby: `You are number {n} on standby. If a spot opens, you get it.`
8. Promoted (K17): `A spot opened. You are in!`

**Still coming**
9. K16 title and body: `Still coming?` / `{job} starts {day} at {time}. Tell {employer} you are on your way.`
10. K16 helper under cancel: `Cancel before {deadline} and it counts as early.`

**Cancel and late cancel**
11. Worker, early (K13): `This is more than 24 hours away. A small drop in your reliability.`
12. Worker, late (K13): `This is less than 24 hours away. A bigger drop. {employer} may not find someone in time.`
13. Worker, excused: `This cancel did not affect your reliability.`
14. Employer late cancel (E11, under 8 hours): `You will owe each worker Rs {amount}. You pay them directly. You cannot post new jobs until they say they received it.`
15. Worker told the employer cancelled: `{employer} cancelled this job. No effect on your reliability.`

**Owed compensation**
16. Worker (K15): `{employer} owes you Rs {amount} because they cancelled late. You can call them until this is settled, for up to 7 days.`
17. Employer, E15: `You owe Rs {total} in total. Posting is paused until everyone shows Received.`

**Empty states**
18. Feed empty: `No jobs near you right now. Try a wider distance.`
19. My Posts empty: `No posts yet. Your first job is free and takes about a minute.`

**Errors**
20. Offline write: `No internet. Your details are still here. Connect and try again.`

**Bonus (reserved, use sparingly):** Reliability warning: `You have cancelled a few times lately. Attend your next jobs to build it back.` Server error: `Something went wrong on our side. Your work is safe. Try again.`

### 2.5 Words and patterns to avoid
- **Hustle talk:** hustle, gig, side hustle, earn big, unlock, supercharge, empower, seamless, revolutionary, "AI-powered", "smart", "magic".
- **Fake urgency:** "Hurry!", "Only 2 left!", "Don't miss out", countdown timers to apply. (Honest "2 spots left" as a fact is fine.)
- **Guilt and shame:** "You let them down", "Are you sure you want to abandon...", "bad reliability", "unreliable" (the label is "Low reliability" and only to employers, D17).
- **Legalese and tech talk:** "terms of service violation", "authentication failed", "invalid input", "null", "exception", "OTP" in user-facing text (use "code").
- **Fake friendliness:** "Oops!", "Whoops", "Welcome back!", "Hey there!", "Awesome!", "Let's get started!", "Yay".
- **Soft-lie words:** "Negotiable", "competitive", "flexible hours" in place of the actual number.
- **Gendered or age-tagged phrasing** in strings: "guys", "boys wanted", "freshers only" (legal risk, UX open question 11).
- **Tourist Kerala:** "God's Own Country", "Namaskaram" banners, backwater puns.
- **Blaming the user for an error** ("You entered the wrong number") when "That code is not right. Try again." works.

---

## 3. Name usage, wordmark, symbol, icon, tagline

### 3.1 Name
- Full name: **Find My Work**. Short form in tight places (notifications, icon label, app drawer under 12 characters): **FMW** is not allowed as the launcher label; the launcher label is "Find My Work" (12 characters including spaces, fits). FMW is for internal use and the monogram only.
- Always three words, capital F, M, W. Never "FindMyWork" in running text, never "Find-My-Work", never "FMW App".
- The name is a config token (D10). Wordmark and icon must therefore be built so the **symbol works without the name**, and the wordmark can be replaced by a text render of the config value if the founder renames.
- The phrase "my work" is the heart: it is the worker's own, but also the employer's ("find me someone for my work"). Do not lean on "my" as a gimmick (no "My" prefix on every feature).

### 3.2 Wordmark treatment ideas
Pick one in the design pass. All use a free-licence typeface bundled in the app (check licence and file size).
1. **Slip lock-up (recommended).** "Find My Work" set in a sturdy, slightly condensed grotesque, Semibold, tight tracking, in ink; the mark sits left, vertically centred on the x-height. Letter spacing +0 to +1%. All three words equal weight. Looks like the heading of a printed work slip.
2. **Stacked ticket.** "Find My" on line one, "Work" on line two in bold, left-aligned, with a single hairline rule between them that echoes the perforation. Used for splash and store graphics only; never in the app bar.
3. **Two-weight.** "Find My" in Medium, "Work" in Bold, same size. Emphasises the noun. Use only if the font pair looks even; otherwise fall back to option 1.
Rules: no gradient, no outline, no drop shadow, no italic, no lower-case-only. Minimum height 16 dp in the app bar. Clear space around the lock-up equals the height of the letter "W". The wordmark in the app bar is replaced by the **mode label** (Finding work / Hiring) on home tabs; the full wordmark appears only on splash, phone entry and store assets.

**Type candidates (verify licence, glyph coverage and APK size before choosing):**
- Display and headings: **Anek Latin** (Ek Type, Indian-designed, strong numerals) or **Mukta** Semibold. Both are open-licence families with Indian-aware proportions. Avoid Poppins, Inter, Montserrat and Space Grotesk as the identity face: they are the current default of generic app UI.
- Body and numerals: the same family's Regular, or **Noto Sans** to align with the later Malayalam fallback. Use tabular (fixed-width) figures for rupees, times and counts so columns line up.
- Pay is the largest text on a job card: it earns its own numeric style (Bold, tabular, slightly larger than the title).
- Later (Malayalam, deferred): pair with Noto Sans Malayalam, whose proportions sit comfortably next to either option.

### 3.3 Symbol concept: "the slip" (mark in `docs/brand/mark.svg`)
**Idea:** a **work slip**, the small torn-off ticket a shopkeeper hands you, with a **location dot on its stub**. It says three things with one silhouette: *a ticket (this job is booked for you)*, *a perforation (take it with you; also the nod to "ticket" in the UX brief)*, *a dot (a place near you)*. It echoes the brief's "ticket / work slip" job card, so the logo and the interface speak the same language.

**Construction (exact):**
- Square tile, 96 units, corner radius 22, filled in the brand primary (deep leaf green in Direction A).
- Slip: a rounded rectangle 56 wide by 44 tall (x 20 to 76, y 26 to 70), corner radius 4, in paper cream. Two semicircular notches of radius 5, one cut from the top edge and one from the bottom edge, both centred at x = 38. That is the perforation.
- A dotted vertical line (round dots, 2.5 stroke, 1 on / 5 off) joins the two notches at x = 38.
- On the left stub (x 20 to 38), a solid circle of radius 5 at (29, 48) in turmeric: the place, and the seeker colour.
- On the right body, two rounded bars in primary green: a long one (22 wide, y 39) and a short one (14 wide, y 51). They read as "job" and "pay" text on a slip, with the pay shorter.
- Optical rules: the dot never touches the perforation; the bars are 5 high, which survives at small sizes.

**Why it is distinctive:** it is not a pin, magnifying glass, briefcase, handshake, "F" in a circle or abstract blob, which are the symbols every job app uses. The notched ticket is also recognisable in grayscale and as a one-colour stamp.

**Versions:** full colour tile; one-colour (all ink or all paper) for stamps and receipts; slip-only (no tile) for in-app small uses; the tile without the dotted line below 32 px.

**Mode variants (optional):** the dot colour changes with mode: turmeric for seeker, teal for employer (Direction A). The slip and tile stay constant so the brand stays one thing.

### 3.4 App icon concept (must survive 48 px on cheap phones)
- Use the **tile at full bleed** inside the Android adaptive icon: green background layer, foreground layer = the slip with dot and bars. Keep the foreground inside the central 66% safe zone so round, squircle and teardrop masks all work.
- At 48 px the dotted line and the bars merge; **drop the dotted line below 64 px** and keep only: the notched cream slip, the turmeric dot, and **one** bar. Test list: 48 px, 36 px notification small icon (flat white silhouette of the slip, notches kept, no dot), and a grayscale 48 px.
- High contrast is not optional: cream on deep green is above 9:1 (section 4). Turmeric dot on green is above 5:1 so the dot does not vanish on a washed-out cheap LCD.
- Do not put the name or "FMW" text inside the icon. No gradient, no shadow baked in, no glossy highlight; the OS applies its own mask and elevation.
- Notification small icon: monochrome (alpha-only) slip with notches; this is a required Android asset and must be drawn separately, not the tile cropped.

### 3.5 Tagline options (short, plain)
1. **Work near you. Today.** (preferred: states the product and the time promise; five words)
2. **Find work for this week.** (literal; reads well in English-only pilot; weak emotionally)
3. **Fair work, close to home.** (leans on the fairness trait; "close to home" is warm and local)
Not recommended: anything with "gig", "hustle", "opportunity", "dream", "future of work". The tagline is for splash, store listing and posters; it never appears in the app chrome.

---

## 4. Colour direction

Not final tokens. Two candidate directions are given with a rationale, hex values, contrast checks and device behaviour. All ratios below were computed with the WCAG 2.x relative-luminance formula. Targets: body text and small text **AA 4.5:1 minimum, AAA 7:1 where the pair is a main reading pair**; large text (18 pt or 14 pt bold) 3:1; **UI component boundaries 3:1**.

### 4.1 Principles (apply to both)
1. **Light theme only in the pilot** (dark theme deferred, D16). Still, check how colours behave on AMOLED at low brightness because that is how many users run their phones to save battery.
2. **Warm, paper-like ground, not stark white.** Reduces glare on cheap LCDs and separates the app from the white-card-on-grey template look.
3. **Colour never carries meaning alone** (UX 11.5): every status is icon + word + shape. Colour is the third channel.
4. **Two accents, one per mode.** The primary brand colour is constant. The accent changes with mode: seeker and employer. The accent appears in the mode pill, the active tab, the primary button of that mode, the mode label, the slip dot, and the large ticket header; everything else is neutral. This is how users always know which mode they are in (UX 1.1).
5. **Bright accent colours are fills with dark text, not text colours.** A saturated mid-tone can be a button fill with ink text but fails as small text on paper; each direction provides a darker "text accent" for that.
6. **Status colours are muted and distinct from both accents.** Success, warning, error, info each have an icon and a word.
7. **Large flat areas of colour, sparingly.** Pay, time, place are the main characters (UX 11.1). Colour supports hierarchy; it is not decoration.
8. **No gradients on UI surfaces.** A single flat tonal step (tint) is the only variation.

### 4.2 Direction A: "Leaf and Turmeric" (recommended)
Source: banana-leaf green, turmeric yellow, kayal (backwater) blue-green, laterite and paper. Warm, grounded, edible-market colours of Kottayam kitchens, not tourist-board postcard.

| Role | Name | Hex | Notes |
|---|---|---|---|
| Brand primary | Leaf | `#0F4D3A` | Logo tile, key headings, wordmark on paper. |
| Seeker accent (fill) | Turmeric | `#F0A800` | Buttons, mode pill, slip dot. Always with ink text. |
| Seeker accent (text and icon) | Turmeric deep | `#7A4B00` | For small text, links, icons on paper. |
| Seeker tint | Turmeric wash | `#FCEBC2` | Selected chip, rescue strip ground. |
| Employer accent (fill and text) | Kayal | `#0F5A73` | Buttons, mode pill, slip dot. White text on it. |
| Employer tint | Kayal wash | `#DCEBF0` | Selected chip, E18 waiting ground. |
| Ground | Paper | `#FAF5EA` | App background. |
| Surface | Card | `#FFFDF8` | Cards, sheets (very small step above ground). |
| Ink (text) | Ink | `#1C1B18` | Titles, pay figures. |
| Ink secondary | Ink 2 | `#4A463E` | Body secondary. |
| Muted | Muted | `#6B6558` | Captions, hints, minimum size 14 sp. |
| Line | Line | `#E3DAC6` | Hairlines only; never the only boundary of an input. |
| Success | Confirmed green | `#1F6B33` | Always with a check icon and the word. |
| Warning | Amber | `#8A5200` | Late-cancel and compensation notices; icon + word. |
| Error | Crimson | `#B3261E` | Always with an icon and text. |
| Info | Kayal | `#0F5A73` | Same as employer accent; information is not a mode signal on seeker screens (use icon). |

**Contrast checks (A):**

| Pair (text on surface) | Ratio | Result |
|---|---|---|
| Ink `#1C1B18` on Paper | 15.8 | AAA |
| Ink on Card | 16.9 | AAA |
| Ink 2 on Paper | 8.6 | AAA |
| Muted on Paper | 5.3 | AA (not AAA; keep for 14 sp and above, never for amounts or deadlines) |
| Leaf on Paper | 9.0 | AAA |
| Paper on Leaf | 9.0 | AAA |
| Ink on Turmeric fill | 8.5 | AAA |
| Turmeric deep on Paper | 6.8 | AA (just short of AAA) |
| Turmeric deep on Turmeric wash | 6.3 | AA |
| Paper (white text) on Kayal | 7.1 | AAA |
| Kayal on Paper | 7.1 | AAA |
| Kayal on Kayal wash | 6.3 | AA |
| Success `#1F6B33` on Paper | 6.0 | AA |
| Warning `#8A5200` on Paper | 5.9 | AA |
| Error `#B3261E` on Paper | 6.0 | AA |
| Ink on Turmeric wash | 14.6 | AAA |

Fails to avoid (known, do not use):
- Turmeric `#F0A800` on Paper = 1.9: never as text, icon or border on paper. Use it only as a fill with ink text or beside an ink outline.
- Line `#E3DAC6` on Paper = 1.3: decorative only. Every input, button and card that needs a visible boundary uses Ink 2 or Leaf at 1.5 dp for a 3:1 boundary, or a tonal step plus an icon.

**Behaviour on AMOLED at low brightness:** the paper ground is a bright cream; at 20 to 30% brightness it stays readable and non-glaring because it is warm, not blue-white, but large cream areas on AMOLED use more power than dark. We accept this for the pilot (light theme only) and keep large dark areas limited to the logo tile and ticket header. Turmeric stays visibly yellow at low brightness (it does not fall to olive), which matters because dim AMOLED dulls deep greens and blues first. Leaf `#0F4D3A` is dark enough that on dim AMOLED it risks looking nearly black beside Ink; mitigation: do not rely on Leaf versus Ink distinction (they never carry different meanings), and use Leaf mainly at large sizes. Pure black is not used (avoids smearing on slow-refresh AMOLED when scrolling).

**Behaviour on cheap LCD (TN or low-end IPS, washed out, poor gamma, outdoor sun):**
- Pale tints (Turmeric wash, Kayal wash) can disappear; they are never the only selected indicator, always paired with a border change, check icon or bolder weight.
- Cream paper stays visible on poor panels; stark white can bloom.
- The 1.3:1 hairline will vanish outdoors: structure must not depend on it.
- Mid-tone accents (Turmeric fill, Kayal) hold hue on cheap panels better than light pastel or saturated neon. Ink text on turmeric at 8.5 survives sun glare.
- Test on at least one real 720p LCD phone at 100% and at 30% brightness before sign-off.

**Why it avoids "AI template" looks:** the ground is warm paper, not white and cool grey; there is no blue-to-purple anywhere, no gradients, no glow; the signature pairing of **turmeric on deep leaf** is rooted in a real Kerala context (kitchen, market) and is not a default Material seed colour; accent changes by mode, so screenshots without a logo are still recognisable (UX 11.3 last bullet); and large amounts of the screen are ink on paper with strict hierarchy rather than coloured cards.

### 4.3 Direction B: "Bus Board" (alternative)
Source: Kerala bus and auto-rickshaw signage, marigold (pookalam) and sign-painter's navy. Louder, more graphic, closer to transit wayfinding (UX 11.2 #2).

| Role | Name | Hex | Notes |
|---|---|---|---|
| Brand primary | Sign navy | `#14284B` | Logo tile, headings. |
| Seeker accent (fill) | Marigold | `#F26B1D` | Fills with ink text only (white text fails). |
| Seeker accent (text and icon) | Marigold deep | `#A8420A` | Small text and icons on paper. |
| Seeker tint | Marigold wash | `#FDE3D1` | Selected state ground. |
| Employer accent (fill and text) | Leaf | `#17614A` | White text on it. |
| Employer tint | Leaf wash | `#DDEFE7` | Selected state ground. |
| Ground | Chalk | `#F5F6F3` | App background (cooler than A). |
| Surface | Card | `#FFFFFF` | Cards and sheets. |
| Ink | Ink | `#0F1A2B` | Titles and pay. |
| Ink secondary | Ink 2 | `#3F4A5C` | Body secondary. |
| Muted | Muted | `#5F6978` | Captions. |
| Line | Line | `#D9DDD6` | Hairlines, decorative. |
| Success | Green | `#1F6B33` | Icon + word. |
| Warning | Amber | `#8A5200` | Icon + word. |
| Error | Crimson | `#B3261E` | Icon + word. |

**Contrast checks (B):**

| Pair | Ratio | Result |
|---|---|---|
| Ink on Chalk | 16.1 | AAA |
| Ink 2 on Chalk | 8.3 | AAA |
| Muted on Chalk | 5.1 | AA |
| Navy on Chalk | 13.5 | AAA |
| Ink on Marigold fill | 5.7 | AA |
| White on Marigold fill | 4.3 | Fail for small text; never use |
| Marigold deep on Chalk | 5.6 | AA |
| Marigold deep on Marigold wash | 5.0 | AA |
| White on Leaf | 6.8 | AA (below 7) |
| Leaf on Leaf wash | 6.2 | AA |
| Marigold on Chalk | 2.8 | Fail for text and 3:1 boundaries; outline with ink |
| Marigold on Navy | 4.8 | AA for large text and icons |
| Success, Warning, Error on Chalk | 6.0, 5.9, 6.0 | AA |

**AMOLED and cheap LCD:** marigold on navy is vivid and legible on AMOLED at low brightness; cool Chalk ground is crisper but blooms more on cheap LCDs and looks clinical beside warm skin tones. Marigold fill with ink text is harder to read in sun than turmeric (5.7 versus 8.5) and pairs poorly with the Warning amber in the same screen, a clash that needs extra care. The navy tile is more at risk of reading as "bank" or "government".

**Why it avoids AI-template looks:** no purple, no gradient, strong sign-painter geometry; but navy + orange is a very common "trust" palette in Indian fintech and logistics (it can read as a delivery or loan app), so it differentiates less on a crowded Play Store row.

### 4.4 Recommendation
**Recommend Direction A, "Leaf and Turmeric".**
- Higher contrast on the accent that carries the most weight (ink on turmeric 8.5 versus 5.7), which matters on cheap LCDs and in sun.
- Warm paper ground reduces glare and reads as stationery, matching the notice-board and work-slip idea (UX 11.2).
- More distinctive in the store: a green tile with a turmeric dot is not the navy/orange of fintech and delivery.
- Mode accents are clearly separate hues (yellow versus blue-green), so the mode is visible at a glance even to a user who ignores the label. In B, orange versus green is a weaker pair for red-green colour-vision deficiency; A's yellow versus teal is safer.
- Direction B stays as the fallback if the founder wants a louder, street-poster feel, or if user testing shows turmeric reads as "warning".

**Watch-outs for A:**
1. Warning amber `#8A5200` and Turmeric deep `#7A4B00` are near neighbours. Rule: amber is only ever shown with the warning icon and a word; turmeric deep is only text on a seeker surface. Never show both in one component.
2. Seeker mode fills turmeric: on the "Late cancel" sheet the seriousness comes from layout and copy, not colour; the primary button on that sheet is Ink or Leaf, not turmeric.
3. The employer accent Kayal equals the info colour. Info banners therefore carry the info icon and a heading word ("Note"). If testing shows confusion, change Info to a neutral Ink 2 with icon.

---

## 5. Kerala-rooted cues (used tastefully)

The principle: **Kerala shows up as precision and craft, not as costume.** One or two quiet cues per screen at most, none on transactional screens (apply, cancel, compensation). Local character comes from content first (UX 11.2 #3): real neighbourhood names, rupee amounts, realistic job titles.

### 5.1 Cues to use
1. **Place names as content.** Seed data, hint chips, empty-state examples and onboarding use real Kottayam places: Thirunakkara, Nagampadam, Baker Junction, Kanjikuzhy, Ettumanoor, Changanassery, Pala, Collectorate junction, Kumaranalloor. Cost: zero, impact: high. Never invent fake places or use a generic "Anytown".
2. **Kasavu line.** A thin double rule with a short gold dash at the centre, borrowed from the kasavu sari border, used as the divider on the **booking ticket (Confirmed)**, the splash screen and the store feature graphic. It is the *only* ornamental line in the app. Colour: Turmeric on seeker tickets, Kayal on employer tickets. Never as a page border; never repeated more than once per screen.
3. **Pookalam geometry as an illustration grid.** Spot illustrations (section 7) are built on a radial, petal-like construction: concentric rings and evenly spaced petals drawn with flat shapes. Used small, in the empty states and the mark of a completed job. Not a full-screen floral pattern.
4. **Material cues in the palette:** leaf green, turmeric, kayal blue-green, laterite as a texture word for the paper tone. The palette is the biggest and most subtle Kerala cue.
5. **Ticket and tea-shop paper.** The slip in the mark echoes the paper bill or chit of a tea shop. The job card is a work slip.
6. **Numerals and rupee care.** Pay figures are tabular, slightly oversized. Rs amounts are rounded to the nearest 50 in hint chips (Rs 700, Rs 800, Rs 1000), as they are actually said in the market.
7. **Typographic cue (later, with Malayalam).** When Malayalam is added, its rounded script is allowed to share the headline space with Latin without being shrunk. In the English-only pilot, no pseudo-Malayalam lettering.

### 5.2 Anti-clichés (do not)
- **No coconut palm silhouettes**, no sunset backwater with houseboat, no kathakali face, no elephant with caparison, no Theyyam figure, no Vallam Kali boat race illustration, no spice jars, no tourist-board teal waves.
- **No "Malayalam-style" English fonts** (pseudo-script lettering where Latin letters imitate Malayalam curves). They hurt legibility and read as costume.
- **No kasavu pattern as a repeating background** or full-screen texture; no gold gradient.
- **No Onam flower carpet as a full-screen hero**; no festival theming outside real festival periods, and even then only the splash.
- **No "God's Own Country" copy, no "Namaskaram" welcomes, no forced Manglish.** (Authentic local words appear later in Malayalam translation, not as English-UI decoration.)
- **No religious or community imagery** of any kind, which would exclude users. This includes lamps (nilavilakku), caps, symbols and festival-specific motifs. Cues must belong to everybody in Kottayam.
- **No caste, gender or age cues** in people illustrations (section 6).
- **No stock "Indian village" imagery**; Kottayam is a town with print, rubber, tourism, hotels and workshops. Show shops, kitchens and workshop benches.

---

## 6. Imagery and illustration rules

### 6.1 Photography
- **No stock photos in the pilot.** No photos of workers, employers or jobs (UX: seeker photos and job photos are deferred; initials avatars only). Category icons carry the job type.
- Store listing and posters (outside the app) may use **original photographs taken in Kottayam by the team, with written consent**, of real tea stalls, workshops, kitchens and hands at work. Faces are optional and only with consent. No stock people at laptops.
- Never imply endorsement or fake testimonials.

### 6.2 Spot illustration style
Used for empty states, error states, first-run helper cards, and the safety tips (S14). Used at small size, never as full-screen decoration.
- **Subject:** objects and hands at work, not generic faces: a tea glass and tray, a spanner on a workshop bench, a banana leaf and ladle, a cap and delivery bag, a shop shutter half open, a ticket being torn. If a person appears, show hands, backs, or a simplified figure with no distinguishing features. No facial detail.
- **Shape language:** flat geometric shapes, a single ink outline weight (2 dp at base size, same as icons), generous round-ended strokes, small deliberate imperfection (a slightly off-register offset, a hand-cut feel). Built on the pookalam radial construction where a composition needs a centre.
- **Colour:** at most **three** colours per illustration from the palette: Ink for outline, one accent (mode-specific: turmeric for seeker screens, kayal for employer screens), and a tint. No gradients, no shadows, no glows, no transparency effects.
- **Size:** about 96 to 120 dp wide, never larger than a third of the screen height. On low-end phones, draw as vector or tiny PNG; no animation beyond a single one-time reveal (under 300 ms); respect reduced-motion.
- **Tone by state:** empty = light, hopeful; error = calm, practical (object slightly out of place, not broken); cancel or compensation = **no illustration** (serious moments get type and numbers only); acceptance = the ticket graphic, not a celebration scene.
- **Not allowed:** blob backgrounds, floating abstract shapes, 3D clay people, isometric rooms, sparkles, robots, chat bubbles with a bot face, handshake icons, magnifying-glass-over-person, stock "teamwork" scenes.
- **Reuse:** one illustration set of about 10 pieces covers all empty and error states: no jobs nearby, no applicants yet, nothing in a segment, standby, no internet, server error, location off, couldn't send, page not found, success of a post.

### 6.3 Icon style
- **Grid and weight:** 24 dp grid, 2 dp stroke, round caps and joins, 2 dp minimum gap between strokes. Optical balance over geometry.
- **Style:** outline, with one filled "active" variant for tab bar selection. Not a duotone, not a gradient. The category icon set (11 categories, UX 2.5) is custom or drawn from one consistent set, not mixed from several libraries.
- **Meaning:** icons are concrete (a tray for catering, a spanner for workshop, a bag for delivery, a shutter for shop, a box for loading, a leaf for farm, a bucket for cleaning). Avoid abstract symbols the target users may not recognise.
- **Never emoji as icons**. Never an emoji in a heading.
- **Status icons** (Pending clock, Confirmed check, Standby hourglass, Done flag, Closed dash, Waiting lock) are part of the chip system and always shown with the word. Shapes differ as well as colours: round-ended chip for Confirmed, notched chip for Waiting, dashed-border chip for Standby.
- **Size:** icons at least 24 dp in the UI, 28 to 32 dp on cards; touch targets 48 dp regardless.
- **Lock affordance** (UX 11.5): one lock glyph, always the same, always next to the thing it locks ("Exact address after you are confirmed").
- **Image weight:** vector or tiny PNG; no raster over 20 KB per asset; test cold start on a 2 GB RAM phone.

---

## 7. Do and Don't list (checkable rules)

Ten rules, written so the UI Designer can design to them and the UI Finish-Gate Reviewer can pass or fail each one on a screenshot or string table. Each has a "Check" line.

| # | Do | Don't | Check (how a reviewer verifies) |
|---|---|---|---|
| 1 | **Lead every job card and detail with pay, then time, then place** in that order. Pay is the largest text on the card, bold, tabular figures. | Lead with the title, category art or employer name; hide pay in a details panel. | On every job card screenshot, the pay figure has the largest font size and is in the first or second line. |
| 2 | **Show every status as icon + word + shape** (Pending, Confirmed, Standby n, Done, Closed, Waiting, New, Low reliability). | Use colour alone, a coloured dot, or only a tint to show status. | Convert the screenshot to grayscale: every status is still distinguishable by icon, word and shape. |
| 3 | **Use only the approved palette tokens**: ink on paper for body; accent fills carry ink (Direction A) or white as the contrast table says. | Use turmeric (or any accent fill) as text or border on paper; use any gradient; use pure black or pure white as a page background. | Contrast tool run on each text and boundary pair: text 4.5:1 minimum, large text and component boundaries 3:1 minimum. No gradient fills in the DOM or widget tree. |
| 4 | **Colour the mode, not the page.** The accent of the current mode (turmeric for seeker, kayal for employer) appears on the mode pill, the active tab, the primary button and the ticket header only. | Put the mode accent on backgrounds, cards or large panels; mix both accents on one screen. | Seeker screens contain no kayal fills; employer screens contain no turmeric fills (the late-cancel sheet uses Ink or Leaf for its button). |
| 5 | **Give hierarchy: at least three distinct levels per screen** (primary fact, supporting facts, meta), with different size, weight or ink colour; cards for jobs, rows for settings, tickets for bookings. | Put every element in the same rounded white card with the same shadow; use identical card layouts for jobs, applicants and settings. | Screenshot test: a settings row, a job card and an applicant card are visibly different components; no screen is a single repeated card style. |
| 6 | **Use the type scale: body 16 sp, secondary 14 sp, minimum 12 sp; Semibold or heavier for titles, never Light or Thin.** Test at 1.0x and 1.3x font scale. | Use thin or light weights, grey text below 4.5:1, or body text under 14 sp (12 sp only for non-essential metadata). | Text style audit: no weight under Regular, no body under 14 sp, no truncation or overlap at 1.3x font scale. |
| 7 | **Write to grade 5 to 6: sentences of 16 words or fewer, active voice, Rs and 12-hour times.** Every string is a whole sentence with placeholders. Use the avoid-list in section 2.5. | Use exclamation marks beyond Confirmed and Promoted, emoji, "Oops", "Welcome back", "gig", "hustle", "unlock", "AI". | Run a readability check on the ARB file (target at most grade 6) and grep for avoid-list words; count exclamation marks (max 2 strings). |
| 8 | **Make serious moments serious**: late-cancel, compensation owed and reliability warnings have exact hours and rupees, no illustration, no celebration, a calm single primary action. Acceptance and promotion get the ticket moment. | Use confetti, mascots or illustrations on cancel or compensation screens; celebrate all states equally; show the same animation for accept and cancel. | Compare the K19 and K13 screenshots: different layout, tone, and motion. Compensation screens contain no illustration and show the exact rupee total. |
| 9 | **Custom components for the hero moments**: job card, status chips, ticket/booking view, cancel sheets, steppers with the cap line, mode switch, skeletons. Illustrations follow section 6: flat, three colours, ink outline, no people faces. | Ship default Material widgets for the hero moments; use stock art, 3D art, emoji icons, blobs or glassmorphism. | Strip the logo from the screenshot: the app is still identifiable. The component list from UX 11.5 is checked off with screenshots; a grep of assets finds no stock images. |
| 10 | **Treat honesty as a visual rule**: show the real number (spots left, pay, distance band, "Waiting", queue position), and show the rule before the action (24 h line, cap line, number-sharing note). | Use fake urgency, countdowns, shame labels, guilt confirmations ("Are you sure you want to let them down?"), or hide a consequence below the fold. | Each consequence (late cancel, compensation, number unlock) is visible on the same screen as its button without scrolling at 1.3x font scale. No countdown timer on any apply screen. |

Also an implicit rule for both reviewers: **one Kerala cue per screen at most**, and none on transactional screens (apply, cancel, compensation, payment).

---

## 8. Open brand questions for the founder (with defaults)

Defaults apply unless the founder changes them (same convention as DECISIONS.md).

| # | Question | Default |
|---|---|---|
| 1 | Which colour direction: A "Leaf and Turmeric" or B "Bus Board"? | **A.** |
| 2 | Is the name "Find My Work" final for the pilot, or do we need a shorter, more ownable name (check availability on the Play Store, trademark and domain)? The brand is built so the symbol works without the name (D10). | Keep "Find My Work" for the pilot; run a trademark and Play Store name check before public launch. |
| 3 | Tagline: which of "Work near you. Today.", "Find work for this week.", "Fair work, close to home."? | "Work near you. Today." |
| 4 | Does the founder accept the slip-with-dot mark? If not, a text-only wordmark must stand in for the splash and icon. | Accept the slip mark; refine with a designer on paper before the Play Store submission. |
| 5 | Should the mode accent show in the app icon (dot colour changes per mode)? Android does not support per-mode icons without activity aliases. | No. One icon, turmeric dot. Mode colour is in-app only. |
| 6 | Who owns the brand: does the founder want a visible founder or "from Kottayam" line on the splash screen and store page (builds local trust) or stay anonymous? | Show "Made in Kottayam" in small type on splash and store; name the founder in the Help screen only. |
| 7 | Currency style: "Rs 800" or the rupee sign? | "Rs 800" until the font is verified on Android 8 and 9 test phones. |
| 8 | Poster and offline presence: will employers and shops put up a QR poster (the notice-board idea)? If yes, a poster template should be designed in the same system. | Yes, one A4 poster template with the slip mark, tagline and a QR code, after the pilot starts. |
| 9 | Photography: any appetite for original photographs for the store listing (with consent), or illustrations only? | Illustrations only for the pilot; original Kottayam photos for store assets only. |
| 10 | Malayalam later: should the brand voice be translated by a professional writer, or by the founder with reviewers? Tone and the avoid-list must carry over. | Professional translator plus two native-speaking reviewers from the target age group. Reading level target stays grade 5 to 6 equivalent. |
| 11 | Should we ever show "Verified by Find My Work" on employers the founder met in person (D17)? It affects the visual badge system. | Not in the pilot UI to workers (UX: workers never see a "new" or "unverified" label). Employers see their own "Verified" status in Me only. |
| 12 | Festival moments (Onam, Vishu): any seasonal splash or greeting? | No seasonal changes in the pilot; revisit after Stage 1. |

---

## Appendix: assets and files
- `docs/brand/mark.svg`: the symbol, full-colour tile on a 96-unit grid, Direction A colours (Leaf tile, paper slip, turmeric dot). One-colour and notification versions to be drawn from the same geometry during the design pass.
- No other files are created by this document. Final colour tokens, type scale and component specs belong to the UI Designer (UX_FLOWS 11, BACKLOG slice 0 design foundation).
