# 10: Pickups, Charge Steps and hazards

**Status:** done
**Blocked by:** 08

Spec: `../spec.md` (Spec sections 3, 4 and 6 (Points collected, Bolt collected, Charge Step up, Typo and Lock, Bonus lost, Player Hit, Life restored).). Brief: `../common-brief.md`.

## Acceptance criteria

- [x] Points collected (rising a semitone per tick within a burst, reset after 300 ms of quiet, one per 40 ms) and Bolt collected sound at the Plus Signs' and nuts' arrival.
- [x] Charge Step up plays one pentatonic pluck per Step on a rise only; a multi-Step jump plays the highest only; the Bomb Challenge range Steps use the same sound; the top Steps drop the overtone above 1500 Hz. Pure tests on the Step mapping and rise-only rule.
- [x] Typo sounds the picked buzz (half gain for repeated wrong letters while Locked); Bonus lost sounds when a Typo clears a Bonus above 0; Player Hit and Life restored sound.
- [x] Pure `soundOut` tests for each event; smoke still passes.

## Comments

Closing commit: 28161f8
