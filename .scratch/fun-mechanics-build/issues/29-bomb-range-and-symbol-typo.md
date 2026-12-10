**Status:** ready-for-agent
**Blocked by:** none

# Bomb range circle that does not flicker, and symbols as Typos

From the review ticket "Bomb rules the spec left open" (`.scratch/fun-mechanics-review/issues/02-bombs.md`). Spec section 14 has the rules.

## What to build

- The Bomb Challenge's range circle is drawn like the reach circles (spec section 12): the lowest and highest radius faintly, the current one bright with its area tinted.
- The current radius follows the Charge bar's logic (spec section 14): it rises with the challenge speed at once; when the speed falls it holds for the Sticky Fill's hold (setting), then slides down with the Sticky Fill's easing and rate. Reuse the Charge's Sticky Fill logic rather than copy it.
- The blast uses the radius shown at the last key.
- A symbol or other non-letter key typed in a Bomb Challenge is a Typo (sets the Bomb off at the lowest range). A modifier key alone is ignored.

## Acceptance criteria

- [ ] A speed that drops sharply leaves the circle in place for the hold, then it slides down; a rise shows at once.
- [ ] The lowest and highest radius are drawn faintly with the current one bright and tinted.
- [ ] The blast reaches the radius that was on screen at the last key.
- [ ] A symbol key in a Challenge is a Typo; Shift alone is not.
- [ ] Tests (decisive ones mutation-checked) and gates pass.
