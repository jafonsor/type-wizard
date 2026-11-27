# 02: One Word per start letter, then repeat the closest

**What to build:** A new Enemy's Word starts with a letter no other Word on screen starts with. When there is none, it repeats the letter of the closest Enemy whose letter is not already repeated. No letter ever starts more than two Words on screen.

**Source:** `.scratch/better-words/spec.md` (section 2; Available Letter and Repeated Letter in the glossary)

**Blocked by:** 01

**Status:** done

- [x] While some Available Letter has a Word of the Tier's length, the spawned Word starts with an Available Letter, chosen by taking the next such Word in the Tier's bag
- [x] Otherwise it takes the letter of the closest Enemy among those whose letter starts exactly one Word on screen (distance at the spawn; a tie goes to the earlier spawn)
- [x] A letter with no Word of the Tier's length off screen is skipped, and the next closest Enemy's letter is tried
- [x] The rule counts Words of every Tier on screen
- [x] No letter starts more than two Words on screen, and no two Words on screen are equal
- [x] After a Kill, a Repeated Letter can be repeated again; a letter with no Word left on screen is available again
- [x] Words passed over stay in the bag in order; the bag is reshuffled only when its queue has no eligible Word and the Tier's list does
- [x] When nothing can spawn, one spawn is owed at most: it happens on the first Tick a Word can be drawn, the next a full interval later, and Tier counters do not move meanwhile
- [x] The `wordLookahead` setting is gone from the code, the Settings page and the README; a saved record that holds it still loads
- [x] A seed still gives a fixed sequence of Words
- [x] `WordsTests` and `StateTests` cover each rule above; the lookahead tests are replaced, and other tests whose tiny word lists have too few start letters for their Enemy count get longer lists
- [x] The module comment of `Game.Words` and the README describe the new rule
- [x] Verified in a real browser with a fast spawn seed: first letters stay distinct until the letters run out, then repeat nearest first

## Comments

### Built (2026-11-27)

`Game.Words.drawWord` now takes the word list, the Tier, the Words on screen (closest Enemy first) and the Tier's bag; the whole letter rule is in it, and nothing records the letters in use. `Game.State.spawnOne` sorts the Enemies by the same key as the Focus choice. `GameState.spawnOwed` marks an owed spawn. Each bucket also holds its Words by start letter (built on first use), so asking whether a letter has a Word off screen does not walk the bucket.

### Criterion to mechanism

Test names are in `common-test` (492 cases, 0 errors, 0 failures).

| Criterion | Mechanism |
|---|---|
| Available Letter, next such Word in the bag | `WordsTests` "Available Letters": the next in the bag whatever the letter (queue order decides), with nothing on screen, more Words come up more often (400 seeds). `StateTests` "an Available Letter is taken before any repeat" |
| Closest once-used letter, tie to the earlier spawn | `WordsTests` "the letter of the closest Enemy is repeated (any order of the three)". `StateTests` "neither the first nor the last spawned", "read from the positions", "a tie in the distance goes to the earlier spawn", "equal to a millionth of a unit", "after the Tick's movement" |
| Letter with no Word off screen skipped | `WordsTests` "only Word of this length is on screen", "no Word of this length at all", "Available Letters without a Word of this length lead to the repeat". `StateTests` "skipped for the next closest" |
| Every Tier counts | `WordsTests` "a Word of another length on screen takes its letter too", "count towards a letter's two". `StateTests` "Words of every Tier on screen count" |
| At most two per letter, no equal Words | `WordsTests` "the limit", "never drawn again while it is there". `StateTests` "nothing spawns", "no two Words on screen are equal" |
| Release | `StateTests` "a Repeated Letter can be repeated again", "available again", "only when both its Words are gone" (Kills typed through `step`) |
| Bag order and reshuffle | `WordsTests` "the Words passed over stay in the bag, in order" and the "the bag" group (the generator moves only on a reshuffle; the list, not the queue, decides the step and the letter) |
| One spawn owed | `StateTests` "owed spawns": counters, ids, bags and generator stay; made on the first Tick (dt 0 included) and not by the Kill; then a full interval (Ticks 1, 9, 17); an on-time spawn keeps its remainder; none while paused |
| `wordLookahead` gone, old record loads | `Main.hs` "the Word lookahead setting is gone", "still holds the removed wordLookahead loads" (versions 1 and 2), the version 1 browser record, 27 numbers. README. Browser run A |
| Fixed sequence per seed | `WordsTests` "draws are deterministic"; `StateTests` "determinism", one with Kills |
| Test lists | `testWords` has four Words per letter a to z (was first letters a to d only). The default-settings ramp test empties the field every Tick (101 Enemies cannot be on screen). The parked-tie typing test looks at all parked Enemies. The lookahead tests are replaced |
| Comment and README | Header of `Game.Words`; README "Words and start letters" and "Owed spawn" |
| Real browser | Below |

All rules together: `StateTests` "every spawn of Rounds with Kills follows the rule" checks 25 seeded Rounds Tick by Tick against its own reading of the rule.

Broken on purpose, 25 variants of `Game.Words` and `Game.State` (spawn order or farthest instead of closest, later tie, no rounding, distance before the move, current Tier only, no skip, no limit, limit three, repeat first, repeat only with all of a to z used, letter picked first, equal Words, queue deciding the step, reshuffle always, passed Words dropped or moved back, no recent guard, remainder or burst after an owed spawn, remainder dropped on time, counters moving, no release): each failed at least one test.

### Reshuffles with the real list (native simulation over `words.txt`)

At the default spawn timing, 200 Rounds of 600 spawns each: while every Enemy is Killed within 18 s of spawning (22 or fewer on screen), or after a random time with a mean up to 13.2 s (25 or fewer), no reshuffle and no repeated Word. At 22 s each (up to 26 on screen): 0.22 reshuffles per Round, 0.38 repeated Words. At 26.4 s, the whole trip from the spawn ring (up to 30): 0.34 and 0.92, all in Tier 3.

With the screen held at a fixed count, 400 Rounds of 100 Tier 3 spawns:

| on screen | reshuffles per 100 spawns | repeated Words per 100 |
|---|---|---|
| 5 to 20 | 0 | 0 |
| 24 | 3.0 | 11.3 |
| 26 to 30, closest Killed first | 2.0 to 2.1 | 9.3 |
| 30 to 40, random Kills | 2.0 to 2.5 | 7.4 to 8.3 |
| at the limit, random Kills | 2.0 | 7.7 |

A reshuffle discards the rest of the queue (median 85 to 95% of the Tier's list was still in it), so drawn Words come back, with random Kills sometimes only 1 or 2 spawns after their last use. Over 600 spawns in Tiers 3 to 8 with 30 or more on screen: 1.0 to 3.2 reshuffles and 7 to 10 repeated Words per Round. The causes are letters with few Words of a length: in Tier 3 `q` (1) and `z` (2), later `q` in Tier 4 (4) and `z` in Tier 8 (4).

The rule is built as the spec says. Whether to soften this is the author's call.

### Cost (wasm, headless Chrome, Apple M1 Max)

Measured with a temporary copy of the build whose `?bench` page timed `step` (not committed), three runs.

| | ms |
|---|---|
| Tick with no spawn due, 49 or 50 Enemies | 0.021 to 0.024 |
| the same with a spawn owed | 0.07 to 0.10 (0.05 to 0.07 more) |
| ordinary spawn, mean of 100 | 0.08 to 0.13 |
| spawn that walks a queue of 6,400 to 6,600 to its end | 1.0 to 1.4 |
| spawn that reshuffles, Tiers 3 to 8 | 1.0 to 1.4, 3.7 to 4.3, 6.6 to 7.9, 10.3 to 11.1, 13.2 to 14.6, 12.1 to 13.5 |
| a Tier's first spawn (letter index and shuffle), Tiers 3 to 8 | 2.6 to 2.8, 4.0 to 4.4, 6.9 to 7.4, 10.1 to 10.7, 12.8, 12.3 to 12.4 |

### Browser check (build of this commit, `?hook`)

Every recorded spawn was checked against the rule from the state at the spawn and `words.txt`. All passed; the only console error was the local server's missing `favicon.ico`.

- A stored record holding `wordLookahead: 33` loaded (its other values on the Settings page), was written back without the key, and the page has 27 number fields with no "Word lookahead".
- Spawn every 0.5 s, no Kills: 25 distinct first letters (`etlapsbcdmhorngjwuiyfvkqz`), then the same order again without `q` (one Tier 3 Word), then nothing more at 49 for 6 s; Tier counter 49.
- Six Kills at the limit: each time the next spawn came one Tick later with the freed letter.
- Interval 1 s, three Kills after 6 s at the limit: spawns 0.017 s after the first Kill, then 1.000 and 1.017 s apart.
- Two Rounds with Kills across Tiers (to Tier 8 and to Tier 6), 153 spawns: all follow the rule.

The script and screenshots are outside the repo (session scratchpad, `t02-browser/`). Before the passing run, one run failed in the script itself (it counted the new Round's first state as a spawn); parts A to C had passed in it.

### Gates

`nix build .#haskell-nix` compiled the changed `common` modules and `frontend` for native and wasm with 0 warnings. `common-test` 492 cases and `renderer-test` 36 (`--rebuild`), 0 failures. The test build shows the same 11 warnings in `SceneTests.hs` and `AnimationTests.hs`.

### For the author

- Reshuffles above about 22 Enemies on screen (numbers above). Options: keep as is; reshuffle only the missing letters' Words back into the queue instead of the whole bucket; or skip a letter whose queue has no Word.
- The glossary says a letter becomes repeated "only when none is available". The spec (rule 3) also repeats when Available Letters have no Word of the length, which with this list is the normal case at the end: no Word starts with `x`, so `x` is always available. The code follows the spec; the glossary is unchanged.


### Review (2026-11-27)

Run again on this commit by the reviewer:

- `common-test` 492 cases and `renderer-test` 36, 0 failures; `nix build .#haskell-nix` ok. `common` and `frontend` recompiled for native and wasm: 0 warnings. The test build keeps its 11 earlier warnings.
- Seen red: repeating the farthest letter instead of the closest, repeating before using an Available Letter, dropping the two-Word limit, and releasing owed spawns in a burst.
- Browser: the check script on the reviewer's build passed (25 distinct start letters, then repeats nearest first, stop at 49; six releases; one owed spawn; two Rounds with Kills).
- Reshuffles: a separate Python model of the rule gives the same figures for Tier 3 (none with 20 or fewer on screen; 2 to 3 per 100 spawns from 24 up).
- The glossary's Available Letter and Repeated Letter now say that a letter with no Word of the Tier's length does not hold back a repeat, as the spec's rule 3 does.

### Code review of the branch (2026-11-27)

Since `546760f`, on both axes. Applied in the cleanup commit: `startLetter` is exported and used by the Focus choice too; `drawWord` reads the on-screen start letters once; `hasFreeWord` and the test's `free` are now `hasWordOffScreen` (the glossary avoids "free letter"); `closeness` is now `closestKey`. After it: `common-test` 492 cases, 0 failures, and the build has no warnings in the app's modules.

Declined:

- `Status: done` is not among the roles of `triage-labels.md`: it is what this repo's closed tickets use.
- "Start letter" and "owed spawn" are not glossary terms: the spec and README define them.
- A tally record, test helpers and a newtype for the closest-first Words: small gains, no behaviour at stake.
- `bucket` is exported only for tests: it is how `mkWords` is checked.
- `tools/check-words.sh` was not asked for: it is the proof of ticket 01's list criteria.

Open, for the author:

- **A killed letter tends to come straight back.** A Word passed over because its letter was in use stays at the front of the bag, so it is often drawn as soon as a Kill frees the letter. In a model of the rule over the real list (Tiers 3 and 5, one spawn per Kill), the next Word reused the killed letter in 19 to 25% of cases with 3 Enemies on screen, 57 to 68% with 12 and 81 to 86% with 18. A random pick among the bag's allowed Words gives 6 to 8%, 11 to 14% and 24 to 27%. The code follows the spec as written ("the next Word in the Tier's shuffled bag"); the weighting test covers only an empty screen.
- **Spelling variants are in the list** (variant level 1): both `adviser` and `advisor`, `donut` and `doughnut`, `blond` and `blonde`.

Decided (2026-11-27): the author agreed to a random pick from the bag, and to refilling only the letters needed instead of reshuffling on a crowded screen; both are ticket 03. Filtering more offensive words: "not for now".

Decided (2026-11-27): the author said spelling variants in the list are fine.
