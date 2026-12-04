# 11: Extra Enemies and Furthest Stage

**What to build:** The late Stages add Extra Enemies on top of their pace, and the game remembers the Furthest Stage and a win.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 4, 16, 18)

**Blocked by:** 06 (New saved progress), 10 (Eighteen paced Stages)

**Status:** done

- [x] The Stage table gains the extra letters column; Extra Enemies come as spec section 4 says, with Words of a random length from the Extra Enemy letter settings, without delaying paced spawns
- [x] The Furthest Stage is saved the moment a Stage is reached, and a win the moment the Round is won
- [x] The start page and the Round Summary show the Furthest Stage, or the win once any Round was won; neither shows before the first Round
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-02, from the build.

### New settings, for the owner to review

Defaults are those of spec sections 4 and 17.

| Group | Key | Label | Default | Range | Why the ends | Sentence |
|---|---|---|---|---|---|---|
| Stages | `stage<n>Extra` | Stage n extra letters (%) | 0 for Stages 1 to 10, then 4, 8, ... 32 for Stages 11 to 18 | 0 to 1000 | 0 brings none; 10 times the paced letters is far past playable | How many letters of Extra Enemies come on top of the Stage's pace, in percent of the letters its pace brings; 0 brings none. |
| Spawning | `extraLettersMin` | Extra Enemy letters, fewest | 3 | 3 to 14 | the word list has 3 to 14 letters | The fewest letters an Extra Enemy's Word can have; each has a random number of letters from this to the most. |
| Spawning | `extraLettersMax` | Extra Enemy letters, most | 12 | 3 to 14 | as the fewest | The most letters an Extra Enemy's Word can have; set below the fewest, the two swap places. |

The two Extra Enemy letter settings carry no cross-field range (as ticket 10 found, a reset of one then moves the other): the plan reads the smaller as the fewest and the larger as the most.

### Choices of the build (owner may want to overrule)

1. **The share is a percent of `P * T / 12`** letters (the pace's letters over the Stage's whole length), as spec section 4 words it; the cell is in percent like the Wave pace shares.
2. **The plan is made when the Stage starts** (at `Start`, and in `advanceStage`), from the settings then in force and the Round's generator; a setting changed mid-Stage applies from the next Stage. Letters are drawn until their sum reaches the share (the last Word may carry it over), each with a random moment in the Wave time.
3. **Extra Enemies spawn on the first Tick that reaches their moment, in a Wave only**; one that falls due as a breather begins waits for the next Wave; one that finds no Word stays planned and is retried each Tick; what is left at the Stage's length is dropped (also an item due in the Tick that crosses the length), as ticket 10 does for a paced spawn.
4. **Not counted in `spawnCounts`**, so `totalSpawned` and `spawnedIn` still count paced spawns only; `extrasSpawned` counts them per Stage. The plan holds at most 2000 Enemies (a setting asking for millions of letters cannot make the plan itself the problem).
5. **Extra Enemies are never Power or Bolt Enemies** by construction: those do not exist yet (tickets 12 and later), and take the place of paced spawns only.
6. **The Furthest Stage counts the Stage a Round starts in**, so it is saved at `Start` (Stage 1 once the first Round has started; with the local build's Starting Stage, that Stage). It only rises. The win is saved when the Round ends won.
7. **Start page and Summary wording.** The line is "Furthest Stage: N", and "Furthest Stage: Won" once any Round was won (the win in place of the number). Nothing shows before the first Round. The Summary's row is added after the Streak row and follows the stored save a frame after the Round's end.

### Review, 2026-12-02

Criteria checked against the tests and mutation notes in the report; gates ran once (common-test 703, renderer-test 39, no warnings in our modules, check-builds passes). For the owner: the local Starting Stage shortcut counts as reaching that Stage and raises the local save's Furthest Stage; the 2000-Enemy cap per Extra plan is the agent's own guard; wording "Furthest Stage: N" / "Won" is the agent's. Not browser-verified: a Summary with a numeric Furthest Stage in the local build. Closing commit: Add Extra Enemies to the late Stages and save the Furthest Stage and the win.
