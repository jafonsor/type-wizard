# 03: Camera slides towards every Focused Enemy

**What to build:** Typing the first letter of any Enemy slides the Camera part of the way towards it, as feedback for the Focus, without centring the Enemy. The slide is smaller the closer the Enemy is to the Player.

**Source:** `.scratch/game-improvements/spec.md` (section 3)

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] New Camera setting `cameraFollow`, default 0.25, range 0 to 0.6
- [ ] On each change of Focused Enemy, per axis the shift is the larger of the follow shift (fraction of the Player-to-Enemy offset) and the existing bring-into-view shift, clamped so the Player keeps its margin
- [ ] The target is fixed at the moment Focus begins, holds while the Word is typed, retargets on Tab to another Enemy, and eases back when Focus ends
- [ ] A closer Enemy produces a smaller slide, with no minimum
- [ ] With `cameraFollow` 0 the behaviour equals today's, and the camera tests are updated to match the new rule
