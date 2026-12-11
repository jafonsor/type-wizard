**Status:** needs-triage
**Blocked by:** none

# A Typo resets the Charge

Spec: `../spec.md` A1. Brief: `../common-brief.md`.

## Acceptance criteria

- [ ] A Typo sets the Charge fill to 0 (Step 1) at once; the Sticky Fill is unchanged and slides down by the usual rule.
- [ ] This holds for a Typo on an ordinary Word, a Power Enemy's Word and a Comet's.
- [ ] A wrong letter while Locked, Tab, a key with no Focus, and a Bomb Challenge do not reset the Charge.
- [ ] The Rhythm, Streak and Bonus still clear on a Typo.
- [ ] Each criterion has a test seen failing first; existing tests that assumed the Charge survives a Typo are updated; `tools/gates.sh` passes.

## Comments
