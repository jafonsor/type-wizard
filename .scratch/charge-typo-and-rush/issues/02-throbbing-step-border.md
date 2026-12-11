**Status:** needs-triage
**Blocked by:** 01

# Throbbing Charge Step border

Spec: `../spec.md` A2. Brief: `../common-brief.md`.

## Acceptance criteria

- [ ] The border round the current Step's rectangle throbs: brightness follows a wave of period `chargeThrobPeriod` (default 1.5 s, live setting).
- [ ] Peak brightness and spread grow with the Rhythm's fill (dark at empty, full brightness near a full fill); a payout still flashes white; a stall halves it; a Typo clears it.
- [ ] Thicker border and a halo spilling outside the cell (onto neighbouring Steps and above and below the lens) in the Step's lightened colour; thickness and halo reach are live settings too.
- [ ] Nothing else of the lens changes; no overlap at narrow windows.
- [ ] Tests seen failing first (the scene at two times differs; at higher fill the peak is brighter; at empty none is drawn); settings in defaults.json, Settings page, README, LiveSettingsTests; `tools/gates.sh` passes; one 600x400 screenshot.

## Comments
