**Status:** needs-triage
**Blocked by:** none

# Space works on the first press

Spec: `../spec.md` C2. Brief: `../common-brief.md`. Use the `diagnosing-bugs` skill: reproduce first (the dev page through `?hook`, `tools/smoke.mjs`, and a unit test of `step` for the state-machine cases), find the cause, then test-first fix.

## Acceptance criteria

- [ ] The cause is stated in the Comments, with how it was reproduced.
- [ ] A test fails first for that cause and passes after the fix; the first Space press starts the Speed-up in: a fresh Round, a paused Round, after Blur then Focus, after a click on the Menu or Settings button, after a Break.
- [ ] `tools/gates.sh <name>` passes; if the cause is in `keys.js`, the smoke against the dev page shows a first press speeding up.

## Comments
