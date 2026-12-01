# 21: Hangar

**What to build:** Between Rounds, Bolts buy permanent Upgrades in the Hangar, which can be switched off and on.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 8, 10, 16, 18)

**Blocked by:** 20 (Bolt Enemies)

**Status:** ready-for-agent

- [ ] The Hangar opens by `hangar` from the start page and the Round Summary, and `back` or Escape returns to where it was opened from
- [ ] Its cards sell ranks of `hull`, `ward`, `drag` and `loot` for 25, 60 and 150 Bolts, to their Hangar maximums (2 for `hull`), with no refunds; Bolts show under the ship, and under `hangar` on the start page
- [ ] An owned Upgrade switches off and on by typing its word capitalised or clicking its switch
- [ ] Active Hangar ranks apply from the next Round and add to Trader Outpost ranks; Hangar Lives start filled; Trader Outpost prices ignore Hangar ranks
- [ ] Ranks and switches are saved on change; ranks above a lowered maximum are cut with no refund
- [ ] The Round Summary shows active Upgrades with Hangar and Outpost ranks
- [ ] Maximum ranks and prices are settings
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
