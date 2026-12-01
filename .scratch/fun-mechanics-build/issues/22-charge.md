# 22: Charge

**What to build:** A bar at the bottom of the screen fills with each correct letter and drains all the time, with four Charge Levels read from its Sticky Fill. Nothing reads the level until ticket 23.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 11, 16)

**Blocked by:** 15 (Bosses and Breaks)

**Status:** ready-for-agent

- [ ] Filling, draining by quarter, Level size, the Sticky Fill and the Charge Level follow spec section 11
- [ ] The bar holds still during a Break and stays equally full at a new Stage; it starts each Round empty; menu typing adds nothing
- [ ] It is drawn as 40 squares labelled "Charge" in the Level's colour, the Sticky Fill faded, with the Streak above it and the capitals and Caps Lock lines above that
- [ ] Level size, drains, hold and slide speed are settings
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
