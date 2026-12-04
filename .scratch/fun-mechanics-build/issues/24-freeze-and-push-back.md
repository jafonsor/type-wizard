# 24: Freeze and push back

**What to build:** The other two Powers act on the Enemies around the Player, within a reach set by the Charge Level and shown as circles.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 4, 12, 15, 16)

**Blocked by:** 23 (Power Enemies: restore and double Points)

**Status:** done

- [x] The four kinds are drawn in shuffled sets of four
- [x] Freeze stops every Enemy whose centre is in reach for 4 s; a frozen Enemy cannot Hit and shows an ice-blue hexagon; gaining it again adds time
- [x] Push back slides every Enemy in reach 6 units away over 0.3 s, off screen if that takes it there; a Focus survives
- [x] Mini-bosses and Bosses are affected; Enemies arriving later are not; effects end at the Break
- [x] While such a Power Enemy lives, the reach circles show as spec section 12 says
- [x] A snowflake timer shows the longest freeze left
- [x] Reaches, freeze time and push distance are settings
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-04, from the build.

### Settings

Defaults are those of spec sections 12 and 17. Ranges are the agent's choices (the spec gives defaults only). All six go in the Powers group (with ticket 23's double Points times), and are read at the Kill of a Freeze or Push back Power Enemy (`LiveSettingsTests` lists them in `powerKeys`; `FreezeTests` pins the readings). The reach circles follow the reaches at once.

| Group | Key | Label | Default | Range | Why the ends | Sentence |
|---|---|---|---|---|---|---|
| Powers | `reach1` | Reach, Charge Level 1 (units) | 4 | 0 to 100 | 0 reaches nothing; 100 is far past the view (35 units high) | How far from the Player, centre to centre, a Freeze or Push back Power Enemy killed at Charge Level 1 reaches. |
| Powers | `reach2` | Reach, Charge Level 2 (units) | 7 | 0 to 100 | as above | How far from the Player a Freeze or Push back Power Enemy killed at Charge Level 2 reaches. |
| Powers | `reach3` | Reach, Charge Level 3 (units) | 10 | 0 to 100 | as above | How far from the Player a Freeze or Push back Power Enemy killed at Charge Level 3 reaches. |
| Powers | `reach4` | Reach, Charge Level 4 (units) | 12.5 | 0 to 100 | as above | How far from the Player a Freeze or Push back Power Enemy killed at Charge Level 4 reaches. |
| Powers | `freezeSeconds` | Freeze time (s) | 4 | 0 to 600 | 0 freezes for no time; ten minutes is longer than any Round's use (as double Points) | How many seconds a Freeze Power Enemy stops each Enemy within its reach; freezing it again adds time. |
| Powers | `pushDistance` | Push back distance (units) | 6 | 0 to 1000 | 0 pushes nowhere; 1000 sends an Enemy far past the view and keeps the numbers small | How many units a Push back Power Enemy slides each Enemy within its reach away from the Player, over a third of a second. |

The two reach circles' fades (0.15 s in, 0.8 s out) and the slide's 0.3 s are fixed, not settings.

### Where things are

README "Power Enemies" (Freeze and push back, Reach circles, Timers). Rules in `Game.State.Score.givePower` and `inReach`; the frozen time and the push slide are fields of the Enemy (`enemyFrozen`, `enemyPush`), used by `Game.Enemy.advance` and `Game.State.Hits.touching`; the reach circles' fade is the pure `Game.Reach`, kept in `GameState.reachCircles`, put out by `openBreak`; drawn by `Game.Scene.World.reachNodes` and `frozenHexagon`; the snowflake timer by `Game.Scene.Hud.timerRow`.

### Decisions and questions for the owner

1. **Freeze and push back act on every Enemy other than the Power Enemy itself** in reach, other Power Enemies and Bolt Enemies included, which keep their marks. A frozen Power Enemy that is typed still gives its Power.
2. **A frozen Enemy that is sliding goes on sliding**: "stops" is read as it does not approach; a push is a command that completes. A Mini-boss's own Hit slide gives way to a push. A push on an Enemy mid-push starts a new slide from where it is.
3. **The thaw is at the end of the Tick that runs the time out**, and the Hit rule runs after it in the same Tick, so a touching Enemy whose freeze ends while the Grace Period has also ended Hits in that Tick.
4. **"A Focus survives the push"**: a Kill drops the Focus, and the Power Enemy typed is the only Enemy Focused, so no pushed Enemy can be Focused today; the push touches no Focus (nothing to test beyond the Kill's own drop). It matters for Comets' push (ticket 28), which acts with an Enemy Focused.
5. **Reach circles**: all four rings are squares 0.125 wide at about 0.4 apart, faint (alpha 0.14), the current Level's bright (0.84), its area tinted by strips 0.25 high at alpha 0.1; they fade in over 0.15 s and out over 0.8 s ("quickly in and slowly out"); the colour switches at once between the two Powers; both are the agent's. Colours: freeze ice blue `#7fd4ff` (also the frozen hexagon), push back violet `#b98cff` (the spec colours the Shockwave Comet violet).
6. **Icons** are the agent's: a 7 by 7 snowflake and four outward arrows towards the corners.
7. **Timer rows**: double Points keeps row 0 (level with the Charge) and the snowflake is row 1, one unit above, each in its place whether or not the other runs; the snowflake's bar is the longest left over `freezeSeconds`, at most full, and stops short of the Streak line. The Caps Lock line (centred, 1.4 above the Streak) can still reach under row 1 in a very narrow window, but it shows only for a moment. Say if rows should instead be packed upward from the bottom.
8. **The recorded Round of `StateTests` pays 103 Points instead of 126**: with four kinds drawn it meets fewer double Points Power Enemies.
9. **Not built here**: Bomb ("Bombed, it gives none") and Comets (own reaches, push 4 (+2), freeze 3 s (+1)).

### Browser, 2026-12-04

Driven in headless Chrome against `ob-run` (http://localhost:8000/?hook, the deployed variant at -O0), with a script that plays a Round from the start page, waits for a Freeze or Push back Power Enemy and kills it when another Enemy is within the current Level's reach. Seen: the four rings round the Player with the current Level's bright and its area tinted (ice blue for freeze, violet for push back), the snowflake or arrows icon above the Power Enemy, the reach circles at 1280x720 and 420x820; after a Freeze Kill at Level 1 an Enemy 3.6 away showed `frozen` 3.85 and a hexagon (a frozen Mini-boss too) while Enemies at 9.7 and beyond were untouched, with the snowflake bar at the bottom right (at 420x820 beside the Streak line, at 1000x1000 clear); after a Push back Kill at Level 1 an Enemy 3.6 away was sliding (8.3 at 0.12 s, then about 9 once it approached again) and the circles faded out slowly. No console errors. Not driven: both timer rows at once, the Boss's frozen hexagon, a Level change cross-fade in the browser (covered by `FreezeTests`), a freeze that runs out in the browser.

### Review of the mutants

21 mutants, one batch, all killed (M1 two kinds only, M2 edge excluded, M3 freezing replaces, M4 frozen approaches, M5 frozen Hits, M6 push halved, M7 slide never ends, M8 Mini-boss slide kept, M9 later arrivals frozen, M10 Break keeps the circles, M11 Restore shows circles, M12 equal fades, M13 farther colour, M14 shortest freeze on the timer, M15 timer rows on top of each other, M16 reach default, M17 no hexagon, M18 reach read at Level 1, M19 current ring not brighter, M20 never thaws, M21 late slide). Gates ran once on the tree (common-test 1140, renderer-test 37, no warnings, check-builds passes).

### Review, 2026-12-05

Criteria checked against `FreezeTests` (29 new cases) and the browser notes; 21 mutants, all killed (M10 after a stronger test). Gates ran once (common-test 1140, renderer-test 37, no warnings in our modules, check-builds passes). One criterion is not truly proven: "a Focus survives the push" cannot be reached today (a Kill drops the Focus and the Power Enemy was the only Focused one), so no test covers it; it matters for the Comet pushes of ticket 28. For the owner: Freeze and push back also act on other Power Enemies and Bolt Enemies in reach, which keep their marks; a frozen Enemy that is sliding keeps sliding, and a Mini-boss's Hit slide gives way to a push; timer layout is two fixed rows (double Points row 0, snowflake row 1), and the Caps Lock line could reach row 1 in a very narrow window; looks (ice blue, violet, ring spacing and alphas, fade 0.15 s in and 0.8 s out) and the setting ranges are the agent's; the recorded Round in `StateTests` now pays 103. Not driven in a browser: both timer rows at once, the Boss's hexagon, a freeze running out, Focus. Closing commit: Add Freeze and push back.
