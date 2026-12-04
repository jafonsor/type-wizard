# 23: Power Enemies: restore and double Points

**What to build:** Power Enemies give an effect when killed without a Typo: restoring a Life, or doubling Points for a time set by the Charge Level.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 4, 7, 12, 15, 16)

**Blocked by:** 20 (Bolt Enemies), 22 (Charge)

**Status:** done

- [x] 2 per Stage take the place of ordinary spawns, never one that is a Bolt Enemy, Mini-boss, Boss or Extra Enemy; the kinds built are drawn in shuffled sets
- [x] Each shows a ring in its Power's colour and an icon; a Typo removes Power and mark at once, Tab keeps them, and a Hit leaves them
- [x] The Charge Level at the Kill, its last letter included, sets the duration of double Points; restoring fills one empty Life or is wasted
- [x] Double Points doubles every Point and Bolt award while it runs, not the Kill that fired it; gaining it again adds time; what is left ends at the Break
- [x] A ×2 icon with a shrinking bar shows the time left at the bottom right
- [x] The number per Stage and the durations are settings
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-04, from the build.

### Settings

Defaults are those of spec section 17.

| Group | Key | Label | Default | Range | Why the ends | Sentence |
|---|---|---|---|---|---|---|
| Spawning | `powerEnemies` | Power Enemies per Stage | 2 | 0 to 100 | 0 brings none; 100 is far past what a Stage's spawns hold (the same range as Bolt Enemies) | How many Enemies of each Stage carry a Power, each in place of an ordinary spawn that is not a Bolt Enemy. |
| Powers (new group) | `doubleSeconds1` | Double Points, Charge Level 1 (s) | 4 | 0 to 600 | 0 gives no time; ten minutes is longer than any Round's use | How many seconds double Points lasts when its Power Enemy is killed at Charge Level 1; more time adds to what is left. |
| Powers | `doubleSeconds2` | Double Points, Charge Level 2 (s) | 7 | 0 to 600 | as above | How many seconds double Points lasts when its Power Enemy is killed at Charge Level 2. |
| Powers | `doubleSeconds3` | Double Points, Charge Level 3 (s) | 9 | 0 to 600 | as above | How many seconds double Points lasts when its Power Enemy is killed at Charge Level 3. |
| Powers | `doubleSeconds4` | Double Points, Charge Level 4 (s) | 12 | 0 to 600 | as above | How many seconds double Points lasts when its Power Enemy is killed at Charge Level 4. |

The Powers group is new; freeze and push back (ticket 24) add their reaches and times to it.

### Where things are

README "Power Enemies". New pure module `Game.Power`; plan in `Game.State.Stage.planPowers`/`powerDue`; the spawn in `Game.State.Spawn`; the Kill in `Game.State.Score.givePower`; drawing in `Game.Scene.World.withPower`, `Game.Scene.Hull.powerRing`/`powerIcon`, `Game.Scene.Hud.timerNodes`.

### Decisions and questions for the owner

1. **A Bolt Enemy due at the same spawn takes it and the Power Enemy waits for the next ordinary spawn.** So no Enemy is both and the Stage keeps its full number; the Power moments stop six spawn gaps before the end of the Waves (the Bolt Enemies' stop at three).
2. **Only the two built kinds are drawn** (restore, double Points), in shuffled sets of two that run on across Stages; ticket 24 adds the other two to `builtPowers`.
3. **Colours and icons are mine** (spec gives only the icons): restore `#ff5c7a` with a pixel heart, double Points `#8cf060` (light green, clear of the Bolts' gold) with a pixel "x2". The ring is 28 squares, 0.85 from the centre, fading between 45% and 100% every 3 s. Say if other colours are wanted.
4. **The HUD bar is measured against the longest of the four times (12 s)**, at most full, so gaining more time than that shows a full bar until it falls below. The bar is at most 2.2 units long and is shortened in a narrow window to keep clear of the Charge. Rows for more timers (ticket 24 onward) are not stacked yet.
5. **Double Points runs only in the Ticks of a Stage in play**: not while paused, not in the second before the Break (like the Charge), and ends at the Break.
6. **The recorded Round of `StateTests` pays 126 Points instead of 90**: its seed meets Power Enemies and the test types every Word correctly, so double Points applies.
7. A restore at full Lives is wasted with no feedback; the spec asks for none.

### Browser, 2026-12-04

Driven in headless Chrome against the gates' deployed build (`result`, served on a spare port; `ob-run` was not running). A Round played from the start page: plan `[Restore, DoublePoints]` in Stage 1; the ring and icon showed on both Enemies; killing the double Points Enemy (Charge Level 2) set `doubleLeft` to 6.9 to 8.8 s, paid 1 Point (not doubled) and then the next Kills paid double; the "x2" icon and a shrinking bar showed at the bottom right; killing the restore Enemy at 2 of 3 Lives gave 3 of 3. At 420x820 and 1000x1000 the bar stays clear of the Charge. No console errors.

### Review, 2026-12-05

Criteria checked against `PowerTests` (37 new cases) and the browser notes; 20 mutants, all killed (after an interrupted first batch, M8, M9, M11, M12, M14, M16, M17, M19, M20 were re-run and killed). Gates ran on the tree before the commit (common-test 1111, renderer-test 37, no warnings in our modules, check-builds passes); the later changes were a comment and the ticket notes. For the owner: a Bolt Enemy due at the same spawn takes it and the Power Enemy waits; only restore and double Points are drawn, in shuffled sets of two that run on across Stages (ticket 24 adds the rest to `builtPowers`); colours, icons, ring and the timer bar (measured against the longest time, 12 s) are the agent's; double Points does not run in the second before the Break; the recorded Round in `StateTests` now pays 126 instead of 90. Browser: driven against the gates' deployed build (ob-run was down after a reboot); Typo, Tab and Hit on a Power Enemy, ring fade timing and the 1000x1000 shot are covered by tests only. Closing commit: Add Power Enemies.
