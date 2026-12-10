**Status:** done
**Blocked by:** none

# Build the word sets at app start

From the review ticket "Start-up delay, word list and the CI" (`.scratch/fun-mechanics-review/issues/09-performance-and-words.md`). Supersedes `.scratch/first-enemy-delay/issues/01-first-enemy-delay.md`, which stays as the measurements.

## What to build

- The Words (`mkWords`, the sets per start letter) are built at app start, while the Start page is shown, not at the first spawn of the first Round. Measure first where the 0.54 s goes (ticket 03 did not break it down).

## Acceptance criteria

- [~] untestable: needs the wasm page timed in headless Chrome (dev servers on :3003 and :3004 send no frames; `ob-run` is the orchestrator's). From Play to the first frame holding a Word, the first Round after a page load is within 100 ms of a later Round of the same page (13 loads, headless Chrome, no `?hook`; today median 1,381 vs 41 ms).
- [~] untestable: same reason (frame gaps need the wasm page). The Start page stays responsive (no long frame gap) while the Words are built.
- [x] No change to which Words a Round draws (same seed, same Enemies).

## Comments

Built in `Frontend.Page.pageSwitch` (client side only): one step of `Game.Words.buildSteps` is forced every 20 ms after post-build (the list's text, the grouping by length, then one length's sets per start letter), so frames and keys get through between steps. `mkWords` is unchanged, so Round draws are the same. The 0.54 s was not broken down (no wasm timing here); the steps are as fine as the pure code allows (grouping the 38,000 Words is one step). Mutants: `35-mutants/mutants.txt`, 3 killed.

Closing commit: 49b6c0a Build the word sets at app start, one step per tick while the Start page is shown
