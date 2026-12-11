**Status:** ready-for-agent
**Blocked by:** none

# Live Bomb range

Spec: `.scratch/polish-round/spec.md`, A7 (Live wpm, Display, Step ladder, Blast, Clock). Brief: `../../streak-charge-and-menus-build/common-brief.md`.

## What to build

The Bomb Challenge's range starts at the lowest and grows live, drawn like the Charge.

## Acceptance criteria

- [ ] The range is 5 at 0 or 1 letters and follows the running wpm through the 20 Steps.
- [ ] The circle and a 20-Step bar with Sticky Fill show the lagged value; the live wpm number replaces the old line.
- [ ] The drawn radius eases and never jumps; a fall lags by the hold and slide.
- [ ] The blast uses the lagged Step radius at the last key and starts from the drawn radius.
- [ ] Nothing moves before the first key; a window away holds the clock.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
