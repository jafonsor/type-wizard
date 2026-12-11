**Status:** ready-for-agent
**Blocked by:** 01, 05

# Double Points bounded by the reach circle

Spec: `.scratch/streak-charge-and-menus/spec.md`, A4, and its section E item 6. Brief: `../common-brief.md`.

## What to build

Only a kill inside the current reach circle has its award doubled (Bonus included); distance Bonus dropped.

## Acceptance criteria

- [ ] A kill inside doubles Points and Bonus.
- [ ] A kill just outside pays normal.
- [ ] Stacks with Jackpot.
- [ ] The timer follows the Step.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
