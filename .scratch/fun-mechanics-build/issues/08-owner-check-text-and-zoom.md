# 08: Owner check: text and zoom

**What to build:** The owner plays the build of ticket 07 on their own screens and decides whether the pixel text and the 35-unit view stay. This decides how the remaining pixel art is drawn.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 15, 19; ADR 0008)

**Blocked by:** 07 (Pixel text and the 35-unit view)

**Status:** ready-for-human

- [ ] Text reads well on the owner's screens. If not, the fallback of ADR 0008 (whole screen pixels, view varying by window) gets its own ticket, blocking 09
- [ ] Words are not too small at 35 units (about 12 screen pixels per letter width on a window 860 pixels tall). If they are, the view height default is lowered
- [ ] The verdict is recorded under Comments
