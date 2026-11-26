# 03: Camera slides towards every Focused Enemy

**What to build:** Typing the first letter of any Enemy slides the Camera part of the way towards it, as feedback for the Focus, without centring the Enemy. The slide is smaller the closer the Enemy is to the Player.

**Source:** `.scratch/game-improvements/spec.md` (section 3)

**Blocked by:** None (can start immediately)

**Status:** done

- [x] New Camera setting `cameraFollow`, default 0.25, range 0 to 0.6
- [x] On each change of Focused Enemy, per axis the shift is the larger of the follow shift (fraction of the Player-to-Enemy offset) and the existing bring-into-view shift, clamped so the Player keeps its margin
- [x] The target is fixed at the moment Focus begins, holds while the Word is typed, eases back when Focus ends (Kill or Tab), and retargets on the next Focus
- [x] A closer Enemy produces a smaller slide, with no minimum
- [x] With `cameraFollow` 0 the behaviour equals today's, and the camera tests are updated to match the new rule

## Comments

Criterion to mechanism (`common/src/Game/State.hs` `cameraTarget`, `common/src/Game/Settings.hs`; tests in `common/test/CameraTests.hs`, "follow" group, and `common/test/Main.hs`):

- `cameraFollow`, default 0.25, range 0 to 0.6: new Camera field "Camera follow" (`real`, bounds `const 0` / `const 0.6`); the settings tests count 22 number fields (was 21) and the generic default/clamp/reset/JSON tests iterate `fields`, so they cover it. The settings page renders from `fields`, nothing else lists fields.
- Per-axis larger of follow and bring-into-view, then the margin clamp: `cameraTarget` takes `sign d * max follow intoView` per axis (`intoView` is 0 while inside the default view, otherwise today's formula) then the unchanged clamp. Tests: "inside the default view the Camera slides by the follow fraction ... on both axes", "per axis the larger of follow and bring-into-view: Enemy outside the view on x only" (into-view wins on x while y follows; follow wins on x with inset 0), "the margin clamp still applies to the combined shift" (including a margin leaving no room on y), the existing margin grid (run with follow 0).
- Target fixed at Focus, held, retarget, ease back: unchanged `retarget`. Tests: "the follow target holds while typing and Locking, with the Enemy moving", "Tab eases back from the current centre, a new Focus retargets to its follow target, Focus end eases back", "Focus on an in-view Enemy now creates a record towards the follow target"; the existing hold/retarget rows still pass.
- Closer slides less, no minimum: "a closer Enemy slides less than a farther one, down to nothing at the Player", "the Enemy is not centred".
- Follow 0 equals today's: `CameraTests.cfg` now pins `cameraFollow = 0` so every pre-existing row (inside the view leaves the target on the Player, inset, margin, easing, hold, retarget, Scene) is unchanged and passes; `cfgF` (0.25) is used by the follow rows; "cameraFollow 0 equals the bring-into-view rule alone". `SceneTests` do not depend on the Camera target.

Note: Tab ends Focus (it does not move to another Enemy), so "retarget on Tab" is the ease back to the Player; the next letter then retargets.

Browser verification: headless Chrome 1200x800 over CDP (`check03.mjs` in the session scratchpad), shipped defaults, slow Enemies, `?hook` state. An Enemy at (11.68, -2.65), distance 12.0, slid the Camera target to (2.92, -0.66) (0.25 of the offset); an Enemy at (-22.5, 9.35), distance 24.4, to (-5.63, 2.34). The nearer Enemy slid less, neither was centred, the target stayed the same after typing a second letter, and after Tab the centre returned to the Player (0.002 off after 1.8 s). Screenshots: `03-near.png`, `03-far.png`.
