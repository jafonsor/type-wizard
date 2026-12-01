# 03: Words up to 14 letters

**What to build:** The word list holds Words of 3 to 14 letters, from the same sources and filters. Play does not change yet.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 5)

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] The list script and the check script cover 3 to 14 letters, running the script twice gives the same file, and the offensive word and proper noun filters apply to every length
- [ ] The sources notes and the README describe the new lengths
- [ ] The Word count per length and the change in wasm size are recorded under Comments and compared with spec section 5
- [ ] The time from Play to the first Enemy in the first Round of a page load is measured before and after, and recorded under Comments here and on `.scratch/first-enemy-delay/issues/01-first-enemy-delay.md`
- [ ] Rounds spawn only the lengths their Stages ask for
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
