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

2026-12-01, `.scratch/fun-mechanics-build/issues/03-longer-word-list.md`, which grows the list from 24,031 to 38,352 Words. Apple M1 Max, headless Chrome 158, 13 page loads per build, the builds before (commit `0871061`) and after taking turns, a fresh profile per load, 1280x720, default settings. ms from the Play click to the first frame holding a Word, as range (median):

| | before | after |
|---|---|---|
| First Round after a page load | 825 to 852 (843) | 1,360 to 1,393 (1,379) |
| Later Rounds of the same page | 35 to 63 (42) | 35 to 54 (41) |
| First Round, with `?hook` | 79 to 110 (94) | 100 to 126 (118) |

On the open question of 2026-11-27 (is this ticket still needed): the delay is there on the page as a player gets it. The 51 to 110 ms of that note was measured with `?hook` in the URL, and with it this run gives much the same. Without it the first Enemy of the first Round came after 0.84 s before the longer list and 1.38 s with it.

What was seen, not broken down further: in the slow first Round frames are drawn every 17 ms from about 60 ms on, each with no Word and the same number of shapes, and a CPU profile has the main thread idle for most of the wait (698 of 860 ms before, 1,166 of 1,398 ms after). A likely reading is that the work of the first spawn (`mkWords` among it) runs in short slices spread over many frames, and that writing the hook's summary on each state change lets it run on; neither is confirmed.
