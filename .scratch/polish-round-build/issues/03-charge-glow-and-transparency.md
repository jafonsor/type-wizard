**Status:** ready-for-agent
**Blocked by:** none

# Charge bar: glow clipped, transparent over Enemies

Spec: `.scratch/polish-round/spec.md`, A3. Brief: `../../streak-charge-and-menus-build/common-brief.md`.

## What to build

Stronger Rhythm glow that stays inside its Step; the bar fades over Enemies.

## Acceptance criteria

- [ ] The glow is stronger than before and no pixel of it or of the full-Rhythm flash lies outside the current Step's cell (shot of Steps 1, 10, 20).
- [ ] With an Enemy body or Word behind the bar it eases to `chargeBehindOpacity`; with none it is opaque; no flicker at the edge.
- [ ] `chargeBehindOpacity` and `chargeFade` are settings.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
