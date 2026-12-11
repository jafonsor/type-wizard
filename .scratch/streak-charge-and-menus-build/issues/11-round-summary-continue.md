**Status:** done
**Blocked by:** 02

# Round Summary with one continue

Spec: `.scratch/streak-charge-and-menus/spec.md`, A10, and its section E item 11. Brief: `../common-brief.md`.

## What to build

Remove the winning screen; Round Summary opens 1 s after the Stage 18 Boss Kill with 'Round won' and the ring of 18 darts; only word `continue` (Escape and click the same); Enter does nothing on any menu; Streak line removed.

## Acceptance criteria

- [x] A Stage 18 Boss Kill opens the Round Summary 1 s later.
- [x] There is no `again`, `hangar` or `start` word.
- [x] Enter does nothing on every menu; Escape on the start page does nothing.
- [x] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments

Closing commit: dcc7458
