# 01: The first Enemy after a page load comes late

**What to build:** In the first Round after a page load, the first Enemy appears as quickly as it does in later Rounds.

**Blocked by:** None (can start immediately)

**Status:** needs-triage

The author wants to tackle this eventually (2026-11-27). Acceptance criteria are still to be set.

## Measured

On the build of `.scratch/better-words/issues/01-real-word-list.md` (commit `ee76e2b`), headless Chrome 158, Apple M1 Max. Time from Play to the first Enemy:

| ms | Placeholder list (400 words) | Real list (24,031 words) |
|---|---|---|
| First Round after a page load | 555 to 594 | 1,466 to 1,513 (reviewer: 1,493) |
| Later Rounds of the same page | | 537 to 599 |

So the real list adds about 0.9 s, once per page load.

## Known

- The word list is processed (`mkWords`) at the first spawn of the first Round, because `gameWords` is lazy. It does not run at app start.
- `mkWords` was quadratic and was fixed in the same ticket; the 0.9 s is what remains after that fix.
- The 0.9 s has not been broken down into its parts.
- It has not been measured again since commits `a7ceb02` and `b7ee03d` changed how Words are held (now a set per start letter), so measure first.

## Comments

2026-11-27, `.scratch/calmer-view/issues/02-enemies-show-up-sooner.md`: with the first Enemy now spawning at once, it was drawn 51 to 110 ms after Play in the first Round of a page load (headless Chrome, 13 loads), and 28 to 104 ms in a rerun. The 1.5 s above was not seen. Check whether this ticket is still needed.
