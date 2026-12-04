# 01: Tiers become Stages

**What to build:** The game calls a Tier a Stage everywhere, and plays exactly as before. The six Tiers become Stages 1 to 6, for Words of 3 to 8 letters.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 1, 19)

**Blocked by:** None (can start immediately)

**Status:** done

- [x] No code, test, Settings page text or README text says Tier, apart from history in comments that describe old saved data
- [x] Stages are numbered 1 to 6; a Stage's Words are two letters longer than its number
- [x] First Stage, Last Stage, Enemies per Stage and the six Stage colours behave as the old settings did. Values stored under the old names may be dropped without a migration (ticket 04 discards all saved settings)
- [x] A seed gives the same Round as before
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-01, reviewed and closed.

- Gates, with a forced rebuild of our derivations: `common-test` 586 cases (577 before), `renderer-test` 36, no failures, no warnings in our modules.
- The seeded Round test passes on the code before the rename (578 cases) and after it. With a Word length or a Stage colour changed on purpose, 51 cases fail.
- Browser (headless Chrome, built page): the builds before and after gave the same states and byte-identical screenshots for a seeded Round through Stages 1 to 6; no text says Tier.
