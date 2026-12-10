**Status:** done
**Blocked by:** none

# Escape closes the Settings panel; README note on spec-pin tests

From the review ticket "Settings panel questions" (`.scratch/fun-mechanics-review/issues/08-settings-panel.md`). Local build only.

## What to build

- Escape while the Settings panel is open closes it and the Round resumes as when the Settings button closes it. Escape never leaves the page or the Round while the panel is open.
- README: say that after "Copy defaults file" the spec-pin tests fail on purpose until they are given the new numbers.

## Acceptance criteria

- [x] A pure test: Escape with the panel open closes it, the Round is not abandoned, and Ticks resume.
- [x] Menu and a click on the field behave as before (Menu leaves; the click does nothing).
- [x] The README sentence exists.
- [x] A mutant that makes Escape leave the Round is killed.

## Comments

Closing commit: 0287d18 Record ticket 33's closing commit

## Comments

Closing commit: a648423 Close the Settings panel on Escape instead of ignoring it, and say the spec-pin tests fail on purpose after a defaults copy

Browser check on `tools/dev.sh` (port 3005, `node tools/shoot-url.mjs 'http://localhost:3005/?hook&stage=2' --click '[data-settings-toggle]' --key Escape ...`): with the panel open the state is `panelOpen` true and `paused` true; after Escape the panel element is gone, `panelOpen` is false, the Round is still `Running` and `paused` stays true, and `roundTime` does not move (1.2667 s at two reads 1.5 s apart).
