**Status:** needs-triage
**Blocked by:** 05

# The Step border is the Rhythm's progress

Spec: `../spec.md` C1. Brief: `../common-brief.md`.

## Acceptance criteria

- [ ] The border round the current Step's rectangle is drawn along the perimeter, clockwise from the top-left corner, for the fraction rhythm fill / full fill; empty at an empty Rhythm, the whole ring at a full one.
- [ ] The throbbing glow and halo stay, drawn on the filled part (halo may follow the same part); thickness fixed; a payout still flashes white round the whole rectangle; a stall halves the glow; a Typo empties it.
- [ ] Tests first red then green (fraction at 0, 0.25, 0.5, 1 gives the right covered length and start corner); one 600x400 screenshot at about half fill; README updated; `tools/gates.sh <name>` passes.

## Comments

Closed by commit dc57b59 The Step border is the Rhythm's progress, drawn clockwise from the top-left corner at a fixed thickness (ticket 06 of charge-typo-and-rush)
