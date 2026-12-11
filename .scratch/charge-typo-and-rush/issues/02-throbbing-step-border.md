**Status:** done
**Blocked by:** 01

# Throbbing Charge Step border

Spec: `../spec.md` A2. Brief: `../common-brief.md`.

## Acceptance criteria

- [x] The border round the current Step's rectangle throbs: brightness follows a wave of period `chargeThrobPeriod` (default 1.5 s, live setting).
- [x] Peak brightness and spread grow with the Rhythm's fill (dark at empty, full brightness near a full fill); a payout still flashes white; a stall halves it; a Typo clears it.
- [x] Thicker border and a halo spilling outside the cell (onto neighbouring Steps and above and below the lens) in the Step's lightened colour; thickness and halo reach are live settings too.
- [x] Nothing else of the lens changes; no overlap at narrow windows.
- [x] Tests seen failing first (the scene at two times differs; at higher fill the peak is brighter; at empty none is drawn); settings in defaults.json, Settings page, README, LiveSettingsTests; `tools/gates.sh` passes; one 600x400 screenshot.

## Comments

Done in the commit "The Charge Step border throbs" (Hud.chargeNodes: wave of chargeThrobPeriod, border and halo scaled by the Rhythm fill; settings chargeThrobPeriod, chargeBorderThickness, chargeHaloReach). Gates pass. Screenshot: .scratch/charge-typo-and-rush-build/02/charge-600x400.png.
