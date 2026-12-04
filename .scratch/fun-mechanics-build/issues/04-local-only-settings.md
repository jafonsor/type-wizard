# 04: Settings in a local build only

**What to build:** Settings become a playtesting tool. A second, local build has the Settings page; the deployed page uses the defaults in code. The owner can see what differs from the defaults and copy a new defaults file to commit.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 17, 18; ADR 0007)

**Blocked by:** 01 (Tiers become Stages)

**Status:** done

- [x] A build flag compiles the Settings page into a second local build target with compiler pragmas; the README says how to build and run each
- [x] The deployed build has no Settings button, uses the defaults and ignores stored settings; the export and deploy still work
- [x] The local build keeps its settings and saved progress in its own browser storage, apart from the deployed page's
- [x] All defaults live in one data file in the repo, built into the game; "Copy defaults file" copies the whole file with the current values, ready to paste over it
- [x] Only values that differ from the defaults are stored, so a changed default applies with no migration; the old migrations are gone and settings saved by today's build are discarded
- [x] The Settings page starts with each changed value as "name: default → current" with its own reset, or "All defaults"
- [x] "Reset progress" is on the start page in both builds, needs two clicks and leaves settings alone
- [x] Ranges are wide and only stop values that would break the game; every setting keeps its description
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-01, from the build.

**The two builds.** The deployed build is `.#haskell-nix` (the default package); the local build is the flake package `.#local` (cabal flag `local-settings` of `frontend`). `tools/check-builds.sh <deployed> <local>` shows, by the strings in each wasm, that only the local one has the Settings page. The README says how to build and run each.

**Browser storage.** Deployed: progress in `typewizard.save` (unchanged), no settings read or written. Local: `typewizard.local.save` and `typewizard.local.settings`, a flat JSON object of only the values that differ from the defaults, with no version. What earlier builds stored under `typewizard.settings` is never read, which is how it is discarded.

**Browser checks** that need a quick Round use the local build and seed `typewizard.local.settings` (and `typewizard.local.save`) before the page loads, with `?hook` as before. The deployed build ignores seeded settings.

**Defaults file.** `common/defaults.json`, read at compile time; a missing or unknown key, a wrong type, an out-of-range number or a malformed colour fails the build. Tests that rely on an old value (those that pin the specs' numbers among them) fail after a default is retuned, until they are given the new one; the tests of the file and the storage do not state any default.

**One rule dropped with the wider ranges.** The end spawn interval may now be above the start one (the ramp then slows). The First and Last Stage keep their rule.

### Ranges and sentences, for the owner to review

Every setting of today's list (ticket 10 and later tickets change the list). A range stops only what would break the game; the upper ends of times, distances and counts are far past anything useful.

| Group | Key | Label | Default | Range | Changed (was) | Why the ends | Sentence |
|---|---|---|---|---|---|---|---|
| Rules | `startingLives` | Starting Lives | 3 | 1 to 1000 | **yes** (was 1 to 10) | below 1 there is no Round; the HUD draws a square per Life | How many Lives you have when a Round starts; losing the last one ends the Round. |
| Rules | `gracePeriod` | Grace Period (s) | 2 | 0 to 3600 | **yes** (was 0.5 to 10) | below 0 means nothing; at 0 a touching Enemy takes a Life every screen update | How long the Player is safe after a Hit; an Enemy still touching the Player when this ends Hits again. |
| Rules | `enemiesPerStage` | Enemies per Stage | 100 | 1 to 100000 | **yes** (was 10 to 200) | a Stage needs an Enemy | How many Enemies each Stage has before the next starts (the Last Stage never ends); the spawn interval changes over them. (sentence changed) |
| Rules | `firstStage` | First Stage | 1 | 1 to 6 | no | there are six Stages | The Stage a Round starts at, with Words 2 letters longer than its number; raising it above the Last Stage raises that too. |
| Rules | `lastStage` | Last Stage | 6 | First Stage to 6 | no | there are six Stages; below the First it would not do what it says | The highest Stage a Round reaches; it cannot be lower than the First Stage. |
| Rules | `streakGroupSize` | Streak group size | 10 | 1 to 10000 | **yes** (was 2 to 50) | a group needs a Kill | How many Kills without a Typo fill the Streak Meter and add 1 to the Bonus; lower means more Points. |
| Spawning | `intervalStart` | Spawn interval at start (s) | 2 | 0 to 3600 | **yes** (was 0.5 to 10) | at 0 Enemies come until no Word is free | Seconds between Enemies as each Stage begins (a Round's first appears at once); lower is more crowded. |
| Spawning | `intervalEnd` | Spawn interval at end (s) | 0.7 | 0 to 3600 | **yes** (was 0.2 to the start interval) | as the start; a ramp may now slow down | Seconds between Enemies by the end of each Stage, kept from then on in the Last Stage; lower is more crowded. (sentence changed) |
| Spawning | `spawnRadius` | Extra spawn distance (units) | 0 | 0 to 100 | **yes** (was 0 to 5) | below 0 Enemies would appear on screen | Extra distance added to where Enemies appear off screen; higher means they take longer to show up and arrive. |
| Spawning | `enemySpeed` | Enemy speed (units/s) | 1 | 0.01 to 100 | **yes** (was 0.2 to 5) | at 0 an Enemy never arrives, nor comes into view | How fast Enemies move towards the Player; higher leaves less time to type their Words. |
| Camera | `worldHeight` | World height (units) | 26 | 4 to 200 | **yes** (was 8 to 60) | spawn places need more than 2.5; above 200 the dot grid soon stops being drawn | How much of the world the screen shows from top to bottom; higher zooms out and spawns Enemies further away. |
| Camera | `cameraTimeConstant` | Camera time constant (s) | 0.6 | 0 to 60 | **yes** (was 0.05 to 2) | 0 jumps | How long a Camera slide, to a Focused Enemy or back, takes to get about two thirds of the way; higher is slower. |
| Camera | `cameraInset` | Camera inset (units) | 0.1 | 0 to 100 | **yes** (was 0 to 6) | below 0 means nothing | When Focus begins, the Camera tries to bring the whole Word at least this far inside the screen edges. |
| Camera | `playerMargin` | Player margin (units) | 3 | 0 to 100 | **yes** (was 1 to 8) | below 0 the Player could leave the screen | A Camera slide never brings the Player closer to a screen edge than this, even if the Word stays off screen. |
| Camera | `cameraFollow` | Camera follow | 0.1 | 0 to 2 | **yes** (was 0 to 0.6) | below 0 spawn places break at -1 and the slide runs backwards | How far towards a Focused Enemy the Camera slides, or further to show its Word; higher spawns Enemies further out. |
| Animation | `shotDuration` | Shot duration (s) | 0.12 | 0 to 60 | **yes** (was 0.05 to 1) | 0 draws no Shot | How long the Shot takes to reach a killed Enemy, whose square stays on screen until then. |
| Animation | `plusFlyDuration` | Plus Sign fly duration (s) | 1 | 0 to 60 | **yes** (was 0.1 to 2) | 0 lands at once | How long a Plus Sign takes to fly to the Player, where it adds 1 to the Points Counter. |
| Animation | `plusHold` | Plus Sign hold (s) | 0.15 | 0 to 60 | **yes** (was 0 to 1) | a time | How long a Kill's Plus Signs wait where they appear before the first one flies to the Player. |
| Animation | `plusStagger` | Plus Sign gap (s) | 0.08 | 0 to 60 | **yes** (was 0 to 0.5) | a time | The gap between one Plus Sign leaving and the next, shortened to fit the longest stagger; 0 sends them together. |
| Animation | `plusStaggerMax` | Plus Sign longest stagger (s) | 1.5 | 0 to 60 | **yes** (was 0 to 5) | a time | The most time from a Kill's first Plus Sign leaving to its last; 0 sends them all together. |
| Animation | `plusSpreadRadius` | Plus Sign spread radius (units) | 0.6 | 0 to 100 | **yes** (was 0 to 2) | a distance | How far from the killed Enemy its Plus Signs can appear, scattered at random; 0 stacks them on one spot. |
| Animation | `cursorSnapTime` | Cursor snap time (s) | 0.15 | 0 to 60 | **yes** (was 0.05 to 1) | 0 skips the snap | How long the Cursor's brackets take to close in on an Enemy when Focus begins. |
| Animation | `cursorSnapScale` | Cursor snap scale | 2.5 | 0 to 100 | **yes** (was 1 to 5) | below 1 the brackets open out | How far apart the Cursor's brackets start, as a multiple of their resting gap; 1 means no closing in. |
| Animation | `cursorPulseAmount` | Cursor pulse amount | 0.06 | 0 to 10 | **yes** (was 0 to 0.3) | above 1 the brackets cross, which is only odd | How far the Cursor's brackets move in and out once closed, as a fraction of their gap; 0 keeps them still. |
| Animation | `cursorPulsePeriod` | Cursor pulse period (s) | 0.8 | 0.01 to 60 | **yes** (was 0.2 to 3) | at 0 the position is not a number | How long one in-and-out pulse of the Cursor takes; higher pulses more slowly. |
| Timing | `maxTickDt` | Longest tick (s) | 0.1 | 0.001 to 10 | **yes** (was 0.02 to 0.5) | at 0 the game stands still | The most time the Round can advance in one screen update; a longer gap slows play, and higher allows bigger jumps. |
| Colours | `stage1Colour` | Stage 1 | #5ec8e5 | any `#rrggbb` | no | a colour | The colour of the squares of Enemies in Stage 1, whose Words have 3 letters. |
| Colours | `stage2Colour` | Stage 2 | #6fd68a | any `#rrggbb` | no | a colour | The colour of the squares of Enemies in Stage 2, whose Words have 4 letters. |
| Colours | `stage3Colour` | Stage 3 | #d6e06a | any `#rrggbb` | no | a colour | The colour of the squares of Enemies in Stage 3, whose Words have 5 letters. |
| Colours | `stage4Colour` | Stage 4 | #f2b45a | any `#rrggbb` | no | a colour | The colour of the squares of Enemies in Stage 4, whose Words have 6 letters. |
| Colours | `stage5Colour` | Stage 5 | #ee7f5c | any `#rrggbb` | no | a colour | The colour of the squares of Enemies in Stage 5, whose Words have 7 letters. |
| Colours | `stage6Colour` | Stage 6 | #e0577f | any `#rrggbb` | no | a colour | The colour of the squares of Enemies in Stage 6, whose Words have 8 letters. |
| Colours | `playerColour` | Player | #f5f5f5 | any `#rrggbb` | no | a colour | The colour of the Player's square. |
| Colours | `backgroundColour` | Background | #0e1117 | any `#rrggbb` | no | a colour | The colour of the background during a Round, and of the plate behind each Word. |
| Colours | `wordPlateOpacity` | Word plate opacity | 0.5 | 0 to 1 | no | an opacity | How solid the background-coloured plate behind each Word is: 0 is invisible, 1 hides what is behind it. |
| Colours | `dotGridColour` | Dot grid | #2a3140 | any `#rrggbb` | no | a colour | The colour of the grid of dots on the background. |
| Colours | `letterDefaultColour` | Letter | #e6e6e6 | any `#rrggbb` | no | a colour | The colour of letters still to be typed in Words, and of the Points, Total and Streak lines. |
| Colours | `letterTypedColour` | Letter typed | #6fe08a | any `#rrggbb` | no | a colour | The colour of the typed letters of the Focused Word, and of the Cursor outside Lock. |
| Colours | `letterLockColour` | Letter Lock-expected | #ff5c5c | any `#rrggbb` | no | a colour | During Lock, the colour of the letter you must type next, and of the Cursor. |
| Colours | `shotStartColour` | Shot ramp start | #4aa3ff | any `#rrggbb` | no | a colour | The Shot, Plus Signs, Streak Meter and +N Bonus start at this colour and shift to the end one as the Streak grows. |
| Colours | `shotEndColour` | Shot ramp end | #ff3b3b | any `#rrggbb` | no | a colour | The colour the Shot, Plus Signs, Streak Meter and +N Bonus reach once one Streak has filled the Meter 10 times. |

### Review, 2026-12-01

- Gates rerun on both builds (`.#haskell-nix`, `.#local`) and both test suites: 597 and 36 cases, no failures; forced rebuild with no warnings in our modules. `tools/check-builds.sh` passes, and fails with the builds swapped.
- Four rules broken at once (every value stored, the deployed build reading settings, no range check on the defaults file, one save key for both builds) gave 12 failures in the tests meant to catch them.
- Browser (headless Chrome), both builds exported under one origin: the deployed build ignores seeded settings and has no Settings button; the local build lists differences, stores only them, copies the file, and keeps its own progress.
- The copied file pasted over `common/defaults.json` built, and the deployed page used it. Two tests then failed, as the README says: "defaults match spec sections 9 and 11" and the Player colour scene test. A file with `startingLives` 5000 failed the build, naming it.
- Frame times at the widest ranges: world height 200 held a 16.7 ms median (95th percentile 33.3 ms) on this machine. 1000 Lives draw one row of squares that runs under the Points lines.
- One forced rebuild of the wasm `common` library stalled during the build and did not stall again, in 12 repeats or in the review's run. Cause unknown; not seen in CI, which has not run.
