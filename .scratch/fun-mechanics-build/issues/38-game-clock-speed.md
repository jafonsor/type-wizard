**Status:** done
**Blocked by:** none

# Game clock with a speed multiplier (`speed=`)

From the review ticket "Play a full Round and check what was never seen in a browser" (`.scratch/fun-mechanics-review/issues/12-play-and-check.md`). Local build only: the deployed build ignores the parameter. The owner wants agents to play and test at superhuman speed.

## What to build

- A pure `Clock` module in `common`: game time = real elapsed time x speed. `speed` is a float: above 1 the game runs faster, below 1 slower, 1 is today. Valid range (0, 100]; anything else (missing, zero, negative, not a number) means 1.
- `pullScene` ([Game.hs](../../../frontend/src/Frontend/Game.hs)) is the only caller. It converts the rAF time to game time once per frame. The pure game code is unchanged and sees ordinary time, so a recorded Round log still replays the same.
- Changing the speed never jumps the clock: game time continues from where it was.
- A frame that spans more than 1/30 s of game time is split into equal slices of at most 1/30 s, one `Tick` per slice, so the rules are judged as at speed 1 (same seed and same inputs, same result). The frame draws the last slice. At most 200 slices per frame; beyond that the game clock falls behind the scaled clock instead of skipping rules.
- `?speed=N` in the URL sets the start value. With `?hook`, `window.TypeWizardGame.setSpeed(n)` changes it live.
- README: a "Game clock and speed" paragraph, and the hook line.

## Acceptance criteria

- [x] Pure tests of `Clock`: scaling, the invalid values, no jump when the speed changes, the slice count and size, the 200 cap.
- [x] A test that a Round replayed at speed 1 and at speed 50 (sliced) from the same seed and inputs ends in the same state.
- [x] The deployed build ignores `?speed=`. (By construction: the speed is read only when the build has the Settings page, `hasSettingsPage`; no test, the deployed build cannot run here.)
- [~] untestable: the shared dev servers send no frames in this session, so the smoke run could not play: `node tools/smoke.mjs 'http://localhost:3003/?hook&speed=20'` plays and kills one Enemy without console errors.
- [x] Mutants (one per criterion, `tools/mutate.sh`) are killed: scale applied twice, no cap, slice size doubled.


## Comments

- Closing commit: see `git log` (subject "Add a game clock with a speed multiplier (?speed=, setSpeed)"). Mutants: `.scratch/fun-mechanics-build/issues/38-mutants/mutants.txt`, all 7 killed.
