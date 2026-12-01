# 13: Mini-bosses

**What to build:** Mini-bosses appear among a Stage's Waves: bigger diamond hulls carrying a list of Words, typed in order, slower than other Enemies and pushed back by their own Hits. Words are lowercase until ticket 14.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 4, 5, 6, 7, 15)

**Blocked by:** 09 (Ships and stars), 10 (Eighteen paced Stages)

**Status:** ready-for-agent

- [ ] The Stage table gains the Mini-bosses column; they are spread evenly through the Wave time, each taking the place of an ordinary spawn, and all their characters count towards the pace
- [ ] Word lengths follow spec section 5; each Word is chosen when it first shows and counts for the start-letter rules, which are ignored for it only if nothing else fits
- [ ] Up to 3 Words show, stacked under the hull; only the top one can take Focus or count as Visible; Tab keeps completed Words
- [ ] The approach speed and the 1.6 unit Hit distance follow spec sections 4 and 6
- [ ] A Hit costs one Life; the Mini-boss slides halfway to the edge of the default view over 0.3 s, keeps its completed Words and comes again
- [ ] Each completed Word pays Points, adds 1 to the Streak and fires a Shot; the Kill count rises once, with the last Word
- [ ] Hull, plates, core, hidden-Word squares, Draw Order, Cursor, Camera and spawn distance follow spec section 15
- [ ] The stage progress strip marks each Mini-boss as it comes
- [ ] A Stage does not end while a Mini-boss is alive
- [ ] Mini-boss Words, the longer-Word chance and length, the approach time, the pushback share and the Hit distance are settings
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
