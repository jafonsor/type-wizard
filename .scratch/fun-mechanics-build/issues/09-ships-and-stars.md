# 09: Ships and stars

**What to build:** The field looks like space: the Player and Enemies are pixel ships over still stars, and the Shot, Plus Signs, Cursor and Streak Meter are drawn in the same pixels. Look D of the Space theme prototype named in the spec is the reference.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 15)

**Blocked by:** 08 (Owner check: text and zoom)

**Status:** ready-for-agent

- [ ] The Player is a white ship with a blue engine that eases round to face its Focus; an Enemy is a dart in its Stage's colour pointing at the Player
- [ ] Each ship shape is made at start-up as images for 64 directions and tinted with its colour
- [ ] Sparse still stars, fixed in the world in one layer, replace the dot grid; the dot grid colour setting becomes the star colour
- [ ] Shot, Plus Signs, Cursor, Streak Meter and Lives are drawn in field pixels; the Shot duration defaults to 0.3 s
- [ ] A destroyed Enemy breaks into pieces for 0.7 s
- [ ] Motion is calm: nothing spins, and stars and engine flames are still
- [ ] The Hit flash, the Grace Period blink, the Shot colour ramp, the Streak Meter animations and the Cursor colours work as before
- [ ] Frame time with a crowded field is measured and recorded under Comments
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
