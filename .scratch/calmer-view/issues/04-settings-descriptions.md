# 04: Every setting shows its description

**What to build:** Each value on the settings page has a short sentence under it saying what it does.

**Source:** `.scratch/calmer-view/spec.md` (section 5), ADR 0005

**Blocked by:** 01, 02

**Status:** done

- [x] Every field in every group, colours included, has one short sentence; for numbers it says what changing the value does where that is not obvious
- [x] The sentence lives with the field's other metadata, so a field cannot be added without one; a test checks that none is empty
- [x] Each sentence is checked against how the code uses the value, and describes the behaviour after tickets 01 and 02
- [x] The sentence is always visible, small and muted, under its control, and legible in the light and dark colour schemes (checked in headless Chrome)
- [x] Group headings, buttons and "Saved progress" get none
- [x] All the sentences are listed in this ticket for the author to review

## Comments

Every entry of `Game.Settings.fields` now takes a description (`Field.fieldDescription`), and `Frontend.Page.fieldWidget` shows it as `p.setting-description` under the field's label and control (outside the `label`, so it is not part of the control's name). `app.css` makes it 0.85rem in 70% of the system text colour mixed with the background. No label, default, range or behaviour changed.

Criterion to mechanism ("settings" tests are in `common/test/Main.hs`). Eight broken variants, applied one at a time to a copy of the sources and run natively: seven bad descriptions (empty, blank, two sentences, no full stop, too long, copied from another field, naming a stored key) each turned `common-test` red, and a field with its description left out did not compile.

- One short sentence for every field, colours included: "every description is one short sentence" (a capital, one full stop at the end, at most 125 characters) and "no two fields share a description"; the browser check found the 41 sentences of the table on the page, in page order. What raising or lowering does, and what 0 does, is in the wording, for review below.
- Lives with the other metadata, cannot be left out, none empty: a required argument of `whole`, `real` and `colour`, all of which build the `Field` constructor; "every field has a description (ADR 0005)".
- Checked against the code, after tickets 01 and 02 (and 03): by reading every use of each value in `Game.State` and `Game.Scene` (the only readers outside `Game.Settings`; `renderer` has its own world height, fed by `Game.Scene`). No test can prove a sentence true. "No description names a stored key" keeps code names out.
- Always visible, small, muted, under its control, legible in both schemes: browser check below.
- Group headings, buttons and "Saved progress" get none: only `fieldWidget` draws one; the browser check counted 41 descriptions and 41 paragraphs on the page, none in "Saved progress" and nothing else in a group beside its legend, fields and reset button.
- Listed for review: below.

**The sentences**, grouped as on the page, for the author to review:

**Rules**

- Starting Lives: How many Lives you have when a Round starts; losing the last one ends the Round.
- Grace Period (s): How long the Player is safe after a Hit; an Enemy still touching the Player when this ends Hits again.
- Enemies per Tier: How many Enemies each Tier has before the next starts (the Last Tier never ends); the spawn interval shrinks over them.
- First Tier: The Word length of a Round's first Enemies; raising it above the Last Tier raises that too.
- Last Tier: The Word length at which Tiers stop rising; it cannot be lower than the First Tier.
- Streak group size: How many Kills without a Typo fill the Streak Meter and add 1 to the Bonus; lower means more Points.

**Spawning**

- Spawn interval at start (s): Seconds between Enemies as each Tier begins (a Round's first appears at once); lower is more crowded.
- Spawn interval at end (s): Seconds between Enemies by the end of each Tier, kept from then on in the Last Tier; never above the start value.
- Extra spawn distance (units): Extra distance added to where Enemies appear off screen; higher means they take longer to show up and arrive.
- Enemy speed (units/s): How fast Enemies move towards the Player; higher leaves less time to type their Words.

**Camera**

- World height (units): How much of the world the screen shows from top to bottom; higher zooms out and spawns Enemies further away.
- Camera time constant (s): How long a Camera slide, to a Focused Enemy or back, takes to get about two thirds of the way; higher is slower.
- Camera inset (units): When Focus begins, the Camera tries to bring the whole Word at least this far inside the screen edges.
- Player margin (units): A Camera slide never brings the Player closer to a screen edge than this, even if the Word stays off screen.
- Camera follow: How far towards a Focused Enemy the Camera slides, or further to show its Word; higher spawns Enemies further out.

**Animation**

- Shot duration (s): How long the Shot takes to reach a killed Enemy, whose square stays on screen until then.
- Plus Sign fly duration (s): How long a Plus Sign takes to fly to the Player, where it adds 1 to the Points Counter.
- Plus Sign hold (s): How long a Kill's Plus Signs wait where they appear before the first one flies to the Player.
- Plus Sign gap (s): The gap between one Plus Sign leaving and the next, shortened to fit the longest stagger; 0 sends them together.
- Plus Sign longest stagger (s): The most time from a Kill's first Plus Sign leaving to its last; 0 sends them all together.
- Plus Sign spread radius (units): How far from the killed Enemy its Plus Signs can appear, scattered at random; 0 stacks them on one spot.
- Cursor snap time (s): How long the Cursor's brackets take to close in on an Enemy when Focus begins.
- Cursor snap scale: How far apart the Cursor's brackets start, as a multiple of their resting gap; 1 means no closing in.
- Cursor pulse amount: How far the Cursor's brackets move in and out once closed, as a fraction of their gap; 0 keeps them still.
- Cursor pulse period (s): How long one in-and-out pulse of the Cursor takes; higher pulses more slowly.

**Timing**

- Longest tick (s): The most time the Round can advance in one screen update; a longer gap slows play, and higher allows bigger jumps.

**Colours**

- Tier 3: The colour of the squares of Enemies with 3-letter Words.
- Tier 4: The colour of the squares of Enemies with 4-letter Words.
- Tier 5: The colour of the squares of Enemies with 5-letter Words.
- Tier 6: The colour of the squares of Enemies with 6-letter Words.
- Tier 7: The colour of the squares of Enemies with 7-letter Words.
- Tier 8: The colour of the squares of Enemies with 8-letter Words.
- Player: The colour of the Player's square.
- Background: The colour of the background during a Round, and of the plate behind each Word.
- Word plate opacity: How solid the background-coloured plate behind each Word is: 0 is invisible, 1 hides what is behind it.
- Dot grid: The colour of the grid of dots on the background.
- Letter: The colour of letters still to be typed in Words, and of the Points, Total and Streak lines.
- Letter typed: The colour of the typed letters of the Focused Word, and of the Cursor outside Lock.
- Letter Lock-expected: During Lock, the colour of the letter you must type next, and of the Cursor.
- Shot ramp start: The Shot, Plus Signs, Streak Meter and +N Bonus start at this colour and shift to the end one as the Streak grows.
- Shot ramp end: The colour the Shot, Plus Signs, Streak Meter and +N Bonus reach once one Streak has filled the Meter 10 times.

**Browser** (headless Chrome over CDP against the built page; the script is `scratchpad/t04/browser.mjs` of the ticket run; no page errors)

| Window | Scheme | Page width | Description contrast (text on background) | Label contrast |
|---|---|---|---|---|
| 1200x800 | light | 1200 | 8.45 (rgb 77 on 255) | 21.00 |
| 1200x800 | dark | 1200 | 9.44 (rgb 184 on 18) | 18.73 |
| 390x844, phone | light | 390 | 8.45 | 21.00 |
| 390x844, phone | dark | 390 | 9.44 | 18.73 |
| 320x640, phone | light | 320 | 8.45 | 21.00 |

- In each: 41 descriptions, each displayed, in 13.6px against the label's 16px, under its control, inside the window, with the table's sentence in page order; the background was read from the screenshot, and so was the strongest pixel drawn in each description, which also reached 4.5:1 (the lowest equalled the computed figure). No horizontal overflow; at most 2 lines each at 1200 wide, 3 at 390, 4 at 320.
- Controls: typed numbers are stored and shown, one above the maximum is cut to it, a colour value set on its control is stored (the picker itself cannot be driven), "Reset Rules" and "Reset Colours" restore only their group, "Reset all" brings back the edited value left, the two cross-field rules still move the dependent box, and a value survives a reload. "Back" returns to Start.

**To review** (sentences; the behaviour is as before and unchanged)

- Some sentences are two clauses joined by a semicolon or a comma, to fit a rule or what 0 does in "one short sentence". The limit of 125 characters in the test is the implementer's.
- Labels that say less than the value does, which the sentences now spell out: "Letter" also colours the Points, Total and Streak lines; "Letter typed" and "Letter Lock-expected" also colour the Cursor; "Shot ramp start" and "end" also colour the Plus Signs, Streak Meter and "+N"; "Background" also colours the Word plates; "Enemies per Tier" also sets how fast the spawn interval shrinks; "Camera follow" and "World height" also move where Enemies spawn ("World height" also scales the HUD and decides which Words are Visible, which its sentence leaves to "zooms out"); "Longest tick" caps the Round's whole clock.
- Not covered by any colour setting: the Streak Meter's track and lost Lives (a fixed `#2a3140`, the default of "Dot grid", which it does not follow), kept Lives (white, whatever "Player" is), "Esc: menu", the meter's white flash, the red Hit flash, the canvas before the first frame, and the Round Summary and Paused panels.
- "Longest tick" set below the time between two screen updates (0.02 s on a screen updating fewer than 50 times a second) makes the whole Round run slow all the time, and WPM, measured on the same clock, reads high.
- A number box clamps at every keystroke, and a cross-field rule keeps what that did: with the end interval at 0.7, typing 0.8 into "Spawn interval at start" passes through "0", raised to 0.5, and leaves the end at 0.5 (seen in the browser). "First Tier" can raise "Last Tier" the same way.
- "Player margin" limits where a slide goes. A window narrowed while the Camera is held does not retarget, so the Player can then be closer to an edge.
- "Enemies per Tier": "before the next one starts" does not apply to the Last Tier. "Shot ramp start": "+N" first shows at Bonus 1, one step along the ramp.
- A changed "Streak group size" leaves the Bonus on the Start page as saved until the next Kill or Typo.
- The description is outside the `label` and no `aria-describedby` ties it to the control.

**Gates:** `nix build .#haskell-nix`, `common-test` Cases: 577 Tried: 577 Errors: 0 Failures: 0, `renderer-test` Cases: 36 Tried: 36 Errors: 0 Failures: 0; every package derivation force-rebuilt with no warnings.

**Review.** Gates rerun by the reviewer: common-test 577, renderer-test 36, 0 `.hs` warnings after forced rebuilds. A blanked description turned 2 cases red. The browser script was rerun on a fresh profile and passed, and the light and narrow dark screenshots were looked at. The sentences await the author's wording review.

**Final review (whole feature, 2026-11-27).** Applied: the sentences for Enemies per Tier, Extra spawn distance and Camera follow were reworded to match the code (the list above is current); "on screen" in the start letter rule's docs now says "carried"; two parameter names in `cameraTarget` and the test Enemy `far` were renamed; ADRs 0001 and 0003 were made accurate. Declined:

- A shared helper for the view's half-size and the Word's rectangle in `cameraTarget`, `wordVisible` and `spawnDistance`: each use is two lines with a different scale or centre, and the sizes already come from `Game.Layout`.
- The README's record of the `check22.mjs` seed: it reports a past run.
- Centring a Word that cannot fit between the insets (not in the spec): only extreme settings reach it, and it is flagged in ticket 01.
- Judging visibility by the Enemy positions as drawn, and by the ink: it needs earlier positions in the state for a gain of a fraction of a unit. ADR 0003 now says so.

**Final verification.** On the final code: `nix build .#haskell-nix`, common-test 577, renderer-test 36, 0 `.hs` warnings after forced rebuilds. The browser scripts of tickets 01 to 04 were run again on the final build in headless Chrome and all passed with no page errors. First Enemy at the defaults (24 Rounds, 1280x720 and 600x900): drawn 34 to 102 ms after Play, first showing 0.9 to 2.7 s after Play. Nobody has played the result by hand.
