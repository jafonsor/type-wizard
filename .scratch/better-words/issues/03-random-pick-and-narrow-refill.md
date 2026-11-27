# 03: Random pick from the bag, and refill only the letters needed

**What to build:** A letter freed by a Kill no longer tends to come straight back, and a crowded screen no longer makes recently seen Words return early.

**Source:** `.scratch/better-words/spec.md` (section 2). Decided by the author on 2026-11-27 after the code review of tickets 01 and 02 (see ticket 02, "Code review of the branch"). It replaces two rules of the spec: "the next Word in the bag" and the reshuffle of the whole bag.

**Blocked by:** 02

**Status:** done

- [x] A spawn takes a Word at random from the bag's Words that fit (an allowed start letter, not on screen), each with the same chance, so a letter with more Words still comes up more often. Which letters are allowed does not change
- [x] A letter freed by a Kill comes back no more often than its share of the fitting Words; a test fails if the pick favours Words that were passed over earlier
- [x] When the bag holds no fitting Word but the Tier's list does, only the Words of the letters being tried go back into the bag; every other letter's Words in the bag stay as they were, and no Word is in the bag twice
- [x] A Word comes back only after every other Word of its start letter and length has been drawn, except where the others are on screen
- [x] The 10 latest draws of a Tier (at most the length's Word count less one) are not taken while another Word fits (best effort)
- [x] With nothing on screen, every Word of a length is drawn once before any repeats
- [x] A seed still gives a fixed sequence of Words
- [x] With the real list, how often a killed letter returns and how often a Word repeats on a crowded screen are measured and recorded under Comments, against the figures of ticket 02
- [x] A spawn's cost in the browser is measured and stays within a few milliseconds at every Tier, and a Tick with a spawn owed stays as cheap as in ticket 02
- [x] The spec, the module comment of `Game.Words` and the README describe the new rule
- [x] Verified in a real browser: the start letter rule still holds at every spawn

## Comments

### Built (2026-11-27)

`Game.Words.Bag` holds, by start letter, the Words still to draw (a letter with no entry has all of them) and the latest draws; `fullBag` is the bag before any draw. A bucket keeps its Words as a set per start letter. `drawWord` picks an index among the fitting Words with the Round's generator. There is no shuffle any more (`shuffle` and its test are gone). `Game.State` changed only in the name of the first bag.

### Criterion to mechanism

`common-test`: 503 cases, 0 errors, 0 failures.

| Criterion | Mechanism |
|---|---|
| Random pick, each Word the same chance | `WordsTests` "each fitting Word has the same chance" (2,000 seeds), "the chance counts the bag's Words, not the list's", "any of the bag's Words with an Available Letter"; the "repeating a letter" group (the set of possible Words for each screen) |
| A freed letter comes back no more than its share | `WordsTests` "a letter passed over while used comes back no more often than its share"; `StateTests` "in play, a letter freed by a Kill comes back about as often as any other free letter". Both were run against `315f6e0`'s `Game.Words` and failed: 915 of 1,000 draws (share 125), and 0.53 of spawns (a quarter expected). Now 130 and 0.245 |
| Refill of the letters tried only, no Word twice | `WordsTests` "the bag": every letter tried goes back and no other's; only the repeated letter; the list, not the bag, decides step and letter; a skipped letter is not refilled; a bag with a fitting Word is left alone; each Word once, under its own letter (a letter's Words are a set) |
| Back only after the letter's other Words | "Words go back only for a letter with none left that fits, never one on screen" (bag before and after every draw of 30 played screens), "each letter's Words are all drawn before one of them returns". Browser: every Word that came back was checked |
| Latest 10 draws left out | `WordsTests` "the latest draws" (any letter; taken when only they fit; no refill to avoid them; ten and no more; at most the count less one; kept newest first), and the two older cases (30 Words, 4 Words) |
| Nothing on screen: all before any repeats | "every Word is drawn once before any repeats, round after round" (four lists, 20 seeds); `StateTests` "a Round keeps its bag" |
| Fixed sequence per seed | `WordsTests` "draws are deterministic"; `StateTests` "determinism" |
| Measured with the real list | Below |
| Cost in the browser | Below |
| Spec, module comment, README | Spec section 2 (with the choices below), header of `Game.Words`, README "Words and start letters" |
| Browser | Below |

Broken on purpose, 19 variants (always the first fitting Word; letter first; a lean to untouched letters; refill of the whole bag, with Words on screen, on every draw, when only recent Words fit, or forgotten; drawn Word kept; no recent guard, uncapped, of five, strict, or not remembered; the bag deciding the step; Words on screen drawable; farthest repeated; no limit; the Round not keeping its bags): each failed a test. The last passed at first; "a Round keeps its bag" was added for it.

### Real list, old rule (`315f6e0`) against new (native simulation)

"On screen" is the number of Words on screen when the spawn is drawn, one spawn per Kill. (Ticket 02's script drew before applying the Kill; its Kill-closest-first figures come out identical this way.)

The next Word starts with the killed Word's letter (400 seeds of 100 spawns, oldest Killed; random Kills are within 4 points):

| on screen | Tier | old | new | the letter's share of the fitting list Words |
|---|---|---|---|---|
| 3 | 3 / 5 | 19.1 / 25.2% | 5.8 / 7.3% | 5.9 / 7.9% old, 5.8 / 7.4% new |
| 12 | 3 / 5 | 60.7 / 68.5% | 10.8 / 13.8% | 12.1 / 17.5% old, 10.9 / 13.7% new |
| 18 | 3 / 5 | 84.4 / 86.2% | 24.1 / 26.7% | 31.1 / 39.7% old, 23.3 / 26.7% new |

Repeated Words per Round, Tier 3 only (400 Rounds of 100 spawns):

| screen | old | new |
|---|---|---|
| 20 or fewer | 0 | 0 |
| 24 / 26 / 30 / 40, oldest Killed | 11.34 / 9.29 / 9.26 / 8.28 | 5.00 / 4.09 / 4.04 / 3.10 |
| 30 / 40, random Kills | 8.25 / 7.35 | 4.42 / 3.46 |
| at the limit, oldest / random | 7.26 / 7.66 | 3.04 / 3.78 |

Tiers 3 to 8 (100 Rounds of 600 spawns): 30 oldest 9.52 to 4.05; 30 random 10.13 to 5.57; 40 random 9.57 to 4.81; limit 7.21 to 3.05 and 10.44 to 5.51.

At the default spawn timing (200 Rounds of 600 spawns): none under either rule with up to 21 on screen or random lifetimes (mean 8 and 13.2 s). Each Enemy living 22 s (up to 25 on screen): 0.38 to 0.58, so a little more than before; 26.4 s (up to 29): 0.92 to 0.90.

What is left: 96 to 100% of the new rule's repeats are of letters with 4 or fewer Words of the length (old: about half), mostly `q` and `z`. They come sooner than the old repeats did (median 24 to 50 spawns after the last time, old 38 to 60). The same Word as the very next spawn after itself: 0 to 0.12 per Round (old 0 to 0.08). A recent draw was taken 0.6 to 0.9 times a Round under random Kills and not at all otherwise, never while a Word of the list outside the latest ten fitted.

### Cost (wasm, headless Chrome, Apple M1 Max)

A temporary copy of the build whose `?bench` page timed `step` (not committed), three runs.

| ms | ticket 02 | now |
|---|---|---|
| Tick with no spawn due, 49 or 50 Enemies | 0.021 to 0.024 | 0.021 to 0.025 |
| the same with a spawn owed | 0.07 to 0.10 | 0.07 to 0.10 |
| spawn on a crowded screen | 0.08 to 0.13 | 0.09 to 0.10 |
| spawn that refills (one letter / all letters), Tiers 3 to 8 | 1.0 to 14.6 (reshuffle) | 0.08 to 0.10 |
| spawn on an emptied screen, mean of 3,000 | | 0.05 to 0.08 |
| a Tier's first spawn, Tiers 3 to 8 | 2.6 to 12.8 | 0.9 to 2.6 |

### Browser check (build of this commit, `?hook`)

Every recorded spawn was checked against the start letter rule from the state at the spawn and `words.txt`, and every Word spawned a second time in a Round against "all the other Words of its letter and length have been spawned". All passed; the only console error was the local server's missing `favicon.ico`. 25 distinct start letters, then repeats nearest first, stop at 49; six releases; one owed spawn; two Rounds with Kills across Tiers (153 spawns); one Tier 3 Round near the limit (139 spawns, 6 Words came back: `qua` three times, `zoo` twice, `zip`). The script and screenshots are outside the repo (session scratchpad, `t03-browser/`).

### Gates

`nix build .#haskell-nix` compiled the changed `common` modules and `frontend` for native and wasm with 0 warnings. `common-test` 503 and `renderer-test` 36 (`--rebuild`) cases, 0 failures. The test build shows the same 11 warnings in `SceneTests.hs` and `AnimationTests.hs`.

### Choices made here (in the spec), for the author to overrule

- Words on screen stay out of a refill.
- When only recent draws fit, one is taken at random. Taking the oldest instead gave identical simulation results: two such Words to choose from never came up with the real list.
- "A Word comes back only after every other Word of its letter" holds from one refill to the next, not between any two draws of a Word: with a random order, the last Word before a refill can be the first after it. With `z` (two Words in Tier 3) that is possible when both are among the latest ten; it did not come up in the simulations.
- A refill waits until the bag holds no fitting Word, so a recent Word in the bag goes before an older one outside it. Not seen with the real list.
- With 11 or fewer Words of a length and nothing on screen, the ten-draw guard fixes the order after the first time through. Only test lists are that small.

### Review (2026-11-27)

Run again on this commit by the reviewer, who also read the diff (the two-axis `/code-review` was not run again for this ticket):

- `common-test` 503 cases and `renderer-test` 36, 0 failures; `nix build .#haskell-nix` ok. `common` and `frontend` recompiled for native and wasm: 0 warnings. The test build keeps its 11 earlier warnings.
- Seen red: always taking the first fitting Word, refilling every letter, and dropping the recent-draw guard.
- A separate Python model of the new rule over the real list (Tier 3) agrees: 5.00 and 4.04 repeated Words per 100 spawns at 24 and 30 on screen (oldest Killed); the killed letter returns in 5.6% and 10.6% of spawns with 3 and 12 on screen.
- Browser: the check script on the reviewer's build passed, with no failure.
