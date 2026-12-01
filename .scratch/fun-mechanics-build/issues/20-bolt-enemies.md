# 20: Bolt Enemies

**What to build:** Some Enemies award Bolts instead of Points. Bolts are kept between Rounds.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 4, 7, 16, 18)

**Blocked by:** 17 (Winning screen and Round Summary), 19 (The other three Upgrades)

**Status:** ready-for-agent

- [ ] 4 Enemies per Stage, each taking the place of an ordinary spawn, show a hex nut; never a Mini-boss, Boss or Extra Enemy
- [ ] A Bolt Enemy awards what it would have given in Points as Bolts, More Points included, with its own fraction carried over; a Typo does not remove its mark
- [ ] Hex nuts fly to the Player, one per whole Bolt, and the HUD Bolt count at the top left follows them
- [ ] Bolts are saved the moment they are earned, so losing or leaving keeps them
- [ ] The Round Summary shows the Bolts earned
- [ ] The number per Stage is a setting, and the saved Bolts can be edited as a testing shortcut of the local build
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
