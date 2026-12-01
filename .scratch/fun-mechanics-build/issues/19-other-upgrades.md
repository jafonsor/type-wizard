# 19: The other three Upgrades

**What to build:** The Trader Outpost also sells a longer Grace Period, slower Enemies and more Points.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 7, 8, 9)

**Blocked by:** 18 (Trader Outpost with Lives)

**Status:** ready-for-agent

- [ ] `ward`, `drag` and `loot` have cards and follow the prices and maximum ranks of spec sections 8 and 9
- [ ] Each Grace Period rank adds 0.25 s; each slower-movement rank takes 4% off every Enemy's speed, Mini-bosses and Bosses included, ranks adding up; each More Points rank adds 20%
- [ ] Points fractions carry over within the Round, exactly: five awards of 1.2 pay 6
- [ ] There is one Plus Sign per whole Point, and the Points Counter follows them
- [ ] The Round Summary lists all bought ranks
- [ ] The per-rank values, maximum ranks and prices are settings
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
