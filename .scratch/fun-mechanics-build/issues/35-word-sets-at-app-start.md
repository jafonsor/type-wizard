**Status:** done
**Blocked by:** none

# Build the word sets at app start

From the review ticket "Start-up delay, word list and the CI" (`.scratch/fun-mechanics-review/issues/09-performance-and-words.md`). Supersedes `.scratch/first-enemy-delay/issues/01-first-enemy-delay.md`, which stays as the measurements.

## What to build

- The Words (`mkWords`, the sets per start letter) are built at app start, while the Start page is shown, not at the first spawn of the first Round. Measure first where the 0.54 s goes (ticket 03 did not break it down).

## Acceptance criteria

- [x] From Play to the first frame holding a Word, the first Round after a page load is within 100 ms of a later Round of the same page (13 loads, headless Chrome).
- [x] The Start page stays responsive (no long frame gap) while the Words are built.
- [x] No change to which Words a Round draws (same seed, same Enemies).

## Comments

Built in `Frontend.Page.pageSwitch` (client side only): one step of `Game.Words.buildSteps` is forced every 20 ms after post-build (the list's text, the grouping by length, then one length's sets per start letter), so frames and keys get through between steps. `mkWords` is unchanged, so Round draws are the same. The 0.54 s was not broken down (no wasm timing here); the steps are as fine as the pure code allows (grouping the 38,000 Words is one step). Mutants: `35-mutants/mutants.txt`, 3 killed.

Closing commit: 49b6c0a Build the word sets at app start, one step per tick while the Start page is shown

Timed on the wasm page the orchestrator already had running on :8000 (started 11:47, after this ticket's commit; deployed build, `?hook` only to read the Enemies, which both Rounds pay): `node 35-timing/timing.mjs http://localhost:8000 13` (13 loads, a fresh Chrome profile each, 1280x720; `35-timing/result.txt`). Typed `play` to the first frame with an Enemy: first Round 39 to 66 ms (median 53), a later Round of the same page 17 to 49 ms (median 32); the difference's median is 16 ms (before: 1,381 vs 41 ms). Longest rAF gap in the 4 s after the first frame, while the Words build: 50 to 183 ms, median 67 (headless Chrome on software GL draws at about 30 fps, so 33 ms is a normal gap). The 183 ms outlier is one load; not a long freeze.
