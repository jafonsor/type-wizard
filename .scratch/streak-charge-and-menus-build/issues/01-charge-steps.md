**Status:** done
**Blocked by:** none

# Charge Steps and the new Charge

Spec: `.scratch/streak-charge-and-menus/spec.md`, A3 and A4 (reach and double Points tables), and its section E item 1. Brief: `../common-brief.md`.

## What to build

20 Steps of 8 letters, the speed ladder and drain `T_k/12`, rename Charge Level to Charge Step, Sticky Fill slide in Steps per second (feels as today). Reaches and double Points time read the 20-step tables.

## Acceptance criteria

- [x] Each Step's drain equals `T_k / 12`.
- [x] Step 1 starts at 0 letters, Step 20 at 152.
- [x] Reach at Steps 1 and 20: Powers 4 and 12.5, Comets 3 and 7.5.
- [x] Double Points lasts 4 s and 12 s at Steps 1 and 20.
- [x] Sticky Fill hold and slide unchanged.
- [x] A mutant per criterion above is killed (table in the report); `tools/gates.sh` passes.

## Comments

Closed in the commit "Charge Steps: 20 Steps of 8 letters, T_k / 12 drain, 20-step reach and double Points tables". 14 mutants all killed (`01-charge-steps/results.txt`); `tools/gates.sh` green; `tools/smoke.mjs` passes on the dev page. Settings replaced: `chargeLevelSize`, `chargeDrain1..4`, `reach1..4`, `doubleSeconds1..4`, `cometReach1..4` became `reachStep1/20`, `doubleSecondsStep1/20`, `cometReachStep1/20`; `chargeSlide` default 3 Steps/s. HUD and reach rings keep four quarters (5 Steps each) until tickets 4 and 7.
