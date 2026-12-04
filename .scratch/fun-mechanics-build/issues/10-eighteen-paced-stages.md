# 10: Eighteen paced Stages

**What to build:** A Round climbs through 18 Stages, each with 3 Waves at a fixed pace, and can be won. Until Bosses exist, a Stage ends when its Waves are over and the field is empty, and winning is clearing Stage 18.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 3, 4, 15, 17; ADR 0006)

**Blocked by:** 02 (Smaller state and scene modules), 03 (Words up to 14 letters), 04 (Settings in a local build only)

**Status:** done

- [x] The Stages are one settings table with the columns pace, length, Word letters and Enemy speed, at the values of spec section 4, one description per column; later tickets add their columns
- [x] Every Round starts at Stage 1; Starting Stage is a testing shortcut of the local build and is not in the defaults file
- [x] Enemies per Tier, First and Last Tier (under their Stage names), both spawn intervals, Extra spawn distance and the single Enemy speed are gone
- [x] The 3 Waves, two breathers, rising pace and spawn waits follow spec section 4; a Stage averages its pace and nothing spawns in a breather
- [x] Every Stage's first Enemy spawns at once
- [x] The six Stage colours each cover three Stages in order
- [x] Until ticket 15, a Stage ends when its Wave time is over and no Enemy is left, and the next starts
- [x] Clearing Stage 18 wins the Round, and the Round Summary says whether it was won or in which Stage it was lost
- [x] The breather, the Wave pace shares and the ordinary Hit distance are settings
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page


## Comments

2026-12-02, from the build.

### What changed in the settings

**Gone:** Enemies per Stage, First Stage, Last Stage, Spawn interval at start and at end, Extra spawn distance, and Enemy speed as one value (all leave `defaults.json`; Enemy speed is now a table column). The `Game.State.Spawn` interval ramp, `waitedAfter` and the "Stage counters move the Stage on" rule go with them.

**New:** the Stage table (72 cells: 18 Stages, four columns), Breather, Wave pace at the start and end, Hit distance, and the testing shortcut Starting Stage. A cell is one `Field` and one key (`stage<n>Pace`, `stage<n>Length`, `stage<n>Letters`, `stage<n>Speed`), row by row in the defaults file; the four cells of a column share the column's description (the "no two fields share a description" test now allows exactly that). Starting Stage is a field with `fieldInDefaultsFile = False`: it is stored, edited and listed in the differences like any other, but "Copy defaults file" leaves it out and a defaults file that has it is refused, so the deployed build always starts at Stage 1.

**Changed sentences:** the six Stage colour settings now cover three Stages each (labels "Stages 1 to 3" to "Stages 16 to 18"; sentence "The colour of the squares of Enemies in Stages 1 to 3.", and so on).

**No cross-field rule.** The Stage's length and the breather could have been tied by a range, but a reset of one then changed the other (the "reset every group" test found it). Instead breathers that do not fit a Stage's length shrink to leave one second of Wave time (`Game.State.Stage.shape`), so every combination plays.

### Ranges and sentences, for the owner to review

Defaults are those of spec section 17 (the Stage table those of section 4).

| Group | Key | Label | Default | Range | Why the ends | Sentence |
|---|---|---|---|---|---|---|
| Spawning | `breather` | Breather (s) | 4 | 0 to 60 | below 0 means nothing; a minute is longer than any Stage's pause is useful | The pause between two Waves, in which nothing spawns; too long for a Stage, it shrinks to leave a second of Waves. |
| Spawning | `wavePaceStart` | Wave pace at the start (%) | 92 | 1 to 1000 | at 0 the wait is infinite | The pace at the start of a Stage's Waves, in percent of the Stage's pace; the pace changes evenly from it to the end one. |
| Spawning | `wavePaceEnd` | Wave pace at the end (%) | 108 | 1 to 1000 | as the start | The pace at the end of a Stage's Waves, in percent of the Stage's pace; the pace rises evenly to it from the start one. |
| Spawning | `hitDistance` | Hit distance (units) | 1.1 | 0.1 to 2 | an Enemy must stop outside the Player's square; Enemies spawn at 2.2 units or more, and a larger distance would Hit on arrival in the view | How close an ordinary Enemy comes to the Player, centre to centre, before it stops and Hits. |
| Stages | `stage<n>Pace` | Stage n pace (wpm) | 20, 27, 34, 41, 48, 55, 62, 70, 78, 86, 95, 105, 116, 128, 142, 158, 178, 200 | 1 to 2000 | at 0 the wait is infinite; 2000 words a minute is far past a keyboard | The words a minute the Stage's Enemies come at, averaged over its length (5 characters a word); higher is more crowded. |
| Stages | `stage<n>Length` | Stage n length (s) | 35, 40, 45, 50, then 55 for Stages 5 to 18 | 1 to 3600 | below 1 there is no Wave time; an hour is far past a Stage | How long the Stage's three Waves and the pauses between them last together; it ends after that, once the field is empty. |
| Stages | `stage<n>Letters` | Stage n Word letters | 3 to 12 for Stages 1 to 10, 12 for Stages 11 to 18 | 3 to 14 | the word list has 3 to 14 letters | How many letters the Words of the Stage's Enemies have. |
| Stages | `stage<n>Speed` | Stage n Enemy speed (units/s) | 1 rising by 0.025 a Stage to 1.375 at Stage 16, then 1.4, 1.4 | 0.01 to 100 | at 0 an Enemy never arrives | How fast the Stage's Enemies move towards the Player; higher leaves less time to type their Words. |
| Testing shortcuts | `startingStage` | Starting Stage | 1 (not in the defaults file) | 1 to 18 | there are 18 Stages | The Stage a Round starts at, to try a late one; it is kept out of the defaults file. |
| Colours | `stage1Colour` to `stage6Colour` | Stages 1 to 3, 4 to 6, ..., 16 to 18 | as before | any `#rrggbb` | a colour | The colour of the squares of Enemies in Stages 1 to 3 (and 4 to 6, and so on). |

### Choices of the build (owner may want to overrule)

1. **Wave pace shares are percents** (92 and 108), not fractions, to read like the other percentages the spec lists (70%, 50%).
2. **The pace's `u` runs over the whole Wave time** (0 to 1 across the three Waves together), as the spec words it; the pace does not restart in each Wave.
3. **A spawn that falls due in the Tick that crosses into a breather, or past the Stage's length, waits for the next Wave (or is dropped at the end)**: it is late by the breather and the Tick, or lost with the Stage's end.
4. **A spawn owed at the end of a Stage's length is dropped** (`spawnOwed` is cleared), so no stale flag reaches the Boss (ticket 15).
5. **A Stage's Enemy speed is read from the Round's current Stage** for every Enemy on screen (an Enemy of the previous Stage cannot exist: a Stage ends with an empty field).
6. **The Round is won at once** when Stage 18 ends with an empty field; the winning screen opening 1 s later is ticket 17's. The Round Summary has a new first row "Result" (`Won`, or `Lost in Stage N`) and its heading reads "Round won" or "Round over".
7. **Ticket 05's open question 4** ("never goes back" with the table): a Round only ever moves to the next Stage and a changed row applies from the next read (the Stage's length at every Tick, pace, Word letters and speed as the README's table says), so there is nothing to go back to; the Starting Stage is read at `Start` only.
8. **Word availability.** The most Words of one length that can be carried at two to a start letter are 46 for 11 and 12 letters, 44 for 13, 41 for 14, 51 for 9 and 52 for 10 (HANDOVER notes); Stage 10 to 18 at their pace can fill the field only if the Player lets Enemies pile up, and a spawn that finds no Word is owed as before.
9. **Tests.** `tinyCfg` now has Stages of a day and speed 1 in every Stage (a Round of one Wave), and `spawnEvery x` gives a steady spawn every x seconds (no breather, no Wave shape); the recorded Round across the Stages ("determinism") was recorded again with Stages of 5 s (earlier recordings were of the Tier ramp). The Words-and-angles recording is unchanged.

### Review, 2026-12-02

Diff and tests read per criterion; gates ran once (common-test 678, renderer-test 39, no warnings in our modules); `tools/check-builds.sh` marker updated and passing. Notes for the owner: Stage length ranges 1 to 3600 with no cross-field rule (a breather that does not fit shrinks to leave 1 s of Wave time); a spawn owed at the end of a Stage is dropped; Enemy speed 1.025 showed as "1,025" in the Settings page under the agent's locale (not checked against old behaviour). Closing commit: Climb eighteen paced Stages, each three Waves, and win by clearing Stage 18.
