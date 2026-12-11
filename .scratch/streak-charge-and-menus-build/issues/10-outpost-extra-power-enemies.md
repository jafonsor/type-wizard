**Status:** done
**Blocked by:** 05, 08, 09

# Outpost: extra Power Enemies

Spec: `.scratch/streak-charge-and-menus/spec.md`, A7, and its section E item 10. Brief: `../common-brief.md`.

## What to build

Four cards (heals, chills, pushes, doubles), 3 per Break at 15/25/40, spawn next Stage on top of the 2.

## Acceptance criteria

- [x] No card for a kind not owned or switched off.
- [x] Prices step 15, 25, 40.
- [x] The fourth purchase is refused (`held 3/3`) whatever the kind.
- [x] Bought Enemies spawn in the next Stage only and do not carry; the 2 regular ones stay.
- [x] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments

Closing commit: 6098dfb (Ticket 10: Outpost extra Power Enemies).

Spec deviations: `heals` and `doubles` share a first letter with `hull` and `drag` (told apart by the second letter, as the Hangar's Powers are); the amendment said none clashes. The ring holds 13 fixed slots (a kind not owned leaves its slot empty); to fit 13 `slotW` went 7.2 to 6, `slotH` 6 to 5.6, the gap under the ship stays at nine Enemies' width at least (`computeRing`), and the Break hint line moved from y -2.9 to -2.6. Prices are three settings (`extraPrice1..3`), the cap is their count. Cleared a pre-existing unused-binding warning in `HangarTests` that failed the gate.
