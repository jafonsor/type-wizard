# 01: Tiers become Stages

**What to build:** The game calls a Tier a Stage everywhere, and plays exactly as before. The six Tiers become Stages 1 to 6, for Words of 3 to 8 letters.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 1, 19)

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] No code, test, Settings page text or README text says Tier, apart from history in comments that describe old saved data
- [ ] Stages are numbered 1 to 6; a Stage's Words are two letters longer than its number
- [ ] First Stage, Last Stage, Enemies per Stage and the six Stage colours behave as the old settings did. Values stored under the old names may be dropped without a migration (ticket 04 discards all saved settings)
- [ ] A seed gives the same Round as before
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
