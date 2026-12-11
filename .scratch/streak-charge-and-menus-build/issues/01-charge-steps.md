**Status:** ready-for-agent
**Blocked by:** none

# Charge Steps and the new Charge

Spec: `.scratch/streak-charge-and-menus/spec.md`, A3 and A4 (reach and double Points tables), and its section E item 1. Brief: `../common-brief.md`.

## What to build

20 Steps of 8 letters, the speed ladder and drain `T_k/12`, rename Charge Level to Charge Step, Sticky Fill slide in Steps per second (feels as today). Reaches and double Points time read the 20-step tables.

## Acceptance criteria

- [ ] Each Step's drain equals `T_k / 12`.
- [ ] Step 1 starts at 0 letters, Step 20 at 152.
- [ ] Reach at Steps 1 and 20: Powers 4 and 12.5, Comets 3 and 7.5.
- [ ] Double Points lasts 4 s and 12 s at Steps 1 and 20.
- [ ] Sticky Fill hold and slide unchanged.
- [ ] A mutant per criterion above is killed (table in the report); `tools/gates.sh` passes.

## Comments
