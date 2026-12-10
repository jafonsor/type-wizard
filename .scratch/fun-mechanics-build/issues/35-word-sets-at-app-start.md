**Status:** ready-for-agent
**Blocked by:** none

# Build the word sets at app start

From the review ticket "Start-up delay, word list and the CI" (`.scratch/fun-mechanics-review/issues/09-performance-and-words.md`). Supersedes `.scratch/first-enemy-delay/issues/01-first-enemy-delay.md`, which stays as the measurements.

## What to build

- The Words (`mkWords`, the sets per start letter) are built at app start, while the Start page is shown, not at the first spawn of the first Round. Measure first where the 0.54 s goes (ticket 03 did not break it down).

## Acceptance criteria

- [ ] From Play to the first frame holding a Word, the first Round after a page load is within 100 ms of a later Round of the same page (13 loads, headless Chrome, no `?hook`; today median 1,381 vs 41 ms).
- [ ] The Start page stays responsive (no long frame gap) while the Words are built.
- [ ] No change to which Words a Round draws (same seed, same Enemies).
