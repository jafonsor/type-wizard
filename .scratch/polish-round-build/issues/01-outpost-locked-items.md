**Status:** ready-for-agent
**Blocked by:** none

# Outpost: locked items

Spec: `.scratch/polish-round/spec.md`, A1 (and A8, A9 of the previous spec). Brief: `../../streak-charge-and-menus-build/common-brief.md`.

## What to build

Locked Power and Comet kinds show dim after the buyable ones with `Unlock in Hangar`; typing one shakes.

## Acceptance criteria

- [ ] Every kind not unlocked in the Hangar shows as a dim card after the buyable ones, price line `Unlock in Hangar`.
- [ ] Typing a locked word plays the shake, buys nothing, no Typo, no Shot.
- [ ] Words start with distinct characters on the screen.
- [ ] Unlocking a kind in the Hangar removes its locked card at the next Outpost.
- [ ] Overlap checked at narrow windows.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
