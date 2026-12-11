**Status:** done
**Blocked by:** 05

# Typable-word look and the item circle

Spec: `.scratch/streak-charge-and-menus/spec.md`, A8, and its section E item 8. Brief: `../common-brief.md`.

## What to build

Bracket rule on every screen; the Outpost and Hangar as a circle of Enemies with floating sprites; explode-and-return on buying; the Power, Comet and pod looks. Check overlap at several window sizes (spec D).

## Acceptance criteria

- [x] Every typable word is `[word]`, monospace, bright white; typed letters gold; other text dimmed.
- [x] Outpost and Hangar draw one Enemy per item with its word below; clicks still work.
- [x] Buying explodes the Enemy and it returns about 0.7 s later with the new state.
- [x] Words on a screen still start with different characters.
- [x] The rings keep clear of the ship, Stage line, Menu control and Charge bar.
- [x] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments

Tests: `common/test/LookTests.hs` (new), `RingTests.hs`, and the old card tests moved to the ring.

- Brackets, gold and dimmed text: `LookTests` "brackets". Circle and the looks: "circle", `RingTests`, `PowerUnlockTests`. Explode and return: "blasts". Float: "floating". Clear of ship, HUD, window: "clear" and `RingTests`.
- Words still start with different characters: the Break's, start page's and Summary's do; the Hangar's four Powers share a first letter with an Upgrade's and are told apart by the second, as before this ticket (`MenuTests`, `LookTests` "words"). Not changed here.
- Judgement calls: the 0.7 s explode-and-return and the 6 px float are constants in `Game.Menu` (`explodeReturnTime`, `floatPixels`), not settings (the settings ticket may move them). The Break and Hangar texts moved inside the ring (message over the ship, Lives and Points left, `next` / `back` right, hint under). The name line carries the ranks (`Maximum Life 0/3`, `Bomb held 0/2`); the Comets' names lost "Comet"; an owned Hangar Upgrade shows its price one line up and the switch in the last line (no effect line); "Not owned" is gone (rank 0/max says it); "Switched off in Hangar" became "Off in Hangar" to fit the slot. Ring menus no longer have the 0.68 floor; in a phone-width window (420x820) they shrink to about 0.09 and the text is tiny, but nothing overlaps.
- Screenshots: `.scratch/streak-charge-and-menus-build/08-typable-look/` (Outpost and Hangar at 1280x720, 900x500, 600x400, 420x820).

Closing commit: (recorded in the next commit)
