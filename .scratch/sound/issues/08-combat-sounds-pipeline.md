# 08: Combat sounds pipeline

**Status:** ready-for-agent
**Blocked by:** 06

Spec: `../spec.md` (Spec sections 2 (Reporting, Timing), 3 (picked combat recipes), 4 (Shot fired).). Brief: `../common-brief.md`.

## Acceptance criteria

- [ ] `GameState` has `soundOut`, emptied at the start of every input in `step`; the existing `performEvent_` on `updated gameState` drains it into `play` calls in the same propagation; replays and `Game.Staged` stay silent.
- [ ] A Kill emits Shot fired (delay 0, param `p = Bonus/(Bonus+30)`, a pure tested function), then the Impact for the Enemy kind (ordinary, armour hit, Mini-boss/Boss kill, Comet, Bolt Enemy, Power Enemy) and Enemy explosion at delay `kaShotDur`; an armour hit emits no explosion.
- [ ] The picked recipes of Shot fired, the five Impacts and the explosion are in `audio.js`.
- [ ] Pure tests: a scripted Kill gives the kinds and delays, one step later `soundOut` is empty, an armour hit gives no explosion, the `p` function (0, 30, 100, below 1).
- [ ] The smoke test asserts Shot fired, Impact and explosion counts above 0, unknown codes 0, no console errors.

## Comments
