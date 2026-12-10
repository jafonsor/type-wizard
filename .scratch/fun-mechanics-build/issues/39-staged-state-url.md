**Status:** done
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

- [x] Pure tests: each parameter sets its field; clamping; ignoring invalid values; nothing is saved.
- [x] The deployed build ignores the parameters. (By construction: parsed only where the build has the Settings page, `hasSettings`; no test.)
- [x] Each saved link of the README table opens its state (smoke run with `--shot`, screenshots in `39-screenshots/`), and nothing is written to localStorage.
- [x] Mutants (one per criterion) are killed: clamp removed, save written, `spawn=` ignored.


## Comments

- Closing commit: see `git log` ("Stage the game from the URL"). Mutants: `.scratch/fun-mechanics-build/issues/39-mutants/mutants.txt`, all 13 killed (M3 first survived, the test now reads the applied list).
- Choices the ticket left open: the `upgrades=` example (`Bomb:2,Comet:3`) names no Upgrades, so it takes the Hangar's four keys (`maxLife`, `gracePeriod`, `slowerEnemies`, `morePoints`); Bombs and Comets have their own `bombs=` and `comets=`. Added `points=`, `earned=`, `caps=` and `power:<kind>` for the saved links; `powers=` knows only `double` (a Freeze lives on the Enemies, so `spawn=power:freeze` stages it). `phase=outpost` is the Break (the Outpost is shown there) and differs from `break` only by what is passed with `points=`.

Run on `tools/dev.sh` (port 3005), every link of the README table with `node tools/smoke.mjs '<url>' --shot 39-screenshots/linkN.png` (the smoke script now fails if a staged page leaves a `save` key in localStorage); each screenshot looked at: boss hexagon entering at Stage 3, Power Enemy Stage 2, Comet Stage 5, double Points and freeze, Hangar with ranks and 60 Bolts, Caps Lock line over `Streak 12`, winning screen. Bugs found and fixed: (1) `tools/dev.sh` ignored every staged parameter (deployed build; see ticket 38); (2) the page wrote the loaded save back to localStorage on every load, so a staged page left a `typewizard.local.save` key (`Frontend.Page` now does not store what was just loaded); (3) `phase=hangar` lost the `staged` list in the hook's state (`leaveToStart` cleared it; `StagedTests` covers it).
