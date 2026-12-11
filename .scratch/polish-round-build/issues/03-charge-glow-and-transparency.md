**Status:** done
**Blocked by:** none

# Charge bar: glow clipped, transparent over Enemies

Spec: `.scratch/polish-round/spec.md`, A3. Brief: `../../streak-charge-and-menus-build/common-brief.md`.

## What to build

Stronger Rhythm glow that stays inside its Step; the bar fades over Enemies.

## Acceptance criteria

- [x] The glow is stronger than before and no pixel of it or of the full-Rhythm flash lies outside the current Step's cell (shot of Steps 1, 10, 20).
- [x] With an Enemy body or Word behind the bar it eases to `chargeBehindOpacity`; with none it is opaque; no flicker at the edge.
- [x] `chargeBehindOpacity` and `chargeFade` are settings.
- [x] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments

Shot of Steps 1, 10, 20 (600x400, bar cropped): `03-shots/glow-steps-1-10-20.png`.

Closing commit: 908ac8b Charge bar: glow clipped to the current Step's cell and stronger, bar fades over Enemies (chargeBehindOpacity, chargeFade)
