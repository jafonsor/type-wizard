**Status:** done
**Blocked by:** 01, 05

# Double Points bounded by the reach circle

Spec: `.scratch/streak-charge-and-menus/spec.md`, A4, and its section E item 6. Brief: `../common-brief.md`.

## What to build

Only a kill inside the current reach circle has its award doubled (Bonus included); distance Bonus dropped.

## Acceptance criteria

- [x] A kill inside doubles Points and Bonus.
- [x] A kill just outside pays normal.
- [x] Stacks with Jackpot.
- [x] The timer follows the Step.
- [x] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
- 4a47857 Double Points only inside the reach circle: Kills outside pay as normal, Jackpot still stacks
