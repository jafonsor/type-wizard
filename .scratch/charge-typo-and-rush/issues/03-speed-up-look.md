**Status:** needs-triage
**Blocked by:** 02

# A Speed-up that shows

Spec: `../spec.md` A3. Brief: `../common-brief.md`.

## Acceptance criteria

- [ ] While Space is held, stars stream away from the Player along the idle drift's lines, as streaks pointing along the direction of travel.
- [ ] All streaks have the same thickness (small star size); big stars are only brighter; length depends on `rushStarFactor` (new live setting, default 12, range 1 to 50), not on distance from the Player; fading tail in 2 or 3 steps.
- [ ] `spaceSpeedFactor` default is 3.
- [ ] The Charge's freeze frame is `rushGreen`, 0.1 thick, opaque, fully encloses label, strip, lens and Bonus counter with a small gap, fades over `chargeFade`; the bar under stays gray.
- [ ] Releasing Space returns stars to the idle drift with no memory of the rush (as today).
- [ ] Tests seen failing first; settings in defaults.json, Settings page, README, LiveSettingsTests; update `SpeedUpTests`; `tools/gates.sh` passes; one 600x400 screenshot of a Speed-up.

## Comments
