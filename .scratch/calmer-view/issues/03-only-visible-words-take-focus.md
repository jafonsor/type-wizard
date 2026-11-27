# 03: Only Visible Words take Focus

**What to build:** Typing selects only Enemies whose Word the Player can at least partly see.

**Source:** `.scratch/calmer-view/spec.md` (section 3), ADR 0003

**Blocked by:** 01

**Status:** done

- [x] A Word is Visible when its text overlaps, by more than an edge, the rectangle the screen shows at the key press (the Camera's current centre, which may be mid-slide, `worldHeight` high, current aspect); the HUD and page controls do not hide a Word
- [x] With nothing Focused, a letter picks the closest Enemy among those with a matching Visible Word (ties as before)
- [x] A letter that matches only hidden Words changes nothing: no Keystroke, no Typo, Streak and Accuracy untouched
- [x] Focus lasts until the Kill or Tab even if the Word leaves the screen
- [x] The start letter rule for spawns still counts every Enemy's Word, hidden ones included
- [x] Tests cover hidden, partly visible and fully visible Words, a nearer hidden match losing to a farther Visible one, and visibility following the Camera mid-slide; older tests that Focus an off-screen Enemy are updated

## Comments

`Game.State.wordVisible` is the rule: the Word's text (`Game.Layout.wordTextSize`, centred `wordOffset` below the Enemy, what the Scene draws with and the Camera brings into view) must overlap, by more than 1e-9 on both axes, the rectangle `worldHeight` high and `worldHeight * viewAspect` wide around `cameraNow`. `closestMatching` takes only Enemies that pass it. Nothing else reads it: a Focus and the spawn rule are as before.

"At the key press" is the Camera and aspect of the last frame drawn. The render pull fires `Aspect` and `Tick` inside the frame callback, a key event cannot arrive until the callback returns, and reflex-dom takes the triggers in order, so a key is applied with `lastTime` at that frame's time. A retarget between frames starts from the centre at `lastTime`, and a Tick never changes the record, so `cameraNow` is that frame's centre mid-slide, easing back, after a Kill or Tab, and before a Round's first Tick (resting on the Player). The Enemies are one Tick further on than the frame drew them.

Criterion to mechanism (`common/test`, in `VisibilityTests.hs` unless named). 24 broken variants of the rules, applied one at a time to a copy of the sources and run natively, each turned `common-test` red.

- Visible, by more than an edge, current centre, world height, aspect, HUD hides nothing: the "edges" group (each edge: wholly shown, half, a thousandth, touching, off; both axes; Word not square; Word length; world height; aspect; under the HUD; before the first Tick; agreement with what `buildScene` draws) and the "camera" group (past the default view but shown while panned; mid-slide out and back; hidden while panned away; the y axis; every frame of a slide against that frame's `Scene`; a retarget between frames).
- Closest among Visible matches, ties as before: "choice" group; the "idle" rows of `TypingTests`.
- Hidden only, nothing changes: "ignored" group (the whole state is equal), and every `hidden` row.
- Focus lasts: "kept" group.
- Spawn letters count hidden Words: "Words that are not Visible count too" (`StateTests`).
- A new Enemy starts hidden and is taken once it has walked in: "new Enemy" group (follow 0, 0.1 and 0.6, four aspects, 60 seeds).

**Older tests changed** (each Focused an Enemy that is now hidden; found by making the old and new choice differ raise an error: 24 cases)

- `CameraTests`, "easing", "hold", "retarget" and "scene" rows (18 cases): `far` moved from x = 30 to 20.5, its Word cut by the right edge, so the Camera still pans to bring it in (3.31 instead of 12.81; literals and bounds follow). In "a new Focus during the return" the second Enemy moved from (0, 40) to (0, 11): the row still retargets mid-return from the current centre, but its target is no longer one the margin clamps (the "margin" group covers the clamp).
- `CameraTests`, "the text brought into view is the one the Scene draws": y from -9.9 to -9.15, so the top of the text is on screen and both axes are still decided by bring-into-view.
- `ScoringTests.cats` and `FeedbackTests` "records do not grow": Enemies half a unit apart instead of one, so all are on screen.
- `StateTests.killClosest` (three rows that Kill freshly spawned Enemies): types in a view high enough to see every Word and restores the Round's world height. Moving the Enemies would change which is closest, which those rows are about.

**Browser** (headless Chrome over CDP, `?hook`, the built page; no page errors; the script is `scratchpad/t03/browser.mjs` of the ticket run). What is on screen was read from the instance buffer of every draw call (a Word shows when one of its glyph cells overlaps the view), not from the game's rule. Keys were real key events unless said.

| Check, default settings, 1280x720 and 600x900, 3 Rounds each | Result |
|---|---|
| First letter of the first Enemy's Word, pressed 6 to 40 times while it was off screen (118 presses in all) | every press reached the page; Focus `null`, correct, wrong and Typos 0, Accuracy 100, Streak 7 as carried in, no Cursor, the Camera record unchanged |
| The same letter at the first frame that drew the Word on screen (0.001 to 0.014 units in) | Focus on that Enemy with k = 1, one correct Keystroke, the Cursor |
| A later hidden Enemy's letter pressed over and over until taken | no press refused with the Word on screen; the one taken was at most 0.014 units short of it (the state is one Tick ahead of the picture) |

The Camera a key is judged by: 6 Rounds at `cameraFollow` 0.6, `cameraTimeConstant` 1, `playerMargin` 1 and faster spawns, with random letters, Tabs and window resizes, three Rounds with the CPU slowed 6 times, about half the keys dispatched from inside the page right at the end of a frame callback. 324 letters with nothing Focused (198 taken, 126 refused) and 196 Tabs. Every key that changed the Focus was applied with `lastTime` equal to the last drawn frame's time, and the 350 retargets measured away from the Player started within 4e-7 units of that frame's centre. No letter was refused with a matching Word more than 0.01 units on screen, every letter taken went to an Enemy whose Word that frame showed, and no match on screen more than 0.16 units closer was passed over. In 7 cases the Word was taken only thanks to where the Camera was, and in 9 refused ones it would have been on screen with the Camera on the Player.

In the page's font the ink sits 0.07 to 0.23 units inside the top of a glyph cell, 0.11 to 0.27 inside the bottom and 0.04 to 0.2 inside the sides, so a Word can take the Focus up to about a quarter of a unit (a quarter of a second at speed 1) before any of it is seen. The screenshot taken as the first letter was accepted shows no Word yet; 2 s later it shows it, Focused.

**Does an Enemy reach the Player while hidden?** Probed with the real `wordVisible`, `spawnDistance`, `cameraTarget` and `cameraCentreAt`. No rule was added.

- Camera at rest: parked 5 to 8 letter Words are always Visible. A 3 letter Word is hidden (for good) at some angles only below aspect 0.0223 at world height 26 (20 px wide in a 900 px high window), 0.0725 at height 8 (65 px), 0.0097 at 60; 4 letters below 0.005. No new spawn is Visible (570,240 cases), and a Word once Visible stays so to contact (15,120 rays). `spawnRadius` does not matter.
- Camera slid or easing back, `playerMargin` above 1.9 (default 3): a parked Word is Visible at every centre the margin clamp allows. At 1 to 1.9, a Word parked below the Player (angles 191 to 349 degrees) can be hidden after a slide up (heights 8 to 60 tried; at 26 and up only with follow 0.6 or inset 6 among the values tried, and Focus taken again before the Camera is back). After the Focus ends it shows within 0.21 s at the default time constant (0.71 s at 2); with follow and inset at their defaults 0.20 s (height 8, margin 1). While another Word is Focused the Camera is held, so it stays hidden until Tab or the Kill.
- Narrowing the window while the Camera is held, at the shipped settings: no parked Word was hidden in the one case tried (32:9 to 0.46).

**What a Player may notice** (probe, defaults unless said)

- A Word is typeable later than the Enemy first shows: from spawn to Visible Word, median / longest 2.4 / 5.2 s at 16:9 (0.85 / 2.9 at 0.46, 1.9 / 4.3 at 4:3, 2.9 / 9.4 at 32:9). Ticket 02 measured the first part showing, square or Word (1.8 / 2.8 at 16:9).
- Time to type before contact is now bounded by the screen: at 16:9 from 11.1 units (below) with a median of 18; at 0.46 from 5.7 (side, 3 letters). At world height 8 an Enemy from below gives 2.1 units, 0.42 s at speed 5; at aspect 0.3 and height 8 one from the side 0.91 units.
- With two Words on one letter (only once Available Letters run out), a farther Visible one takes the Focus over a nearer hidden one, and keeps it when the nearer shows.
- Typing a hidden Word ahead of time: its first letter is ignored, but a later letter may Focus another Visible Word, and the rest are then Typos on it.
- A Word is Visible by its glyph cells, and the ink sits inside them (see above), so for its first moments nothing legible, or nothing at all, is on screen although the letter is accepted. Words under the HUD or the Menu button are accepted, as the spec says.

**To review**

- "At the key press" is read as the last frame drawn before it: its Camera centre and aspect. The Enemy positions are the state's, one Tick ahead of that picture (at most `enemySpeed * maxTickDt`: 0.5 units at speed 5 and the default clamp; 0.017 at speed 1 and 60 frames a second), so the rule can accept a Word one frame before it is drawn. Judging by the drawn positions would need the previous positions in the state.
- "More than an edge" is an overlap of more than 1e-9 units on both axes, so that rounding at an exact touch (a spawn with `cameraFollow` 0) counts as hidden.
- ADR 0001's "about 1.8 s median and 2.8 s longest wait" is the wait until something shows; the wait until the Word can be typed is longer (above).
- `Game.Words` and README "Words and start letters" say "on screen" for any Word an Enemy carries; one sentence in each now says so.

**Gates:** `nix build .#haskell-nix`, `common-test` Cases: 573 Tried: 573 Errors: 0 Failures: 0, `renderer-test` Cases: 36 Tried: 36 Errors: 0 Failures: 0; every package derivation force-rebuilt with no warnings.

**Review.** Gates rerun by the reviewer: common-test 573, renderer-test 36, 0 `.hs` warnings after forced rebuilds. Removing the visibility filter turned 24 cases red; judging by the Player instead of the Camera turned 6 red. The browser script was rerun on fresh profiles and passed. ADR 0001 now says when the Word first shows.
