# 18: Trader Outpost with Lives

**What to build:** A Break shows the Trader Outpost, where the Round's Points buy a higher maximum of Lives and the restore of an empty one.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 2, 7, 8, 9, 16)

**Blocked by:** 16 (Typed menus: start page and Break)

**Status:** ready-for-agent

- [ ] The Break shows an item card around the ship for `hull` and `repair`, with word, icon, name, effect, ranks and price or why it cannot be bought; Points and Lives are under the ship
- [ ] Typing or clicking an item buys it, as often as affordable; one that cannot be bought does nothing
- [ ] `hull` adds one maximum Life, which arrives empty, up to its Trader Outpost maximum, at 20 Points plus 10 per rank bought
- [ ] `repair` fills one empty Life, is offered only while one is empty, at 20 Points plus 10 per restore bought
- [ ] Bought ranks last the Round; spent Points leave the HUD count, and the Round Summary still counts every Point earned and lists the bought Upgrades
- [ ] The per-rank value, maximum ranks and prices are settings
- [ ] For the owner to check: the card layout
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
