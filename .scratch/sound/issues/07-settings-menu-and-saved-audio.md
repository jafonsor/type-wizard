# 07: Settings menu and saved audio settings

**Status:** ready-for-agent
**Blocked by:** 06

Spec: `../spec.md` (Spec section 1.). Brief: `../common-brief.md`.

## Acceptance criteria

- [ ] `settings` on the start page opens the canvas Settings menu in both builds with rows Sound, Effects (10 steps, `louder`/`quieter`, click or drag on the bar), Typing, and a free slot for Music; `back` and Escape return; it reads at 600x400 through `menuScale` (geometry tests at narrow widths).
- [ ] The local web Settings page moves to the start-page word `tuning` (local build only); both hint lines are updated; first letters of all start-page and menu words stay distinct.
- [ ] Master, effects step and typing flag are saved in the Save at once on each change, a missing field reads as master on, effects 10, typing on (version stays 2), Reset progress keeps them, a newer-build Save stays read-only. Tests for round-trip and for an old Save.
- [ ] `configure` is called at load and on each change; the menu feedback plays (sample ordinary Impact on a volume step, one key click on typing on, a short chime on master on, silence on off) and menu words click unless typing is off.
- [ ] One screenshot of the menu at 600x400 under `.scratch/sound/issues/07-shots/`.

## Comments
