# 04: Cursor around the Focused Enemy

**What to build:** When an Enemy gets Focus, a pair of square brackets animates around it, giving clear feedback on which Enemy is being typed.

**Source:** `.scratch/game-improvements/spec.md` (section 4; Cursor in the glossary)

**Blocked by:** 02 (the Cursor draws after the Words)

**Status:** done

- [x] `[` and `]` brackets appear left and right of the Focused Enemy's square, follow it as it moves, and are drawn after the Words and before kill animations
- [x] On Focus they snap in from `cursorSnapScale` times the rest gap to rest over `cursorSnapTime` (quadratic ease-out), then breathe by `cursorPulseAmount` with period `cursorPulsePeriod`
- [x] Typed colour while Focused, Lock colour while Locked, gone immediately when Focus ends, and no Cursor on a dying Enemy
- [x] A new Focus after a Tab restarts the animation on its Enemy
- [x] The four new Animation settings exist with defaults 0.15 / 2.5 / 0.06 / 0.8 and the ranges in the spec
- [x] The Cursor start is a start-time record in the game state, created and cleared by the step and evaluated by the builder, with tests at chosen times

## Comments

Criterion to mechanism (`common/src/Game/State.hs` `CursorAnim`, `followCursor`, `cursorScaleAt`; `common/src/Game/Scene.hs` `cursorNodes`; `common/src/Game/Layout.hs`; tests in `common/test/CursorTests.hs`, settings in `common/test/Main.hs`):

- Brackets left and right, follow the Enemy, drawn after the Words and before kill animations: `cursorNodes` emits six `Square`s (a bar and two inward-pointing arms per bracket) around `e.enemyPos` of the current frame, placed in `buildScene` after the Word nodes and before `killNodes`. Tests: "two brackets of three Squares ...", "the brackets follow the Enemy: moving it moves them", "drawn after every Word and before the kill nodes", "a Cursor drawn with a Kill of another Enemy in flight still comes before the kill nodes".
- Snap-in then pulse: `cursorScaleAt` scales only the half-gap (`cursorRestHalfGap`): `cursorSnapScale` closing to 1 with `1 - (1-p)^2` over `cursorSnapTime`, then `1 + cursorPulseAmount * sin (2 pi s / cursorPulsePeriod)` with `s` since the snap ended. Tests: "gap at the start is cursorSnapScale times rest", "at cursorSnapTime the gap is exactly rest: continuous into the pulse", "the snap is a quadratic ease-out: halfway ...", "the pulse peaks ... and dips ...", "only the gap scales".
- Colours, gone when Focus ends, none on a dying Enemy: `letterTypedColour` unless `focus` is `Locked`, then `letterLockColour`; the record is cleared by `followCursor` when Focus ends, and a dying Enemy is not in `enemies` and has no Focus. Tests: "typed colour while Focused, Lock colour while Locked, typed again after the correct letter", "none for a dying Enemy", records "a Kill clears it", "Tab clears it", "Round end clears it".
- Tab restarts on the new Enemy: Tab ends Focus (clears the record), the next letter on any Enemy makes a fresh record. Tests: "a Focus on a different Enemy replaces it (with the new id and time)", "the first letter after a Tab starts a fresh record, even on the same Enemy".
- Settings: four `real` fields in the Animation group (0.15 / 2.5 / 0.06 / 0.8; 0.05-1, 1-5, 0-0.3, 0.2-3). Tests: "the Cursor settings: defaults and ranges", and the count test now says 26 numbers and 14 colours (was 22).
- Record created and cleared by the step, evaluated by the builder: `GameState.cursor :: Maybe CursorAnim` (`cuEnemy`, `cuStart` = `lastTime`, like the Camera). Tests: "the first Focus creates a record with the Enemy's id and the time Focus began", "more letters do not restart it", "a Typo and the Lock do not restart it ...", "Ticks and a moving Enemy leave the record alone". The hook gained `cursor` (`enemy`, `start`, `scale` at `lastTime`).

Browser verification: headless Chrome 1200x800 over CDP (`check04.mjs`, `check03.mjs` base, in the session scratchpad), shipped build, `?hook`, seeded `cursorSnapTime: 1` and `cursorSnapScale: 3` so the spread is long enough to capture with a screenshot (defaults are 0.15 and 2.5; the evaluator is the same code). Viewed `04-a1-snap-start.png` (60 ms after the first letter: wide green brackets far outside the Enemy, hook scale 2.74), `04-a2-settled.png` (snug green brackets, scale 0.94 in the pulse), `04-b-follow.png` (1 s later the Enemy has moved from (17.1, -7.3) to (16.3, -7.0) and the brackets are still centred on it), `04-c1-lock-red.png` (after a wrong letter: red brackets, record start unchanged) and `04-c2-green-again.png` (after the correct letter: green again, start unchanged), `04-d1-killed.png` (after completing the Word: no brackets, the Kill's plus sign flying) and `04-d3-tab.png` (after Tab on a second Focused Enemy: no brackets). The hook's `cursor` was `null` in the same states.

**Code review (2026-11-25).**

- Accepted: `cursorNodes` takes the record it has already matched; `followCursor` lost its unused argument; a test pins `cameraFollow`'s default and range (ticket 03); the README's number count is 25.
- Accepted: the Settings page showed `cursorPulseAmount` as `6.0e-2`. `Frontend.Page.renderNum` no longer uses exponent notation (checked in headless Chrome: 25 number boxes, none with an exponent).
- Declined: `CursorTests` repeats small helpers (`roundOf`, `typeKeys`, `tickTo`, `near`) of other test modules; that is the existing habit of the test suite.
- Declined: the `cursor` object in the `?hook` JSON is beyond the spec; it is dev-only and the hook reports the other records the same way.

**Open for the author.** With the spec's geometry (bar height `enemySize + 0.5`, drawn after the Words) the lower arms of the brackets cross the top of the Focused Word's end letters, most visibly on short Words. Left as specified.

**2026-11-26.** The "Open for the author" overlap above is resolved by ticket 08 (`08-lower-words-see-through-plates.md`): a Word is centred 1.25 below its Enemy (was 1.0), so the brackets end above the top of the Focused Word's text. The Cursor's geometry is unchanged.
