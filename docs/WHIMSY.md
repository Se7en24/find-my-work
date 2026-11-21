# Whimsy and Delight Catalogue: Find My Work (FMW)

Version 0.1 | 2026-11-22 | Owner: Whimsy | Readers: UI Designer, Flutter developers, UI Finish-Gate Reviewer, copy writers, founder
Sources: BRAND.md (sections 1, 2, 5, 6, 7), DECISIONS.md (D5, D9, D13 to D18), UX_FLOWS.md (sections 2, 3, 11).
Relationship to other docs: DESIGN_SYSTEM.md (UI Designer, written in parallel) owns tokens, type, sizes and component specs. This file owns **behaviour**: when a moment fires, what it does, how it degrades. Tokens are referenced by name only (lime, ink, paper, blue, plus the D18 tints). If DESIGN_SYSTEM.md defines motion tokens, use its names; the durations here are the behavioural intent and win only where DESIGN_SYSTEM.md is silent. If the two disagree on a colour or size, DESIGN_SYSTEM.md wins; if they disagree on whether a moment exists or when it fires, this file wins. No app code is written here.

---

## 1. Principles: restrained, earned, honest

FMW is Straight, Steady, Local, Fair, Useful. Delight here means **a small, true acknowledgement of something that really happened**, never a nudge to do something. The elder cousin at the bus-stand shop does not throw confetti; he nods and hands you the slip.

Seven rules every moment must pass (the reviewer checks these, section 12):

1. **True.** A moment fires only on a state the server has confirmed (accepted, posted, promoted). Optimistic animation is allowed only in a visibly "pending" look and must reverse cleanly on failure. Nothing celebrates a guess.
2. **Earned and once.** Hero moments play once per state change per device (a local "seen" flag), not on every screen open. A list never replays old celebrations.
3. **Never pressure.** No streaks, points, badges, levels with numbers, leaderboards, countdowns, "X people are viewing", random rewards or variable-reward loops. Reliability has no number (UX_FLOWS 5) and stays that way.
4. **Never required.** Every moment is skippable by tapping, never blocks a next action, never delays a network call or a navigation. The animation follows the action; the action never waits for the animation.
5. **Asymmetric on purpose.** An acceptance and a cancellation must not feel the same (UX_FLOWS 11.3). Delight is rationed: the ticket stamp is the loudest thing in the app and it is quiet.
6. **Meaning never lives only in motion.** Every moment's meaning is also carried by words, an icon and a shape (BRAND 7 rule 2). Turn all animation off and the app loses charm, not information.
7. **Cheap.** Everything runs on a 2 GB RAM Android phone with a slow GPU and a washed-out LCD. No Lottie, no video, no GIF, no particle systems. Budget in section 10.

Character voice reminder (BRAND 2): grade 5 to 6 English, whole sentences, "Rs" amounts, 12-hour times, no "Oops", no "Welcome back", no emoji, **one exclamation mark allowed on Confirmed and Promoted strings only**.

### 1.1 Motion vocabulary (shared by all moments)

One small family, so the app moves like one thing.

| Name | Duration | Used for |
|---|---|---|
| tick | 80 to 100 ms | press feedback, chip state |
| base | 160 to 200 ms | most state changes, fades, swaps |
| settle | 240 to 300 ms | sheet content, one-time reveals, the slip tear |
| hero | 400 to 450 ms (hard cap) | the single biggest moment on a screen |

| Curve | Flutter | Use |
|---|---|---|
| enter | `Curves.easeOutCubic` | things arriving or growing |
| exit | `Curves.easeInCubic` | things leaving |
| move | `Curves.easeInOutCubic` | things travelling between two places |
| press | `Curves.easeOut` | press down; release uses `easeOutBack` only on the stamp (section 3, W04) |

Rules: only one hero per screen at a time; nothing loops except skeleton pulse and the refresh indicator, both capped (section 10); no bounce, no spring overshoot except the stamp; transforms and opacity only where possible (no animating layout size on large lists).

### 1.2 Three runtime modes (every moment defines all three)

| Mode | When on | What changes |
|---|---|---|
| **Full** | default | As specified. |
| **Reduced** | OS "remove animations" is on (`MediaQuery.disableAnimationsOf(context)`; also when the Android animator scale is 0) | No travel, scale, rotate, draw-on or pulse. State changes happen as an instant swap or a 0 to 120 ms opacity cross-fade at most. All words, icons, shapes and colours stay. Haptics stay (they are not motion) unless the OS vibration setting is off. |
| **Lite** | a session flag set automatically when the device cannot keep up (section 10.4), or when low battery or battery saver is detected (nice-to-have, section 13) | Same as Reduced for hero moments and skeleton pulse; simple fades and one-shot tick feedback kept. Lite is invisible to the user and never shown as a setting in the pilot. |

A single helper decides the mode for every widget (one place, one rule). Individual screens never test the OS flag themselves. This is the checkable core of "degrades gracefully".

---

## 2. Moment catalogue: onboarding and applying

Format per moment: **Trigger**, **Feeling**, **Interaction**, **Motion** (duration, easing), **Haptic**, **Sound** (default OFF in the pilot, section 8), **Copy**, **Reduced / Lite**, **Flutter**.

### W01 First-open welcome (S03 header, cold first launch only)
- **Trigger:** very first launch, on S03 (phone entry). UX_FLOWS 3.1 sends first launch straight to S03 and defers the S02 intro cards, so this is a header animation, not a new screen. Never again after the first successful sign-in.
- **Feeling:** "This is a real, local thing, not a startup." Calm recognition.
- **Interaction:** the slip mark draws itself: the slip outline traces in ink, the two perforation notches appear, then the dot drops into the stub and settles (the dot takes the seeker accent, lime fill with ink outline, per DESIGN_SYSTEM colourway of the mark). The wordmark and tagline "Work near you. Today." are already readable under it from frame one; only the mark animates. "Made in Kottayam" small type below (BRAND 8 Q6 default). The phone field is usable immediately; nothing waits.
- **Motion:** outline trace 300 ms `enter`, notches 120 ms, dot drop 180 ms `enter` with 6 dp travel. Total about 600 ms, hard cap 700 ms. Starts only after first frame; if the first frame is later than 1.5 s (slow cold start), skip straight to the end state.
- **Haptic:** none.
- **Sound:** OFF (none).
- **Copy:** tagline "Work near you. Today." and "Made in Kottayam." No "Welcome".
- **Reduced / Lite:** final mark shown at once, no trace, no drop.
- **Flutter:** one `AnimationController` driving a `CustomPainter` (outline as a `Path`, drawn with `PathMetric.extractPath`; dot as a circle with a `Tween<double>` offset). `RepaintBoundary` around the mark. Android 12+ system splash stays static (the mark icon); no animated splash. Subsequent launches: system splash, then home, zero animation.

### W02 OTP success (S04)
- **Trigger:** code verified by the server (auto-read or typed).
- **Feeling:** quiet relief; "that worked, I am in."
- **Interaction:** the six boxes fill left to right with the lime fill (lime is used as a fill with ink digits, never as text or border on light, D18), then the screen advances after a short beat. If the next screen needs a network call, the boxes hold the filled state, no spinner on top of success.
- **Motion:** fill stagger 40 ms per box, each 100 ms `enter`; hold 200 ms; navigate with the platform default route transition. Total before navigation about 440 ms; navigation is never blocked longer than that.
- **Haptic:** one `lightImpact` when the last box fills.
- **Sound:** OFF.
- **Copy:** none added. Screen reader announces "Code verified."
- **Wrong code (not delight, listed so it stays honest):** boxes show an ink 2 dp border and the plain line "That code is not right. Try again." The sideways shake in UX_FLOWS 3.7 is allowed at 2 cycles, 6 dp, 240 ms, no haptic, and is dropped entirely in Reduced and Lite. No humour.
- **Reduced / Lite:** all boxes switch to filled at once; no stagger.
- **Flutter:** `AnimatedContainer` per box with `Interval` delays from one controller, or a single painter. `SemanticsService.announce`. Haptic through one shared helper (section 9).

### W03 Apply tap: the slip tear (K06 Send button, K05)
- **Trigger:** worker taps "Send application" in K06.
- **Feeling:** light and decisive; "it left my hand."
- **Interaction:** the Send button is drawn as a slip (rounded bar with the two perforation notches and a dotted perforation line, echoing the brand mark). Two phases tied to truth:
  1. **On tap (pending):** the dotted perforation line draws across the button and the label becomes "Sending". The request fires immediately.
  2. **On server success:** the left stub tears along the perforation, slides up and out 12 dp while fading, and the body settles into a plain "Sent" state with an ink check icon. The sheet then shows the existing next-step text.
  If the request **fails**, phase 1 reverses (perforation retracts), the button returns to "Send application" and the plain error text appears. No tear, no "Sent" without success.
- **Motion:** phase 1 160 ms `enter`; phase 2 stub 260 ms `move` (translate -12 dp, rotate about -3 degrees, opacity 1 to 0), body settle 160 ms. Total from success to settled about 420 ms (hero cap). Sheet auto-closes only after the user has had at least 600 ms of the "Sent" state or taps; the status chip in My Jobs shows Pending (clock) regardless.
- **Haptic:** `lightImpact` at the moment the stub separates (success only). None on tap, none on failure.
- **Sound:** OFF.
- **Copy:** "Sent. We will tell you when {employer} decides." (BRAND sample 3). Number-sharing note unchanged.
- **Reduced / Lite:** no draw, no tear. Button swaps to "Sent" with a 120 ms cross-fade (Reduced: instant). Same copy, same check icon.
- **Flutter:** `CustomPainter` for the slip outline and dotted line; `ClipPath` with a `CustomClipper` for the two halves of the button; one `AnimationController` with two `Interval`s; `Transform.translate/rotate` on the stub (no `Opacity` widget over a large subtree, use the painter's alpha). Button label via `AnimatedSwitcher`. State machine: idle, sending, sent, failed (drives both visuals and semantics).

### W04 Accepted: a ticket stamped (K19 card, K09, push deep link)
- **Trigger:** employer accepts the worker as Confirmed (not Standby). First time the worker opens the Confirmed card or K19 after acceptance, once per booking.
- **Feeling:** quiet win; "I am in, and I can show this to my parent." Not a party.
- **Interaction:** the booking ticket (time, place, employer, Rs amount) is already on screen and readable. A stamp "Confirmed" (sentence case, bold, ink on lime fill, rounded rectangle with a 2 dp ink border, tilted about -3 degrees, with a deliberate 1 dp off-register second edge so it looks pressed, not printed) lands in the ticket header. The kasavu divider line (BRAND 5.1, one per screen) draws left to right under it. Contact buttons for trusted employers arrive after the stamp; for new employers the "Yes, I'm coming" button (W05) is the next action and the number stays locked (no fake unlock).
- **Motion:** stamp scale 1.15 to 1.0 over 220 ms using `easeOutBack` (the only overshoot in the app), 40 ms fade-in at start; kasavu line 300 ms `enter`, starts 120 ms after the stamp; total about 420 ms. Never repeats on later opens (seen flag stored per booking).
- **Haptic:** one `mediumImpact` on stamp contact (the only medium haptic in the app).
- **Sound:** OFF by default. If the Later sound option exists (section 8) this is the one "thock" cue.
- **Copy:** title "You are confirmed!" for new employers (BRAND sample 4) or "You are confirmed. Be there {day} at {time}." for trusted (sample 5). The stamp word is "Confirmed", no exclamation mark on the stamp.
- **Reduced / Lite:** stamp and kasavu line are simply present, no motion. Everything else identical.
- **Flutter:** `TweenSequence` on one controller for stamp scale; stamp is a small custom widget (`DecoratedBox` + `Transform.rotate`, static rotation, no per-frame rotation); kasavu line is a painter with a 0 to 1 progress. Screen reader: announce "Confirmed. {job}, {day} {time}." and skip the animation.
- **Employer mirror (E08 / E18):** when a new employer's worker taps "Yes, I'm coming", the worker's row changes from "Waiting" (hourglass) to "Said yes" (check) with the W05 unlock transition in blue. No stamp, no extra celebration.

### W05 "Yes, I am coming": the number unlocks (K19, K17 "I can come", K16)
- **Trigger:** worker taps "Yes, I'm coming" after accepting on a new employer; also the "I can come" on a promotion.
- **Feeling:** commitment made, trust extended both ways; "now we can talk."
- **Interaction:** the lock glyph on "Number unlocks when you say you are coming" opens (shackle lifts), the locked placeholder dissolves, and the employer's number with Call, WhatsApp and Directions slides in. The ticket now reads complete. The call buttons are real from the first frame they appear (nothing animates a button that cannot be pressed yet).
- **Motion:** shackle lift 180 ms `enter`; placeholder cross-fade 160 ms; buttons slide up 8 dp over 240 ms `enter` with 40 ms stagger. Total about 360 ms.
- **Haptic:** `selectionClick` when the lock opens.
- **Sound:** OFF.
- **Copy:** "Good. {employer}'s number is open now. Use it only for this job." (BRAND sample 6). No exclamation mark.
- **Reduced / Lite:** lock icon swaps to open-lock, buttons appear instantly (Reduced) or via 120 ms fade (Lite).
- **Flutter:** `AnimatedSwitcher` for the lock icon pair (two tiny vector icons, not a Rive/Lottie file); `AnimatedSlide` + `AnimatedOpacity` for buttons. Only on server success of the "coming" call; on failure the lock stays closed and the plain error line appears.

### W06 Still-coming prompt (K16, about 28 h before start)
- **Trigger:** K16 appears (push opens it).
- **Feeling:** a steady, respectful check-in, not a summons. Reassured that answering is easy and cancelling is honest.
- **Interaction:** a plain bottom sheet. The deadline line ("Cancel before {deadline} and it counts as early.", BRAND sample 10) is always visible. Tapping "Yes, I'm coming" draws a small ink check next to the job on the ticket and the sheet closes. There is no stamp, no celebration, no guilt on the other button.
- **Motion:** platform default sheet (about 250 ms); check draw 200 ms `enter`. Nothing else.
- **Haptic:** `selectionClick` on "Yes, I'm coming". None on "I cannot come" (that opens K13, a no-delight zone).
- **Sound:** OFF.
- **Copy:** "Still coming?" / "{job} starts {day} at {time}. Tell {employer} you are on your way." The "I cannot come" button is the same size and weight as the yes button; no countdown, no "Last chance".
- **Reduced / Lite:** check appears instantly.
- **Flutter:** standard modal bottom sheet restyled; check via small `CustomPainter` or an `AnimatedSwitcher` of two icons.

### W07 Backup promoted (K17)
- **Trigger:** worker was on Standby and a spot opened (D9.3). Push "A spot opened" opens K17.
- **Feeling:** a pleasant, slightly surprised "my turn", smaller than W04. Hopeful waiting paid off, without celebrating anyone else's cancellation.
- **Interaction:** the Standby chip (hourglass, dashed border, "#1") morphs into the Confirmed chip (check, round-ended). The queue number slides out. The mini stamp "Confirmed" lands (no kasavu line, smaller than W04). The address is now visible; buttons "I can come" and "I can't" follow the K17 rules.
- **Motion:** chip morph 240 ms `move`; mini stamp 180 ms `easeOutBack`; total about 300 ms.
- **Haptic:** one `lightImpact`.
- **Sound:** OFF.
- **Copy:** "A spot opened. You are in!" (BRAND sample 8, the second allowed exclamation). The text never says who cancelled.
- **Reduced / Lite:** chip swaps instantly; stamp static.
- **Flutter:** `AnimatedSwitcher` with a custom transition between two chip widgets (same size box, so no layout jump); stamp reuses W04 widget at a smaller scale. Fires once per promotion.

### W08 Job posted (E05 success)
- **Trigger:** employer taps Post and the server returns Published. **Not** shown if the post is held for review (E06): that screen is neutral and has no whimsy.
- **Feeling:** a held breath let out; "that was quick, it is up." Businesslike satisfaction.
- **Interaction:** the preview card, which already looks like the seeker's job slip, drops onto the "notice board" (the My Posts area) and the stub dot is stamped in blue (employer accent). The pay, time and place stay the largest text. Below: the plain next-step line.
- **Motion:** card settles 12 dp over 200 ms `enter`; dot scales 0 to 1 over 160 ms starting at 120 ms; total about 300 ms.
- **Haptic:** one `lightImpact`.
- **Sound:** OFF.
- **Copy:** "Posted. We will tell you when people apply." First post adds the one-time lead-time and compensation notes from UX_FLOWS 2.9 as plain text, not as part of the animation.
- **Reduced / Lite:** card and dot shown in final position at once.
- **Flutter:** `AnimatedSlide` + the same dot widget as the mark; `TweenAnimationBuilder<double>` for the dot scale.

---

## 3. Moment catalogue: empty states, waiting and feedback

Illustration rules (BRAND 6.2, repeated as a gate): flat, **at most 3 colours** from the palette (ink outline, the mode accent, one tint), 2 dp ink outline with round caps, slight hand-cut imperfection allowed, **no faces and no people at all** in these three, no gradients, no shadows, about 96 to 120 dp wide, never more than a third of screen height, vector or code-drawn, one one-time reveal under 300 ms, nothing loops. Seeker screens use lime and the lime tint; employer screens use blue and the blue tint (the shape is the same). Illustrations are decorative: excluded from the semantics tree, the words beside them carry the meaning.

### W09 Empty state 1: the half-open shutter ("no jobs nearby")
- **Where:** Feed with no jobs nearby, and "No jobs match these filters" (K02).
- **Spot illustration idea:** a small shop front in ink outline: a roller shutter rolled halfway up, the slat band filled lime tint with ink slat lines, the dark doorway left paper-coloured, and a blank notched slip hanging from the shutter handle (lime dot on its stub). Reads as "shut for now, may open soon". Colours: ink, lime, lime tint.
- **Feeling:** light, hopeful, plain.
- **Interaction:** slat band lifts 8 dp once on first show per session. The action button is the real next step.
- **Motion:** 240 ms `enter`, once.
- **Copy:** "No jobs near you right now. Try a wider distance." Button "Widen distance to 25 km". Filter variant "No jobs match these filters." / "Clear filters". (UX_FLOWS 3.6.) Egg EE02 shows after the user has already tried 25 km.
- **Haptic / sound:** none.
- **Reduced / Lite:** static illustration.
- **Flutter:** `CustomPainter` (or a tiny precompiled vector asset) with a single translate on the slat group; one `RepaintBoundary`.

### W10 Empty state 2: the bare notice board ("no posts yet", "no applicants yet")
- **Where:** employer My Posts empty and Applicants empty (E02, E08).
- **Spot illustration idea:** a notice board (rounded rectangle, ink outline, blue tint fill) with one round-headed pin in blue at the top and a single blank slip (notched edge, dotted perforation) hanging from it, nothing else. The pin echoes the slip dot of the mark. Colours: ink, blue, blue tint.
- **Feeling:** calm readiness; "put your first one up."
- **Interaction:** the slip swings about 3 degrees once and rests, as if just hung.
- **Motion:** 300 ms `enter` pendulum, once, no repeat.
- **Copy:** My Posts: "No posts yet. Your first job is free and takes about a minute." (BRAND sample 19). Applicants: "No applicants yet. Most jobs get replies within a few hours." (UX_FLOWS 3.6) with "Edit pay". Keep the latter only if the founder confirms the claim holds in the pilot; otherwise use "No applicants yet. We will tell you when someone applies."
- **Haptic / sound:** none.
- **Reduced / Lite:** static.
- **Flutter:** painter with one `Transform.rotate` around the pin point; `RepaintBoundary`.

### W11 Empty state 3: the tea glass on a tray ("nothing new yet")
- **Where:** Alerts empty, My Jobs segments empty ("Nothing here yet"), Standby empty ("Backups are told when a spot opens"). One drawing, different words.
- **Spot illustration idea:** a small tea glass sitting on a round tray, ink outline, the tea filled with the accent tint, two short steam lines above. Hands-free, no face. Colours: ink, accent (lime or blue by mode), tint.
- **Feeling:** unhurried; "nothing wrong, nothing to do."
- **Interaction:** steam lines draw upward once, then rest. No looping steam (battery).
- **Motion:** 300 ms `enter`, once.
- **Copy:** "Nothing new yet." (Alerts); "Nothing here yet." with "Find jobs" (My Jobs); "Backups are told when a spot opens." (Standby).
- **Haptic / sound:** none.
- **Reduced / Lite:** static.
- **Flutter:** two `Path`s with `PathMetric` extraction, driven by one controller.
- **Remaining set:** the other illustrations in the BRAND 6.2 set of about 10 (no internet, server error, location off, post success, etc.) are later work; for the pilot, error screens use the plain status icon only (see section 11).

### W12 Pull-to-refresh (K02, K08, E02, S09)
- **Trigger:** user drags the list down from the top.
- **Feeling:** responsive and honest; it does what it says.
- **Interaction:** as you pull, a short dotted perforation line (the brand slip) grows across the top, widening with the pull. At the release threshold the line becomes solid ink and ticks once. On release, a small ink dot travels along the line while loading. When done, the line closes up and the list updates in place. No fake spin, no "refreshing" more than the request lasts, no minimum fake delay.
- **Motion:** driven directly by pull distance (no easing needed while dragging); settle 160 ms `exit`; loading dot loop capped at 8 s, then replaced by the "Taking longer than usual. Retry" line (UX_FLOWS 3.5).
- **Haptic:** one `selectionClick` when the threshold is crossed (once per pull).
- **Sound:** OFF.
- **Copy:** none while refreshing. If nothing changed after three refreshes in a minute, see EE04.
- **Reduced / Lite:** a static dotted line and a 2 dp ink linear progress bar; no travelling dot.
- **Flutter:** `CustomScrollView` with `CupertinoSliverRefreshControl` (builder gives the pulled extent; works on Android) and a lightweight painter, or `RefreshIndicator` with a custom child if the sliver is not smooth on the reference phone. Painter repaints only when the pulled extent changes.

### W13 Loading skeletons (K02, K08, E02, K05)
- **Trigger:** first load or refresh with no cache. Cached content is shown first when it exists (UX_FLOWS 3.5), with the label "Updated 10 min ago".
- **Feeling:** "the page is coming and it is the shape I expect."
- **Interaction:** skeleton cards mirror the real job card hierarchy: the pay block is the largest, then time, then place, then meta line. Maximum 4 cards. Tone is sage chip colour on paper, no shimmer sweep.
- **Motion:** one gentle opacity pulse for all blocks together, 1200 ms `easeInOut`, between 0.6 and 1.0. Stops after 8 s when the retry line appears (it never pulses forever).
- **Haptic / sound:** none.
- **Copy:** none. After 8 s: "Taking longer than usual. Retry" (existing).
- **Reduced / Lite:** static, no pulse.
- **Flutter:** one `AnimationController` for the whole list driving a `ColorTween` read by a `CustomPainter` or by a single `FadeTransition` on a `RepaintBoundary` group; never one animation per card; no shimmer package. Respect `TickerMode` so it stops when the tab is hidden.

### W14 Rating thanks (K10, E13)
- **Trigger:** rating submitted.
- **Feeling:** "done, that was useful, not a big deal." No reward for a high score, no sting for a low one.
- **Interaction:** the chosen stars stay lit as a fixed ink row; the form folds into a one-line receipt. **Identical for 1 star and 5 stars.** The text explains the hidden window honestly.
- **Motion:** form collapses 200 ms `move`; text fades in 120 ms.
- **Haptic:** `selectionClick` on each star tap; `lightImpact` on submit.
- **Sound:** OFF.
- **Copy:** "Thanks. Your rating stays hidden until they rate you, or for up to 7 days." (matches UX_FLOWS 2.15). Egg EE06 may replace the second sentence.
- **Reduced / Lite:** instant swap.
- **Flutter:** `AnimatedSize` is avoided on large trees; use `AnimatedSwitcher` between the form and the receipt in a fixed-height container.

### W15 Reliability level up: back in good standing (S16)
- **Trigger:** the worker's state improves (for example Low or Limited to Good standing, or New to Good after enough scored events, D13) **and** they open S16 or the status-change notification. Never shown mid-task as a toast.
- **Feeling:** quiet recognition; "turning up counts." Supportive, never a score.
- **Interaction:** the position marker on the five-step meter (New, Good, Low, Limited, Paused; no numbers) slides to the new step and the step label turns bold. One supportive line. No badge, no points, no "level" word.
- **Motion:** marker move 300 ms `move`.
- **Haptic:** one `lightImpact`, only if S16 is on screen.
- **Sound:** OFF.
- **Copy:** "You are back in good standing. Thanks for turning up." For New to Good: "You are in good standing. Keep turning up." No exclamation mark.
- **Reduced / Lite:** marker jumps to the new step.
- **Flutter:** `AnimatedAlign` or `TweenAnimationBuilder` for the marker; the meter is a custom painter shared with the static state.
- **Not mirrored for decline:** a drop in reliability uses supportive static copy in a no-delight zone (section 11), never a reversed animation.

---

## 4. Six micro-interactions on controls

All are state feedback first, personality second. Each is under hero length, uses `tick` or `base` timings, and degrades to an instant state change.

| ID | Control | Interaction (plain words) | Motion | Haptic | Reduced / Lite | Flutter |
|---|---|---|---|---|---|---|
| M1 | Primary button (ink button, lime label) | Pressing shrinks the button slightly and the fill steps one tone darker; release returns. No ripple blob. Disabled state is greyed, with the reason as a line under it when it is not obvious. | Down 80 ms `press` to scale 0.98; up 120 ms `enter` | none | colour step only, no scale | `AnimatedScale` + `AnimatedContainer`; set `splashFactory: NoSplash` and draw the pressed state yourself |
| M2 | Filter and choice chips | On select, a lime fill wipes in from the left and a check icon appears before the word (fill is never the only signal); deselect reverses. | 140 ms `enter` | `selectionClick` | instant fill + check | `AnimatedContainer` with width-factor fill via `ClipRect` or `AnimatedAlign`; no per-chip controller |
| M3 | Needed and Backups steppers (E03) | The number rolls up or down with a short vertical slide. The "people booked" line updates in step. At the cap, the + stays disabled and the cap line gently turns bold for 160 ms, no shake. If Backups drops by itself, the inline note fades in and is read out by the screen reader. | digit roll 120 ms `enter` (8 dp); note fade 160 ms | `selectionClick` on a valid change only | digits swap, note appears | `AnimatedSwitcher` with slide transition, tabular figures so width never jumps; `Semantics(liveRegion: true)` |
| M4 | Mode switch (Finding work / Hiring) | After choosing, the mode label slides across 12 dp and the accent changes lime to blue (or back) in the mode pill, active tab and primary button together, so the user sees which mode they are in. Nothing else on the page changes colour (BRAND 7 rule 4). | 200 ms `move` | `selectionClick` | instant swap | one `AnimatedTheme`-style swap limited to the accent token (not a full theme rebuild animation); `AnimatedSwitcher` for the label |
| M5 | Bottom tab bar | The active tab icon sits on a lime pill that grows from the centre; the label turns bold. Unselected tabs stay outline, selected is the filled variant (BRAND 6.3). | 160 ms `enter` | none (a plain tab tap) | pill appears instantly | `AnimatedContainer` (width and colour) on the icon background; no ink splash |
| M6 | Lock affordance (the lock glyph next to "Exact address after you are confirmed" and "Phone number: shared once you are confirmed") | Tapping the lock wiggles the shackle once and opens a one-line plain explanation of when it unlocks and why. It teaches the rule; it never nags. | wiggle 200 ms, line fade 160 ms | `selectionClick` | no wiggle, line appears | tiny `AnimatedRotation` on the shackle part; short `Tooltip`-like inline text (not a dialog) |

---

## 5. Copy easter eggs and microcopy (10 lines, brand voice)

Rules for all ten: they live in ARB strings (D5), are whole sentences, need no wordplay to translate, never appear on transactional or no-delight screens (apply, cancel, compensation, money, report), appear at most once per device per day unless stated, are never required to find, and carry no sound or animation. No exclamation marks. Kottayam is used as content (real places, real habits), not as costume (BRAND 5.2). Facts about places or the team are checked by the founder before release.

| ID | Where and when | Line |
|---|---|---|
| EE01 | Help screen, version row tapped 7 times | "Made in Kottayam, for Kottayam. Write to us if something is not right." |
| EE02 | Feed empty after the user already chose 25 km | "25 km is wide. It reaches Changanassery and Ettumanoor. Check the bus fare before you apply." |
| EE03 | First feed open of the day between 4 AM and 6 AM | "Up early? The rubber tappers are already out. Check your job time twice." |
| EE04 | Pull-to-refresh used three times in a minute with no change | "Same list as a minute ago. New jobs show up when employers post them." (honest, discourages compulsive refreshing) |
| EE05 | Area picker (S08) helper, always shown, not hidden | "Pick the junction nearest you: Collectorate, Baker Junction, Nagampadam or Thirunakkara." |
| EE06 | Rating thanks (W14), alternate second sentence | "Thanks. Honest ratings help the next person decide." |
| EE07 | First completed job card in Done | "First job done. That one is yours to keep." |
| EE08 | Employer, first post is live | "Posted. Replies come as alerts, so you can keep working." |
| EE09 | Alerts empty between 10 PM and 5 AM | "Quiet night. Anything new will be here." |
| EE10 | Job detail when the distance is under 1 km | "Under 1 km. You can walk it." |

---

## 6. Moment-to-screen map

| Moment | Screens |
|---|---|
| W01 | S03 |
| W02 | S04 |
| W03 | K06 (K05 CTA) |
| W04 | K19, K09, K08 Confirmed card |
| W05 | K19, K17, K09 |
| W06 | K16 |
| W07 | K17 |
| W08 | E05 |
| W09, W10, W11 | K02, K08, S09, E02, E08 |
| W12, W13 | K02, K08, E02, S09 |
| W14 | K10, E13 |
| W15 | S16 |
| M1 to M6 | global controls |

---

## 7. Accessibility and inclusion (applies to every moment)

- Every animation is decorative. State changes are announced once through the platform announcement API ("Sent.", "Confirmed.", "Number unlocked."), and decorative graphics are excluded from the semantics tree.
- Reduced mode follows the OS setting with no in-app toggle needed. Lite mode is automatic and silent.
- No flashing; no element changes more than 3 times a second (no strobe, even on skeleton pulse).
- Stamp text tilt is at most 3 degrees and never rotated further, so it stays legible at 1.3x font scale; layout must not clip or overlap at 1.3x (BRAND 7 rule 6).
- Colour is never the signal: icon + word + shape (BRAND 7 rule 2). Lime is a fill with ink text, never text or border on light surfaces (D18, 1.2:1).
- Humour is plain and translation-safe (Malayalam later, D5). No religious, caste, gender or festival cues. No faces and no people in illustrations.
- Touch targets stay 48 dp; animations never move a target while a finger is on it.
- Screen reader order is unchanged by moments; focus is not stolen by an animation.

---

## 8. Sound policy

- **Pilot default: no in-app sound at all.** Workers use phones in buses, shops and kitchens; unexpected sound is noise, and silent phones are the norm. No sound is the honest, cheap, battery-safe choice.
- **Push notifications** use the system default notification sound on the system channel. No custom sound files, no per-event jingles. Importance is set by Android channel (decision for the notifications slice): time-critical (Confirmed, Promoted, Still coming?, cancelled by employer, compensation) on a default channel; everything else on a low channel.
- **Later (not pilot):** a Settings row "Sounds", **off by default**, enabling three optional cues of 0.4 s or less and 8 KB or less each: W04 stamp "thock", W07 soft tick, W08 pen-click on post. Never on errors, cancels, no-shows, money, reliability warnings, loading or taps.
- Rules whenever sound exists: never autoplay; never play when the phone is on silent or vibrate, during a call, or while other media plays; never loop; never be the only signal; no voice; no spoken Malayalam placeholders.
- Zero-asset alternative if founder wants a tap sound later: the platform's own click via `SystemSound`, still off by default.

---

## 9. Haptic policy

- **API:** `HapticFeedback` only: `selectionClick` (small ticks), `lightImpact` (a thing was done), `mediumImpact` (one use, the stamp). **Never** `heavyImpact` or `vibrate` (no long buzz).
- **Where:** commit moments (W02 last box, W03 stub tear on success, W04 stamp, W05 lock open, W07 promoted, W08 posted, W14 rating submit) and selection ticks (M2 chip, M3 stepper, M4 mode, M6 lock, W12 refresh threshold, star taps).
- **Where never:** errors, failures, warnings, cancel and late-cancel screens, compensation, no-shows, reports, deletion, scrolling, any repeated or timed event, any push receipt (OS decides).
- **Caps:** one haptic per user action; a global debounce so no two fire within 300 ms; a moment that replays does not re-fire its haptic.
- **Respect:** follows the OS "touch vibration" setting; a Reduced-motion user still gets haptics unless the OS has vibration off. An in-app "Vibration feedback" switch is Later (nice-to-have if testers ask).
- Haptics are never the only signal of anything.

---

## 10. Performance budget (checkable)

Reference device for sign-off: a 2 GB RAM, 720p Android phone on Android 8 to 10 with a slow GPU class, running a **profile build** (never debug). If the founder has a cheaper phone in hand, use that.

### 10.1 Cost per moment
- **Per-frame work added by any moment:** target at most 2 ms UI plus 2 ms raster on the reference device beyond the screen's idle cost; the animation must keep the frame under the 16.7 ms budget at 60 Hz, and on the reference phone no frame during a moment may exceed 32 ms, with no more than 2 such frames in a row.
- **One hero at a time per screen.** At most 2 independently animating layers at once (for example stamp plus kasavu line in W04).
- **Duration cap:** hero 450 ms; nothing but W01 (700 ms) exceeds it; no moment blocks navigation or input.
- **Banned:** `saveLayer`-heavy constructs (large `Opacity`, `ShaderMask`, `BackdropFilter`, `ColorFiltered` over big subtrees), animated shadows or blur, animating layout size over long lists, `ListView` children each owning a controller, Lottie, Rive, video, GIF, particle systems, confetti, Skia shader warm-up hacks as a crutch.
- **Prefer:** `CustomPainter` with a `Listenable` repaint source, `RepaintBoundary` around each painter, implicit animations (`AnimatedContainer`, `AnimatedSwitcher`, `AnimatedScale`, `TweenAnimationBuilder`), `AnimatedBuilder` with a cached `child`, transforms and opacity only.
- **Disposal:** all controllers disposed; `TickerMode` stops tickers on hidden tabs and routes.

### 10.2 Assets
- Illustrations and glyphs are code-drawn paths or precompiled vectors. Each illustration at most about 40 path segments; each raster, if any, at most 20 KB (BRAND 6.3); total whimsy assets (illustrations, glyphs, any sound later) at most 100 KB in the APK. No new package is added only for animation. If a vector package is used for illustrations, it must be justified in the architecture notes.

### 10.3 Battery
- **No always-running animation.** The only loops are the skeleton pulse (stops at 8 s or when off-screen) and the refresh dot (stops when the request ends or at 8 s). Steam, swings and tears are one-shot.
- No animation runs while the app is in the background, the screen is off, or the tab is hidden.
- No wakelocks, no timers for decoration, no GPS or sensors for delight. Easter-egg time checks (EE03, EE09) read the clock once when the screen builds.
- Haptics are single, short, and capped (section 9).
- Targets to measure in profile mode on the reference phone: idle screen shows 0 frames drawn per second; each hero moment finishes in its stated duration with the jank limits above. A reviewer records a DevTools performance capture for W03, W04 and W12 per slice.

### 10.4 Auto-degrade to Lite
- During a hero moment the app samples frame timings (`SchedulerBinding.addTimingsCallback`). If 5 or more of the last 60 frames take over 32 ms on a moment, set the session flag Lite (stored in preferences for the next launch, re-evaluated weekly). In Lite, hero moments become instant state swaps and loops stop. This protects the weakest phones without a settings screen.
- Testing rule: every moment must be demonstrated in Full, Reduced and Lite in the review pack.

---

## 11. NO-delight zones and the tone to use instead

**Principle:** if the screen involves someone's loss, a rule being enforced, money owed or paid, a person's safety or their data, the app drops all personality except clear, kind wording. These are moments where fun would feel like mockery, and where the Fair trait matters most (BRAND 2.3, 7 rule 8).

### 11.1 The zone list

| Zone | Screens |
|---|---|
| Worker cancel and late cancel | K13, K18 decline, the "Spot cancelled" result |
| Employer cancel, un-accept and removal | E11, E14, worker notice "cancelled by employer" and "removed" |
| Compensation owed and paid | K15, E15, E16 (posting blocked), "I paid", "I received it", "Not received yet" |
| Any money question | K14 "I was paid" and "Not yet" (a plain tick, no stamp, no animation), pay-below-floor warning |
| No-show and attendance | E12 "No-show", worker dispute |
| Reliability declines | S16 warnings, Limited, Paused banners, "Low reliability" tags |
| Errors (all kinds) | offline, server error, OTP wrong, job filled while applying, held-for-review (E06), under-18 block, suspended account |
| Report, block, safety | S12, S13, "I feel unsafe" reason, S14 safety tips |
| Delete account and permanent actions | S15, any destructive confirm |
| Ratings of 1 or 2 stars | report-a-problem shortcut; thank-you is the neutral W14 |
| Standby and "Not selected" outcomes | rejection and closed-job notices stay neutral; no sad art, no cheer |

### 11.2 What "no delight" means (all must hold)
- No illustration beyond the plain status icon (BRAND 6.2: cancel and compensation show no illustration). Errors use the status icon and words only in the pilot; no mascot, no object-out-of-place art.
- No animation beyond the platform default route and sheet transitions and a 120 ms fade. No stamps, no draws, no morphs, no tear. Reduced and Lite look identical to Full on these screens.
- No haptic, no sound.
- No humour, no wordplay, no easter eggs, no emoji, no exclamation mark.
- No second-person guilt, no "Are you sure you want to let them down?", no urgency ("Hurry", countdowns), no blame (BRAND 2.5).
- Buttons have plain, equal-weight labels that say exactly what happens: "Keep my spot" and "Cancel my spot", never "Never mind, let's go back" or "Send to the digital void". Destructive buttons are Ink or the quiet style, not lime or blue celebratory fills.
- Exact numbers up front: hours, rupees, who, when, what happens next, all visible without scrolling at 1.3x font (BRAND 7 rule 10).

### 11.3 Tone to use instead
Structure every line as: what happened, what it means in hours or rupees, what you can do. Calm, even and specific, the elder cousin saying it straight and not looking away.

| Situation | Tone | Example (from BRAND samples where available) |
|---|---|---|
| Worker late cancel | serious, calm, exact | "This is less than 24 hours away. A bigger drop. {employer} may not find someone in time." |
| Worker excused cancel | neutral, kind | "This cancel did not affect your reliability." |
| Employer cancelled on worker | neutral | "{employer} cancelled this job. No effect on your reliability." |
| Compensation owed (worker) | businesslike | "{employer} owes you Rs {amount} because they cancelled late. You can call them until this is settled, for up to 7 days." |
| Compensation owed (employer) | businesslike, no threat | "You owe Rs {total} in total. Posting is paused until everyone shows Received." |
| "I was paid" answered | plain | a plain check and "Thanks. We have noted it." No celebration. |
| Reliability warning | supportive, path back | "You have cancelled a few times lately. Attend your next jobs to build it back." |
| Error | plain and kind | "Something went wrong on our side. Your work is safe. Try again." / "No internet. Your details are still here. Connect and try again." |
| Not selected | neutral | "Not selected for {job}." |
| Report or block | respectful, private | "Thanks for telling us. We will look at this." (no detail about the other person) |
| Delete account | clear, not guilt | exact list of what is deleted and the 7-day grace, no "We are sorry to see you go" |

---

## 12. Review checklist (for the UI Finish-Gate Reviewer)

A moment passes only if every item is yes. Run per slice with screenshots or a short screen recording on the reference phone, in Full, Reduced and Lite, at 1.0x and 1.3x font scale.

1. Fires only on a server-confirmed state, and reverses cleanly on failure (W03, W05, W08).
2. Plays once per state change per device; reopening the screen does not replay it.
3. Never delays an action or a navigation; can be skipped by tapping.
4. Duration at or under 450 ms (W01 at or under 700 ms); curves from section 1.1.
5. Meaning also present as words + icon + shape with animation off (grayscale test).
6. Reduced and Lite versions exist and are verified instant and complete.
7. No moment on a no-delight screen (section 11.1); grep animations list against that screen list.
8. Haptic matches section 9 exactly; no haptic on errors or money; no sound anywhere in the pilot.
9. Illustrations: 3 colours max, ink outline, flat, no faces or people, decorative-only semantics.
10. Copy: grade 5 to 6, whole sentence, no avoid-list words, exclamation mark only on Confirmed and Promoted strings; easter eggs match section 5 and are not on transactional screens.
11. No loops other than the two capped ones; no Lottie, video, GIF, confetti, shimmer package.
12. Profile-mode capture shows no frame over 32 ms on the reference phone during the moment, and idle frames at zero afterwards.
13. Accepted vs cancel comparison: screenshots of W04 and K13 are visibly different in layout, tone and motion (BRAND 7 rule 8).
14. Strip the logo: the stamp, slip tear and notice-board art still make the app recognisable (BRAND 7 rule 9), with no copy of generic Material ripples or default spinners on the hero moments.

---

## 13. Priority table

Must-have means ships with the pilot (Stage 1 slices) because it carries an essential feeling or a safety rule. Nice-to-have is added if time allows within the pilot or right after. Later is not built until after the pilot.

| Item | Moment | Priority | Why / note |
|---|---|---|---|
| Motion helper with Full / Reduced / Lite, OS flag support | all | **Must** | Everything depends on it; cheap to build first. |
| Haptic helper with debounce and the section 9 rules | all | **Must** | One place enforces the policy. |
| No-delight zone enforcement (section 11) and review checklist (section 12) | zones | **Must** | The fairness promise; cheap, mostly restraint. |
| W03 Apply slip tear | K06 | **Must** | Hero moment 1 (UX_FLOWS 11.4); brand mark made behaviour. |
| W04 Accepted ticket stamp | K19, K09 | **Must** | Emotional high point; ticket is also screenshot-friendly. |
| W05 Yes I am coming unlock | K19, K17 | **Must** | Hero moment 2; makes the locked-to-unlocked rule feel fair. |
| W07 Backup promoted (mini stamp and chip morph) | K17 | **Must** | Part of the same hero; D9. |
| W08 Job posted | E05 | **Must** | Hero moment 3, employer payoff. |
| W09, W10, W11 Three empty-state illustrations (one-time reveal can be static first) | empties | **Must** (static art); reveal motion Nice | Required for a distinct, not generic, look. |
| W13 Loading skeletons (static first, pulse nice) | feeds | **Must** | UX_FLOWS 3.5 requires skeletons. |
| W12 Pull-to-refresh, basic honest indicator | lists | **Must** (basic); brand painter Nice | Functional first. |
| W02 OTP success | S04 | **Must** (simple fill and one haptic) | Cheap, first impression. |
| W14 Rating thanks (text receipt) | K10, E13 | **Must** (text and swap); stagger Nice | Honest explanation of the hidden window. |
| M1 button, M2 chip, M3 stepper, M5 tab | controls | **Must** | Needed anyway; ensures not default Material (UX 11.5). |
| W01 First-open welcome (animated mark) | S03 | Nice-to-have | A static mark ships as Must; animation is polish. |
| W06 Still-coming check draw | K16 | Nice-to-have | The prompt itself is Must; the draw is polish. |
| W15 Reliability level up marker slide | S16 | Nice-to-have | S16 is Must; motion is polish. |
| M4 mode switch accent animation | global | Nice-to-have | The switch is Must; the animation is polish. |
| M6 lock tap explanation | K05, K19 | Nice-to-have | The lock text is Must; tap-to-explain is polish. |
| EE01 to EE10 easter eggs | various | Nice-to-have (EE05, EE10 useful, add early) | All are ARB strings, almost free; founder reviews facts. |
| Profile-mode capture per slice for W03, W04, W12 | all | Nice-to-have | Can be made Must if jank appears on the reference phone. |
| Auto Lite (frame-timing detection) | all | Nice-to-have | Must if the reference phone fails the jank limit. |
| Battery-saver detection to force Lite (platform channel) | all | Later | Needs a native bridge. |
| In-app "Vibration feedback" switch | S11 | Later | OS setting is respected in the pilot. |
| Sounds (3 optional cues, off by default) | S11 | Later | Pilot has no sound at all. |
| Remaining illustration set (about 10 pieces: no internet, server error, location off, etc.) | errors | Later | Pilot errors use the plain status icon only. |
| Shareable ticket image (a screenshot-friendly confirmed ticket is Must; an export or share button is Deferred in UX_FLOWS 13) | W04 | Later | |
| Malayalam versions of the egg lines and microcopy | all | Later | D5; professional translator plus reviewers (BRAND 8 Q10). |
| Festival or seasonal moments | all | Not planned | BRAND 8 Q12: none in the pilot. |
| Streaks, points, badges, levels, leaderboards, confetti, mascots | n/a | **Never** | Violates Fair, Steady and Useful. |

---

## 14. Open questions for the founder (defaults apply)

1. Is the "kasavu divider" and "stamp" pairing on the ticket acceptable, or should the ticket be completely plain? Default: stamp plus kasavu on W04 only (BRAND 5.1 already approves the divider on the booking ticket).
2. May the app say "Made in Kottayam" on the splash and in EE01, and is anything in EE02, EE03 or EE05 (place names, rubber tappers) wrong for the founder's local knowledge? Default: yes, keep; founder confirms before release.
3. Is the W10 line "Most jobs get replies within a few hours" true in the pilot? Default: swap to "We will tell you when someone applies" until measured.
4. Does the founder want any sound at all later? Default: none in the pilot, optional off-by-default setting after the pilot.
5. Should Lite mode ever be user-visible (a toggle for owners of very old phones)? Default: automatic and silent, no toggle.
