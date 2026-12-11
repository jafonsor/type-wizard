**Status:** done
**Blocked by:** none

# Outpost and Hangar: no squares, Watermark counter

Spec: `.scratch/polish-round/spec.md`, A2 and A5. Brief: `../../streak-charge-and-menus-build/common-brief.md`.

## What to build

Remove the squares around icons; replace the small Points and Bolts lines with the Watermark.

## Acceptance criteria

- [x] No square is drawn around any icon on the Outpost or Hangar; icon, word, text and price stay.
- [x] The amount is a faint huge number behind the ship, with the small `Points` / `Bolts` word under it; it is behind everything and not typable.
- [x] It updates on a purchase; the old Points line and Bolts text are gone.
- [x] `counterOpacity` is a setting with range and description.
- [x] Overlap checked at 1280x720 and 420x820.
- [x] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments

Closing commit: bcb40b4 Outpost and Hangar: no squares round the icons, Points and Bolts as a Watermark behind the ship (counterOpacity)
