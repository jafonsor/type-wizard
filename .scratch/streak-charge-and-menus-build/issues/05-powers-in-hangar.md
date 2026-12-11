**Status:** ready-for-agent
**Blocked by:** none

# Powers in the Hangar

Spec: `.scratch/streak-charge-and-menus/spec.md`, A6, and its section E item 5. Brief: `../common-brief.md`.

## What to build

The four Power unlocks and switches (20/30/40/50 Bolts, total 1050), spawn only of owned, switched-on kinds (2 per Stage, shuffled sets), save gains owned Powers and switches, old saves read as none owned, Hangar arc of 7 cards.

## Acceptance criteria

- [ ] With no Power owned no Power Enemy spawns.
- [ ] A switched-off kind never spawns.
- [ ] 2 per Stage with 1, 2 or 4 kinds owned.
- [ ] Prices 20/30/40/50; Hangar total 1050.
- [ ] A purchase affects the next Round only.
- [ ] An old save reads with none owned and keeps Bolts and Comet unlocks.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
