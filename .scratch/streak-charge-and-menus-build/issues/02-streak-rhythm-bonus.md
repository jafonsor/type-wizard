**Status:** ready-for-agent
**Blocked by:** 01

# Streak, Rhythm, Bonus

Spec: `.scratch/streak-charge-and-menus/spec.md`, A2, and its section E item 2. Brief: `../common-brief.md`.

## What to build

Rhythm, Bonus by Step, Typo clears, Streak data only, Streak Meter removed, Streak and Bonus not carried or saved (a save that holds them is read and they are dropped).

## Acceptance criteria

- [ ] A full Rhythm pays +N by Step at the table's values.
- [ ] Going up a Step keeps Rhythm; going down clears it and keeps Bonus.
- [ ] A Typo clears Streak, Rhythm and Bonus.
- [ ] A letter gap over 1.5 s stops the fill.
- [ ] Nothing of Streak or Bonus is written to the save.
- [ ] Longest Streak counts from 0 each Round; a Bomb Challenge's Words add to the Streak.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
