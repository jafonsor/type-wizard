**Status:** done
**Blocked by:** none

# Caps Lock line clear of the timer rows

From the review ticket "Charge and timer rules the spec left open" (`.scratch/fun-mechanics-review/issues/05-charge-and-timers.md`). Spec section 16 (HUD) has the rule.

## What to build

- In a very narrow window the Caps Lock line can reach the timer rows (row 1, the snowflake). Place it so it never overlaps any timer row at any window size, keeping it above the Charge.

## Acceptance criteria

- [x] A pure layout test: at the narrowest supported window with both timers running, the Caps Lock line's box does not overlap row 0 or row 1.
- [x] Checked in a browser screenshot at a narrow window.

## Comments

Closing commit: fc128f4 Pin that the Caps Lock line clears both timer rows from the widest window to the narrowest that draws them
