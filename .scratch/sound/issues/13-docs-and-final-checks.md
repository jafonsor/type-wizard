# 13: Docs and final checks

**Status:** done
**Blocked by:** 07, 09, 10, 11, 12

Spec: `../spec.md` (Spec section 8 and 7.). Brief: `../common-brief.md`.

## Acceptance criteria

- [x] README "Typed menus" and "Settings and saved progress" describe the Settings menu, the new audio Save fields and the `tuning` word; the README table of start-page words is current.
- [x] `node tools/smoke.mjs` passes against the wasm page of `ob-run` (`http://localhost:8000`).
- [x] A by-ear checklist for the user is appended to the ticket's Comments: top Charge Steps shrillness, family gain levels, a Shockwave or Bomb on a busy screen against the 24-voice cap, new recipes to retune, Safari unlock from `keydown`.

## Comments

### By-ear checklist (for the user, at the first playtest)

- [ ] Top Charge Steps (about 15 to 20): are the pluck's octave partials shrill? (recipe omits the partial above 1500 Hz; lower the gain or the base if not.)
- [ ] Family gain levels: key click, combat, progress, alerts; none drowns another; typing under fast play stays comfortable.
- [ ] A Shockwave Comet and a Bomb on a busy screen: does the 24-voice cap drop anything audible (tier order: Points, Bolt, fuse ticks go first)? Explosions and Impact bursts stay clear?
- [ ] Restore Power: the second note (Power picked up) and the Life restored arpeggio start at the same moment; do they clash or blur?
- [ ] First-draft recipes to retune (spec section 3, "New"): Bonus lost, Life restored, Shockwave, Freeze, Jackpot, Power picked up (second notes), Menu word confirmed, Bomb fired, Bomb fuse tick, Bomb explosion, Boss spawn, Stage cleared / Break start, Round won, Round lost, Speed-up engage.
- [ ] Safari: audio unlocks from the first `keydown` (typing `play`) with no "enable sound" screen; the first key click and the Settings menu's feedback sounds are heard.

Checks run: `node tools/smoke.mjs http://localhost:8000` against `ob-run` (wasm, log had no errors, "Listening on http://0.0.0.0:8000"): PASS (played, killed one Enemy, no console errors; the `stats` assertions for key clicks, Shot fired, Impact, explosion and unknown codes 0 included). `node tools/audio-mix.test.mjs`: all passed. `tools/gates.sh sound13`: exit 0. The wasm-only `foreign import javascript` of `Frontend.Audio` compiled and ran without changes. README: new "Sound" section (soundOut pipeline, `Frontend.Audio`, mix, tests, pointer to the spec's tier and code list), a Dev loop line for `audio-mix.test.mjs` and the wasm smoke, and the sound Save fields and `tuning` word in "Settings and saved progress". "Typed menus" already described the Settings menu and start-page words (ticket 07).

### Code-review fixes

- Spec section 2 says the swallowed wake-up key still clicks; section 5 says a paused Round makes no key click. Today the key that wakes a paused Round is silent. Kept (section 5 wins); a line in spec section 5 now says so.
