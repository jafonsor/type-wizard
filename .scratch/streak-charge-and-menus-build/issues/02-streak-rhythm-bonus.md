**Status:** done
**Blocked by:** 01

# Streak, Rhythm, Bonus

Spec: `.scratch/streak-charge-and-menus/spec.md`, A2, and its section E item 2. Brief: `../common-brief.md`.

## What to build

Rhythm, Bonus by Step, Typo clears, Streak data only, Streak Meter removed, Streak and Bonus not carried or saved (a save that holds them is read and they are dropped).

## Acceptance criteria

- [x] A full Rhythm pays +N by Step at the table's values.
- [x] Going up a Step keeps Rhythm; going down clears it and keeps Bonus.
- [x] A Typo clears Streak, Rhythm and Bonus.
- [x] A letter gap over 1.5 s stops the fill.
- [x] Nothing of Streak or Bonus is written to the save.
- [x] Longest Streak counts from 0 each Round; a Bomb Challenge's Words add to the Streak.
- [x] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments

Closed in the commit "Streak, Rhythm and Bonus: Rhythm pays Bonus by Charge Step, Streak data only, Streak Meter removed, nothing of them saved". New: `Game.Rhythm`, `common/test/RhythmTests.hs`; settings `rhythmFill` 6, `rhythmGap` 1.5, `bonusFirst` 1, `bonusLast` 5 (Charge group). Deviations: `streakGroupSize` stays, only to place the Shot and Plus Signs on the colour ramp (ticket 12 decides); the Round Summary's "Streak" row went with `resStreak` (ticket 11 lists it too); the HUD's "Streak N" line stays (ticket 4). `tools/gates.sh` green. No browser check: the dev page on http://localhost:3003/ was not running.
