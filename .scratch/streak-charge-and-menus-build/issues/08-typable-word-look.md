**Status:** ready-for-agent
**Blocked by:** 05

# Typable-word look and the item circle

Spec: `.scratch/streak-charge-and-menus/spec.md`, A8, and its section E item 8. Brief: `../common-brief.md`.

## What to build

Bracket rule on every screen; the Outpost and Hangar as a circle of Enemies with floating sprites; explode-and-return on buying; the Power, Comet and pod looks. Check overlap at several window sizes (spec D).

## Acceptance criteria

- [ ] Every typable word is `[word]`, monospace, bright white; typed letters gold; other text dimmed.
- [ ] Outpost and Hangar draw one Enemy per item with its word below; clicks still work.
- [ ] Buying explodes the Enemy and it returns about 0.7 s later with the new state.
- [ ] Words on a screen still start with different characters.
- [ ] The rings keep clear of the ship, Stage line, Menu control and Charge bar.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
