**Status:** done
**Blocked by:** none

# Space works on the first press

Spec: `../spec.md` C2. Brief: `../common-brief.md`. Use the `diagnosing-bugs` skill: reproduce first (the dev page through `?hook`, `tools/smoke.mjs`, and a unit test of `step` for the state-machine cases), find the cause, then test-first fix.

## Acceptance criteria

- [x] The cause is stated in the Comments, with how it was reproduced.
- [x] A test fails first for that cause and passes after the fix; the first Space press starts the Speed-up in: a fresh Round, a paused Round, after Blur then Focus, after a click on the Menu or Settings button, after a Break.
- [x] `tools/gates.sh <name>` passes; if the cause is in `keys.js`, the smoke against the dev page shows a first press speeding up.

## Comments

**Cause.** `static/src/js/keys.js` handled Space only when `!e.shiftKey`. With Shift still down (after a capital letter, or a Typo-prone Shift hold), the first Space fell through to "Symbol", with no `preventDefault` and no `SpaceDown`, so no Speed-up; after releasing Shift the next press worked ("only on the second press"). Reproduced with `.scratch/charge-typo-and-rush-build/04/space-first-press.mjs` (headless Chrome against the dev page, real CDP key events, reads `speedUp` from the `?hook` state): Shift+Space gave `speedUp:false`. The state machine was not at fault: a fresh Round, Blur then Focus, a paused Round, the settings panel closed, a Break then next Stage, a canvas click and Escape then `play` all sped up on the first press in the browser, and the same cases are now rows in `SpeedUpTests` ("the first press speeds up at once ...", green before and after, they guard the state machine). The one other swallow found: a mouse-focused Settings button (local build) takes Space by design (`onPanelButton`); not changed.

**Fix.** `keys.js`: Space is reported whatever Shift does. `Game.Debug` state hook gained `speedUp` and `windowFocused`.

**Evidence.** Red: the script printed `Shift+Space (first press) {"speedUp":false...}` and FAIL; green after the fix: PASS. `tools/gates.sh space-first-press` passes.
