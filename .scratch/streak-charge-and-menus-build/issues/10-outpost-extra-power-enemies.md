**Status:** ready-for-agent
**Blocked by:** 05, 08, 09

# Outpost: extra Power Enemies

Spec: `.scratch/streak-charge-and-menus/spec.md`, A7, and its section E item 10. Brief: `../common-brief.md`.

## What to build

Four cards (heals, chills, pushes, doubles), 3 per Break at 15/25/40, spawn next Stage on top of the 2.

## Acceptance criteria

- [ ] No card for a kind not owned or switched off.
- [ ] Prices step 15, 25, 40.
- [ ] The fourth purchase is refused (`held 3/3`) whatever the kind.
- [ ] Bought Enemies spawn in the next Stage only and do not carry; the 2 regular ones stay.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
