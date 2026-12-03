# 15: Bosses and Breaks

**What to build:** Each Stage ends with a Boss. Clearing it opens a Break, ended by Enter until ticket 16, and killing the Stage 18 Boss wins the Round.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 3, 4, 6, 15)

**Blocked by:** 12 (HUD layout and Stage progress), 13 (Mini-bosses)

**Status:** done

- [x] The Stage table gains the Boss Words column; once the Wave time is over, the next spawn due is the Boss, and nothing spawns after it
- [x] A Boss behaves as a Mini-boss does (its Words included), with its own hexagon hull, ring and pulsing core, and a 2.4 unit Hit distance
- [x] In Stages 1 to 17 a Break, an empty field ended by Enter, opens 1 s after the Boss and all other Enemies are gone; keys are ignored during that second
- [x] Killing the Stage 18 Boss wins at once; other Enemies are discarded without Points
- [x] A Break ends Focus and the Grace Period; Lives, Points and Streak carry over
- [x] Words per minute leaves out Breaks
- [x] The stage progress strip ends in a hexagon that lights with the Boss
- [x] The rule of ticket 10 for ending a Stage is gone
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-03, from the build.

### Settings

Defaults are those of spec sections 4 and 17.

| Group | Key | Label | Default | Range | Why the ends | Sentence |
|---|---|---|---|---|---|---|
| Stages (a column) | `stage<n>Boss` | Stage n Boss Words | 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15 for Stages 1 to 11, then 15 for 12 to 18 | 1 to 50 | a Boss needs at least one Word to type; 50 is far past any use | How many Words the Stage's Boss carries, typed in order; each one typed pays like a Kill. |
| Spawning | `bossHitDistance` | Boss Hit distance (units) | 2.4 | 0.1 to 10 | as the Mini-boss Hit distance: it must stop outside the Player's square, and 10 is more than its spawn clearance lets matter | How close a Boss comes to the Player, centre to centre, before it Hits and is pushed back. |

The Boss Words column is the Stage table's new column "Boss", between "Minis" and "Speed". The ranges are the agent's choices (the spec gives defaults only). The group "Mini-bosses" is now "Mini-bosses and Bosses" (the spec's name). A Boss shares the Mini-boss settings for the Words' longer chance and extra letters, the approach time and the pushback, so these descriptions now say so (reworded, shortened to fit 125 characters where needed):

| Key | Sentence now |
|---|---|
| `miniLongerChance` | The chance that a Word of a Mini-boss or Boss has more letters than the Stage's; 0 keeps them at the Stage's. |
| `miniLongerMax` | The most letters a longer Mini-boss or Boss Word has above the Stage's (14 at most); each is 1 to this many more. |
| `miniApproach` | How long a Mini-boss or Boss takes to reach the Player, as a multiple of the time typing all its letters at the Stage's pace. |
| `miniPushback` | How far a Hit slides a Mini-boss or Boss back, in percent of the way from where it is to the edge of the default view. |

When each takes hold: the Boss Words column when the Boss spawns (one already out keeps its Words); Boss Hit distance at the next Tick. Both are pinned in `BossTests` ("settings") and listed in `LiveSettingsTests`' coverage.

### Decisions and questions for the owner

1. **The Boss comes at the Stage speed in every Stage (the open question of ticket 13 stands).** The Boss's speed is the same `min(Stage speed, way / (1.3 * 12 * characters / P))`, built as the spec words it. At the defaults the formula's second term is far above the Stage speed, so the cap decides. Seen in the browser: a Stage 1 Boss spawned about 22 units out, with speed 1 (the Stage speed), and went 21.9 to 13.9 units in about 8 s; it was typed down on the way. A Boss therefore comes as slowly as an ordinary Enemy. I did not change the rule.
2. **Mini-bosses owed at the end of the Wave time come before the Boss** (ticket 13's note). Once the Stage's length is over, the next spawn is a Mini-boss while `minisSpawned` is below the Stage's count, then the Boss, then nothing. They are paced like the others (the wait after each spawn, counted on past the length).
3. **An owed spawn at the length's end is no longer dropped**: it is made as the next Mini-boss or the Boss.
4. **A Boss is a Mini-boss in code** (`isMini` is true for it; `isBoss` tells them apart; `mbBoss`). It is not counted in `minisSpawned` or `spawnCounts`; it has `bossSpawned`.
5. **The second and the Break.** `stageStatus` is `Fighting`, `Cleared t` (the second) or `InBreak`. In the second and the Break keys and Tab do nothing; Enter acts only in the Break, and while paused it wakes the Round like any key. The Round's clock and the Stage's clock stand still in both, which is how Words per minute leaves out Breaks. The Tick that finds the field empty is the last that counts.
6. **A Break ends Focus and the Grace Period** (and the Cursor). Lives, Points and the Streak carry over; so does the Meter.
7. **Stage 18 wins when its Boss's last Word is typed**, at once, the other Enemies discarded without Points (`winRound`). A Stage 18 field left empty after its Boss has spawned also wins (not reachable in play; pinned).
8. **The Break's message is a stand-in** for ticket 16's: "Stage N cleared" and "Break: press Enter for Stage N+1", two lines of HUD text above the Player. Ticket 16 should replace it.
9. **Hull art of the Boss.** A hexagon, flat top and bottom, points left and right, 3.9 by 3.4 units, outline about three pixels thick (six along a row, five flat rows top and bottom) in the Stage's colour with one plate per Word, a ring at 0.61 of the hull that fades from 100% to 30% as Words go, and a core (Stage colour mixed half with white) of `0.12 + 0.26 * left` of the hull whose opacity pulses from 65% to 100% every 2.4 s (`bossPulsePeriod`). The top Word sits 0.72 under the hull's edge, as for a Mini-boss. The Cursor round it has brackets sized to it.
10. **The strip's hexagon** is a small filled hexagon at the right end of the Wave segments, dim until the Boss has spawned, then in the Stage's colour.
11. **The red capitals line** still sits 1.4 HUD units above the Streak until the Charge (ticket 22) exists.
12. **Tests of Stages elsewhere** set the Boss Words column to 1 and the longer chance to 0 (`climbCfg`, `StageTests`, `ExtraTests`) and press Enter in each Break (`clearAndContinue`); the determinism recording was made again (52 spawns, final `(6, 50, 155, 100)`).

### Verification

- Tests: `tools/check.sh --test`: common-test 832 cases (was 793), renderer-test 37.
- Mutation checks (`tools/mutate.sh`, 15 mutants, `BossTests` and the Stage rows): the Boss never spawning, spawning again after itself, the Mini-bosses dropped before it, the Boss's Hit distance the Mini-boss one, the Break opening at once, keys working in the second (survived at first: a key on an empty field changes nothing, so a lured Enemy was added to the test), the Round clock running in the second (survived at first, a test added) and in the Break, the Stage 18 Boss's kill not winning, the empty-field win (survived at first, a test added), the Break keeping Focus, the Break keeping the Grace Period, the strip's hexagon always dark, the Boss drawn as a diamond, Enter not starting the next Stage. All killed after the three additions.
- Browser (the deployed variant of `ob-run`, headless Chrome, 1280 x 720, 1x): a Stage 1 Round. Seen and looked at (`/private/tmp/claude-501/s/226559420066/scratchpad/t15/shots/` and `shots2/`): the hexagon hull with its ring and core and the Words under it; the strip's hexagon lit once the Boss was out; typing the Boss's Words in order (Streak rises, plate dims, ring fades); the field empty, a second of keys ignored (correct keys unchanged), then the Break message, with `roundTime` and Words per minute unchanged over 3 s more in the Break; Enter starting Stage 2 with its first Enemy at once, the Streak and Points carried. No console errors. The Stage 18 win cannot be played to in a browser run; it is covered by the tests only.
- Gates: `tools/gates.sh t15 .#local`: common-test 832 cases, renderer-test 37, no warnings in our modules; `tools/check-builds.sh` accepts the builds.

### Review, 2026-12-03

Criteria checked against the tests, the 15 mutants (all killed in the end; B6, B7 and B10 needed stronger tests first) and the browser notes in the report; gates ran once (common-test 832, renderer-test 37, no warnings in our modules, check-builds passes). Open for the owner: the Mini-boss and Boss approach speed is always capped by the Stage's Enemy speed at the defaults (a Boss spawned about 22 units out moved at 1 unit/s); the Stage 18 win was not seen in a browser (tests only); the Break message is a two-line stand-in until ticket 16; the red capitals line moves above the Charge in ticket 22. Closing commit: Add Bosses and Breaks: a Boss ends each Stage, Enter ends a Break, and the Stage 18 Boss wins.
