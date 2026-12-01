# 07: Pixel text and the 35-unit view

**What to build:** Every Word and HUD line is drawn in the bitmap font as pixel text, on a view 35 units high, with pixel edges blended so pixels look even on any screen.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 15; ADR 0008)

**Blocked by:** 02 (Smaller state and scene modules), 04 (Settings in a local build only)

**Status:** ready-for-agent

- [ ] Text is the Spleen 8x16 bitmap font, with its licence shipped; a field letter is 0.5 units wide and 1 tall
- [ ] The view height defaults to 35 units and stays a setting
- [ ] A field game pixel is 0.0625 units and may cover a fractional number of screen pixels, its edges blended over one screen pixel; everything scales with the window
- [ ] The HUD uses the fixed pixel of a 26-unit view (416 game pixels from top to bottom), whatever the view setting
- [ ] Spawning, Visible Words and the Camera follow the size of the drawn text
- [ ] Words move smoothly in screen pixels
- [ ] Screenshots on a 1x and a 2x screen at a few window sizes are recorded under Comments, ready for ticket 08
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
