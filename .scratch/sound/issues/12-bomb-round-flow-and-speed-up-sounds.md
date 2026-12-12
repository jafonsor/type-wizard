# 12: Bomb, Round flow and Speed-up sounds

**Status:** ready-for-agent
**Blocked by:** 08

Spec: `../spec.md` (Spec sections 3 (new recipes) and 6.). Brief: `../common-brief.md`.

## Acceptance criteria

- [ ] Bomb fired, fuse ticks (every 0.25 s while burning, faster as it burns) and Bomb explosion (scaled by range Step) sound.
- [ ] Boss spawn, Stage cleared with Break start, Round won and Round lost sound at their moments.
- [ ] Speed-up engage plays one rising whoosh when Space engages, nothing on release.
- [ ] Pure `soundOut` tests for each; new recipes in the spec's layer style; smoke still passes.

## Comments
