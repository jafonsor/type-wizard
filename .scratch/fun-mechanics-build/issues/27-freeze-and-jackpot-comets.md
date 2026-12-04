# 27: Freeze and Jackpot Comets

**What to build:** The other two Comet kinds: Freeze stops the Enemies around it, and Jackpot doubles what they award.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 7, 13, 15, 16)

**Blocked by:** 26 (Shockwave Comet)

**Status:** done

- [x] `freeze` and `jackpot` are unlocked, bought and ranked like `shockwave`; the bought kinds share each Stage's 2 Comets evenly in shuffled order
- [x] Freeze stops for 3 s plus 1 per rank; Jackpot doubles awards for 4 s plus 2 per rank, Bolts and bombed Points included, never the Comet's own pay
- [x] Jackpot and the double Points Power stack to four times; repeating an effect adds time; what is left ends at the Break
- [x] An Enemy under a Jackpot shows four gold diamonds; the ×2 and snowflake timers cover the Comet effects
- [x] Their numbers and prices are settings
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

### Settings for the owner to review (spec section 17 defaults)

All four are in the Comets group; read at the Kill (`LiveSettingsTests` lists them in `cometKeys`). Ranges are the agent's choices (the spec gives defaults only). The prices, ranks and reaches are ticket 26's and cover all three kinds.

| Key | Label | Default | Range | Why the ends | Description |
|---|---|---|---|---|---|
| `freezeCometSeconds` | Freeze Comet time (s) | 3 | 0 to 600 | 0 freezes for no time; ten minutes is the Freeze Power's top | How many seconds a Freeze Comet stops each Enemy in its reach, with no ranks bought; freezing it again adds time. |
| `freezeCometStep` | Freeze Comet time per rank (s) | 1 | 0 to 600 | as above | How many more seconds each rank of Freeze bought this Round adds to the time. |
| `jackpotSeconds` | Jackpot time (s) | 4 | 0 to 600 | 0 doubles for no time; ten minutes is double Points' top | How many seconds a Jackpot Comet doubles what each Enemy in its reach awards, with no ranks bought; more time adds. |
| `jackpotStep` | Jackpot time per rank (s) | 2 | 0 to 600 | as above | How many more seconds each rank of Jackpot bought this Round adds to the time. |

### Where things are

README "Comets" (Effect, Under a Jackpot) and "Timers". `Game.Comet` (`builtComets`, `freezeCometAt`, `jackpotAt` and their longest), `Game.State.Score` (`fireComet`, `doubling`), `Enemy.enemyJackpot` (seconds left, run down in `Game.Enemy.advance`), `Game.Outpost` (`FreezeItem`, `JackpotItem`), `Game.Scene.Hull.jackpotDiamonds`, `Game.Scene.World.enemyBody`, `Game.Scene.Hud.timerNodes`. Tests: `common/test/FreezeJackpotTests.hs` (45 cases); `FreezeTests`, `MenuTests`, `HangarTests`, `BombTests`, `DefaultsTests` had counts or helpers amended.

### Decisions and questions for the owner

1. **Layout: the Outpost is now nine cards in the one row**, no redesign. The menu is 82.6 units wide and scales (0.75 at 16:9), so the cards touch both screen edges at 16:9 (as the seven did) and shrink about their bottom edge in narrow windows, clear of the ship (`FreezeJackpotTests` "no two cards touch ... at the default and narrow windows", aspects 0.3 to 3). The Hangar's Comet row holds three cards (27.6 wide inside its 38). Screenshots: `/private/tmp/claude-501/s/226559420066/scratchpad/t27/shots/` (`01-hangar-*`, `02-outpost-*` at 1280x720, 900x500, 600x400 and 420x820). The cards are small at narrow widths; say if a two-row Outpost is wanted.
2. **The Jackpot is a per-Enemy time** (`enemyJackpot`): it runs down and ends with the Enemy, so "what is left ends at the Break" holds because the Break opens only with no Enemy left. An Enemy that arrives later is not under it. Repeating a Jackpot on an Enemy adds time. A Comet that is itself under an earlier Jackpot pays double for its own Kill (it is "an Enemy under a Jackpot"); only the Comet's own effect never doubles its own Kill.
3. **The x2 timer** shows the longer of the double Points left and the longest Jackpot left of any Enemy, as one bar; its full length is the longest either can be (12 s double Points at Level 4; Jackpot 10 s with 3 ranks), so the Comet effects fit without a third row. The snowflake already showed the longest `enemyFrozen`; its bar is now measured against the longer of `freezeSeconds` (4) and a Freeze Comet's longest (6 s), so the ticket 24 test's 2 s of 4 became 2 s of 6. Both timers keep ticket 24's two fixed rows, so nothing new can overlap at narrow windows (tested at aspects 16:9, 1, 0.6, 0.45 with both running).
4. **Stacking**: `doubling` is 2 for double Points times 2 for a Jackpot, so 4 together, and neither grows by repeating (tested for Points and Bolts, with the Streak Bonus).
5. **Four gold diamonds** are squares turned a quarter, 0.35 wide, 0.9 beyond the Enemy's body, in the Bolts' gold, fading every 3 s like the Power ring. The sizes and the offset are mine.
6. **Colours and icons**: Freeze ice blue with the snowflake, Jackpot gold with the x2, as the spec says; the Comet cards use them too.
7. The first Stage after a purchase draws its Comets from the bought kinds in shuffled sets that run on, so with two kinds each Stage has one of each; with three, three Stages hold two of each.
8. Freeze acts on other Comets, Power Enemies, Bolt Enemies and Mini-bosses like any Enemy in reach, as ticket 24 does.

### Verification

- `tools/check.sh --test`: common-test 1302 cases (baseline 1257; 45 new, a few amended), renderer-test 37.
- Mutation batch (`tools/mutate.sh`, 30 mutants, `.../scratchpad/t27/mutants.txt`): all KILLED. M17 (the x2 bar ignoring the Jackpot's longest time) first SURVIVED because at the defaults double Points' 12 s is the longer; I added a case with `jackpotSeconds = 20` and re-ran it alone: KILLED.
- Browser (headless Chrome against `ob-run` at localhost:8000, `?hook`, script `t27/drive.mjs`, logs `drive.log`, `drive2.log`): in the Hangar `freeze`, `jackpot` and `shockwave` unlocked (200 to 80 Bolts, stored save lists the three), three Comet cards at five window sizes; the nine-card Outpost at four sizes; bought `freeze` then `jackpot` (30 Points each); in the next Stages the plan was one of each kind; a Freeze Comet killed with an Enemy in reach left it `frozen` 2.83 s, with the hexagon and a snowflake timer at the bottom right; a Jackpot Comet killed with an Enemy in reach left it `jackpot` 3.83 s, with four gold diamonds and the x2 timer; typing that Enemy at Streak 89 paid 20 where an ordinary Kill pays 10. No console errors. Not seen: both timers at once and the stack to four times in the browser (the unit tests cover both).

### Review, 2026-12-07

Criteria checked against `FreezeJackpotTests` (46 new cases) and the browser notes; 30 mutants, all killed (M17 after a stronger test). Gates ran once (common-test 1303, renderer-test 37, no warnings in our modules, check-builds passes). For the owner: the Outpost is one row of nine 9-wide cards (82.6 units, scaled to 0.75 at 16:9), small at narrow widths (say if a two-row Outpost is wanted); the Hangar's Comet row holds three cards; Jackpot is a per-Enemy time, so a later arrival is not under it, and a Comet under an earlier Jackpot pays double for its own Kill (only its own effect never doubles it): is that wanted?; the ×2 timer is one bar for the longer of double Points and the longest Jackpot, the snowflake is measured against 6 s so a Freeze Power at 4 s shows two thirds; Freeze also acts on Comets, Power Enemies, Bolt Enemies and Mini-bosses in reach; diamond size and fade are the agent's. Existing tests were amended for the nine cards (none weakened). Not seen in a browser: both timers at once and the four-times stack (tests only). Closing commit: Add the Freeze and Jackpot Comets.

### Code review since 8b67172, 2026-12-07

Standards and Spec axes ran on the whole branch (148 files). Spec axis: no spec number broken; `defaults.json` matches sections 4 and 17 row by row. Accepted and done in the cleanup commit: remove the unused `roundEnded` (the rule "a re-emitted Over state yields no second result" lost its test with it), correct the README (check time, Layout bullet, ticket numbers and future tense), the stale Keystroke comment in `Typing.hs`, cabal list order. Declined: data-clump types for `reach1..4`, `doubleSeconds1..4` and the Round result's ranks (a design change for the owner); restructuring the long README paragraphs; the Charge and double Points timers holding in the second before a Break, and Power, Comet and Bolt moments stopping short of the end of the Waves (both deliberate, listed in tickets 22, 23 and 20); symbols in a Bomb Challenge doing nothing and the Challenge speed formula (spec silent; product questions). Open for the owner: whether `Frontend/Bench.hs` still earns its place; README says the pure tests take about 2.5 min while AGENTS.md says about 40 s.
