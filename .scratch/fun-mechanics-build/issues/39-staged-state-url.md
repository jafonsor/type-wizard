**Status:** ready-for-agent
**Blocked by:** 38

# Start the local build in a staged state from the URL

From the review ticket "Play a full Round and check what was never seen in a browser". Local build only (ADR 0007): the deployed build ignores every parameter below. Goal: an agent opens one URL and is at the state to test, without playing there.

## What to build

- Plain query parameters, written by hand: `stage`, `lives`, `bolts`, `seed`, `streak`, `bonus`, upgrade ranks (for example `upgrades=Bomb:2,Comet:3`), Powers, Bombs and Comets owned, and `phase=round|break|hangar|outpost|over|won`. Parameters add to `speed=` from ticket 38.
- `spawn=boss|power` puts that Enemy first in the Stage.
- The Round starts at once, with no `play` typed. Nothing is written to the saved progress or the Furthest Stage (ticket 32's rule). Every value is clamped to the Hangar maxima and the Stage table, like Settings.
- An unknown or invalid parameter is ignored, and `?hook`'s state JSON says what was applied.
- `tools/smoke.mjs` takes a staged URL and `--shot`, so every item of ticket 12's list can be screenshotted by an agent.
- README: the parameter table, and a table of saved links (one per item of ticket 12's list: Boss hexagon, Power Enemy, Comet push, both timers, lowered Hangar maximum, Caps Lock over the Streak line, the winning screen with Bolts).

## Acceptance criteria

- [ ] Pure tests: each parameter sets its field; clamping; ignoring invalid values; nothing is saved.
- [ ] The deployed build ignores the parameters.
- [ ] Each saved link in the README opens in the state it names (checked with `tools/smoke.mjs --shot`, the screenshot looked at).
- [ ] Mutants (one per criterion) are killed: clamp removed, save written, `spawn=` ignored.
