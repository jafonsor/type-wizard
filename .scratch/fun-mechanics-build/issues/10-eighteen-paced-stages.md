# 10: Eighteen paced Stages

**What to build:** A Round climbs through 18 Stages, each with 3 Waves at a fixed pace, and can be won. Until Bosses exist, a Stage ends when its Waves are over and the field is empty, and winning is clearing Stage 18.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 3, 4, 15, 17; ADR 0006)

**Blocked by:** 02 (Smaller state and scene modules), 03 (Words up to 14 letters), 04 (Settings in a local build only)

**Status:** ready-for-agent

- [ ] The Stages are one settings table with the columns pace, length, Word letters and Enemy speed, at the values of spec section 4, one description per column; later tickets add their columns
- [ ] Every Round starts at Stage 1; Starting Stage is a testing shortcut of the local build and is not in the defaults file
- [ ] Enemies per Tier, First and Last Tier (under their Stage names), both spawn intervals, Extra spawn distance and the single Enemy speed are gone
- [ ] The 3 Waves, two breathers, rising pace and spawn waits follow spec section 4; a Stage averages its pace and nothing spawns in a breather
- [ ] Every Stage's first Enemy spawns at once
- [ ] The six Stage colours each cover three Stages in order
- [ ] Until ticket 15, a Stage ends when its Wave time is over and no Enemy is left, and the next starts
- [ ] Clearing Stage 18 wins the Round, and the Round Summary says whether it was won or in which Stage it was lost
- [ ] The breather, the Wave pace shares and the ordinary Hit distance are settings
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
