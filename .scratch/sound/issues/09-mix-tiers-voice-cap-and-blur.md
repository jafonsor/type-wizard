# 09: Mix: tiers, voice cap, rate limits and blur

**Status:** done
**Blocked by:** 08

Spec: `../spec.md` (Spec section 5.). Brief: `../common-brief.md`.

## Acceptance criteria

- [x] Every code has a tier; the 24-voice cap cuts the oldest sound of the lowest tier with a 10 ms fade, a tier 3 sound is never refused, the key click is outside the tiers.
- [x] Per-code 40 ms gap (key click exempt); in a 100 ms window the 2nd explosion or Impact plays at 70% gain, the 3rd at 50%, later ones dropped.
- [x] Family gains as listed, the compressor stays last, the effects step scales master linearly in tenths.
- [x] New `play` calls are ignored while blurred or hidden; a paused Round (blur, web Settings page panel open) emits no game sounds from `step` and no key click; during a Speed-up there is no key click.
- [x] The limits live in testable pure JS helpers or are checked through `stats`; the smoke test still passes. A note in the ticket on how a Shockwave burst was checked.

## Comments

- Checks: `node tools/audio-mix.test.mjs` (14 pure cases on the mix in `audio.js`, no browser; not run by the gates, which have no node), the `SoundTests` cases for the paused Round and `keyClickMuted`, `node tools/smoke.mjs` against `tools/dev.sh` (passes).
- Burst rule: the explosion and the Impact (any of the five kinds) are two groups with their own fixed 100 ms window, opened by the first play; so one Kill's Impact and explosion both play at full gain, and the 2nd, 3rd of one group play at 70% and 50%, later ones are dropped until the window ends. The 40 ms per-code gap means one code alone can reach the 3rd only at 0, 40, 80 ms; dropping needs different Impact codes.
- Shockwave burst check: no ears and no Comet effect yet (ticket for Comet effects is later), so a Shockwave was simulated in `audio-mix.test.mjs` (12 Kills of Shot fired, Impact and explosion inside 12 ms): the mix holds at most 24 live sounds, refuses the surplus and still admits a Typo (tier 3). By ear remains the user's check on a busy screen (`stats.dropped` counts what was cut or refused by reason: blur, muted, gap, burst, cap).
- The Haskell side stays unfiltered: `step` empties `soundOut` only for a paused Round (no input can emit there today; the test guards future sounds). Key click mute is told to JS by `setClickMuted` on every change of `keyClickMuted` (paused Round or Speed-up); blur and hidden are JS's own.
- Closing commit: e41b362
