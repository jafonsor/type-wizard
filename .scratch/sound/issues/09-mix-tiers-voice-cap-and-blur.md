# 09: Mix: tiers, voice cap, rate limits and blur

**Status:** ready-for-agent
**Blocked by:** 08

Spec: `../spec.md` (Spec section 5.). Brief: `../common-brief.md`.

## Acceptance criteria

- [ ] Every code has a tier; the 24-voice cap cuts the oldest sound of the lowest tier with a 10 ms fade, a tier 3 sound is never refused, the key click is outside the tiers.
- [ ] Per-code 40 ms gap (key click exempt); in a 100 ms window the 2nd explosion or Impact plays at 70% gain, the 3rd at 50%, later ones dropped.
- [ ] Family gains as listed, the compressor stays last, the effects step scales master linearly in tenths.
- [ ] New `play` calls are ignored while blurred or hidden; a paused Round (blur, web Settings page panel open) emits no game sounds from `step` and no key click; during a Speed-up there is no key click.
- [ ] The limits live in testable pure JS helpers or are checked through `stats`; the smoke test still passes. A note in the ticket on how a Shockwave burst was checked.

## Comments
