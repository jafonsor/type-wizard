# 02: Enemies show up sooner

**What to build:** A new Enemy appears just outside what an ordinary Camera slide can show, so it walks on screen within a few seconds from any direction, and the first Enemy of a Round spawns as soon as the Player presses Play.

**Source:** `.scratch/calmer-view/spec.md` (section 1), ADR 0001

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] A spawn draws one random angle and places the Enemy on that ray at the smallest distance where its square and its Word's text are both wholly outside the slide window (the default view widened by `cameraFollow * halfWidth` on each side and heightened by `cameraFollow * halfHeight`), plus `spawnRadius`
- [ ] The place does not depend on where the Camera currently is; a seed stays deterministic
- [ ] The first Enemy of a Round spawns with no wait, on the first Tick that can spawn, placed with the real view aspect, in the first Round after a page load and in later Rounds
- [ ] Later spawns keep the interval rule, measured from the previous spawn, including the first Enemy of each later Tier
- [ ] The `spawnRadius` label says it is extra distance
- [ ] Tests cover straight up, down, sideways and diagonal angles, Word lengths 3 and 8, several aspects, `spawnRadius` adding distance and `cameraFollow` 0; the old ring tests are replaced
- [ ] In the built page (headless Chrome), the time from Play to the first Enemy showing is measured and recorded here
