**Status:** done
**Blocked by:** none

# Outpost: locked items

Spec: `.scratch/polish-round/spec.md`, A1 (and A8, A9 of the previous spec). Brief: `../../streak-charge-and-menus-build/common-brief.md`.

## What to build

Locked Power and Comet kinds show dim after the buyable ones with `Unlock in Hangar`; typing one shakes.

## Acceptance criteria

- [x] Every kind not unlocked in the Hangar shows as a dim card after the buyable ones, price line `Unlock in Hangar`.
- [x] Typing a locked word plays the shake, buys nothing, no Typo, no Shot.
- [x] Words start with distinct characters on the screen.
- [x] Unlocking a kind in the Hangar removes its locked card at the next Outpost.
- [x] Overlap checked at narrow windows.
- [x] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments

- Comet-word choice: no variant needed. The Outpost here does sell the three Comet kinds (cards `shockwave`, `freeze`, `jackpot`), so a locked Comet kind is its existing card moved after the buyable ones, with the same word and the price line `Unlock in Hangar`. Locked Powers use `heals`, `chills`, `pushes`, `doubles`; as before, `heals` and `doubles` share their first letter with `hull` and `drag` and are told apart by the second (the typing takeover), so the distinct-characters rule is that of the existing tests (two leading characters).
- Layout: the ring keeps its 13 places; `Game.Menu.outpostCards` orders the cards (unlocked and others first, locked last, each in `Item` order). A Comet kind owned but switched off keeps its `Off in Hangar` card (unchanged); a Power owned but switched off has no card.
- Screenshot: `.scratch/polish-round-build/01-outpost-locked-items/outpost-600x400.png`.
- Tests (red then green), `common/test/ExtraPowerTests.hs` group `locked items`: order and `Unlock in Hangar` count, shake without buying/Typo/Shot, click on a moved locked card, distinct words and heals/doubles reachable, unlocking removes the locked card, switched-off Power has no card.
- Closing commit: 66a7d55 Outpost: locked Power and Comet kinds show dim after the buyable cards, Unlock in Hangar
