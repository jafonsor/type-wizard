# 01: Calmer Camera

**What to build:** The Camera slides less and more slowly when Focus begins, and when a Focused Word is not fully on screen it moves only far enough to bring the Word just inside the edge. Players with saved settings get the new defaults too.

**Source:** `.scratch/calmer-view/spec.md` (sections 2 and 4), ADRs 0002 and 0004

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Defaults: `cameraFollow` 0.1, `cameraTimeConstant` 0.6, `cameraInset` 0.1, `spawnRadius` 0; ranges unchanged
- [ ] The bring-into-view shift is, per axis, the smallest shift from the default view that puts the whole Word text at least `cameraInset` inside the edge, and zero if it already is, whether or not the Enemy's centre is inside the view
- [ ] Per axis the shift is still the larger of the follow shift and the bring-into-view shift, clamped by `playerMargin`; the target is fixed at Focus, held, and eased back on the same exponential curve
- [ ] Settings version 3: in a version 2 record each of the four stored old defaults moves on its own and any other value is kept; a version 1 record goes through both steps; a version 3 record is not migrated
- [ ] Tests cover a Word cut by each edge (including with the Enemy's centre inside the view), a fully inside Word getting only the follow shift, and each migration case

## Note

The new `spawnRadius` default lands here, ahead of ticket 02, so that one version step carries all four defaults.
