# 02: Enemies show up sooner

**What to build:** A new Enemy appears just outside what an ordinary Camera slide can show, so it walks on screen within a few seconds from any direction, and the first Enemy of a Round spawns as soon as the Player presses Play.

**Source:** `.scratch/calmer-view/spec.md` (section 1), ADR 0001

**Blocked by:** 01

**Status:** done

- [x] A spawn draws one random angle and places the Enemy on that ray at the smallest distance where its square and its Word's text are both wholly outside the slide window (the default view widened by `cameraFollow * halfWidth` on each side and heightened by `cameraFollow * halfHeight`), plus `spawnRadius`
- [x] The place does not depend on where the Camera currently is; a seed stays deterministic
- [x] The first Enemy of a Round spawns with no wait, on the first Tick that can spawn, placed with the real view aspect, in the first Round after a page load and in later Rounds
- [x] Later spawns keep the interval rule, measured from the previous spawn, including the first Enemy of each later Tier
- [x] The `spawnRadius` label says it is extra distance
- [x] Tests cover straight up, down, sideways and diagonal angles, Word lengths 3 and 8, several aspects, `spawnRadius` adding distance and `cameraFollow` 0; the old ring tests are replaced
- [x] In the built page (headless Chrome), the time from Play to the first Enemy showing is measured and recorded here

## Comments

`Game.State.spawnDistance cfg aspect angle letters` replaces `spawnRingRadius`: per rectangle (the square, the Word's text, from the `Game.Layout` constants) the distance at which the ray leaves the slide window by a side or by the top or bottom, whichever is first; the larger of the two, plus `spawnRadius`. `spawnDue` gives the Round's first Enemy (`nextEnemyId` 0) no wait and restarts the wait after it, as for an owed spawn. `Frontend.Game` applies `Aspect` before `Tick` when they share a batch. The label is "Extra spawn distance (units)".

Criterion to mechanism (`common/test`, in `StateTests.hs` unless named). 20 broken variants of the rules, applied one at a time to a copy of the sources and run natively, each turned `common-test` red.

- Smallest distance with square and Word outside, plus `spawnRadius`: "spawn place" group. A probe of the real function (4,951,800 cases: world height 8 to 60, follow 0 to 0.6, aspect 0.001 to 1000, Words 3 to 8, 1,965 angles, the axes and their near neighbours among them) found no case that overlaps at the distance, does not touch, has a nearer clear distance, or re-enters further along.
- Independent of the Camera, deterministic seed: "a spawn does not depend on where the Camera is" (`CameraTests`), "determinism" group, with Words and angles recorded from the previous build. Old and new builds gave the same Words and angles for the first 26 spawns of 300 seeds. The random draws are in the same order. Once letters repeat, the choice follows which Enemy is closest, which the new places change, so later Words can differ from the old build's.
- First Enemy with no wait, real aspect, first and later Rounds: "first Enemy" group; order of inputs below; browser.
- Later spawns: "only the first Enemy has no wait ...", "ramp", "tiers" ("the ramp restarts at each Tier" covers a later Tier's first), "owed spawns", and the two blur rows of "first Enemy".
- Label: `Game.Settings.fields`. Nothing tests labels.
- Test coverage: "spawn place" (the sweep and the exact values at 90, 270, 0, 180 and diagonals, Words of 3 and 8, `spawnRadius`, `cameraFollow` 0). The ring tests are gone.

Hand-made test Rounds now go through `StateTests.handPlaced`, which counts their Enemies as spawned. The repeated-letter row that assumed the closest Enemy is the earliest spawned now uses standing Enemies and orders them by distance.

**Aspect at the first spawn.** Each visit starts with the 16:9 state and no last aspect, so its first frame's pull fires `Aspect` and then `Tick`, two `newTriggerEvent` calls that reflex-dom takes from one channel in order (and the merge now keeps that order within a batch). `step` takes `Aspect` in every Phase and `Start` carries it over, so it does not matter whether `Start` comes before or after that frame, and "Play again" keeps it. A `Tick` before `Start` is ignored. Not handled: a canvas of zero height reports aspect 1 (`Renderer`), one of zero width reports 0, which is ignored.

**Wait until the first part shows** (probe, defaults, speed 1, uniform angles, 16:9): median 1.84 s, longest 2.84 s with 3 letter Words (ADR 0001: about 1.8 and 2.8); longest 2.96 s with 8 letters. Other aspects, median / longest over Words of 3 to 8: 0.46 0.85 / 1.55; 1:1 1.41 / 2.05; 4:3 1.74 / 2.42; 21:9 1.84 / 3.66; 32:9 1.84 / 5.27.

**Browser** (headless Chrome over CDP, default settings, `?hook`, this build; no page errors). What is on screen was read from the instance buffer of every draw call. Times are from the Play click, in ms.

| Window | Rounds | n | First Enemy drawn | First Enemy showing: range (median) |
|---|---|---|---|---|
| 1280x720 | first after a page load | 7 | 51 to 110 | 1372 to 2539 (1760) |
| 1280x720 | later (Menu, Play) | 18 | 32 to 53 | 1357 to 2517 (1875) |
| 600x900 | first after a page load | 6 | 54 to 99 | 1006 to 1680 (1576) |
| 600x900 | later (Menu, Play) | 18 | 31 to 49 | 934 to 1591 (1360) |
| resized to 600x900 | Play again | 1 | 34 | 1353 |
| resized to 1600x600 | Play again | 1 | 33 | 3597 |
| resized to 1280x720 | Play again | 1 | 25 | 1441 |

- In all 52 first spawns the state's aspect was the window's, `roundTime` 0, one Enemy spawned, and its distance matched the rule written out in the script (and differed from the 16:9 distance where the ray makes the two differ).
- 109 spawns watched, three whole Rounds among them: none had any part of its square or Word on screen in the first frame that drew it.
- `.scratch/first-enemy-delay` recorded about 1.5 s from Play to the first Enemy in the first Round of a page; it was 51 to 110 ms here. A note saying so was added to that ticket in review.

**Final review, open for the author:** the Camera can show further past the slide window than this ticket measured, when a partly visible Word is Focused (ADR 0001 has the numbers). No behaviour was changed.

**To review**

- An ordinary slide can show slightly past the slide window, beyond the accepted long-Word case. The follow shift is `cameraFollow` times the Enemy's offset, and a Word at the top edge belongs to an Enemy up to 0.8 (Word fully visible) or 1.7 (partly) units beyond the half-height: at the defaults the view reaches 0.08 or 0.17 units past the window's top (probe of `cameraTarget`), and a partly visible 3 letter Word at a side 0.08 units past it. A new Enemy would have to be in that strip.
- In narrow windows Enemies from the sides now start close, so the first Hit can come earlier (about 9 s after Play at 600x900 for one straight from a side). ADR 0001 mentions only above and below.
- "The first Tick that can spawn": a blur or a missing Word delays the first Enemy, and the second then waits its whole interval from it.
- Touching the window's edge counts as wholly outside.

**Gates:** `nix build .#haskell-nix`, `common-test` Cases: 542 Tried: 542 Errors: 0 Failures: 0, `renderer-test` Cases: 36 Tried: 36 Errors: 0 Failures: 0; every package derivation force-rebuilt with no warnings.

**Review.** Gates rerun by the reviewer: common-test 542, renderer-test 36, 0 `.hs` warnings after forced rebuilds. Dropping the follow strip from the slide window and the first Enemy's zero wait together turned 14 cases red. The browser script was rerun (3 page loads per window): first Enemy drawn 28 to 104 ms after Play, first showing 0.9 to 2.6 s, and none of 49 watched spawns on screen when spawned. ADR 0001 now states the sliver and the narrow-window case under "To review".
